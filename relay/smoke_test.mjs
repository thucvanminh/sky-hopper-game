import { spawn } from "node:child_process";
import assert from "node:assert/strict";
import WebSocket from "ws";

const PORT = 18089;
const child = spawn(process.execPath, ["server.mjs"], {
  env: { ...process.env, PORT: String(PORT) },
  stdio: ["ignore", "pipe", "pipe"],
});

await new Promise((resolve) => {
  child.stdout.once("data", () => resolve());
});

function connect() {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(`ws://127.0.0.1:${PORT}`);
    ws.once("open", () => resolve(ws));
    ws.once("error", reject);
  });
}

function waitFor(ws, type) {
  return new Promise((resolve) => {
    const onMsg = (buf) => {
      const msg = JSON.parse(String(buf));
      if (msg.type === type) {
        ws.off("message", onMsg);
        resolve(msg);
      }
    };
    ws.on("message", onMsg);
  });
}

try {
  const host = await connect();
  const hostWelcome = await waitFor(host, "welcome");
  assert.ok(hostWelcome.id);

  host.send(JSON.stringify({ type: "create_room", name: "Minh", color_index: 1, mode: "dont_look_down" }));
  const created = await waitFor(host, "room_created");
  assert.equal(created.code.length, 5);
  assert.equal(created.mode, "dont_look_down");
  assert.equal(created.players.length, 1);

  const p2 = await connect();
  await waitFor(p2, "welcome");
  p2.send(JSON.stringify({ type: "join_room", code: created.code, name: "Lan", color_index: 3 }));
  const joined = await waitFor(p2, "room_joined");
  assert.equal(joined.players.length, 2);

  const p2StartPromise = waitFor(p2, "game_started");
  host.send(JSON.stringify({ type: "start_game", seed: 424242 }));
  const p2Started = await p2StartPromise;
  assert.equal(p2Started.seed, 424242);

  const statePromise = waitFor(p2, "player_state");
  host.send(JSON.stringify({ type: "player_state", x: 120, y: -350, facing: -1, alt: 35, stars: 2, sq_x: 1, sq_y: 1 }));
  const relayed = await statePromise;
  assert.equal(relayed.alt, 35);
  assert.equal(relayed.facing, -1);

  const winPromise = waitFor(host, "player_finished");
  p2.send(JSON.stringify({ type: "summit_reached", time_sec: 91.4, stars: 12 }));
  const win = await winPromise;
  assert.equal(win.name, "Lan");
  assert.equal(win.stars, 12);

  host.close();
  p2.close();
  console.log("PASS: relay smoke test (create -> join -> start -> state -> summit)");
} finally {
  child.kill();
}
