extends Node2D

## Main playable scene for Dig It Up (40x80 mine, deterministic seed, Hold H 3s -> Home Hub,
## 8-tier blocks & pickaxes, escalating upgrades, juicy particles/shake/lighting/audio,
## and Ghost Mode multiplayer via relay).

const Config = preload("res://scripts/dig/DigConfig.gd")
const DigEngine = preload("res://scripts/dig/DigEngine.gd")
const DigMap = preload("res://scripts/dig/DigMapGenerator.gd")

const PLAYER_HALF_W: float = 11.0
const PLAYER_HALF_H: float = 12.0
const GRAVITY: float = 980.0
const BASE_MOVE_SPEED: float = 195.0
const BASE_JUMP_VEL: float = -410.0

const STRATA_NAMES: Array[String] = [
	"TOPSOIL MEADOW",
	"STONE STRATUM",
	"COAL VEIN",
	"IRON DEEP",
	"SILVER CAVERN",
	"GOLD SANCTUM",
	"DIAMOND CORE",
	"NETHERITE ABYSS",
]

const STRATA_BG_COLORS: Array[Color] = [
	Color("#2c221d"), # Dirt
	Color("#242834"), # Stone
	Color("#191b24"), # Coal
	Color("#282120"), # Iron
	Color("#1f2836"), # Silver
	Color("#2b2416"), # Gold
	Color("#142836"), # Diamond
	Color("#221430"), # Netherite
]

@onready var hud: CanvasLayer = $DigHUD
@onready var camera: Camera2D = $Camera2D

var _block_textures: Array[Texture2D] = []
var _crack_textures: Array[Texture2D] = []
var _pickaxe_textures: Array[Texture2D] = []

var _world_data: Dictionary = {}
var _blocks: Dictionary = {} # "gx,gy" -> { tier, hp, max_hp }
var _player_state: Dictionary = {}
var _phase: String = "playing"
var _remaining_sec: float = 300.0
var _local_end_ms: int = 0

# Local physics & juice state
var _pos: Vector2 = Vector2.ZERO
var _vel: Vector2 = Vector2.ZERO
var _on_floor: bool = false
var _was_on_floor: bool = false
var _facing: int = 1
var _anim_time: float = 0.0
var _anim_frame: int = 0
var _swing_anim: float = 0.0
var _sq_x: float = 1.0
var _sq_y: float = 1.0
var _hovered_tile: Vector2i = Vector2i(-1, -1)
var _last_stratum: int = -1

# Visual polish: screen shake, hit flash, pixel particles, floating text, ambient dust
var _shake_amount: float = 0.0
var _block_flashes: Dictionary = {} # "gx,gy" -> float (0..1)
var _particles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _dust_motes: Array[Dictionary] = []
var _cloud_time: float = 0.0

# Sprite nodes
var _player_sprite: Sprite2D
var _player_name_label: Label
var _pickaxe_sprite: Sprite2D
var _remote_nodes: Dictionary = {} # id -> { root, sprite, pick, lbl, target }
var _net_timer: float = 0.0
var _stats_dirty: bool = true
var _leaderboard: Array = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_load_textures()

	_world_data = DigMap.generate(GameState.course_seed)
	_blocks = _world_data["blocks"]
	_player_state = DigEngine.create_player_state(GameState.local_player_id, GameState.player_name, GameState.color_index)

	var spawn_gx: int = Config.MAP_WIDTH / 2
	_pos = Vector2((float(spawn_gx) + 0.5) * Config.TILE_SIZE, -PLAYER_HALF_H - 2.0)

	_remaining_sec = float(GameState.match_duration_sec)
	_local_end_ms = Time.get_ticks_msec() + GameState.match_duration_sec * 1000

	_seed_ambient_dust()
	_build_local_player_visual()
	_connect_hud()
	_connect_network()

	camera.position = _pos
	camera.zoom = Vector2(1.89, 1.89)

	if not GameState.is_multiplayer:
		_leaderboard = [{
			"id": _player_state["id"],
			"name": _player_state["name"],
			"color_index": _player_state["color_index"],
			"cash": 0,
			"pickaxe_tier": Config.STARTING_PICKAXE_TIER,
			"total_blocks_mined": 0,
			"location": "mine",
		}]
		hud.update_leaderboard(_leaderboard)

	_refresh_shop()
	var quiz_scene: PackedScene = preload("res://scenes/QuizOverlay.tscn")
	add_child(quiz_scene.instantiate())
	hud.show_banner("DIG IT UP!  •  START WITH STONE PICKAXE", Color("#ffe066"), 2.8)
	queue_redraw()

func _load_textures() -> void:
	for t in range(Config.TIER_COUNT):
		_block_textures.append(load("res://assets/sprites/dig_block_%d.png" % t) as Texture2D)
		_pickaxe_textures.append(load("res://assets/sprites/dig_pickaxe_%d.png" % t) as Texture2D)
	for lv in [1, 2, 3]:
		_crack_textures.append(load("res://assets/sprites/dig_crack_%d.png" % lv) as Texture2D)

func _seed_ambient_dust() -> void:
	_dust_motes.clear()
	for _i in range(28):
		_dust_motes.append({
			"offset": Vector2(_rng.randf_range(-420.0, 420.0), _rng.randf_range(-240.0, 240.0)),
			"phase": _rng.randf_range(0.0, TAU),
			"speed": _rng.randf_range(0.5, 1.4),
			"size": _rng.randf_range(2.0, 4.0),
		})

