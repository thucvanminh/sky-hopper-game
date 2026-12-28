extends Node2D

## Main playable scene for Farmchain Co-op (1024x640 shared farm centered in viewport).
## Supports offline Solo Practice and online Co-op multiplayer via NetworkManager.

const FarmDataRef = preload("res://scripts/farm/FarmData.gd")
const FarmPlotScene: PackedScene = preload("res://scenes/FarmPlot.tscn")
const FarmPlayerScene: PackedScene = preload("res://scenes/FarmPlayer.tscn")
const FarmHUDScene: PackedScene = preload("res://scenes/FarmHUD.tscn")

var _state: Dictionary = {}
var _plots: Array[FarmPlot] = []
var _stations: Dictionary = {} # station_id -> { area, sprite, ring, label }
var _player: FarmPlayer
var _hud: FarmHUD
var _camera: Camera2D
var _remote_players: Dictionary = {} # id -> { root, sprite, label, target, facing, frame }

var _prompt_panel: PanelContainer
var _prompt_label: Label
var _particles_layer: Node2D

var _selected_crop_id: String = "corn"
var _nearest_type: String = "" # "" | "plot" | "station"
var _nearest_plot_idx: int = -1
var _nearest_station_id: String = ""
var _hovered_station_id: String = ""

var _remaining_sec: float = 300.0
var _local_end_ms: int = 0
var _match_ended: bool = false
var _net_timer: float = 0.0
var _hud_dirty: bool = true
var _time: float = 0.0

var _particles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _flowers: Array[Dictionary] = []
var _grass_tufts: Array[Dictionary] = []
var _trees: Array[Dictionary] = []
var _bushes: Array[Dictionary] = []
var _rocks: Array[Dictionary] = []
var _butterflies: Array[Dictionary] = []
var _fireflies: Array[Dictionary] = []
var _ambient_layer: Node2D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20261227
	_state = FarmDataRef.create_default_state()
	_ensure_contribution_entry(GameState.local_player_id, GameState.player_name, GameState.color_index)

	_remaining_sec = float(GameState.match_duration_sec)
	if GameState.match_ends_at_ms > 0 and GameState.is_multiplayer:
		var now_unix_ms: int = int(Time.get_unix_time_from_system() * 1000.0)
		_remaining_sec = maxf(0.0, float(GameState.match_ends_at_ms - now_unix_ms) / 1000.0)
	_local_end_ms = Time.get_ticks_msec() + int(_remaining_sec * 1000.0)

	_seed_decorative_flowers()
	_seed_wow_scenery()

	_camera = Camera2D.new()
	_camera.position = Vector2(FarmDataRef.FARM_WIDTH * 0.5, FarmDataRef.FARM_HEIGHT * 0.5)
	_camera.zoom = Vector2(1.0, 1.0)
	add_child(_camera)

	_build_stations()
	_build_plots()
	_build_player()

	_ambient_layer = Node2D.new()
	_ambient_layer.z_index = 18
	_ambient_layer.draw.connect(_draw_ambient_life)
	add_child(_ambient_layer)

	_particles_layer = Node2D.new()
	_particles_layer.z_index = 20
	_particles_layer.draw.connect(_draw_particles_and_popups)
	add_child(_particles_layer)

	_build_prompt_badge()

	_hud = FarmHUDScene.instantiate() as FarmHUD
	add_child(_hud)
	var quiz_scene: PackedScene = preload("res://scenes/QuizOverlay.tscn")
	add_child(quiz_scene.instantiate())
	_connect_hud()
	_connect_network()

	_hud.set_selected_crop(_selected_crop_id)
	_hud.update_state(_state)
	_hud.update_timer(_remaining_sec)
	_hud.show_toast("Welcome to Farmchain Co-op! Press E / Enter or click plots.", Color("#bbf7d0"))
	queue_redraw()

func _seed_decorative_flowers() -> void:
	var flower_colors: Array[Color] = [
		Color("#fff7b2"),
		Color("#ffb3c6"),
		Color("#a8e6cf"),
		Color("#ffd6a5"),
		Color("#c9b6ff"),
	]
	for _i in range(96):
		var fx: float = _rng.randf_range(52.0, FarmDataRef.FARM_WIDTH - 52.0)
		var fy: float = _rng.randf_range(56.0, FarmDataRef.FARM_HEIGHT - 56.0)
		# Keep out of central plot field
		var inside_grid: bool = (
			fx > FarmDataRef.GRID_ORIGIN.x - 30.0
			and fx < FarmDataRef.GRID_ORIGIN.x + FarmDataRef.GRID_WIDTH + 30.0
			and fy > FarmDataRef.GRID_ORIGIN.y - 30.0
			and fy < FarmDataRef.GRID_ORIGIN.y + FarmDataRef.GRID_HEIGHT + 30.0
		)
		if inside_grid:
			continue
		var near_station: bool = false
		for sid in FarmDataRef.STATION_DEFS.keys():
			var spos: Vector2 = FarmDataRef.STATION_DEFS[sid]["pos"] as Vector2
			if spos.distance_to(Vector2(fx, fy)) < 88.0:
				near_station = true
				break
		if near_station:
			continue
		_flowers.append({
			"pos": Vector2(fx, fy),
			"col": flower_colors[_rng.randi() % flower_colors.size()],
			"size": 4.5 if _rng.randf() > 0.35 else 3.2,
		})

