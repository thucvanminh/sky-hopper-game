class_name FarmPlot
extends Area2D

## Single shared farm plot tile (soil + crop stage + progress bar + ready sparkle + click input).

signal plot_clicked(plot_idx: int)

const FarmDataRef = preload("res://scripts/farm/FarmData.gd")

var plot_idx: int = 0
var plot_state: String = "empty" # "empty" | "growing" | "ready"
var crop_id: String = ""
var elapsed: float = 0.0
var grow_sec: float = 0.0
var watered: bool = false
var is_focused: bool = false
var is_hovered: bool = false

var _soil_dry_tex: Texture2D
var _soil_wet_tex: Texture2D
var _soil_sprite: Sprite2D
var _crop_sprite: Sprite2D
var _progress_bg: ColorRect
var _progress_fill: ColorRect
var _focus_ring: Node2D
var _ready_time: float = 0.0
var _bounce_tween: Tween
var _tex_cache: Dictionary = {}

func _ready() -> void:
	_soil_dry_tex = load("res://assets/sprites/farm_soil_dry.png") as Texture2D
	_soil_wet_tex = load("res://assets/sprites/farm_soil_wet.png") as Texture2D

	var col_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(FarmDataRef.PLOT_SIZE, FarmDataRef.PLOT_SIZE)
	col_shape.shape = rect
	add_child(col_shape)

	_soil_sprite = Sprite2D.new()
	_soil_sprite.texture = _soil_dry_tex
	var soil_scale: float = FarmDataRef.PLOT_SIZE / 48.0
	_soil_sprite.scale = Vector2(soil_scale, soil_scale)
	add_child(_soil_sprite)

	_crop_sprite = Sprite2D.new()
	_crop_sprite.visible = false
	_crop_sprite.position = Vector2(0.0, -7.0)
	var crop_scale: float = (FarmDataRef.PLOT_SIZE * 0.88) / 48.0
	_crop_sprite.scale = Vector2(crop_scale, crop_scale)
	add_child(_crop_sprite)

	_progress_bg = ColorRect.new()
	_progress_bg.color = Color(0.10, 0.08, 0.07, 0.85)
	_progress_bg.position = Vector2(-24.0, 21.0)
	_progress_bg.size = Vector2(48.0, 7.0)
	_progress_bg.visible = false
	add_child(_progress_bg)

	_progress_fill = ColorRect.new()
	_progress_fill.color = Color("#58d668")
	_progress_fill.position = Vector2(1.0, 1.0)
	_progress_fill.size = Vector2(0.0, 5.0)
	_progress_bg.add_child(_progress_fill)

	_focus_ring = Node2D.new()
	_focus_ring.draw.connect(_draw_focus_ring)
	add_child(_focus_ring)

	input_event.connect(_on_input_event)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

	_refresh_visual()

func _process(delta: float) -> void:
	if plot_state == "ready":
		_ready_time += delta
		var bob: float = sin(_ready_time * 5.0 + float(plot_idx) * 0.6) * 2.2
		_crop_sprite.position = Vector2(0.0, -8.0 + bob)
		queue_redraw()
	elif _crop_sprite.position.y != -7.0 and (_bounce_tween == null or not _bounce_tween.is_running()):
		_crop_sprite.position = Vector2(0.0, -7.0)

	if is_focused or is_hovered:
		_focus_ring.queue_redraw()

func _draw() -> void:
	if plot_state == "ready":
		var t: float = _ready_time * 3.8 + float(plot_idx)
		var pulse: float = 0.55 + 0.45 * sin(t)
		var sparkle_col: Color = Color(1.0, 0.94, 0.45, pulse)
		var offsets: Array[Vector2] = [
			Vector2(-18.0, -22.0 + sin(t * 1.3) * 2.0),
			Vector2(19.0, -18.0 + cos(t * 1.1) * 2.0),
			Vector2(14.0, 4.0 + sin(t * 1.7) * 1.5),
		]
		for off in offsets:
			draw_rect(Rect2(off - Vector2(2, 2), Vector2(4, 4)), sparkle_col)

