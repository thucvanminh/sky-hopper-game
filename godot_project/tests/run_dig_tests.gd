extends SceneTree

## Headless TDD runner for Dig It Up core logic.
## Run with: /home/dantey/.local/bin/godot --headless --path godot_project --script res://tests/run_dig_tests.gd

const Config = preload("res://scripts/dig/DigConfig.gd")
const DigEngine = preload("res://scripts/dig/DigEngine.gd")
const DigMap = preload("res://scripts/dig/DigMapGenerator.gd")

var _passed: int = 0
var _failed: int = 0

func _init() -> void:
	_test_constants()
	_test_mining()
	_test_return_home()
	_test_economy()
	_test_ranking()
	_test_map_generator()

	print("======================================")
	print("Dig It Up tests: %d passed, %d failed" % [_passed, _failed])
	print("======================================")
	quit(0 if _failed == 0 else 1)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL [%s]: expected %s, got %s" % [label, str(expected), str(actual)])

func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL [%s]: expected true" % label)

func _assert_near(actual: float, expected: float, eps: float, label: String) -> void:
	if absf(actual - expected) <= eps:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL [%s]: expected ~%f, got %f" % [label, expected, actual])

func _test_constants() -> void:
	var exp_hp: Array[int] = [3, 15, 75, 375, 1875, 9375, 46875, 234375]
	var exp_val: Array[int] = [1, 5, 25, 125, 625, 3125, 15625, 78125]
	_assert_eq(Config.STARTING_PICKAXE_TIER, 1, "CT-00 start with Stone pickaxe")
	for t in range(Config.TIER_COUNT):
		_assert_eq(Config.base_block_hp(t), exp_hp[t], "CT-01 tier %d hp" % t)
		_assert_eq(Config.base_block_value(t), exp_val[t], "CT-02 tier %d val" % t)
		_assert_eq(Config.base_pickaxe_dmg(t), exp_val[t], "CT-03 tier %d dmg" % t)
		_assert_eq(Config.base_block_hp(t) / Config.base_pickaxe_dmg(t), 3, "CT-04 tier %d ratio 3 hits" % t)

	for uid in Config.UPGRADE_ORDER:
		var info: Dictionary = Config.UPGRADES[uid]
		var costs: Array = info["costs"]
		var max_lv: int = int(info["max_level"])
		_assert_eq(costs.size(), max_lv, "CT-05 %s costs length" % uid)
		for i in range(1, costs.size()):
			_assert_true(int(costs[i]) > int(costs[i - 1]), "CT-06 %s monotonic step %d" % [uid, i])

