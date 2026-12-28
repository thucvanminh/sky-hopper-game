class_name QuizOverlay
extends CanvasLayer

## Shared Learn-Mode Energy bar + nearly-fullscreen A/B/C/D Quiz overlay for all 4 game modes.
## Automatically stays hidden when GameState.is_learn_mode() is false (Offline / Play mode).

signal quiz_opened()
signal quiz_closed()
signal answered_correct(energy_gained: float)
signal answered_wrong()

const CHOICE_LETTERS: Array[String] = ["A", "B", "C", "D"]

var is_open: bool = false

var _hud_box: HBoxContainer
var _energy_bar: ProgressBar
var _energy_label: Label
var _answer_btn: Button

var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _tag_label: Label
var _q_label: Label
var _feedback_label: Label
var _option_buttons: Array[Button] = []
var _current_options: Array[String] = []
var _current_correct: String = ""
var _last_q_idx: int = -1
var _locked: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	layer = 40
	_rng.randomize()
	_build_ui()
	GameState.reset_energy()
	GameState.energy_changed.connect(_on_energy_changed)
	var active: bool = GameState.is_learn_mode()
	_hud_box.visible = active
	_modal_backdrop.visible = false
	if active:
		_on_energy_changed(GameState.energy, GameState.energy_max)

func _exit_tree() -> void:
	if GameState.energy_changed.is_connected(_on_energy_changed):
		GameState.energy_changed.disconnect(_on_energy_changed)