func _seed_wow_scenery() -> void:
	# Lush grass blade tufts scattered across the expansive 3x farm
	for _i in range(160):
		var gx: float = _rng.randf_range(-140.0, FarmDataRef.FARM_WIDTH + 140.0)
		var gy: float = _rng.randf_range(-90.0, FarmDataRef.FARM_HEIGHT + 90.0)
		if (
			gx > FarmDataRef.GRID_ORIGIN.x - 24.0
			and gx < FarmDataRef.GRID_ORIGIN.x + FarmDataRef.GRID_WIDTH + 24.0
			and gy > FarmDataRef.GRID_ORIGIN.y - 24.0
			and gy < FarmDataRef.GRID_ORIGIN.y + FarmDataRef.GRID_HEIGHT + 24.0
		):
			continue
		_grass_tufts.append({
			"pos": Vector2(gx, gy),
			"phase": _rng.randf_range(0.0, TAU),
			"col": Color("#3b7a38") if _rng.randf() < 0.5 else Color("#6ab354"),
		})

	# Cozy berry bushes decorating the yard
	var bush_positions: Array[Vector2] = [
		Vector2(140.0, 420.0), Vector2(180.0, 680.0),
		Vector2(1650.0, 440.0), Vector2(1610.0, 690.0),
		Vector2(540.0, 175.0), Vector2(1240.0, 175.0),
		Vector2(520.0, 950.0), Vector2(1270.0, 950.0),
		Vector2(420.0, 560.0), Vector2(1372.0, 560.0),
	]
	for bp in bush_positions:
		_bushes.append({ "pos": bp, "berries": _rng.randf() < 0.7 })

	# Mossy garden boulders
	_rocks = [
		{ "pos": Vector2(160.0, 150.0), "r": 18.0 },
		{ "pos": Vector2(1640.0, 165.0), "r": 21.0 },
		{ "pos": Vector2(150.0, 980.0), "r": 20.0 },
		{ "pos": Vector2(1635.0, 980.0), "r": 17.0 },
		{ "pos": Vector2(730.0, 165.0), "r": 14.0 },
		{ "pos": Vector2(1060.0, 165.0), "r": 15.0 },
	]

	# Rich orchard framing the 3x farm perimeter (22 oak & blossom trees)
	_trees = [
		{ "pos": Vector2(-58.0, 90.0), "kind": "oak", "scale": 1.25 },
		{ "pos": Vector2(-82.0, 290.0), "kind": "blossom", "scale": 1.15 },
		{ "pos": Vector2(-52.0, 520.0), "kind": "oak", "scale": 1.30 },
		{ "pos": Vector2(-84.0, 760.0), "kind": "blossom", "scale": 1.18 },
		{ "pos": Vector2(-50.0, 980.0), "kind": "oak", "scale": 1.22 },
		{ "pos": Vector2(1850.0, 95.0), "kind": "blossom", "scale": 1.22 },
		{ "pos": Vector2(1878.0, 310.0), "kind": "oak", "scale": 1.28 },
		{ "pos": Vector2(1846.0, 540.0), "kind": "blossom", "scale": 1.16 },
		{ "pos": Vector2(1880.0, 770.0), "kind": "oak", "scale": 1.25 },
		{ "pos": Vector2(1848.0, 995.0), "kind": "blossom", "scale": 1.20 },
		{ "pos": Vector2(170.0, -34.0), "kind": "oak", "scale": 1.05 },
		{ "pos": Vector2(440.0, -44.0), "kind": "blossom", "scale": 1.12 },
		{ "pos": Vector2(730.0, -38.0), "kind": "oak", "scale": 1.08 },
		{ "pos": Vector2(1060.0, -42.0), "kind": "blossom", "scale": 1.10 },
		{ "pos": Vector2(1380.0, -36.0), "kind": "oak", "scale": 1.06 },
		{ "pos": Vector2(1630.0, -40.0), "kind": "blossom", "scale": 1.14 },
		{ "pos": Vector2(180.0, 1170.0), "kind": "blossom", "scale": 1.08 },
		{ "pos": Vector2(470.0, 1182.0), "kind": "oak", "scale": 1.16 },
		{ "pos": Vector2(1320.0, 1182.0), "kind": "oak", "scale": 1.14 },
		{ "pos": Vector2(1610.0, 1172.0), "kind": "blossom", "scale": 1.10 },
		# Inner scenic accents far from plots
		{ "pos": Vector2(430.0, 130.0), "kind": "oak", "scale": 0.90 },
		{ "pos": Vector2(1360.0, 130.0), "kind": "blossom", "scale": 0.92 },
	]

	# Fluttering pixel butterflies
	var bf_cols: Array[Color] = [
		Color("#ff99b8"),
		Color("#ffe066"),
		Color("#7dd3fc"),
		Color("#d8b4fe"),
		Color("#86efac"),
	]
	for i in range(10):
		_butterflies.append({
			"anchor": Vector2(_rng.randf_range(180.0, FarmDataRef.FARM_WIDTH - 180.0), _rng.randf_range(140.0, FarmDataRef.FARM_HEIGHT - 140.0)),
			"radius": _rng.randf_range(54.0, 118.0),
			"speed": _rng.randf_range(0.50, 0.95),
			"phase": _rng.randf_range(0.0, TAU),
			"col": bf_cols[i % bf_cols.size()],
		})

	# Drifting golden sunlit pollen / firefly motes
	for _i in range(46):
		_fireflies.append({
			"pos": Vector2(_rng.randf_range(-100.0, FarmDataRef.FARM_WIDTH + 100.0), _rng.randf_range(-60.0, FarmDataRef.FARM_HEIGHT + 60.0)),
			"spd": _rng.randf_range(9.0, 22.0),
			"phase": _rng.randf_range(0.0, TAU),
			"size": _rng.randf_range(2.5, 4.8),
		})

