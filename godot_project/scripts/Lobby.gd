extends Control

## Cozy Pixel-Art Lobby:
##   1) Start: Play Offline (Solo) | Create Room | Join Room (+ 4-game mini showcase)
##   2) Game Selection (Offline & Create): 2x2 cards for Don't Look Down, Dig It Up, Knockback, Farmchain Co-op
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
@onready var kb_thumb_panel: PanelContainer = $Center/Card/Margin/VBox/StepStart/HeroStrip/KBThumbPanel
@onready var farm_thumb_panel: PanelContainer = $Center/Card/Margin/VBox/StepStart/HeroStrip/FarmThumbPanel
@onready var offline_btn: Button = $Center/Card/Margin/VBox/StepStart/OfflineBtn
@onready var create_start_btn: Button = $Center/Card/Margin/VBox/StepStart/RoomBtns/CreateStartBtn
@onready var join_start_btn: Button = $Center/Card/Margin/VBox/StepStart/RoomBtns/JoinStartBtn

@onready var step_mode: VBoxContainer = $Center/Card/Margin/VBox/StepMode
@onready var mode_heading: Label = $Center/Card/Margin/VBox/StepMode/ModeHeading
@onready var mode_dld_card: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDLDCard
@onready var mode_dig_card: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDigCard
@onready var mode_kb_card: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeKBCard
@onready var mode_farm_card: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeFarmCard
@onready var mode_dld_badge: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDLDCard/VBox/PosterWrap/Badge
@onready var mode_dig_badge: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDigCard/VBox/PosterWrap/Badge
@onready var mode_kb_badge: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeKBCard/VBox/PosterWrap/Badge
@onready var mode_farm_badge: PanelContainer = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeFarmCard/VBox/PosterWrap/Badge
@onready var mode_dld_tag: Label = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDLDCard/VBox/Tag
@onready var mode_dig_tag: Label = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeDigCard/VBox/Tag
@onready var mode_kb_tag: Label = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeKBCard/VBox/Tag
@onready var mode_farm_tag: Label = $Center/Card/Margin/VBox/StepMode/ModeRow/ModeFarmCard/VBox/Tag
@onready var mode_desc_label: Label = $Center/Card/Margin/VBox/StepMode/ModeDescLabel
@onready var duration_row: HBoxContainer = $Center/Card/Margin/VBox/StepMode/DurationRow
@onready var dur_5_btn: Button = $Center/Card/Margin/VBox/StepMode/DurationRow/Dur5Btn
@onready var dur_10_btn: Button = $Center/Card/Margin/VBox/StepMode/DurationRow/Dur10Btn
@onready var dur_15_btn: Button = $Center/Card/Margin/VBox/StepMode/DurationRow/Dur15Btn
@onready var lives_row: HBoxContainer = $Center/Card/Margin/VBox/StepMode/LivesRow
@onready var lives_3_btn: Button = $Center/Card/Margin/VBox/StepMode/LivesRow/Lives3Btn
@onready var lives_5_btn: Button = $Center/Card/Margin/VBox/StepMode/LivesRow/Lives5Btn
@onready var lives_7_btn: Button = $Center/Card/Margin/VBox/StepMode/LivesRow/Lives7Btn
@onready var mode_back_btn: Button = $Center/Card/Margin/VBox/StepMode/ModeNav/ModeBackBtn
@onready var mode_next_btn: Button = $Center/Card/Margin/VBox/StepMode/ModeNav/ModeNextBtn

