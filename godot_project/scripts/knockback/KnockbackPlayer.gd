class_name KnockbackPlayer
extends CharacterBody2D

## Player / Bot / Remote Ghost controller for Knockback mode.
## Ghost Mode: collision_layer = 0 so bodies never block each other; only projectiles knock players!

signal shot_fired(shooter: KnockbackPlayer, origin: Vector2, dir: Vector2, frag_delta: float, power: float)
signal upgrade_requested(branch: String)
signal stats_changed(player: KnockbackPlayer)
signal fell_out(player: KnockbackPlayer)

var player_id: String = "solo"
var display_name: String = "Player"
var color_index: int = 0
var is_local: bool = false
var is_remote: bool = false
var is_bot: bool = false

# Match stats
var lives: int = 5
var max_lives: int = 5
var fragility: float = 0.0
var kills: int = 0
var coins: int = 0
var eliminated: bool = false

# Upgrades (levels 1..5)
var upgrades: Dictionary = {
	"force": 1,
	"fire_rate": 1,
	"mag_size": 1,
	"reload": 1,
}

# Weapon state
var ammo: int = 8
var reloading: bool = false
var reload_timer: float = 0.0
var reload_duration: float = 1.5
var fire_cooldown: float = 0.0

# Combat / Knockback timers
var knockback_stun_timer: float = 0.0
var invuln_timer: float = 0.0
var last_attacker_id: String = ""
var last_attacker_time: float = -100.0
var match_clock: float = 0.0

# Movement state
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var jumps_left: int = 2
var drop_through_timer: float = 0.0
var facing: int = 1
var aim_dir: Vector2 = Vector2.RIGHT
var anim_frame: int = 0
var anim_timer: float = 0.0
var sq_x: float = 1.0
var sq_y: float = 1.0
var was_on_floor: bool = false
var hit_flash_timer: float = 0.0
var recoil_offset: float = 0.0

# Remote interpolation
var _remote_target_pos: Vector2 = Vector2.ZERO
var _remote_has_pos: bool = false

# Bot input buffer (populated by KnockbackBot node)
var _bot_move_x: float = 0.0
var _bot_jump_pressed: bool = false
var _bot_drop_pressed: bool = false
var _bot_aim_dir: Vector2 = Vector2.RIGHT
var _bot_shoot_held: bool = false
var _bot_reload_pressed: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var gun_pivot: Node2D = $GunPivot
@onready var gun_sprite: Sprite2D = $GunPivot/GunSprite
@onready var muzzle: Marker2D = $GunPivot/Muzzle
@onready var name_label: Label = $NameLabel
@onready var frag_label: Label = $FragLabel

func _ready() -> void:
	collision_layer = 0
	# Layer 1 = solid main island, Layer 2 = one-way mid/small platforms
	collision_mask = 3
	add_to_group("kb_players")
	_apply_character_visuals()
	ammo = get_max_ammo()
	update_labels()

func setup(
	p_id: String,
	p_name: String,
	p_color_idx: int,
	p_lives: int,
	p_is_local: bool,
	p_is_remote: bool = false,
	p_is_bot: bool = false
) -> void:
	player_id = p_id
	display_name = p_name
	color_index = p_color_idx
	lives = p_lives
	max_lives = p_lives
	is_local = p_is_local
	is_remote = p_is_remote
	is_bot = p_is_bot
	eliminated = false
	fragility = 0.0
	kills = 0
	coins = 0
	upgrades = {
		"force": 1,
		"fire_rate": 1,
		"mag_size": 1,
		"reload": 1,
	}
	ammo = get_max_ammo()
	reloading = false
	reload_timer = 0.0
	fire_cooldown = 0.0
	knockback_stun_timer = 0.0
	invuln_timer = 0.0
	last_attacker_id = ""
	last_attacker_time = -100.0
	if is_node_ready():
		_apply_character_visuals()
		update_labels()

func _apply_character_visuals() -> void:
	if sprite != null:
		sprite.texture = GameState.get_character_texture(color_index)
		sprite.hframes = 6
		sprite.frame = 0
	if name_label != null:
		name_label.modulate = GameState.get_color(color_index).lerp(Color.WHITE, 0.45)

func get_upgrade_level(branch: String) -> int:
	return int(upgrades.get(branch, 1))