func _draw() -> void:
	# Edge-to-edge lush meadow grass background (richer warm olive/emerald)
	draw_rect(Rect2(-600.0, -450.0, FarmDataRef.FARM_WIDTH + 1200.0, FarmDataRef.FARM_HEIGHT + 900.0), Color("#3f823f"))

	# Alternating cozy grass checker patches inside the 3x yard
	var tile: float = 64.0
	for gx in range(int(FarmDataRef.FARM_WIDTH / tile) + 1):
		for gy in range(int(FarmDataRef.FARM_HEIGHT / tile) + 1):
			var patch_col: Color = Color("#549c4b") if (gx + gy) % 2 == 0 else Color("#4a9043")
			draw_rect(Rect2(float(gx) * tile, float(gy) * tile, tile, tile), patch_col)

	# Warm golden-hour sunlit diagonal bands
	draw_rect(Rect2(0.0, 0.0, 320.0, FarmDataRef.FARM_HEIGHT), Color(1.0, 0.96, 0.72, 0.038))
	draw_rect(Rect2(580.0, 0.0, 460.0, FarmDataRef.FARM_HEIGHT), Color(1.0, 0.96, 0.72, 0.045))
	draw_rect(Rect2(1320.0, 0.0, 380.0, FarmDataRef.FARM_HEIGHT), Color(1.0, 0.96, 0.72, 0.035))

	# Enlarged glistening farm pond with wooden pier on the lower meadow
	var pond_pos := Vector2(896.0, 995.0)
	draw_circle(pond_pos + Vector2(0.0, 5.0), 108.0, Color("#6e8e4c"))
	draw_circle(pond_pos, 96.0, Color("#2f7ea6"))
	draw_circle(pond_pos + Vector2(-14.0, -10.0), 70.0, Color("#4eaad4"))
	draw_circle(pond_pos + Vector2(-24.0, -18.0), 34.0, Color("#7ecdf0"))
	# Lily pads & pink lotus blossoms
	draw_circle(pond_pos + Vector2(38.0, 12.0), 14.0, Color("#4ea454"))
	draw_circle(pond_pos + Vector2(-42.0, 22.0), 11.0, Color("#5ab45f"))
	draw_circle(pond_pos + Vector2(18.0, -34.0), 10.0, Color("#4a9b50"))
	draw_circle(pond_pos + Vector2(38.0, 10.0), 5.0, Color("#ffb3c6"))
	draw_circle(pond_pos + Vector2(-42.0, 20.0), 4.0, Color("#ffe0ec"))
	# Cozy wooden pier jutting into top edge of pond
	draw_rect(Rect2(874.0, 878.0, 44.0, 62.0), Color("#8c5e35"))
	draw_rect(Rect2(876.0, 878.0, 40.0, 58.0), Color("#b5804f"))
	for py_p in range(882, 938, 10):
		draw_rect(Rect2(876.0, float(py_p), 40.0, 2.0), Color("#6e4726"))
	draw_rect(Rect2(872.0, 932.0, 8.0, 14.0), Color("#5c3f26"))
	draw_rect(Rect2(912.0, 932.0, 8.0, 14.0), Color("#5c3f26"))

	# Cozy Red Barn / Farmhouse landmark at top-center meadow
	_draw_barn_landmark(Vector2(896.0, 152.0))

	# Raised timber-bordered field under the 8x5 plots
	var pad: float = 22.0
	var field_rect := Rect2(
		FarmDataRef.GRID_ORIGIN - Vector2(pad, pad),
		Vector2(FarmDataRef.GRID_WIDTH, FarmDataRef.GRID_HEIGHT) + Vector2(pad * 2.0, pad * 2.0)
	)
	draw_rect(Rect2(field_rect.position + Vector2(0.0, 8.0), field_rect.size + Vector2(0.0, 4.0)), Color(0.12, 0.24, 0.10, 0.45))
	draw_rect(field_rect.grow(6.0), Color("#5c3f26"))
	draw_rect(field_rect.grow(2.0), Color("#8c6239"))
	draw_rect(field_rect, Color("#b99260"))
	draw_rect(field_rect.grow(-6.0), Color("#9d7748"))
	for corner in [field_rect.position, Vector2(field_rect.end.x - 8.0, field_rect.position.y), Vector2(field_rect.position.x, field_rect.end.y - 8.0), field_rect.end - Vector2(8.0, 8.0)]:
		draw_rect(Rect2(corner, Vector2(8.0, 8.0)), Color("#e2c799"))

	# Broad cobblestone paths connecting all 4 corner stations to the central plot courtyard
	var paths: Array[Rect2] = [
		Rect2(280.0, 260.0, 320.0, 42.0),   # Well -> field
		Rect2(280.0, 302.0, 42.0, 120.0),   # Well down
		Rect2(1192.0, 260.0, 320.0, 42.0),  # Research -> field
		Rect2(1470.0, 302.0, 42.0, 120.0),  # Research down
		Rect2(280.0, 832.0, 320.0, 42.0),   # Upgrade -> field
		Rect2(280.0, 712.0, 42.0, 120.0),   # Upgrade up
		Rect2(1192.0, 832.0, 320.0, 42.0),  # Sell -> field
		Rect2(1470.0, 712.0, 42.0, 120.0),  # Sell up
		Rect2(874.0, 226.0, 44.0, 150.0),   # Barn -> field
		Rect2(874.0, 756.0, 44.0, 126.0),   # Field -> pond pier
	]
	for p in paths:
		draw_rect(p.grow(3.0), Color("#6e5435"))
		draw_rect(p, Color("#8f6f47"))
		if p.size.x >= p.size.y:
			var sx: float = p.position.x + 4.0
			var row_i: int = 0
			while sx < p.end.x - 8.0:
				draw_rect(Rect2(sx, p.position.y + 4.0, 18.0, 14.0), Color("#d4b686"))
				draw_rect(Rect2(sx + 2.0, p.position.y + 5.0, 11.0, 4.0), Color("#e5cca1"))
				draw_rect(Rect2(sx + 6.0 if (row_i % 2 == 0) else sx, p.position.y + 22.0, 16.0, 14.0), Color("#c6a676"))
				sx += 24.0
				row_i += 1
		else:
			var sy: float = p.position.y + 4.0
			var col_i: int = 0
			while sy < p.end.y - 8.0:
				draw_rect(Rect2(p.position.x + 4.0, sy, 14.0, 18.0), Color("#d4b686"))
				draw_rect(Rect2(p.position.x + 5.0, sy + 2.0, 5.0, 10.0), Color("#e5cca1"))
				draw_rect(Rect2(p.position.x + 22.0, sy + 5.0 if (col_i % 2 == 0) else sy, 14.0, 16.0), Color("#c6a676"))
				sy += 24.0
				col_i += 1

	# Soft wooden corner pads & warm stone rings for the 4 stations
	for sid in FarmDataRef.STATION_DEFS.keys():
		var spos: Vector2 = FarmDataRef.STATION_DEFS[sid]["pos"] as Vector2
		draw_circle(spos + Vector2(0.0, 14.0), 64.0, Color(0.16, 0.30, 0.12, 0.42))
		draw_circle(spos + Vector2(0.0, 10.0), 54.0, Color("#8c6842"))
		draw_circle(spos + Vector2(0.0, 10.0), 48.0, Color("#c9a878"))
		draw_circle(spos + Vector2(0.0, 8.0), 40.0, Color("#d8ba8c"))

	# Mossy garden boulders
	for rk in _rocks:
		var rp: Vector2 = rk["pos"] as Vector2
		var rr: float = float(rk["r"])
		draw_circle(rp + Vector2(0.0, 5.0), rr * 1.05, Color(0.12, 0.24, 0.10, 0.35))
		draw_circle(rp, rr, Color("#8b8d94"))
		draw_circle(rp + Vector2(-3.0, -3.0), rr * 0.72, Color("#a9acb3"))
		draw_circle(rp + Vector2(4.0, -5.0), rr * 0.42, Color("#5da356")) # moss patch

	# Cozy berry bushes
	for b in _bushes:
		var bp: Vector2 = b["pos"] as Vector2
		draw_circle(bp + Vector2(0.0, 10.0), 22.0, Color(0.10, 0.22, 0.08, 0.34))
		draw_circle(bp + Vector2(-10.0, 0.0), 16.0, Color("#357a38"))
		draw_circle(bp + Vector2(10.0, 0.0), 16.0, Color("#357a38"))
		draw_circle(bp + Vector2(0.0, -8.0), 18.0, Color("#4da146"))
		draw_circle(bp + Vector2(-5.0, -12.0), 10.0, Color("#73c458"))
		if bool(b["berries"]):
			draw_circle(bp + Vector2(-8.0, -4.0), 3.0, Color("#f43f5e"))
			draw_circle(bp + Vector2(6.0, -8.0), 3.0, Color("#fb7185"))
			draw_circle(bp + Vector2(2.0, 2.0), 3.0, Color("#f43f5e"))

	# Pixel decorative flowers (with tiny stem + petals + bright center)
	for f in _flowers:
		var fp: Vector2 = f["pos"] as Vector2
		var fcol: Color = f["col"] as Color
		var sz: float = float(f["size"])
		draw_rect(Rect2(fp + Vector2(-sz * 0.5, sz * 0.4), Vector2(sz, sz * 0.6)), Color("#2f612a"))
		draw_rect(Rect2(fp - Vector2(sz * 0.7, sz * 0.7), Vector2(sz * 1.4, sz * 1.4)), fcol)
		draw_rect(Rect2(fp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color("#fef08a"))

	# Cozy perimeter wooden fence with highlight bevels & shadow
	var fence_rect := Rect2(32.0, 36.0, FarmDataRef.FARM_WIDTH - 64.0, FarmDataRef.FARM_HEIGHT - 68.0)
	var rail_col: Color = Color("#9b6b3f")
	var rail_hi: Color = Color("#d49e6a")
	var post_col: Color = Color("#6e4726")
	var post_cap: Color = Color("#a8784d")

	draw_rect(Rect2(fence_rect.position.x, fence_rect.position.y + 8.0, fence_rect.size.x, 6.0), Color(0.10, 0.20, 0.08, 0.30))
	draw_rect(Rect2(fence_rect.position.x, fence_rect.end.y, fence_rect.size.x, 6.0), Color(0.10, 0.20, 0.08, 0.30))
	draw_rect(Rect2(fence_rect.position.x, fence_rect.position.y, fence_rect.size.x, 8.0), rail_col)
	draw_rect(Rect2(fence_rect.position.x, fence_rect.position.y, fence_rect.size.x, 3.0), rail_hi)
	draw_rect(Rect2(fence_rect.position.x, fence_rect.end.y - 8.0, fence_rect.size.x, 8.0), rail_col)
	draw_rect(Rect2(fence_rect.position.x, fence_rect.end.y - 8.0, fence_rect.size.x, 3.0), rail_hi)
	draw_rect(Rect2(fence_rect.position.x, fence_rect.position.y, 8.0, fence_rect.size.y), rail_col)
	draw_rect(Rect2(fence_rect.end.x - 8.0, fence_rect.position.y, 8.0, fence_rect.size.y), rail_col)

	var post_step: float = 80.0
	var px: float = fence_rect.position.x
	while px <= fence_rect.end.x + 1.0:
		draw_rect(Rect2(px - 5.0, fence_rect.position.y - 6.0, 10.0, 18.0), post_col)
		draw_rect(Rect2(px - 6.0, fence_rect.position.y - 8.0, 12.0, 4.0), post_cap)
		draw_rect(Rect2(px - 5.0, fence_rect.end.y - 12.0, 10.0, 18.0), post_col)
		draw_rect(Rect2(px - 6.0, fence_rect.end.y - 14.0, 12.0, 4.0), post_cap)
		px += post_step
	var py: float = fence_rect.position.y + post_step
	while py < fence_rect.end.y - 1.0:
		draw_rect(Rect2(fence_rect.position.x - 5.0, py - 6.0, 10.0, 16.0), post_col)
		draw_rect(Rect2(fence_rect.position.x - 6.0, py - 8.0, 12.0, 4.0), post_cap)
		draw_rect(Rect2(fence_rect.end.x - 5.0, py - 6.0, 10.0, 16.0), post_col)
		draw_rect(Rect2(fence_rect.end.x - 6.0, py - 8.0, 12.0, 4.0), post_cap)
		py += post_step

	# Cozy framing orchard trees
	for t in _trees:
		_draw_cozy_tree(t["pos"] as Vector2, str(t["kind"]), float(t["scale"]))

func _draw_barn_landmark(pos: Vector2) -> void:
	# Shadow
	draw_rect(Rect2(pos.x - 84.0, pos.y + 44.0, 168.0, 18.0), Color(0.10, 0.22, 0.08, 0.38))
	# Red barn walls
	draw_rect(Rect2(pos.x - 74.0, pos.y - 26.0, 148.0, 78.0), Color("#b5433b"))
	draw_rect(Rect2(pos.x - 74.0, pos.y - 26.0, 148.0, 6.0), Color("#d45d54"))
	# Double barn door with crisp white X trim
	draw_rect(Rect2(pos.x - 24.0, pos.y + 10.0, 48.0, 42.0), Color("#6e4726"))
	draw_rect(Rect2(pos.x - 24.0, pos.y + 10.0, 48.0, 4.0), Color("#fef3c7"))
	draw_line(Vector2(pos.x - 22.0, pos.y + 14.0), Vector2(pos.x + 22.0, pos.y + 50.0), Color("#fef3c7"), 3.0)
	draw_line(Vector2(pos.x + 22.0, pos.y + 14.0), Vector2(pos.x - 22.0, pos.y + 50.0), Color("#fef3c7"), 3.0)
	# Warm glowing loft window
	draw_rect(Rect2(pos.x - 12.0, pos.y - 16.0, 24.0, 18.0), Color("#fde68a"))
	draw_rect(Rect2(pos.x - 12.0, pos.y - 16.0, 24.0, 18.0), Color("#fef3c7"), false, 2.0)
	# Pitched wooden roof
	var roof_pts := PackedVector2Array([
		Vector2(pos.x - 88.0, pos.y - 20.0),
		Vector2(pos.x, pos.y - 68.0),
		Vector2(pos.x + 88.0, pos.y - 20.0),
	])
	draw_colored_polygon(roof_pts, Color("#5c3f26"))
	draw_line(Vector2(pos.x - 88.0, pos.y - 20.0), Vector2(pos.x, pos.y - 68.0), Color("#9e7045"), 5.0)
	draw_line(Vector2(pos.x, pos.y - 68.0), Vector2(pos.x + 88.0, pos.y - 20.0), Color("#9e7045"), 5.0)
	# Chimney
	draw_rect(Rect2(pos.x + 42.0, pos.y - 64.0, 16.0, 28.0), Color("#7f6c68"))

func _draw_cozy_tree(pos: Vector2, kind: String, sc: float) -> void:
	# Ground shadow
	draw_circle(pos + Vector2(0.0, 22.0 * sc), 32.0 * sc, Color(0.10, 0.22, 0.09, 0.34))
	# Trunk
	draw_rect(Rect2(pos.x - 8.0 * sc, pos.y - 4.0 * sc, 16.0 * sc, 28.0 * sc), Color("#6e4726"))
	draw_rect(Rect2(pos.x - 4.0 * sc, pos.y - 4.0 * sc, 5.0 * sc, 26.0 * sc), Color("#8c5e35"))
	# Layered pixel-ish foliage canopy
	var dark_c: Color = Color("#2f6b32") if kind == "oak" else Color("#c96b90")
	var mid_c: Color = Color("#4a9644") if kind == "oak" else Color("#ee96b8")
	var hi_c: Color = Color("#7cc75e") if kind == "oak" else Color("#ffd1e3")
	draw_circle(pos + Vector2(-16.0 * sc, -16.0 * sc), 24.0 * sc, dark_c)
	draw_circle(pos + Vector2(16.0 * sc, -16.0 * sc), 24.0 * sc, dark_c)
	draw_circle(pos + Vector2(0.0, -30.0 * sc), 28.0 * sc, mid_c)
	draw_circle(pos + Vector2(-12.0 * sc, -24.0 * sc), 20.0 * sc, mid_c)
	draw_circle(pos + Vector2(10.0 * sc, -24.0 * sc), 20.0 * sc, mid_c)
	draw_circle(pos + Vector2(-6.0 * sc, -38.0 * sc), 14.0 * sc, hi_c)
	draw_circle(pos + Vector2(8.0 * sc, -32.0 * sc), 10.0 * sc, hi_c)

func _draw_ambient_life() -> void:
	# Swaying grass tufts
	for g in _grass_tufts:
		var gp: Vector2 = g["pos"] as Vector2
		var sway: float = sin(_time * 2.4 + float(g["phase"])) * 2.0
		var gcol: Color = g["col"] as Color
		_ambient_layer.draw_line(gp, gp + Vector2(sway - 2.0, -6.0), gcol, 2.0)
		_ambient_layer.draw_line(gp + Vector2(3.0, 0.0), gp + Vector2(sway + 4.0, -5.0), gcol, 2.0)

	# Warm flickering lantern glows beside each corner station
	var lantern_offsets: Array[Vector2] = [
		Vector2(342.0, 276.0),
		Vector2(1450.0, 276.0),
		Vector2(342.0, 846.0),
		Vector2(1450.0, 846.0),
		Vector2(860.0, 198.0),
		Vector2(932.0, 198.0),
	]
	for i in range(lantern_offsets.size()):
		var lp: Vector2 = lantern_offsets[i]
		var flicker: float = 0.86 + 0.14 * sin(_time * 4.5 + float(i) * 1.7)
		_ambient_layer.draw_circle(lp, 28.0 * flicker, Color(1.0, 0.84, 0.40, 0.18 * flicker))
		_ambient_layer.draw_rect(Rect2(lp.x - 2.0, lp.y - 2.0, 4.0, 14.0), Color("#5c3f26"))
		_ambient_layer.draw_rect(Rect2(lp.x - 4.0, lp.y - 8.0, 8.0, 8.0), Color("#ffe066"))

	# Gentle rising chimney smoke puffs from the barn
	for s_i in range(4):
		var st: float = fmod(_time * 0.35 + float(s_i) * 0.25, 1.0)
		var sp := Vector2(946.0 + sin(_time * 1.4 + float(s_i)) * 8.0 + st * 14.0, 86.0 - st * 52.0)
		_ambient_layer.draw_circle(sp, 6.0 + st * 10.0, Color(0.96, 0.96, 0.94, (1.0 - st) * 0.34))

	# Animated rotating pixel windmill on the upper-left meadow hill
	var wm_pos := Vector2(180.0, 195.0)
	_ambient_layer.draw_circle(wm_pos + Vector2(0.0, 56.0), 34.0, Color(0.10, 0.22, 0.09, 0.32))
	var tower := PackedVector2Array([
		Vector2(wm_pos.x - 24.0, wm_pos.y + 56.0),
		Vector2(wm_pos.x - 14.0, wm_pos.y - 28.0),
		Vector2(wm_pos.x + 14.0, wm_pos.y - 28.0),
		Vector2(wm_pos.x + 24.0, wm_pos.y + 56.0),
	])
	_ambient_layer.draw_colored_polygon(tower, Color("#e7d3b0"))
	_ambient_layer.draw_rect(Rect2(wm_pos.x - 8.0, wm_pos.y + 28.0, 16.0, 28.0), Color("#6e4726"))
	var cap := PackedVector2Array([
		Vector2(wm_pos.x - 20.0, wm_pos.y - 24.0),
		Vector2(wm_pos.x, wm_pos.y - 46.0),
		Vector2(wm_pos.x + 20.0, wm_pos.y - 24.0),
	])
	_ambient_layer.draw_colored_polygon(cap, Color("#b5433b"))
	var hub := Vector2(wm_pos.x, wm_pos.y - 20.0)
	for blade_i in range(4):
		var a: float = _time * 1.1 + float(blade_i) * (PI * 0.5)
		var tip: Vector2 = hub + Vector2(cos(a), sin(a)) * 46.0
		var side: Vector2 = Vector2(-sin(a), cos(a)) * 10.0
		_ambient_layer.draw_line(hub, tip, Color("#6e4726"), 4.0)
		var sail := PackedVector2Array([
			hub + Vector2(cos(a), sin(a)) * 12.0,
			tip,
			tip + side,
			hub + Vector2(cos(a), sin(a)) * 12.0 + side,
		])
		_ambient_layer.draw_colored_polygon(sail, Color(0.98, 0.94, 0.84, 0.92))
	_ambient_layer.draw_circle(hub, 6.0, Color("#5c3f26"))

	# Water ripples & swimming koi fish in the enlarged pond
	var pond_c := Vector2(896.0, 995.0)
	var r_t: float = fmod(_time * 0.40, 1.0)
	_ambient_layer.draw_arc(pond_c, 16.0 + r_t * 58.0, 0.0, TAU, 28, Color(0.85, 0.97, 1.0, (1.0 - r_t) * 0.45), 2.0)
	var koi_ang: float = _time * 0.75
	var koi_p := pond_c + Vector2(cos(koi_ang) * 44.0, sin(koi_ang) * 28.0)
	_ambient_layer.draw_circle(koi_p, 5.0, Color("#fb923c"))
	_ambient_layer.draw_circle(koi_p - Vector2(-sin(koi_ang), cos(koi_ang)) * 5.0, 3.0, Color("#fff7ed"))

	# Cute fluttering butterflies
	for bf in _butterflies:
		var ang: float = _time * float(bf["speed"]) + float(bf["phase"])
		var anchor: Vector2 = bf["anchor"] as Vector2
		var rad: float = float(bf["radius"])
		var bx: float = anchor.x + cos(ang) * rad
		var by: float = anchor.y + sin(ang * 1.6) * (rad * 0.55)
		var wing: float = 3.0 + absf(sin(_time * 12.0 + float(bf["phase"]))) * 4.0
		var bcol: Color = bf["col"] as Color
		_ambient_layer.draw_rect(Rect2(bx - wing, by - 2.0, wing, 4.0), bcol)
		_ambient_layer.draw_rect(Rect2(bx + 1.0, by - 2.0, wing, 4.0), bcol)

	# Golden sunlit pollen / firefly motes
	for f in _fireflies:
		var fp: Vector2 = f["pos"] as Vector2
		var drift_x: float = fmod(fp.x + _time * float(f["spd"]), FarmDataRef.FARM_WIDTH + 160.0) - 80.0
		var drift_y: float = fp.y + sin(_time * 1.8 + float(f["phase"])) * 10.0
		var alpha: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(_time * 2.8 + float(f["phase"])))
		var sz: float = float(f["size"])
		_ambient_layer.draw_circle(Vector2(drift_x, drift_y), sz, Color(1.0, 0.95, 0.65, alpha))