func _build_local_player_visual() -> void:
	_player_sprite = Sprite2D.new()
	_player_sprite.texture = GameState.get_character_texture(GameState.color_index)
	_player_sprite.hframes = 6
	_player_sprite.scale = Vector2(0.28, 0.28)
	_player_sprite.position = Vector2(0, -2)
	add_child(_player_sprite)

	_pickaxe_sprite = Sprite2D.new()
	_pickaxe_sprite.texture = _pickaxe_textures[Config.STARTING_PICKAXE_TIER]
	_pickaxe_sprite.scale = Vector2(1.12, 1.12)
	_pickaxe_sprite.offset = Vector2(24.0, -14.0)
	_player_sprite.add_child(_pickaxe_sprite)

	_player_name_label = _make_name_label(GameState.player_name, GameState.color_index)
	_player_name_label.position = _pos + Vector2(-50.0, -34.0)
	add_child(_player_name_label)

func _make_name_label(p_name: String, c_idx: int) -> Label:
	var lbl := Label.new()
	lbl.text = p_name
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(100, 0)
	lbl.z_index = 4
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", GameState.get_color(c_idx).lightened(0.35))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12, 0.95))
	lbl.add_theme_constant_override("outline_size", 4)
	return lbl

func _connect_hud() -> void:
	hud.lobby_requested.connect(func():
		NetworkManager.disconnect_relay()
		get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
	)
	hud.replay_requested.connect(func():
		if not GameState.is_multiplayer:
			GameState.reset_to_solo()
			get_tree().change_scene_to_file("res://scenes/DigWorld.tscn")
		else:
			NetworkManager.disconnect_relay()
			get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
	)
	hud.drop_block_requested.connect(func(tier: int, qty: int):
		var res := DigEngine.discard_blocks(_player_state, tier, qty, _phase)
		if bool(res["ok"]):
			AudioManager.play_drop()
			_spawn_particles(_pos + Vector2(float(_facing) * 18.0, -8.0), Config.BLOCK_COLORS[tier], 8, 120.0)
			_spawn_popup(_pos + Vector2(0, -28), "-%d %s" % [int(res["quantity"]), Config.get_block_name(tier)], Color("#ff9d9d"))
			_refresh_shop()
			_stats_dirty = true
	)
	var shop: DigHomeShop = hud.home_shop
	shop.return_to_mine_requested.connect(_on_return_to_mine)
	shop.sell_all_tier_requested.connect(func(tier: int):
		var qty: int = int(_player_state["inventory"][tier])
		var res := DigEngine.sell_blocks(_player_state, tier, qty, _phase)
		if bool(res["ok"]):
			AudioManager.play_sell()
		_after_shop_action(res, "Sold %d %s for $%d!" % [qty, Config.get_block_name(tier), int(res.get("payout", 0))])
	)
	shop.sell_excess_requested.connect(func(tier: int):
		var res := DigEngine.sell_excess_keep_10(_player_state, tier, _phase)
		if bool(res["ok"]):
			AudioManager.play_sell()
		_after_shop_action(res, "Sold excess %d %s (kept 10) for $%d!" % [int(res.get("quantity", 0)), Config.get_block_name(tier), int(res.get("payout", 0))])
	)
	shop.sell_all_requested.connect(func(keep_next: bool):
		var res := DigEngine.sell_all_blocks(_player_state, keep_next, _phase)
		if bool(res["ok"]) and int(res.get("quantity", 0)) > 0:
			AudioManager.play_sell()
		var note := " (kept up to 10 for next pickaxe)" if keep_next else ""
		_after_shop_action(res, "Sold %d blocks%s for $%d!" % [int(res.get("quantity", 0)), note, int(res.get("payout", 0))])
	)
	shop.craft_pickaxe_requested.connect(func(target_tier: int):
		var res := DigEngine.craft_pickaxe(_player_state, target_tier, _phase)
		if bool(res["ok"]):
			_pickaxe_sprite.texture = _pickaxe_textures[target_tier]
			AudioManager.play_upgrade()
			hud.show_banner("CRAFTED %s!" % Config.get_pickaxe_name(target_tier).to_upper(), Color("#7bf2ff"), 2.4)
		_after_shop_action(res, "Crafted %s!" % Config.get_pickaxe_name(target_tier))
	)
	shop.buy_upgrade_requested.connect(func(uid: String):
		var res := DigEngine.buy_upgrade(_player_state, uid, _phase)
		if bool(res["ok"]):
			AudioManager.play_upgrade()
		var info: Dictionary = Config.UPGRADES.get(uid, {})
		_after_shop_action(res, "Upgraded %s to Lv %d!" % [str(info.get("name", uid)), int(res.get("level", 0))])
	)

func _after_shop_action(res: Dictionary, success_msg: String) -> void:
	if bool(res["ok"]):
		hud.home_shop.show_feedback(success_msg, false)
		_stats_dirty = true
	else:
		hud.home_shop.show_feedback("Cannot do that: %s" % str(res.get("error", "ERROR")), true)
	_refresh_shop()

func _refresh_shop() -> void:
	hud.home_shop.refresh(_player_state, _block_textures, _pickaxe_textures)

