class_name DigMapGenerator
extends RefCounted

## Deterministic 2D mine generator (40 columns x 80 rows) shared across multiplayer clients via seed.

const Config = preload("res://scripts/dig/DigConfig.gd")
const EngineScript = preload("res://scripts/dig/DigEngine.gd")

static func key_for(gx: int, gy: int) -> String:
	return "%d,%d" % [gx, gy]

static func primary_tier_for_row(gy: int) -> int:
	if gy <= 10:
		return 0
	if gy <= 20:
		return 1
	if gy <= 30:
		return 2
	if gy <= 40:
		return 3
	if gy <= 50:
		return 4
	if gy <= 60:
		return 5
	if gy <= 70:
		return 6
	return 7

static func generate(seed_val: int, width: int = Config.MAP_WIDTH, depth: int = Config.MAP_DEPTH) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_val)
	var blocks: Dictionary = {}
	for gy in range(1, depth + 1):
		var primary: int = primary_tier_for_row(gy)
		var secondary: int = mini(Config.TIER_COUNT - 1, primary + 1)
		for gx in range(width):
			var roll: float = rng.randf()
			var tier: int = secondary if roll < 0.25 else primary
			blocks[key_for(gx, gy)] = EngineScript.create_block(tier)
	return {
		"width": width,
		"depth": depth,
		"seed": int(seed_val),
		"blocks": blocks,
	}
