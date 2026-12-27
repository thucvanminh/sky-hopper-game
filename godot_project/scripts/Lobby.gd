extends Control

## Cozy Pixel-Art Lobby:
##   1) Start: Play Offline (Solo) | Create Room | Join Room (+ mini game showcase)
##   2) Game Selection (Offline & Create): Illustrated poster cards for Don't Look Down | Dig It Up
##   3) Character Setup: Sky-stage animated preview + Name + 8 candy Color swatches
##   4) Room Waiting Panel: Golden room ticket + avatar player chips

@onready var backdrop: Control = $SkyBG
@onready var main_card: PanelContainer = $Center/Card
@onready var eyebrow_pill: PanelContainer = $Center/Card/Margin/VBox/HeaderBox/EyebrowWrap/EyebrowPill
@onready var eyebrow_label: Label = $Center/Card/Margin/VBox/HeaderBox/EyebrowWrap/EyebrowPill/Eyebrow
@onready var title_label: Label = $Center/Card/Margin/VBox/HeaderBox/Title
@onready var subtitle_label: Label = $Center/Card/Margin/VBox/HeaderBox/Subtitle

@onready var step_start: VBoxContainer = $Center/Card/Margin/VBox/StepStart
@onready var dld_thumb_panel: PanelContainer = $Center/Card/Margin/VBox/StepStart/HeroStrip/DLDThumbPanel
@onready var dig_thumb_panel: PanelContainer = $Center/Card/Margin/VBox/StepStart/HeroStrip/DigThumbPanel
@onready var offline_btn: Button = $Center/Card/Margin/VBox/StepStart/OfflineBtn
@onready var create_start_btn: Button = $Center/Card/Margin/VBox/StepStart/RoomBtns/CreateStartBtn
@onready var join_start_btn: Button = $Center/Card/Margin/VBox/StepStart/RoomBtns/JoinStartBtn

@onready var step_mode: VBoxContainer = $Center/Card/Margin/VBox/StepMode
@onready var mode_heading: Label = $Center/Card/Margin/VBox/StepMode/ModeHeading
@onready var mode_dld_card: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDLDCard
@onready var mode_dig_card: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDigCard
@onready var mode_dld_badge: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDLDCard/VBox/PosterWrap/Badge
@onready var mode_dig_badge: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDigCard/VBox/PosterWrap/Badge
@onready var mode_dld_tag: Label = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDLDCard/VBox/Tag
@onready var mode_dig_tag: Label = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDigCard/VBox/Tag
@onready var mode_desc_label: Label = $Center/Card/Margin/VBox/StepMode/ModeDescLabel
@onready var duration_row: HBoxContainer = $Center/Card/Margin/VBox/StepMode/DurationRow
@onready var dur_5_btn: Button = $Center/Card/Margin/VBox/StepMode/DurationRow/Dur5Btn
@onready var dur_10_btn: Button = $Center/Card/Margin/VBox/StepMode/DurationRow/Dur10Btn
@onready var dur_15_btn: Button = $Center/Card/Margin/VBox/StepMode/DurationRow/Dur15Btn
@onready var mode_back_btn: Button = $Center/Card/Margin/VBox/StepMode/ModeNav/ModeBackBtn
@onready var mode_next_btn: Button = $Center/Card/Margin/VBox/StepMode/ModeNav/ModeNextBtn

