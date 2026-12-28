import http from "node:http";
import { randomUUID } from "node:crypto";
import { WebSocketServer } from "ws";

const PORT = Number(process.env.PORT || 8080);
const MAX_PLAYERS = 4;
const CODE_ALPHABET = "0123456789"; // 5-digit numeric room code
const VALID_MODES = new Set(["dont_look_down", "dig_it_up", "knockback", "farmchain"]);
const MAX_QUESTIONS = 100;

const KB_UPGRADE_COSTS = {
  force: [60, 120, 220, 350],
  fire_rate: [60, 120, 220, 350],
  mag_size: [50, 100, 180, 300],
  reload: [50, 100, 180, 300],
};
const KB_MAX_UPGRADE_LEVEL = 5;
const KB_FRAG_CAP = 999;
const KB_KO_CREDIT_WINDOW_MS = 6000;
const KB_RESPAWN_INVULN_MS = 2000;

const FARM_PLOT_COUNT = 40;
const FARM_CROPS = {
  corn: { seed: 0, sell: 5, research_cost: 0, research_gain: 5, grow: 4.0, water: 1 },
  wheat: { seed: 25, sell: 50, research_cost: 25, research_gain: 10, grow: 5.0, water: 1 },
  potato: { seed: 150, sell: 300, research_cost: 75, research_gain: 18, grow: 6.0, water: 2 },
  grapes: { seed: 750, sell: 1500, research_cost: 150, research_gain: 28, grow: 7.0, water: 2 },
  raspberry: { seed: 4000, sell: 8000, research_cost: 260, research_gain: 42, grow: 8.0, water: 3 },
  watermelon: { seed: 20000, sell: 40000, research_cost: 400, research_gain: 65, grow: 9.0, water: 3 },
  coffee: { seed: 100000, sell: 200000, research_cost: 600, research_gain: 95, grow: 10.0, water: 4 },
  orange: { seed: 500000, sell: 1000000, research_cost: 850, research_gain: 140, grow: 11.5, water: 4 },
  gimberry: { seed: 5000000, sell: 25000000, research_cost: 1200, research_gain: 250, grow: 13.0, water: 5 },
};
const FARM_UPGRADE_COSTS = {
  water_tank: [100, 800, 6000, 50000],
  growth_speed: [150, 1200, 9000, 75000],
  sell_mult: [200, 1500, 12000, 100000],
};
const FARM_MAX_UPGRADE_LEVEL = 5;

const rooms = new Map();

function makeCode() {
  for (let attempt = 0; attempt < 100; attempt++) {
    let code = "";
    for (let i = 0; i < 5; i++) {
      code += CODE_ALPHABET[Math.floor(Math.random() * CODE_ALPHABET.length)];
    }
    if (!rooms.has(code)) return code;
  }
  return String(Date.now()).slice(-5);
}

function send(ws, payload) {
  if (ws && ws.readyState === 1) {
    ws.send(JSON.stringify(payload));
  }
}

function serializePlayers(room) {
  return [...room.players.values()].map((p) => ({
    id: p.id,
    name: p.name,
    color_index: p.colorIndex,
    is_host: p.id === room.hostId,
  }));
}

function serializeRoomMeta(room) {
  return {
    mode: room.mode,
    play_style: room.playStyle,
    energy_per_question: room.energyPerQuestion ?? 35,
    question_count: room.questions.length,
    duration_sec: room.durationSec,
    lives: room.lives,
    phase: room.phase,
    started_at: room.startedAt,
    ends_at: room.endsAt,
  };
}

function sanitizeQuestions(rawList) {
  if (!Array.isArray(rawList)) return [];
  const out = [];
  for (const item of rawList) {
    if (out.length >= MAX_QUESTIONS) break;
    if (!item || typeof item !== "object") continue;
    const q = String(item.q ?? item.question ?? "").trim().slice(0, 220);
    const correct = String(item.correct ?? item.answer ?? "").trim().slice(0, 100);
    if (!q || !correct) continue;
    const rawWrong = Array.isArray(item.wrong) ? item.wrong : [];
    const seen = new Set();
    const wrong = [];
    for (const candidate of rawWrong) {
      if (wrong.length >= 3) break;
      const w = String(candidate ?? "").trim().slice(0, 100);
      if (!w || w === correct || seen.has(w)) continue;
      seen.add(w);
      wrong.push(w);
    }
    if (wrong.length < 1) continue;
    out.push({ q, correct, wrong });
  }
  return out;
}

function broadcast(room, payload, excludeId = null) {
  const data = JSON.stringify(payload);
  for (const p of room.players.values()) {
    if (p.id !== excludeId && p.ws.readyState === 1) {
      p.ws.send(data);
    }
  }
}