func _build_stations() -> void:
	for sid in FarmDataRef.STATION_DEFS.keys():
		var def: Dictionary = FarmDataRef.STATION_DEFS[sid]
		var area := Area2D.new()
		area.position = def["pos"] as Vector2

		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 54.0
		col.shape = shape
		area.add_child(col)

		var ring := Node2D.new()
		var captured_id: String = sid
		ring.draw.connect(func():
			var active: bool = (_nearest_type == "station" and _nearest_station_id == captured_id) or _hovered_station_id == captured_id
			if active:
				var pulse: float = 0.7 + 0.3 * sin(_time * 6.0)
				ring.draw_arc(Vector2(0.0, 4.0), 56.0, 0.0, TAU, 32, Color(1.0, 0.90, 0.40, pulse), 3.0)
		)
		area.add_child(ring)

		var sprite := Sprite2D.new()
		sprite.texture = load(str(def["sprite"])) as Texture2D
		sprite.position = Vector2(0.0, -6.0)
		area.add_child(sprite)

		var lbl := Label.new()
		lbl.text = str(def["label"]).to_upper()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-58.0, 44.0)
		lbl.size = Vector2(116.0, 20.0)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color("#fef9c3"))
		lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.04, 0.95))
		lbl.add_theme_constant_override("outline_size", 4)
		area.add_child(lbl)

		area.input_event.connect(func(_vp: Node, ev: InputEvent, _idx: int):
			if ev is InputEventMouseButton:
				var mb: InputEventMouseButton = ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_interact_station(captured_id)
		)
		area.mouse_entered.connect(func(): _hovered_station_id = captured_id)
		area.mouse_exited.connect(func():
			if _hovered_station_id == captured_id:
				_hovered_station_id = ""
		)

		add_child(area)
		_stations[sid] = { "area": area, "sprite": sprite, "ring": ring, "label": lbl }

