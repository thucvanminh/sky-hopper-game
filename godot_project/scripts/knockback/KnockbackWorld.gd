class_name KnockbackWorld
extends Node2D

## Main arena controller for Knockback mode.
## Handles cozy sunset backdrop, arena spawn, solo bots, multiplayer sync, projectiles, KOs, and camera tracking.

const PLAYER_SCENE: PackedScene = preload("res://scenes/KnockbackPlayer.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/KnockbackProjectile.tscn")

@onready var backdrop_node: Node2D = $Backdrop
@onready var players_root: Node2D = $Players
@onready var projectiles_root: Node2D = $Projectiles
@onready var fx_root: Node2D = $FX
@onready var camera: Camera2D = $Camera2D
@onready var hud: KnockbackHUD = $KnockbackHUD

var _players_by_id: Dictionary = {}
var _local_player: KnockbackPlayer = null
var _state_send_timer: float = 0.0
var _hud_refresh_timer: float = 0.0
var _match_ended: bool = false
var _shake_strength: float = 0.0
var _clouds: Array[Dictionary] = []

func _ready() -> void:
	_init_clouds()
	backdrop_node.draw.connect(_draw_backdrop)

	hud.upgrade_clicked.connect(_on_upgrade_clicked)
	hud.lobby_clicked.connect(_on_lobby_clicked)
	hud.play_again_clicked.connect(_on_play_again_clicked)

	if GameState.is_multiplayer:
		_connect_network()

	_spawn_players()
	_refresh_scoreboard()
	if _local_player != null:
		hud.update_local_player(_local_player)
	hud.show_banner("KNOCKBACK! Blast rivals off the island!", Color("#fde047"), 2.4)

func _exit_tree() -> void:
	if GameState.is_multiplayer:
		_disconnect_network()

func _init_clouds() -> void:
	_clouds = [
		{ "x": -120.0, "y": 140.0, "w": 220.0, "h": 46.0, "spd": 12.0, "a": 0.42 },
		{ "x": 420.0, "y": 90.0, "w": 260.0, "h": 54.0, "spd": 9.0, "a": 0.35 },
		{ "x": 1160.0, "y": 180.0, "w": 240.0, "h": 50.0, "spd": 14.0, "a": 0.38 },
		{ "x": 1880.0, "y": 120.0, "w": 210.0, "h": 44.0, "spd": 11.0, "a": 0.32 },
		{ "x": 2360.0, "y": 290.0, "w": 250.0, "h": 48.0, "spd": 10.0, "a": 0.30 },
		{ "x": 760.0, "y": 380.0, "w": 200.0, "h": 38.0, "spd": 8.0, "a": 0.25 },
		{ "x": 1620.0, "y": 460.0, "w": 230.0, "h": 44.0, "spd": 13.0, "a": 0.24 },
		{ "x": 220.0, "y": 860.0, "w": 260.0, "h": 52.0, "spd": 16.0, "a": 0.22 },
		{ "x": 1960.0, "y": 1060.0, "w": 290.0, "h": 56.0, "spd": 13.0, "a": 0.20 },
	]

func _draw_backdrop() -> void:
	var min_x: float = -1200.0
	var max_x: float = 3800.0
	var w: float = max_x - min_x
	var bands: Array[Color] = [
		Color("#2b3a67"),
		Color("#445e93"),
		Color("#6f7fb8"),
		Color("#c484a3"),
		Color("#f48c72"),
		Color("#ffb07c"),
		Color("#ffd49a"),
	]
	var y_start: float = -900.0
	var y_end: float = 2200.0
	var band_h: float = (y_end - y_start) / float(bands.size())
	for i in range(bands.size()):
		var y0: float = y_start + float(i) * band_h
		backdrop_node.draw_rect(Rect2(min_x, y0, w, band_h + 2.0), bands[i])

	# Cozy sun disc near the horizon
	backdrop_node.draw_circle(Vector2(1280.0, 740.0), 210.0, Color(1.0, 0.91, 0.68, 0.16))
	backdrop_node.draw_circle(Vector2(1280.0, 740.0), 135.0, Color(1.0, 0.93, 0.72, 0.34))
	backdrop_node.draw_circle(Vector2(1280.0, 740.0), 82.0, Color(1.0, 0.96, 0.82, 0.68))

	# Drifting pixel clouds
	for c in _clouds:
		var cx: float = float(c["x"])
		var cy: float = float(c["y"])
		var cw: float = float(c["w"])
		var ch: float = float(c["h"])
		var col := Color(1.0, 0.95, 0.92, float(c["a"]))
		backdrop_node.draw_rect(Rect2(cx, cy, cw, ch), col)
		backdrop_node.draw_rect(Rect2(cx + cw * 0.18, cy - ch * 0.45, cw * 0.64, ch * 0.5), col)
		backdrop_node.draw_rect(Rect2(cx + cw * 0.35, cy - ch * 0.78, cw * 0.30, ch * 0.4), col)