function cleanName(raw) {
  const s = String(raw || "Student").trim().slice(0, 12);
  return s || "Student";
}

function cleanColor(raw) {
  const n = Number(raw);
  if (!Number.isFinite(n)) return 0;
  return Math.max(0, Math.min(7, Math.floor(n)));
}

function cleanDuration(raw) {
  const n = Number(raw);
  if (!Number.isFinite(n)) return 300;
  if (Math.floor(n) <= 0) return 0; // 0 = Unlimited duration
  return Math.max(10, Math.min(3600, Math.floor(n)));
}

function cleanLives(raw) {
  const n = Number(raw);
  if (!Number.isFinite(n)) return 5;
  return Math.max(1, Math.min(10, Math.floor(n)));
}

function makeEmptyPlot() {
  return { state: "empty", crop_id: "", planted_at_ms: 0, ready_at_ms: 0 };
}

function makeKbPlayerState(lives) {
  return {
    lives,
    fragility: 0,
    kills: 0,
    coins: 0,
    alive: true,
    lastAttackerId: null,
    lastHitAt: 0,
    invulnUntil: 0,
    upgrades: { force: 1, fire_rate: 1, mag_size: 1, reload: 1 },
  };
}

function initKnockbackState(room) {
  const players = new Map();
  for (const p of room.players.values()) {
    players.set(p.id, makeKbPlayerState(room.lives));
  }
  room.kb = {
    players,
    initialPlayerCount: room.players.size,
  };
}

function serializeKbStats(room) {
  if (!room.kb) return [];
  return [...room.players.values()].map((p) => {
    const st = room.kb.players.get(p.id) || makeKbPlayerState(room.lives);
    return {
      id: p.id,
      name: p.name,
      color_index: p.colorIndex,
      lives: st.lives,
      fragility: st.fragility,
      kills: st.kills,
      coins: st.coins,
      alive: st.alive,
      invuln_until: st.invulnUntil,
      upgrades: { ...st.upgrades },
    };
  });
}

function buildKnockbackLeaderboard(room) {
  const entries = serializeKbStats(room);
  entries.sort((a, b) => {
    if (a.alive !== b.alive) return a.alive ? -1 : 1;
    if (a.lives !== b.lives) return b.lives - a.lives;
    if (a.kills !== b.kills) return b.kills - a.kills;
    if (a.fragility !== b.fragility) return a.fragility - b.fragility;
    if (a.coins !== b.coins) return b.coins - a.coins;
    return a.id.localeCompare(b.id);
  });
  return entries;
}

function endKnockbackRoom(room) {
  if (!room || room.phase === "ended") return;
  room.phase = "ended";
  if (room.endTimer) {
    clearTimeout(room.endTimer);
    room.endTimer = null;
  }
  broadcast(room, {
    type: "game_ended",
    mode: "knockback",
    leaderboard: buildKnockbackLeaderboard(room),
  });
}

function initFarmState(room) {
  const contributions = new Map();
  for (const p of room.players.values()) {
    contributions.set(p.id, { harvests: 0, sold_value: 0 });
  }
  room.farm = {
    money: 0,
    water: 20,
    water_max: 20,
    research: 0,
    unlocked_crops: ["corn"],
    harvested_bag: {},
    total_harvested: 0,
    upgrades: { water_tank: 1, growth_speed: 1, sell_mult: 1 },
    plots: Array.from({ length: FARM_PLOT_COUNT }, () => makeEmptyPlot()),
    contributions,
  };
}

function serializeFarmHud(room) {
  const f = room.farm;
  const contributions = {};
  for (const [pid, c] of f.contributions.entries()) {
    const p = room.players.get(pid);
    contributions[pid] = {
      id: pid,
      name: p ? p.name : "Player",
      color_index: p ? p.colorIndex : 0,
      harvests: c.harvests,
      sold_value: c.sold_value,
    };
  }
  return {
    money: f.money,
    water: f.water,
    water_max: f.water_max,
    research: f.research,
    unlocked_crops: [...f.unlocked_crops],
    harvested_bag: { ...f.harvested_bag },
    total_harvested: f.total_harvested,
    upgrades: { ...f.upgrades },
    contributions,
  };
}