func _build_plots() -> void:
	var plots_data: Array = _state.get("plots", [])
	for i in range(FarmDataRef.TOTAL_PLOTS):
		var plot := FarmPlotScene.instantiate() as FarmPlot
		plot.setup(i)
		plot.plot_clicked.connect(_on_plot_clicked)
		add_child(plot)
		_plots.append(plot)
		if i < plots_data.size():
			plot.apply_data(plots_data[i] as Dictionary)

func _build_player() -> void:
	_player = FarmPlayerScene.instantiate() as FarmPlayer
	_player.position = Vector2(FarmDataRef.FARM_WIDTH * 0.5, FarmDataRef.GRID_ORIGIN.y + FarmDataRef.GRID_HEIGHT + 58.0)
	_player.z_index = 10
	_player.interact_pressed.connect(_on_interact_pressed)
	add_child(_player)

func _build_prompt_badge() -> void:
	_prompt_panel = PanelContainer.new()
	_prompt_panel.z_index = 30
	_prompt_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.12, 0.08, 0.92)
	sb.border_color = Color("#ffe066")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_prompt_panel.add_theme_stylebox_override("panel", sb)

	_prompt_label = Label.new()
	_prompt_label.text = "[E] Interact"
	_prompt_label.add_theme_font_size_override("font_size", 13)
	_prompt_label.add_theme_color_override("font_color", Color("#fef08a"))
	_prompt_panel.add_child(_prompt_label)
	add_child(_prompt_panel)

func _connect_hud() -> void:
	_hud.crop_selected.connect(func(cid: String):
		_selected_crop_id = cid
		var c: Dictionary = FarmDataRef.get_crop(cid)
		_hud.show_toast("Selected %s seed" % str(c["name"]), c["accent"] as Color)
	)
	_hud.research_unlock_requested.connect(_on_research_unlock_requested)
	_hud.upgrade_buy_requested.connect(_on_upgrade_buy_requested)
	_hud.modal_visibility_changed.connect(func(is_open: bool):
		if _player:
			_player.input_enabled = (not is_open) and (not _match_ended)
	)
	_hud.lobby_requested.connect(func():
		get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
	)
	_hud.replay_requested.connect(func():
		get_tree().change_scene_to_file("res://scenes/FarmWorld.tscn")
	)

func _connect_network() -> void:
	if not NetworkManager.remote_state.is_connected(_on_remote_state):
		NetworkManager.remote_state.connect(_on_remote_state)
	if not NetworkManager.farm_state_synced.is_connected(_on_farm_state_synced):
		NetworkManager.farm_state_synced.connect(_on_farm_state_synced)
	if not NetworkManager.farm_plot_updated.is_connected(_on_farm_plot_updated):
		NetworkManager.farm_plot_updated.connect(_on_farm_plot_updated)
	if not NetworkManager.farm_hud_updated.is_connected(_on_farm_hud_updated):
		NetworkManager.farm_hud_updated.connect(_on_farm_hud_updated)
	if not NetworkManager.game_ended.is_connected(_on_game_ended):
		NetworkManager.game_ended.connect(_on_game_ended)

