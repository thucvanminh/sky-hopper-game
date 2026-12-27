extends Node2D

## Main playable 2D climbing world (Solo + 2-4 Student Multiplayer).

const PLAYER_SCENE := preload("res://scenes/Player.tscn")

@onready var sky_rect: ColorRect = $SkyLayer/SkyRect
@onready var platforms_root: Node2D = $Platforms
@onready var props_root: Node2D = $Props
@onready var players_root: Node2D = $Players
@onready var hud: CanvasLayer = $HUD

var _local_player: CharacterBody2D = null
var _remote_players: Dictionary = {} # id -> CharacterBody2D
var _moving_clouds: Array = [] # { node, base_x, amp, spd, phase }
var _star_nodes: Array = [] # { id, node, collected, is_summit, base_y, phase }
var _checkpoint_nodes: Array = [] # { x, y, alt, label, reached, sprite }
var _spring_nodes: Array = [] # { x, y, w, node, cooldown }
var _finish_rows: Array = []
var _elapsed: float = 0.0
var _won: bool = false
var _time: float = 0.0

func _ready() -> void:
	hud.checkpoint_pressed.connect(_on_checkpoint_pressed)
	hud.restart_pressed.connect(_on_restart_pressed)
	hud.leave_pressed.connect(_on_leave_pressed)

	NetworkManager.remote_state.connect(_on_remote_state)
	NetworkManager.room_updated.connect(_on_room_updated)
	NetworkManager.star_picked.connect(_on_remote_star_picked)
	NetworkManager.player_finished.connect(_on_player_finished)

	_build_world(GameState.course_seed)
	_spawn_players()
	hud.show_toast("Reach 2000m! Press Space to double jump.")

func _build_world(seed_val: int) -> void:
	for c in platforms_root.get_children(): c.queue_free()
	for c in props_root.get_children(): c.queue_free()
	_moving_clouds.clear()
	_star_nodes.clear()
	_checkpoint_nodes.clear()
	_spring_nodes.clear()

	var course := CourseGenerator.generate(seed_val)

	# Solid & cloud platforms (one-way collision on layer 1)
	for p in course["platforms"]:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector2(float(p["x"]), float(p["y"]))
		var p_type := str(p["type"])
		if CourseGenerator.is_bouncy(p_type):
			body.add_to_group("bounce_cloud")

		var tex := load(CourseGenerator.texture_for_type(p_type)) as Texture2D
		var spr := Sprite2D.new()
		spr.texture = tex
		var draw_w := float(p["w"])
		var scale_f := draw_w / maxf(1.0, float(tex.get_width()))
		spr.scale = Vector2(scale_f, scale_f)
		var top_ratio := float(CourseGenerator.SPRITE_TOP_OFFSET.get(p_type, 0.45))
		var draw_h := float(tex.get_height()) * scale_f
		spr.position = Vector2(0.0, draw_h * (0.5 - top_ratio))
		body.add_child(spr)

		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(draw_w * 0.88, 18.0)
		col.shape = shape
		col.position = Vector2(0.0, 9.0)
		col.one_way_collision = true
		col.one_way_collision_margin = 10.0
		body.add_child(col)

		platforms_root.add_child(body)
		if float(p["move_amp"]) > 0.0:
			_moving_clouds.append({
				"node": body,
				"base_x": float(p["base_x"]),
				"amp": float(p["move_amp"]),
				"spd": float(p["move_spd"]),
				"phase": float(p["phase"]),
			})

	# Checkpoints
	var flag_tex := load("res://assets/sprites/prop_flag_2d.png") as Texture2D
	for cp in course["checkpoints"]:
		var spr := Sprite2D.new()
		spr.texture = flag_tex
		var sc := 54.0 / maxf(1.0, float(flag_tex.get_width()))
		spr.scale = Vector2(sc, sc)
		spr.position = Vector2(float(cp["x"]), float(cp["y"]) - float(flag_tex.get_height()) * sc * 0.5 + 4.0)
		var reached := int(cp["alt"]) == 0
		spr.modulate = Color(1, 1, 1, 1) if reached else Color(0.65, 0.65, 0.72, 0.9)
		props_root.add_child(spr)
		_checkpoint_nodes.append({
			"x": float(cp["x"]), "y": float(cp["y"]), "alt": int(cp["alt"]),
			"label": str(cp["label"]), "reached": reached, "sprite": spr,
		})

	# Springs
	var spring_tex := load("res://assets/sprites/prop_spring_2d.png") as Texture2D
	for sp in course["springs"]:
		var spr := Sprite2D.new()
		spr.texture = spring_tex
		var sc := float(sp["w"]) / maxf(1.0, float(spring_tex.get_width()))
		spr.scale = Vector2(sc, sc)
		spr.position = Vector2(float(sp["x"]), float(sp["y"]) - float(spring_tex.get_height()) * sc * 0.5 + 4.0)
		props_root.add_child(spr)
		_spring_nodes.append({ "x": float(sp["x"]), "y": float(sp["y"]), "w": float(sp["w"]), "node": spr, "cooldown": 0.0 })

	# Collectible stars
	var star_tex := load("res://assets/sprites/prop_star_2d.png") as Texture2D
	for st in course["stars"]:
		var spr := Sprite2D.new()
		spr.texture = star_tex
		var target_size := 74.0 if bool(st["is_summit"]) else 44.0
		var sc := target_size / maxf(1.0, float(star_tex.get_width()))
		spr.scale = Vector2(sc, sc)
		spr.position = Vector2(float(st["x"]), float(st["y"]))
		props_root.add_child(spr)
		_star_nodes.append({
			"id": int(st["id"]), "node": spr, "collected": false,
			"is_summit": bool(st["is_summit"]), "base_y": float(st["y"]), "phase": float(st["phase"]),
		})

