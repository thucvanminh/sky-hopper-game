extends CanvasLayer

## HUD for Dig It Up: cash, pickaxe, depth, countdown timer, mini leaderboard, hold-H bar, results.

signal lobby_requested()
signal replay_requested()
signal open_shop_requested()
signal drop_block_requested(tier: int, qty: int)

const Config = preload("res://scripts/dig/DigConfig.gd")
const HomeShopScript = preload("res://scripts/dig/DigHomeShop.gd")
const HotbarSlotScript = preload("res://scripts/dig/DigHotbarSlot.gd")

@onready var cash_label: Label = $TopLeft/VBox/CashLabel
@onready var pickaxe_label: Label = $TopLeft/VBox/PickaxeLabel
@onready var depth_label: Label = $TopLeft/VBox/DepthLabel
@onready var inv_label: Label = $TopLeft/VBox/InvLabel
@onready var timer_label: Label = $TopCenter/VBox/TimerLabel
@onready var room_label: Label = $TopCenter/VBox/RoomLabel
@onready var board_label: Label = $TopRight/VBox/BoardLabel
@onready var hold_panel: PanelContainer = $HoldPanel
@onready var hold_bar: ProgressBar = $HoldPanel/VBox/HoldBar
@onready var hold_text: Label = $HoldPanel/VBox/HoldText
@onready var hint_label: Label = $HintLabel
@onready var hotbar_row: HBoxContainer = $HotbarPanel/HotbarRow
@onready var shop_center: CenterContainer = $ShopCenter
@onready var results_panel: PanelContainer = $ResultsCenter/ResultsPanel
@onready var results_list: Label = $ResultsCenter/ResultsPanel/VBox/ResultsList
@onready var results_center: CenterContainer = $ResultsCenter

var home_shop: DigHomeShop
var _hotbar_slots: Array[DigHotbarSlot] = []
var _block_textures: Array[Texture2D] = []
var _banner_lbl: Label
var _banner_timer: float = 0.0

func _ready() -> void:
	hold_panel.visible = false
	shop_center.visible = false
	results_center.visible = false

	home_shop = HomeShopScript.new()
	shop_center.add_child(home_shop)

	_banner_lbl = Label.new()
	_banner_lbl.anchors_preset = Control.PRESET_TOP_WIDE
	_banner_lbl.offset_top = 92.0
	_banner_lbl.offset_bottom = 136.0
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 24)
	_banner_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.12, 1))
	_banner_lbl.add_theme_constant_override("outline_size", 6)
	_banner_lbl.visible = false
	add_child(_banner_lbl)

	for t in range(Config.TIER_COUNT):
		_block_textures.append(load("res://assets/sprites/dig_block_%d.png" % t) as Texture2D)
		var slot: DigHotbarSlot = HotbarSlotScript.new()
		slot.tier = t
		slot.set_slot_data(t, 0, _block_textures[t])
		slot.drag_started.connect(func(stier: int, sqty: int):
			hint_label.text = "Release outside the hotbar to discard %d %s!" % [sqty, Config.get_block_name(stier)]
		)
		slot.drag_discarded.connect(func(stier: int, sqty: int):
			drop_block_requested.emit(stier, sqty)
		)
		hotbar_row.add_child(slot)
		_hotbar_slots.append(slot)

	_apply_hud_styles()
	$TopLeft/VBox/LobbyBtn.pressed.connect(func(): lobby_requested.emit())
	$ResultsCenter/ResultsPanel/VBox/BtnRow/LobbyBtn2.pressed.connect(func(): lobby_requested.emit())
	$ResultsCenter/ResultsPanel/VBox/BtnRow/ReplayBtn.pressed.connect(func(): replay_requested.emit())

