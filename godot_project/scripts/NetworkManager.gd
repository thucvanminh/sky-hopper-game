extends Node

## Lightweight WebSocket relay client (works natively in Godot 4.3 HTML5!).
## Supports both Don't Look Down and Dig It Up modes.

signal connected_to_relay()
signal disconnected_from_relay()
signal room_created(code: String)
signal room_updated(players: Array)
signal room_meta_updated(mode: String, duration_sec: int, phase: String)
signal game_started(seed: int)
signal remote_state(player_id: String, data: Dictionary)
signal player_finished(player_id: String, name: String, color_index: int, time_sec: float, stars: int)
signal star_picked(star_id: int)
signal dig_block_updated(gx: int, gy: int, hp: int, max_hp: int)
signal dig_block_broken(gx: int, gy: int, tier: int, breaker_id: String)
signal dig_leaderboard_updated(entries: Array)
signal game_ended(mode: String, leaderboard: Array)
signal connection_error(message: String)

const DEFAULT_RELAY_URL := "wss://sky-hopper-relay.onrender.com"

var relay_url: String = DEFAULT_RELAY_URL
var socket: WebSocketPeer = WebSocketPeer.new()
var _connected: bool = false
var _pending_action: Dictionary = {}

func _ready() -> void:
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('relay') || ''")
		if typeof(q) == TYPE_STRING and q != "":
			relay_url = q

func set_relay_url(url: String) -> void:
	relay_url = url.strip_edges()

func is_socket_open() -> bool:
	return _connected and socket.get_ready_state() == WebSocketPeer.STATE_OPEN

func connect_and_send(action: Dictionary) -> void:
	_pending_action = action
	if is_socket_open():
		_send_json(action)
		_pending_action = {}
		return
	socket = WebSocketPeer.new()
	var err := socket.connect_to_url(relay_url)
	if err != OK:
		connection_error.emit("Could not connect to server: %s" % relay_url)
		_pending_action = {}

func disconnect_relay() -> void:
	_pending_action = {}
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN or socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		socket.close()
	_connected = false

func create_room(player_name: String, color_index: int, mode: String, duration_sec: int = 300) -> void:
	connect_and_send({
		"type": "create_room",
		"name": player_name,
		"color_index": color_index,
		"mode": mode,
		"duration_sec": duration_sec,
	})

func join_room(code: String, player_name: String, color_index: int) -> void:
	connect_and_send({
		"type": "join_room",
		"code": code.strip_edges().to_upper(),
		"name": player_name,
		"color_index": color_index,
	})

func set_room_mode(mode: String, duration_sec: int = 300) -> void:
	if is_socket_open() and GameState.is_host and GameState.room_code != "":
		_send_json({
			"type": "set_mode",
			"mode": mode,
			"duration_sec": duration_sec,
		})

func update_profile(player_name: String, color_index: int) -> void:
	if is_socket_open() and GameState.room_code != "":
		_send_json({
			"type": "set_profile",
			"name": player_name,
			"color_index": color_index,
		})

func start_game(seed_val: int) -> void:
	if is_socket_open() and GameState.is_host:
		_send_json({
			"type": "start_game",
			"seed": seed_val,
		})

func send_state(
	x: float,
	y: float,
	facing: int,
	alt: int,
	stars: int,
	sq_x: float,
	sq_y: float,
	anim_frame: int = 0,
	location: String = "mine",
	pickaxe_tier: int = 0
) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "player_state",
			"x": snappedf(x, 0.5),
			"y": snappedf(y, 0.5),
			"facing": facing,
			"alt": alt,
			"stars": stars,
			"sq_x": snappedf(sq_x, 0.01),
			"sq_y": snappedf(sq_y, 0.01),
			"frame": anim_frame,
			"location": location,
			"pickaxe_tier": pickaxe_tier,
		})

func send_dig_block_hit(gx: int, gy: int, tier: int, max_hp: int, damage: int) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "dig_block_hit",
			"gx": gx,
			"gy": gy,
			"tier": tier,
			"max_hp": max_hp,
			"damage": damage,
		})

func send_dig_stats(cash: int, pickaxe_tier: int, total_blocks_mined: int, location: String) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "dig_player_stats",
			"cash": cash,
			"pickaxe_tier": pickaxe_tier,
			"total_blocks_mined": total_blocks_mined,
			"location": location,
		})

