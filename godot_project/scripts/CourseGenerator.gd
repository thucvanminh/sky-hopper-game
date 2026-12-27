class_name CourseGenerator
extends RefCounted

## Generates a richly varied 0m -> 2000m vertical climb from a shared integer seed.
## Each biome mixes 16 distinct platform silhouettes (64 biome sprites total + bouncy clouds)
## and gradually evolves as altitude increases!
## Biomes (doubled height):
##   Meadow: 0m -> 500m
##   Sunset / Autumn: 500m -> 1000m
##   Alpine Snow: 1000m -> 1500m
##   Cosmic Space: 1500m -> 2000m
## Y goes NEGATIVE upward in Godot 2D (y = 0 is 0m, y = -20000 is 2000m).

const WORLD_HALF_W := 440.0
const PX_PER_METER := 10.0
const SUMMIT_ALT := 2000

const SPRITE_TOP_OFFSET := {
	# Meadow (16)
	"meadow": 0.44,
	"meadow_log": 0.24,
	"meadow_stone": 0.25,
	"meadow_crate": 0.14,
	"meadow_moss_arch": 0.22,
	"meadow_barrel": 0.18,
	"meadow_fence_deck": 0.44,
	"meadow_flowerbed": 0.36,
	"meadow_lilypad": 0.28,
	"meadow_wagon": 0.22,
	"meadow_haybale": 0.22,
	"meadow_stump": 0.24,
	"meadow_brick_step": 0.20,
	"meadow_sign_ledge": 0.42,
	"meadow_plank_short": 0.30,
	"meadow_bush_puff": 0.22,
	# Sunset / Autumn (16)
	"autumn": 0.44,
	"autumn_bridge": 0.30,
	"autumn_mushroom": 0.18,
	"autumn_crate": 0.20,
	"autumn_pumpkin": 0.26,
	"autumn_wagon_roof": 0.28,
	"autumn_maple_stump": 0.24,
	"autumn_lantern_beam": 0.22,
	"autumn_acorn": 0.20,
	"autumn_apple_box": 0.28,
	"autumn_cinnamon_log": 0.26,
	"autumn_stone_arch": 0.22,
	"autumn_hay_loft": 0.20,
	"autumn_shingle_roof": 0.22,
	"autumn_drum": 0.22,
	"autumn_leaf_pile": 0.22,
	# Alpine Snow (16)
	"snow": 0.44,
	"snow_ledge": 0.20,
	"snow_rock": 0.20,
	"snow_beam": 0.24,
	"snow_igloo_top": 0.22,
	"snow_sled": 0.28,
	"snow_frost_arch": 0.20,
	"snow_candy_beam": 0.30,
	"snow_cabin_roof": 0.20,
	"snow_ice_cube": 0.20,
	"snow_snowball_pile": 0.22,
	"snow_glacier_step": 0.20,
	"snow_lantern_post": 0.40,
	"snow_pine_log": 0.24,
	"snow_crystal_shelf": 0.32,
	"snow_boulder_twin": 0.22,
	# Cosmic Space (16)
	"cosmic": 0.44,
	"cosmic_hover": 0.26,
	"cosmic_asteroid": 0.20,
	"cosmic_crystal": 0.30,
	"cosmic_planet": 0.22,
	"cosmic_satellite": 0.28,
	"cosmic_moon_crescent": 0.22,
	"cosmic_ufo_disc": 0.32,
	"cosmic_star_block": 0.20,
	"cosmic_nebula_cloud": 0.22,
	"cosmic_meteor_shard": 0.26,
	"cosmic_prism": 0.24,
	"cosmic_portal_pad": 0.28,
	"cosmic_comet_ice": 0.24,
	"cosmic_energy_bridge": 0.30,
	"cosmic_orb_dock": 0.30,
	# Shared
	"cloud": 0.32,
}

