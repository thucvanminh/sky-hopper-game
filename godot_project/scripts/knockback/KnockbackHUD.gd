class_name KnockbackHUD
extends CanvasLayer

## Cozy pixel-styled HUD for Knockback mode:
## - Top-Left: Hearts, Fragility %, Kills, Coins
## - Top-Right: Live Scoreboard + Lobby button
## - Bottom-Center: Ammo bar / Reload indicator + 4 Upgrade buttons (hotkeys 1-4)
## - Center: Transient KO/Respawn banner + Spectator badge
## - Overlay: End-of-match Leaderboard with Play Again & Back to Lobby

signal upgrade_clicked(branch: String)
signal lobby_clicked()
signal play_again_clicked()

const HEART_FULL: Texture2D = preload("res://assets/sprites/kb_heart_full.png")
const HEART_EMPTY: Texture2D = preload("res://assets/sprites/kb_heart_empty.png")

@onready var name_label: Label = $Root/TopLeft/VBox/HeaderRow/NameLabel
@onready var hearts_row: HBoxContainer = $Root/TopLeft/VBox/HeartsRow
@onready var frag_value: Label = $Root/TopLeft/VBox/StatsRow/FragValue
@onready var kills_value: Label = $Root/TopLeft/VBox/StatsRow/KillsValue
@onready var coins_value: Label = $Root/TopLeft/VBox/StatsRow/CoinsValue
@onready var board_list: VBoxContainer = $Root/TopRight/VBox/BoardList
@onready var lobby_btn: Button = $Root/TopRight/VBox/HeaderRow/LobbyBtn
@onready var ammo_label: Label = $Root/BottomCenter/VBox/AmmoRow/AmmoLabel
@onready var reload_bar: ProgressBar = $Root/BottomCenter/VBox/AmmoRow/ReloadBar
@onready var upgrades_row: HBoxContainer = $Root/BottomCenter/VBox/UpgradesRow
@onready var banner_label: Label = $Root/CenterBanner
@onready var spectator_badge: Label = $Root/SpectatorBadge
@onready var end_overlay: PanelContainer = $Root/EndOverlay
@onready var end_title: Label = $Root/EndOverlay/VBox/EndTitle
@onready var end_list: VBoxContainer = $Root/EndOverlay/VBox/EndList
@onready var play_again_btn: Button = $Root/EndOverlay/VBox/ButtonsRow/PlayAgainBtn
@onready var end_lobby_btn: Button = $Root/EndOverlay/VBox/ButtonsRow/EndLobbyBtn

var _heart_nodes: Array[TextureRect] = []
var _upgrade_buttons: Dictionary = {}
var _banner_timer: float = 0.0

func _ready() -> void:
	end_overlay.visible = false
	banner_label.visible = false
	spectator_badge.visible = false
	reload_bar.visible = false

	lobby_btn.pressed.connect(func() -> void: lobby_clicked.emit())
	end_lobby_btn.pressed.connect(func() -> void: lobby_clicked.emit())
	play_again_btn.pressed.connect(func() -> void: play_again_clicked.emit())

	_build_upgrade_buttons()

