extends CharacterBody2D

## Sky Hopper 2D Player (Ghost Mode — players pass cleanly through each other).

const MOVE_SPEED := 260.0 # 80% of 325.0
const GROUND_ACCEL := 2200.0
const AIR_ACCEL := 1550.0
const GROUND_FRICTION := 1950.0
const AIR_FRICTION := 600.0
const GRAVITY := 1420.0
const MAX_FALL := 980.0
const JUMP_VEL := -615.0
const DOUBLE_JUMP_VEL := -565.0
const CLOUD_BOUNCE_VEL := -765.0
const SPRING_BOUNCE_VEL := -930.0
const WORLD_HALF_W := 464.0

const BASE_SCALE := 0.56
const FRAME_IDLE_0 := 0
const FRAME_IDLE_1 := 1
const FRAME_WALK_0 := 2
const FRAME_WALK_1 := 3
const FRAME_JUMP := 4
const FRAME_FALL := 5

var is_local: bool = true
var player_id: String = "solo"
var display_name: String = "Player"
var color_index: int = 0
var current_alt: int = 0
var collected_stars: int = 0
var facing: int = 1
var anim_frame: int = 0
var respawn_pos: Vector2 = Vector2(-42.0, -8.0)

var _coyote: float = 0.0
var _jump_buf: float = 0.0
var _jumps_left: int = 2
var _squash := Vector2.ONE
var _anim_time: float = 0.0
var _send_timer: float = 0.0
var _remote_target := Vector2.ZERO
var _remote_vel := Vector2.ZERO
var _remote_prev_pos := Vector2.ZERO
var _remote_last_packet_ms: int = 0
var _remote_has_packet: bool = false
var _remote_squash := Vector2.ONE
var _remote_frame: int = 0

@onready var sprite: Sprite2D = $Sprite2D
@onready var name_label: Label = $NameLabel
@onready var cam: Camera2D = $Camera2D

func _ready() -> void:
	# Ghost mode: never collide with other players! Only collide with layer 1 (platforms).
	collision_layer = 0
	collision_mask = 1
	cam.enabled = is_local
	apply_appearance(display_name, color_index)
	_remote_target = global_position

func apply_appearance(p_name: String, c_idx: int) -> void:
	display_name = p_name
	color_index = c_idx
	if sprite:
		sprite.texture = GameState.get_character_texture(c_idx)
		sprite.hframes = 6
		sprite.frame = anim_frame
	if name_label:
		name_label.text = p_name
		name_label.modulate = GameState.get_color(c_idx).lightened(0.32)

func queue_jump() -> void:
	_jump_buf = 0.13

func bounce_cloud() -> void:
	velocity.y = CLOUD_BOUNCE_VEL
	_jumps_left = 1
	_squash = Vector2(0.76, 1.30)
	AudioManager.play_cloud()

func bounce_spring() -> void:
	velocity.y = SPRING_BOUNCE_VEL
	_jumps_left = 2
	_squash = Vector2(0.72, 1.36)
	AudioManager.play_spring()

func warp_to_checkpoint() -> void:
	global_position = respawn_pos + Vector2(0.0, -14.0)
	velocity = Vector2.ZERO
	_jumps_left = 2
	_squash = Vector2(1.18, 0.84)

func apply_remote_state(data: Dictionary) -> void:
	var new_pos := Vector2(float(data.get("x", global_position.x)), float(data.get("y", global_position.y)))
	var now_ms := Time.get_ticks_msec()
	if not _remote_has_packet or new_pos.distance_to(_remote_target) > 260.0:
		_remote_has_packet = true
		global_position = new_pos
		_remote_prev_pos = new_pos
		_remote_vel = Vector2.ZERO
	else:
		var dt_s := float(now_ms - _remote_last_packet_ms) / 1000.0
		if dt_s >= 0.015 and dt_s <= 0.35:
			var raw_vel := (new_pos - _remote_prev_pos) / dt_s
			_remote_vel = _remote_vel.lerp(raw_vel.limit_length(700.0), 0.45)
		_remote_prev_pos = new_pos
	_remote_last_packet_ms = now_ms
	_remote_target = new_pos
	facing = 1 if int(data.get("facing", 1)) >= 0 else -1
	current_alt = int(data.get("alt", current_alt))
	collected_stars = int(data.get("stars", collected_stars))
	_remote_squash = Vector2(float(data.get("sq_x", 1.0)), float(data.get("sq_y", 1.0)))
	_remote_frame = clampi(int(data.get("frame", 0)), 0, 5)

