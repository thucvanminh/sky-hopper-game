class_name FarmData
extends RefCounted

## Static data, constants, layout geometry, and helper functions for Farmchain Co-op.

const FARM_WIDTH: float = 1792.0
const FARM_HEIGHT: float = 1120.0

const GRID_COLS: int = 8
const GRID_ROWS: int = 5
const TOTAL_PLOTS: int = GRID_COLS * GRID_ROWS
const PLOT_SIZE: float = 64.0
const PLOT_GAP: float = 10.0

const GRID_WIDTH: float = GRID_COLS * PLOT_SIZE + (GRID_COLS - 1) * PLOT_GAP
const GRID_HEIGHT: float = GRID_ROWS * PLOT_SIZE + (GRID_ROWS - 1) * PLOT_GAP
const GRID_ORIGIN: Vector2 = Vector2(
	(FARM_WIDTH - GRID_WIDTH) * 0.5,
	(FARM_HEIGHT - GRID_HEIGHT) * 0.5 + 20.0
)

const PLAYER_BOUNDS_MIN: Vector2 = Vector2(64.0, 74.0)
const PLAYER_BOUNDS_MAX: Vector2 = Vector2(FARM_WIDTH - 64.0, FARM_HEIGHT - 64.0)
const INTERACT_RADIUS_PLOT: float = 72.0
const INTERACT_RADIUS_STATION: float = 96.0

const MAX_UPGRADE_LEVEL: int = 5

const STATION_DEFS: Dictionary = {
	"well": {
		"id": "well",
		"label": "Well",
		"prompt": "[E/Enter] Refill Water",
		"pos": Vector2(280.0, 260.0),
		"sprite": "res://assets/sprites/farm_well.png",
		"size": Vector2(96.0, 96.0),
		"radius": 96.0,
	},
	"research": {
		"id": "research",
		"label": "Research",
		"prompt": "[E/Enter] Research Crops",
		"pos": Vector2(1512.0, 260.0),
		"sprite": "res://assets/sprites/farm_terminal_research.png",
		"size": Vector2(80.0, 88.0),
		"radius": 96.0,
	},
	"upgrade": {
		"id": "upgrade",
		"label": "Upgrades",
		"prompt": "[E/Enter] Farm Upgrades",
		"pos": Vector2(280.0, 860.0),
		"sprite": "res://assets/sprites/farm_bench_upgrade.png",
		"size": Vector2(88.0, 72.0),
		"radius": 96.0,
	},
	"sell": {
		"id": "sell",
		"label": "Sell Stall",
		"prompt": "[E/Enter] Sell Harvest",
		"pos": Vector2(1512.0, 860.0),
		"sprite": "res://assets/sprites/farm_stall_sell.png",
		"size": Vector2(112.0, 88.0),
		"radius": 102.0,
	},
}

const CROPS: Array[Dictionary] = [
	{
		"id": "corn",
		"name": "Corn",
		"seed_cost": 0,
		"sell_value": 5,
		"research_cost": 0,
		"research_gain": 5,
		"grow_sec": 4.0,
		"water_cost": 1,
		"accent": Color("#f4c542"),
	},
	{
		"id": "wheat",
		"name": "Wheat",
		"seed_cost": 25,
		"sell_value": 50,
		"research_cost": 25,
		"research_gain": 10,
		"grow_sec": 5.0,
		"water_cost": 1,
		"accent": Color("#e0a943"),
	},
	{
		"id": "potato",
		"name": "Potato",
		"seed_cost": 150,
		"sell_value": 300,
		"research_cost": 75,
		"research_gain": 18,
		"grow_sec": 6.0,
		"water_cost": 2,
		"accent": Color("#b88454"),
	},
	{
		"id": "grapes",
		"name": "Grapes",
		"seed_cost": 750,
		"sell_value": 1500,
		"research_cost": 150,
		"research_gain": 28,
		"grow_sec": 7.0,
		"water_cost": 2,
		"accent": Color("#9d63d8"),
	},
	{
		"id": "raspberry",
		"name": "Raspberry",
		"seed_cost": 4000,
		"sell_value": 8000,
		"research_cost": 260,
		"research_gain": 42,
		"grow_sec": 8.0,
		"water_cost": 3,
		"accent": Color("#e04678"),
	},
	{
		"id": "watermelon",
		"name": "Watermelon",
		"seed_cost": 20000,
		"sell_value": 40000,
		"research_cost": 400,
		"research_gain": 65,
		"grow_sec": 9.0,
		"water_cost": 3,
		"accent": Color("#4cc466"),
	},
	{
		"id": "coffee",
		"name": "Coffee",
		"seed_cost": 100000,
		"sell_value": 200000,
		"research_cost": 600,
		"research_gain": 95,
		"grow_sec": 10.0,
		"water_cost": 4,
		"accent": Color("#966146"),
	},
	{
		"id": "orange",
		"name": "Orange",
		"seed_cost": 500000,
		"sell_value": 1000000,
		"research_cost": 850,
		"research_gain": 140,
		"grow_sec": 11.5,
		"water_cost": 4,
		"accent": Color("#f58d33"),
	},
	{
		"id": "gimberry",
		"name": "Gimberry",
		"seed_cost": 5000000,
		"sell_value": 25000000,
		"research_cost": 1200,
		"research_gain": 250,
		"grow_sec": 13.0,
		"water_cost": 5,
		"accent": Color("#ff66d9"),
	},
]