func _test_mining() -> void:
	# MN-01: Default player starts with Stone pickaxe (tier 1, DMG 5) -> 1-shots Dirt (HP 3)
	var p := DigEngine.create_player_state("p1", "Minh", 0)
	_assert_eq(int(p["pickaxe_tier"]), 1, "MN-01 starts with Stone pickaxe")
	var dirt := DigEngine.create_block(0)
	var r1 := DigEngine.hit_block(p, dirt, 0)
	_assert_true(bool(r1["broken"]), "MN-01 stone pickaxe breaks dirt in 1 hit")
	_assert_eq(int(p["inventory"][0]), 1, "MN-01 inventory +1")

	# MN-02: Stone pickaxe (DMG 5) vs Stone block (HP 15) = 3 hits
	var p2 := DigEngine.create_player_state("p2")
	var stone := DigEngine.create_block(1)
	var s1 := DigEngine.hit_block(p2, stone, 0)
	var s2 := DigEngine.hit_block(p2, stone, 500)
	_assert_eq(int(s1["remaining_hp"]), 10, "MN-02 stone hit1 hp=10")
	_assert_eq(int(s2["remaining_hp"]), 5, "MN-02 stone hit2 hp=5")
	_assert_true(not bool(s2["broken"]), "MN-02 stone hit2 not broken")
	var s3 := DigEngine.hit_block(p2, stone, 1000)
	_assert_true(bool(s3["broken"]), "MN-02 stone broken in 3 hits")

	# MN-02b: Coal pickaxe (DMG 25) vs Coal block (HP 75) = 3 hits
	var pc := DigEngine.create_player_state("pc")
	pc["pickaxe_tier"] = 2
	var coal := DigEngine.create_block(2)
	var now: int = 0
	for i in range(3):
		var res := DigEngine.hit_block(pc, coal, now)
		_assert_true(bool(res["ok"]), "MN-02b coal hit %d ok" % i)
		now += 500
	_assert_eq(int(coal["hp"]), 0, "MN-02b coal broken in 3 hits")

	# MN-03: Stone pickaxe (DMG 5) vs Coal block (HP 75) = 15 hits
	var p3 := DigEngine.create_player_state("p3")
	var coal2 := DigEngine.create_block(2)
	now = 0
	for _i in range(14):
		DigEngine.hit_block(p3, coal2, now)
		now += 500
	_assert_eq(int(coal2["hp"]), 5, "MN-03 after 14 hits hp=5")
	var r_last := DigEngine.hit_block(p3, coal2, now)
	_assert_true(bool(r_last["broken"]), "MN-03 broken on 15th hit")

	# MN-04: Cooldown active
	var p4 := DigEngine.create_player_state("p4")
	var st4 := DigEngine.create_block(1)
	DigEngine.hit_block(p4, st4, 1000)
	var r_cd := DigEngine.hit_block(p4, st4, 1200)
	_assert_eq(str(r_cd["error"]), "COOLDOWN_ACTIVE", "MN-04 cooldown")
	_assert_eq(int(st4["hp"]), 10, "MN-04 hp unchanged")

	# MN-05: Swing speed Lv 2
	_assert_near(Config.calc_swing_cooldown_ms(2), 450.0 / 1.3, 0.01, "MN-05 cooldown lv2")

	# MN-06: Damage boost Lv 5 (+100%) -> Stone pickaxe deals 10 DMG (breaks Stone HP 15 in 2 hits)
	var p6 := DigEngine.create_player_state("p6")
	p6["upgrades"]["damage_boost"] = 5
	var st6 := DigEngine.create_block(1)
	var h1 := DigEngine.hit_block(p6, st6, 0)
	_assert_eq(int(h1["damage"]), 10, "MN-06 dmg=10")
	var h2 := DigEngine.hit_block(p6, st6, 500)
	_assert_true(bool(h2["broken"]), "MN-06 broken in 2 hits")

	# MN-07: Fortune triggers
	var p7 := DigEngine.create_player_state("p7")
	p7["upgrades"]["fortune"] = 1
	var d7 := DigEngine.create_block(0)
	d7["hp"] = 1
	var rf1 := DigEngine.hit_block(p7, d7, 0, 0.05)
	_assert_eq(int(rf1["drop_count"]), 2, "MN-07 fortune 2x drop")

	# MN-08: Fortune does not trigger
	var p8 := DigEngine.create_player_state("p8")
	p8["upgrades"]["fortune"] = 1
	var d8 := DigEngine.create_block(0)
	d8["hp"] = 1
	var rf2 := DigEngine.hit_block(p8, d8, 0, 0.50)
	_assert_eq(int(rf2["drop_count"]), 1, "MN-08 fortune 1x drop")

	# MN-09: Already empty block
	var re := DigEngine.hit_block(p8, d8, 1000)
	_assert_eq(str(re["error"]), "BLOCK_ALREADY_EMPTY", "MN-09 empty block rejected")