const TEXTURE_PATHS := {
	# Meadow (16)
	"meadow": "res://assets/sprites/terr_meadow_island.png",
	"meadow_log": "res://assets/sprites/terr_meadow_log.png",
	"meadow_stone": "res://assets/sprites/terr_meadow_stone.png",
	"meadow_crate": "res://assets/sprites/terr_meadow_crate.png",
	"meadow_moss_arch": "res://assets/sprites/terr_meadow_moss_arch.png",
	"meadow_barrel": "res://assets/sprites/terr_meadow_barrel.png",
	"meadow_fence_deck": "res://assets/sprites/terr_meadow_fence_deck.png",
	"meadow_flowerbed": "res://assets/sprites/terr_meadow_flowerbed.png",
	"meadow_lilypad": "res://assets/sprites/terr_meadow_lilypad.png",
	"meadow_wagon": "res://assets/sprites/terr_meadow_wagon.png",
	"meadow_haybale": "res://assets/sprites/terr_meadow_haybale.png",
	"meadow_stump": "res://assets/sprites/terr_meadow_stump.png",
	"meadow_brick_step": "res://assets/sprites/terr_meadow_brick_step.png",
	"meadow_sign_ledge": "res://assets/sprites/terr_meadow_sign_ledge.png",
	"meadow_plank_short": "res://assets/sprites/terr_meadow_plank_short.png",
	"meadow_bush_puff": "res://assets/sprites/terr_meadow_bush_puff.png",
	# Sunset / Autumn (16)
	"autumn": "res://assets/sprites/terr_autumn_island.png",
	"autumn_bridge": "res://assets/sprites/terr_autumn_bridge.png",
	"autumn_mushroom": "res://assets/sprites/terr_autumn_mushroom.png",
	"autumn_crate": "res://assets/sprites/terr_autumn_crate.png",
	"autumn_pumpkin": "res://assets/sprites/terr_autumn_pumpkin.png",
	"autumn_wagon_roof": "res://assets/sprites/terr_autumn_wagon_roof.png",
	"autumn_maple_stump": "res://assets/sprites/terr_autumn_maple_stump.png",
	"autumn_lantern_beam": "res://assets/sprites/terr_autumn_lantern_beam.png",
	"autumn_acorn": "res://assets/sprites/terr_autumn_acorn.png",
	"autumn_apple_box": "res://assets/sprites/terr_autumn_apple_box.png",
	"autumn_cinnamon_log": "res://assets/sprites/terr_autumn_cinnamon_log.png",
	"autumn_stone_arch": "res://assets/sprites/terr_autumn_stone_arch.png",
	"autumn_hay_loft": "res://assets/sprites/terr_autumn_hay_loft.png",
	"autumn_shingle_roof": "res://assets/sprites/terr_autumn_shingle_roof.png",
	"autumn_drum": "res://assets/sprites/terr_autumn_drum.png",
	"autumn_leaf_pile": "res://assets/sprites/terr_autumn_leaf_pile.png",
	# Alpine Snow (16)
	"snow": "res://assets/sprites/terr_snow_island.png",
	"snow_ledge": "res://assets/sprites/terr_snow_ledge.png",
	"snow_rock": "res://assets/sprites/terr_snow_rock.png",
	"snow_beam": "res://assets/sprites/terr_snow_beam.png",
	"snow_igloo_top": "res://assets/sprites/terr_snow_igloo_top.png",
	"snow_sled": "res://assets/sprites/terr_snow_sled.png",
	"snow_frost_arch": "res://assets/sprites/terr_snow_frost_arch.png",
	"snow_candy_beam": "res://assets/sprites/terr_snow_candy_beam.png",
	"snow_cabin_roof": "res://assets/sprites/terr_snow_cabin_roof.png",
	"snow_ice_cube": "res://assets/sprites/terr_snow_ice_cube.png",
	"snow_snowball_pile": "res://assets/sprites/terr_snow_snowball_pile.png",
	"snow_glacier_step": "res://assets/sprites/terr_snow_glacier_step.png",
	"snow_lantern_post": "res://assets/sprites/terr_snow_lantern_post.png",
	"snow_pine_log": "res://assets/sprites/terr_snow_pine_log.png",
	"snow_crystal_shelf": "res://assets/sprites/terr_snow_crystal_shelf.png",
	"snow_boulder_twin": "res://assets/sprites/terr_snow_boulder_twin.png",
	# Cosmic Space (16)
	"cosmic": "res://assets/sprites/terr_cosmic_island.png",
	"cosmic_hover": "res://assets/sprites/terr_cosmic_hover.png",
	"cosmic_asteroid": "res://assets/sprites/terr_cosmic_asteroid.png",
	"cosmic_crystal": "res://assets/sprites/terr_cosmic_crystal.png",
	"cosmic_planet": "res://assets/sprites/terr_cosmic_planet.png",
	"cosmic_satellite": "res://assets/sprites/terr_cosmic_satellite.png",
	"cosmic_moon_crescent": "res://assets/sprites/terr_cosmic_moon_crescent.png",
	"cosmic_ufo_disc": "res://assets/sprites/terr_cosmic_ufo_disc.png",
	"cosmic_star_block": "res://assets/sprites/terr_cosmic_star_block.png",
	"cosmic_nebula_cloud": "res://assets/sprites/terr_cosmic_nebula_cloud.png",
	"cosmic_meteor_shard": "res://assets/sprites/terr_cosmic_meteor_shard.png",
	"cosmic_prism": "res://assets/sprites/terr_cosmic_prism.png",
	"cosmic_portal_pad": "res://assets/sprites/terr_cosmic_portal_pad.png",
	"cosmic_comet_ice": "res://assets/sprites/terr_cosmic_comet_ice.png",
	"cosmic_energy_bridge": "res://assets/sprites/terr_cosmic_energy_bridge.png",
	"cosmic_orb_dock": "res://assets/sprites/terr_cosmic_orb_dock.png",
	# Shared
	"cloud": "res://assets/sprites/terr_cloud.png",
}