@onready var step_learn: VBoxContainer = $Center/Card/Margin/VBox/StepLearn
@onready var play_style_btn: Button = $Center/Card/Margin/VBox/StepLearn/PlayStyleRow/PlayStyleBtn
@onready var learn_style_btn: Button = $Center/Card/Margin/VBox/StepLearn/PlayStyleRow/LearnStyleBtn
@onready var style_desc_label: Label = $Center/Card/Margin/VBox/StepLearn/StyleDescLabel
@onready var learn_editor: PanelContainer = $Center/Card/Margin/VBox/StepLearn/LearnEditor
@onready var tab_manual_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/TabRow/TabManualBtn
@onready var tab_csv_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/TabRow/TabCsvBtn
@onready var q_count_label: Label = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/TabRow/QCountLabel
@onready var manual_panel: VBoxContainer = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel
@onready var q_input: LineEdit = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel/QInput
@onready var correct_input: LineEdit = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel/AnsGrid/CorrectInput
@onready var wrong1_input: LineEdit = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel/AnsGrid/Wrong1Input
@onready var wrong2_input: LineEdit = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel/AnsGrid/Wrong2Input
@onready var wrong3_input: LineEdit = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel/AnsGrid/Wrong3Input
@onready var add_q_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel/ManualActionRow/AddQBtn
@onready var clear_q_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel/ManualActionRow/ClearQBtn
@onready var q_list: VBoxContainer = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/ManualPanel/QScroll/QList
@onready var csv_panel: VBoxContainer = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/CsvPanel
@onready var choose_csv_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/CsvPanel/CsvBtnRow/ChooseCsvBtn
@onready var template_csv_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/CsvPanel/CsvBtnRow/TemplateCsvBtn
@onready var parse_csv_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/CsvPanel/CsvBtnRow/ParseCsvBtn
@onready var csv_text_edit: TextEdit = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/CsvPanel/CsvTextEdit
@onready var csv_warn_label: Label = $Center/Card/Margin/VBox/StepLearn/LearnEditor/EditorVBox/CsvPanel/CsvWarnLabel
@onready var learn_back_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnNav/LearnBackBtn
@onready var learn_next_btn: Button = $Center/Card/Margin/VBox/StepLearn/LearnNav/LearnNextBtn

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
var _step: String = "start" # "start" | "mode" | "learn" | "profile" | "room"
var _learn_tab: String = "manual" # "manual" | "csv"
var _file_picker: WebFilePicker = null
var _step_learn_settings: VBoxContainer
var _settings_summary_lbl: Label
var _energy_spin: SpinBox
var _settings_dur_btns: Array[Array] = []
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
	_build_learn_settings_step()

	_file_picker = WebFilePicker.new()
	add_child(_file_picker)
	_file_picker.file_loaded.connect(_on_csv_file_loaded)
	_file_picker.file_failed.connect(_on_csv_file_failed)

	_select_color(GameState.color_index)
	_refresh_mode_ui()
	_refresh_learn_ui()
	_show_step("start")

	# Step 1: Start
	offline_btn.pressed.connect(func():
		AudioManager.play_jump()
		_flow = "solo"
		GameState.play_style = GameState.PLAY_STYLE_PLAY
		status_label.text = ""
		_show_step("mode")
	)
	create_start_btn.pressed.connect(func():
		AudioManager.play_jump()
		_flow = "create"
		status_label.text = ""
		NetworkManager.pre_connect()
		_show_step("mode")
	)
	join_start_btn.pressed.connect(func():
		AudioManager.play_jump()
		_flow = "join"
		status_label.text = ""
		NetworkManager.pre_connect()
		_show_step("profile")
	)

	# Quick preview hover on the hero mini-thumbnails on Step 1
	dld_thumb_panel.mouse_entered.connect(func(): _update_backdrop_theme(false))
	dig_thumb_panel.mouse_entered.connect(func(): _update_backdrop_theme(true))
	kb_thumb_panel.mouse_entered.connect(func(): _update_backdrop_theme(true))
	farm_thumb_panel.mouse_entered.connect(func(): _update_backdrop_theme(false))

	# Step 2: Mode duration + lives + nav
	dur_5_btn.pressed.connect(_select_duration.bind(300))
	dur_10_btn.pressed.connect(_select_duration.bind(600))
	dur_15_btn.pressed.connect(_select_duration.bind(900))
	lives_3_btn.pressed.connect(_select_lives.bind(3))
	lives_5_btn.pressed.connect(_select_lives.bind(5))
	lives_7_btn.pressed.connect(_select_lives.bind(7))
	mode_back_btn.pressed.connect(func():
		status_label.text = ""
		_show_step("start")
	)
	mode_next_btn.pressed.connect(func():
		AudioManager.play_jump()
		status_label.text = ""
		if _flow == "create":
			_show_step("learn")
		else:
			GameState.play_style = GameState.PLAY_STYLE_PLAY
			_show_step("profile")
	)

	# Step 2b (Create Room ONLY): Play vs Learn
	play_style_btn.pressed.connect(_select_play_style.bind(GameState.PLAY_STYLE_PLAY))
	learn_style_btn.pressed.connect(_select_play_style.bind(GameState.PLAY_STYLE_LEARN))
	tab_manual_btn.pressed.connect(_select_learn_tab.bind("manual"))
	tab_csv_btn.pressed.connect(_select_learn_tab.bind("csv"))
	add_q_btn.pressed.connect(_on_add_manual_question)
	clear_q_btn.pressed.connect(_on_clear_questions)
	choose_csv_btn.pressed.connect(func():
		AudioManager.play_jump()
		if _file_picker != null:
			_file_picker.open_picker()
	)
	template_csv_btn.pressed.connect(func():
		AudioManager.play_jump()
		csv_text_edit.text = QuestionBank.get_csv_template()
		csv_warn_label.add_theme_color_override("font_color", Color("#cbd5e1"))
		csv_warn_label.text = "Sample template loaded. Edit rows if needed, then click Parse CSV."
	)
	parse_csv_btn.pressed.connect(func():
		AudioManager.play_jump()
		_import_csv_text(csv_text_edit.text, "pasted CSV")
	)
	learn_back_btn.pressed.connect(func():
		status_label.text = ""
		_show_step("mode")
	)
	learn_next_btn.pressed.connect(_on_learn_next)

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
		if _flow == "join":
			_show_step("start")
		elif _flow == "create":
			if GameState.play_style == GameState.PLAY_STYLE_LEARN:
				_show_step("learn_settings")
			else:
				_show_step("learn")
		else:
			_show_step("mode")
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
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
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
	normal.content_margin_top = 7
	normal.content_margin_bottom = 7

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

