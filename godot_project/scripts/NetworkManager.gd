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
signal kb_shot_received(shooter_id: String, data: Dictionary)
signal kb_hit_applied(data: Dictionary)
signal kb_ko_applied(data: Dictionary)
signal kb_stats_updated(players_stats: Array)
signal farm_state_synced(state: Dictionary)
signal farm_plot_updated(plot_idx: int, plot_data: Dictionary)
signal farm_hud_updated(state: Dictionary)
signal game_ended(mode: String, leaderboard: Array)
signal connection_error(message: String)

const DEFAULT_RELAY_URL := "wss://sky-hopper-relay.onrender.com"
const QuestionBankScript := preload("res://scripts/quiz/QuestionBank.gd")

var relay_url: String = DEFAULT_RELAY_URL
var socket: WebSocketPeer = WebSocketPeer.new()
var _connected: bool = false
var _pending_action: Dictionary = {}

func _ready() -> void:
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('relay') || ''")
		if typeof(q) == TYPE_STRING and q != "":
			relay_url = q

var _connected_url: String = ""

func set_relay_url(url: String) -> void:
	var clean := url.strip_edges()
	if clean != relay_url:
		relay_url = clean
		if _connected_url != "" and _connected_url != relay_url:
			disconnect_relay()

func is_socket_open() -> bool:
	return _connected and socket.get_ready_state() == WebSocketPeer.STATE_OPEN

func pre_connect() -> void:
	if relay_url == "":
		return
	var st := socket.get_ready_state()
	if _connected_url == relay_url and (st == WebSocketPeer.STATE_OPEN or st == WebSocketPeer.STATE_CONNECTING):
		return
	socket = WebSocketPeer.new()
	_connected = false
	_connected_url = relay_url
	var err := socket.connect_to_url(relay_url)
	if err != OK:
		_connected_url = ""

func connect_and_send(action: Dictionary) -> void:
	_pending_action = action
	if is_socket_open() and _connected_url == relay_url:
		_send_json(action)
		_pending_action = {}
		return
	if _connected_url == relay_url and socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		return
	socket = WebSocketPeer.new()
	_connected = false
	_connected_url = relay_url
	var err := socket.connect_to_url(relay_url)
	if err != OK:
		_connected_url = ""
		connection_error.emit("Could not connect to server: %s" % relay_url)
		_pending_action = {}

func disconnect_relay() -> void:
	_pending_action = {}
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN or socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		socket.close()
	_connected = false
	_connected_url = ""

func create_room(
	player_name: String,
	color_index: int,
	mode: String,
	duration_sec: int = 300,
	lives: int = 5,
	play_style: String = "play",
	questions: Array = [],
	energy_per_question: float = 35.0
) -> void:
	connect_and_send({
		"type": "create_room",
		"name": player_name,
		"color_index": color_index,
		"mode": mode,
		"duration_sec": duration_sec,
		"lives": lives,
		"play_style": play_style,
		"questions": questions,
		"energy_per_question": energy_per_question,
	})

func join_room(code: String, player_name: String, color_index: int) -> void:
	connect_and_send({
		"type": "join_room",
		"code": code.strip_edges().to_upper(),
		"name": player_name,
		"color_index": color_index,
	})

func set_room_mode(mode: String, duration_sec: int = 300, lives: int = 5) -> void:
	if is_socket_open() and GameState.is_host and GameState.room_code != "":
		_send_json({
			"type": "set_mode",
			"mode": mode,
			"duration_sec": duration_sec,
			"lives": lives,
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

# Knockback senders
func send_kb_shot(x: float, y: float, vx: float, vy: float, frag: float, power: float) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "kb_shot",
			"x": snappedf(x, 0.5),
			"y": snappedf(y, 0.5),
			"vx": snappedf(vx, 0.5),
			"vy": snappedf(vy, 0.5),
			"frag": snappedf(frag, 0.1),
			"power": snappedf(power, 0.5),
		})

func send_kb_hit(victim_id: String, frag_delta: float, power: float, dir_x: float, dir_y: float) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "kb_hit",
			"victim_id": victim_id,
			"frag_delta": snappedf(frag_delta, 0.1),
			"power": snappedf(power, 0.5),
			"dir_x": snappedf(dir_x, 0.001),
			"dir_y": snappedf(dir_y, 0.001),
		})

func send_kb_ko(victim_id: String) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "kb_ko",
			"victim_id": victim_id,
		})

func send_kb_upgrade(branch: String) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "kb_upgrade",
			"branch": branch,
		})

# Farmchain Co-op senders
func send_farm_water_refill() -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({ "type": "farm_water_refill" })

func send_farm_plot_plant(plot_idx: int, crop_id: String) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "farm_plot_plant",
			"plot_idx": plot_idx,
			"crop_id": crop_id,
		})

func send_farm_plot_harvest(plot_idx: int) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "farm_plot_harvest",
			"plot_idx": plot_idx,
		})

func send_farm_sell_all() -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({ "type": "farm_sell_all" })

func send_farm_research_unlock(crop_id: String) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "farm_research_unlock",
			"crop_id": crop_id,
		})

func send_farm_upgrade_buy(branch: String) -> void:
	if is_socket_open() and GameState.is_multiplayer:
		_send_json({
			"type": "farm_upgrade_buy",
			"branch": branch,
		})

func _send_json(payload: Dictionary) -> void:
	socket.send_text(JSON.stringify(payload))

func _process(_delta: float) -> void:
	var st := socket.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		if _connected:
			_connected = false
			_connected_url = ""
			disconnected_from_relay.emit()
		elif _connected_url != "":
			_connected_url = ""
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
	if msg.has("lives"):
		GameState.match_lives = int(msg.get("lives", 5))
	if msg.has("play_style"):
		var ps: String = str(msg.get("play_style", GameState.PLAY_STYLE_PLAY))
		GameState.play_style = GameState.PLAY_STYLE_LEARN if ps == GameState.PLAY_STYLE_LEARN else GameState.PLAY_STYLE_PLAY
	if msg.has("energy_per_question"):
		GameState.energy_per_question = clampf(float(msg.get("energy_per_question", GameState.ENERGY_PER_QUESTION_DEFAULT)), 5.0, 500.0)
	if msg.has("questions") and typeof(msg.get("questions")) == TYPE_ARRAY:
		GameState.question_bank = QuestionBankScript.sanitize_questions(msg.get("questions"))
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
		"kb_shot":
			var sid := str(msg.get("id", ""))
			if sid != "" and sid != GameState.local_player_id:
				kb_shot_received.emit(sid, msg)
		"kb_hit_applied":
			kb_hit_applied.emit(msg)
		"kb_ko_applied":
			kb_ko_applied.emit(msg)
		"kb_stats_updated":
			kb_stats_updated.emit(msg.get("players", []))
		"farm_state_sync":
			farm_state_synced.emit(msg)
		"farm_plot_updated":
			farm_plot_updated.emit(int(msg.get("plot_idx", -1)), msg.get("plot", {}))
		"farm_hud_updated":
			farm_hud_updated.emit(msg)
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
