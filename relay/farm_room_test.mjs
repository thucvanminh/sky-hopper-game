import { spawn } from "node:child_process";
import assert from "node:assert/strict";
import WebSocket from "ws";

const PORT = 18092;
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

  host.send(JSON.stringify({
    type: "create_room",
    name: "Minh",
    color_index: 1,
    mode: "farmchain",
    duration_sec: 10,
  }));
  const created = await waitFor(host, "room_created");
  assert.equal(created.mode, "farmchain");
  assert.equal(created.duration_sec, 10);

  const p2 = await connect();
  const p2Welcome = await waitFor(p2, "welcome");
  p2.send(JSON.stringify({ type: "join_room", code: created.code, name: "Lan", color_index: 4 }));
  await waitFor(p2, "room_joined");

  // Start game -> both get farm_state_sync
  const hostSyncP = waitFor(host, "farm_state_sync");
  const p2SyncP = waitFor(p2, "farm_state_sync");
  host.send(JSON.stringify({ type: "start_game", seed: 5555 }));
  const sync = await hostSyncP;
  await p2SyncP;
  assert.equal(sync.plots.length, 40);
  assert.equal(sync.money, 0);
  assert.equal(sync.water, 20);
  assert.equal(sync.water_max, 20);
  assert.deepEqual(sync.unlocked_crops, ["corn"]);

  // Late joiner receives farm_state_sync
  const p3 = await connect();
  await waitFor(p3, "welcome");
  const p3SyncP = waitFor(p3, "farm_state_sync");
  p3.send(JSON.stringify({ type: "join_room", code: created.code, name: "Khoa", color_index: 6 }));
  const p3Sync = await p3SyncP;
  assert.equal(p3Sync.plots.length, 40);

  // Plant corn on plot 0
  const plot0Growing = waitFor(p2, "farm_plot_updated", (m) => m.plot_idx === 0 && m.plot.state === "growing");
  const hudAfterPlant = waitFor(p2, "farm_hud_updated", (m) => m.water === 19);
  host.send(JSON.stringify({ type: "farm_plot_plant", plot_idx: 0, crop_id: "corn" }));
  const p0 = await plot0Growing;
  assert.equal(p0.plot.crop_id, "corn");
  await hudAfterPlant;

  // Idempotent plant on occupied plot 0 is ignored
  host.send(JSON.stringify({ type: "farm_plot_plant", plot_idx: 0, crop_id: "corn" }));
  // Locked crop wheat is ignored
  host.send(JSON.stringify({ type: "farm_plot_plant", plot_idx: 1, crop_id: "wheat" }));
  // Early harvest on plot 0 is ignored
  host.send(JSON.stringify({ type: "farm_plot_harvest", plot_idx: 0 }));

  // Plant corn on plots 1..5 (total 6 growing corn -> 30 research & 30 sell value)
  for (let i = 1; i <= 5; i++) {
    const pUpd = waitFor(host, "farm_plot_updated", (m) => m.plot_idx === i && m.plot.state === "growing");
    p2.send(JSON.stringify({ type: "farm_plot_plant", plot_idx: i, crop_id: "corn" }));
    await pUpd;
  }

  // Water refill restores to water_max (20)
  const hudRefill = waitFor(host, "farm_hud_updated", (m) => m.water === 20);
  p2.send(JSON.stringify({ type: "farm_water_refill" }));
  await hudRefill;

  // Wait for corn (4.0s) to finish growing
  await new Promise((r) => setTimeout(r, 4150));

  // Harvest all 6 plots; double-harvest plot 0 to verify idempotency
  const hudAfterHarvest = waitFor(host, "farm_hud_updated", (m) => m.total_harvested === 6);
  host.send(JSON.stringify({ type: "farm_plot_harvest", plot_idx: 0 }));
  host.send(JSON.stringify({ type: "farm_plot_harvest", plot_idx: 0 }));
  for (let i = 1; i <= 5; i++) {
    p2.send(JSON.stringify({ type: "farm_plot_harvest", plot_idx: i }));
  }
  const h = await hudAfterHarvest;
  assert.equal(h.research, 30);
  assert.equal(h.harvested_bag.corn, 6);
  assert.equal(h.contributions[hostWelcome.id].harvests, 1);
  assert.equal(h.contributions[p2Welcome.id].harvests, 5);

  // Sell all (6 * 5 = 30) credited to p2's sold_value
  const hudSold = waitFor(host, "farm_hud_updated", (m) => m.money === 30);
  p2.send(JSON.stringify({ type: "farm_sell_all" }));
  const sold = await hudSold;
  assert.deepEqual(sold.harvested_bag, {});
  assert.equal(sold.contributions[p2Welcome.id].sold_value, 30);

  // Research unlock wheat (cost 25, research 30 -> 5 left)
  const hudUnlock = waitFor(p2, "farm_hud_updated", (m) => m.unlocked_crops.includes("wheat"));
  host.send(JSON.stringify({ type: "farm_research_unlock", crop_id: "wheat" }));
  const unlocked = await hudUnlock;
  assert.equal(unlocked.research, 5);

  // Wait for 10s match timer to emit game_ended
  const endPromise = waitFor(host, "game_ended", (m) => m.mode === "farmchain");
  const ended = await endPromise;
  assert.equal(ended.leaderboard.length, 3);
  assert.equal(ended.leaderboard[0].id, p2Welcome.id);
  assert.equal(ended.leaderboard[0].sold_value, 30);
  assert.equal(ended.leaderboard[0].team_money, 30);
  assert.equal(ended.leaderboard[0].team_total_harvested, 6);

  host.close();
  p2.close();
  p3.close();
  console.log("PASS: farmchain relay tests (sync -> plant/idempotency -> refill -> harvest -> sell -> unlock -> game_ended)");
} finally {
  child.kill();
}