func _connect_network() -> void:
	if not NetworkManager.remote_state.is_connected(_on_remote_state):
		NetworkManager.remote_state.connect(_on_remote_state)
	if not NetworkManager.kb_shot_received.is_connected(_on_kb_shot_received):
		NetworkManager.kb_shot_received.connect(_on_kb_shot_received)
	if not NetworkManager.kb_hit_applied.is_connected(_on_kb_hit_applied):
		NetworkManager.kb_hit_applied.connect(_on_kb_hit_applied)
	if not NetworkManager.kb_ko_applied.is_connected(_on_kb_ko_applied):
		NetworkManager.kb_ko_applied.connect(_on_kb_ko_applied)
	if not NetworkManager.kb_stats_updated.is_connected(_on_kb_stats_updated):
		NetworkManager.kb_stats_updated.connect(_on_kb_stats_updated)
	if not NetworkManager.game_ended.is_connected(_on_game_ended):
		NetworkManager.game_ended.connect(_on_game_ended)

func _disconnect_network() -> void:
	if NetworkManager.remote_state.is_connected(_on_remote_state):
		NetworkManager.remote_state.disconnect(_on_remote_state)
	if NetworkManager.kb_shot_received.is_connected(_on_kb_shot_received):
		NetworkManager.kb_shot_received.disconnect(_on_kb_shot_received)
	if NetworkManager.kb_hit_applied.is_connected(_on_kb_hit_applied):
		NetworkManager.kb_hit_applied.disconnect(_on_kb_hit_applied)
	if NetworkManager.kb_ko_applied.is_connected(_on_kb_ko_applied):
		NetworkManager.kb_ko_applied.disconnect(_on_kb_ko_applied)
	if NetworkManager.kb_stats_updated.is_connected(_on_kb_stats_updated):
		NetworkManager.kb_stats_updated.disconnect(_on_kb_stats_updated)
	if NetworkManager.game_ended.is_connected(_on_game_ended):
		NetworkManager.game_ended.disconnect(_on_game_ended)

func _spawn_players() -> void:
	var start_lives: int = maxi(1, GameState.match_lives)
	var spawn_offsets: Array[float] = [-110.0, 0.0, 110.0, -55.0]

	if GameState.is_multiplayer and not GameState.room_players.is_empty():
		var idx: int = 0
		for info in GameState.room_players:
			var pid: String = str(info.get("id", ""))
			var p_name: String = str(info.get("name", "Player"))
			var p_color: int = int(info.get("color_index", idx % 8))
			var is_me: bool = (pid == GameState.local_player_id)
			var sx: float = KnockbackConfig.MAIN_SPAWN_X + spawn_offsets[idx % spawn_offsets.size()]
			_create_player(pid, p_name, p_color, start_lives, Vector2(sx, KnockbackConfig.MAIN_SPAWN_Y), is_me, not is_me, false)
			idx += 1
	else:
		# Solo Practice: Local player + 2 AI bots
		var my_color: int = GameState.color_index
		var bot1_color: int = (my_color + 2) % 8
		var bot2_color: int = (my_color + 5) % 8
		_create_player("solo", GameState.player_name, my_color, start_lives, Vector2(KnockbackConfig.MAIN_SPAWN_X, KnockbackConfig.MAIN_SPAWN_Y), true, false, false)
		_create_player("bot_sunny", "Sunny", bot1_color, start_lives, Vector2(620.0, 880.0), false, false, true)
		_create_player("bot_pebble", "Pebble", bot2_color, start_lives, Vector2(1940.0, 880.0), false, false, true)

