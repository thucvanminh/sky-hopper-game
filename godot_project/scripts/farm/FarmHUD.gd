class_name FarmHUD
extends CanvasLayer

## Cozy pixel-styled HUD for Farmchain Co-op: stats, timer, 9-slot hotbar, toasts,
## Research modal, Upgrades modal, and End Match Summary.

signal crop_selected(crop_id: String)
signal research_unlock_requested(crop_id: String)
signal upgrade_buy_requested(branch: String)
signal lobby_requested()
signal replay_requested()
signal modal_visibility_changed(is_open: bool)

const FarmDataRef = preload("res://scripts/farm/FarmData.gd")

var _money_lbl: Label
var _water_lbl: Label
var _water_bar: ProgressBar
var _research_lbl: Label
var _bag_lbl: Label
var _timer_lbl: Label
var _room_lbl: Label
var _mute_btn: Button

var _hotbar_buttons: Array[Button] = []
var _hotbar_lock_overlays: Array[ColorRect] = []
var _hotbar_price_lbls: Array[Label] = []
var _hotbar_panels: Array[PanelContainer] = []
var _selected_crop_id: String = "corn"
var _unlocked_crops: Array[String] = ["corn"]

var _toast_box: VBoxContainer
var _research_overlay: ColorRect
var _research_grid: GridContainer
var _research_rp_lbl: Label
var _upgrade_overlay: ColorRect
var _upgrade_list: VBoxContainer
var _upgrade_money_lbl: Label
var _results_overlay: ColorRect
var _results_stats_lbl: Label
var _results_board: VBoxContainer

var _cached_state: Dictionary = {}
var _crop_tex_cache: Dictionary = {}

func _ready() -> void:
	_build_top_hud()
	_build_hotbar()
	_build_toast_layer()
	_build_research_modal()
	_build_upgrade_modal()
	_build_results_modal()
	_refresh_hotbar_visuals()