const BOUNCY_TYPES := {
	"cloud": true,
	"meadow_lilypad": true,
	"meadow_bush_puff": true,
	"autumn_mushroom": true,
	"autumn_pumpkin": true,
	"autumn_leaf_pile": true,
	"snow_snowball_pile": true,
	"cosmic_planet": true,
	"cosmic_nebula_cloud": true,
}

const MOVING_CAPABLE := {
	"cloud": true,
	"snow_ledge": true,
	"snow_ice_cube": true,
	"snow_crystal_shelf": true,
	"cosmic_hover": true,
	"cosmic_asteroid": true,
	"cosmic_satellite": true,
	"cosmic_ufo_disc": true,
	"cosmic_meteor_shard": true,
}

const COMPACT_TYPES := {
	"meadow_crate": true,
	"meadow_barrel": true,
	"autumn_acorn": true,
	"autumn_apple_box": true,
	"autumn_drum": true,
	"snow_ice_cube": true,
	"cosmic_star_block": true,
}

const FULL_ISLANDS := {
	"meadow": true,
	"autumn": true,
	"snow": true,
	"cosmic": true,
}

const BIOME_POOLS := {
	"Meadow": [
		"meadow", "meadow_log", "meadow_stone", "meadow_crate",
		"meadow_moss_arch", "meadow_barrel", "meadow_fence_deck", "meadow_flowerbed",
		"meadow_lilypad", "meadow_wagon", "meadow_haybale", "meadow_stump",
		"meadow_brick_step", "meadow_sign_ledge", "meadow_plank_short", "meadow_bush_puff",
	],
	"Sunset": [
		"autumn", "autumn_bridge", "autumn_mushroom", "autumn_crate",
		"autumn_pumpkin", "autumn_wagon_roof", "autumn_maple_stump", "autumn_lantern_beam",
		"autumn_acorn", "autumn_apple_box", "autumn_cinnamon_log", "autumn_stone_arch",
		"autumn_hay_loft", "autumn_shingle_roof", "autumn_drum", "autumn_leaf_pile",
	],
	"Alpine": [
		"snow", "snow_ledge", "snow_rock", "snow_beam",
		"snow_igloo_top", "snow_sled", "snow_frost_arch", "snow_candy_beam",
		"snow_cabin_roof", "snow_ice_cube", "snow_snowball_pile", "snow_glacier_step",
		"snow_lantern_post", "snow_pine_log", "snow_crystal_shelf", "snow_boulder_twin",
	],
	"Space": [
		"cosmic", "cosmic_hover", "cosmic_asteroid", "cosmic_crystal",
		"cosmic_planet", "cosmic_satellite", "cosmic_moon_crescent", "cosmic_ufo_disc",
		"cosmic_star_block", "cosmic_nebula_cloud", "cosmic_meteor_shard", "cosmic_prism",
		"cosmic_portal_pad", "cosmic_comet_ice", "cosmic_energy_bridge", "cosmic_orb_dock",
	],
}