func _create_player(
	pid: String,
	p_name: String,
	p_color: int,
	p_lives: int,
	pos: Vector2,
	is_local: bool,
	is_remote: bool,
	is_bot: bool
) -> KnockbackPlayer:
	var p := PLAYER_SCENE.instantiate() as KnockbackPlayer
	p.global_position = pos
	players_root.add_child(p)
	p.setup(pid, p_name, p_color, p_lives, is_local, is_remote, is_bot)
	p.shot_fired.connect(_on_player_shot_fired)
	p.upgrade_requested.connect(_on_upgrade_clicked)
	p.stats_changed.connect(_on_player_stats_changed)
	p.fell_out.connect(_on_player_fell_out)

	if is_bot:
		var bot := KnockbackBot.new()
		bot.name = "BotAI"
		p.add_child(bot)
		bot.setup(p, hash(pid))

	_players_by_id[pid] = p
	if is_local:
		_local_player = p
	return p

func _unhandled_input(event: InputEvent) -> void:
	if _match_ended or _local_player == null:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_1:
					_on_upgrade_clicked("force")
				KEY_2:
					_on_upgrade_clicked("fire_rate")
				KEY_3:
					_on_upgrade_clicked("mag_size")
				KEY_4:
					_on_upgrade_clicked("reload")

func _process(delta: float) -> void:
	# Drift clouds gently
	for c in _clouds:
		c["x"] = float(c["x"]) + float(c["spd"]) * delta
		if float(c["x"]) > 1950.0:
			c["x"] = -320.0
	backdrop_node.queue_redraw()

	_update_camera(delta)

	if _local_player != null:
		hud.update_local_player(_local_player)

	_hud_refresh_timer -= delta
	if _hud_refresh_timer <= 0.0:
		_hud_refresh_timer = 0.2
		_refresh_scoreboard()

	if GameState.is_multiplayer and _local_player != null and not _local_player.eliminated:
		_state_send_timer -= delta
		if _state_send_timer <= 0.0:
			_state_send_timer = 0.05
			NetworkManager.send_state(
				_local_player.global_position.x,
				_local_player.global_position.y,
				_local_player.facing,
				0,
				_local_player.kills,
				_local_player.sq_x,
				_local_player.sq_y,
				_local_player.anim_frame,
				"arena",
				0
			)

func _update_camera(delta: float) -> void:
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	var count: int = 0
	for pid in _players_by_id:
		var p: KnockbackPlayer = _players_by_id[pid] as KnockbackPlayer
		if p == null or p.eliminated:
			continue
		var clamped := Vector2(
			clampf(p.global_position.x, -120.0, 1400.0),
			clampf(p.global_position.y, -40.0, 760.0)
		)
		min_p.x = minf(min_p.x, clamped.x)
		min_p.y = minf(min_p.y, clamped.y)
		max_p.x = maxf(max_p.x, clamped.x)
		max_p.y = maxf(max_p.y, clamped.y)
		count += 1

	var target_pos: Vector2 = KnockbackConfig.ARENA_CENTER
	var target_zoom: float = 0.62
	if count > 0:
		var center: Vector2 = (min_p + max_p) * 0.5
		target_pos = center.lerp(KnockbackConfig.ARENA_CENTER, 0.30)
		target_pos.x = clampf(target_pos.x, 760.0, 1800.0)
		target_pos.y = clampf(target_pos.y, 460.0, 960.0)
		var span: Vector2 = max_p - min_p
		var z_x: float = 1160.0 / maxf(760.0, span.x + 560.0)
		var z_y: float = 680.0 / maxf(460.0, span.y + 420.0)
		target_zoom = clampf(minf(z_x, z_y), 0.46, 0.90)

	camera.position = camera.position.lerp(target_pos, minf(1.0, delta * 5.0))
	var z_val: float = lerpf(camera.zoom.x, target_zoom, minf(1.0, delta * 4.0))
	camera.zoom = Vector2(z_val, z_val)

	if _shake_strength > 0.0:
		_shake_strength = maxf(0.0, _shake_strength - delta * 28.0)
		camera.offset = Vector2(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength)
		)
	else:
		camera.offset = Vector2.ZERO

func _add_shake(amount: float) -> void:
	_shake_strength = minf(14.0, maxf(_shake_strength, amount))