func _make_panel_style(bg: Color, border: Color, radius: int = 10, border_w: int = 2, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = int(pad * 0.7)
	sb.content_margin_bottom = int(pad * 0.7)
	return sb

func _make_button_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _get_crop_icon(crop_id: String) -> Texture2D:
	if _crop_tex_cache.has(crop_id):
		return _crop_tex_cache[crop_id] as Texture2D
	var tex: Texture2D = FarmDataRef.get_crop_texture(crop_id, 2)
	_crop_tex_cache[crop_id] = tex
	return tex

func _build_top_hud() -> void:
	# Top-Left: Team Shared Resources
	var tl := PanelContainer.new()
	tl.position = Vector2(14.0, 12.0)
	tl.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.14, 0.10, 0.88), Color("#d4b46a"), 12, 2, 12))
	add_child(tl)

	var tl_row := HBoxContainer.new()
	tl_row.add_theme_constant_override("separation", 16)
	tl.add_child(tl_row)

	# Money
	_money_lbl = Label.new()
	_money_lbl.text = "$0"
	_money_lbl.add_theme_font_size_override("font_size", 20)
	_money_lbl.add_theme_color_override("font_color", Color("#ffe066"))
	tl_row.add_child(_money_lbl)

	# Water
	var water_col := VBoxContainer.new()
	water_col.add_theme_constant_override("separation", 2)
	tl_row.add_child(water_col)
	_water_lbl = Label.new()
	_water_lbl.text = "Water 20/20"
	_water_lbl.add_theme_font_size_override("font_size", 13)
	_water_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
	water_col.add_child(_water_lbl)

	_water_bar = ProgressBar.new()
	_water_bar.custom_minimum_size = Vector2(96.0, 8.0)
	_water_bar.max_value = 20.0
	_water_bar.value = 20.0
	_water_bar.show_percentage = false
	var wb_bg := StyleBoxFlat.new()
	wb_bg.bg_color = Color(0.06, 0.11, 0.18, 0.95)
	wb_bg.set_corner_radius_all(4)
	var wb_fill := StyleBoxFlat.new()
	wb_fill.bg_color = Color("#38bdf8")
	wb_fill.set_corner_radius_all(4)
	_water_bar.add_theme_stylebox_override("background", wb_bg)
	_water_bar.add_theme_stylebox_override("fill", wb_fill)
	water_col.add_child(_water_bar)

	# Research
	_research_lbl = Label.new()
	_research_lbl.text = "RP 0"
	_research_lbl.add_theme_font_size_override("font_size", 16)
	_research_lbl.add_theme_color_override("font_color", Color("#c084fc"))
	tl_row.add_child(_research_lbl)

	# Bag
	_bag_lbl = Label.new()
	_bag_lbl.text = "Bag 0"
	_bag_lbl.add_theme_font_size_override("font_size", 16)
	_bag_lbl.add_theme_color_override("font_color", Color("#fdba74"))
	tl_row.add_child(_bag_lbl)

	# Top-Center: Timer & Mode
	var tc := PanelContainer.new()
	tc.anchor_left = 0.5
	tc.anchor_right = 0.5
	tc.offset_left = -88.0
	tc.offset_right = 88.0
	tc.offset_top = 12.0
	tc.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.14, 0.10, 0.88), Color("#9be07b"), 12, 2, 10))
	add_child(tc)

	var tc_col := VBoxContainer.new()
	tc_col.alignment = BoxContainer.ALIGNMENT_CENTER
	tc_col.add_theme_constant_override("separation", 0)
	tc.add_child(tc_col)

	_timer_lbl = Label.new()
	_timer_lbl.text = "05:00"
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 22)
	_timer_lbl.add_theme_color_override("font_color", Color("#ecfccb"))
	tc_col.add_child(_timer_lbl)

	_room_lbl = Label.new()
	_room_lbl.text = "CO-OP FARM • SOLO"
	_room_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_lbl.add_theme_font_size_override("font_size", 11)
	_room_lbl.add_theme_color_override("font_color", Color("#a7d796"))
	tc_col.add_child(_room_lbl)

	# Top-Right: Mute + Lobby
	var tr := HBoxContainer.new()
	tr.anchor_left = 1.0
	tr.anchor_right = 1.0
	tr.offset_left = -182.0
	tr.offset_right = -14.0
	tr.offset_top = 14.0
	tr.add_theme_constant_override("separation", 8)
	add_child(tr)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX ON"
	_mute_btn.custom_minimum_size = Vector2(76.0, 34.0)
	_mute_btn.add_theme_font_size_override("font_size", 13)
	_mute_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.14, 0.20, 0.14, 0.90), Color("#7eb872")))
	_mute_btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.20, 0.28, 0.20, 0.95), Color("#a7e094")))
	_mute_btn.pressed.connect(func():
		var is_muted: bool = AudioManager.toggle_mute()
		_mute_btn.text = "SFX OFF" if is_muted else "SFX ON"
	)
	tr.add_child(_mute_btn)

	var lobby_btn := Button.new()
	lobby_btn.text = "Lobby"
	lobby_btn.custom_minimum_size = Vector2(76.0, 34.0)
	lobby_btn.add_theme_font_size_override("font_size", 13)
	lobby_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.22, 0.14, 0.12, 0.90), Color("#d48a6a")))
	lobby_btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.32, 0.20, 0.16, 0.95), Color("#f0a888")))
	lobby_btn.pressed.connect(func(): lobby_requested.emit())
	tr.add_child(lobby_btn)