function buildFarmLeaderboard(room) {
  const f = room.farm;
  const teamMoney = f ? f.money : 0;
  const teamTotalHarvested = f ? f.total_harvested : 0;
  const teamResearch = f ? f.research : 0;
  const unlockedCount = f ? f.unlocked_crops.length : 1;
  const entries = [...room.players.values()].map((p) => {
    const c = f?.contributions.get(p.id) || { harvests: 0, sold_value: 0 };
    return {
      id: p.id,
      name: p.name,
      color_index: p.colorIndex,
      harvests: c.harvests,
      sold_value: c.sold_value,
      team_money: teamMoney,
      team_total_harvested: teamTotalHarvested,
      team_research: teamResearch,
      unlocked_crops_count: unlockedCount,
    };
  });
  entries.sort((a, b) => {
    if (a.sold_value !== b.sold_value) return b.sold_value - a.sold_value;
    if (a.harvests !== b.harvests) return b.harvests - a.harvests;
    return a.id.localeCompare(b.id);
  });
  return entries;
}

function endFarmRoom(room) {
  if (!room || room.phase === "ended") return;
  room.phase = "ended";
  if (room.endTimer) {
    clearTimeout(room.endTimer);
    room.endTimer = null;
  }
  broadcast(room, {
    type: "game_ended",
    mode: "farmchain",
    leaderboard: buildFarmLeaderboard(room),
  });
}

function resetModeState(room) {
  room.dig = null;
  room.kb = null;
  room.farm = null;
  if (room.mode === "dig_it_up") initDigState(room);
  else if (room.mode === "knockback") initKnockbackState(room);
  else if (room.mode === "farmchain") initFarmState(room);
}

function buildDigLeaderboard(room) {
  const entries = [...room.players.values()].map((p) => {
    const st = room.dig?.stats.get(p.id) || {
      cash: 0,
      pickaxe_tier: 1,
      total_blocks_mined: 0,
      location: "mine",
    };
    return {
      id: p.id,
      name: p.name,
      color_index: p.colorIndex,
      cash: st.cash,
      pickaxe_tier: st.pickaxe_tier,
      total_blocks_mined: st.total_blocks_mined,
      location: st.location,
    };
  });
  entries.sort((a, b) => {
    if (a.cash !== b.cash) return b.cash - a.cash;
    if (a.pickaxe_tier !== b.pickaxe_tier) return b.pickaxe_tier - a.pickaxe_tier;
    if (a.total_blocks_mined !== b.total_blocks_mined) return b.total_blocks_mined - a.total_blocks_mined;
    return a.id.localeCompare(b.id);
  });
  return entries;
}

function endDigRoom(room) {
  if (!room || room.phase === "ended") return;
  room.phase = "ended";
  if (room.endTimer) {
    clearTimeout(room.endTimer);
    room.endTimer = null;
  }
  const leaderboard = buildDigLeaderboard(room);
  broadcast(room, {
    type: "game_ended",
    mode: room.mode,
    leaderboard,
  });
}

function initDigState(room) {
  const stats = new Map();
  for (const p of room.players.values()) {
    stats.set(p.id, {
      cash: 0,
      pickaxe_tier: 1,
      total_blocks_mined: 0,
      location: "mine",
    });
  }
  room.dig = {
    blockHp: new Map(),
    brokenBlocks: new Set(),
    stats,
  };
}

const server = http.createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ ok: true, rooms: rooms.size }));
    return;
  }
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end("Sky Hopper / Dig It Up / Knockback / Farmchain WebSocket Relay is running.\n");
});

const wss = new WebSocketServer({ server });