func _apply_hud_styles() -> void:
	var card_paths: Array[String] = ["TopLeft", "TopCenter", "TopRight", "HotbarPanel"]
	for path in card_paths:
		var panel := get_node_or_null(path) as PanelContainer
		if panel:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.08, 0.11, 0.18, 0.84)
			sb.set_corner_radius_all(12)
			sb.set_border_width_all(2)
			sb.border_color = Color(0.55, 0.68, 0.90, 0.45)
			sb.content_margin_left = 12
			sb.content_margin_right = 12
			sb.content_margin_top = 8
			sb.content_margin_bottom = 8
			panel.add_theme_stylebox_override("panel", sb)
	if hint_label:
		hint_label.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 0.92))
		hint_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.10, 0.95))
		hint_label.add_theme_constant_override("outline_size", 4)
	if cash_label:
		cash_label.add_theme_color_override("font_color", Color("#ffe066"))
	if timer_label:
		timer_label.add_theme_color_override("font_color", Color("#9be7ff"))

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		var alpha: float = clampf(_banner_timer * 1.4, 0.0, 1.0)
		_banner_lbl.modulate = Color(1, 1, 1, alpha)
		if _banner_timer <= 0.0:
			_banner_lbl.visible = false

func show_banner(text: String, color: Color = Color("#ffe066"), duration: float = 2.4) -> void:
	if _banner_lbl:
		_banner_lbl.text = text
		_banner_lbl.add_theme_color_override("font_color", color)
		_banner_lbl.modulate = Color(1, 1, 1, 1)
		_banner_lbl.visible = true
		_banner_timer = duration

func update_stats(player: Dictionary, depth_rows: int, remaining_sec: float) -> void:
	var cash: int = int(player.get("cash", 0))
	var p_tier: int = int(player.get("pickaxe_tier", 0))
	var dmg: int = Config.calc_damage(p_tier, int(player["upgrades"].get("damage_boost", 0)))
	var inv: Array = player["inventory"]
	var total_blocks: int = 0
	for q in inv:
		total_blocks += int(q)

	cash_label.text = "CASH: $%d" % cash
	pickaxe_label.text = "%s (DMG %d)" % [Config.get_pickaxe_name(p_tier), dmg]
	depth_label.text = "Depth: %dm  |  Mined: %d" % [maxi(0, depth_rows), int(player.get("total_blocks_mined", 0))]
	inv_label.text = "Bag: %d blocks" % total_blocks

	timer_label.text = GameState.format_time(remaining_sec)
	if GameState.is_multiplayer and GameState.room_code != "":
		room_label.text = "ROOM %s" % GameState.room_code
	else:
		room_label.text = "SOLO PRACTICE"

	var next_pickaxe_tier: int = p_tier + 1
	var craft_ing_tier: int = Config.get_craft_ingredient_tier(next_pickaxe_tier) if next_pickaxe_tier < Config.TIER_COUNT else -1
	for t in range(Config.TIER_COUNT):
		if t < _hotbar_slots.size():
			var qty: int = int(inv[t])
			var craft_ready: bool = t == craft_ing_tier and qty >= Config.PICKAXE_CRAFT_COST
			_hotbar_slots[t].set_slot_data(t, qty, _block_textures[t], craft_ready)

	if str(player.get("location", "mine")) == "home":
		hint_label.text = "BAG & UPGRADES OPEN  ·  Press [B] or Close to resume mining"
	else:
		hint_label.text = "A/D Move  ·  Space Jump  ·  Click/J Dig  ·  [B] Bag & Upgrade  ·  Drag slot out to drop"

func update_leaderboard(entries: Array) -> void:
	var lines: Array[String] = []
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		var loc := " [Home]" if str(e.get("location", "mine")) == "home" else ""
		lines.append("#%d %s: $%d%s" % [i + 1, str(e.get("name", "Player")), int(e.get("cash", 0)), loc])
	board_label.text = "\n".join(lines) if lines.size() > 0 else "No players"

func update_return_hold(progress: float, active: bool) -> void:
	hold_panel.visible = false

func set_shop_visible(is_open: bool) -> void:
	shop_center.visible = is_open

func show_results(entries: Array) -> void:
	shop_center.visible = false
	hold_panel.visible = false
	results_center.visible = true
	var lines: Array[String] = []
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		var crown := "#1 " if i == 0 else ""
		lines.append("%s#%d %s — $%d  (%s, %d mined)" % [
			crown,
			i + 1,
			str(e.get("name", "Player")),
			int(e.get("cash", 0)),
			Config.get_pickaxe_name(int(e.get("pickaxe_tier", 0))),
			int(e.get("total_blocks_mined", 0)),
		])
	results_list.text = "\n".join(lines)