func _test_return_home() -> void:
	var p := DigEngine.create_player_state("rh")
	p["cash"] = 42
	p["inventory"][0] = 7

	# RH-01
	var rs := DigEngine.start_return_hold(p, 1000)
	_assert_true(bool(rs["ok"]), "RH-01 start ok")
	_assert_eq(int(p["return_hold_started_at"]), 1000, "RH-01 started_at=1000")
	_assert_eq(str(p["location"]), "mine", "RH-01 still in mine")

	# RH-02
	var rt1 := DigEngine.tick_return_hold(p, 3999)
	_assert_true(not bool(rt1["teleported"]), "RH-02 not teleported at 2999ms")
	_assert_near(float(rt1["progress"]), 2999.0 / 3000.0, 0.001, "RH-02 progress")

	# RH-03
	var rt2 := DigEngine.tick_return_hold(p, 4000)
	_assert_true(bool(rt2["teleported"]), "RH-03 teleported at 3000ms")
	_assert_eq(str(p["location"]), "home", "RH-03 location home")
	_assert_eq(int(p["return_hold_started_at"]), -1, "RH-03 reset hold")
	_assert_eq(int(p["cash"]), 42, "RH-03 kept cash")
	_assert_eq(int(p["inventory"][0]), 7, "RH-03 kept inventory")

	# RH-06
	var r_home := DigEngine.start_return_hold(p, 5000)
	_assert_eq(str(r_home["error"]), "ALREADY_AT_HOME", "RH-06 already at home")

	# RH-04 & RH-05 cancel on release / focus out
	DigEngine.enter_mine(p)
	DigEngine.start_return_hold(p, 1000)
	DigEngine.cancel_return_hold(p)
	_assert_eq(int(p["return_hold_started_at"]), -1, "RH-04/05 cancelled")
	_assert_eq(str(p["location"]), "mine", "RH-04/05 stayed in mine")

func _test_economy() -> void:
	var p := DigEngine.create_player_state("ec")
	p["inventory"][0] = 5
	p["inventory"][1] = 14
	p["inventory"][2] = 9

	# EC-01
	var s1 := DigEngine.sell_blocks(p, 0, 5)
	_assert_eq(int(s1["payout"]), 5, "EC-01 sell 5 dirt = $5")
	_assert_eq(int(p["inventory"][0]), 0, "EC-01 dirt=0")

	# EC-02
	p["upgrades"]["haggle"] = 2
	var s2 := DigEngine.sell_blocks(p, 1, 10)
	_assert_eq(int(s2["payout"]), 60, "EC-02 sell 10 stone w/ haggle lv2 = $60")

	# EC-03
	var s3 := DigEngine.sell_blocks(p, 1, 99)
	_assert_eq(str(s3["error"]), "INSUFFICIENT_BLOCKS", "EC-03 insufficient")

	# EC-04 keep 10
	p["inventory"][1] = 14
	var s4 := DigEngine.sell_excess_keep_10(p, 1)
	_assert_eq(int(s4["quantity"]), 4, "EC-04 sold excess 4")
	_assert_eq(int(p["inventory"][1]), 10, "EC-04 kept 10")

	# EC-05 craft Coal pickaxe (tier 2) needs 10 Stone (tier 1) -> fail with 9
	p["inventory"][1] = 9
	var c1 := DigEngine.craft_pickaxe(p, 2)
	_assert_eq(str(c1["error"]), "INSUFFICIENT_BLOCKS", "EC-05 need 10 stone for coal pickaxe")

	# EC-06 craft Coal pickaxe with 10 Stone
	p["inventory"][1] = 10
	var c2 := DigEngine.craft_pickaxe(p, 2)
	_assert_true(bool(c2["ok"]), "EC-06 craft coal ok with 10 stone")
	_assert_eq(int(p["pickaxe_tier"]), 2, "EC-06 pickaxe_tier=2")
	_assert_eq(int(p["inventory"][1]), 0, "EC-06 consumed 10 stone")

	# EC-07 downgrade to Wood/Stone or repeat rejected
	var c3 := DigEngine.craft_pickaxe(p, 1)
	_assert_eq(str(c3["error"]), "INVALID_PICKAXE_UPGRADE", "EC-07 no downgrade")

	# EC-08, EC-09, EC-10 escalating costs
	var pu := DigEngine.create_player_state("pu")
	pu["cash"] = 10
	var u1 := DigEngine.buy_upgrade(pu, "swing_speed")
	_assert_true(bool(u1["ok"]), "EC-08 buy lv1")
	_assert_eq(int(pu["cash"]), 0, "EC-08 cash=0")
	pu["cash"] = 24
	var u2_fail := DigEngine.buy_upgrade(pu, "swing_speed")
	_assert_eq(str(u2_fail["error"]), "INSUFFICIENT_CASH", "EC-09 lv2 needs $25")
	_assert_eq(int(pu["cash"]), 24, "EC-09 cash unchanged")
	pu["cash"] = 25
	var u2_ok := DigEngine.buy_upgrade(pu, "swing_speed")
	_assert_true(bool(u2_ok["ok"]), "EC-10 buy lv2")
	_assert_eq(int(pu["upgrades"]["swing_speed"]), 2, "EC-10 lv=2")

	# EC-11 max level
	pu["upgrades"]["swing_speed"] = 8
	pu["cash"] = 999999
	var u_max := DigEngine.buy_upgrade(pu, "swing_speed")
	_assert_eq(str(u_max["error"]), "MAX_LEVEL_REACHED", "EC-11 max level")

	# EC-12 discard blocks from hotbar
	var pd := DigEngine.create_player_state("pd")
	pd["inventory"][1] = 6
	var rd := DigEngine.discard_blocks(pd, 1, 6)
	_assert_true(bool(rd["ok"]), "EC-12 discard ok")
	_assert_eq(int(pd["inventory"][1]), 0, "EC-12 inventory cleared")