static func biome_for_alt(alt: float) -> String:
	if alt < 500.0: return "Meadow"
	if alt < 1000.0: return "Sunset"
	if alt < 1500.0: return "Alpine"
	return "Space"

static func checkpoint_type_for_alt(alt: float) -> String:
	if alt < 500.0: return "meadow"
	if alt < 1000.0: return "autumn"
	if alt < 1500.0: return "snow"
	return "cosmic"

static func texture_for_type(p_type: String) -> String:
	return str(TEXTURE_PATHS.get(p_type, TEXTURE_PATHS["meadow"]))

static func is_bouncy(p_type: String) -> bool:
	return bool(BOUNCY_TYPES.get(p_type, false))

static func _pick_variant(rng: RandomNumberGenerator, alt: float) -> String:
	var cloud_chance := 0.12 if alt < 440.0 else (0.20 if alt < 1400.0 else 0.15)
	if rng.randf() < cloud_chance:
		return "cloud"

	# Smoothly blend in the next biome's terrain near zone borders (last 110m)!
	var active_biome := biome_for_alt(alt)
	if alt >= 390.0 and alt < 500.0 and rng.randf() < 0.35:
		active_biome = "Sunset"
	elif alt >= 890.0 and alt < 1000.0 and rng.randf() < 0.35:
		active_biome = "Alpine"
	elif alt >= 1390.0 and alt < 1500.0 and rng.randf() < 0.35:
		active_biome = "Space"

	var pool: Array = BIOME_POOLS[active_biome]
	var idx := rng.randi_range(0, pool.size() - 1)
	if alt > 360.0 and idx == 0 and rng.randf() < 0.55:
		idx = rng.randi_range(1, pool.size() - 1)
	return str(pool[idx])

static func _width_for_type(rng: RandomNumberGenerator, p_type: String, alt: float) -> float:
	# Slightly tighter stepping stones higher up for rewarding climbing progression!
	var difficulty := clampf(alt / float(SUMMIT_ALT), 0.0, 1.0)
	var shrink := lerpf(1.0, 0.84, difficulty)
	if bool(FULL_ISLANDS.get(p_type, false)):
		return (188.0 + rng.randf() * 52.0) * shrink
	if bool(COMPACT_TYPES.get(p_type, false)):
		return (98.0 + rng.randf() * 26.0) * shrink
	if bool(BOUNCY_TYPES.get(p_type, false)):
		return (132.0 + rng.randf() * 30.0) * shrink
	return (152.0 + rng.randf() * 44.0) * shrink