func _exit_tree() -> void:
	if NetworkManager.remote_state.is_connected(_on_remote_state):
		NetworkManager.remote_state.disconnect(_on_remote_state)
	if NetworkManager.farm_state_synced.is_connected(_on_farm_state_synced):
		NetworkManager.farm_state_synced.disconnect(_on_farm_state_synced)
	if NetworkManager.farm_plot_updated.is_connected(_on_farm_plot_updated):
		NetworkManager.farm_plot_updated.disconnect(_on_farm_plot_updated)
	if NetworkManager.farm_hud_updated.is_connected(_on_farm_hud_updated):
		NetworkManager.farm_hud_updated.disconnect(_on_farm_hud_updated)
	if NetworkManager.game_ended.is_connected(_on_game_ended):
		NetworkManager.game_ended.disconnect(_on_game_ended)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE:
			_hud.close_modals()
			return
		if _hud.is_any_modal_open() or _match_ended:
			return
		# 1-9 seed selection hotbar
		var idx: int = -1
		if k.keycode >= KEY_1 and k.keycode <= KEY_9:
			idx = k.keycode - KEY_1
		if idx >= 0 and idx < FarmDataRef.CROPS.size():
			var crop: Dictionary = FarmDataRef.CROPS[idx]
			var cid: String = str(crop["id"])
			var unlocked: Array = _state.get("unlocked_crops", ["corn"])
			if unlocked.has(cid):
				_selected_crop_id = cid
				_hud.set_selected_crop(cid)
				_hud.show_toast("Selected %s" % str(crop["name"]), crop["accent"] as Color)
			else:
				_hud.show_toast("Unlock %s at Research Terminal!" % str(crop["name"]), Color("#d8b4fe"))

func _process(delta: float) -> void:
	_time += delta

	if not _match_ended:
		_update_timer()
		_tick_local_plots(delta)
		_update_nearest_interactable()

	_update_station_rings()
	_update_particles_and_popups(delta)
	_update_remote_players(delta)
	if _camera != null and _player != null:
		var target_cam := Vector2(
			clampf(_player.position.x, 420.0, FarmDataRef.FARM_WIDTH - 420.0),
			clampf(_player.position.y, 260.0, FarmDataRef.FARM_HEIGHT - 260.0)
		)
		_camera.position = _camera.position.lerp(target_cam, minf(1.0, delta * 7.0))
	if _ambient_layer != null:
		_ambient_layer.queue_redraw()

	if _hud_dirty:
		_hud_dirty = false
		_hud.update_state(_state)

	if GameState.is_multiplayer and _player:
		_net_timer += delta
		if _net_timer >= 0.08:
			_net_timer = 0.0
			NetworkManager.send_state(
				_player.position.x,
				_player.position.y,
				_player.facing,
				0,
				0,
				_player.sq_x,
				_player.sq_y,
				_player.anim_frame,
				"farm",
				0
			)

func _update_timer() -> void:
	if GameState.match_duration_sec <= 0:
		_hud.update_timer(-1.0)
		return
	if GameState.is_multiplayer and GameState.match_ends_at_ms > 0:
		var now_unix_ms: int = int(Time.get_unix_time_from_system() * 1000.0)
		_remaining_sec = maxf(0.0, float(GameState.match_ends_at_ms - now_unix_ms) / 1000.0)
	else:
		_remaining_sec = maxf(0.0, float(_local_end_ms - Time.get_ticks_msec()) / 1000.0)

	_hud.update_timer(_remaining_sec)

	if not GameState.is_multiplayer and _remaining_sec <= 0.0:
		_finish_match([])

func _tick_local_plots(delta: float) -> void:
	var plots_data: Array = _state.get("plots", [])
	for i in range(plots_data.size()):
		var p: Dictionary = plots_data[i] as Dictionary
		if str(p.get("state", "empty")) != "growing":
			continue
		var elapsed: float = float(p.get("elapsed", 0.0)) + delta
		var grow_sec: float = maxf(0.5, float(p.get("grow_sec", 4.0)))
		p["elapsed"] = elapsed
		if elapsed >= grow_sec:
			p["state"] = "ready"
			p["elapsed"] = grow_sec
			_spawn_burst(FarmDataRef.get_plot_center(i), Color("#86efac"), 6)
		if i < _plots.size():
			_plots[i].apply_data(p)

func _update_nearest_interactable() -> void:
	_nearest_type = ""
	_nearest_plot_idx = -1
	_nearest_station_id = ""

	if _hud.is_any_modal_open() or not _player:
		_prompt_panel.visible = false
		for p in _plots:
			p.set_focused(false)
		return

	var ppos: Vector2 = _player.position
	var best_station_dist: float = INF
	for sid in FarmDataRef.STATION_DEFS.keys():
		var def: Dictionary = FarmDataRef.STATION_DEFS[sid]
		var dist: float = ppos.distance_to(def["pos"] as Vector2)
		if dist <= float(def["radius"]) and dist < best_station_dist:
			best_station_dist = dist
			_nearest_station_id = sid

	var best_plot_dist: float = INF
	for i in range(_plots.size()):
		var dist: float = ppos.distance_to(_plots[i].position)
		if dist <= FarmDataRef.INTERACT_RADIUS_PLOT and dist < best_plot_dist:
			best_plot_dist = dist
			_nearest_plot_idx = i

	# Prefer station if within its radius and closer than plot
	if _nearest_station_id != "" and best_station_dist <= best_plot_dist + 18.0:
		_nearest_type = "station"
		_nearest_plot_idx = -1
	elif _nearest_plot_idx >= 0:
		_nearest_type = "plot"
		_nearest_station_id = ""

	for i in range(_plots.size()):
		_plots[i].set_focused(_nearest_type == "plot" and _nearest_plot_idx == i)

	if _nearest_type == "station":
		var def: Dictionary = FarmDataRef.STATION_DEFS[_nearest_station_id]
		_prompt_label.text = str(def["prompt"])
		_prompt_panel.position = (def["pos"] as Vector2) + Vector2(-72.0, -78.0)
		_prompt_panel.visible = true
	elif _nearest_type == "plot":
		var plot: FarmPlot = _plots[_nearest_plot_idx]
		if plot.plot_state == "empty":
			var crop: Dictionary = FarmDataRef.get_crop(_selected_crop_id)
			var cost_txt: String = "FREE" if int(crop["seed_cost"]) == 0 else FarmDataRef.format_money(int(crop["seed_cost"]))
			_prompt_label.text = "[E / Enter] Plant %s (%s)" % [str(crop["name"]), cost_txt]
		elif plot.plot_state == "ready":
			var crop: Dictionary = FarmDataRef.get_crop(plot.crop_id)
			_prompt_label.text = "[E] Harvest %s!" % str(crop["name"])
		else:
			var pct: int = roundi(plot.get_progress() * 100.0)
			_prompt_label.text = "Growing %d%%" % pct
		_prompt_panel.position = plot.position + Vector2(-64.0, -64.0)
		_prompt_panel.visible = true
	else:
		_prompt_panel.visible = false

func _update_station_rings() -> void:
	for sid in _stations.keys():
		var ring: Node2D = _stations[sid]["ring"] as Node2D
		ring.queue_redraw()

func _on_interact_pressed() -> void:
	if _match_ended or _hud.is_any_modal_open():
		return
	if _nearest_type == "station" and _nearest_station_id != "":
		_interact_station(_nearest_station_id)
	elif _nearest_type == "plot" and _nearest_plot_idx >= 0:
		_interact_plot(_nearest_plot_idx)

func _on_plot_clicked(plot_idx: int) -> void:
	if _match_ended or _hud.is_any_modal_open():
		return
	_interact_plot(plot_idx)

func _interact_station(station_id: String) -> void:
	if _player:
		_player.play_action_hop()
	match station_id:
		"well":
			_do_water_refill()
		"research":
			_hud.open_research_modal()
		"upgrade":
			_hud.open_upgrade_modal()
		"sell":
			_do_sell_all()

