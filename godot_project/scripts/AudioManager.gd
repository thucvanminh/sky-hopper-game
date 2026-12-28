extends Node

## Tiny zero-asset procedural SFX generator (works smoothly in Godot 4.3 HTML5).

var muted: bool = false
var _player: AudioStreamPlayer
var _gen: AudioStreamGenerator
var _pb: AudioStreamGeneratorPlayback

func _ready() -> void:
	_gen = AudioStreamGenerator.new()
	_gen.mix_rate = 22050.0
	_gen.buffer_length = 0.25
	_player = AudioStreamPlayer.new()
	_player.stream = _gen
	_player.volume_db = -8.0
	add_child(_player)

func toggle_mute() -> bool:
	muted = not muted
	return muted

func _beep(freq_start: float, freq_end: float, dur: float, amp: float = 0.22) -> void:
	if muted:
		return
	if not _player.playing:
		_player.play()
	_pb = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _pb == null:
		return
	var rate := _gen.mix_rate
	var total := mini(int(rate * dur), _pb.get_frames_available())
	var phase := 0.0
	for i in range(total):
		var t := float(i) / maxf(1.0, float(total))
		var freq := lerpf(freq_start, freq_end, t)
		phase += freq / rate
		var env := (1.0 - t) * (1.0 - t)
		var sample := sin(phase * TAU) * amp * env
		_pb.push_frame(Vector2(sample, sample))

func play_jump() -> void: _beep(280.0, 560.0, 0.11, 0.20)
func play_double_jump() -> void: _beep(410.0, 790.0, 0.12, 0.20)
func play_spring() -> void: _beep(210.0, 920.0, 0.20, 0.26)
func play_cloud() -> void: _beep(320.0, 590.0, 0.14, 0.20)
func play_star() -> void: _beep(660.0, 1240.0, 0.16, 0.22)
func play_checkpoint() -> void: _beep(523.0, 1046.0, 0.22, 0.24)

func play_dig_hit(tier: int = 0) -> void:
	var base: float = 165.0 + float(clampi(tier, 0, 7)) * 28.0
	_beep(base * 1.25, base * 0.72, 0.065, 0.18)

func play_dig_break(tier: int = 0) -> void:
	var base: float = 240.0 + float(clampi(tier, 0, 7)) * 42.0
	_beep(base * 0.85, base * 1.65, 0.13, 0.22)

func play_fortune() -> void:
	_beep(740.0, 1480.0, 0.18, 0.24)

func play_sell() -> void:
	_beep(580.0, 1160.0, 0.14, 0.20)

func play_upgrade() -> void:
	_beep(440.0, 880.0, 0.20, 0.24)

func play_teleport() -> void:
	_beep(300.0, 1080.0, 0.26, 0.22)

func play_drop() -> void:
	_beep(280.0, 140.0, 0.09, 0.16)

# Knockback SFX
func play_kb_shoot() -> void:
	_beep(760.0, 320.0, 0.07, 0.18)

func play_kb_hit(fragility: float = 0.0) -> void:
	var boost: float = clampf(fragility / 250.0, 0.0, 1.0)
	_beep(190.0 + boost * 140.0, 90.0 + boost * 40.0, 0.09 + boost * 0.05, 0.22 + boost * 0.06)

func play_kb_ko() -> void:
	_beep(420.0, 110.0, 0.28, 0.28)

func play_kb_respawn() -> void:
	_beep(340.0, 680.0, 0.18, 0.20)

# Farmchain SFX
func play_farm_plant() -> void:
	_beep(260.0, 420.0, 0.09, 0.18)

func play_farm_water() -> void:
	_beep(520.0, 360.0, 0.12, 0.16)

func play_farm_harvest() -> void:
	_beep(560.0, 980.0, 0.12, 0.22)

func play_farm_research() -> void:
	_beep(480.0, 1280.0, 0.24, 0.24)