func _spawn_popup(pos: Vector2, text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.global_position = pos + Vector2(-24.0, -28.0)
	lbl.z_index = 20
	lbl.modulate = color
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_outline_color", Color("#1e1b4b"))
	lbl.add_theme_constant_override("outline_size", 4)
	fx_root.add_child(lbl)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y - 42.0, 0.75)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.75)
	tw.chain().tween_callback(lbl.queue_free)

func _on_player_shot_fired(shooter: KnockbackPlayer, origin: Vector2, dir: Vector2, frag_delta: float, power: float) -> void:
	var vel: Vector2 = dir * KnockbackConfig.PROJECTILE_SPEED
	var is_local_shot: bool = shooter.is_local
	_spawn_projectile(shooter.player_id, GameState.get_color(shooter.color_index), origin, vel, frag_delta, power, is_local_shot, false)
	if is_local_shot and GameState.is_multiplayer:
		NetworkManager.send_kb_shot(origin.x, origin.y, vel.x, vel.y, frag_delta, power)

func _spawn_projectile(
	shooter_id: String,
	color: Color,
	origin: Vector2,
	vel: Vector2,
	frag_delta: float,
	power: float,
	is_local_shot: bool,
	is_remote_visual: bool
) -> void:
	var proj := PROJECTILE_SCENE.instantiate() as KnockbackProjectile
	proj.setup(shooter_id, color, origin, vel, frag_delta, power, is_local_shot, is_remote_visual)
	proj.hit_player.connect(_on_projectile_hit_player)
	projectiles_root.add_child(proj)

func _on_projectile_hit_player(
	shooter_id: String,
	victim_node: Node2D,
	frag_delta: float,
	power: float,
	shot_dir: Vector2,
	is_local_shot: bool
) -> void:
	var victim := victim_node as KnockbackPlayer
	if victim == null or victim.eliminated or victim.invuln_timer > 0.0:
		return

	if GameState.is_multiplayer:
		# In multiplayer, shooter reports the hit to the server; server broadcasts kb_hit_applied
		if is_local_shot:
			NetworkManager.send_kb_hit(victim.player_id, frag_delta, power, shot_dir.x, shot_dir.y)
		return

	# Solo / local authoritative hit
	victim.apply_knockback(frag_delta, power, shot_dir, shooter_id, true)
	AudioManager.play_kb_hit(victim.fragility)
	_spawn_popup(victim.global_position, "+%d%%" % int(round(frag_delta)), KnockbackConfig.get_fragility_color(victim.fragility))
	_add_shake(4.5 if victim.is_local else 2.8)

	var attacker: KnockbackPlayer = _players_by_id.get(shooter_id) as KnockbackPlayer
	if attacker != null and not attacker.eliminated:
		attacker.coins += KnockbackConfig.COINS_PER_HIT
		attacker.stats_changed.emit(attacker)
		if attacker.is_local:
			_spawn_popup(attacker.global_position + Vector2(0.0, -24.0), "+%dc" % KnockbackConfig.COINS_PER_HIT, Color("#fde047"))

func _on_player_fell_out(victim: KnockbackPlayer) -> void:
	if _match_ended or victim.eliminated:
		return
	if GameState.is_multiplayer:
		if victim.is_local:
			NetworkManager.send_kb_ko(victim.player_id)
			# Optimistically teleport back to arena briefly to avoid spamming packets while waiting for relay
			victim.respawn_at(Vector2(KnockbackConfig.MAIN_SPAWN_X, KnockbackConfig.MAIN_SPAWN_Y))
		return

	# Solo authoritative KO
	var attacker_id: String = victim.get_valid_last_attacker()
	_process_ko_local(victim, attacker_id)

func _process_ko_local(victim: KnockbackPlayer, attacker_id: String) -> void:
	victim.lives = maxi(0, victim.lives - 1)
	AudioManager.play_kb_ko()
	_add_shake(9.0)

	var attacker: KnockbackPlayer = _players_by_id.get(attacker_id) as KnockbackPlayer
	if attacker != null and attacker != victim:
		attacker.kills += 1
		attacker.coins += KnockbackConfig.COINS_PER_KO
		attacker.fragility *= 0.5
		attacker.update_labels()
		attacker.stats_changed.emit(attacker)
		_spawn_popup(attacker.global_position, "KO! +%dc" % KnockbackConfig.COINS_PER_KO, Color("#4ade80"))
		hud.show_banner("%s blasted %s off!" % [attacker.display_name, victim.display_name], Color("#fde047"), 2.1)
	else:
		hud.show_banner("%s fell off!" % victim.display_name, Color("#fca5a5"), 1.8)

	if victim.lives <= 0:
		victim.set_eliminated()
		if victim.is_local:
			hud.show_banner("ELIMINATED — Spectating", Color("#f87171"), 3.0)
	else:
		var rx: float = KnockbackConfig.MAIN_SPAWN_X + randf_range(-80.0, 80.0)
		victim.respawn_at(Vector2(rx, KnockbackConfig.MAIN_SPAWN_Y - 12.0))

	_refresh_scoreboard()
	_check_solo_match_end()

