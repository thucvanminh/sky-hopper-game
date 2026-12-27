class_name DigConfig
extends RefCounted

## Single source of truth for Dig It Up constants, x5 progression, and upgrade cost curves.

const TIER_COUNT: int = 8
const STARTING_PICKAXE_TIER: int = 1
const PICKAXE_CRAFT_COST: int = 10
const BASE_SWING_COOLDOWN_MS: int = 450
const RETURN_HOME_HOLD_MS: int = 3000
const MAP_WIDTH: int = 40
const MAP_DEPTH: int = 80
const TILE_SIZE: int = 32
const MINE_RANGE_TILES: float = 2.6

const BLOCK_NAMES: Array[String] = [
	"Dirt", "Stone", "Coal", "Iron",
	"Silver", "Gold", "Diamond", "Netherite",
]

const PICKAXE_NAMES: Array[String] = [
	"Wood Pickaxe", "Stone Pickaxe", "Coal Pickaxe", "Iron Pickaxe",
	"Silver Pickaxe", "Gold Pickaxe", "Diamond Pickaxe", "Netherite Pickaxe",
]

const BLOCK_COLORS: Array[Color] = [
	Color("#8f5d38"), # Dirt
	Color("#7d8590"), # Stone
	Color("#3e434f"), # Coal
	Color("#c2a891"), # Iron
	Color("#c9d6df"), # Silver
	Color("#f2c14e"), # Gold
	Color("#55d6e8"), # Diamond
	Color("#5a4468"), # Netherite
]

const UPGRADE_ORDER: Array[String] = [
	"swing_speed",
	"agility",
	"damage_boost",
	"fortune",
	"haggle",
]

const UPGRADES: Dictionary = {
	"swing_speed": {
		"name": "Swing Speed",
		"desc": "+15% swing speed / level",
		"max_level": 8,
		"costs": [10, 25, 65, 160, 400, 1000, 2500, 6250],
	},
	"agility": {
		"name": "Agility",
		"desc": "+10% move speed, +5% jump / level",
		"max_level": 5,
		"costs": [15, 40, 100, 250, 625],
	},
	"damage_boost": {
		"name": "Damage Boost",
		"desc": "+20% pickaxe DMG / level",
		"max_level": 8,
		"costs": [25, 70, 200, 550, 1500, 4200, 12000, 33000],
	},
	"fortune": {
		"name": "Fortune",
		"desc": "+12% chance for 2x drop / level",
		"max_level": 6,
		"costs": [50, 150, 450, 1350, 4050, 12150],
	},
	"haggle": {
		"name": "Haggle",
		"desc": "+10% block sell value / level",
		"max_level": 6,
		"costs": [40, 120, 360, 1080, 3240, 9720],
	},
}

static func pow5(tier: int) -> int:
	var result: int = 1
	var clamped: int = clampi(tier, 0, TIER_COUNT - 1)
	for _i in range(clamped):
		result *= 5
	return result

static func base_block_hp(tier: int) -> int:
	return 3 * pow5(tier)

static func base_block_value(tier: int) -> int:
	return pow5(tier)

static func base_pickaxe_dmg(tier: int) -> int:
	return pow5(tier)

static func calc_damage(pickaxe_tier: int, damage_boost_level: int) -> int:
	var dmg: float = float(base_pickaxe_dmg(pickaxe_tier)) * (1.0 + 0.20 * float(maxi(0, damage_boost_level)))
	return int(round(dmg))

static func calc_swing_cooldown_ms(swing_speed_level: int) -> float:
	return float(BASE_SWING_COOLDOWN_MS) / (1.0 + 0.15 * float(maxi(0, swing_speed_level)))

static func calc_fortune_chance(fortune_level: int) -> float:
	return clampf(0.12 * float(maxi(0, fortune_level)), 0.0, 1.0)

static func calc_sell_payout(tier: int, quantity: int, haggle_level: int) -> int:
	var unit_price: float = float(base_block_value(tier)) * (1.0 + 0.10 * float(maxi(0, haggle_level)))
	return int(round(unit_price * float(maxi(0, quantity))))

static func calc_move_speed_multiplier(agility_level: int) -> float:
	return 1.0 + 0.10 * float(maxi(0, agility_level))

static func calc_jump_multiplier(agility_level: int) -> float:
	return 1.0 + 0.05 * float(maxi(0, agility_level))

static func get_upgrade_cost(upgrade_id: String, current_level: int) -> int:
	if not UPGRADES.has(upgrade_id):
		return -1
	var info: Dictionary = UPGRADES[upgrade_id]
	var max_lv: int = int(info["max_level"])
	if current_level < 0 or current_level >= max_lv:
		return -1
	var costs: Array = info["costs"]
	return int(costs[current_level])

static func get_block_name(tier: int) -> String:
	return BLOCK_NAMES[clampi(tier, 0, TIER_COUNT - 1)]

static func get_pickaxe_name(tier: int) -> String:
	return PICKAXE_NAMES[clampi(tier, 0, TIER_COUNT - 1)]

static func get_craft_ingredient_tier(target_pickaxe_tier: int) -> int:
	return clampi(target_pickaxe_tier - 1, 0, TIER_COUNT - 1)