func _build_hotbar() -> void:
	var bar_bg := PanelContainer.new()
	bar_bg.anchor_left = 0.5
	bar_bg.anchor_right = 0.5
	bar_bg.anchor_top = 1.0
	bar_bg.anchor_bottom = 1.0
	bar_bg.offset_left = -336.0
	bar_bg.offset_right = 336.0
	bar_bg.offset_top = -82.0
	bar_bg.offset_bottom = -10.0
	bar_bg.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.13, 0.09, 0.90), Color("#c9a962"), 12, 2, 8))
	add_child(bar_bg)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	bar_bg.add_child(row)

	for i in range(FarmDataRef.CROPS.size()):
		var crop: Dictionary = FarmDataRef.CROPS[i]
		var cid: String = str(crop["id"])
		var slot_panel := PanelContainer.new()
		slot_panel.custom_minimum_size = Vector2(66.0, 58.0)
		slot_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.16, 0.19, 0.14, 0.95), Color(0.45, 0.50, 0.40, 0.8), 8, 2, 2))
		row.add_child(slot_panel)
		_hotbar_panels.append(slot_panel)

		var btn := Button.new()
		btn.flat = true
		btn.custom_minimum_size = Vector2(62.0, 54.0)
		btn.tooltip_text = "%s (%d) • Sell %s • Water %d" % [
			str(crop["name"]),
			i + 1,
			FarmDataRef.format_money(int(crop["sell_value"])),
			int(crop["water_cost"]),
		]
		var captured_id: String = cid
		btn.pressed.connect(func():
			if _unlocked_crops.has(captured_id):
				set_selected_crop(captured_id)
				crop_selected.emit(captured_id)
			else:
				show_toast("Unlock %s at Research Terminal!" % str(crop["name"]), Color("#d8b4fe"))
		)
		slot_panel.add_child(btn)
		_hotbar_buttons.append(btn)

		var icon := TextureRect.new()
		icon.texture = _get_crop_icon(cid)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(14.0, 4.0)
		icon.size = Vector2(34.0, 34.0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon)

		var key_lbl := Label.new()
		key_lbl.text = str(i + 1)
		key_lbl.position = Vector2(4.0, 1.0)
		key_lbl.add_theme_font_size_override("font_size", 11)
		key_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78, 0.9))
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(key_lbl)

		var cost_lbl := Label.new()
		var cost: int = int(crop["seed_cost"])
		cost_lbl.text = "FREE" if cost == 0 else FarmDataRef.format_money(cost)
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_lbl.position = Vector2(0.0, 37.0)
		cost_lbl.size = Vector2(62.0, 16.0)
		cost_lbl.add_theme_font_size_override("font_size", 10)
		cost_lbl.add_theme_color_override("font_color", Color("#a3e635") if cost == 0 else Color("#fde047"))
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(cost_lbl)
		_hotbar_price_lbls.append(cost_lbl)

		var lock_rect := ColorRect.new()
		lock_rect.color = Color(0.05, 0.06, 0.08, 0.65)
		lock_rect.size = Vector2(62.0, 54.0)
		lock_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lock_lbl := Label.new()
		lock_lbl.text = "LOCK"
		lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lock_lbl.size = Vector2(62.0, 54.0)
		lock_lbl.add_theme_font_size_override("font_size", 11)
		lock_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
		lock_rect.add_child(lock_lbl)
		btn.add_child(lock_rect)
		_hotbar_lock_overlays.append(lock_rect)

func _build_toast_layer() -> void:
	_toast_box = VBoxContainer.new()
	_toast_box.anchor_left = 0.5
	_toast_box.anchor_right = 0.5
	_toast_box.offset_left = -190.0
	_toast_box.offset_right = 190.0
	_toast_box.offset_top = 80.0
	_toast_box.add_theme_constant_override("separation", 6)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)

func _build_research_modal() -> void:
	_research_overlay = ColorRect.new()
	_research_overlay.color = Color(0.03, 0.05, 0.04, 0.68)
	_research_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_research_overlay.visible = false
	add_child(_research_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_research_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760.0, 440.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.13, 0.16, 0.96), Color("#c084fc"), 14, 3, 18))
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)

	var header := HBoxContainer.new()
	col.add_child(header)

	var title := Label.new()
	title.text = "RESEARCH TERMINAL  •  UNLOCK CROP TIERS"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#e9d5ff"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_research_rp_lbl = Label.new()
	_research_rp_lbl.text = "RP 0"
	_research_rp_lbl.add_theme_font_size_override("font_size", 18)
	_research_rp_lbl.add_theme_color_override("font_color", Color("#c084fc"))
	header.add_child(_research_rp_lbl)

	var close_btn := Button.new()
	close_btn.text = "  X  "
	close_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.28, 0.14, 0.18, 0.95), Color("#f472b6")))
	close_btn.pressed.connect(func(): close_modals())
	header.add_child(close_btn)

	_research_grid = GridContainer.new()
	_research_grid.columns = 3
	_research_grid.add_theme_constant_override("h_separation", 10)
	_research_grid.add_theme_constant_override("v_separation", 10)
	col.add_child(_research_grid)