func get_max_ammo() -> int:
	return KnockbackConfig.get_mag_size(get_upgrade_level("mag_size"))

func get_force_power() -> float:
	return KnockbackConfig.get_force_power(get_upgrade_level("force"))

func get_frag_delta() -> float:
	return KnockbackConfig.get_frag_delta(get_upgrade_level("force"))

func get_fire_cooldown_time() -> float:
	return KnockbackConfig.get_fire_cooldown(get_upgrade_level("fire_rate"))

func get_reload_duration() -> float:
	return KnockbackConfig.get_reload_time(get_upgrade_level("reload"))

func set_bot_input(
	move_x: float,
	jump_pressed: bool,
	drop_pressed: bool,
	p_aim_dir: Vector2,
	shoot_held: bool,
	reload_pressed: bool
) -> void:
	_bot_move_x = move_x
	_bot_jump_pressed = jump_pressed
	_bot_drop_pressed = drop_pressed
	_bot_aim_dir = p_aim_dir
	_bot_shoot_held = shoot_held
	_bot_reload_pressed = reload_pressed

func _physics_process(delta: float) -> void:
	match_clock += delta
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if recoil_offset > 0.0:
		recoil_offset = maxf(0.0, recoil_offset - delta * 45.0)
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)

	if eliminated:
		visible = false
		return
	visible = true

	if is_remote:
		_process_remote(delta)
		_update_visuals(delta)
		return

	# Timers
	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if knockback_stun_timer > 0.0:
		knockback_stun_timer = maxf(0.0, knockback_stun_timer - delta)
	if reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			reloading = false
			ammo = get_max_ammo()
			stats_changed.emit(self)

	# Drop-through timer for one-way platforms (layer 2)
	if drop_through_timer > 0.0:
		drop_through_timer -= delta
		if drop_through_timer <= 0.0:
			set_collision_mask_value(2, true)

	# Gather input
	var move_x: float = 0.0
	var jump_just_pressed: bool = false
	var drop_just_pressed: bool = false
	var shoot_held: bool = false
	var reload_just_pressed: bool = false

	var learn_mode: bool = is_local and GameState.is_learn_mode()
	var frozen_for_quiz: bool = learn_mode and GameState.is_answering_quiz
	var out_of_energy: bool = learn_mode and not GameState.has_energy()

	if is_local:
		if not frozen_for_quiz and not out_of_energy:
			move_x = Input.get_axis("move_left", "move_right")
			jump_just_pressed = Input.is_action_just_pressed("jump")
			drop_just_pressed = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
			if learn_mode and absf(move_x) > 0.1:
				GameState.consume_energy(GameState.ENERGY_COST_MOVE_PER_SEC * delta)
		if not frozen_for_quiz:
			shoot_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_F) or Input.is_key_pressed(KEY_J)
			reload_just_pressed = Input.is_action_just_pressed("restart") # R key
			var mouse_pos: Vector2 = get_global_mouse_position()
			var to_mouse: Vector2 = mouse_pos - (global_position + Vector2(0.0, -4.0))
			if to_mouse.length_squared() > 4.0:
				aim_dir = to_mouse.normalized()
	elif is_bot:
		move_x = _bot_move_x
		jump_just_pressed = _bot_jump_pressed
		drop_just_pressed = _bot_drop_pressed
		shoot_held = _bot_shoot_held
		reload_just_pressed = _bot_reload_pressed
		if _bot_aim_dir.length_squared() > 0.01:
			aim_dir = _bot_aim_dir.normalized()
		_bot_jump_pressed = false
		_bot_drop_pressed = false
		_bot_reload_pressed = false

	if aim_dir.x < -0.05:
		facing = -1
	elif aim_dir.x > 0.05:
		facing = 1

	# Floor / coyote handling
	var on_floor: bool = is_on_floor()
	if on_floor:
		coyote_timer = KnockbackConfig.COYOTE_TIME
		jumps_left = 2
		if not was_on_floor:
			sq_x = 1.24
			sq_y = 0.78
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
	was_on_floor = on_floor

	if jump_just_pressed:
		jump_buffer_timer = KnockbackConfig.JUMP_BUFFER
	else:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)

	# Drop through one-way platforms (layer 2) when pressing S / Down
	if drop_just_pressed and on_floor and drop_through_timer <= 0.0:
		set_collision_mask_value(2, false)
		drop_through_timer = KnockbackConfig.DROP_THROUGH_TIME
		global_position.y += 2.0

	# Horizontal motion (respect stun timer so knockback impulse feels punchy)
	if knockback_stun_timer <= 0.0:
		if absf(move_x) > 0.01:
			var accel: float = KnockbackConfig.GROUND_ACCEL if on_floor else KnockbackConfig.AIR_ACCEL
			velocity.x = move_toward(velocity.x, move_x * KnockbackConfig.MOVE_SPEED, accel * delta)
		else:
			var decel: float = KnockbackConfig.GROUND_FRICTION if on_floor else KnockbackConfig.AIR_DRAG
			velocity.x = move_toward(velocity.x, 0.0, decel * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, KnockbackConfig.AIR_DRAG * 0.5 * delta)

	# Gravity
	velocity.y = minf(velocity.y + KnockbackConfig.GRAVITY * delta, KnockbackConfig.MAX_FALL_SPEED)

	# Jump & double jump
	if jump_buffer_timer > 0.0:
		var can_pay_jump: bool = (not learn_mode) or GameState.has_energy(GameState.ENERGY_COST_JUMP)
		if not can_pay_jump:
			jump_buffer_timer = 0.0
		elif coyote_timer > 0.0:
			if learn_mode:
				GameState.consume_energy(GameState.ENERGY_COST_JUMP)
			velocity.y = KnockbackConfig.JUMP_VEL
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			jumps_left = 1
			sq_x = 0.78
			sq_y = 1.24
			if is_local:
				AudioManager.play_jump()
		elif jumps_left > 0:
			if learn_mode:
				GameState.consume_energy(GameState.ENERGY_COST_JUMP)
			velocity.y = KnockbackConfig.DOUBLE_JUMP_VEL
			jump_buffer_timer = 0.0
			jumps_left -= 1
			sq_x = 0.74
			sq_y = 1.28
			if is_local:
				AudioManager.play_double_jump()

	move_and_slide()

	# Weapon actions
	if reload_just_pressed:
		start_reload()
	if shoot_held:
		try_shoot(aim_dir)

	# Animation frame selection
	if not on_floor:
		anim_frame = 4 if velocity.y < 0.0 else 5
	elif absf(velocity.x) > 20.0:
		anim_timer += delta * 9.0
		anim_frame = 2 if (int(anim_timer) % 2 == 0) else 3
	else:
		anim_timer += delta * 2.6
		anim_frame = 0 if (int(anim_timer) % 2 == 0) else 1

	_update_visuals(delta)

	# Check KillZone
	if KnockbackConfig.is_out_of_bounds(global_position):
		fell_out.emit(self)

