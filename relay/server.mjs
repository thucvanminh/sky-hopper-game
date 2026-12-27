import http from "node:http";
import { randomUUID } from "node:crypto";
import { WebSocketServer } from "ws";

const PORT = Number(process.env.PORT || 8080);
const MAX_PLAYERS = 4;
const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // excludes O/0/I/1
const VALID_MODES = new Set(["dont_look_down", "dig_it_up"]);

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
    duration_sec: room.durationSec,
    phase: room.phase,
    started_at: room.startedAt,
    ends_at: room.endsAt,
  };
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
  return Math.max(10, Math.min(3600, Math.floor(n)));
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
  res.end("Sky Hopper / Dig It Up WebSocket Relay is running.\n");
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
            message: "Please choose either dont_look_down or dig_it_up.",
          });
          return;
        }
        if (currentRoom) leaveCurrentRoom();
        const code = makeCode();
        const room = {
          code,
          hostId: id,
          mode,
          durationSec: cleanDuration(msg.duration_sec),
          phase: "lobby",
          started: false,
          startedAt: null,
          endsAt: null,
          endTimer: null,
          seed: Math.floor(Math.random() * 9000000) + 100000,
          players: new Map(),
          dig: null,
        };
        if (mode === "dig_it_up") {
          initDigState(room);
        }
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
        rooms.set(code, room);
        currentRoom = room;
        send(ws, {
          type: "room_created",
          code,
          ...serializeRoomMeta(room),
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
        if (mode === "dig_it_up") {
          initDigState(currentRoom);
        } else {
          currentRoom.dig = null;
        }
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
        currentRoom = room;
        const players = serializePlayers(room);
        send(ws, {
          type: "room_joined",
          code,
          is_host: id === room.hostId,
          ...serializeRoomMeta(room),
          players,
        });
        broadcast(room, {
          type: "room_state",
          ...serializeRoomMeta(room),
          players,
        }, id);
        if (room.started) {
          send(ws, {
            type: "game_started",
            seed: room.seed,
            ...serializeRoomMeta(room),
          });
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
        if (currentRoom.mode === "dig_it_up") {
          currentRoom.endsAt = nowMs + currentRoom.durationSec * 1000;
          initDigState(currentRoom);
          if (currentRoom.endTimer) clearTimeout(currentRoom.endTimer);
          const roomRef = currentRoom;
          currentRoom.endTimer = setTimeout(() => endDigRoom(roomRef), currentRoom.durationSec * 1000);
        } else {
          currentRoom.endsAt = null;
        }
        broadcast(currentRoom, {
          type: "game_started",
          seed: currentRoom.seed,
          ...serializeRoomMeta(currentRoom),
        });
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
  console.log(`Sky Hopper / Dig It Up relay listening on ws://0.0.0.0:${PORT}`);
});