func _style_text_edit(te: TextEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.08, 0.16, 0.94)
	normal.set_corner_radius_all(10)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.45, 0.58, 0.85, 0.55)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color("#ffcf56")
	te.add_theme_stylebox_override("normal", normal)
	te.add_theme_stylebox_override("focus", focus)
	te.add_theme_color_override("font_color", Color("#f8fafc"))
	te.add_theme_color_override("font_placeholder_color", Color(0.65, 0.72, 0.86, 0.60))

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

	# Step 1 mini-thumbs (4 modes)
	dld_thumb_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.11, 0.18, 0.34, 0.9), Color(0.42, 0.76, 1.0, 0.55), 2, 14, 0.22))
	dig_thumb_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.19, 0.13, 0.26, 0.9), Color(1.0, 0.74, 0.34, 0.55), 2, 14, 0.22))
	kb_thumb_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.18, 0.11, 0.30, 0.9), Color(0.75, 0.52, 1.0, 0.58), 2, 14, 0.22))
	farm_thumb_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.11, 0.22, 0.16, 0.9), Color(0.45, 0.88, 0.58, 0.58), 2, 14, 0.22))

	# Selected badge pills on poster cards
	for badge in [mode_dld_badge, mode_dig_badge, mode_kb_badge, mode_farm_badge]:
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color("#ffbe3b")
		bsb.set_corner_radius_all(9)
		bsb.set_border_width_all(2)
		bsb.border_color = Color("#fff6cc")
		badge.add_theme_stylebox_override("panel", bsb)
		var txt := badge.get_node("Txt") as Label
		txt.add_theme_color_override("font_color", Color("#2a1a06"))

	mode_dld_tag.add_theme_color_override("font_color", Color("#7dd3fc"))
	mode_dig_tag.add_theme_color_override("font_color", Color("#fdba74"))
	mode_kb_tag.add_theme_color_override("font_color", Color("#d8b4fe"))
	mode_farm_tag.add_theme_color_override("font_color", Color("#86efac"))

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
	_style_arcade_btn(learn_back_btn, Color("#475569"), Color("#1e293b"), Color("#64748b"))
	_style_arcade_btn(learn_next_btn, Color("#f59e0b"), Color("#b45309"), Color("#fbbf24"))
	_style_arcade_btn(add_q_btn, Color("#22c55e"), Color("#15803d"), Color("#34d399"))
	_style_arcade_btn(clear_q_btn, Color("#475569"), Color("#1e293b"), Color("#64748b"))
	_style_arcade_btn(choose_csv_btn, Color("#0ea5e9"), Color("#0369a1"), Color("#38bdf8"))
	_style_arcade_btn(template_csv_btn, Color("#475569"), Color("#1e293b"), Color("#64748b"))
	_style_arcade_btn(parse_csv_btn, Color("#22c55e"), Color("#15803d"), Color("#34d399"))
	_style_arcade_btn(profile_back_btn, Color("#475569"), Color("#1e293b"), Color("#64748b"))
	_style_arcade_btn(leave_room_btn, Color("#ef4444"), Color("#991b1b"), Color("#f87171"))

	learn_editor.add_theme_stylebox_override("panel", _make_card_style(Color(0.06, 0.09, 0.19, 0.90), Color(0.42, 0.62, 0.92, 0.50), 2, 14, 0.22))
	style_desc_label.add_theme_color_override("font_color", Color("#d8e6ff"))
	q_count_label.add_theme_color_override("font_color", Color("#ffe082"))
	csv_warn_label.add_theme_color_override("font_color", Color("#cbd5e1"))

	_style_line_edit(name_input)
	_style_line_edit(code_input)
	_style_line_edit(relay_input)
	_style_line_edit(q_input)
	_style_line_edit(correct_input)
	_style_line_edit(wrong1_input)
	_style_line_edit(wrong2_input)
	_style_line_edit(wrong3_input)
	_style_text_edit(csv_text_edit)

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

func _is_dark_backdrop_mode(mode: String) -> bool:
	return mode == GameState.MODE_DIG_IT_UP or mode == GameState.MODE_KNOCKBACK

