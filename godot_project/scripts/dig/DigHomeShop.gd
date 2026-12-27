class_name DigHomeShop
extends PanelContainer

## Home Hub overlay: sell blocks (with keep-10 option), craft next pickaxe, and buy escalating upgrades.

signal sell_one_requested(tier: int)
signal sell_all_tier_requested(tier: int)
signal sell_excess_requested(tier: int)
signal sell_all_requested(keep_next: bool)
signal craft_pickaxe_requested(target_tier: int)
signal buy_upgrade_requested(upgrade_id: String)
signal return_to_mine_requested()

const Config = preload("res://scripts/dig/DigConfig.gd")

var _cash_lbl: Label
var _pickaxe_icon: TextureRect
var _pickaxe_lbl: Label
var _craft_btn: Button
var _inv_box: VBoxContainer
var _upg_box: VBoxContainer
var _toast_lbl: Label
var _built: bool = false

func _ready() -> void:
	if not _built:
		_build_ui()

func _build_ui() -> void:
	_built = true
	custom_minimum_size = Vector2(880, 560)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.11, 0.14, 0.22, 0.96)
	bg.set_corner_radius_all(14)
	bg.set_border_width_all(3)
	bg.border_color = Color(0.95, 0.78, 0.35, 0.9)
	add_theme_stylebox_override("panel", bg)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var title := Label.new()
	title.text = "BAG & UPGRADES  [B]"
	title.add_theme_font_size_override("font_size", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_cash_lbl = Label.new()
	_cash_lbl.text = "$0"
	_cash_lbl.add_theme_font_size_override("font_size", 22)
	_cash_lbl.add_theme_color_override("font_color", Color("#ffdf6b"))
	header.add_child(_cash_lbl)

	var back_btn := Button.new()
	back_btn.text = "Close [B]"
	back_btn.custom_minimum_size = Vector2(120, 36)
	back_btn.pressed.connect(func(): return_to_mine_requested.emit())
	header.add_child(back_btn)

	# Main 2-column body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	# Left column: Inventory & Selling
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	body.add_child(left_col)

	var sell_title := Label.new()
	sell_title.text = "Sell Blocks"
	sell_title.add_theme_font_size_override("font_size", 18)
	left_col.add_child(sell_title)

	var bulk_row := HBoxContainer.new()
	bulk_row.add_theme_constant_override("separation", 8)
	left_col.add_child(bulk_row)

	var sell_keep_btn := Button.new()
	sell_keep_btn.text = "Sell Excess (Keep 10)"
	sell_keep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_keep_btn.pressed.connect(func(): sell_all_requested.emit(true))
	bulk_row.add_child(sell_keep_btn)

	var sell_all_btn := Button.new()
	sell_all_btn.text = "Sell All"
	sell_all_btn.pressed.connect(func(): sell_all_requested.emit(false))
	bulk_row.add_child(sell_all_btn)

	var inv_scroll := ScrollContainer.new()
	inv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(inv_scroll)

	_inv_box = VBoxContainer.new()
	_inv_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_box.add_theme_constant_override("separation", 6)
	inv_scroll.add_child(_inv_box)

	# Right column: Pickaxe Craft & Upgrades
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	body.add_child(right_col)

	var pick_title := Label.new()
	pick_title.text = "Pickaxe Upgrade (10 blocks)"
	pick_title.add_theme_font_size_override("font_size", 18)
	right_col.add_child(pick_title)

	var pick_row := HBoxContainer.new()
	pick_row.add_theme_constant_override("separation", 10)
	right_col.add_child(pick_row)

	_pickaxe_icon = TextureRect.new()
	_pickaxe_icon.custom_minimum_size = Vector2(44, 44)
	_pickaxe_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pickaxe_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pick_row.add_child(_pickaxe_icon)

	_pickaxe_lbl = Label.new()
	_pickaxe_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pickaxe_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pick_row.add_child(_pickaxe_lbl)

	_craft_btn = Button.new()
	_craft_btn.custom_minimum_size = Vector2(120, 40)
	_craft_btn.pressed.connect(func():
		var target := int(_craft_btn.get_meta("target_tier", -1))
		if target >= 1:
			craft_pickaxe_requested.emit(target)
	)
	pick_row.add_child(_craft_btn)

	var upg_title := Label.new()
	upg_title.text = "Power Upgrades"
	upg_title.add_theme_font_size_override("font_size", 18)
	right_col.add_child(upg_title)

	_upg_box = VBoxContainer.new()
	_upg_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_upg_box.add_theme_constant_override("separation", 8)
	right_col.add_child(_upg_box)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_color_override("font_color", Color("#9ee6a2"))
	root.add_child(_toast_lbl)

func show_feedback(text: String, is_error: bool = false) -> void:
	if _toast_lbl:
		_toast_lbl.text = text
		_toast_lbl.add_theme_color_override("font_color", Color("#ff8a8a") if is_error else Color("#9ee6a2"))

func refresh(player: Dictionary, block_textures: Array[Texture2D], pickaxe_textures: Array[Texture2D]) -> void:
	if not _built:
		_build_ui()
	var cash: int = int(player.get("cash", 0))
	var p_tier: int = int(player.get("pickaxe_tier", 0))
	var inv: Array = player["inventory"]
	var upgrades: Dictionary = player["upgrades"]
	var haggle_lv: int = int(upgrades.get("haggle", 0))

	_cash_lbl.text = "Cash: $%d" % cash
	_pickaxe_icon.texture = pickaxe_textures[clampi(p_tier, 0, pickaxe_textures.size() - 1)]

	var next_tier: int = p_tier + 1
	if next_tier >= Config.TIER_COUNT:
		_pickaxe_lbl.text = "%s (MAX)\nDMG: %d" % [Config.get_pickaxe_name(p_tier), Config.calc_damage(p_tier, int(upgrades.get("damage_boost", 0)))]
		_craft_btn.text = "MAXED"
		_craft_btn.disabled = true
		_craft_btn.set_meta("target_tier", -1)
	else:
		var req_tier: int = Config.get_craft_ingredient_tier(next_tier)
		var have: int = int(inv[req_tier])
		_pickaxe_lbl.text = "%s -> %s\nNeed %d/10 %s" % [
			Config.get_pickaxe_name(p_tier),
			Config.get_pickaxe_name(next_tier),
			have,
			Config.get_block_name(req_tier),
		]
		_craft_btn.text = "Craft!"
		_craft_btn.disabled = have < Config.PICKAXE_CRAFT_COST
		_craft_btn.set_meta("target_tier", next_tier)

	# Rebuild inventory rows
	for ch in _inv_box.get_children():
		ch.queue_free()
	for t in range(Config.TIER_COUNT):
		var qty: int = int(inv[t])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_inv_box.add_child(row)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.texture = block_textures[t]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)

		var unit_val: int = Config.calc_sell_payout(t, 1, haggle_lv)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s ×%d  ($%d)" % [Config.get_block_name(t), qty, unit_val]
		row.add_child(lbl)

		var btn_keep := Button.new()
		btn_keep.text = "Keep 10"
		btn_keep.disabled = qty <= Config.PICKAXE_CRAFT_COST
		btn_keep.pressed.connect(func(): sell_excess_requested.emit(t))
		row.add_child(btn_keep)

		var btn_all := Button.new()
		btn_all.text = "Sell"
		btn_all.disabled = qty <= 0
		btn_all.pressed.connect(func(): sell_all_tier_requested.emit(t))
		row.add_child(btn_all)

	# Rebuild upgrade rows
	for ch in _upg_box.get_children():
		ch.queue_free()
	for uid in Config.UPGRADE_ORDER:
		var info: Dictionary = Config.UPGRADES[uid]
		var lv: int = int(upgrades.get(uid, 0))
		var max_lv: int = int(info["max_level"])
		var cost: int = Config.get_upgrade_cost(uid, lv)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_upg_box.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s  Lv %d/%d\n%s" % [str(info["name"]), lv, max_lv, str(info["desc"])]
		lbl.add_theme_font_size_override("font_size", 13)
		row.add_child(lbl)

		var buy := Button.new()
		buy.custom_minimum_size = Vector2(106, 38)
		if cost < 0:
			buy.text = "MAX"
			buy.disabled = true
		else:
			buy.text = "$%d" % cost
			buy.disabled = cash < cost
			buy.pressed.connect(func(): buy_upgrade_requested.emit(uid))
		row.add_child(buy)