func _build_upgrade_buttons() -> void:
	for child in upgrades_row.get_children():
		child.queue_free()
	_upgrade_buttons.clear()

	for i in range(KnockbackConfig.BRANCH_ORDER.size()):
		var branch: String = KnockbackConfig.BRANCH_ORDER[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(142.0, 52.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(func() -> void: upgrade_clicked.emit(branch))
		upgrades_row.add_child(btn)
		_upgrade_buttons[branch] = btn

func _ensure_hearts(max_lives: int) -> void:
	if _heart_nodes.size() == max_lives:
		return
	for child in hearts_row.get_children():
		child.queue_free()
	_heart_nodes.clear()
	for _i in range(max_lives):
		var tr := TextureRect.new()
		tr.texture = HEART_FULL
		tr.custom_minimum_size = Vector2(24.0, 24.0)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hearts_row.add_child(tr)
		_heart_nodes.append(tr)

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			banner_label.visible = false

func update_local_player(p: KnockbackPlayer) -> void:
	if p == null:
		return
	name_label.text = p.display_name
	name_label.modulate = GameState.get_color(p.color_index).lerp(Color.WHITE, 0.45)

	_ensure_hearts(p.max_lives)
	for i in range(_heart_nodes.size()):
		_heart_nodes[i].texture = HEART_FULL if i < p.lives else HEART_EMPTY

	frag_value.text = "%d%%" % int(round(p.fragility))
	frag_value.modulate = KnockbackConfig.get_fragility_color(p.fragility)
	kills_value.text = str(p.kills)
	coins_value.text = "%dc" % p.coins

	var max_ammo: int = p.get_max_ammo()
	if p.reloading:
		ammo_label.text = "RELOADING..."
		ammo_label.modulate = Color("#fde047")
		reload_bar.visible = true
		var ratio: float = 1.0 - clampf(p.reload_timer / maxf(0.01, p.reload_duration), 0.0, 1.0)
		reload_bar.value = ratio * 100.0
	else:
		ammo_label.text = "AMMO %d / %d" % [p.ammo, max_ammo]
		ammo_label.modulate = Color("#f8fafc") if p.ammo > 2 else Color("#fb923c")
		reload_bar.visible = false

	spectator_badge.visible = p.eliminated and not end_overlay.visible

	for i in range(KnockbackConfig.BRANCH_ORDER.size()):
		var branch: String = KnockbackConfig.BRANCH_ORDER[i]
		var btn: Button = _upgrade_buttons.get(branch) as Button
		if btn == null:
			continue
		var lv: int = p.get_upgrade_level(branch)
		var cost: int = KnockbackConfig.get_upgrade_cost(branch, lv)
		var label: String = KnockbackConfig.get_branch_label(branch)
		if cost < 0:
			btn.text = "[%d] %s\nMAX (Lv%d)" % [i + 1, label, lv]
			btn.disabled = true
			btn.modulate = Color(0.75, 0.95, 0.78)
		else:
			btn.text = "[%d] %s Lv%d\n%dc" % [i + 1, label, lv, cost]
			var can_afford: bool = (p.coins >= cost) and not p.eliminated
			btn.disabled = not can_afford
			btn.modulate = Color("#fef08a") if can_afford else Color(0.85, 0.85, 0.92, 0.72)

func update_scoreboard(players: Array) -> void:
	for child in board_list.get_children():
		child.queue_free()

	var sorted: Array = players.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la: int = int(a.get("lives", 0))
		var lb: int = int(b.get("lives", 0))
		if la != lb:
			return la > lb
		var ka: int = int(a.get("kills", 0))
		var kb: int = int(b.get("kills", 0))
		if ka != kb:
			return ka > kb
		return float(a.get("fragility", 0.0)) < float(b.get("fragility", 0.0))
	)

	for entry in sorted:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(10.0, 10.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = GameState.get_color(int(entry.get("color_index", 0)))
		row.add_child(dot)

		var nm := Label.new()
		nm.text = str(entry.get("name", "Player")).left(10)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 13)
		var lv: int = int(entry.get("lives", 0))
		if lv <= 0:
			nm.modulate = Color(0.65, 0.65, 0.72)
		row.add_child(nm)

		var info := Label.new()
		var kills: int = int(entry.get("kills", 0))
		var frag: int = int(round(float(entry.get("fragility", 0.0))))
		if lv <= 0:
			info.text = "OUT  %dKO" % kills
			info.modulate = Color("#f87171")
		else:
			info.text = "HP%d  %d%%  %dKO" % [lv, frag, kills]
			info.modulate = KnockbackConfig.get_fragility_color(float(frag))
		info.add_theme_font_size_override("font_size", 12)
		row.add_child(info)

		board_list.add_child(row)

func show_banner(text: String, color: Color = Color("#fef08a"), duration: float = 2.0) -> void:
	banner_label.text = text
	banner_label.modulate = color
	banner_label.visible = true
	_banner_timer = duration

func show_end_screen(title: String, leaderboard: Array, allow_play_again: bool) -> void:
	end_title.text = title
	spectator_badge.visible = false
	play_again_btn.visible = allow_play_again

	for child in end_list.get_children():
		child.queue_free()

	for i in range(leaderboard.size()):
		var entry: Dictionary = leaderboard[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)

		var rank := Label.new()
		rank.text = "#%d" % (i + 1)
		rank.custom_minimum_size = Vector2(36.0, 0.0)
		rank.add_theme_font_size_override("font_size", 16)
		rank.modulate = Color("#fde047") if i == 0 else Color("#e2e8f0")
		row.add_child(rank)

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(12.0, 12.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = GameState.get_color(int(entry.get("color_index", 0)))
		row.add_child(dot)

		var nm := Label.new()
		nm.text = str(entry.get("name", "Player"))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 16)
		row.add_child(nm)

		var stats := Label.new()
		var lv: int = int(entry.get("lives", 0))
		var kills: int = int(entry.get("kills", 0))
		var coins: int = int(entry.get("coins", 0))
		stats.text = "HP%d   %d KO   %dc" % [lv, kills, coins]
		stats.add_theme_font_size_override("font_size", 15)
		stats.modulate = Color("#cbd5e1")
		row.add_child(stats)

		end_list.add_child(row)

	end_overlay.visible = true