func _process_remote(delta: float) -> void:
	if _remote_has_pos:
		global_position = global_position.lerp(_remote_target_pos, minf(1.0, delta * 18.0))

func _update_visuals(delta: float) -> void:
	sq_x = move_toward(sq_x, 1.0, delta * 3.8)
	sq_y = move_toward(sq_y, 1.0, delta * 3.8)

	if sprite != null:
		sprite.frame = clampi(anim_frame, 0, 5)
		sprite.flip_h = (facing < 0)
		sprite.scale = Vector2(0.42 * sq_x, 0.42 * sq_y)
		if hit_flash_timer > 0.0:
			sprite.modulate = Color(1.0, 0.55, 0.55)
		elif invuln_timer > 0.0:
			var blink: bool = (int(invuln_timer * 14.0) % 2) == 0
			sprite.modulate = Color(1.0, 1.0, 1.0, 0.35 if blink else 0.95)
		else:
			sprite.modulate = Color.WHITE

	if gun_pivot != null:
		gun_pivot.rotation = aim_dir.angle()
	if gun_sprite != null:
		gun_sprite.flip_v = (aim_dir.x < 0.0)
		gun_sprite.position = Vector2(18.0 - recoil_offset, 0.0)

	update_labels()

func update_labels() -> void:
	if name_label != null:
		name_label.text = display_name
	if frag_label != null:
		frag_label.text = "%d%%" % int(round(fragility))
		frag_label.modulate = KnockbackConfig.get_fragility_color(fragility)