@onready var step_profile: VBoxContainer = $Center/Card/Margin/VBox/StepProfile
@onready var preview_box: PanelContainer = $Center/Card/Margin/VBox/StepProfile/TopRow/PreviewBox
@onready var preview_rect: TextureRect = $Center/Card/Margin/VBox/StepProfile/TopRow/PreviewBox/Stage/CharPreview
@onready var name_input: LineEdit = $Center/Card/Margin/VBox/StepProfile/TopRow/Controls/NameInput
@onready var swatch_grid: GridContainer = $Center/Card/Margin/VBox/StepProfile/TopRow/Controls/SwatchGrid
@onready var join_code_row: HBoxContainer = $Center/Card/Margin/VBox/StepProfile/JoinCodeRow
@onready var code_input: LineEdit = $Center/Card/Margin/VBox/StepProfile/JoinCodeRow/CodeInput
@onready var relay_row: HBoxContainer = $Center/Card/Margin/VBox/StepProfile/RelayRow
@onready var relay_input: LineEdit = $Center/Card/Margin/VBox/StepProfile/RelayRow/RelayInput
@onready var profile_back_btn: Button = $Center/Card/Margin/VBox/StepProfile/ProfileNav/ProfileBackBtn
@onready var confirm_btn: Button = $Center/Card/Margin/VBox/StepProfile/ProfileNav/ConfirmBtn

@onready var room_panel: VBoxContainer = $Center/Card/Margin/VBox/RoomPanel
@onready var code_ticket: PanelContainer = $Center/Card/Margin/VBox/RoomPanel/CodeTicket
@onready var room_code_label: Label = $Center/Card/Margin/VBox/RoomPanel/CodeTicket/TicketVBox/RoomCodeLabel
@onready var room_mode_label: Label = $Center/Card/Margin/VBox/RoomPanel/CodeTicket/TicketVBox/RoomModeLabel
@onready var players_grid: GridContainer = $Center/Card/Margin/VBox/RoomPanel/PlayersGrid
@onready var leave_room_btn: Button = $Center/Card/Margin/VBox/RoomPanel/RoomBtns/LeaveRoomBtn
@onready var start_btn: Button = $Center/Card/Margin/VBox/RoomPanel/RoomBtns/StartBtn
@onready var status_label: Label = $Center/Card/Margin/VBox/StatusLabel

var _flow: String = "solo" # "solo" | "create" | "join"
var _step: String = "start" # "start" | "mode" | "profile" | "room"
var _swatches: Array[Button] = []
var _preview_time: float = 0.0
var _preview_frame: int = 0
var _hovered_mode: String = ""

func _ready() -> void:
	name_input.text = GameState.player_name
	relay_input.text = NetworkManager.relay_url

	_apply_cozy_theme()
	_build_color_swatches()
	_wire_mode_cards()

	_select_color(GameState.color_index)
	_refresh_mode_ui()
	_show_step("start")

	# Step 1: Start
	offline_btn.pressed.connect(func():
		AudioManager.play_jump()
		_flow = "solo"
		status_label.text = ""
		_show_step("mode")
	)
	create_start_btn.pressed.connect(func():
		AudioManager.play_jump()
		_flow = "create"
		status_label.text = ""
		_show_step("mode")
	)
	join_start_btn.pressed.connect(func():
		AudioManager.play_jump()
		_flow = "join"
		status_label.text = ""
		_show_step("profile")
	)

	# Quick preview hover on the hero mini-thumbnails on Step 1
	dld_thumb_panel.mouse_entered.connect(func(): _update_backdrop_theme(false))
	dig_thumb_panel.mouse_entered.connect(func(): _update_backdrop_theme(true))

	# Step 2: Mode duration + nav
	dur_5_btn.pressed.connect(_select_duration.bind(300))
	dur_10_btn.pressed.connect(_select_duration.bind(600))
	dur_15_btn.pressed.connect(_select_duration.bind(900))
	mode_back_btn.pressed.connect(func():
		status_label.text = ""
		_show_step("start")
	)
	mode_next_btn.pressed.connect(func():
		AudioManager.play_jump()
		status_label.text = ""
		_show_step("profile")
	)

	# Step 3: Profile
	name_input.text_changed.connect(func(new_text: String):
		GameState.player_name = new_text.strip_edges().left(12)
		if GameState.player_name == "":
			GameState.player_name = "Player"
		NetworkManager.update_profile(GameState.player_name, GameState.color_index)
	)
	relay_input.text_changed.connect(func(new_url: String):
		NetworkManager.set_relay_url(new_url)
	)
	profile_back_btn.pressed.connect(func():
		status_label.text = ""
		_show_step("start" if _flow == "join" else "mode")
	)
	confirm_btn.pressed.connect(_on_confirm_profile)

	# Step 4: Room
	leave_room_btn.pressed.connect(_on_leave_room)
	start_btn.pressed.connect(_on_start_room)

	NetworkManager.room_created.connect(_on_room_created)
	NetworkManager.room_updated.connect(_on_room_updated)
	NetworkManager.room_meta_updated.connect(_on_room_meta_updated)
	NetworkManager.game_started.connect(_on_game_started)
	NetworkManager.connection_error.connect(_on_error)