wss.on("connection", (ws) => {
  const id = randomUUID().slice(0, 8);
  let currentRoom = null;

  send(ws, { type: "welcome", id });

  ws.on("message", (buf) => {
    let msg;
    try {
      msg = JSON.parse(String(buf));
    } catch {
      return;
    }
    if (!msg || typeof msg.type !== "string") return;

    switch (msg.type) {
      case "create_room": {
        const mode = typeof msg.mode === "string" ? msg.mode.trim() : "";
        if (!VALID_MODES.has(mode)) {
          send(ws, {
            type: "error",
            code: "INVALID_MODE",
            message: "Please choose one of: dont_look_down, dig_it_up, knockback, farmchain.",
          });
          return;
        }
        const playStyle = msg.play_style === "learn" ? "learn" : "play";
        const rawEpq = Number(msg.energy_per_question);
        const energyPerQuestion = Number.isFinite(rawEpq) ? Math.max(5, Math.min(500, Math.round(rawEpq))) : 35;
        const questions = playStyle === "learn" ? sanitizeQuestions(msg.questions) : [];
        if (playStyle === "learn" && questions.length < 1) {
          send(ws, {
            type: "error",
            code: "EMPTY_QUESTIONS",
            message: "Learn mode requires at least 1 valid question.",
          });
          return;
        }
        if (currentRoom) leaveCurrentRoom();
        const code = makeCode();
        const room = {
          code,
          hostId: id,
          mode,
          playStyle,
          energyPerQuestion,
          questions,
          durationSec: cleanDuration(msg.duration_sec),
          lives: cleanLives(msg.lives),
          phase: "lobby",
          started: false,
          startedAt: null,
          endsAt: null,
          endTimer: null,
          seed: Math.floor(Math.random() * 9000000) + 100000,
          players: new Map(),
          dig: null,
          kb: null,
          farm: null,
        };
        room.players.set(id, {
          id,
          ws,
          name: cleanName(msg.name),
          colorIndex: cleanColor(msg.color_index),
        });
        resetModeState(room);
        rooms.set(code, room);
        currentRoom = room;
        send(ws, {
          type: "room_created",
          code,
          ...serializeRoomMeta(room),
          ...(room.playStyle === "learn" ? { questions: room.questions } : {}),
          players: serializePlayers(room),
        });
        break;
      }

      case "set_mode": {
        if (!currentRoom) return;
        if (currentRoom.hostId !== id) {
          send(ws, { type: "error", code: "NOT_HOST", message: "Only the host can change the game mode." });
          return;
        }
        if (currentRoom.phase !== "lobby") {
          send(ws, { type: "error", code: "ROOM_ALREADY_STARTED", message: "Cannot change mode after the match starts." });
          return;
        }
        const mode = typeof msg.mode === "string" ? msg.mode.trim() : "";
        if (!VALID_MODES.has(mode)) {
          send(ws, { type: "error", code: "INVALID_MODE", message: "Invalid game mode." });
          return;
        }
        currentRoom.mode = mode;
        if (msg.duration_sec !== undefined) {
          currentRoom.durationSec = cleanDuration(msg.duration_sec);
        }
        if (msg.lives !== undefined) {
          currentRoom.lives = cleanLives(msg.lives);
        }
        resetModeState(currentRoom);
        broadcast(currentRoom, {
          type: "room_state",
          ...serializeRoomMeta(currentRoom),
          players: serializePlayers(currentRoom),
        });
        break;
      }

      case "join_room": {
        const code = String(msg.code || "").trim().toUpperCase();
        const room = rooms.get(code);
        if (!room) {
          send(ws, { type: "error", code: "ROOM_NOT_FOUND", message: `Room ${code} not found.` });
          return;
        }
        if (room.players.size >= MAX_PLAYERS) {
          send(ws, { type: "error", code: "ROOM_FULL", message: `Room ${code} is full (${MAX_PLAYERS} players max).` });
          return;
        }
        if (currentRoom) leaveCurrentRoom();
        room.players.set(id, {
          id,
          ws,
          name: cleanName(msg.name),
          colorIndex: cleanColor(msg.color_index),
        });
        if (room.dig) {
          room.dig.stats.set(id, {
            cash: 0,
            pickaxe_tier: 1,
            total_blocks_mined: 0,
            location: "mine",
          });
        }
        if (room.kb) {
          room.kb.players.set(id, makeKbPlayerState(room.lives));
        }
        if (room.farm) {
          room.farm.contributions.set(id, { harvests: 0, sold_value: 0 });
        }
        currentRoom = room;
        const players = serializePlayers(room);
        send(ws, {
          type: "room_joined",
          code,
          is_host: id === room.hostId,
          ...serializeRoomMeta(room),
          ...(room.playStyle === "learn" ? { questions: room.questions } : {}),
          players,
        });
        broadcast(room, {
          type: "room_state",
          ...serializeRoomMeta(room),
          ...(room.playStyle === "learn" ? { questions: room.questions } : {}),
          players,
        }, id);
        if (room.started) {
          send(ws, {
            type: "game_started",
            seed: room.seed,
            ...serializeRoomMeta(room),
            ...(room.playStyle === "learn" ? { questions: room.questions } : {}),
          });
          if (room.mode === "knockback" && room.kb) {
            send(ws, {
              type: "kb_stats_updated",
              players: serializeKbStats(room),
            });
          } else if (room.mode === "farmchain" && room.farm) {
            send(ws, {
              type: "farm_state_sync",
              ...serializeFarmHud(room),
              plots: room.farm.plots.map((pl) => ({ ...pl })),
            });
          }
        }
        break;
      }

      case "set_profile": {
        if (!currentRoom) return;
        const p = currentRoom.players.get(id);
        if (!p) return;
        p.name = cleanName(msg.name);
        p.colorIndex = cleanColor(msg.color_index);
        broadcast(currentRoom, {
          type: "room_state",
          ...serializeRoomMeta(currentRoom),
          players: serializePlayers(currentRoom),
        });
        break;
      }

      case "start_game": {
        if (!currentRoom || currentRoom.hostId !== id) return;
        if (currentRoom.phase === "playing") return;
        const nowMs = Date.now();
        currentRoom.started = true;
        currentRoom.phase = "playing";
        currentRoom.startedAt = nowMs;
        currentRoom.seed = Number.isFinite(Number(msg.seed))
          ? Math.floor(Number(msg.seed))
          : Math.floor(Math.random() * 9000000) + 100000;
        if (currentRoom.endTimer) {
          clearTimeout(currentRoom.endTimer);
          currentRoom.endTimer = null;
        }
        if (currentRoom.mode === "dig_it_up") {
          initDigState(currentRoom);
          if (currentRoom.durationSec > 0) {
            currentRoom.endsAt = nowMs + currentRoom.durationSec * 1000;
            const roomRef = currentRoom;
            currentRoom.endTimer = setTimeout(() => endDigRoom(roomRef), currentRoom.durationSec * 1000);
          } else {
            currentRoom.endsAt = null;
          }
        } else if (currentRoom.mode === "knockback") {
          currentRoom.endsAt = null;
          initKnockbackState(currentRoom);
        } else if (currentRoom.mode === "farmchain") {
          initFarmState(currentRoom);
          if (currentRoom.durationSec > 0) {
            currentRoom.endsAt = nowMs + currentRoom.durationSec * 1000;
            const roomRef = currentRoom;
            currentRoom.endTimer = setTimeout(() => endFarmRoom(roomRef), currentRoom.durationSec * 1000);
          } else {
            currentRoom.endsAt = null;
          }
        } else {
          currentRoom.endsAt = null;
        }
        broadcast(currentRoom, {
          type: "game_started",
          seed: currentRoom.seed,
          ...serializeRoomMeta(currentRoom),
          ...(currentRoom.playStyle === "learn" ? { questions: currentRoom.questions } : {}),
        });
        if (currentRoom.mode === "knockback" && currentRoom.kb) {
          broadcast(currentRoom, {
            type: "kb_stats_updated",
            players: serializeKbStats(currentRoom),
          });
        } else if (currentRoom.mode === "farmchain" && currentRoom.farm) {
          broadcast(currentRoom, {
            type: "farm_state_sync",
            ...serializeFarmHud(currentRoom),
            plots: currentRoom.farm.plots.map((pl) => ({ ...pl })),
          });
        }
        break;
      }

      case "player_state": {
        if (!currentRoom) return;
        broadcast(
          currentRoom,
          {
            type: "player_state",
            id,
            x: Number(msg.x) || 0,
            y: Number(msg.y) || 0,
            facing: Number(msg.facing) >= 0 ? 1 : -1,
            alt: Math.max(0, Math.round(Number(msg.alt) || 0)),
            stars: Math.max(0, Math.round(Number(msg.stars) || 0)),
            sq_x: Number(msg.sq_x) || 1,
            sq_y: Number(msg.sq_y) || 1,
            frame: Math.max(0, Math.min(5, Math.floor(Number(msg.frame) || 0))),
            location: typeof msg.location === "string" ? msg.location : "mine",
            pickaxe_tier: Math.max(0, Math.min(7, Math.floor(Number(msg.pickaxe_tier) || 0))),
          },
          id
        );
        break;
      }

      case "dig_block_hit": {
        if (!currentRoom || currentRoom.mode !== "dig_it_up" || !currentRoom.dig) return;
        if (currentRoom.phase !== "playing") return;
        const gx = Math.floor(Number(msg.gx));
        const gy = Math.floor(Number(msg.gy));
        const tier = Math.max(0, Math.min(7, Math.floor(Number(msg.tier) || 0)));
        const dmg = Math.max(1, Math.floor(Number(msg.damage) || 1));
        const maxHp = Math.max(1, Math.floor(Number(msg.max_hp) || 3 * (5 ** tier)));
        if (!Number.isFinite(gx) || !Number.isFinite(gy) || gy < 1) return;

        const key = `${gx},${gy}`;
        if (currentRoom.dig.brokenBlocks.has(key)) {
          send(ws, { type: "dig_block_broken", gx, gy, tier, breaker_id: "" });
          return;
        }
        const curHp = currentRoom.dig.blockHp.has(key) ? currentRoom.dig.blockHp.get(key) : maxHp;
        const nextHp = Math.max(0, curHp - dmg);
        if (nextHp <= 0) {
          currentRoom.dig.brokenBlocks.add(key);
          currentRoom.dig.blockHp.delete(key);
          broadcast(currentRoom, {
            type: "dig_block_broken",
            gx,
            gy,
            tier,
            breaker_id: id,
          });
        } else {
          currentRoom.dig.blockHp.set(key, nextHp);
          broadcast(currentRoom, {
            type: "dig_block_update",
            gx,
            gy,
            hp: nextHp,
            max_hp: maxHp,
          });
        }
        break;
      }

      case "dig_player_stats": {
        if (!currentRoom || currentRoom.mode !== "dig_it_up" || !currentRoom.dig) return;
        if (currentRoom.phase === "ended") return;
        currentRoom.dig.stats.set(id, {
          cash: Math.max(0, Math.floor(Number(msg.cash) || 0)),
          pickaxe_tier: Math.max(0, Math.min(7, Math.floor(Number(msg.pickaxe_tier) || 0))),
          total_blocks_mined: Math.max(0, Math.floor(Number(msg.total_blocks_mined) || 0)),
          location: msg.location === "home" ? "home" : "mine",
        });
        broadcast(currentRoom, {
          type: "dig_leaderboard",
          entries: buildDigLeaderboard(currentRoom),
        });
        break;
      }

      case "kb_shot": {
        if (!currentRoom || currentRoom.mode !== "knockback") return;
        if (currentRoom.phase !== "playing") return;
        broadcast(
          currentRoom,
          {
            type: "kb_shot",
            id,
            x: Number(msg.x) || 0,
            y: Number(msg.y) || 0,
            vx: Number(msg.vx) || 0,
            vy: Number(msg.vy) || 0,
            frag: Number(msg.frag) || 0,
            power: Number(msg.power) || 0,
          },
          id
        );
        break;
      }

      case "kb_hit": {
        if (!currentRoom || currentRoom.mode !== "knockback" || !currentRoom.kb) return;
        if (currentRoom.phase !== "playing") return;
        const victimId = typeof msg.victim_id === "string" ? msg.victim_id : "";
        const victim = currentRoom.kb.players.get(victimId);
        const attacker = currentRoom.kb.players.get(id);
        if (!victim || !victim.alive || victimId === id) return;
        const nowMs = Date.now();
        if (nowMs < victim.invulnUntil) return;
        const fragDelta = Math.max(0, Number(msg.frag_delta) || 0);
        const power = Number(msg.power) || 0;
        const dirX = Number(msg.dir_x) || 0;
        const dirY = Number(msg.dir_y) || 0;
        victim.fragility = Math.min(KB_FRAG_CAP, victim.fragility + fragDelta);
        victim.lastAttackerId = id;
        victim.lastHitAt = nowMs;
        if (attacker) {
          attacker.coins += 10;
        }
        broadcast(currentRoom, {
          type: "kb_hit_applied",
          attacker_id: id,
          victim_id: victimId,
          fragility: victim.fragility,
          frag_delta: fragDelta,
          power,
          dir_x: dirX,
          dir_y: dirY,
        });
        broadcast(currentRoom, {
          type: "kb_stats_updated",
          players: serializeKbStats(currentRoom),
        });
        break;
      }

      case "kb_ko": {
        if (!currentRoom || currentRoom.mode !== "knockback" || !currentRoom.kb) return;
        if (currentRoom.phase !== "playing") return;
        const victimId = typeof msg.victim_id === "string" ? msg.victim_id : "";
        const victim = currentRoom.kb.players.get(victimId);
        if (!victim || !victim.alive) return;
        const nowMs = Date.now();
        victim.lives = Math.max(0, victim.lives - 1);
        let attackerId = null;
        let attackerKills = 0;
        let attackerCoins = 0;
        let attackerFragility = 0;
        if (
          victim.lastAttackerId &&
          victim.lastAttackerId !== victimId &&
          nowMs - victim.lastHitAt <= KB_KO_CREDIT_WINDOW_MS
        ) {
          const attacker = currentRoom.kb.players.get(victim.lastAttackerId);
          if (attacker) {
            attackerId = victim.lastAttackerId;
            attacker.kills += 1;
            attacker.coins += 100;
            attacker.fragility *= 0.5;
            attackerKills = attacker.kills;
            attackerCoins = attacker.coins;
            attackerFragility = attacker.fragility;
          }
        }
        victim.lastAttackerId = null;
        victim.lastHitAt = 0;
        if (victim.lives > 0) {
          victim.fragility *= 0.5;
          victim.invulnUntil = nowMs + KB_RESPAWN_INVULN_MS;
        } else {
          victim.alive = false;
        }
        broadcast(currentRoom, {
          type: "kb_ko_applied",
          victim_id: victimId,
          attacker_id: attackerId,
          victim_lives: victim.lives,
          victim_alive: victim.alive,
          victim_fragility: victim.fragility,
          attacker_kills: attackerKills,
          attacker_coins: attackerCoins,
          attacker_fragility: attackerFragility,
        });
        broadcast(currentRoom, {
          type: "kb_stats_updated",
          players: serializeKbStats(currentRoom),
        });
        if (currentRoom.kb.initialPlayerCount >= 2) {
          let living = 0;
          for (const st of currentRoom.kb.players.values()) {
            if (st.alive) living += 1;
          }
          if (living <= 1) {
            endKnockbackRoom(currentRoom);
          }
        }
        break;
      }

      case "kb_upgrade": {
        if (!currentRoom || currentRoom.mode !== "knockback" || !currentRoom.kb) return;
        if (currentRoom.phase !== "playing") return;
        const branch = typeof msg.branch === "string" ? msg.branch : "";
        const costs = KB_UPGRADE_COSTS[branch];
        if (!costs) return;
        const st = currentRoom.kb.players.get(id);
        if (!st) return;
        const curLevel = st.upgrades[branch] || 1;
        if (curLevel >= KB_MAX_UPGRADE_LEVEL) return;
        const cost = costs[curLevel - 1];
        if (st.coins < cost) return;
        st.coins -= cost;
        st.upgrades[branch] = curLevel + 1;
        broadcast(currentRoom, {
          type: "kb_stats_updated",
          players: serializeKbStats(currentRoom),
        });
        break;
      }

      case "farm_water_refill": {
        if (!currentRoom || currentRoom.mode !== "farmchain" || !currentRoom.farm) return;
        if (currentRoom.phase !== "playing") return;
        currentRoom.farm.water = currentRoom.farm.water_max;
        broadcast(currentRoom, {
          type: "farm_hud_updated",
          ...serializeFarmHud(currentRoom),
        });
        break;
      }

      case "farm_plot_plant": {
        if (!currentRoom || currentRoom.mode !== "farmchain" || !currentRoom.farm) return;
        if (currentRoom.phase !== "playing") return;
        const plotIdx = Math.floor(Number(msg.plot_idx));
        const cropId = typeof msg.crop_id === "string" ? msg.crop_id : "";
        const crop = FARM_CROPS[cropId];
        if (!Number.isInteger(plotIdx) || plotIdx < 0 || plotIdx >= FARM_PLOT_COUNT) return;
        if (!crop) return;
        const farm = currentRoom.farm;
        if (!farm.unlocked_crops.includes(cropId)) return;
        const plot = farm.plots[plotIdx];
        if (!plot || plot.state !== "empty") return;
        if (farm.money < crop.seed || farm.water < crop.water) return;
        farm.money -= crop.seed;
        farm.water -= crop.water;
        const nowMs = Date.now();
        const growMult = Math.max(0.25, 1 - 0.12 * (farm.upgrades.growth_speed - 1));
        plot.state = "growing";
        plot.crop_id = cropId;
        plot.planted_at_ms = nowMs;
        plot.ready_at_ms = nowMs + Math.round(crop.grow * growMult * 1000);
        broadcast(currentRoom, {
          type: "farm_plot_updated",
          plot_idx: plotIdx,
          plot: { ...plot },
        });
        broadcast(currentRoom, {
          type: "farm_hud_updated",
          ...serializeFarmHud(currentRoom),
        });
        break;
      }

      case "farm_plot_harvest": {
        if (!currentRoom || currentRoom.mode !== "farmchain" || !currentRoom.farm) return;
        if (currentRoom.phase !== "playing") return;
        const plotIdx = Math.floor(Number(msg.plot_idx));
        if (!Number.isInteger(plotIdx) || plotIdx < 0 || plotIdx >= FARM_PLOT_COUNT) return;
        const farm = currentRoom.farm;
        const plot = farm.plots[plotIdx];
        if (!plot || plot.state !== "growing") return;
        if (Date.now() < plot.ready_at_ms) return;
        const crop = FARM_CROPS[plot.crop_id];
        if (!crop) return;
        farm.harvested_bag[plot.crop_id] = (farm.harvested_bag[plot.crop_id] || 0) + 1;
        farm.total_harvested += 1;
        farm.research += crop.research_gain;
        if (!farm.contributions.has(id)) {
          farm.contributions.set(id, { harvests: 0, sold_value: 0 });
        }
        farm.contributions.get(id).harvests += 1;
        const cleared = makeEmptyPlot();
        farm.plots[plotIdx] = cleared;
        broadcast(currentRoom, {
          type: "farm_plot_updated",
          plot_idx: plotIdx,
          plot: { ...cleared },
        });
        broadcast(currentRoom, {
          type: "farm_hud_updated",
          ...serializeFarmHud(currentRoom),
        });
        break;
      }

      case "farm_sell_all": {
        if (!currentRoom || currentRoom.mode !== "farmchain" || !currentRoom.farm) return;
        if (currentRoom.phase !== "playing") return;
        const farm = currentRoom.farm;
        let rawSum = 0;
        for (const [cropId, count] of Object.entries(farm.harvested_bag)) {
          const crop = FARM_CROPS[cropId];
          const qty = Math.max(0, Math.floor(Number(count) || 0));
          if (crop && qty > 0) {
            rawSum += crop.sell * qty;
          }
        }
        if (rawSum <= 0) return;
        const sellMult = 1 + 0.25 * (farm.upgrades.sell_mult - 1);
        const totalValue = Math.round(rawSum * sellMult);
        farm.money += totalValue;
        farm.harvested_bag = {};
        if (!farm.contributions.has(id)) {
          farm.contributions.set(id, { harvests: 0, sold_value: 0 });
        }
        farm.contributions.get(id).sold_value += totalValue;
        broadcast(currentRoom, {
          type: "farm_hud_updated",
          ...serializeFarmHud(currentRoom),
        });
        break;
      }

      case "farm_research_unlock": {
        if (!currentRoom || currentRoom.mode !== "farmchain" || !currentRoom.farm) return;
        if (currentRoom.phase !== "playing") return;
        const cropId = typeof msg.crop_id === "string" ? msg.crop_id : "";
        const crop = FARM_CROPS[cropId];
        if (!crop) return;
        const farm = currentRoom.farm;
        if (farm.unlocked_crops.includes(cropId)) return;
        if (farm.research < crop.research_cost) return;
        farm.research -= crop.research_cost;
        farm.unlocked_crops.push(cropId);
        broadcast(currentRoom, {
          type: "farm_hud_updated",
          ...serializeFarmHud(currentRoom),
        });
        break;
      }

      case "farm_upgrade_buy": {
        if (!currentRoom || currentRoom.mode !== "farmchain" || !currentRoom.farm) return;
        if (currentRoom.phase !== "playing") return;
        const branch = typeof msg.branch === "string" ? msg.branch : "";
        const costs = FARM_UPGRADE_COSTS[branch];
        if (!costs) return;
        const farm = currentRoom.farm;
        const curLevel = farm.upgrades[branch] || 1;
        if (curLevel >= FARM_MAX_UPGRADE_LEVEL) return;
        const cost = costs[curLevel - 1];
        if (farm.money < cost) return;
        farm.money -= cost;
        farm.upgrades[branch] = curLevel + 1;
        if (branch === "water_tank") {
          farm.water_max += 15;
          farm.water = Math.min(farm.water_max, farm.water + 15);
        }
        broadcast(currentRoom, {
          type: "farm_hud_updated",
          ...serializeFarmHud(currentRoom),
        });
        break;
      }

      case "star_collected": {
        if (!currentRoom) return;
        broadcast(
          currentRoom,
          { type: "star_collected", star_id: Number(msg.star_id) || -1 },
          id
        );
        break;
      }

      case "summit_reached": {
        if (!currentRoom) return;
        const p = currentRoom.players.get(id);
        if (!p) return;
        broadcast(currentRoom, {
          type: "player_finished",
          id,
          name: p.name,
          color_index: p.colorIndex,
          time_sec: Number(msg.time_sec) || 0,
          stars: Math.max(0, Math.round(Number(msg.stars) || 0)),
        });
        break;
      }
    }
  });

  function leaveCurrentRoom() {
    if (!currentRoom) return;
    currentRoom.players.delete(id);
    if (currentRoom.dig) {
      currentRoom.dig.stats.delete(id);
    }
    if (currentRoom.kb) {
      currentRoom.kb.players.delete(id);
    }
    if (currentRoom.farm) {
      currentRoom.farm.contributions.delete(id);
    }
    if (currentRoom.players.size === 0) {
      if (currentRoom.endTimer) {
        clearTimeout(currentRoom.endTimer);
        currentRoom.endTimer = null;
      }
      rooms.delete(currentRoom.code);
    } else {
      if (currentRoom.hostId === id) {
        currentRoom.hostId = currentRoom.players.keys().next().value;
      }
      broadcast(currentRoom, {
        type: "room_state",
        ...serializeRoomMeta(currentRoom),
        players: serializePlayers(currentRoom),
      });
    }
    currentRoom = null;
  }

  ws.on("close", leaveCurrentRoom);
  ws.on("error", leaveCurrentRoom);
});

server.listen(PORT, "0.0.0.0", () => {
  console.log(`Sky Hopper / Dig It Up / Knockback / Farmchain relay listening on ws://0.0.0.0:${PORT}`);
});