func _wire_single_mode_card(card: PanelContainer, mode: String) -> void:
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_star()
			_select_mode(mode)
	)
	card.mouse_entered.connect(func():
		_hovered_mode = mode
		_update_backdrop_theme(_is_dark_backdrop_mode(mode))
		_refresh_mode_card_styles()
	)
	card.mouse_exited.connect(func():
		_hovered_mode = ""
		_update_backdrop_theme(_is_dark_backdrop_mode(GameState.game_mode))
		_refresh_mode_card_styles()
	)

func _wire_mode_cards() -> void:
	_wire_single_mode_card(mode_dld_card, GameState.MODE_DONT_LOOK_DOWN)
	_wire_single_mode_card(mode_dig_card, GameState.MODE_DIG_IT_UP)
	_wire_single_mode_card(mode_kb_card, GameState.MODE_KNOCKBACK)
	_wire_single_mode_card(mode_farm_card, GameState.MODE_FARMCHAIN)

func _update_backdrop_theme(is_dig: bool) -> void:
	if backdrop and backdrop.has_method("set_dig_theme"):
		backdrop.call("set_dig_theme", is_dig)

func _show_step(step: String) -> void:
	_step = step
	step_start.visible = step == "start"
	step_mode.visible = step == "mode"
	step_learn.visible = step == "learn"
	if _step_learn_settings != null:
		_step_learn_settings.visible = step == "learn_settings"
	step_profile.visible = step == "profile"
	room_panel.visible = step == "room"

	if step == "mode":
		main_card.custom_minimum_size = Vector2(720, 0)
		subtitle_label.text = "Step 1/3 — Pick your adventure!" if _flow == "create" else "Step 1/2 — Pick your adventure!"
		mode_next_btn.text = "Next: Play vs Learn" if _flow == "create" else "Next: Name & Color"
		_refresh_mode_ui()
	elif step == "learn":
		main_card.custom_minimum_size = Vector2(760, 0)
		subtitle_label.text = "Step 2/3 — Play or enter your questions!"
		_refresh_learn_ui()
	elif step == "learn_settings":
		main_card.custom_minimum_size = Vector2(680, 0)
		subtitle_label.text = "Learn Settings — Energy & Match Time"
		_refresh_learn_settings_ui()
	else:
		main_card.custom_minimum_size = Vector2(680, 0)

	if step == "start":
		subtitle_label.text = "Choose how you want to play"
		_update_backdrop_theme(_is_dark_backdrop_mode(GameState.game_mode))
	elif step == "profile":
		join_code_row.visible = _flow == "join"
		relay_row.visible = false
		if _flow == "solo":
			subtitle_label.text = "Step 2/2 — Pick your name & color"
			confirm_btn.text = "Play %s!" % GameState.get_mode_display_name()
		elif _flow == "create":
			subtitle_label.text = "Step 3/3 — Pick your name & color"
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
		NetworkManager.set_room_mode(GameState.game_mode, GameState.match_duration_sec, GameState.match_lives)

func _select_duration(sec: int) -> void:
	if _step == "room" and not GameState.is_host:
		return
	AudioManager.play_jump()
	GameState.match_duration_sec = sec
	_refresh_mode_ui()
	if GameState.is_multiplayer and GameState.is_host and GameState.room_code != "":
		NetworkManager.set_room_mode(GameState.game_mode, GameState.match_duration_sec, GameState.match_lives)

func _select_lives(lives: int) -> void:
	if _step == "room" and not GameState.is_host:
		return
	AudioManager.play_jump()
	GameState.match_lives = lives
	_refresh_mode_ui()
	if GameState.is_multiplayer and GameState.is_host and GameState.room_code != "":
		NetworkManager.set_room_mode(GameState.game_mode, GameState.match_duration_sec, GameState.match_lives)

func _refresh_toggle_buttons(pairs: Array) -> void:
	for p in pairs:
		var b: Button = p[0]
		var active: bool = p[1]
		b.button_pressed = active
		if active:
			_style_arcade_btn(b, Color("#f59e0b"), Color("#b45309"), Color("#fbbf24"))
		else:
			_style_arcade_btn(b, Color("#1e293b"), Color("#0f172a"), Color("#334155"), Color("#cbd5e1"))

func _refresh_duration_buttons() -> void:
	_refresh_toggle_buttons([
		[dur_5_btn, GameState.match_duration_sec == 300],
		[dur_10_btn, GameState.match_duration_sec == 600],
		[dur_15_btn, GameState.match_duration_sec == 900],
	])

func _refresh_lives_buttons() -> void:
	_refresh_toggle_buttons([
		[lives_3_btn, GameState.match_lives == 3],
		[lives_5_btn, GameState.match_lives == 5],
		[lives_7_btn, GameState.match_lives == 7],
	])