func try_shoot(dir: Vector2) -> bool:
	if eliminated or reloading or fire_cooldown > 0.0:
		return false
	if ammo <= 0:
		start_reload()
		return false
	ammo -= 1
	fire_cooldown = get_fire_cooldown_time()
	recoil_offset = 6.0
	var shoot_dir: Vector2 = dir.normalized()
	if shoot_dir.length_squared() < 0.001:
		shoot_dir = Vector2.RIGHT * float(facing)
	var spawn_pos: Vector2 = muzzle.global_position if muzzle != null else (global_position + shoot_dir * 26.0)
	shot_fired.emit(self, spawn_pos, shoot_dir, get_frag_delta(), get_force_power())
	if is_local:
		AudioManager.play_kb_shoot()
	if ammo <= 0:
		start_reload()
	stats_changed.emit(self)
	return true

func start_reload() -> void:
	if reloading or ammo >= get_max_ammo():
		return
	reloading = true
	reload_duration = get_reload_duration()
	reload_timer = reload_duration
	stats_changed.emit(self)

func apply_knockback(frag_delta: float, base_power: float, shot_dir: Vector2, attacker_id: String, apply_impulse: bool = true) -> void:
	if eliminated or invuln_timer > 0.0:
		return
	if is_local and GameState.is_learn_mode() and GameState.is_answering_quiz:
		return
	fragility = clampf(fragility + frag_delta, 0.0, KnockbackConfig.FRAGILITY_MAX)
	if attacker_id != "" and attacker_id != player_id:
		last_attacker_id = attacker_id
		last_attacker_time = match_clock
	if apply_impulse:
		var impulse: Vector2 = KnockbackConfig.compute_impulse(shot_dir, base_power, fragility)
		velocity = impulse
		knockback_stun_timer = KnockbackConfig.STUN_DURATION
	sq_x = 0.72
	sq_y = 1.32
	hit_flash_timer = 0.14
	update_labels()
	stats_changed.emit(self)

func get_valid_last_attacker() -> String:
	if last_attacker_id == "" or last_attacker_id == player_id:
		return ""
	if match_clock - last_attacker_time <= KnockbackConfig.LAST_ATTACKER_WINDOW_SEC:
		return last_attacker_id
	return ""

func respawn_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	fragility *= 0.5
	invuln_timer = KnockbackConfig.RESPAWN_INVULN
	knockback_stun_timer = 0.0
	last_attacker_id = ""
	last_attacker_time = -100.0
	reloading = false
	reload_timer = 0.0
	ammo = get_max_ammo()
	jumps_left = 2
	set_collision_mask_value(2, true)
	drop_through_timer = 0.0
	visible = true
	update_labels()
	stats_changed.emit(self)
	if is_local:
		AudioManager.play_kb_respawn()

func set_eliminated() -> void:
	eliminated = true
	visible = false
	velocity = Vector2.ZERO
	stats_changed.emit(self)

func try_buy_upgrade(branch: String) -> bool:
	if not upgrades.has(branch):
		return false
	var cur_level: int = int(upgrades[branch])
	var cost: int = KnockbackConfig.get_upgrade_cost(branch, cur_level)
	if cost < 0 or coins < cost:
		return false
	if is_local and GameState.is_multiplayer:
		upgrade_requested.emit(branch)
		return true
	coins -= cost
	upgrades[branch] = cur_level + 1
	if branch == "mag_size":
		ammo = get_max_ammo()
		reloading = false
		reload_timer = 0.0
	if is_local:
		AudioManager.play_upgrade()
	stats_changed.emit(self)
	return true

func apply_remote_state(data: Dictionary) -> void:
	var tx: float = float(data.get("x", global_position.x))
	var ty: float = float(data.get("y", global_position.y))
	_remote_target_pos = Vector2(tx, ty)
	if not _remote_has_pos:
		global_position = _remote_target_pos
		_remote_has_pos = true
	facing = 1 if int(data.get("facing", 1)) >= 0 else -1
	anim_frame = int(data.get("frame", 0))
	sq_x = float(data.get("sq_x", 1.0))
	sq_y = float(data.get("sq_y", 1.0))