func _connect_network() -> void:
	NetworkManager.remote_state.connect(_on_remote_state)
	NetworkManager.dig_block_updated.connect(_on_remote_block_updated)
	NetworkManager.dig_block_broken.connect(_on_remote_block_broken)
	NetworkManager.dig_leaderboard_updated.connect(func(entries: Array):
		_leaderboard = entries
		hud.update_leaderboard(entries)
	)
	NetworkManager.game_ended.connect(func(_mode: String, entries: Array):
		_phase = "ended"
		_leaderboard = entries
		hud.show_results(entries)
	)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _player_state.size() > 0:
			DigEngine.cancel_return_hold(_player_state)
			hud.update_return_hold(0.0, false)

func _on_return_to_mine() -> void:
	DigEngine.enter_mine(_player_state, _phase)
	hud.set_shop_visible(false)
	_stats_dirty = true

func _toggle_bag() -> void:
	if _phase != "playing":
		return
	if str(_player_state["location"]) == "home":
		_on_return_to_mine()
	else:
		_player_state["location"] = "home"
		_refresh_shop()
		hud.set_shop_visible(true)
		hud.home_shop.show_feedback("Press B anytime to open/close your Bag & Upgrades!", false)
		_stats_dirty = true

func _spawn_particles(world_pos: Vector2, color: Color, count: int, speed: float = 110.0) -> void:
	for _i in range(count):
		var angle: float = _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(speed * 0.45, speed * 1.15)
		_particles.append({
			"pos": world_pos + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(angle) * spd, sin(angle) * spd - 65.0),
			"life": _rng.randf_range(0.28, 0.58),
			"max_life": 0.58,
			"size": _rng.randf_range(3.0, 6.5),
			"color": color.lightened(_rng.randf_range(-0.12, 0.28)),
		})

func _spawn_popup(world_pos: Vector2, text: String, color: Color) -> void:
	_popups.append({
		"pos": world_pos + Vector2(_rng.randf_range(-8.0, 8.0), -10.0),
		"vel": Vector2(_rng.randf_range(-10.0, 10.0), -42.0),
		"text": text,
		"color": color,
		"life": 0.85,
		"max_life": 0.85,
	})

func _physics_process(delta: float) -> void:
	var now_ms: int = Time.get_ticks_msec()
	_cloud_time += delta

	# Match timer
	if _phase == "playing":
		if GameState.is_multiplayer and GameState.match_ends_at_ms > 0:
			var unix_now_ms: int = int(Time.get_unix_time_from_system() * 1000.0)
			_remaining_sec = maxf(0.0, float(GameState.match_ends_at_ms - unix_now_ms) / 1000.0)
		else:
			_remaining_sec = maxf(0.0, float(_local_end_ms - now_ms) / 1000.0)
			if _remaining_sec <= 0.0:
				_phase = "ended"
				_leaderboard = DigEngine.rank_players([_player_state])
				hud.show_results(_leaderboard)

	var answering_quiz: bool = GameState.is_learn_mode() and GameState.is_answering_quiz
	if _phase == "playing" and not answering_quiz and Input.is_action_just_pressed("toggle_bag"):
		_toggle_bag()

	if _phase == "playing" and str(_player_state["location"]) == "mine":
		_move_local_player(delta)
		if not answering_quiz:
			_update_hovered_tile()
			if Input.is_action_pressed("dig_action"):
				_try_dig_hovered(now_ms)
	hud.update_return_hold(0.0, false)

	# Decay squash/stretch, screen shake, block hit flashes
	_sq_x = lerpf(_sq_x, 1.0, clampf(delta * 14.0, 0.0, 1.0))
	_sq_y = lerpf(_sq_y, 1.0, clampf(delta * 14.0, 0.0, 1.0))
	_shake_amount = maxf(0.0, _shake_amount - delta * 24.0)

	var expired_flashes: Array[String] = []
	for fk in _block_flashes.keys():
		var v: float = float(_block_flashes[fk]) - delta * 7.5
		if v <= 0.0:
			expired_flashes.append(fk)
		else:
			_block_flashes[fk] = v
	for fk in expired_flashes:
		_block_flashes.erase(fk)

	# Update particles
	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		pt["life"] = float(pt["life"]) - delta
		if float(pt["life"]) <= 0.0:
			_particles.remove_at(i)
		else:
			var pv: Vector2 = pt["vel"]
			pv.y += 420.0 * delta
			pt["vel"] = pv
			pt["pos"] = Vector2(pt["pos"]) + pv * delta

	# Update floating popups
	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		pop["life"] = float(pop["life"]) - delta
		if float(pop["life"]) <= 0.0:
			_popups.remove_at(i)
		else:
			pop["pos"] = Vector2(pop["pos"]) + Vector2(pop["vel"]) * delta

	# Visuals & camera with micro shake
	_player_sprite.position = _pos + Vector2(0, -2)
	_player_sprite.scale = Vector2(0.28 * _sq_x, 0.28 * _sq_y)
	_player_sprite.flip_h = _facing < 0
	_player_sprite.frame = _anim_frame
	if _player_name_label:
		_player_name_label.position = _pos + Vector2(-50.0, -34.0)
		_player_name_label.visible = str(_player_state.get("location", "mine")) == "mine"
	# Handle in dig_pickaxe_*.png is drawn diagonally at 45 deg (0.785 rad).
	# Rotate back -0.60 * facing so it stands nearly vertical with a subtle forward lean.
	var rest_rot: float = -0.60 * float(_facing)
	if _swing_anim > 0.0:
		_swing_anim = maxf(0.0, _swing_anim - delta * 6.5)
		var strike: float = sin((1.0 - _swing_anim) * PI) * 1.10
		_pickaxe_sprite.rotation = rest_rot + strike * float(_facing)
	else:
		_pickaxe_sprite.rotation = rest_rot
	_pickaxe_sprite.flip_h = _facing < 0
	_pickaxe_sprite.offset = Vector2(24.0 * float(_facing), -14.0)
	_pickaxe_sprite.position = Vector2(45.0 * float(_facing), 10.0)

	var shake_off := Vector2.ZERO
	if _shake_amount > 0.01:
		shake_off = Vector2(_rng.randf_range(-_shake_amount, _shake_amount), _rng.randf_range(-_shake_amount, _shake_amount))
	camera.position = camera.position.lerp(_pos + Vector2(0, 12), clampf(delta * 8.0, 0.0, 1.0)) + shake_off

	# Check stratum change banner
	var depth_rows: int = maxi(0, int(floor(_pos.y / float(Config.TILE_SIZE))))
	var stratum: int = DigMap.primary_tier_for_row(maxi(1, depth_rows)) if depth_rows >= 1 else -1
	if stratum >= 0 and stratum > _last_stratum:
		_last_stratum = stratum
		hud.show_banner("DEPTH %dm  •  %s" % [depth_rows, STRATA_NAMES[stratum]], Config.BLOCK_COLORS[stratum].lightened(0.45), 2.2)

	# Smooth remote players (frame-rate independent exponential smoothing + light dead reckoning)
	var smooth_now_ms := Time.get_ticks_msec()
	var smooth_a := 1.0 - exp(-18.0 * delta)
	for pid in _remote_nodes.keys():
		var info: Dictionary = _remote_nodes[pid]
		var r: Node2D = info["root"]
		var tgt: Vector2 = info["target"]
		var vel: Vector2 = info["vel"]
		var age := clampf(float(smooth_now_ms - int(info["last_ms"])) / 1000.0, 0.0, 0.11)
		var predicted := tgt + vel * age
		r.position = r.position.lerp(predicted, smooth_a)
		var sp_r: Sprite2D = info["sprite"]
		var sq_cur: Vector2 = info["sq_cur"]
		var sq_tgt: Vector2 = info["sq_tgt"]
		sq_cur = sq_cur.lerp(sq_tgt, smooth_a)
		info["sq_cur"] = sq_cur
		sp_r.scale = Vector2(0.28 * sq_cur.x, 0.28 * sq_cur.y)

	# Sync network state (25 Hz for silky remote motion)
	_net_timer += delta
	if GameState.is_multiplayer and _net_timer >= 0.04:
		_net_timer = 0.0
		NetworkManager.send_state(
			_pos.x, _pos.y, _facing, 0, 0, _sq_x, _sq_y,
			_anim_frame,
			str(_player_state["location"]),
			int(_player_state["pickaxe_tier"])
		)
		if _stats_dirty:
			_stats_dirty = false
			NetworkManager.send_dig_stats(
				int(_player_state["cash"]),
				int(_player_state["pickaxe_tier"]),
				int(_player_state["total_blocks_mined"]),
				str(_player_state["location"])
			)
	elif not GameState.is_multiplayer and _stats_dirty:
		_stats_dirty = false
		_leaderboard = DigEngine.rank_players([_player_state])
		hud.update_leaderboard(_leaderboard)

	hud.update_stats(_player_state, depth_rows, _remaining_sec)
	queue_redraw()