func _make_card_style(bg: Color, border: Color, bw: int = 2, radius: int = 16, shadow_a: float = 0.32) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(bw)
	sb.border_color = border
	sb.shadow_color = Color(0.03, 0.04, 0.12, shadow_a)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _style_arcade_btn(btn: Button, bg: Color, lip: Color, hover_bg: Color, text_col: Color = Color.WHITE) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.set_corner_radius_all(12)
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_width_top = 2
	normal.border_width_bottom = 5
	normal.border_color = lip
	normal.shadow_color = Color(0.02, 0.03, 0.10, 0.32)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 3)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_bg
	hover.border_color = Color(1.0, 0.96, 0.80, 0.95)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	pressed.border_width_bottom = 2
	pressed.border_width_top = 4
	pressed.border_color = lip

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.09, 0.16, 0.85))
	btn.add_theme_constant_override("outline_size", 4)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _style_line_edit(le: LineEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.08, 0.16, 0.92)
	normal.set_corner_radius_all(10)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.45, 0.58, 0.85, 0.55)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color("#ffcf56")
	le.add_theme_stylebox_override("normal", normal)
	le.add_theme_stylebox_override("focus", focus)
	le.add_theme_color_override("font_color", Color("#f8fafc"))
	le.add_theme_color_override("font_placeholder_color", Color(0.65, 0.72, 0.86, 0.65))