func _check_solo_match_end() -> void:
	if _match_ended or GameState.is_multiplayer:
		return
	var alive: Array[KnockbackPlayer] = []
	for pid in _players_by_id:
		var p: KnockbackPlayer = _players_by_id[pid] as KnockbackPlayer
		if p != null and not p.eliminated:
			alive.append(p)
	if alive.size() <= 1:
		_match_ended = true
		var title: String = "Match Over!"
		if alive.size() == 1:
			title = "%s Wins!" % alive[0].display_name
		hud.show_end_screen(title, _build_leaderboard(), true)

func _build_leaderboard() -> Array:
	var list: Array = []
	for pid in _players_by_id:
		var p: KnockbackPlayer = _players_by_id[pid] as KnockbackPlayer
		if p == null:
			continue
		list.append({
			"id": p.player_id,
			"name": p.display_name,
			"color_index": p.color_index,
			"lives": p.lives,
			"fragility": p.fragility,
			"kills": p.kills,
			"coins": p.coins,
		})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la: int = int(a.get("lives", 0))
		var lb: int = int(b.get("lives", 0))
		if la != lb:
			return la > lb
		var ka: int = int(a.get("kills", 0))
		var kb: int = int(b.get("kills", 0))
		if ka != kb:
			return ka > kb
		return int(a.get("coins", 0)) > int(b.get("coins", 0))
	)
	return list

func _refresh_scoreboard() -> void:
	hud.update_scoreboard(_build_leaderboard())

func _on_player_stats_changed(p: KnockbackPlayer) -> void:
	if p == _local_player:
		hud.update_local_player(p)

func _on_upgrade_clicked(branch: String) -> void:
	if _match_ended or _local_player == null or _local_player.eliminated:
		return
	if GameState.is_multiplayer:
		var lv: int = _local_player.get_upgrade_level(branch)
		var cost: int = KnockbackConfig.get_upgrade_cost(branch, lv)
		if cost >= 0 and _local_player.coins >= cost:
			NetworkManager.send_kb_upgrade(branch)
	else:
		_local_player.try_buy_upgrade(branch)
		hud.update_local_player(_local_player)

func _on_lobby_clicked() -> void:
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")

func _on_play_again_clicked() -> void:
	get_tree().change_scene_to_file("res://scenes/KnockbackWorld.tscn")

# ---- Multiplayer signal handlers ----

func _on_remote_state(player_id: String, data: Dictionary) -> void:
	var p: KnockbackPlayer = _players_by_id.get(player_id) as KnockbackPlayer
	if p != null and p.is_remote:
		p.apply_remote_state(data)

func _on_kb_shot_received(shooter_id: String, data: Dictionary) -> void:
	var shooter: KnockbackPlayer = _players_by_id.get(shooter_id) as KnockbackPlayer
	var color: Color = GameState.get_color(shooter.color_index) if shooter != null else Color("#fde047")
	var origin := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var vel := Vector2(float(data.get("vx", 0.0)), float(data.get("vy", 0.0)))
	var frag_delta: float = float(data.get("frag", 18.0))
	var power: float = float(data.get("power", 360.0))
	if shooter != null and vel.length_squared() > 1.0:
		shooter.aim_dir = vel.normalized()
	_spawn_projectile(shooter_id, color, origin, vel, frag_delta, power, false, true)