func _build_ui() -> void:
	# Compact bottom-center Energy HUD bar + [Q] Answer button
	_hud_box = HBoxContainer.new()
	_hud_box.anchor_left = 0.5
	_hud_box.anchor_right = 0.5
	_hud_box.anchor_top = 1.0
	_hud_box.anchor_bottom = 1.0
	_hud_box.offset_left = -225.0
	_hud_box.offset_right = 225.0
	_hud_box.offset_top = -54.0
	_hud_box.offset_bottom = -12.0
	_hud_box.add_theme_constant_override("separation", 10)
	add_child(_hud_box)

	var bar_wrap := PanelContainer.new()
	bar_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wrap_sb := StyleBoxFlat.new()
	wrap_sb.bg_color = Color(0.08, 0.11, 0.19, 0.92)
	wrap_sb.border_color = Color("#fde047")
	wrap_sb.set_border_width_all(2)
	wrap_sb.set_corner_radius_all(10)
	wrap_sb.content_margin_left = 10
	wrap_sb.content_margin_right = 10
	wrap_sb.content_margin_top = 5
	wrap_sb.content_margin_bottom = 5
	bar_wrap.add_theme_stylebox_override("panel", wrap_sb)
	_hud_box.add_child(bar_wrap)

	var bar_hbox := HBoxContainer.new()
	bar_hbox.add_theme_constant_override("separation", 10)
	bar_wrap.add_child(bar_hbox)

	_energy_label = Label.new()
	_energy_label.text = "EN 100"
	_energy_label.custom_minimum_size = Vector2(88, 0)
	_energy_label.add_theme_font_size_override("font_size", 15)
	_energy_label.add_theme_color_override("font_color", Color("#fef08a"))
	bar_hbox.add_child(_energy_label)

	_energy_bar = ProgressBar.new()
	_energy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_energy_bar.custom_minimum_size = Vector2(130, 16)
	_energy_bar.min_value = 0.0
	_energy_bar.max_value = GameState.energy_max
	_energy_bar.value = GameState.energy
	_energy_bar.show_percentage = false
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color("#1e293b")
	bg_sb.set_corner_radius_all(6)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("#facc15")
	fill_sb.set_corner_radius_all(6)
	_energy_bar.add_theme_stylebox_override("background", bg_sb)
	_energy_bar.add_theme_stylebox_override("fill", fill_sb)
	bar_hbox.add_child(_energy_bar)

	_answer_btn = Button.new()
	_answer_btn.text = "[Q] +Energy"
	_answer_btn.custom_minimum_size = Vector2(132, 38)
	_answer_btn.add_theme_font_size_override("font_size", 14)
	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = Color("#0ea5e9")
	btn_sb.border_color = Color("#0369a1")
	btn_sb.border_width_left = 2
	btn_sb.border_width_right = 2
	btn_sb.border_width_top = 2
	btn_sb.border_width_bottom = 4
	btn_sb.set_corner_radius_all(10)
	_answer_btn.add_theme_stylebox_override("normal", btn_sb)
	var btn_hov := btn_sb.duplicate() as StyleBoxFlat
	btn_hov.bg_color = Color("#38bdf8")
	_answer_btn.add_theme_stylebox_override("hover", btn_hov)
	_answer_btn.add_theme_color_override("font_color", Color.WHITE)
	_answer_btn.pressed.connect(open_quiz)
	_hud_box.add_child(_answer_btn)

	# Nearly-Fullscreen Quiz Modal (spacious Gimkit-style layout)
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.03, 0.05, 0.12, 0.86)
	add_child(_modal_backdrop)

	_modal_panel = PanelContainer.new()
	_modal_panel.anchor_left = 0.0
	_modal_panel.anchor_right = 1.0
	_modal_panel.anchor_top = 0.0
	_modal_panel.anchor_bottom = 1.0
	_modal_panel.offset_left = 34.0
	_modal_panel.offset_right = -34.0
	_modal_panel.offset_top = 28.0
	_modal_panel.offset_bottom = -28.0
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.09, 0.13, 0.24, 0.98)
	p_sb.border_color = Color("#fde047")
	p_sb.set_border_width_all(4)
	p_sb.set_corner_radius_all(20)
	p_sb.content_margin_left = 38
	p_sb.content_margin_right = 38
	p_sb.content_margin_top = 28
	p_sb.content_margin_bottom = 28
	_modal_panel.add_theme_stylebox_override("panel", p_sb)
	_modal_backdrop.add_child(_modal_panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 20)
	_modal_panel.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)

	_tag_label = Label.new()
	_tag_label.text = "LEARN QUESTION (+%d Energy)" % int(round(GameState.energy_per_question))
	_tag_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tag_label.add_theme_font_size_override("font_size", 20)
	_tag_label.add_theme_color_override("font_color", Color("#fde047"))
	head.add_child(_tag_label)

	var close_btn := Button.new()
	close_btn.text = "X  [Esc]"
	close_btn.custom_minimum_size = Vector2(106, 40)
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.pressed.connect(close_quiz)
	head.add_child(close_btn)

	# Large Question Display Area
	var q_box := PanelContainer.new()
	q_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	q_box.size_flags_stretch_ratio = 1.05
	var q_sb := StyleBoxFlat.new()
	q_sb.bg_color = Color(0.12, 0.17, 0.30, 0.92)
	q_sb.border_color = Color(0.45, 0.62, 0.92, 0.45)
	q_sb.set_border_width_all(2)
	q_sb.set_corner_radius_all(16)
	q_sb.content_margin_left = 32
	q_sb.content_margin_right = 32
	q_sb.content_margin_top = 24
	q_sb.content_margin_bottom = 24
	q_box.add_theme_stylebox_override("panel", q_sb)
	vbox.add_child(q_box)

	_q_label = Label.new()
	_q_label.text = "Question?"
	_q_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_q_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_q_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_q_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_q_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_q_label.add_theme_font_size_override("font_size", 32)
	_q_label.add_theme_color_override("font_color", Color.WHITE)
	q_box.add_child(_q_label)

	# Giant 2x2 A / B / C / D Answer Grid
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_stretch_ratio = 1.15
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	vbox.add_child(grid)

	for i in range(4):
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(260, 110)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 24)
		var idx: int = i
		b.pressed.connect(func(): _choose_option(idx))
		grid.add_child(b)
		_option_buttons.append(b)

	_feedback_label = Label.new()
	_feedback_label.text = ""
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.add_theme_font_size_override("font_size", 20)
	vbox.add_child(_feedback_label)

func _on_energy_changed(cur: float, max_val: float) -> void:
	if not _hud_box.visible:
		return
	_energy_bar.max_value = max_val
	_energy_bar.value = clampf(cur, 0.0, max_val)
	# No upper limit displayed! Stack as high as you want!
	_energy_label.text = "EN %d" % int(floorf(cur + 0.01))
	var fill_sb := _energy_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill_sb:
		if cur <= 0.1:
			fill_sb.bg_color = Color("#ef4444")
		elif cur > max_val:
			fill_sb.bg_color = Color("#34d399") # Bonus stacked energy glow!
		elif cur < max_val * 0.30:
			fill_sb.bg_color = Color("#fb923c")
		else:
			fill_sb.bg_color = Color("#facc15")
	_answer_btn.text = "OUT! [Q]" if cur <= 0.1 else "[Q] +Energy"