func _spawn_players() -> void:
	for c in players_root.get_children(): c.queue_free()
	_remote_players.clear()

	_local_player = PLAYER_SCENE.instantiate()
	_local_player.is_local = true
	_local_player.player_id = GameState.local_player_id
	_local_player.global_position = Vector2(-42.0, -8.0)
	_local_player.apply_appearance(GameState.player_name, GameState.color_index)
	players_root.add_child(_local_player)

	for p in GameState.room_players:
		var pid := str(p.get("id", ""))
		if pid == "" or pid == GameState.local_player_id:
			continue
		_ensure_remote_player(pid, str(p.get("name", "Player")), int(p.get("color_index", 0)))

func _ensure_remote_player(pid: String, p_name: String, c_idx: int) -> CharacterBody2D:
	if _remote_players.has(pid):
		var existing: CharacterBody2D = _remote_players[pid]
		existing.apply_appearance(p_name, c_idx)
		return existing
	var rp: CharacterBody2D = PLAYER_SCENE.instantiate()
	rp.is_local = false
	rp.player_id = pid
	rp.global_position = Vector2(-20.0, -8.0)
	rp.apply_appearance(p_name, c_idx)
	players_root.add_child(rp)
	_remote_players[pid] = rp
	return rp

func _on_room_updated(players: Array) -> void:
	var seen := {}
	for p in players:
		var pid := str(p.get("id", ""))
		seen[pid] = true
		if pid != GameState.local_player_id:
			_ensure_remote_player(pid, str(p.get("name", "Player")), int(p.get("color_index", 0)))
	for pid in _remote_players.keys():
		if not seen.has(pid):
			_remote_players[pid].queue_free()
			_remote_players.erase(pid)

func _on_remote_state(pid: String, data: Dictionary) -> void:
	if _remote_players.has(pid):
		_remote_players[pid].apply_remote_state(data)

func _on_remote_star_picked(star_id: int) -> void:
	for s in _star_nodes:
		if int(s["id"]) == star_id and not bool(s["collected"]):
			s["collected"] = true
			s["node"].visible = false

func _on_player_finished(pid: String, p_name: String, c_idx: int, time_sec: float, stars: int) -> void:
	for row in _finish_rows:
		if str(row["id"]) == pid:
			return
	_finish_rows.append({ "id": pid, "name": p_name, "color_index": c_idx, "time_sec": time_sec, "stars": stars })
	hud.show_toast("%s reached the summit!" % p_name)
	if pid == GameState.local_player_id or _won:
		hud.show_victory(_finish_rows)

func _on_checkpoint_pressed() -> void:
	if _local_player:
		_local_player.warp_to_checkpoint()

func _on_restart_pressed() -> void:
	_elapsed = 0.0
	_won = false
	_finish_rows.clear()
	_build_world(GameState.course_seed)
	_spawn_players()