func _process(delta: float) -> void:
	if is_local or not _remote_has_packet:
		return
	# Dead-reckoning + frame-rate independent exponential smoothing for silky 60-144 FPS motion
	var age := clampf(float(Time.get_ticks_msec() - _remote_last_packet_ms) / 1000.0, 0.0, 0.11)
	var predicted := _remote_target + _remote_vel * age
	var alpha := 1.0 - exp(-18.0 * delta)
	global_position = global_position.lerp(predicted, alpha)
	_squash = _squash.lerp(_remote_squash, alpha)
	sprite.flip_h = facing < 0
	sprite.frame = _remote_frame
	sprite.scale = Vector2(BASE_SCALE * _squash.x, BASE_SCALE * _squash.y)

func _physics_process(delta: float) -> void:
	if not is_local:
		return

	var learn_mode: bool = GameState.is_learn_mode()
	var frozen_for_quiz: bool = learn_mode and GameState.is_answering_quiz
	var out_of_energy: bool = learn_mode and not GameState.has_energy()

	var input_dir: float = 0.0
	if not frozen_for_quiz and not out_of_energy:
		input_dir = Input.get_axis("move_left", "move_right")
		if learn_mode and absf(input_dir) > 0.1:
			GameState.consume_energy(GameState.ENERGY_COST_MOVE_PER_SEC * delta)

	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	if input_dir != 0.0:
		velocity.x = clampf(velocity.x + input_dir * accel * delta, -MOVE_SPEED, MOVE_SPEED)
		facing = 1 if input_dir > 0.0 else -1
	else:
		var fric := GROUND_FRICTION if is_on_floor() else AIR_FRICTION
		velocity.x = move_toward(velocity.x, 0.0, fric * delta)

	if is_on_floor():
		_coyote = 0.11
		_jumps_left = 2
	else:
		_coyote = maxf(0.0, _coyote - delta)

	if frozen_for_quiz or out_of_energy:
		_jump_buf = 0.0
	elif Input.is_action_just_pressed("jump"):
		_jump_buf = 0.13
	elif _jump_buf > 0.0:
		_jump_buf = maxf(0.0, _jump_buf - delta)

	if _jump_buf > 0.0:
		var can_pay_jump: bool = (not learn_mode) or GameState.has_energy(GameState.ENERGY_COST_JUMP)
		if not can_pay_jump:
			_jump_buf = 0.0
		elif _coyote > 0.0:
			if learn_mode:
				GameState.consume_energy(GameState.ENERGY_COST_JUMP)
			velocity.y = JUMP_VEL
			_coyote = 0.0
			_jumps_left = 1
			_jump_buf = 0.0
			_squash = Vector2(0.82, 1.24)
			AudioManager.play_jump()
		elif _jumps_left > 0:
			if learn_mode:
				GameState.consume_energy(GameState.ENERGY_COST_JUMP)
			velocity.y = DOUBLE_JUMP_VEL
			_jumps_left -= 1
			_jump_buf = 0.0
			_squash = Vector2(0.78, 1.28)
			AudioManager.play_double_jump()

	var was_grounded := is_on_floor()
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	move_and_slide()

	if is_on_floor() and not was_grounded:
		_squash = Vector2(1.24, 0.78)
		# Check if landed on a bouncy cloud platform
		for i in range(get_slide_collision_count()):
			var col := get_slide_collision(i)
			var collider := col.get_collider()
			if collider != null and collider.is_in_group("bounce_cloud") and col.get_normal().y < -0.5:
				bounce_cloud()
				break

	# Clamp horizontal world bounds
	global_position.x = clampf(global_position.x, -WORLD_HALF_W, WORLD_HALF_W)

	# Safety catch if player drops below starting island
	if global_position.y > 380.0:
		warp_to_checkpoint()

	current_alt = maxi(0, int(round(-global_position.y / GameState.PX_PER_METER)))

	_anim_time += delta
	if not is_on_floor():
		anim_frame = FRAME_JUMP if velocity.y < 0.0 else FRAME_FALL
	elif absf(velocity.x) > 18.0:
		anim_frame = FRAME_WALK_0 if int(_anim_time * 9.0) % 2 == 0 else FRAME_WALK_1
	else:
		anim_frame = FRAME_IDLE_0 if int(_anim_time * 2.4) % 2 == 0 else FRAME_IDLE_1

	_squash = _squash.lerp(Vector2.ONE, clampf(delta * 12.0, 0.0, 1.0))
	sprite.flip_h = facing < 0
	sprite.frame = anim_frame
	sprite.scale = Vector2(BASE_SCALE * _squash.x, BASE_SCALE * _squash.y)

	_send_timer += delta
	if GameState.is_multiplayer and _send_timer >= 0.04:
		_send_timer = 0.0
		NetworkManager.send_state(global_position.x, global_position.y, facing, current_alt, collected_stars, _squash.x, _squash.y, anim_frame)