func _apply_cozy_theme() -> void:
	# Main glass-slate floating card
	var card_sb := _make_card_style(Color(0.08, 0.11, 0.21, 0.88), Color(0.95, 0.84, 0.54, 0.68), 3, 20, 0.45)
	card_sb.shadow_size = 24
	card_sb.shadow_offset = Vector2(0, 10)
	card_sb.content_margin_left = 0
	card_sb.content_margin_right = 0
	card_sb.content_margin_top = 0
	card_sb.content_margin_bottom = 0
	main_card.add_theme_stylebox_override("panel", card_sb)

	# Eyebrow pill
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(1.0, 0.76, 0.24, 0.20)
	pill_sb.set_corner_radius_all(12)
	pill_sb.set_border_width_all(1)
	pill_sb.border_color = Color(1.0, 0.84, 0.42, 0.68)
	pill_sb.content_margin_left = 12
	pill_sb.content_margin_right = 12
	pill_sb.content_margin_top = 3
	pill_sb.content_margin_bottom = 3
	eyebrow_pill.add_theme_stylebox_override("panel", pill_sb)
	eyebrow_label.add_theme_color_override("font_color", Color("#ffe082"))

	# Title & subtitle typography
	title_label.add_theme_color_override("font_color", Color("#fff6d1"))
	title_label.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.22, 0.96))
	title_label.add_theme_constant_override("outline_size", 8)
	title_label.add_theme_color_override("font_shadow_color", Color(0.08, 0.05, 0.16, 0.7))
	title_label.add_theme_constant_override("shadow_offset_y", 4)

	subtitle_label.add_theme_color_override("font_color", Color("#c7daf8"))
	mode_heading.add_theme_color_override("font_color", Color("#fff0bf"))
	mode_desc_label.add_theme_color_override("font_color", Color("#d8e6ff"))
	status_label.add_theme_color_override("font_color", Color("#ffe596"))

	# Step 1 mini-thumbs
	var thumb_dld := _make_card_style(Color(0.11, 0.18, 0.34, 0.9), Color(0.42, 0.76, 1.0, 0.55), 2, 14, 0.22)
	var thumb_dig := _make_card_style(Color(0.19, 0.13, 0.26, 0.9), Color(1.0, 0.74, 0.34, 0.55), 2, 14, 0.22)
	dld_thumb_panel.add_theme_stylebox_override("panel", thumb_dld)
	dig_thumb_panel.add_theme_stylebox_override("panel", thumb_dig)

	# Selected badge pills on poster cards
	for badge in [mode_dld_badge, mode_dig_badge]:
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color("#ffbe3b")
		bsb.set_corner_radius_all(10)
		bsb.set_border_width_all(2)
		bsb.border_color = Color("#fff6cc")
		badge.add_theme_stylebox_override("panel", bsb)
		var txt := badge.get_node("Txt") as Label
		txt.add_theme_color_override("font_color", Color("#2a1a06"))

	mode_dld_tag.add_theme_color_override("font_color", Color("#7dd3fc"))
	mode_dig_tag.add_theme_color_override("font_color", Color("#fdba74"))

	# Step 3 sky-stage preview box
	var stage_sb := _make_card_style(Color(0.15, 0.28, 0.52, 0.92), Color(0.62, 0.80, 1.0, 0.65), 3, 16, 0.25)
	stage_sb.content_margin_left = 0
	stage_sb.content_margin_right = 0
	stage_sb.content_margin_top = 0
	stage_sb.content_margin_bottom = 0
	preview_box.add_theme_stylebox_override("panel", stage_sb)

	# Room code golden ticket
	var ticket_sb := _make_card_style(Color(0.16, 0.13, 0.08, 0.88), Color("#ffca4a"), 2, 14, 0.28)
	code_ticket.add_theme_stylebox_override("panel", ticket_sb)
	room_code_label.add_theme_color_override("font_color", Color("#ffe066"))
	room_code_label.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.03, 0.95))
	room_code_label.add_theme_constant_override("outline_size", 5)
	room_mode_label.add_theme_color_override("font_color", Color("#d8e6ff"))

	# Buttons!
	_style_arcade_btn(offline_btn, Color("#22c55e"), Color("#15803d"), Color("#34d399"))
	_style_arcade_btn(create_start_btn, Color("#0ea5e9"), Color("#0369a1"), Color("#38bdf8"))
	_style_arcade_btn(join_start_btn, Color("#8b5cf6"), Color("#5b21b6"), Color("#a78bfa"))

	_style_arcade_btn(mode_next_btn, Color("#f59e0b"), Color("#b45309"), Color("#fbbf24"))
	_style_arcade_btn(confirm_btn, Color("#22c55e"), Color("#15803d"), Color("#34d399"))
	_style_arcade_btn(start_btn, Color("#f59e0b"), Color("#b45309"), Color("#fbbf24"))

	_style_arcade_btn(mode_back_btn, Color("#475569"), Color("#1e293b"), Color("#64748b"))
	_style_arcade_btn(profile_back_btn, Color("#475569"), Color("#1e293b"), Color("#64748b"))
	_style_arcade_btn(leave_room_btn, Color("#ef4444"), Color("#991b1b"), Color("#f87171"))

	_style_line_edit(name_input)
	_style_line_edit(code_input)
	_style_line_edit(relay_input)

