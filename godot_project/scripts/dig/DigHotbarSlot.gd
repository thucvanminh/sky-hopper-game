class_name DigHotbarSlot
extends PanelContainer

## Single inventory hotbar slot for Dig It Up with pop pulse, craft-ready glow,
## and drag-outside-to-discard.

signal drag_started(tier: int, qty: int)
signal drag_discarded(tier: int, qty: int)

const Config = preload("res://scripts/dig/DigConfig.gd")

var tier: int = 0
var quantity: int = 0
var block_texture: Texture2D = null

var _icon: TextureRect
var _count_lbl: Label
var _panel_sb: StyleBoxFlat
var _dragging_self: bool = false
var _last_qty: int = 0
var _pulse: float = 0.0
var _is_craft_ready: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(58, 58)
	mouse_filter = Control.MOUSE_FILTER_STOP
	pivot_offset = Vector2(29, 29)

	_panel_sb = StyleBoxFlat.new()
	_panel_sb.bg_color = Color(0.10, 0.12, 0.20, 0.92)
	_panel_sb.set_corner_radius_all(9)
	_panel_sb.set_border_width_all(2)
	_panel_sb.border_color = Color(0.50, 0.58, 0.76, 0.65)
	add_theme_stylebox_override("panel", _panel_sb)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	margin.add_child(_icon)

	_count_lbl = Label.new()
	_count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count_lbl.add_theme_font_size_override("font_size", 14)
	_count_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_count_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.12, 1))
	_count_lbl.add_theme_constant_override("outline_size", 4)
	margin.add_child(_count_lbl)

	set_slot_data(tier, quantity, block_texture, false)

func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 4.5)
		var s: float = 1.0 + sin(_pulse * PI) * 0.22
		scale = Vector2(s, s)
	elif scale != Vector2.ONE:
		scale = Vector2.ONE

	if _is_craft_ready and _panel_sb:
		var glow: float = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.008)
		_panel_sb.border_color = Color(1.0, 0.84, 0.28, glow)

func set_slot_data(new_tier: int, new_qty: int, tex: Texture2D, craft_ready: bool = false) -> void:
	tier = new_tier
	var clamped_qty: int = maxi(0, new_qty)
	if clamped_qty > _last_qty:
		_pulse = 1.0
	_last_qty = clamped_qty
	quantity = clamped_qty
	block_texture = tex
	_is_craft_ready = craft_ready

	if _icon:
		_icon.texture = tex
		_icon.modulate = Color(1, 1, 1, 1.0) if quantity > 0 else Color(0.65, 0.65, 0.72, 0.32)
	if _count_lbl:
		_count_lbl.text = str(quantity) if quantity > 0 else ""
		_count_lbl.add_theme_color_override("font_color", Color("#ffe066") if craft_ready else Color(1, 1, 1, 1))
	if _panel_sb and not craft_ready:
		_panel_sb.border_color = Color(0.58, 0.68, 0.88, 0.85) if quantity > 0 else Color(0.42, 0.48, 0.64, 0.45)
		_panel_sb.set_border_width_all(2)
	elif _panel_sb and craft_ready:
		_panel_sb.set_border_width_all(3)

	var suffix := " · Ready to craft pickaxe!" if craft_ready else ""
	tooltip_text = "%s (%d) — Drag out to discard%s" % [Config.get_block_name(tier), quantity, suffix]

func _get_drag_data(_at_position: Vector2) -> Variant:
	if quantity <= 0 or block_texture == null:
		return null
	_dragging_self = true
	drag_started.emit(tier, quantity)

	var preview := Control.new()
	var tex_rect := TextureRect.new()
	tex_rect.texture = block_texture
	tex_rect.custom_minimum_size = Vector2(48, 48)
	tex_rect.size = Vector2(48, 48)
	tex_rect.position = Vector2(-24, -24)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.add_child(tex_rect)

	var lbl := Label.new()
	lbl.text = "×%d" % quantity
	lbl.position = Vector2(-4, 6)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color("#ff8a8a"))
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.12, 1))
	lbl.add_theme_constant_override("outline_size", 4)
	preview.add_child(lbl)

	set_drag_preview(preview)
	return { "type": "dig_block_drop", "tier": tier, "qty": quantity }

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and str(data.get("type", "")) == "dig_block_drop"

func _drop_data(_at_position: Vector2, _data: Variant) -> void:
	pass

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragging_self:
		_dragging_self = false
		if not is_drag_successful():
			drag_discarded.emit(tier, quantity)
