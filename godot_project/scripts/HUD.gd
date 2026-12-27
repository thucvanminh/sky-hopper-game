extends CanvasLayer

signal checkpoint_pressed()
signal restart_pressed()
signal leave_pressed()

@onready var alt_label: Label = $TopBar/Row/AltBox/Val
@onready var biome_label: Label = $TopBar/Row/BiomeBox/Val
@onready var stars_label: Label = $TopBar/Row/StarsBox/Val
@onready var time_label: Label = $TopBar/Row/TimeBox/Val
@onready var toast_label: Label = $Toast
@onready var progress_bar: Control = $ProgressTrack
@onready var win_panel: PanelContainer = $WinOverlay
@onready var win_list: Label = $WinOverlay/VBox/WinList

var _toast_timer: float = 0.0
var _pins: Dictionary = {} # player_id -> ColorRect

func _ready() -> void:
	toast_label.visible = false
	win_panel.visible = false
	$WinOverlay/VBox/Btns/PlayAgainBtn.pressed.connect(func():
		win_panel.visible = false
		restart_pressed.emit()
	)
	$WinOverlay/VBox/Btns/LobbyBtn.pressed.connect(func(): leave_pressed.emit())

func show_toast(msg: String) -> void:
	toast_label.text = msg
	toast_label.visible = true
	_toast_timer = 2.6

func update_stats(alt: int, biome: String, stars: int, total_stars: int, elapsed: float) -> void:
	alt_label.text = "%dm" % alt
	biome_label.text = biome
	stars_label.text = "%d/%d" % [stars, total_stars]
	time_label.text = GameState.format_time(elapsed)

func update_standings(entries: Array) -> void:
	# entries: Array of { id, name, alt, color_index }
	entries.sort_custom(func(a, b): return int(a["alt"]) > int(b["alt"]))
	var track_h := progress_bar.size.y
	var seen := {}
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		var pid := str(e["id"])
		seen[pid] = true
		var alt := int(e["alt"])
		if not _pins.has(pid):
			var pin := ColorRect.new()
			pin.size = Vector2(14, 14)
			pin.color = GameState.get_color(int(e["color_index"]))
			progress_bar.add_child(pin)
			_pins[pid] = pin
		var pnode: ColorRect = _pins[pid]
		pnode.color = GameState.get_color(int(e["color_index"]))
		var frac := clampf(float(alt) / float(GameState.SUMMIT_ALT), 0.0, 1.0)
		pnode.position = Vector2(-1.0, (1.0 - frac) * maxf(10.0, track_h - 14.0))

	for pid in _pins.keys():
		if not seen.has(pid):
			_pins[pid].queue_free()
			_pins.erase(pid)

func show_victory(finish_rows: Array) -> void:
	var lines: Array[String] = []
	for i in range(finish_rows.size()):
		var r: Dictionary = finish_rows[i]
		lines.append("#%d %s — %s (%d stars)" % [
			i + 1,
			str(r.get("name", "Player")),
			GameState.format_time(float(r.get("time_sec", 0.0))),
			int(r.get("stars", 0)),
		])
	win_list.text = "\n".join(lines)
	win_panel.visible = true

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.visible = false