func _build_color_swatches() -> void:
	for i in range(GameState.PALETTE.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(48, 38)
		btn.text = ""
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var style := StyleBoxFlat.new()
		style.bg_color = GameState.PALETTE[i]
		style.set_corner_radius_all(10)
		style.border_width_left = 2
		style.border_width_right = 2
		style.border_width_top = 2
		style.border_width_bottom = 4
		style.border_color = GameState.PALETTE[i].darkened(0.32)
		btn.add_theme_stylebox_override("normal", style)
		var hover := style.duplicate() as StyleBoxFlat
		hover.border_color = Color(1, 1, 1, 0.92)
		hover.set_border_width_all(3)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		btn.pressed.connect(_select_color.bind(i))
		swatch_grid.add_child(btn)
		_swatches.append(btn)

func _wire_mode_cards() -> void:
	mode_dld_card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_star()
			_select_mode(GameState.MODE_DONT_LOOK_DOWN)
	)
	mode_dig_card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_star()
			_select_mode(GameState.MODE_DIG_IT_UP)
	)
	mode_dld_card.mouse_entered.connect(func():
		_hovered_mode = GameState.MODE_DONT_LOOK_DOWN
		_update_backdrop_theme(false)
		_refresh_mode_card_styles()
	)
	mode_dld_card.mouse_exited.connect(func():
		_hovered_mode = ""
		_update_backdrop_theme(GameState.game_mode == GameState.MODE_DIG_IT_UP)
		_refresh_mode_card_styles()
	)
	mode_dig_card.mouse_entered.connect(func():
		_hovered_mode = GameState.MODE_DIG_IT_UP
		_update_backdrop_theme(true)
		_refresh_mode_card_styles()
	)
	mode_dig_card.mouse_exited.connect(func():
		_hovered_mode = ""
		_update_backdrop_theme(GameState.game_mode == GameState.MODE_DIG_IT_UP)
		_refresh_mode_card_styles()
	)

func _update_backdrop_theme(is_dig: bool) -> void:
	if backdrop and backdrop.has_method("set_dig_theme"):
		backdrop.call("set_dig_theme", is_dig)

func _show_step(step: String) -> void:
	_step = step
	step_start.visible = step == "start"
	step_mode.visible = step == "mode"
	step_profile.visible = step == "profile"
	room_panel.visible = step == "room"

	if step == "mode":
		main_card.custom_minimum_size = Vector2(690, 0)
		subtitle_label.text = "Step 1/2 — Pick your adventure!"
		_refresh_mode_ui()
	else:
		main_card.custom_minimum_size = Vector2(640, 0)

	if step == "start":
		subtitle_label.text = "Choose how you want to play"
		_update_backdrop_theme(GameState.game_mode == GameState.MODE_DIG_IT_UP)
	elif step == "profile":
		join_code_row.visible = _flow == "join"
		relay_row.visible = false
		if _flow == "solo":
			subtitle_label.text = "Step 2/2 — Pick your name & color"
			confirm_btn.text = "Play %s!" % GameState.get_mode_display_name()
		elif _flow == "create":
			subtitle_label.text = "Step 2/2 — Pick your name & color"
			confirm_btn.text = "Create Room"
		else:
			subtitle_label.text = "Enter room code, name & color"
			confirm_btn.text = "Join Room"
	elif step == "room":
		subtitle_label.text = "Waiting for players..."
		_refresh_mode_ui()

func _select_mode(mode: String) -> void:
	if _step == "room" and not GameState.is_host:
		status_label.text = "Only the host can change the game mode."
		return
	GameState.game_mode = mode
	_refresh_mode_ui()
	if GameState.is_multiplayer and GameState.is_host and GameState.room_code != "":
		NetworkManager.set_room_mode(GameState.game_mode, GameState.match_duration_sec)

func _select_duration(sec: int) -> void:
	if _step == "room" and not GameState.is_host:
		return
	AudioManager.play_jump()
	GameState.match_duration_sec = sec
	_refresh_mode_ui()
	if GameState.is_multiplayer and GameState.is_host and GameState.room_code != "":
		NetworkManager.set_room_mode(GameState.game_mode, GameState.match_duration_sec)