static func generate(seed_val: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var platforms: Array = []
	var springs: Array = []
	var stars: Array = []
	var checkpoints: Array = []

	# Starting island (0m)
	platforms.append({
		"x": 0.0, "base_x": 0.0, "y": 0.0, "w": 290.0,
		"type": "meadow", "move_amp": 0.0, "move_spd": 0.0, "phase": 0.0,
	})
	checkpoints.append({ "x": 96.0, "y": 0.0, "alt": 0, "label": "Start" })

	var alt := 12.0
	var prev_x := 0.0
	var prev_type := "meadow"
	var milestones: Array[int] = [500, 1000, 1500]
	var next_m := 0
	var star_id := 0

	while alt < float(SUMMIT_ALT - 14):
		if next_m < milestones.size() and alt >= float(milestones[next_m]):
			var m_alt := milestones[next_m]
			var my := -float(m_alt) * PX_PER_METER
			platforms.append({
				"x": 0.0, "base_x": 0.0, "y": my, "w": 270.0,
				"type": checkpoint_type_for_alt(float(m_alt)), "move_amp": 0.0, "move_spd": 0.0, "phase": 0.0,
			})
			checkpoints.append({
				"x": 86.0, "y": my, "alt": m_alt,
				"label": "%dm — %s!" % [m_alt, biome_for_alt(float(m_alt))],
			})
			stars.append({ "id": star_id, "x": -64.0, "y": my - 64.0, "is_summit": false, "phase": rng.randf() * TAU })
			star_id += 1
			prev_x = 0.0
			prev_type = checkpoint_type_for_alt(float(m_alt))
			alt = float(m_alt) + 12.5
			next_m += 1
			continue

		# Pick a diverse terrain silhouette, avoiding repeating the exact same shape twice in a row
		var p_type := _pick_variant(rng, alt)
		if p_type == prev_type:
			p_type = _pick_variant(rng, alt)
		var bouncy := is_bouncy(p_type)
		var w := _width_for_type(rng, p_type, alt)

		var max_dx := 252.0 if bouncy else 232.0
		var dir := 1.0 if rng.randf() > 0.5 else -1.0
		var x := prev_x + dir * (96.0 + rng.randf() * (max_dx - 96.0))
		x = clampf(x, -WORLD_HALF_W + w * 0.5, WORLD_HALF_W - w * 0.5)

		var can_move := bool(MOVING_CAPABLE.get(p_type, false))
		var move_chance := lerpf(0.28, 0.62, clampf(alt / float(SUMMIT_ALT), 0.0, 1.0))
		var move_amp := (44.0 + rng.randf() * 58.0) if (can_move and alt > 480.0 and rng.randf() < move_chance) else 0.0
		var move_spd := (0.68 + rng.randf() * 0.72) if move_amp > 0.0 else 0.0
		var py := -alt * PX_PER_METER

		platforms.append({
			"x": x, "base_x": x, "y": py, "w": w,
			"type": p_type, "move_amp": move_amp, "move_spd": move_spd, "phase": rng.randf() * TAU,
		})

		# Springs on sturdy non-bouncy, non-compact platforms
		if (not bouncy) and (not bool(COMPACT_TYPES.get(p_type, false))) and rng.randf() < 0.14:
			springs.append({ "x": x, "y": py, "w": 58.0 })
			stars.append({ "id": star_id, "x": x, "y": py - 185.0, "is_summit": false, "phase": rng.randf() * TAU })
			star_id += 1
			alt += 23.0 + rng.randf() * 3.5
		else:
			if rng.randf() < 0.28:
				stars.append({ "id": star_id, "x": x, "y": py - 60.0, "is_summit": false, "phase": rng.randf() * TAU })
				star_id += 1
			alt += (14.5 + rng.randf() * 3.5) if bouncy else (10.5 + rng.randf() * 4.2)

		prev_x = x
		prev_type = p_type

	# Summit island (2000m)
	var summit_y := -float(SUMMIT_ALT) * PX_PER_METER
	platforms.append({
		"x": 0.0, "base_x": 0.0, "y": summit_y, "w": 310.0,
		"type": "cosmic", "move_amp": 0.0, "move_spd": 0.0, "phase": 0.0,
	})
	checkpoints.append({ "x": 100.0, "y": summit_y, "alt": SUMMIT_ALT, "label": "SUMMIT 2000m!" })
	stars.append({ "id": star_id, "x": 0.0, "y": summit_y - 96.0, "is_summit": true, "phase": 0.0 })

	return {
		"platforms": platforms,
		"springs": springs,
		"stars": stars,
		"checkpoints": checkpoints,
	}