func _interact_plot(plot_idx: int) -> void:
	if plot_idx < 0 or plot_idx >= _plots.size():
		return
	var plot: FarmPlot = _plots[plot_idx]
	if _player:
		_player.play_action_hop()
	if plot.plot_state == "empty":
		_do_plant(plot_idx, _selected_crop_id)
	elif plot.plot_state == "ready":
		_do_harvest(plot_idx)
	else:
		var pct: int = roundi(plot.get_progress() * 100.0)
		_spawn_popup(plot.position + Vector2(0.0, -24.0), "%d%%" % pct, Color("#fef08a"))

func _do_water_refill() -> void:
	var water_max: int = int(_state.get("water_max", 20))
	var water: int = int(_state.get("water", 0))
	if water >= water_max:
		_hud.show_toast("Water tank is already full!", Color("#7dd3fc"))
		return
	AudioManager.play_farm_water()
	_spawn_burst(FarmDataRef.STATION_DEFS["well"]["pos"] as Vector2, Color("#38bdf8"), 12)
	_spawn_popup((FarmDataRef.STATION_DEFS["well"]["pos"] as Vector2) + Vector2(0.0, -34.0), "WATER FULL!", Color("#7dd3fc"))
	_hud.show_toast("Water refilled! (%d/%d)" % [water_max, water_max], Color("#7dd3fc"))
	if GameState.is_multiplayer:
		NetworkManager.send_farm_water_refill()
	else:
		_state["water"] = water_max
		_hud_dirty = true

func _do_plant(plot_idx: int, crop_id: String) -> void:
	var crop: Dictionary = FarmDataRef.get_crop(crop_id)
	var unlocked: Array = _state.get("unlocked_crops", ["corn"])
	if not unlocked.has(crop_id):
		_hud.show_toast("Crop locked! Unlock at Research Terminal.", Color("#d8b4fe"))
		return
	var seed_cost: int = int(crop["seed_cost"])
	var water_cost: int = int(crop["water_cost"])
	var money: int = int(_state.get("money", 0))
	var water: int = int(_state.get("water", 0))

	if water < water_cost:
		_hud.show_toast("Need Water! Visit the Well.", Color("#7dd3fc"))
		_spawn_popup(FarmDataRef.get_plot_center(plot_idx) + Vector2(0.0, -24.0), "Need Water!", Color("#7dd3fc"))
		return
	if money < seed_cost:
		_hud.show_toast("Need %s for %s seed!" % [FarmDataRef.format_money(seed_cost), str(crop["name"])], Color("#fca5a5"))
		return

	AudioManager.play_farm_plant()
	_spawn_burst(FarmDataRef.get_plot_center(plot_idx), Color("#a87a4a"), 8)

	if GameState.is_multiplayer:
		NetworkManager.send_farm_plot_plant(plot_idx, crop_id)
	else:
		var upgrades: Dictionary = _state.get("upgrades", {})
		var grow_mult: float = FarmDataRef.get_grow_time_mult(int(upgrades.get("growth_speed", 1)))
		_state["money"] = money - seed_cost
		_state["water"] = water - water_cost
		var plots_data: Array = _state["plots"]
		var p: Dictionary = plots_data[plot_idx] as Dictionary
		p["state"] = "growing"
		p["crop_id"] = crop_id
		p["elapsed"] = 0.0
		p["grow_sec"] = float(crop["grow_sec"]) * grow_mult
		p["watered"] = true
		p["planted_by"] = GameState.local_player_id
		_plots[plot_idx].apply_data(p)
		_plots[plot_idx].play_bounce()
		_add_contribution(GameState.local_player_id, "planted", 1)
		_hud_dirty = true

func _do_harvest(plot_idx: int) -> void:
	var plot: FarmPlot = _plots[plot_idx]
	var crop_id: String = plot.crop_id
	var crop: Dictionary = FarmDataRef.get_crop(crop_id)
	var rp_gain: int = int(crop["research_gain"])

	AudioManager.play_farm_harvest()
	_spawn_burst(plot.position, crop["accent"] as Color, 10)
	_spawn_popup(plot.position + Vector2(0.0, -24.0), "+1 %s  +%d RP" % [str(crop["name"]), rp_gain], Color("#bbf7d0"))

	if GameState.is_multiplayer:
		NetworkManager.send_farm_plot_harvest(plot_idx)
	else:
		var bag: Dictionary = _state["harvested_bag"]
		bag[crop_id] = int(bag.get(crop_id, 0)) + 1
		_state["research"] = int(_state.get("research", 0)) + rp_gain
		_state["total_harvested"] = int(_state.get("total_harvested", 0)) + 1
		var plots_data: Array = _state["plots"]
		var p: Dictionary = FarmDataRef.create_empty_plot(plot_idx)
		plots_data[plot_idx] = p
		plot.apply_data(p)
		plot.play_bounce()
		_add_contribution(GameState.local_player_id, "harvested", 1)
		_hud_dirty = true

func _do_sell_all() -> void:
	var bag: Dictionary = _state.get("harvested_bag", {})
	var total_items: int = 0
	var base_val: int = 0
	for cid in bag.keys():
		var qty: int = int(bag[cid])
		if qty > 0:
			total_items += qty
			var crop: Dictionary = FarmDataRef.get_crop(str(cid))
			base_val += qty * int(crop["sell_value"])

	if total_items <= 0:
		_hud.show_toast("Harvest bag is empty!", Color("#fdba74"))
		return

	var upgrades: Dictionary = _state.get("upgrades", {})
	var sell_mult: float = FarmDataRef.get_sell_mult(int(upgrades.get("sell_mult", 1)))
	var earned: int = int(round(float(base_val) * sell_mult))

	AudioManager.play_sell()
	var sell_pos: Vector2 = FarmDataRef.STATION_DEFS["sell"]["pos"] as Vector2
	_spawn_burst(sell_pos, Color("#fde047"), 14)
	_spawn_popup(sell_pos + Vector2(0.0, -34.0), "+%s" % FarmDataRef.format_money(earned), Color("#ffe066"))
	_hud.show_toast("Sold %d crops for +%s!" % [total_items, FarmDataRef.format_money(earned)], Color("#ffe066"))

	if GameState.is_multiplayer:
		NetworkManager.send_farm_sell_all()
	else:
		_state["harvested_bag"] = {}
		_state["money"] = int(_state.get("money", 0)) + earned
		_state["total_money_earned"] = int(_state.get("total_money_earned", 0)) + earned
		_add_contribution(GameState.local_player_id, "earned", earned)
		_hud_dirty = true

func _on_research_unlock_requested(crop_id: String) -> void:
	var crop: Dictionary = FarmDataRef.get_crop(crop_id)
	var unlocked: Array = _state.get("unlocked_crops", ["corn"])
	if unlocked.has(crop_id):
		return
	var r_cost: int = int(crop["research_cost"])
	var research: int = int(_state.get("research", 0))
	if research < r_cost:
		_hud.show_toast("Need %d RP to unlock %s!" % [r_cost, str(crop["name"])], Color("#f0abfc"))
		return

	AudioManager.play_farm_research()
	_hud.show_toast("Unlocked %s!" % str(crop["name"]), crop["accent"] as Color)

	if GameState.is_multiplayer:
		NetworkManager.send_farm_research_unlock(crop_id)
	else:
		_state["research"] = research - r_cost
		unlocked.append(crop_id)
		_selected_crop_id = crop_id
		_hud.set_selected_crop(crop_id)
		_hud_dirty = true