func _build_upgrade_modal() -> void:
	_upgrade_overlay = ColorRect.new()
	_upgrade_overlay.color = Color(0.03, 0.05, 0.04, 0.68)
	_upgrade_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrade_overlay.visible = false
	add_child(_upgrade_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrade_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560.0, 350.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.14, 0.11, 0.96), Color("#fbbf24"), 14, 3, 18))
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)

	var header := HBoxContainer.new()
	col.add_child(header)

	var title := Label.new()
	title.text = "UPGRADE BENCH  •  SHARED TEAM BOOSTS"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#fef08a"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_upgrade_money_lbl = Label.new()
	_upgrade_money_lbl.text = "$0"
	_upgrade_money_lbl.add_theme_font_size_override("font_size", 18)
	_upgrade_money_lbl.add_theme_color_override("font_color", Color("#fde047"))
	header.add_child(_upgrade_money_lbl)

	var close_btn := Button.new()
	close_btn.text = "  X  "
	close_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.28, 0.14, 0.18, 0.95), Color("#f472b6")))
	close_btn.pressed.connect(func(): close_modals())
	header.add_child(close_btn)

	_upgrade_list = VBoxContainer.new()
	_upgrade_list.add_theme_constant_override("separation", 10)
	col.add_child(_upgrade_list)

func _build_results_modal() -> void:
	_results_overlay = ColorRect.new()
	_results_overlay.color = Color(0.02, 0.04, 0.03, 0.78)
	_results_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_results_overlay.visible = false
	add_child(_results_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_results_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540.0, 400.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.14, 0.10, 0.97), Color("#86efac"), 16, 3, 22))
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var title := Label.new()
	title.text = "HARVEST COMPLETE!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#fef08a"))
	col.add_child(title)

	_results_stats_lbl = Label.new()
	_results_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_stats_lbl.add_theme_font_size_override("font_size", 16)
	_results_stats_lbl.add_theme_color_override("font_color", Color("#dcfce7"))
	col.add_child(_results_stats_lbl)

	var board_title := Label.new()
	board_title.text = "TEAM CONTRIBUTIONS"
	board_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_title.add_theme_font_size_override("font_size", 14)
	board_title.add_theme_color_override("font_color", Color("#a7d796"))
	col.add_child(board_title)

	_results_board = VBoxContainer.new()
	_results_board.add_theme_constant_override("separation", 6)
	_results_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_results_board)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	col.add_child(btn_row)

	var replay_btn := Button.new()
	replay_btn.text = "Play Again"
	replay_btn.custom_minimum_size = Vector2(140.0, 42.0)
	replay_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.16, 0.34, 0.18, 0.95), Color("#86efac")))
	replay_btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.22, 0.44, 0.24, 1.0), Color("#bbf7d0")))
	replay_btn.pressed.connect(func(): replay_requested.emit())
	btn_row.add_child(replay_btn)

	var lobby_btn := Button.new()
	lobby_btn.text = "Back to Lobby"
	lobby_btn.custom_minimum_size = Vector2(140.0, 42.0)
	lobby_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.24, 0.16, 0.14, 0.95), Color("#fca5a5")))
	lobby_btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.34, 0.22, 0.18, 1.0), Color("#fecaca")))
	lobby_btn.pressed.connect(func(): lobby_requested.emit())
	btn_row.add_child(lobby_btn)

func is_any_modal_open() -> bool:
	return _research_overlay.visible or _upgrade_overlay.visible or _results_overlay.visible

func open_research_modal() -> void:
	_upgrade_overlay.visible = false
	_research_overlay.visible = true
	_rebuild_research_cards()
	modal_visibility_changed.emit(true)

func open_upgrade_modal() -> void:
	_research_overlay.visible = false
	_upgrade_overlay.visible = true
	_rebuild_upgrade_cards()
	modal_visibility_changed.emit(true)

func close_modals() -> void:
	if _results_overlay.visible:
		return
	var was_open: bool = _research_overlay.visible or _upgrade_overlay.visible
	_research_overlay.visible = false
	_upgrade_overlay.visible = false
	if was_open:
		modal_visibility_changed.emit(false)