func _draw_focus_ring() -> void:
	if not is_focused and not is_hovered:
		return
	var half: float = FarmDataRef.PLOT_SIZE * 0.5 + 2.0
	var col: Color = Color("#ffe066") if is_focused else Color(1.0, 1.0, 1.0, 0.65)
	if plot_state == "ready":
		col = Color("#63ff85") if is_focused else Color(0.55, 1.0, 0.65, 0.85)
	var width: float = 3.0 if is_focused else 2.0
	_focus_ring.draw_rect(Rect2(-half, -half, half * 2.0, half * 2.0), col, false, width)

func setup(idx: int) -> void:
	plot_idx = idx
	position = FarmDataRef.get_plot_center(idx)

func set_focused(focused: bool) -> void:
	if is_focused == focused:
		return
	is_focused = focused
	if _focus_ring:
		_focus_ring.queue_redraw()

func apply_data(data: Dictionary) -> void:
	var new_state: String = str(data.get("state", "empty"))
	if data.has("crop") and not data.has("crop_id"):
		crop_id = str(data.get("crop", ""))
	else:
		crop_id = str(data.get("crop_id", ""))

	# Normalize legacy/server variations
	if new_state == "planted":
		new_state = "growing"
	if data.has("ready") and bool(data.get("ready", false)):
		new_state = "ready"

	plot_state = new_state
	watered = bool(data.get("watered", plot_state != "empty"))
	elapsed = float(data.get("elapsed", 0.0))
	grow_sec = float(data.get("grow_sec", 0.0))
	if plot_state == "growing" and grow_sec <= 0.0 and crop_id != "":
		var c: Dictionary = FarmDataRef.get_crop(crop_id)
		grow_sec = float(c.get("grow_sec", 4.0))

	_refresh_visual()

func get_progress() -> float:
	if plot_state == "ready":
		return 1.0
	if plot_state != "growing" or grow_sec <= 0.0:
		return 0.0
	return clampf(elapsed / grow_sec, 0.0, 1.0)

func play_bounce() -> void:
	if _bounce_tween and _bounce_tween.is_running():
		_bounce_tween.kill()
	var base_scale: float = (FarmDataRef.PLOT_SIZE * 0.88) / 48.0
	_crop_sprite.scale = Vector2(base_scale * 1.28, base_scale * 0.72)
	_bounce_tween = create_tween()
	_bounce_tween.set_trans(Tween.TRANS_ELASTIC)
	_bounce_tween.set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_property(_crop_sprite, "scale", Vector2(base_scale, base_scale), 0.36)

func _get_crop_tex(cid: String, stage: int) -> Texture2D:
	var key: String = "%s_%d" % [cid, stage]
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var tex: Texture2D = FarmDataRef.get_crop_texture(cid, stage)
	_tex_cache[key] = tex
	return tex

func _refresh_visual() -> void:
	if not _soil_sprite:
		return
	_soil_sprite.texture = _soil_wet_tex if watered else _soil_dry_tex

	if plot_state == "empty" or crop_id == "":
		_crop_sprite.visible = false
		_progress_bg.visible = false
		queue_redraw()
		return

	var prog: float = get_progress()
	var stage: int = 0
	if plot_state == "ready" or prog >= 1.0:
		stage = 2
	elif prog >= 0.45:
		stage = 1
	else:
		stage = 0

	_crop_sprite.texture = _get_crop_tex(crop_id, stage)
	_crop_sprite.visible = true

	if plot_state == "growing":
		_progress_bg.visible = true
		_progress_fill.size.x = maxf(2.0, 46.0 * prog)
		_progress_fill.color = Color("#58d668") if prog < 0.75 else Color("#ffe066")
	else:
		_progress_bg.visible = false
	queue_redraw()

func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			plot_clicked.emit(plot_idx)

func _on_mouse_entered() -> void:
	is_hovered = true
	_focus_ring.queue_redraw()

func _on_mouse_exited() -> void:
	is_hovered = false
	_focus_ring.queue_redraw()