func _on_upgrade_buy_requested(branch: String) -> void:
	var upgrades: Dictionary = _state.get("upgrades", {})
	var lvl: int = int(upgrades.get(branch, 1))
	var price: int = FarmDataRef.get_upgrade_price(branch, lvl)
	if price < 0 or lvl >= FarmDataRef.MAX_UPGRADE_LEVEL:
		return
	var money: int = int(_state.get("money", 0))
	if money < price:
		_hud.show_toast("Need %s for upgrade!" % FarmDataRef.format_money(price), Color("#fca5a5"))
		return

	AudioManager.play_upgrade()
	var def: Dictionary = FarmDataRef.UPGRADES[branch]
	_hud.show_toast("%s upgraded to Lv %d!" % [str(def["name"]), lvl + 1], def["color"] as Color)

	if GameState.is_multiplayer:
		NetworkManager.send_farm_upgrade_buy(branch)
	else:
		_state["money"] = money - price
		upgrades[branch] = lvl + 1
		if branch == "water_tank":
			var new_max: int = FarmDataRef.get_water_max(lvl + 1)
			_state["water_max"] = new_max
			_state["water"] = mini(new_max, int(_state.get("water", 0)) + 15)
		_hud_dirty = true

func _ensure_contribution_entry(pid: String, pname: String, color_idx: int) -> void:
	var contribs: Dictionary = _state.get("contributions", {})
	if not contribs.has(pid):
		contribs[pid] = {
			"id": pid,
			"name": pname,
			"color_index": color_idx,
			"planted": 0,
			"harvested": 0,
			"earned": 0,
		}
		_state["contributions"] = contribs

func _add_contribution(pid: String, field: String, delta_val: int) -> void:
	_ensure_contribution_entry(pid, GameState.player_name, GameState.color_index)
	var contribs: Dictionary = _state["contributions"]
	var entry: Dictionary = contribs[pid] as Dictionary
	entry[field] = int(entry.get(field, 0)) + delta_val

# Network handlers
func _on_farm_state_synced(msg: Dictionary) -> void:
	var src: Dictionary = msg.get("state", msg) as Dictionary
	_merge_hud_fields(src)
	if src.has("plots") and src["plots"] is Array:
		var incoming_plots: Array = src["plots"] as Array
		var plots_data: Array = _state["plots"]
		for i in range(mini(incoming_plots.size(), _plots.size())):
			var pd: Dictionary = incoming_plots[i] as Dictionary
			plots_data[i] = pd
			_plots[i].apply_data(pd)
	_hud_dirty = true

func _on_farm_plot_updated(plot_idx: int, plot_data: Dictionary) -> void:
	if plot_idx < 0 or plot_idx >= _plots.size():
		return
	var plots_data: Array = _state["plots"]
	plots_data[plot_idx] = plot_data
	_plots[plot_idx].apply_data(plot_data)
	_plots[plot_idx].play_bounce()

func _on_farm_hud_updated(msg: Dictionary) -> void:
	var src: Dictionary = msg.get("state", msg) as Dictionary
	_merge_hud_fields(src)
	_hud_dirty = true

func _merge_hud_fields(src: Dictionary) -> void:
	var keys: Array[String] = [
		"money", "water", "water_max", "research",
		"harvested_bag", "unlocked_crops", "upgrades",
		"total_harvested", "total_money_earned", "contributions",
	]
	for k in keys:
		if src.has(k):
			_state[k] = src[k]

func _on_remote_state(player_id: String, data: Dictionary) -> void:
	var node: Dictionary
	if _remote_players.has(player_id):
		node = _remote_players[player_id] as Dictionary
	else:
		var root := Node2D.new()
		root.z_index = 9
		var color_idx: int = 0
		var pname: String = "Farmer"
		for p in GameState.room_players:
			if str(p.get("id", "")) == player_id:
				color_idx = int(p.get("color_index", 0))
				pname = str(p.get("name", "Farmer"))
				break
		var spr := Sprite2D.new()
		spr.texture = GameState.get_character_texture(color_idx)
		spr.hframes = 6
		spr.scale = Vector2(0.42, 0.42)
		spr.modulate = Color(1, 1, 1, 0.88)
		root.add_child(spr)

		var lbl := Label.new()
		lbl.text = pname
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(-60.0, -48.0)
		lbl.size = Vector2(120.0, 20.0)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", GameState.get_color(color_idx).lightened(0.4))
		lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.04, 0.9))
		lbl.add_theme_constant_override("outline_size", 3)
		root.add_child(lbl)

		root.position = Vector2(float(data.get("x", 512.0)), float(data.get("y", 558.0)))
		add_child(root)
		node = {
			"root": root,
			"sprite": spr,
			"label": lbl,
			"target": root.position,
			"facing": 1,
			"frame": 0,
		}
		_remote_players[player_id] = node

	node["target"] = Vector2(float(data.get("x", 512.0)), float(data.get("y", 558.0)))
	node["facing"] = int(data.get("facing", 1))
	node["frame"] = int(data.get("frame", 0))

func _update_remote_players(delta: float) -> void:
	var t: float = clampf(delta * 14.0, 0.0, 1.0)
	for pid in _remote_players.keys():
		var node: Dictionary = _remote_players[pid] as Dictionary
		var root: Node2D = node["root"] as Node2D
		var spr: Sprite2D = node["sprite"] as Sprite2D
		root.position = root.position.lerp(node["target"] as Vector2, t)
		spr.frame = clampi(int(node["frame"]), 0, 5)
		spr.flip_h = int(node["facing"]) < 0

func _on_game_ended(mode: String, leaderboard: Array) -> void:
	if mode != "" and mode != GameState.MODE_FARMCHAIN:
		return
	_finish_match(leaderboard)

func _finish_match(leaderboard: Array) -> void:
	if _match_ended:
		return
	_match_ended = true
	if _player:
		_player.input_enabled = false
	_prompt_panel.visible = false
	_hud.show_results(_state, leaderboard)

# Particles & popups
func _spawn_burst(origin: Vector2, color: Color, count: int) -> void:
	for _i in range(count):
		var ang: float = _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(35.0, 110.0)
		_particles.append({
			"pos": origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(0.0, -35.0),
			"col": color,
			"life": 0.0,
			"max_life": _rng.randf_range(0.32, 0.58),
			"size": _rng.randf_range(3.0, 6.0),
		})

func _spawn_popup(origin: Vector2, text: String, color: Color) -> void:
	_popups.append({
		"pos": origin,
		"text": text,
		"col": color,
		"life": 0.0,
		"max_life": 1.15,
	})

func _update_particles_and_popups(delta: float) -> void:
	var dirty: bool = false
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) + delta
		if float(p["life"]) >= float(p["max_life"]):
			_particles.remove_at(i)
		else:
			p["vel"] = (p["vel"] as Vector2) + Vector2(0.0, 220.0) * delta
			p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		dirty = true

	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		pop["life"] = float(pop["life"]) + delta
		if float(pop["life"]) >= float(pop["max_life"]):
			_popups.remove_at(i)
		else:
			pop["pos"] = (pop["pos"] as Vector2) + Vector2(0.0, -28.0) * delta
		dirty = true

	if dirty or not _particles.is_empty() or not _popups.is_empty():
		_particles_layer.queue_redraw()

func _draw_particles_and_popups() -> void:
	for p in _particles:
		var ratio: float = 1.0 - (float(p["life"]) / float(p["max_life"]))
		var col: Color = p["col"] as Color
		col.a = clampf(ratio, 0.0, 1.0)
		var sz: float = float(p["size"]) * (0.4 + 0.6 * ratio)
		var pos: Vector2 = p["pos"] as Vector2
		_particles_layer.draw_rect(Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), col)

	var font: Font = ThemeDB.fallback_font
	for pop in _popups:
		var ratio: float = 1.0 - (float(pop["life"]) / float(pop["max_life"]))
		var col: Color = pop["col"] as Color
		col.a = clampf(ratio * 1.3, 0.0, 1.0)
		var pos: Vector2 = pop["pos"] as Vector2
		_particles_layer.draw_string(font, pos + Vector2(1.0, 1.0), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(0.05, 0.04, 0.02, col.a))
		_particles_layer.draw_string(font, pos, str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 14, col)