func show_results(state: Dictionary, leaderboard: Array = []) -> void:
	_research_overlay.visible = false
	_upgrade_overlay.visible = false
	_results_overlay.visible = true
	modal_visibility_changed.emit(true)

	var total_money: int = int(state.get("total_money_earned", state.get("money", 0)))
	var total_harvested: int = int(state.get("total_harvested", 0))
	var unlocked: Array = state.get("unlocked_crops", ["corn"])
	_results_stats_lbl.text = "Team Earned: %s   •   Harvested: %d   •   Crops Unlocked: %d/%d" % [
		FarmDataRef.format_money(total_money),
		total_harvested,
		unlocked.size(),
		FarmDataRef.CROPS.size(),
	]

	for child in _results_board.get_children():
		child.queue_free()

	var rows: Array = []
	if not leaderboard.is_empty():
		rows = leaderboard
	else:
		var contribs: Dictionary = state.get("contributions", {})
		for pid in contribs.keys():
			rows.append(contribs[pid])
	if rows.is_empty():
		rows.append({
			"name": GameState.player_name,
			"color_index": GameState.color_index,
			"planted": 0,
			"harvested": total_harvested,
			"earned": total_money,
		})

	rows.sort_custom(func(a: Variant, b: Variant) -> bool:
		var da: Dictionary = a as Dictionary
		var db: Dictionary = b as Dictionary
		var ea: int = int(da.get("earned", da.get("money", 0)))
		var eb: int = int(db.get("earned", db.get("money", 0)))
		if ea != eb:
			return ea > eb
		return int(da.get("harvested", 0)) > int(db.get("harvested", 0))
	)

	for i in range(rows.size()):
		var entry: Dictionary = rows[i] as Dictionary
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.15, 0.20, 0.14, 0.90), GameState.get_color(int(entry.get("color_index", 0))), 8, 2, 8))
		var hbox := HBoxContainer.new()
		card.add_child(hbox)

		var name_lbl := Label.new()
		name_lbl.text = "#%d  %s" % [i + 1, str(entry.get("name", "Farmer"))]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", GameState.get_color(int(entry.get("color_index", 0))).lightened(0.4))
		hbox.add_child(name_lbl)

		var stat_lbl := Label.new()
		stat_lbl.text = "Harvested: %d   •   Planted: %d   •   Earned: %s" % [
			int(entry.get("harvested", 0)),
			int(entry.get("planted", 0)),
			FarmDataRef.format_money(int(entry.get("earned", entry.get("money", 0)))),
		]
		stat_lbl.add_theme_font_size_override("font_size", 13)
		stat_lbl.add_theme_color_override("font_color", Color("#fef9c3"))
		hbox.add_child(stat_lbl)
		_results_board.add_child(card)

func set_selected_crop(crop_id: String) -> void:
	_selected_crop_id = crop_id
	_refresh_hotbar_visuals()

func update_timer(remaining_sec: float) -> void:
	if remaining_sec < 0.0:
		_timer_lbl.text = "UNLIMITED"
		_timer_lbl.add_theme_color_override("font_color", Color("#86efac"))
		return
	_timer_lbl.text = GameState.format_time(remaining_sec)
	if remaining_sec <= 30.0:
		_timer_lbl.add_theme_color_override("font_color", Color("#fca5a5"))
	else:
		_timer_lbl.add_theme_color_override("font_color", Color("#ecfccb"))

func update_state(state: Dictionary) -> void:
	_cached_state = state
	var money: int = int(state.get("money", 0))
	var water: int = int(state.get("water", 0))
	var water_max: int = maxi(1, int(state.get("water_max", 20)))
	var research: int = int(state.get("research", 0))
	var bag: Dictionary = state.get("harvested_bag", {})
	var bag_total: int = 0
	for k in bag.keys():
		bag_total += int(bag[k])

	_money_lbl.text = FarmDataRef.format_money(money)
	_water_lbl.text = "Water %d/%d" % [water, water_max]
	_water_bar.max_value = float(water_max)
	_water_bar.value = float(water)
	_research_lbl.text = "RP %s" % FarmDataRef.format_number(research)
	_bag_lbl.text = "Bag %d" % bag_total

	if GameState.is_multiplayer and GameState.room_code != "":
		_room_lbl.text = "CO-OP • %s" % GameState.room_code
	else:
		_room_lbl.text = "CO-OP FARM • SOLO"

	var raw_unlocked: Array = state.get("unlocked_crops", ["corn"])
	_unlocked_crops.clear()
	for u in raw_unlocked:
		_unlocked_crops.append(str(u))
	if not _unlocked_crops.has("corn"):
		_unlocked_crops.append("corn")
	if not _unlocked_crops.has(_selected_crop_id):
		_selected_crop_id = "corn"

	_refresh_hotbar_visuals()
	if _research_overlay.visible:
		_rebuild_research_cards()
	if _upgrade_overlay.visible:
		_rebuild_upgrade_cards()