func _unhandled_input(event: InputEvent) -> void:
	if not GameState.is_learn_mode():
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_Q and not is_open:
			open_quiz()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_ESCAPE and is_open:
			close_quiz()
			get_viewport().set_input_as_handled()
		elif is_open and not _locked:
			var opt_idx: int = -1
			if k.keycode == KEY_A or k.keycode == KEY_1: opt_idx = 0
			elif k.keycode == KEY_B or k.keycode == KEY_2: opt_idx = 1
			elif k.keycode == KEY_C or k.keycode == KEY_3: opt_idx = 2
			elif k.keycode == KEY_D or k.keycode == KEY_4: opt_idx = 3
			if opt_idx >= 0 and opt_idx < _current_options.size():
				_choose_option(opt_idx)
				get_viewport().set_input_as_handled()

func open_quiz() -> void:
	if not GameState.is_learn_mode():
		return
	if GameState.question_bank.is_empty():
		return
	is_open = true
	_locked = false
	_modal_backdrop.visible = true
	GameState.is_answering_quiz = true
	_tag_label.text = "LEARN QUESTION (+%d Energy)" % int(round(GameState.energy_per_question))
	_load_random_question()
	quiz_opened.emit()

func close_quiz() -> void:
	if not is_open:
		return
	is_open = false
	_locked = false
	_modal_backdrop.visible = false
	GameState.is_answering_quiz = false
	quiz_closed.emit()

func _load_random_question() -> void:
	var bank: Array[Dictionary] = GameState.question_bank
	if bank.is_empty():
		close_quiz()
		return
	var idx: int = _rng.randi_range(0, bank.size() - 1)
	if bank.size() > 1 and idx == _last_q_idx:
		idx = (idx + 1) % bank.size()
	_last_q_idx = idx

	var item: Dictionary = bank[idx]
	_q_label.text = str(item.get("q", ""))
	_current_correct = str(item.get("correct", ""))
	_current_options = [_current_correct]
	for w in (item.get("wrong", []) as Array):
		_current_options.append(str(w))
	_current_options.shuffle()

	_feedback_label.text = "Pick an answer: A, B, C, or D"
	_feedback_label.add_theme_color_override("font_color", Color("#cbd5e1"))

	var opt_colors: Array[Color] = [
		Color("#2563eb"),
		Color("#7c3aed"),
		Color("#0f766e"),
		Color("#b45309"),
	]
	for i in range(_option_buttons.size()):
		var b: Button = _option_buttons[i]
		if i < _current_options.size():
			b.visible = true
			b.disabled = false
			b.text = "%s.  %s" % [CHOICE_LETTERS[i], _current_options[i]]
			var sb := StyleBoxFlat.new()
			sb.bg_color = opt_colors[i % opt_colors.size()]
			sb.border_color = opt_colors[i % opt_colors.size()].darkened(0.35)
			sb.border_width_left = 3
			sb.border_width_right = 3
			sb.border_width_top = 3
			sb.border_width_bottom = 6
			sb.set_corner_radius_all(16)
			b.add_theme_stylebox_override("normal", sb)
			var hov := sb.duplicate() as StyleBoxFlat
			hov.bg_color = sb.bg_color.lightened(0.14)
			b.add_theme_stylebox_override("hover", hov)
			b.add_theme_color_override("font_color", Color.WHITE)
		else:
			b.visible = false

func _choose_option(idx: int) -> void:
	if _locked or idx < 0 or idx >= _current_options.size():
		return
	_locked = true
	var picked: String = _current_options[idx]
	var is_right: bool = (picked == _current_correct)
	for b in _option_buttons:
		b.disabled = true

	var picked_btn: Button = _option_buttons[idx]
	var res_sb := StyleBoxFlat.new()
	res_sb.set_corner_radius_all(16)
	res_sb.set_border_width_all(4)

	var reward: float = GameState.energy_per_question
	if is_right:
		res_sb.bg_color = Color("#16a34a")
		res_sb.border_color = Color("#bbf7d0")
		picked_btn.add_theme_stylebox_override("disabled", res_sb)
		GameState.add_energy(reward)
		AudioManager.play_star()
		_feedback_label.text = "Correct! +%d Energy (Total: %d EN)" % [int(round(reward)), int(floorf(GameState.energy + 0.01))]
		_feedback_label.add_theme_color_override("font_color", Color("#86efac"))
		answered_correct.emit(reward)
	else:
		res_sb.bg_color = Color("#dc2626")
		res_sb.border_color = Color("#fecaca")
		picked_btn.add_theme_stylebox_override("disabled", res_sb)
		AudioManager.play_drop()
		_feedback_label.text = "Wrong! Correct answer: %s" % _current_correct
		_feedback_label.add_theme_color_override("font_color", Color("#fca5a5"))
		answered_wrong.emit()

	await get_tree().create_timer(0.85 if is_right else 1.25).timeout
	if is_open:
		_locked = false
		_load_random_question()
