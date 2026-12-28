class_name KnockbackBot
extends Node

## Chill / goofy AI opponent controller for Solo Knockback mode.
## Wanders casually, recovers from edges, aims with generous spread, shoots slowly, and upgrades occasionally.

var _player: KnockbackPlayer
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _think_timer: float = 0.0
var _jump_cooldown: float = 0.0
var _shoot_burst_timer: float = 0.0
var _upgrade_timer: float = 4.5
var _desired_move: float = 0.0
var _strafe_dir: float = 1.0
var _strafe_timer: float = 2.0
var _idle_pause_timer: float = 0.0

func setup(player: KnockbackPlayer, seed_val: int = 0) -> void:
	_player = player
	_rng.seed = seed_val if seed_val != 0 else randi()
	_strafe_dir = -1.0 if _rng.randf() < 0.5 else 1.0
	_shoot_burst_timer = _rng.randf_range(0.6, 1.4)

func _physics_process(delta: float) -> void:
	if _player == null or _player.eliminated:
		return

	_jump_cooldown = maxf(0.0, _jump_cooldown - delta)
	_upgrade_timer -= delta
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = _rng.randf_range(1.6, 3.4)
		_strafe_dir = -_strafe_dir

	# Buy upgrades very slowly so offline matches stay super chill
	if _upgrade_timer <= 0.0:
		_upgrade_timer = _rng.randf_range(6.0, 10.5)
		_try_auto_upgrade()

	var target: KnockbackPlayer = _find_nearest_opponent()
	var pos: Vector2 = _player.global_position
	var move_x: float = 0.0
	var jump_pressed: bool = false
	var drop_pressed: bool = false
	var aim_dir: Vector2 = Vector2.RIGHT
	var shoot_held: bool = false
	var reload_pressed: bool = false

	# Priority 1: Basic recovery if drifting off the outer islands or falling low
	var off_side: bool = pos.x < 260.0 or pos.x > 2300.0
	var too_low: bool = pos.y > 1030.0
	if off_side or too_low:
		move_x = 1.0 if pos.x < KnockbackConfig.MAIN_SPAWN_X else -1.0
		if _jump_cooldown <= 0.0 and (_player.is_on_floor() or (_player.velocity.y > 70.0 and _player.jumps_left > 0)):
			jump_pressed = true
			_jump_cooldown = 0.34
	else:
		_think_timer -= delta
		_idle_pause_timer = maxf(0.0, _idle_pause_timer - delta)
		if target != null:
			var to_target: Vector2 = target.global_position - pos
			var dist: float = to_target.length()
			if _think_timer <= 0.0:
				_think_timer = _rng.randf_range(0.95, 1.95)
				# Frequently space out / pause like a super goofy beginner bot
				if _rng.randf() < 0.34:
					_desired_move = 0.0
					_idle_pause_timer = _rng.randf_range(0.75, 1.6)
				elif dist > 620.0:
					_desired_move = signf(to_target.x) * 0.50
				elif dist < 180.0:
					_desired_move = -signf(to_target.x) * 0.40
				else:
					_desired_move = _strafe_dir * 0.40

			move_x = _desired_move
			# Gently stay inside the platform cluster
			if pos.x < 420.0 and move_x < 0.0:
				move_x = 0.5
			elif pos.x > 2140.0 and move_x > 0.0:
				move_x = -0.5

			# Casual, infrequent jumping / dropping
			if to_target.y < -160.0 and _player.is_on_floor() and _jump_cooldown <= 0.0 and _rng.randf() < 0.010:
				jump_pressed = true
				_jump_cooldown = 1.5
			elif to_target.y > 220.0 and _player.is_on_floor() and pos.y < 860.0 and _rng.randf() < 0.005:
				drop_pressed = true

			# Minimal lead + very wide goofy spread (~±31 degrees)
			var lead_pos: Vector2 = target.global_position + target.velocity * clampf(dist / KnockbackConfig.PROJECTILE_SPEED * 0.06, 0.0, 0.04)
			var base_dir: Vector2 = (lead_pos - pos).normalized()
			var spread: float = _rng.randf_range(-0.55, 0.55)
			aim_dir = base_dir.rotated(spread)

			if _player.ammo <= 0 and not _player.reloading:
				reload_pressed = true
			elif _idle_pause_timer <= 0.0 and dist < 580.0 and not _player.reloading:
				_shoot_burst_timer -= delta
				if _shoot_burst_timer <= 0.0:
					shoot_held = true
					_shoot_burst_timer = _rng.randf_range(0.95, 2.05)
		else:
			move_x = 0.0

	_player.set_bot_input(move_x, jump_pressed, drop_pressed, aim_dir, shoot_held, reload_pressed)

func _find_nearest_opponent() -> KnockbackPlayer:
	var best: KnockbackPlayer = null
	var best_dist_sq: float = INF
	for node in get_tree().get_nodes_in_group("kb_players"):
		var candidate := node as KnockbackPlayer
		if candidate == null or candidate == _player or candidate.eliminated:
			continue
		var d_sq: float = _player.global_position.distance_squared_to(candidate.global_position)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best = candidate
	return best

func _try_auto_upgrade() -> void:
	var start_idx: int = _rng.randi_range(0, KnockbackConfig.BRANCH_ORDER.size() - 1)
	for i in range(KnockbackConfig.BRANCH_ORDER.size()):
		var branch: String = KnockbackConfig.BRANCH_ORDER[(start_idx + i) % KnockbackConfig.BRANCH_ORDER.size()]
		if _player.try_buy_upgrade(branch):
			return