func _handle_return_hold(now_ms: int) -> void:
	if Input.is_action_pressed("return_home"):
		DigEngine.start_return_hold(_player_state, now_ms, _phase)
		var tick := DigEngine.tick_return_hold(_player_state, now_ms, _phase)
		var prog: float = float(tick["progress"])
		hud.update_return_hold(prog, not bool(tick["teleported"]))
		if _rng.randf() < 0.35:
			_spawn_particles(_pos + Vector2(_rng.randf_range(-12, 12), 10), Color("#7cf0ff"), 1, 55.0)
		if bool(tick["teleported"]):
			AudioManager.play_teleport()
			_refresh_shop()
			hud.set_shop_visible(true)
			hud.home_shop.show_feedback("Welcome Home! Sell blocks, craft pickaxe or upgrade.", false)
			_stats_dirty = true
	else:
		DigEngine.cancel_return_hold(_player_state)
		hud.update_return_hold(0.0, false)

func _move_local_player(delta: float) -> void:
	var agility_lv: int = int(_player_state["upgrades"].get("agility", 0))
	var move_spd: float = BASE_MOVE_SPEED * Config.calc_move_speed_multiplier(agility_lv)
	var jump_vel: float = BASE_JUMP_VEL * Config.calc_jump_multiplier(agility_lv)

	var learn_mode: bool = GameState.is_learn_mode()
	var blocked: bool = learn_mode and (GameState.is_answering_quiz or not GameState.has_energy())

	var dir: float = 0.0
	if not blocked:
		dir = Input.get_axis("move_left", "move_right")
		if learn_mode and absf(dir) > 0.1:
			GameState.consume_energy(GameState.ENERGY_COST_MOVE_PER_SEC * delta)
	_vel.x = dir * move_spd
	if absf(dir) > 0.05:
		_facing = 1 if dir > 0.0 else -1

	_vel.y = minf(_vel.y + GRAVITY * delta, 620.0)
	if not blocked and Input.is_action_just_pressed("jump") and _on_floor:
		var can_pay_jump: bool = (not learn_mode) or GameState.has_energy(GameState.ENERGY_COST_JUMP)
		if can_pay_jump:
			if learn_mode:
				GameState.consume_energy(GameState.ENERGY_COST_JUMP)
			_vel.y = jump_vel
			_on_floor = false
			_sq_x = 0.80
			_sq_y = 1.24
			AudioManager.play_jump()
			_spawn_particles(_pos + Vector2(0, PLAYER_HALF_H), Color("#e6d8c3"), 4, 65.0)

	_was_on_floor = _on_floor
	_pos.x += _vel.x * delta
	_pos.x = clampf(_pos.x, PLAYER_HALF_W, float(Config.MAP_WIDTH * Config.TILE_SIZE) - PLAYER_HALF_W)
	_resolve_axis(true)

	_on_floor = false
	_pos.y += _vel.y * delta
	_resolve_axis(false)

	if _on_floor and not _was_on_floor:
		_sq_x = 1.24
		_sq_y = 0.78

	_anim_time += delta
	if not _on_floor:
		_anim_frame = 4 if _vel.y < 0.0 else 5
	elif absf(_vel.x) > 10.0:
		_anim_frame = 2 if int(_anim_time * 8.0) % 2 == 0 else 3
	else:
		_anim_frame = 0 if int(_anim_time * 2.5) % 2 == 0 else 1

