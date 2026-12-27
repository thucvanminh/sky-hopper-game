import { spawn } from "node:child_process";
import assert from "node:assert/strict";
import WebSocket from "ws";

const PORT = 18090;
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

function waitFor(ws, type, predicate = () => true) {
  return new Promise((resolve) => {
    const onMsg = (buf) => {
      const msg = JSON.parse(String(buf));
      if (msg.type === type && predicate(msg)) {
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

  // RM-03: invalid mode rejected
  const errPromise = waitFor(host, "error");
  host.send(JSON.stringify({ type: "create_room", name: "Minh", color_index: 0, mode: "invalid_mode" }));
  const errMsg = await errPromise;
  assert.equal(errMsg.code, "INVALID_MODE");

  // RM-02: create dig_it_up room
  host.send(JSON.stringify({ type: "create_room", name: "Minh", color_index: 1, mode: "dig_it_up", duration_sec: 300 }));
  const created = await waitFor(host, "room_created");
  assert.equal(created.mode, "dig_it_up");
  assert.equal(created.duration_sec, 300);
  assert.equal(created.phase, "lobby");

  // Join second player
  const p2 = await connect();
  const p2Welcome = await waitFor(p2, "welcome");
  p2.send(JSON.stringify({ type: "join_room", code: created.code, name: "Lan", color_index: 3 }));
  const joined = await waitFor(p2, "room_joined");
  assert.equal(joined.mode, "dig_it_up");

  // RM-06: non-host cannot change mode
  const notHostErr = waitFor(p2, "error");
  p2.send(JSON.stringify({ type: "set_mode", mode: "dont_look_down" }));
  assert.equal((await notHostErr).code, "NOT_HOST");

  // RM-05: start game
  const p2StartPromise = waitFor(p2, "game_started");
  host.send(JSON.stringify({ type: "start_game", seed: 7777 }));
  const started = await p2StartPromise;
  assert.equal(started.mode, "dig_it_up");
  assert.equal(started.phase, "playing");
  assert.equal(started.ends_at, started.started_at + 300 * 1000);

  // RM-04: cannot change mode after start
  const alreadyErr = waitFor(host, "error");
  host.send(JSON.stringify({ type: "set_mode", mode: "dont_look_down" }));
  assert.equal((await alreadyErr).code, "ROOM_ALREADY_STARTED");

  // RM-07: simultaneous lethal hits only award ONE breaker
  const brokenEvents = [];
  host.on("message", (buf) => {
    const msg = JSON.parse(String(buf));
    if (msg.type === "dig_block_broken" && msg.gx === 3 && msg.gy === 1 && msg.breaker_id !== "") {
      brokenEvents.push(msg);
    }
  });
  host.send(JSON.stringify({ type: "dig_block_hit", gx: 3, gy: 1, tier: 0, max_hp: 4, damage: 4 }));
  p2.send(JSON.stringify({ type: "dig_block_hit", gx: 3, gy: 1, tier: 0, max_hp: 4, damage: 4 }));
  await new Promise((r) => setTimeout(r, 120));
  assert.equal(brokenEvents.length, 1);
  assert.ok([hostWelcome.id, p2Welcome.id].includes(brokenEvents[0].breaker_id));

  // Leaderboard ordering by cash -> pickaxe_tier -> total_blocks_mined
  const lbPromise = waitFor(host, "dig_leaderboard", (m) => m.entries.some((e) => e.cash === 250));
  host.send(JSON.stringify({ type: "dig_player_stats", cash: 100, pickaxe_tier: 1, total_blocks_mined: 20, location: "mine" }));
  p2.send(JSON.stringify({ type: "dig_player_stats", cash: 250, pickaxe_tier: 0, total_blocks_mined: 15, location: "home" }));
  const lb = await lbPromise;
  assert.equal(lb.entries[0].id, p2Welcome.id);
  assert.equal(lb.entries[1].id, hostWelcome.id);

  host.close();
  p2.close();
  console.log("PASS: dig_it_up relay tests (mode validation -> set_mode -> start -> single breaker -> leaderboard)");
} finally {
  child.kill();
}