func _refresh_duration_buttons() -> void:
	var pairs: Array = [
		[dur_5_btn, GameState.match_duration_sec == 300],
		[dur_10_btn, GameState.match_duration_sec == 600],
		[dur_15_btn, GameState.match_duration_sec == 900],
	]
	for p in pairs:
		var b: Button = p[0]
		var active: bool = p[1]
		b.button_pressed = active
		if active:
			_style_arcade_btn(b, Color("#f59e0b"), Color("#b45309"), Color("#fbbf24"))
		else:
			_style_arcade_btn(b, Color("#1e293b"), Color("#0f172a"), Color("#334155"), Color("#cbd5e1"))

func _refresh_mode_card_styles() -> void:
	var is_dig: bool = GameState.game_mode == GameState.MODE_DIG_IT_UP
	var dld_hov: bool = _hovered_mode == GameState.MODE_DONT_LOOK_DOWN
	var dig_hov: bool = _hovered_mode == GameState.MODE_DIG_IT_UP

	mode_dld_badge.visible = not is_dig
	mode_dig_badge.visible = is_dig

	if not is_dig:
		mode_dld_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.12, 0.22, 0.42, 0.96), Color("#ffcf4a"), 4, 16, 0.42))
	elif dld_hov:
		mode_dld_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.12, 0.19, 0.36, 0.92), Color("#7dd3fc"), 3, 16, 0.30))
	else:
		mode_dld_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.09, 0.13, 0.24, 0.84), Color(0.45, 0.62, 0.88, 0.40), 2, 16, 0.20))

	if is_dig:
		mode_dig_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.24, 0.15, 0.28, 0.96), Color("#ffcf4a"), 4, 16, 0.42))
	elif dig_hov:
		mode_dig_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.20, 0.14, 0.26, 0.92), Color("#fdba74"), 3, 16, 0.30))
	else:
		mode_dig_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.12, 0.10, 0.20, 0.84), Color(0.68, 0.52, 0.45, 0.40), 2, 16, 0.20))

func _refresh_mode_ui() -> void:
	var is_dig: bool = GameState.game_mode == GameState.MODE_DIG_IT_UP
	duration_row.visible = is_dig
	_refresh_duration_buttons()
	_refresh_mode_card_styles()
	_update_backdrop_theme(is_dig)

	if is_dig:
		mode_desc_label.text = "Dig glittering ores, press B to sell & upgrade your pickaxe. Highest Cash wins!"
		start_btn.text = "Start Digging!"
		room_mode_label.text = "MODE: Dig It Up  •  %s" % GameState.format_time(float(GameState.match_duration_sec))
	else:
		mode_desc_label.text = "Climb from 0m to 2000m across Meadow, Autumn, Snow & Cosmic Space!"
		start_btn.text = "Start Climbing!"
		room_mode_label.text = "MODE: Don't Look Down  •  0m → 2000m"

func _select_color(idx: int) -> void:
	GameState.color_index = idx
	preview_rect.texture = GameState.get_character_preview_texture(idx, _preview_frame)
	for i in range(_swatches.size()):
		var sb := _swatches[i].get_theme_stylebox("normal") as StyleBoxFlat
		if sb:
			if i == idx:
				sb.border_color = Color(1, 1, 1, 1)
				sb.set_border_width_all(4)
				sb.shadow_color = Color(1, 1, 1, 0.35)
				sb.shadow_size = 6
			else:
				sb.border_color = GameState.PALETTE[i].darkened(0.32)
				sb.border_width_left = 2
				sb.border_width_right = 2
				sb.border_width_top = 2
				sb.border_width_bottom = 4
				sb.shadow_size = 0
	NetworkManager.update_profile(GameState.player_name, GameState.color_index)