func _apply_mode_card_style(card: PanelContainer, badge: PanelContainer, mode: String, sel_bg: Color, hov_bg: Color, idle_bg: Color, hov_border: Color, idle_border: Color) -> void:
	var selected: bool = GameState.game_mode == mode
	var hovered: bool = _hovered_mode == mode
	badge.visible = selected
	if selected:
		card.add_theme_stylebox_override("panel", _make_card_style(sel_bg, Color("#ffcf4a"), 4, 15, 0.42))
	elif hovered:
		card.add_theme_stylebox_override("panel", _make_card_style(hov_bg, hov_border, 3, 15, 0.30))
	else:
		card.add_theme_stylebox_override("panel", _make_card_style(idle_bg, idle_border, 2, 15, 0.20))

func _refresh_mode_card_styles() -> void:
	_apply_mode_card_style(
		mode_dld_card, mode_dld_badge, GameState.MODE_DONT_LOOK_DOWN,
		Color(0.12, 0.22, 0.42, 0.96), Color(0.12, 0.19, 0.36, 0.92), Color(0.09, 0.13, 0.24, 0.84),
		Color("#7dd3fc"), Color(0.45, 0.62, 0.88, 0.40)
	)
	_apply_mode_card_style(
		mode_dig_card, mode_dig_badge, GameState.MODE_DIG_IT_UP,
		Color(0.24, 0.15, 0.28, 0.96), Color(0.20, 0.14, 0.26, 0.92), Color(0.12, 0.10, 0.20, 0.84),
		Color("#fdba74"), Color(0.68, 0.52, 0.45, 0.40)
	)
	_apply_mode_card_style(
		mode_kb_card, mode_kb_badge, GameState.MODE_KNOCKBACK,
		Color(0.22, 0.12, 0.36, 0.96), Color(0.19, 0.12, 0.30, 0.92), Color(0.12, 0.09, 0.22, 0.84),
		Color("#d8b4fe"), Color(0.65, 0.48, 0.88, 0.42)
	)
	_apply_mode_card_style(
		mode_farm_card, mode_farm_badge, GameState.MODE_FARMCHAIN,
		Color(0.11, 0.26, 0.18, 0.96), Color(0.12, 0.22, 0.17, 0.92), Color(0.08, 0.15, 0.12, 0.84),
		Color("#86efac"), Color(0.44, 0.78, 0.56, 0.42)
	)

func _refresh_mode_ui() -> void:
	var mode: String = GameState.game_mode
	duration_row.visible = (mode == GameState.MODE_DIG_IT_UP or mode == GameState.MODE_FARMCHAIN)
	lives_row.visible = (mode == GameState.MODE_KNOCKBACK)
	_refresh_duration_buttons()
	_refresh_lives_buttons()
	_refresh_mode_card_styles()
	_update_backdrop_theme(_is_dark_backdrop_mode(mode))

	match mode:
		GameState.MODE_DIG_IT_UP:
			mode_desc_label.text = "Dig glittering ores, press B to sell & upgrade your pickaxe. Highest Cash wins!"
			start_btn.text = "Start Digging!"
			room_mode_label.text = "MODE: Dig It Up  •  %s" % GameState.format_duration(GameState.match_duration_sec)
		GameState.MODE_KNOCKBACK:
			mode_desc_label.text = "Pixelate rivals to raise frag %, blast them off the arena & outlast everyone!"
			start_btn.text = "Start Battle!"
			room_mode_label.text = "MODE: Knockback  •  %d Lives" % GameState.match_lives
		GameState.MODE_FARMCHAIN:
			mode_desc_label.text = "Team up to plant, water, harvest & research crops together for peak farm cash!"
			start_btn.text = "Start Farming!"
			room_mode_label.text = "MODE: Farmchain Co-op  •  %s" % GameState.format_duration(GameState.match_duration_sec)
		_:
			mode_desc_label.text = "Climb from 0m to 2000m across Meadow, Autumn, Snow & Cosmic Space!"
			start_btn.text = "Start Climbing!"
			room_mode_label.text = "MODE: Don't Look Down  •  0m -> 2000m"
	if GameState.play_style == GameState.PLAY_STYLE_LEARN:
		room_mode_label.text += " • LEARN (%d Qs, +%d EN/Q)" % [GameState.question_bank.size(), int(round(GameState.energy_per_question))]