func _is_solid_tile(gx: int, gy: int) -> bool:
	if gy < 1:
		return false
	if gx < 0 or gx >= Config.MAP_WIDTH or gy > Config.MAP_DEPTH:
		return true
	var key := DigMap.key_for(gx, gy)
	if not _blocks.has(key):
		return false
	var blk: Dictionary = _blocks[key]
	return int(blk.get("hp", 0)) > 0

func _resolve_axis(horizontal: bool) -> void:
	var ts: float = float(Config.TILE_SIZE)
	var min_gx: int = int(floor((_pos.x - PLAYER_HALF_W) / ts))
	var max_gx: int = int(floor((_pos.x + PLAYER_HALF_W - 0.01) / ts))
	var min_gy: int = int(floor((_pos.y - PLAYER_HALF_H) / ts))
	var max_gy: int = int(floor((_pos.y + PLAYER_HALF_H - 0.01) / ts))
	for gy in range(min_gy, max_gy + 1):
		for gx in range(min_gx, max_gx + 1):
			if not _is_solid_tile(gx, gy):
				continue
			if horizontal:
				if _vel.x > 0.0:
					_pos.x = float(gx) * ts - PLAYER_HALF_W
				elif _vel.x < 0.0:
					_pos.x = float(gx + 1) * ts + PLAYER_HALF_W
				_vel.x = 0.0
			else:
				if _vel.y > 0.0:
					_pos.y = float(gy) * ts - PLAYER_HALF_H
					_on_floor = true
				elif _vel.y < 0.0:
					_pos.y = float(gy + 1) * ts + PLAYER_HALF_H
				_vel.y = 0.0

func _update_hovered_tile() -> void:
	var ts: float = float(Config.TILE_SIZE)
	var world_mouse: Vector2 = get_global_mouse_position()
	var mgx: int = int(floor(world_mouse.x / ts))
	var mgy: int = int(floor(world_mouse.y / ts))
	var p_gx: float = _pos.x / ts
	var p_gy: float = _pos.y / ts
	if _is_solid_tile(mgx, mgy) and Vector2(float(mgx) + 0.5, float(mgy) + 0.5).distance_to(Vector2(p_gx, p_gy)) <= Config.MINE_RANGE_TILES:
		_hovered_tile = Vector2i(mgx, mgy)
		return
	var front := Vector2i(int(floor(p_gx)) + _facing, int(floor(p_gy)))
	if _is_solid_tile(front.x, front.y):
		_hovered_tile = front
		return
	var below := Vector2i(int(floor(p_gx)), int(floor(p_gy)) + 1)
	if _is_solid_tile(below.x, below.y):
		_hovered_tile = below
		return
	_hovered_tile = Vector2i(-1, -1)

func _try_dig_hovered(now_ms: int) -> void:
	if _hovered_tile.x < 0 or _hovered_tile.y < 1:
		return
	var key := DigMap.key_for(_hovered_tile.x, _hovered_tile.y)
	if not _blocks.has(key):
		return
	var blk: Dictionary = _blocks[key]
	var tier: int = int(blk["tier"])
	var tile_center := Vector2((float(_hovered_tile.x) + 0.5) * Config.TILE_SIZE, (float(_hovered_tile.y) + 0.5) * Config.TILE_SIZE)

	if GameState.is_multiplayer:
		var swing_lv: int = int(_player_state["upgrades"].get("swing_speed", 0))
		var cd: float = Config.calc_swing_cooldown_ms(swing_lv)
		if float(now_ms - int(_player_state["last_swing_ms"])) < cd:
			return
		_player_state["last_swing_ms"] = now_ms
		var dmg: int = Config.calc_damage(int(_player_state["pickaxe_tier"]), int(_player_state["upgrades"].get("damage_boost", 0)))
		_swing_anim = 1.0
		_block_flashes[key] = 1.0
		_shake_amount = maxf(_shake_amount, 2.2)
		_spawn_particles(tile_center, Config.BLOCK_COLORS[tier], 4, 100.0)
		AudioManager.play_dig_hit(tier)
		NetworkManager.send_dig_block_hit(_hovered_tile.x, _hovered_tile.y, tier, int(blk["max_hp"]), dmg)
	else:
		var res := DigEngine.hit_block(_player_state, blk, now_ms, _rng.randf(), _phase)
		if bool(res["ok"]):
			_swing_anim = 1.0
			_block_flashes[key] = 1.0
			var dmg_dealt: int = int(res["damage"])
			if bool(res["broken"]):
				_blocks.erase(key)
				_stats_dirty = true
				_shake_amount = maxf(_shake_amount, 4.2 + float(tier) * 0.45)
				var dropped: int = int(res["drop_count"])
				_spawn_particles(tile_center, Config.BLOCK_COLORS[tier], 12, 165.0)
				if dropped >= 2:
					AudioManager.play_fortune()
					_spawn_particles(tile_center, Color("#ffe066"), 10, 195.0)
					_spawn_popup(tile_center, "+%d %s (2×!)" % [dropped, Config.get_block_name(tier)], Color("#ffe066"))
				else:
					AudioManager.play_dig_break(tier)
					_spawn_popup(tile_center, "+1 %s" % Config.get_block_name(tier), Color("#f6f2ea"))
			else:
				_shake_amount = maxf(_shake_amount, 2.0)
				_spawn_particles(tile_center, Config.BLOCK_COLORS[tier], 5, 110.0)
				_spawn_popup(tile_center, "-%d" % dmg_dealt, Color("#ffd1a3"))
				AudioManager.play_dig_hit(tier)

