extends Control

## Animated cozy pixel-art parallax backdrop for the Lobby / Game Selection screen.
## Smoothly cross-fades between bright multi-biome sky (Don't Look Down)
## and warm twilight crystal cavern glow (Dig It Up).

const SKY_DLD_TOP := Color("#1c2b6e")
const SKY_DLD_MID := Color("#3b8ef0")
const SKY_DLD_LOW := Color("#88d4ff")
const SKY_DLD_HOR := Color("#ffe9c8")

const SKY_DIG_TOP := Color("#1a1533")
const SKY_DIG_MID := Color("#3e2848")
const SKY_DIG_LOW := Color("#7a4438")
const SKY_DIG_HOR := Color("#d48644")

var _time: float = 0.0
var _dig_blend: float = 0.0
var _dig_target: float = 0.0

var _stars: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _motes: Array[Dictionary] = []

var _tex_island_meadow: Texture2D
var _tex_island_autumn: Texture2D
var _tex_island_snow: Texture2D
var _tex_island_cosmic: Texture2D
var _tex_cloud: Texture2D
var _tex_flag: Texture2D
var _tex_star: Texture2D
var _tex_pick_gold: Texture2D
var _tex_pick_diamond: Texture2D
var _tex_block_gold: Texture2D
var _tex_block_ruby: Texture2D
var _tex_block_diamond: Texture2D

var _left_blob: TextureRect
var _right_blob: TextureRect
var _left_blob_frames: Array[AtlasTexture] = []
var _right_blob_frames: Array[AtlasTexture] = []
var _last_frame_idx: int = -1

var _left_prop_dld: TextureRect
var _left_prop_dig: TextureRect
var _right_prop_dld: TextureRect
var _right_prop_dig: TextureRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex_island_meadow = load("res://assets/sprites/terr_meadow_island.png") as Texture2D
	_tex_island_autumn = load("res://assets/sprites/terr_autumn_island.png") as Texture2D
	_tex_island_snow = load("res://assets/sprites/terr_snow_island.png") as Texture2D
	_tex_island_cosmic = load("res://assets/sprites/terr_cosmic_island.png") as Texture2D
	_tex_cloud = load("res://assets/sprites/terr_cloud.png") as Texture2D
	_tex_flag = load("res://assets/sprites/prop_flag_2d.png") as Texture2D
	_tex_star = load("res://assets/sprites/prop_star_2d.png") as Texture2D
	_tex_pick_gold = load("res://assets/sprites/dig_pickaxe_3.png") as Texture2D
	_tex_pick_diamond = load("res://assets/sprites/dig_pickaxe_7.png") as Texture2D
	_tex_block_gold = load("res://assets/sprites/dig_block_4.png") as Texture2D
	_tex_block_ruby = load("res://assets/sprites/dig_block_6.png") as Texture2D
	_tex_block_diamond = load("res://assets/sprites/dig_block_7.png") as Texture2D

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226

	for i in range(42):
		_stars.append({
			"x": rng.randf_range(0.02, 0.98),
			"y": rng.randf_range(0.03, 0.52),
			"r": rng.randf_range(1.5, 3.6),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(1.2, 3.0),
			"tint": Color("#fff8d6") if i % 2 == 0 else Color("#bce8ff"),
		})

	for i in range(7):
		_clouds.append({
			"x": rng.randf_range(-0.15, 1.05),
			"y": rng.randf_range(0.10, 0.78),
			"scale": rng.randf_range(0.45, 0.95),
			"speed": rng.randf_range(0.008, 0.024),
			"alpha": rng.randf_range(0.45, 0.85),
		})

	for i in range(24):
		_motes.append({
			"x": rng.randf_range(0.02, 0.98),
			"y": rng.randf_range(0.0, 1.0),
			"r": rng.randf_range(2.0, 4.5),
			"speed": rng.randf_range(0.022, 0.055),
			"drift": rng.randf_range(0.0, TAU),
		})

	_setup_side_actors()