func _on_kb_hit_applied(data: Dictionary) -> void:
	var victim_id: String = str(data.get("victim_id", ""))
	var attacker_id: String = str(data.get("attacker_id", data.get("shooter_id", "")))
	var frag_delta: float = float(data.get("frag_delta", 18.0))
	var power: float = float(data.get("power", 360.0))
	var dir := Vector2(float(data.get("dir_x", 1.0)), float(data.get("dir_y", 0.0)))

	var victim: KnockbackPlayer = _players_by_id.get(victim_id) as KnockbackPlayer
	if victim != null:
		if data.has("fragility"):
			victim.fragility = clampf(float(data.get("fragility", victim.fragility)), 0.0, KnockbackConfig.FRAGILITY_MAX)
			victim.apply_knockback(0.0, power, dir, attacker_id, victim.is_local)
		else:
			victim.apply_knockback(frag_delta, power, dir, attacker_id, victim.is_local)
		AudioManager.play_kb_hit(victim.fragility)
		_spawn_popup(victim.global_position, "+%d%%" % int(round(frag_delta)), KnockbackConfig.get_fragility_color(victim.fragility))
		_add_shake(5.0 if victim.is_local else 2.5)
	_refresh_scoreboard()

func _on_kb_ko_applied(data: Dictionary) -> void:
	var victim_id: String = str(data.get("victim_id", ""))
	var attacker_id: String = str(data.get("attacker_id", ""))
	var victim: KnockbackPlayer = _players_by_id.get(victim_id) as KnockbackPlayer
	var attacker: KnockbackPlayer = _players_by_id.get(attacker_id) as KnockbackPlayer

	AudioManager.play_kb_ko()
	_add_shake(9.0)

	if victim != null:
		if data.has("victim_lives"):
			victim.lives = int(data.get("victim_lives", victim.lives))
		else:
			victim.lives = maxi(0, victim.lives - 1)
		if data.has("victim_fragility"):
			victim.fragility = float(data.get("victim_fragility", victim.fragility))
		if victim.lives <= 0:
			victim.set_eliminated()
			if victim.is_local:
				hud.show_banner("ELIMINATED — Spectating", Color("#f87171"), 3.0)
		elif victim.is_local:
			victim.respawn_at(Vector2(KnockbackConfig.MAIN_SPAWN_X, KnockbackConfig.MAIN_SPAWN_Y))

	if attacker != null and attacker != victim:
		if data.has("attacker_kills"):
			attacker.kills = int(data.get("attacker_kills", attacker.kills))
		if data.has("attacker_coins"):
			attacker.coins = int(data.get("attacker_coins", attacker.coins))
		if data.has("attacker_fragility"):
			attacker.fragility = float(data.get("attacker_fragility", attacker.fragility))
		attacker.update_labels()
		var v_name: String = victim.display_name if victim != null else "a rival"
		hud.show_banner("%s blasted %s off!" % [attacker.display_name, v_name], Color("#fde047"), 2.1)
	elif victim != null:
		hud.show_banner("%s fell off!" % victim.display_name, Color("#fca5a5"), 1.8)

	_refresh_scoreboard()

func _on_kb_stats_updated(players_stats: Array) -> void:
	for st in players_stats:
		if typeof(st) != TYPE_DICTIONARY:
			continue
		var pid: String = str(st.get("id", ""))
		var p: KnockbackPlayer = _players_by_id.get(pid) as KnockbackPlayer
		if p == null:
			continue
		if st.has("lives"):
			p.lives = int(st.get("lives", p.lives))
		if st.has("fragility"):
			p.fragility = float(st.get("fragility", p.fragility))
		if st.has("kills"):
			p.kills = int(st.get("kills", p.kills))
		if st.has("coins"):
			p.coins = int(st.get("coins", p.coins))
		if st.has("upgrades") and typeof(st.get("upgrades")) == TYPE_DICTIONARY:
			var prev_mag: int = p.get_max_ammo()
			p.upgrades = (st.get("upgrades") as Dictionary).duplicate()
			if p.get_max_ammo() > prev_mag:
				p.ammo = p.get_max_ammo()
				p.reloading = false
		if p.lives <= 0 and not p.eliminated:
			p.set_eliminated()
		p.update_labels()
	if _local_player != null:
		hud.update_local_player(_local_player)
	_refresh_scoreboard()

func _on_game_ended(mode: String, leaderboard: Array) -> void:
	if mode != GameState.MODE_KNOCKBACK and mode != "":
		return
	_match_ended = true
	var title: String = "Match Over!"
	if not leaderboard.is_empty():
		title = "%s Wins!" % str(leaderboard[0].get("name", "Winner"))
	hud.show_end_screen(title, leaderboard, false)