func _build_learn_settings_step() -> void:
	var card_vbox: Node = step_learn.get_parent()
	_step_learn_settings = VBoxContainer.new()
	_step_learn_settings.visible = false
	_step_learn_settings.add_theme_constant_override("separation", 18)
	card_vbox.add_child(_step_learn_settings)
	card_vbox.move_child(_step_learn_settings, step_learn.get_index() + 1)

	# Summary pill showing questions are locked & ready
	var summary_panel := PanelContainer.new()
	summary_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.08, 0.22, 0.16, 0.92), Color("#34d399"), 2, 12, 0.20))
	_step_learn_settings.add_child(summary_panel)
	_settings_summary_lbl = Label.new()
	_settings_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_summary_lbl.add_theme_font_size_override("font_size", 16)
	_settings_summary_lbl.add_theme_color_override("font_color", Color("#bbf7d0"))
	summary_panel.add_child(_settings_summary_lbl)

	# Panel 1: Energy per correct answer
	var en_panel := PanelContainer.new()
	en_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.11, 0.15, 0.27, 0.94), Color("#fde047"), 2, 14, 0.22))
	_step_learn_settings.add_child(en_panel)
	var en_vbox := VBoxContainer.new()
	en_vbox.add_theme_constant_override("separation", 8)
	en_panel.add_child(en_vbox)

	var en_title := Label.new()
	en_title.text = "Energy per correct answer"
	en_title.add_theme_font_size_override("font_size", 16)
	en_title.add_theme_color_override("font_color", Color("#fef08a"))
	en_vbox.add_child(en_title)

	var en_row := HBoxContainer.new()
	en_row.add_theme_constant_override("separation", 12)
	en_vbox.add_child(en_row)
	var en_hint := Label.new()
	en_hint.text = "Recommended: 35 EN (no upper limit on total Energy!)"
	en_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	en_hint.add_theme_font_size_override("font_size", 13)
	en_hint.add_theme_color_override("font_color", Color("#cbd5e1"))
	en_row.add_child(en_hint)

	_energy_spin = SpinBox.new()
	_energy_spin.min_value = 5.0
	_energy_spin.max_value = 500.0
	_energy_spin.step = 5.0
	_energy_spin.value = GameState.energy_per_question
	_energy_spin.suffix = " EN"
	_energy_spin.custom_minimum_size = Vector2(138, 38)
	_energy_spin.value_changed.connect(func(v: float):
		GameState.energy_per_question = clampf(v, 5.0, 500.0)
	)
	en_row.add_child(_energy_spin)

	# Panel 2: Match Duration (with Unlimited!)
	var dur_panel := PanelContainer.new()
	dur_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.11, 0.15, 0.27, 0.94), Color("#7dd3fc"), 2, 14, 0.22))
	_step_learn_settings.add_child(dur_panel)
	var dur_vbox := VBoxContainer.new()
	dur_vbox.add_theme_constant_override("separation", 10)
	dur_panel.add_child(dur_vbox)

	var dur_title := Label.new()
	dur_title.text = "How long should the match last?"
	dur_title.add_theme_font_size_override("font_size", 16)
	dur_title.add_theme_color_override("font_color", Color("#bae6fd"))
	dur_vbox.add_child(dur_title)

	var dur_row := HBoxContainer.new()
	dur_row.add_theme_constant_override("separation", 10)
	dur_vbox.add_child(dur_row)

	var presets: Array[Array] = [
		["5 min", 300],
		["10 min", 600],
		["15 min", 900],
		["Unlimited", 0],
	]
	_settings_dur_btns.clear()
	for pair in presets:
		var b := Button.new()
		b.text = str(pair[0])
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		var sec_val: int = int(pair[1])
		b.pressed.connect(func():
			_select_duration(sec_val)
			_refresh_learn_settings_ui()
		)
		dur_row.add_child(b)
		_settings_dur_btns.append([b, sec_val])

	# Navigation row
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	_step_learn_settings.add_child(nav)

	var back_btn := Button.new()
	back_btn.text = "<- Edit Questions"
	back_btn.custom_minimum_size = Vector2(180, 46)
	_style_arcade_btn(back_btn, Color("#334155"), Color("#1e293b"), Color("#475569"))
	back_btn.pressed.connect(func():
		status_label.text = ""
		_show_step("learn")
	)
	nav.add_child(back_btn)

	var next_btn := Button.new()
	next_btn.text = "Next: Name & Color"
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.custom_minimum_size = Vector2(0, 46)
	_style_arcade_btn(next_btn, Color("#f59e0b"), Color("#b45309"), Color("#fbbf24"))
	next_btn.pressed.connect(func():
		AudioManager.play_jump()
		status_label.text = ""
		_show_step("profile")
	)
	nav.add_child(next_btn)

func _refresh_learn_settings_ui() -> void:
	if _settings_summary_lbl != null:
		_settings_summary_lbl.text = "%d questions ready for %s" % [GameState.question_bank.size(), GameState.get_mode_display_name()]
	if _energy_spin != null:
		_energy_spin.value = GameState.energy_per_question
	var toggle_pairs: Array = []
	for item in _settings_dur_btns:
		toggle_pairs.append([item[0], GameState.match_duration_sec == int(item[1])])
	_refresh_toggle_buttons(toggle_pairs)