func _on_remote_block_updated(gx: int, gy: int, hp: int, _max_hp: int) -> void:
	var key := DigMap.key_for(gx, gy)
	if _blocks.has(key):
		_blocks[key]["hp"] = hp
		_block_flashes[key] = 0.85

func _on_remote_block_broken(gx: int, gy: int, tier: int, breaker_id: String) -> void:
	var key := DigMap.key_for(gx, gy)
	_blocks.erase(key)
	var tile_center := Vector2((float(gx) + 0.5) * Config.TILE_SIZE, (float(gy) + 0.5) * Config.TILE_SIZE)
	_spawn_particles(tile_center, Config.BLOCK_COLORS[clampi(tier, 0, 7)], 12, 160.0)
	if breaker_id == GameState.local_player_id and breaker_id != "":
		var res := DigEngine.award_block_drop(_player_state, tier, _rng.randf(), _phase)
		var dropped: int = int(res.get("drop_count", 1))
		_shake_amount = maxf(_shake_amount, 4.5)
		if dropped >= 2:
			AudioManager.play_fortune()
			_spawn_particles(tile_center, Color("#ffe066"), 10, 195.0)
			_spawn_popup(tile_center, "+%d %s (2×!)" % [dropped, Config.get_block_name(tier)], Color("#ffe066"))
		else:
			AudioManager.play_dig_break(tier)
			_spawn_popup(tile_center, "+1 %s" % Config.get_block_name(tier), Color("#f6f2ea"))
		_stats_dirty = true

func _on_remote_state(pid: String, data: Dictionary) -> void:
	var new_pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var now_ms := Time.get_ticks_msec()
	if not _remote_nodes.has(pid):
		var root := Node2D.new()
		root.position = new_pos
		add_child(root)
		var sp := Sprite2D.new()
		sp.modulate = Color(1, 1, 1, 0.85)
		sp.hframes = 6
		sp.scale = Vector2(0.28, 0.28)
		sp.texture = GameState.get_character_texture(0)
		for p in GameState.room_players:
			if str(p.get("id", "")) == pid:
				sp.texture = GameState.get_character_texture(int(p.get("color_index", 0)))
		root.add_child(sp)
		var pk := Sprite2D.new()
		pk.texture = _pickaxe_textures[Config.STARTING_PICKAXE_TIER]
		pk.scale = Vector2(1.12, 1.12)
		pk.offset = Vector2(24.0, -14.0)
		sp.add_child(pk)
		var r_name: String = pid
		var r_color: int = 0
		for p in GameState.room_players:
			if str(p.get("id", "")) == pid:
				r_name = str(p.get("name", pid))
				r_color = int(p.get("color_index", 0))
		var lbl := _make_name_label(r_name, r_color)
		lbl.position = Vector2(-50, -34)
		root.add_child(lbl)
		_remote_nodes[pid] = {
			"root": root,
			"sprite": sp,
			"pick": pk,
			"lbl": lbl,
			"target": new_pos,
			"prev_pos": new_pos,
			"vel": Vector2.ZERO,
			"last_ms": now_ms,
			"sq_cur": Vector2.ONE,
			"sq_tgt": Vector2.ONE,
		}
	var info: Dictionary = _remote_nodes[pid]
	var prev_pos: Vector2 = info["prev_pos"]
	var r_root: Node2D = info["root"]
	if new_pos.distance_to(prev_pos) > 220.0:
		r_root.position = new_pos
		info["vel"] = Vector2.ZERO
	else:
		var dt_s := float(now_ms - int(info["last_ms"])) / 1000.0
		if dt_s >= 0.015 and dt_s <= 0.35:
			var raw_vel := (new_pos - prev_pos) / dt_s
			var cur_vel: Vector2 = info["vel"]
			info["vel"] = cur_vel.lerp(raw_vel.limit_length(520.0), 0.45)
	info["prev_pos"] = new_pos
	info["target"] = new_pos
	info["last_ms"] = now_ms
	info["sq_tgt"] = Vector2(float(data.get("sq_x", 1.0)), float(data.get("sq_y", 1.0)))
	var sp2: Sprite2D = info["sprite"]
	var r_facing: int = 1 if int(data.get("facing", 1)) >= 0 else -1
	sp2.flip_h = r_facing < 0
	sp2.frame = clampi(int(data.get("frame", 0)), 0, 5)
	var pk2: Sprite2D = info["pick"]
	var pt: int = clampi(int(data.get("pickaxe_tier", 0)), 0, Config.TIER_COUNT - 1)
	pk2.texture = _pickaxe_textures[pt]
	pk2.flip_h = r_facing < 0
	pk2.offset = Vector2(24.0 * float(r_facing), -14.0)
	pk2.position = Vector2(45.0 * float(r_facing), 10.0)
	pk2.rotation = -0.60 * float(r_facing)
	r_root.visible = str(data.get("location", "mine")) == "mine"