func set_dig_theme(is_dig: bool) -> void:
	_dig_target = 1.0 if is_dig else 0.0

func _setup_side_actors() -> void:
	var coral_tex := load("res://assets/sprites/blob_coral.png") as Texture2D
	var teal_tex := load("res://assets/sprites/blob_teal.png") as Texture2D
	for f in range(6):
		var a1 := AtlasTexture.new()
		a1.atlas = coral_tex
		a1.region = Rect2(f * 128, 0, 128, 128)
		_left_blob_frames.append(a1)
		var a2 := AtlasTexture.new()
		a2.atlas = teal_tex
		a2.region = Rect2(f * 128, 0, 128, 128)
		_right_blob_frames.append(a2)

	_left_blob = _make_sprite_rect(_left_blob_frames[0], Vector2(88, 88))
	_right_blob = _make_sprite_rect(_right_blob_frames[0], Vector2(88, 88))
	_right_blob.flip_h = true

	_left_prop_dld = _make_sprite_rect(_tex_flag, Vector2(62, 92))
	_left_prop_dig = _make_sprite_rect(_tex_pick_gold, Vector2(72, 72))
	_right_prop_dld = _make_sprite_rect(_tex_star, Vector2(58, 58))
	_right_prop_dig = _make_sprite_rect(_tex_block_diamond, Vector2(66, 66))

	add_child(_left_prop_dld)
	add_child(_left_prop_dig)
	add_child(_right_prop_dld)
	add_child(_right_prop_dig)
	add_child(_left_blob)
	add_child(_right_blob)