func _refresh_hotbar_visuals() -> void:
	for i in range(FarmDataRef.CROPS.size()):
		var cid: String = str(FarmDataRef.CROPS[i]["id"])
		var unlocked: bool = _unlocked_crops.has(cid)
		var selected: bool = (cid == _selected_crop_id)
		_hotbar_lock_overlays[i].visible = not unlocked

		var border_col: Color = Color("#ffe066") if selected else (Color("#78a665") if unlocked else Color(0.32, 0.35, 0.32, 0.7))
		var bg_col: Color = Color(0.24, 0.28, 0.16, 0.98) if selected else Color(0.14, 0.17, 0.13, 0.92)
		var bw: int = 3 if selected else 2
		_hotbar_panels[i].add_theme_stylebox_override("panel", _make_panel_style(bg_col, border_col, 8, bw, 2))

func _rebuild_research_cards() -> void:
	for child in _research_grid.get_children():
		child.queue_free()

	var research: int = int(_cached_state.get("research", 0))
	_research_rp_lbl.text = "RP %s" % FarmDataRef.format_number(research)

	for crop in FarmDataRef.CROPS:
		var cid: String = str(crop["id"])
		var unlocked: bool = _unlocked_crops.has(cid)
		var r_cost: int = int(crop["research_cost"])
		var can_buy: bool = (not unlocked) and research >= r_cost

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(230.0, 112.0)
		var border: Color = Color("#6ee7b7") if unlocked else (Color("#c084fc") if can_buy else Color(0.38, 0.42, 0.48, 0.7))
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.17, 0.22, 0.96), border, 10, 2, 10))
		_research_grid.add_child(card)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 5)
		card.add_child(col)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		col.add_child(top)

		var icon := TextureRect.new()
		icon.texture = _get_crop_icon(cid)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(36.0, 36.0)
		top.add_child(icon)

		var info_col := VBoxContainer.new()
		info_col.add_theme_constant_override("separation", 1)
		top.add_child(info_col)

		var name_lbl := Label.new()
		name_lbl.text = str(crop["name"])
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", crop["accent"] as Color)
		info_col.add_child(name_lbl)

		var stats_lbl := Label.new()
		stats_lbl.text = "Sell %s  •  +%d RP" % [FarmDataRef.format_money(int(crop["sell_value"])), int(crop["research_gain"])]
		stats_lbl.add_theme_font_size_override("font_size", 11)
		stats_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
		info_col.add_child(stats_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = "Seed %s  •  %.1fs  •  Water %d" % [
			"FREE" if int(crop["seed_cost"]) == 0 else FarmDataRef.format_money(int(crop["seed_cost"])),
			float(crop["grow_sec"]),
			int(crop["water_cost"]),
		]
		sub_lbl.add_theme_font_size_override("font_size", 11)
		sub_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
		col.add_child(sub_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0.0, 28.0)
		if unlocked:
			btn.text = "UNLOCKED"
			btn.disabled = true
			btn.add_theme_stylebox_override("disabled", _make_button_style(Color(0.12, 0.25, 0.18, 0.9), Color("#34d399")))
		else:
			btn.text = "Unlock (%d RP)" % r_cost
			btn.disabled = not can_buy
			btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.32, 0.18, 0.48, 0.95), Color("#c084fc")))
			btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.42, 0.24, 0.62, 1.0), Color("#e9d5ff")))
			btn.add_theme_stylebox_override("disabled", _make_button_style(Color(0.16, 0.17, 0.20, 0.8), Color(0.35, 0.37, 0.42)))
			var captured_id: String = cid
			btn.pressed.connect(func(): research_unlock_requested.emit(captured_id))
		col.add_child(btn)