const UPGRADES: Dictionary = {
	"water_tank": {
		"id": "water_tank",
		"name": "Water Tank",
		"desc": "+15 max water per level",
		"prices": [100, 800, 6000, 50000],
		"color": Color("#38bdf8"),
	},
	"growth_speed": {
		"id": "growth_speed",
		"name": "Growth Speed",
		"desc": "-12% grow time per level",
		"prices": [150, 1200, 9000, 75000],
		"color": Color("#4ade80"),
	},
	"sell_mult": {
		"id": "sell_mult",
		"name": "Sell Multiplier",
		"desc": "+25% sell value per level",
		"prices": [200, 1500, 12000, 100000],
		"color": Color("#fbbf24"),
	},
}

const UPGRADE_ORDER: Array[String] = ["water_tank", "growth_speed", "sell_mult"]

static func get_plot_center(plot_idx: int) -> Vector2:
	var col: int = plot_idx % GRID_COLS
	var row: int = plot_idx / GRID_COLS
	return Vector2(
		GRID_ORIGIN.x + float(col) * (PLOT_SIZE + PLOT_GAP) + PLOT_SIZE * 0.5,
		GRID_ORIGIN.y + float(row) * (PLOT_SIZE + PLOT_GAP) + PLOT_SIZE * 0.5
	)

static func get_crop_index(crop_id: String) -> int:
	for i in range(CROPS.size()):
		if str(CROPS[i]["id"]) == crop_id:
			return i
	return 0

static func get_crop(crop_id: String) -> Dictionary:
	for crop in CROPS:
		if str(crop["id"]) == crop_id:
			return crop
	return CROPS[0]

static func get_crop_texture(crop_id: String, stage: int) -> Texture2D:
	var clamped_stage: int = clampi(stage, 0, 2)
	var path: String = "res://assets/sprites/farm_crop_%s_%d.png" % [crop_id, clamped_stage]
	return load(path) as Texture2D

static func get_water_max(level: int) -> int:
	var lvl: int = clampi(level, 1, MAX_UPGRADE_LEVEL)
	return 20 + (lvl - 1) * 15

static func get_grow_time_mult(level: int) -> float:
	var lvl: int = clampi(level, 1, MAX_UPGRADE_LEVEL)
	return maxf(0.40, 1.0 - 0.12 * float(lvl - 1))

static func get_sell_mult(level: int) -> float:
	var lvl: int = clampi(level, 1, MAX_UPGRADE_LEVEL)
	return 1.0 + 0.25 * float(lvl - 1)

static func get_upgrade_price(branch: String, current_level: int) -> int:
	if not UPGRADES.has(branch):
		return -1
	var prices: Array = UPGRADES[branch]["prices"]
	var idx: int = current_level - 1
	if idx < 0 or idx >= prices.size():
		return -1
	return int(prices[idx])

static func format_money(amount: int) -> String:
	if amount >= 1000000000:
		return "$%.2fB" % (float(amount) / 1000000000.0)
	if amount >= 1000000:
		return "$%.2fM" % (float(amount) / 1000000.0)
	if amount >= 10000:
		return "$%.1fK" % (float(amount) / 1000.0)
	return "$%d" % amount

static func format_number(amount: int) -> String:
	var s: String = str(amount)
	if amount < 0:
		s = str(-amount)
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" + out) if amount < 0 else out

static func create_empty_plot(plot_idx: int) -> Dictionary:
	return {
		"idx": plot_idx,
		"state": "empty", # "empty" | "growing" | "ready"
		"crop_id": "",
		"elapsed": 0.0,
		"grow_sec": 0.0,
		"watered": false,
		"planted_by": "",
	}

static func create_default_state() -> Dictionary:
	var plots: Array[Dictionary] = []
	for i in range(TOTAL_PLOTS):
		plots.append(create_empty_plot(i))
	return {
		"money": 0,
		"water": 20,
		"water_max": 20,
		"research": 0,
		"harvested_bag": {}, # crop_id -> count
		"unlocked_crops": ["corn"],
		"upgrades": {
			"water_tank": 1,
			"growth_speed": 1,
			"sell_mult": 1,
		},
		"plots": plots,
		"total_harvested": 0,
		"total_money_earned": 0,
		"contributions": {}, # player_id -> { name, color_index, planted, harvested, earned }
	}