func _process(delta: float) -> void:
	_preview_time += delta
	var seq: Array[int] = [0, 1, 0, 1, 2, 3, 2, 3, 4]
	var next_f: int = seq[int(_preview_time * 2.6) % seq.size()]
	if next_f != _preview_frame:
		_preview_frame = next_f
		preview_rect.texture = GameState.get_character_preview_texture(GameState.color_index, _preview_frame)

func _sync_name_and_url() -> void:
	var n := name_input.text.strip_edges().left(12)
	GameState.player_name = n if n != "" else "Player"
	NetworkManager.set_relay_url(relay_input.text)

func _on_confirm_profile() -> void:
	AudioManager.play_jump()
	_sync_name_and_url()
	if _flow == "solo":
		NetworkManager.disconnect_relay()
		GameState.reset_to_solo()
		get_tree().change_scene_to_file(GameState.get_game_scene_path())
	elif _flow == "create":
		status_label.text = "Connecting & creating %s room (may take ~20s)..." % GameState.get_mode_display_name()
		NetworkManager.create_room(
			GameState.player_name,
			GameState.color_index,
			GameState.game_mode,
			GameState.match_duration_sec
		)
	else:
		var code := code_input.text.strip_edges().to_upper()
		if code.length() < 4:
			status_label.text = "Please enter a 5-character room code!"
			return
		status_label.text = "Connecting & joining room %s (may take ~20s)..." % code
		NetworkManager.join_room(code, GameState.player_name, GameState.color_index)

func _on_leave_room() -> void:
	NetworkManager.disconnect_relay()
	GameState.is_multiplayer = false
	GameState.room_code = ""
	status_label.text = ""
	_show_step("start")

func _on_room_created(code: String) -> void:
	status_label.text = "Share this code with 2–4 players."
	room_code_label.text = "ROOM CODE: %s" % code
	_show_step("room")

func _on_room_meta_updated(_mode: String, _duration_sec: int, _phase: String) -> void:
	_refresh_mode_ui()

func _rebuild_player_chips(players: Array) -> void:
	for child in players_grid.get_children():
		child.queue_free()
	for p in players:
		var c_idx := clampi(int(p.get("color_index", 0)), 0, GameState.COLOR_LABELS.size() - 1)
		var p_name := str(p.get("name", "Player"))
		var is_h := bool(p.get("is_host", false))
		var p_col := GameState.get_color(c_idx)

		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel", _make_card_style(Color(0.11, 0.15, 0.28, 0.92), Color(p_col.r, p_col.g, p_col.b, 0.85), 2, 12, 0.18))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		chip.add_child(row)

		var avatar := TextureRect.new()
		avatar.texture = GameState.get_character_preview_texture(c_idx, 0)
		avatar.custom_minimum_size = Vector2(36, 36)
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(avatar)

		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 0)
		var name_lbl := Label.new()
		name_lbl.text = "%s%s" % [p_name, " ★" if is_h else ""]
		name_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
		name_lbl.add_theme_font_size_override("font_size", 15)
		info.add_child(name_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = "%s%s" % [GameState.COLOR_LABELS[c_idx], "  •  Host" if is_h else ""]
		sub_lbl.add_theme_color_override("font_color", p_col.lightened(0.25))
		sub_lbl.add_theme_font_size_override("font_size", 11)
		info.add_child(sub_lbl)

		row.add_child(info)
		players_grid.add_child(chip)

func _on_room_updated(players: Array) -> void:
	_show_step("room")
	room_code_label.text = "ROOM CODE: %s" % GameState.room_code
	_rebuild_player_chips(players)
	start_btn.visible = GameState.is_host
	_refresh_mode_ui()
	status_label.text = "Players in room: %d/4" % players.size()

func _on_start_room() -> void:
	if GameState.is_host:
		AudioManager.play_star()
		NetworkManager.start_game(randi_range(100000, 9999999))

func _on_game_started(_seed: int) -> void:
	get_tree().change_scene_to_file(GameState.get_game_scene_path())

func _on_error(msg: String) -> void:
	status_label.text = "Error: %s" % msg