func _make_sprite_rect(tex: Texture2D, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.size = sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func _process(delta: float) -> void:
	_time += delta
	_dig_blend = lerpf(_dig_blend, _dig_target, clampf(delta * 4.2, 0.0, 1.0))

	for c in _clouds:
		c["x"] = float(c["x"]) + float(c["speed"]) * delta
		if float(c["x"]) > 1.18:
			c["x"] = -0.18

	for m in _motes:
		m["y"] = float(m["y"]) - float(m["speed"]) * delta
		if float(m["y"]) < -0.05:
			m["y"] = 1.05

	var w: float = maxf(size.x, 320.0)
	var h: float = maxf(size.y, 240.0)
	var bob_l: float = sin(_time * 1.9) * 10.0
	var bob_r: float = sin(_time * 1.65 + 1.8) * 12.0

	# Position side mascots and props nicely on the flanking islands
	if _left_blob:
		_left_blob.position = Vector2(w * 0.12 - 44.0, h * 0.62 - 84.0 + bob_l - absf(sin(_time * 3.1)) * 14.0)
	if _right_blob:
		_right_blob.position = Vector2(w * 0.88 - 44.0, h * 0.56 - 84.0 + bob_r - absf(cos(_time * 2.7)) * 10.0)

	if _left_prop_dld:
		_left_prop_dld.position = Vector2(w * 0.065 - 12.0, h * 0.62 - 88.0 + bob_l)
		_left_prop_dld.modulate.a = 1.0 - _dig_blend
	if _left_prop_dig:
		_left_prop_dig.position = Vector2(w * 0.08 - 32.0, h * 0.42 - 36.0 + sin(_time * 2.2) * 10.0)
		_left_prop_dig.rotation = sin(_time * 1.4) * 0.18
		_left_prop_dig.pivot_offset = _left_prop_dig.size * 0.5
		_left_prop_dig.modulate.a = _dig_blend

	if _right_prop_dld:
		_right_prop_dld.position = Vector2(w * 0.88 - 29.0, h * 0.31 + sin(_time * 2.4 + 0.7) * 9.0)
		_right_prop_dld.modulate.a = 1.0 - _dig_blend
	if _right_prop_dig:
		_right_prop_dig.position = Vector2(w * 0.89 - 33.0, h * 0.33 + sin(_time * 2.0 + 1.0) * 10.0)
		_right_prop_dig.modulate.a = _dig_blend

	# Hide side props on very narrow screens so they never overlap the card
	var show_sides: bool = w >= 900.0
	if _left_blob: _left_blob.visible = show_sides
	if _right_blob: _right_blob.visible = show_sides
	if _left_prop_dld: _left_prop_dld.visible = show_sides and _dig_blend < 0.99
	if _left_prop_dig: _left_prop_dig.visible = show_sides and _dig_blend > 0.01
	if _right_prop_dld: _right_prop_dld.visible = show_sides and _dig_blend < 0.99
	if _right_prop_dig: _right_prop_dig.visible = show_sides and _dig_blend > 0.01

	# Cycle cute mascot idle/jump animation frames
	var seq: Array[int] = [0, 1, 2, 3, 4, 0, 1, 5]
	var f_idx: int = seq[int(_time * 3.0) % seq.size()]
	if f_idx != _last_frame_idx:
		_last_frame_idx = f_idx
		if _left_blob:
			_left_blob.texture = _left_blob_frames[f_idx]
		if _right_blob:
			_right_blob.texture = _right_blob_frames[(f_idx + 2) % _right_blob_frames.size()]

	queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0:
		return

	# 1. Smooth multi-stop sky gradient cross-fading between DLD & Dig It Up
	var c_top := SKY_DLD_TOP.lerp(SKY_DIG_TOP, _dig_blend)
	var c_mid := SKY_DLD_MID.lerp(SKY_DIG_MID, _dig_blend)
	var c_low := SKY_DLD_LOW.lerp(SKY_DIG_LOW, _dig_blend)
	var c_hor := SKY_DLD_HOR.lerp(SKY_DIG_HOR, _dig_blend)

	var bands: int = 36
	var band_h: float = ceilf(h / float(bands)) + 1.0
	for i in range(bands):
		var t: float = float(i) / float(bands - 1)
		var col: Color
		if t < 0.35:
			col = c_top.lerp(c_mid, t / 0.35)
		elif t < 0.72:
			col = c_mid.lerp(c_low, (t - 0.35) / 0.37)
		else:
			col = c_low.lerp(c_hor, (t - 0.72) / 0.28)
		draw_rect(Rect2(0.0, float(i) * (h / float(bands)), w, band_h), col)

	# 2. Soft radiant halo behind the center card
	var center := Vector2(w * 0.5, h * 0.46)
	var glow_col := Color("#fff3c4").lerp(Color("#ffb85c"), _dig_blend)
	draw_circle(center, minf(w, h) * 0.44, Color(glow_col.r, glow_col.g, glow_col.b, 0.08))
	draw_circle(center, minf(w, h) * 0.30, Color(glow_col.r, glow_col.g, glow_col.b, 0.11))

	# 3. Twinkling upper sky stars / cavern crystal glints
	for s in _stars:
		var pulse: float = 0.45 + 0.55 * sin(_time * float(s["speed"]) + float(s["phase"]))
		var sx: float = float(s["x"]) * w
		var sy: float = float(s["y"]) * h
		var sr: float = float(s["r"]) * (0.75 + 0.35 * pulse)
		var base_a: float = lerpf(0.35, 0.90, _dig_blend) if sy > h * 0.22 else 0.92
		var tc: Color = s["tint"]
		draw_rect(Rect2(sx - sr * 0.5, sy - sr * 0.5, sr, sr), Color(tc.r, tc.g, tc.b, pulse * base_a))
		if sr > 2.6:
			draw_rect(Rect2(sx - sr * 1.1, sy - 0.7, sr * 2.2, 1.4), Color(tc.r, tc.g, tc.b, pulse * base_a * 0.55))
			draw_rect(Rect2(sx - 0.7, sy - sr * 1.1, 1.4, sr * 2.2), Color(tc.r, tc.g, tc.b, pulse * base_a * 0.55))

	# 4. Drifting pixel clouds (softened during Dig theme)
	var cloud_vis: float = 1.0 - _dig_blend * 0.68
	if _tex_cloud and cloud_vis > 0.05:
		for c in _clouds:
			var sc: float = float(c["scale"])
			var cw: float = 210.0 * sc
			var ch: float = 95.0 * sc
			var cx: float = float(c["x"]) * w - cw * 0.5
			var cy: float = float(c["y"]) * h - ch * 0.5
			var tint := Color(1.0, 0.98, 0.94).lerp(Color(0.95, 0.72, 0.58), _dig_blend)
			tint.a = float(c["alpha"]) * cloud_vis
			draw_texture_rect(_tex_cloud, Rect2(cx, cy, cw, ch), false, tint)

	# 5. Flanking floating biome islands (visible on standard/wide desktop screens)
	if w >= 900.0:
		var bob_l: float = sin(_time * 1.9) * 10.0
		var bob_r: float = sin(_time * 1.65 + 1.8) * 12.0
		var bob_tl: float = sin(_time * 1.3 + 0.5) * 7.0
		var bob_tr: float = sin(_time * 1.5 + 2.6) * 8.0

		# Distant smaller upper islands
		if _tex_island_snow:
			var snow_a: float = 0.85 * (1.0 - _dig_blend * 0.45)
			draw_texture_rect(_tex_island_snow, Rect2(w * 0.14 - 72.0, h * 0.18 + bob_tl, 144.0, 92.0), false, Color(1, 1, 1, snow_a))
		if _tex_island_cosmic:
			draw_texture_rect(_tex_island_cosmic, Rect2(w * 0.86 - 78.0, h * 0.16 + bob_tr, 156.0, 98.0), false, Color(1, 1, 1, 0.92))

		# Hero foreground side islands
		if _tex_island_meadow:
			draw_texture_rect(_tex_island_meadow, Rect2(w * 0.11 - 130.0, h * 0.62 - 28.0 + bob_l, 260.0, 168.0), false, Color(1, 1, 1, 1.0 - _dig_blend * 0.28))
		if _tex_island_autumn:
			draw_texture_rect(_tex_island_autumn, Rect2(w * 0.89 - 125.0, h * 0.56 - 26.0 + bob_r, 250.0, 160.0), false, Color(1, 1, 1, 1.0 - _dig_blend * 0.25))

		# Floating ore blocks peeking around corners during Dig It Up selection
		if _dig_blend > 0.02:
			if _tex_block_gold:
				draw_texture_rect(_tex_block_gold, Rect2(w * 0.17 - 28.0, h * 0.78 + sin(_time * 2.1) * 7.0, 56.0, 56.0), false, Color(1, 1, 1, _dig_blend * 0.92))
			if _tex_block_ruby:
				draw_texture_rect(_tex_block_ruby, Rect2(w * 0.82 - 28.0, h * 0.76 + cos(_time * 2.0) * 7.0, 56.0, 56.0), false, Color(1, 1, 1, _dig_blend * 0.92))

	# 6. Rising cozy fireflies / sparkle motes
	var mote_col := Color("#fff8d6").lerp(Color("#ffd166"), _dig_blend)
	for m in _motes:
		var mx: float = float(m["x"]) * w + sin(_time * 1.4 + float(m["drift"])) * 14.0
		var my: float = float(m["y"]) * h
		var mr: float = float(m["r"])
		var a: float = (0.35 + 0.35 * sin(_time * 2.6 + float(m["drift"]))) * sin(clampf(float(m["y"]), 0.0, 1.0) * PI)
		draw_rect(Rect2(mx - mr * 0.5, my - mr * 0.5, mr, mr), Color(mote_col.r, mote_col.g, mote_col.b, maxf(0.0, a)))

	# 7. Subtle soft bottom horizon mist
	draw_rect(Rect2(0.0, h - 54.0, w, 54.0), Color(c_hor.r, c_hor.g, c_hor.b, 0.12))