func _rebuild_upgrade_cards() -> void:
	for child in _upgrade_list.get_children():
		child.queue_free()

	var money: int = int(_cached_state.get("money", 0))
	var upgrades: Dictionary = _cached_state.get("upgrades", {})
	_upgrade_money_lbl.text = FarmDataRef.format_money(money)

	for branch in FarmDataRef.UPGRADE_ORDER:
		var def: Dictionary = FarmDataRef.UPGRADES[branch]
		var lvl: int = clampi(int(upgrades.get(branch, 1)), 1, FarmDataRef.MAX_UPGRADE_LEVEL)
		var price: int = FarmDataRef.get_upgrade_price(branch, lvl)
		var is_max: bool = (price < 0 or lvl >= FarmDataRef.MAX_UPGRADE_LEVEL)
		var can_buy: bool = (not is_max) and money >= price

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.18, 0.14, 0.95), def["color"] as Color, 10, 2, 12))
		_upgrade_list.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		row.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "%s  (Lv %d/%d)" % [str(def["name"]), lvl, FarmDataRef.MAX_UPGRADE_LEVEL]
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", def["color"] as Color)
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = _format_upgrade_detail(branch, lvl)
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color("#d1fae5"))
		info.add_child(desc_lbl)

		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 4)
		for p in range(FarmDataRef.MAX_UPGRADE_LEVEL):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(22.0, 6.0)
			pip.color = (def["color"] as Color) if p < lvl else Color(0.24, 0.28, 0.24, 0.9)
			pips.add_child(pip)
		info.add_child(pips)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(132.0, 42.0)
		if is_max:
			btn.text = "MAXED"
			btn.disabled = true
			btn.add_theme_stylebox_override("disabled", _make_button_style(Color(0.16, 0.24, 0.18, 0.9), Color("#6ee7b7")))
		else:
			btn.text = "Buy %s" % FarmDataRef.format_money(price)
			btn.disabled = not can_buy
			btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.32, 0.26, 0.10, 0.95), Color("#fbbf24")))
			btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.44, 0.36, 0.12, 1.0), Color("#fef08a")))
			btn.add_theme_stylebox_override("disabled", _make_button_style(Color(0.16, 0.18, 0.16, 0.8), Color(0.35, 0.38, 0.35)))
			var captured_branch: String = branch
			btn.pressed.connect(func(): upgrade_buy_requested.emit(captured_branch))
		row.add_child(btn)

func _format_upgrade_detail(branch: String, lvl: int) -> String:
	var next_lvl: int = mini(lvl + 1, FarmDataRef.MAX_UPGRADE_LEVEL)
	match branch:
		"water_tank":
			var cur: int = FarmDataRef.get_water_max(lvl)
			var nxt: int = FarmDataRef.get_water_max(next_lvl)
			return "Max Water: %d -> %d" % [cur, nxt] if lvl < FarmDataRef.MAX_UPGRADE_LEVEL else "Max Water: %d (MAX)" % cur
		"growth_speed":
			var cur_pct: int = roundi((1.0 - FarmDataRef.get_grow_time_mult(lvl)) * 100.0)
			var nxt_pct: int = roundi((1.0 - FarmDataRef.get_grow_time_mult(next_lvl)) * 100.0)
			return "Grow Speed: -%d%% -> -%d%% time" % [cur_pct, nxt_pct] if lvl < FarmDataRef.MAX_UPGRADE_LEVEL else "Grow Speed: -%d%% time (MAX)" % cur_pct
		"sell_mult":
			var cur_m: float = FarmDataRef.get_sell_mult(lvl)
			var nxt_m: float = FarmDataRef.get_sell_mult(next_lvl)
			return "Sell Value: %.2fx -> %.2fx" % [cur_m, nxt_m] if lvl < FarmDataRef.MAX_UPGRADE_LEVEL else "Sell Value: %.2fx (MAX)" % cur_m
		_:
			return ""

func show_toast(text: String, color: Color = Color("#fef08a")) -> void:
	if not _toast_box:
		return
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.08, 0.90), color, 8, 2, 6))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	_toast_box.add_child(panel)

	# Limit simultaneous toasts
	while _toast_box.get_child_count() > 4:
		_toast_box.get_child(0).queue_free()

	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.55)
	tw.tween_callback(func():
		if is_instance_valid(panel):
			panel.queue_free()
	)