func _select_play_style(style: String) -> void:
	AudioManager.play_jump()
	GameState.play_style = GameState.PLAY_STYLE_LEARN if style == GameState.PLAY_STYLE_LEARN else GameState.PLAY_STYLE_PLAY
	status_label.text = ""
	_refresh_learn_ui()

func _select_learn_tab(tab_name: String) -> void:
	AudioManager.play_jump()
	_learn_tab = "csv" if tab_name == "csv" else "manual"
	_refresh_learn_ui()

func _refresh_learn_ui() -> void:
	var is_learn: bool = GameState.play_style == GameState.PLAY_STYLE_LEARN
	_refresh_toggle_buttons([
		[play_style_btn, not is_learn],
		[learn_style_btn, is_learn],
	])
	learn_editor.visible = is_learn
	if is_learn:
		style_desc_label.text = "Students earn Energy by answering questions correctly, then spend it to move & jump!"
	else:
		style_desc_label.text = "Pure arcade fun — move, jump, and play with unlimited energy."

	var is_manual: bool = _learn_tab == "manual"
	tab_manual_btn.button_pressed = is_manual
	tab_csv_btn.button_pressed = not is_manual
	if is_manual:
		_style_arcade_btn(tab_manual_btn, Color("#0ea5e9"), Color("#0369a1"), Color("#38bdf8"))
		_style_arcade_btn(tab_csv_btn, Color("#1e293b"), Color("#0f172a"), Color("#334155"), Color("#cbd5e1"))
	else:
		_style_arcade_btn(tab_manual_btn, Color("#1e293b"), Color("#0f172a"), Color("#334155"), Color("#cbd5e1"))
		_style_arcade_btn(tab_csv_btn, Color("#0ea5e9"), Color("#0369a1"), Color("#38bdf8"))
	manual_panel.visible = is_manual
	csv_panel.visible = not is_manual

	var count: int = GameState.question_bank.size()
	q_count_label.text = "%d / %d questions ready" % [count, QuestionBank.MAX_QUESTIONS]
	if count >= QuestionBank.MIN_QUESTIONS:
		q_count_label.add_theme_color_override("font_color", Color("#86efac"))
	else:
		q_count_label.add_theme_color_override("font_color", Color("#ffe082"))

	_rebuild_question_list()

func _rebuild_question_list() -> void:
	for child in q_list.get_children():
		child.queue_free()
	if GameState.question_bank.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No questions yet. Add manually above or import a Gimkit CSV."
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.90, 0.75))
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q_list.add_child(empty_lbl)
		return
	for i in range(GameState.question_bank.size()):
		var item: Dictionary = GameState.question_bank[i]
		var row_panel := PanelContainer.new()
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.11, 0.16, 0.28, 0.92)
		rsb.set_corner_radius_all(8)
		rsb.set_border_width_all(1)
		rsb.border_color = Color(0.42, 0.56, 0.80, 0.42)
		rsb.content_margin_left = 8
		rsb.content_margin_right = 6
		rsb.content_margin_top = 4
		rsb.content_margin_bottom = 4
		row_panel.add_theme_stylebox_override("panel", rsb)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_panel.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color("#f1f5f9"))
		lbl.text = "%d. %s  ->  %s" % [i + 1, str(item.get("q", "")), str(item.get("correct", ""))]
		row.add_child(lbl)

		var del_btn := Button.new()
		del_btn.custom_minimum_size = Vector2(28, 24)
		del_btn.text = "X"
		del_btn.add_theme_font_size_override("font_size", 11)
		_style_arcade_btn(del_btn, Color("#dc2626"), Color("#7f1d1d"), Color("#ef4444"))
		del_btn.pressed.connect(_on_delete_question.bind(i))
		row.add_child(del_btn)

		q_list.add_child(row_panel)

func _on_add_manual_question() -> void:
	if GameState.question_bank.size() >= QuestionBank.MAX_QUESTIONS:
		status_label.text = "Limit reached (%d questions max)." % QuestionBank.MAX_QUESTIONS
		return
	var q_text: String = q_input.text.strip_edges()
	var c_text: String = correct_input.text.strip_edges()
	var w_raw: Array[String] = [
		wrong1_input.text.strip_edges(),
		wrong2_input.text.strip_edges(),
		wrong3_input.text.strip_edges(),
	]
	if q_text == "" or c_text == "":
		status_label.text = "Enter both a Question and a Correct answer."
		return
	var wrong: Array[String] = []
	for w in w_raw:
		if w != "" and w != c_text and not wrong.has(w):
			wrong.append(w)
	if wrong.is_empty():
		status_label.text = "Enter at least 1 Wrong answer (different from Correct)."
		return
	var clean: Dictionary = QuestionBank.sanitize_question({
		"q": q_text,
		"correct": c_text,
		"wrong": wrong,
	})
	if clean.is_empty():
		status_label.text = "Could not add question — check fields."
		return
	AudioManager.play_star()
	GameState.question_bank.append(clean)
	q_input.text = ""
	correct_input.text = ""
	wrong1_input.text = ""
	wrong2_input.text = ""
	wrong3_input.text = ""
	q_input.grab_focus()
	status_label.text = "Added question #%d." % GameState.question_bank.size()
	_refresh_learn_ui()