func _draw() -> void:
	var ts: float = float(Config.TILE_SIZE)
	var world_w: float = float(Config.MAP_WIDTH) * ts
	var world_h: float = float(Config.MAP_DEPTH + 2) * ts

	# Cozy daytime surface sky with gradient bands, sun & drifting clouds
	draw_rect(Rect2(-400, -520, world_w + 800, 320), Color("#3d8ef0"))
	draw_rect(Rect2(-400, -200, world_w + 800, 140), Color("#5eb2fa"))
	draw_rect(Rect2(-400, -60, world_w + 800, 92), Color("#9fd8ff"))

	# Warm sun
	var sun_pos := Vector2(world_w * 0.5 + 150.0, -110.0)
	var pulse := 1.0 + sin(_cloud_time * 1.8) * 0.06
	draw_circle(sun_pos, 42.0 * pulse, Color(1.0, 0.94, 0.62, 0.25))
	draw_circle(sun_pos, 26.0, Color("#fff2a6"))

	# Drifting fluffy pixel clouds
	for ci in range(6):
		var cx: float = fposmod(float(ci) * 260.0 + _cloud_time * (10.0 + float(ci % 3) * 4.0), world_w + 300.0) - 150.0
		var cy: float = -125.0 + float(ci % 3) * 32.0
		draw_rect(Rect2(cx, cy, 62, 16), Color(1, 1, 1, 0.82))
		draw_rect(Rect2(cx + 12, cy - 10, 36, 12), Color(1, 1, 1, 0.88))

	# Stratum-tinted underground backdrop
	var depth_rows: int = maxi(1, int(floor(camera.position.y / ts)))
	var cur_stratum: int = DigMap.primary_tier_for_row(depth_rows)
	var cave_bg: Color = STRATA_BG_COLORS[cur_stratum]
	draw_rect(Rect2(-400, 32, world_w + 800, world_h), cave_bg)

	# Subtle recessed stone brick texture behind dug tunnels
	var half_view := Vector2(560, 340)
	var min_gx: int = maxi(0, int(floor((camera.position.x - half_view.x) / ts)))
	var max_gx: int = mini(Config.MAP_WIDTH - 1, int(ceil((camera.position.x + half_view.x) / ts)))
	var min_gy: int = maxi(1, int(floor((camera.position.y - half_view.y) / ts)))
	var max_gy: int = mini(Config.MAP_DEPTH, int(ceil((camera.position.y + half_view.y) / ts)))

	var brick_col := cave_bg.lightened(0.08)
	for gy in range(min_gy, max_gy + 1):
		for gx in range(min_gx, max_gx + 1):
			if (gx + gy) % 2 == 0:
				draw_rect(Rect2(float(gx) * ts + 2, float(gy) * ts + 2, ts - 4, ts - 4), brick_col)

	# Surface grass trim + cozy tufts
	draw_rect(Rect2(0, 22, world_w, 10), Color("#4eb857"))
	draw_rect(Rect2(0, 22, world_w, 3), Color("#8ee37d"))
	for tx in range(1, Config.MAP_WIDTH, 2):
		var gx_px: float = float(tx) * ts
		draw_rect(Rect2(gx_px + 4, 18, 4, 5), Color("#6fd465"))
		draw_rect(Rect2(gx_px + 12, 19, 3, 4), Color("#4eb857"))
		if tx % 6 == 1:
			draw_rect(Rect2(gx_px + 20, 17, 4, 4), Color("#ffde6b"))

	# Cozy timber Mine Shaft Arch at spawn
	var arch_x: float = float(Config.MAP_WIDTH / 2) * ts
	draw_rect(Rect2(arch_x - 28, -32, 8, 56), Color("#7d4f2d"))
	draw_rect(Rect2(arch_x + 52, -32, 8, 56), Color("#7d4f2d"))
	draw_rect(Rect2(arch_x - 34, -38, 100, 10), Color("#9c663b"))
	draw_rect(Rect2(arch_x - 34, -38, 100, 3), Color("#c48b58"))
	# Warm hanging lantern
	draw_circle(Vector2(arch_x + 16, -20), 22.0, Color(1.0, 0.85, 0.42, 0.18))
	draw_rect(Rect2(arch_x + 12, -26, 8, 10), Color("#ffdf6b"))

	# Soft player lantern halo underground
	if _pos.y > 24.0:
		var halo_pulse: float = 1.0 + sin(_cloud_time * 3.0) * 0.04
		draw_circle(_pos, 118.0 * halo_pulse, Color(1.0, 0.88, 0.62, 0.06))
		draw_circle(_pos, 68.0 * halo_pulse, Color(1.0, 0.90, 0.68, 0.08))

	# Draw visible blocks + cracks + hit flash
	for gy in range(min_gy, max_gy + 1):
		for gx in range(min_gx, max_gx + 1):
			var key := DigMap.key_for(gx, gy)
			if not _blocks.has(key):
				continue
			var blk: Dictionary = _blocks[key]
			var tier: int = clampi(int(blk["tier"]), 0, Config.TIER_COUNT - 1)
			var rect := Rect2(float(gx) * ts, float(gy) * ts, ts, ts)
			var flash: float = float(_block_flashes.get(key, 0.0))
			if flash > 0.0:
				var bump: float = sin(flash * PI) * 2.2
				rect = rect.grow(-bump * 0.35)
				rect.position.y += bump
			draw_texture_rect(_block_textures[tier], rect, false)

			var hp: int = int(blk["hp"])
			var max_hp: int = maxi(1, int(blk["max_hp"]))
			if hp < max_hp:
				var ratio: float = float(hp) / float(max_hp)
				var crack_idx: int = 0 if ratio > 0.5 else (1 if ratio > 0.25 else 2)
				draw_texture_rect(_crack_textures[crack_idx], rect, false)

			if flash > 0.0:
				draw_rect(rect, Color(1.0, 0.98, 0.90, flash * 0.52))

	# Ambient cave dust motes
	if camera.position.y > 40.0:
		for m in _dust_motes:
			var mp: Vector2 = camera.position + Vector2(m["offset"])
			mp.y += sin(_cloud_time * float(m["speed"]) + float(m["phase"])) * 12.0
			var ma: float = 0.14 + 0.12 * sin(_cloud_time * 2.0 + float(m["phase"]))
			var mc: Color = Config.BLOCK_COLORS[cur_stratum].lightened(0.65)
			mc.a = ma
			var ms: float = float(m["size"])
			draw_rect(Rect2(mp.x, mp.y, ms, ms), mc)

	# Animated corner bracket reticle around hovered tile
	if _hovered_tile.x >= 0 and _hovered_tile.y >= 1 and str(_player_state.get("location", "mine")) == "mine":
		var r := Rect2(float(_hovered_tile.x) * ts, float(_hovered_tile.y) * ts, ts, ts)
		var g: float = sin(_cloud_time * 9.0) * 1.5
		r = r.grow(g)
		var c := Color(1.0, 0.96, 0.65, 0.95)
		var ln: float = 8.0
		var w: float = 2.5
		draw_line(r.position, r.position + Vector2(ln, 0), c, w)
		draw_line(r.position, r.position + Vector2(0, ln), c, w)
		draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x - ln, r.position.y), c, w)
		draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + ln), c, w)
		draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x + ln, r.end.y), c, w)
		draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.end.y - ln), c, w)
		draw_line(r.end, r.end + Vector2(-ln, 0), c, w)
		draw_line(r.end, r.end + Vector2(0, -ln), c, w)

		# Display targeted block name label above reticle
		var h_key := DigMap.key_for(_hovered_tile.x, _hovered_tile.y)
		if _blocks.has(h_key):
			var h_blk: Dictionary = _blocks[h_key]
			var h_tier: int = clampi(int(h_blk.get("tier", 0)), 0, Config.TIER_COUNT - 1)
			var h_name: String = Config.get_block_name(h_tier)
			var h_font := ThemeDB.fallback_font
			var f_size: int = 10
			var tw: float = h_font.get_string_size(h_name, HORIZONTAL_ALIGNMENT_LEFT, -1, f_size).x
			var tag_w: float = tw + 10.0
			var tag_h: float = 15.0
			var tag_pos := Vector2(r.position.x + r.size.x * 0.5 - tag_w * 0.5, r.position.y - tag_h - 3.0)
			var tag_col: Color = Config.BLOCK_COLORS[h_tier].lightened(0.45)
			draw_rect(Rect2(tag_pos, Vector2(tag_w, tag_h)), Color(0.06, 0.08, 0.14, 0.86))
			draw_rect(Rect2(tag_pos, Vector2(tag_w, tag_h)), Color(tag_col.r, tag_col.g, tag_col.b, 0.78), false, 1.0)
			draw_string(h_font, Vector2(tag_pos.x + 5.0, tag_pos.y + 11.0), h_name, HORIZONTAL_ALIGNMENT_LEFT, -1, f_size, tag_col)

	# Pixel chip particles
	for pt in _particles:
		var ratio: float = clampf(float(pt["life"]) / float(pt["max_life"]), 0.0, 1.0)
		var pc: Color = pt["color"]
		pc.a = ratio
		var ps: float = float(pt["size"]) * (0.4 + 0.6 * ratio)
		var ppos: Vector2 = pt["pos"]
		draw_rect(Rect2(ppos.x - ps * 0.5, ppos.y - ps * 0.5, ps, ps), pc)

	# Floating combat / loot popups
	var font := ThemeDB.fallback_font
	for pop in _popups:
		var alpha: float = clampf(float(pop["life"]) / float(pop["max_life"]), 0.0, 1.0)
		var fc: Color = pop["color"]
		fc.a = alpha
		var txt: String = str(pop["text"])
		var pos_p: Vector2 = pop["pos"]
		draw_string_outline(font, pos_p, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13, 4, Color(0.06, 0.06, 0.1, alpha))
		draw_string(font, pos_p, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13, fc)