func _test_ranking() -> void:
	# RK-01
	var list := [
		{ "id": "a", "cash": 100, "pickaxe_tier": 1, "total_blocks_mined": 5 },
		{ "id": "b", "cash": 500, "pickaxe_tier": 1, "total_blocks_mined": 5 },
		{ "id": "c", "cash": 250, "pickaxe_tier": 1, "total_blocks_mined": 5 },
	]
	var ranked := DigEngine.rank_players(list)
	_assert_eq(str(ranked[0]["id"]), "b", "RK-01 1st cash 500")
	_assert_eq(str(ranked[1]["id"]), "c", "RK-01 2nd cash 250")
	_assert_eq(str(ranked[2]["id"]), "a", "RK-01 3rd cash 100")

	# RK-02 tie-breaker pickaxe_tier
	var tie1 := [
		{ "id": "low", "cash": 500, "pickaxe_tier": 2, "total_blocks_mined": 50 },
		{ "id": "high", "cash": 500, "pickaxe_tier": 3, "total_blocks_mined": 10 },
	]
	_assert_eq(str(DigEngine.rank_players(tie1)[0]["id"]), "high", "RK-02 pickaxe tie-breaker")

	# RK-03 tie-breaker total_blocks_mined
	var tie2 := [
		{ "id": "fewer", "cash": 500, "pickaxe_tier": 3, "total_blocks_mined": 10 },
		{ "id": "more", "cash": 500, "pickaxe_tier": 3, "total_blocks_mined": 40 },
	]
	_assert_eq(str(DigEngine.rank_players(tie2)[0]["id"]), "more", "RK-03 mined tie-breaker")

	# RK-04 end-game guard
	var p := DigEngine.create_player_state("end")
	p["cash"] = 100
	p["inventory"][0] = 5
	var b := DigEngine.create_block(0)
	_assert_eq(str(DigEngine.hit_block(p, b, 0, 0.5, "ended")["error"]), "GAME_ENDED", "RK-04 hit ended")
	_assert_eq(str(DigEngine.sell_blocks(p, 0, 1, "ended")["error"]), "GAME_ENDED", "RK-04 sell ended")
	_assert_eq(str(DigEngine.buy_upgrade(p, "swing_speed", "ended")["error"]), "GAME_ENDED", "RK-04 buy ended")
	_assert_eq(str(DigEngine.craft_pickaxe(p, 2, "ended")["error"]), "GAME_ENDED", "RK-04 craft ended")

func _test_map_generator() -> void:
	var m1 := DigMap.generate(424242)
	var m2 := DigMap.generate(424242)
	_assert_eq(int(m1["blocks"].size()), Config.MAP_WIDTH * Config.MAP_DEPTH, "MAP size 40x80")
	_assert_eq(int(m1["blocks"]["5,1"]["tier"]), int(m2["blocks"]["5,1"]["tier"]), "MAP deterministic top")
	_assert_eq(int(m1["blocks"]["30,75"]["tier"]), 7, "MAP bottom is netherite")
