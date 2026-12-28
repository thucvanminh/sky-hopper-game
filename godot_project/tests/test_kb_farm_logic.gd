extends SceneTree

## Headless pure-logic verification for KnockbackConfig and FarmData.
## Run: godot --headless --path godot_project --script res://tests/test_kb_farm_logic.gd

const KnockbackConfig := preload("res://scripts/knockback/KnockbackConfig.gd")
const FarmData := preload("res://scripts/farm/FarmData.gd")

func _init() -> void:
	var failures: Array[String] = []

	# --- Knockback Config checks ---
	var low_imp := KnockbackConfig.compute_impulse(Vector2(1.0, 0.0), 190.0, 0.0)
	var mid_imp := KnockbackConfig.compute_impulse(Vector2(1.0, 0.0), 190.0, 100.0)
	var high_imp := KnockbackConfig.compute_impulse(Vector2(1.0, 0.0), 190.0, 999.0)
	if not (mid_imp.length() > low_imp.length() and high_imp.length() > mid_imp.length()):
		failures.append("Knockback impulse must scale monotonically with fragility")
	if KnockbackConfig.get_upgrade_cost("force", 1) != 60:
		failures.append("Expected force Lv1->2 cost to be 60")
	if KnockbackConfig.get_upgrade_cost("force", 5) != -1:
		failures.append("Max level force upgrade should return -1 cost")
	if KnockbackConfig.get_upgrade_cost("mag_size", 1) != 50:
		failures.append("Expected mag_size Lv1->2 cost to be 50")
	if KnockbackConfig.FRAGILITY_MAX != 999.0:
		failures.append("FRAGILITY_MAX must be 999.0")

	# --- Farmchain Data checks ---
	if FarmData.CROPS.size() != 9:
		failures.append("Expected 9 crop tiers in FarmData.CROPS")
	var corn := FarmData.get_crop("corn")
	if int(corn.get("seed_cost", -1)) != 0:
		failures.append("Corn must be free (seed_cost == 0) to prevent soft-lock")
	var gimberry := FarmData.get_crop("gimberry")
	if int(gimberry.get("sell_value", 0)) != 25000000:
		failures.append("Gimberry sell_value should be 25,000,000")
	if FarmData.get_water_max(1) != 20 or FarmData.get_water_max(2) != 35:
		failures.append("water_tank formula mismatch (20 base, +15 per level)")
	if not (FarmData.get_grow_time_mult(5) < FarmData.get_grow_time_mult(1)):
		failures.append("growth_speed upgrade must reduce grow time multiplier")
	if not (FarmData.get_sell_mult(5) > FarmData.get_sell_mult(1)):
		failures.append("sell_mult upgrade must increase sell multiplier")
	if FarmData.TOTAL_PLOTS != 40:
		failures.append("Farm grid should have 40 plots (8x5)")

	if failures.size() > 0:
		for msg in failures:
			printerr("FAIL: %s" % msg)
		quit(1)
		return

	print("PASS: test_kb_farm_logic (KnockbackConfig + FarmData invariants)")
	quit(0)