func _on_leave_pressed() -> void:
	NetworkManager.disconnect_relay()
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")

func _sample_sky_color(alt: float) -> Color:
	var stops := [
		{ "a": 0.0,    "c": Color("#3898f6") },
		{ "a": 660.0,  "c": Color("#f4725e") },
		{ "a": 1320.0, "c": Color("#5856a8") },
		{ "a": 2000.0, "c": Color("#181644") },
	]
	for i in range(stops.size() - 1):
		if alt <= float(stops[i + 1]["a"]):
			var t := clampf((alt - float(stops[i]["a"])) / (float(stops[i + 1]["a"]) - float(stops[i]["a"])), 0.0, 1.0)
			return (stops[i]["c"] as Color).lerp(stops[i + 1]["c"] as Color, t)
	return stops[-1]["c"]

func _process(delta: float) -> void:
	_time += delta
	if not _won:
		_elapsed += delta

	if Input.is_action_just_pressed("respawn_checkpoint"):
		_on_checkpoint_pressed()
	if Input.is_action_just_pressed("restart"):
		_on_restart_pressed()

	# Move drifting clouds
	for mc in _moving_clouds:
		var node: Node2D = mc["node"]
		node.position.x = float(mc["base_x"]) + sin(_time * float(mc["spd"]) + float(mc["phase"])) * float(mc["amp"])

	# Bob stars + check pickup
	for st in _star_nodes:
		if bool(st["collected"]):
			continue
		var spr: Sprite2D = st["node"]
		spr.position.y = float(st["base_y"]) + sin(_time * 3.1 + float(st["phase"])) * 7.0
		if _local_player and _local_player.global_position.distance_to(spr.position + Vector2(0, 24)) < 46.0:
			st["collected"] = true
			spr.visible = false
			_local_player.collected_stars += 1
			AudioManager.play_star()
			NetworkManager.send_star_collected(int(st["id"]))
			if bool(st["is_summit"]):
				_trigger_victory()

	# Spring bounce check
	for sp in _spring_nodes:
		sp["cooldown"] = maxf(0.0, float(sp["cooldown"]) - delta)
		if _local_player and float(sp["cooldown"]) <= 0.0 and _local_player.velocity.y >= 0.0:
			if absf(_local_player.global_position.x - float(sp["x"])) < float(sp["w"]) * 0.72 and absf(_local_player.global_position.y - float(sp["y"])) < 34.0:
				_local_player.bounce_spring()
				sp["cooldown"] = 0.25

	# Checkpoints
	if _local_player:
		for cp in _checkpoint_nodes:
			if not bool(cp["reached"]) and absf(_local_player.global_position.x - float(cp["x"])) < 78.0 and absf(_local_player.global_position.y - float(cp["y"])) < 92.0:
				cp["reached"] = true
				cp["sprite"].modulate = Color(1, 1, 1, 1)
				_local_player.respawn_pos = Vector2(float(cp["x"]) - 42.0, float(cp["y"]) - 6.0)
				AudioManager.play_checkpoint()
				hud.show_toast("Checkpoint: %s" % str(cp["label"]))
				if int(cp["alt"]) == GameState.SUMMIT_ALT:
					_trigger_victory()

		var alt: int = _local_player.current_alt
		sky_rect.color = _sample_sky_color(float(alt))
		hud.update_stats(alt, CourseGenerator.biome_for_alt(float(alt)), _local_player.collected_stars, _star_nodes.size(), _elapsed)

		var entries: Array = [{
			"id": _local_player.player_id,
			"name": _local_player.display_name,
			"alt": alt,
			"color_index": _local_player.color_index,
		}]
		for pid in _remote_players.keys():
			var rp: CharacterBody2D = _remote_players[pid]
			entries.append({
				"id": pid,
				"name": rp.display_name,
				"alt": rp.current_alt,
				"color_index": rp.color_index,
			})
		hud.update_standings(entries)

func _trigger_victory() -> void:
	if _won:
		return
	_won = true
	AudioManager.play_checkpoint()
	if GameState.is_multiplayer:
		NetworkManager.send_summit_reached(_elapsed, _local_player.collected_stars)
	_on_player_finished(GameState.local_player_id, _local_player.display_name, _local_player.color_index, _elapsed, _local_player.collected_stars)
