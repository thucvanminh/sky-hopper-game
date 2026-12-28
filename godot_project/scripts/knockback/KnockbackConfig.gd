class_name KnockbackConfig
extends RefCounted

## Shared constants, physics tuning, knockback formula, and upgrade tables for Knockback mode.

# Arena logical bounds (2x expanded arena with 12 standing platforms)
const ARENA_W: float = 2560.0
const ARENA_H: float = 1440.0
const ARENA_CENTER: Vector2 = Vector2(1280.0, 760.0)

# Wrap-around outer KillZone
const KILL_MIN_X: float = -560.0
const KILL_MAX_X: float = 3120.0
const KILL_MIN_Y: float = -520.0
const KILL_MAX_Y: float = 1880.0

# Player physics
const GRAVITY: float = 1380.0
const MAX_FALL_SPEED: float = 980.0
const MOVE_SPEED: float = 315.0
const GROUND_ACCEL: float = 2400.0
const AIR_ACCEL: float = 1650.0
const GROUND_FRICTION: float = 2100.0
const AIR_DRAG: float = 260.0
const JUMP_VEL: float = -540.0
const DOUBLE_JUMP_VEL: float = -500.0
const COYOTE_TIME: float = 0.12
const JUMP_BUFFER: float = 0.12
const DROP_THROUGH_TIME: float = 0.22

# Knockback & combat tuning
const FRAGILITY_MAX: float = 999.0
const FRAGILITY_SCALE_FACTOR: float = 1.15
const UPWARD_BIAS: float = -0.35
const STUN_DURATION: float = 0.14
const RESPAWN_INVULN: float = 2.0
const LAST_ATTACKER_WINDOW_SEC: float = 6.0

const COINS_PER_HIT: int = 10
const COINS_PER_KO: int = 100

const PROJECTILE_SPEED: float = 860.0
const PROJECTILE_LIFETIME: float = 1.6
const PROJECTILE_RADIUS: float = 11.0
const PLAYER_HIT_RADIUS: float = 24.0

# Main island spawn coordinates
const MAIN_SPAWN_X: float = 1280.0
const MAIN_SPAWN_Y: float = 950.0

# Upgrades (4 branches, max level 5, bought with Coins)
const MAX_UPGRADE_LEVEL: int = 5
const BRANCH_ORDER: Array[String] = ["force", "fire_rate", "mag_size", "reload"]

const BRANCH_LABELS: Dictionary = {
	"force": "Force",
	"fire_rate": "Fire Rate",
	"mag_size": "Mag Size",
	"reload": "Reload",
}

const UPGRADE_COSTS: Dictionary = {
	"force": [60, 120, 220, 350],
	"fire_rate": [60, 120, 220, 350],
	"mag_size": [50, 100, 180, 300],
	"reload": [50, 100, 180, 300],
}

const FORCE_POWER_TABLE: Array[float] = [360.0, 420.0, 485.0, 555.0, 635.0]
const FORCE_FRAG_TABLE: Array[float] = [18.0, 22.0, 26.0, 31.0, 36.0]
const FIRE_COOLDOWN_TABLE: Array[float] = [0.38, 0.31, 0.25, 0.20, 0.16]
const MAG_SIZE_TABLE: Array[int] = [8, 11, 14, 18, 22]
const RELOAD_TIME_TABLE: Array[float] = [1.50, 1.22, 0.96, 0.74, 0.56]

static func is_out_of_bounds(pos: Vector2) -> bool:
	return pos.x < KILL_MIN_X or pos.x > KILL_MAX_X or pos.y < KILL_MIN_Y or pos.y > KILL_MAX_Y

static func compute_push_dir(shot_dir: Vector2) -> Vector2:
	var n: Vector2 = shot_dir.normalized()
	if n.length_squared() < 0.001:
		n = Vector2.RIGHT
	return (n + Vector2(0.0, UPWARD_BIAS)).normalized()

static func fragility_scale(fragility: float) -> float:
	return 1.0 + (clampf(fragility, 0.0, FRAGILITY_MAX) / 100.0) * FRAGILITY_SCALE_FACTOR

static func compute_impulse(shot_dir: Vector2, base_power: float, fragility: float) -> Vector2:
	var push_dir: Vector2 = compute_push_dir(shot_dir)
	var scale: float = fragility_scale(fragility)
	return push_dir * (base_power * scale)

static func get_branch_label(branch: String) -> String:
	return str(BRANCH_LABELS.get(branch, branch.capitalize()))

static func get_upgrade_cost(branch: String, current_level: int) -> int:
	if current_level >= MAX_UPGRADE_LEVEL:
		return -1
	var costs: Array = UPGRADE_COSTS.get(branch, [])
	var idx: int = clampi(current_level - 1, 0, costs.size() - 1)
	if costs.is_empty():
		return -1
	return int(costs[idx])

static func get_force_power(level: int) -> float:
	return FORCE_POWER_TABLE[clampi(level - 1, 0, FORCE_POWER_TABLE.size() - 1)]

static func get_frag_delta(level: int) -> float:
	return FORCE_FRAG_TABLE[clampi(level - 1, 0, FORCE_FRAG_TABLE.size() - 1)]

static func get_fire_cooldown(level: int) -> float:
	return FIRE_COOLDOWN_TABLE[clampi(level - 1, 0, FIRE_COOLDOWN_TABLE.size() - 1)]

static func get_mag_size(level: int) -> int:
	return MAG_SIZE_TABLE[clampi(level - 1, 0, MAG_SIZE_TABLE.size() - 1)]

static func get_reload_time(level: int) -> float:
	return RELOAD_TIME_TABLE[clampi(level - 1, 0, RELOAD_TIME_TABLE.size() - 1)]

static func get_fragility_color(fragility: float) -> Color:
	if fragility < 45.0:
		return Color("#f8fafc")
	elif fragility < 100.0:
		return Color("#fde047")
	elif fragility < 180.0:
		return Color("#fb923c")
	else:
		return Color("#f87171")