func _on_delete_question(idx: int) -> void:
	if idx < 0 or idx >= GameState.question_bank.size():
		return
	AudioManager.play_jump()
	GameState.question_bank.remove_at(idx)
	status_label.text = ""
	_refresh_learn_ui()

func _on_clear_questions() -> void:
	AudioManager.play_jump()
	GameState.question_bank.clear()
	csv_warn_label.add_theme_color_override("font_color", Color("#cbd5e1"))
	csv_warn_label.text = "Supports .csv and .tsv files (1–100 questions)."
	status_label.text = "Cleared question bank."
	_refresh_learn_ui()

func _on_csv_file_loaded(filename: String, content: String) -> void:
	csv_text_edit.text = content
	_import_csv_text(content, filename)

func _on_csv_file_failed(reason: String) -> void:
	csv_warn_label.add_theme_color_override("font_color", Color("#fca5a5"))
	csv_warn_label.text = "File error: %s" % reason
	status_label.text = reason

func _import_csv_text(raw_text: String, source_label: String) -> void:
	var result: Dictionary = QuestionBank.parse_gimkit_csv(raw_text)
	var parsed_raw: Variant = result.get("questions", [])
	var errs_raw: Variant = result.get("errors", [])
	var clean_qs: Array[Dictionary] = QuestionBank.sanitize_questions(parsed_raw)
	var errs: Array[String] = []
	if typeof(errs_raw) == TYPE_ARRAY:
		for e in (errs_raw as Array):
			errs.append(str(e))
	if clean_qs.is_empty():
		csv_warn_label.add_theme_color_override("font_color", Color("#fca5a5"))
		var first_err: String = errs[0] if not errs.is_empty() else "No valid rows found."
		csv_warn_label.text = "Import failed (%s): %s" % [source_label, first_err]
		status_label.text = first_err
		return
	GameState.question_bank = clean_qs
	AudioManager.play_star()
	if errs.is_empty():
		csv_warn_label.add_theme_color_override("font_color", Color("#86efac"))
		csv_warn_label.text = "Imported %d / %d questions from %s!" % [clean_qs.size(), QuestionBank.MAX_QUESTIONS, source_label]
		status_label.text = "Imported %d questions." % clean_qs.size()
	else:
		csv_warn_label.add_theme_color_override("font_color", Color("#fde68a"))
		csv_warn_label.text = "Imported %d / %d (%d warning%s): %s" % [
			clean_qs.size(),
			QuestionBank.MAX_QUESTIONS,
			errs.size(),
			"s" if errs.size() > 1 else "",
			errs[0],
		]
		status_label.text = "Imported %d questions with warnings." % clean_qs.size()
	_refresh_learn_ui()

func _on_learn_next() -> void:
	if GameState.play_style == GameState.PLAY_STYLE_LEARN:
		var count: int = GameState.question_bank.size()
		if count < QuestionBank.MIN_QUESTIONS or count > QuestionBank.MAX_QUESTIONS:
			status_label.text = "Learn Mode needs %d–%d questions (currently %d)." % [QuestionBank.MIN_QUESTIONS, QuestionBank.MAX_QUESTIONS, count]
			return
		AudioManager.play_jump()
		status_label.text = ""
		_show_step("learn_settings")
		return
	AudioManager.play_jump()
	status_label.text = ""
	_show_step("profile")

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
		status_label.text = "Creating %s room..." % GameState.get_mode_display_name()
		var qs_payload: Array = GameState.question_bank if GameState.play_style == GameState.PLAY_STYLE_LEARN else []
		NetworkManager.create_room(
			GameState.player_name,
			GameState.color_index,
			GameState.game_mode,
			GameState.match_duration_sec,
			GameState.match_lives,
			GameState.play_style,
			qs_payload,
			GameState.energy_per_question
		)
	else:
		var code := code_input.text.strip_edges().to_upper()
		if code.length() != 5 or not code.is_valid_int():
			status_label.text = "Please enter a 5-digit room code!"
			return
		status_label.text = "Joining room %s..." % code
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
		name_lbl.text = "%s%s" % [p_name, " *" if is_h else ""]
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