func send_star_collected(star_id: int) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({ "type": "star_collected", "star_id": star_id })

func send_summit_reached(time_sec: float, stars: int) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "summit_reached",
			"time_sec": snappedf(time_sec, 0.01),
			"stars": stars,
		})

func _send_json(payload: Dictionary) -> void:
	socket.send_text(JSON.stringify(payload))

func _process(_delta: float) -> void:
	var st := socket.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		if _connected:
			_connected = false
			disconnected_from_relay.emit()
		return

	socket.poll()
	st = socket.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _connected:
			_connected = true
			connected_to_relay.emit()
			if not _pending_action.is_empty():
				_send_json(_pending_action)
				_pending_action = {}
		while socket.get_available_packet_count() > 0:
			var raw := socket.get_packet().get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(raw)
			if typeof(parsed) == TYPE_DICTIONARY:
				_handle_message(parsed)

func _sync_room_meta(msg: Dictionary) -> void:
	if msg.has("mode"):
		var m := str(msg.get("mode", GameState.MODE_DONT_LOOK_DOWN))
		if GameState.is_valid_mode(m):
			GameState.game_mode = m
	if msg.has("duration_sec"):
		GameState.match_duration_sec = int(msg.get("duration_sec", 300))
	if msg.has("phase"):
		GameState.room_phase = str(msg.get("phase", "lobby"))
	if msg.has("ends_at") and msg.get("ends_at") != null:
		GameState.match_ends_at_ms = int(msg.get("ends_at", 0))
	room_meta_updated.emit(GameState.game_mode, GameState.match_duration_sec, GameState.room_phase)

func _handle_message(msg: Dictionary) -> void:
	var kind := str(msg.get("type", ""))
	match kind:
		"welcome":
			GameState.local_player_id = str(msg.get("id", ""))
		"room_created":
			GameState.is_multiplayer = true
			GameState.is_host = true
			GameState.room_code = str(msg.get("code", ""))
			GameState.room_players = msg.get("players", [])
			_sync_room_meta(msg)
			room_created.emit(GameState.room_code)
			room_updated.emit(GameState.room_players)
		"room_joined":
			GameState.is_multiplayer = true
			GameState.is_host = bool(msg.get("is_host", false))
			GameState.room_code = str(msg.get("code", ""))
			GameState.room_players = msg.get("players", [])
			_sync_room_meta(msg)
			room_updated.emit(GameState.room_players)
		"room_state":
			GameState.room_players = msg.get("players", [])
			var my_id := GameState.local_player_id
			for p in GameState.room_players:
				if str(p.get("id", "")) == my_id:
					GameState.is_host = bool(p.get("is_host", false))
			_sync_room_meta(msg)
			room_updated.emit(GameState.room_players)
		"game_started":
			GameState.course_seed = int(msg.get("seed", 20261223))
			_sync_room_meta(msg)
			game_started.emit(GameState.course_seed)
		"player_state":
			var pid := str(msg.get("id", ""))
			if pid != "" and pid != GameState.local_player_id:
				remote_state.emit(pid, msg)
		"star_collected":
			star_picked.emit(int(msg.get("star_id", -1)))
		"dig_block_update":
			dig_block_updated.emit(
				int(msg.get("gx", 0)),
				int(msg.get("gy", 0)),
				int(msg.get("hp", 0)),
				int(msg.get("max_hp", 1))
			)
		"dig_block_broken":
			dig_block_broken.emit(
				int(msg.get("gx", 0)),
				int(msg.get("gy", 0)),
				int(msg.get("tier", 0)),
				str(msg.get("breaker_id", ""))
			)
		"dig_leaderboard":
			dig_leaderboard_updated.emit(msg.get("entries", []))
		"game_ended":
			GameState.room_phase = "ended"
			game_ended.emit(str(msg.get("mode", GameState.game_mode)), msg.get("leaderboard", []))
		"player_finished":
			player_finished.emit(
				str(msg.get("id", "")),
				str(msg.get("name", "Player")),
				int(msg.get("color_index", 0)),
				float(msg.get("time_sec", 0.0)),
				int(msg.get("stars", 0))
			)
		"error":
			connection_error.emit(str(msg.get("message", "Room connection error.")))
