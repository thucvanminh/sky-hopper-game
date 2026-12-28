extends Node

## Shared global state across Lobby, GameWorld (Don't Look Down), DigWorld (Dig It Up), KnockbackWorld, and FarmWorld.

signal energy_changed(current: float, max_val: float)

const MODE_DONT_LOOK_DOWN: String = "dont_look_down"
const MODE_DIG_IT_UP: String = "dig_it_up"
const MODE_KNOCKBACK: String = "knockback"
const MODE_FARMCHAIN: String = "farmchain"
const PLAY_STYLE_PLAY: String = "play"
const PLAY_STYLE_LEARN: String = "learn"
const VALID_MODES: Array[String] = [
	MODE_DONT_LOOK_DOWN,
	MODE_DIG_IT_UP,
	MODE_KNOCKBACK,
	MODE_FARMCHAIN,
]
const DIG_DURATION_PRESETS: Array[int] = [300, 600, 900]
const FARM_DURATION_PRESETS: Array[int] = [300, 600, 900]
const KB_LIVES_PRESETS: Array[int] = [3, 5, 7]

const ENERGY_START_DEFAULT: float = 100.0
const ENERGY_MAX_DEFAULT: float = 100.0 # visual bar reference only (no hard cap!)
const ENERGY_PER_QUESTION_DEFAULT: float = 35.0
const ENERGY_COST_MOVE_PER_SEC: float = 6.0
const ENERGY_COST_JUMP: float = 4.0

const COLOR_KEYS: Array[String] = [
	"coral", "teal", "gold", "berry",
	"sky", "mint", "violet", "sunset",
]

const COLOR_LABELS: Array[String] = [
	"Coral", "Teal", "Gold", "Berry",
	"Sky", "Mint", "Violet", "Sunset",
]

const PALETTE: Array[Color] = [
	Color("#f55e3d"),
	Color("#24b3a8"),
	Color("#ffbe3b"),
	Color("#ec4899"),
	Color("#38bdf8"),
	Color("#34d399"),
	Color("#a78bfa"),
	Color("#fb923c"),
]

const SUMMIT_ALT: int = 2000
const PX_PER_METER: float = 10.0

var player_name: String = "Player"
var color_index: int = 0
var game_mode: String = MODE_DONT_LOOK_DOWN
var match_duration_sec: int = 300
var match_lives: int = 5
var play_style: String = PLAY_STYLE_PLAY
var question_bank: Array[Dictionary] = []
var energy_per_question: float = ENERGY_PER_QUESTION_DEFAULT
var energy: float = ENERGY_START_DEFAULT
var energy_max: float = ENERGY_MAX_DEFAULT
var is_answering_quiz: bool = false
var match_ends_at_ms: int = 0
var room_phase: String = "lobby"
var is_multiplayer: bool = false
var is_host: bool = false
var room_code: String = ""
var course_seed: int = 20261223
var local_player_id: String = "solo"
var room_players: Array = [] # Array of Dictionary: { id, name, color_index, is_host }
var best_time_sec: float = -1.0

func is_valid_mode(mode: String) -> bool:
	return VALID_MODES.has(mode)

func get_mode_display_name(mode: String = game_mode) -> String:
	match mode:
		MODE_DIG_IT_UP:
			return "Dig It Up"
		MODE_KNOCKBACK:
			return "Knockback"
		MODE_FARMCHAIN:
			return "Farmchain Co-op"
		_:
			return "Don't Look Down"

func get_game_scene_path(mode: String = game_mode) -> String:
	match mode:
		MODE_DIG_IT_UP:
			return "res://scenes/DigWorld.tscn"
		MODE_KNOCKBACK:
			return "res://scenes/KnockbackWorld.tscn"
		MODE_FARMCHAIN:
			return "res://scenes/FarmWorld.tscn"
		_:
			return "res://scenes/GameWorld.tscn"

func get_color_key(idx: int) -> String:
	return COLOR_KEYS[clampi(idx, 0, COLOR_KEYS.size() - 1)]

func get_color(idx: int) -> Color:
	return PALETTE[clampi(idx, 0, PALETTE.size() - 1)]

func get_character_texture(idx: int) -> Texture2D:
	var key := get_color_key(idx)
	return load("res://assets/sprites/blob_%s.png" % key) as Texture2D

func get_character_preview_texture(idx: int, frame_idx: int = 0) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = get_character_texture(idx)
	atlas.region = Rect2(frame_idx * 128, 0, 128, 128)
	return atlas

func is_learn_mode() -> bool:
	return is_multiplayer and play_style == PLAY_STYLE_LEARN and not question_bank.is_empty()

func reset_energy() -> void:
	energy = energy_max
	is_answering_quiz = false
	energy_changed.emit(energy, energy_max)

func has_energy(amount: float = 0.05) -> bool:
	if not is_learn_mode():
		return true
	return energy >= amount

func consume_energy(amount: float) -> bool:
	if not is_learn_mode():
		return true
	if amount <= 0.0:
		return energy > 0.0
	var next: float = maxf(0.0, energy - amount)
	var changed: bool = absf(next - energy) > 0.001
	energy = next
	if changed:
		energy_changed.emit(energy, energy_max)
	return energy > 0.0

func add_energy(amount: float) -> void:
	# Unlimited energy stacking — no upper cap!
	energy = maxf(0.0, energy + amount)
	energy_changed.emit(energy, energy_max)

func reset_to_solo() -> void:
	is_multiplayer = false
	is_host = true
	play_style = PLAY_STYLE_PLAY
	is_answering_quiz = false
	reset_energy()
	room_code = ""
	room_phase = "playing"
	match_ends_at_ms = 0
	local_player_id = "solo"
	course_seed = randi_range(100000, 9999999)
	room_players = [{
		"id": "solo",
		"name": player_name,
		"color_index": color_index,
		"is_host": true,
	}]

static func format_duration(sec: int) -> String:
	if sec <= 0:
		return "Unlimited"
	return format_time(float(sec))

static func format_time(sec: float) -> String:
	var total := maxi(0, int(sec))
	var m := total / 60
	var s := total % 60
	return "%02d:%02d" % [m, s]
