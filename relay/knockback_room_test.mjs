import { spawn } from "node:child_process";
import assert from "node:assert/strict";
import WebSocket from "ws";

const PORT = 18091;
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

  // Create knockback room with out-of-range lives to check clamping
  host.send(JSON.stringify({
    type: "create_room",
    name: "Minh",
    color_index: 0,
    mode: "knockback",
    lives: 99,
  }));
  const created = await waitFor(host, "room_created");
  assert.equal(created.mode, "knockback");
  assert.equal(created.lives, 10);

  // Host changes lives via set_mode
  const modeUpdated = waitFor(host, "room_state", (m) => m.lives === 2);
  host.send(JSON.stringify({ type: "set_mode", mode: "knockback", lives: 2 }));
  await modeUpdated;

  const p2 = await connect();
  const p2Welcome = await waitFor(p2, "welcome");
  p2.send(JSON.stringify({ type: "join_room", code: created.code, name: "Lan", color_index: 2 }));
  const joined = await waitFor(p2, "room_joined");
  assert.equal(joined.mode, "knockback");
  assert.equal(joined.lives, 2);

  // Start game and verify initial kb_stats_updated
  const initStatsPromise = waitFor(host, "kb_stats_updated", (m) => m.players.length === 2);
  host.send(JSON.stringify({ type: "start_game", seed: 1234 }));
  const initStats = await initStatsPromise;
  assert.equal(initStats.players[0].lives, 2);
  assert.equal(initStats.players[1].lives, 2);
  assert.equal(initStats.players[0].alive, true);

  // kb_shot relayed to peer
  const shotPromise = waitFor(p2, "kb_shot");
  host.send(JSON.stringify({ type: "kb_shot", x: 10, y: 20, vx: 300, vy: -50, frag: 12, power: 150 }));
  const shot = await shotPromise;
  assert.equal(shot.id, hostWelcome.id);
  assert.equal(shot.vx, 300);

  // kb_hit caps fragility at 999 and gives attacker +10 coins
  const hitPromise = waitFor(p2, "kb_hit_applied");
  const statsAfterHit = waitFor(host, "kb_stats_updated", (m) =>
    m.players.some((p) => p.id === hostWelcome.id && p.coins === 10)
  );
  host.send(JSON.stringify({
    type: "kb_hit",
    victim_id: p2Welcome.id,
    frag_delta: 1200,
    power: 200,
    dir_x: 1,
    dir_y: -0.2,
  }));
  const hit = await hitPromise;
  assert.equal(hit.fragility, 999);
  assert.equal(hit.attacker_id, hostWelcome.id);
  await statsAfterHit;

  // Hit host once so we can verify attacker fragility halves on KO
  const hitHostPromise = waitFor(host, "kb_hit_applied", (m) => m.victim_id === hostWelcome.id);
  p2.send(JSON.stringify({
    type: "kb_hit",
    victim_id: hostWelcome.id,
    frag_delta: 80,
    power: 120,
    dir_x: -1,
    dir_y: 0,
  }));
  await hitHostPromise;

  // First KO on p2 (victim has 2 lives -> 1, alive true, invuln set; host credited kill +100 coins, frag halved)
  const ko1Promise = waitFor(host, "kb_ko_applied", (m) => m.victim_id === p2Welcome.id);
  p2.send(JSON.stringify({ type: "kb_ko", victim_id: p2Welcome.id }));
  const ko1 = await ko1Promise;
  assert.equal(ko1.attacker_id, hostWelcome.id);
  assert.equal(ko1.victim_lives, 1);
  assert.equal(ko1.victim_alive, true);
  assert.equal(ko1.victim_fragility, 499.5);
  assert.equal(ko1.attacker_kills, 1);
  assert.equal(ko1.attacker_coins, 110);
  assert.equal(ko1.attacker_fragility, 40);

  // Hit during respawn invulnerability should be ignored
  let invulnHitApplied = false;
  const onInvulnHit = (buf) => {
    const m = JSON.parse(String(buf));
    if (m.type === "kb_hit_applied" && m.victim_id === p2Welcome.id) {
      invulnHitApplied = true;
    }
  };
  p2.on("message", onInvulnHit);
  host.send(JSON.stringify({
    type: "kb_hit",
    victim_id: p2Welcome.id,
    frag_delta: 50,
    power: 100,
    dir_x: 1,
    dir_y: 0,
  }));
  await new Promise((r) => setTimeout(r, 80));
  p2.off("message", onInvulnHit);
  assert.equal(invulnHitApplied, false);

  // Upgrade force (cost 60; host has 110 coins -> 50 left, force level 2)
  const upgPromise = waitFor(host, "kb_stats_updated", (m) =>
    m.players.some((p) => p.id === hostWelcome.id && p.upgrades.force === 2)
  );
  host.send(JSON.stringify({ type: "kb_upgrade", branch: "force" }));
  const upgStats = await upgPromise;
  const hostAfterUpg = upgStats.players.find((p) => p.id === hostWelcome.id);
  assert.equal(hostAfterUpg.coins, 50);
  assert.equal(hostAfterUpg.upgrades.force, 2);

  // Upgrade force again (cost 120, only 50 coins) -> ignored
  host.send(JSON.stringify({ type: "kb_upgrade", branch: "force" }));
  await new Promise((r) => setTimeout(r, 60));

  // Final KO ends the match and emits game_ended
  const endPromise = waitFor(host, "game_ended", (m) => m.mode === "knockback");
  p2.send(JSON.stringify({ type: "kb_ko", victim_id: p2Welcome.id }));
  const ended = await endPromise;
  assert.equal(ended.leaderboard.length, 2);
  assert.equal(ended.leaderboard[0].id, hostWelcome.id);
  assert.equal(ended.leaderboard[0].alive, true);
  assert.equal(ended.leaderboard[1].id, p2Welcome.id);
  assert.equal(ended.leaderboard[1].alive, false);

  host.close();
  p2.close();
  console.log("PASS: knockback relay tests (lives -> shot -> hit/cap -> KO/credit/invuln -> upgrade -> game_ended)");
} finally {
  child.kill();
}
