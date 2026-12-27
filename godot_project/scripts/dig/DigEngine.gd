class_name DigEngine
extends RefCounted

## Pure game logic for Dig It Up (deterministic, injectable now_ms and rng_value for TDD).

const Config = preload("res://scripts/dig/DigConfig.gd")

static func create_player_state(player_id: String = "solo", player_name: String = "Player", color_index: int = 0) -> Dictionary:
	var inventory: Array[int] = []
	for _i in range(Config.TIER_COUNT):
		inventory.append(0)
	var upgrades: Dictionary = {}
	for uid in Config.UPGRADE_ORDER:
		upgrades[uid] = 0
	return {
		"id": player_id,
		"name": player_name,
		"color_index": color_index,
		"cash": 0,
		"pickaxe_tier": Config.STARTING_PICKAXE_TIER,
		"inventory": inventory,
		"upgrades": upgrades,
		"total_blocks_mined": 0,
		"location": "mine",
		"return_hold_started_at": -1,
		"last_swing_ms": -100000,
	}

static func create_block(tier: int) -> Dictionary:
	var clamped: int = clampi(tier, 0, Config.TIER_COUNT - 1)
	var max_hp: int = Config.base_block_hp(clamped)
	return {
		"tier": clamped,
		"hp": max_hp,
		"max_hp": max_hp,
	}

static func _guard_active(phase: String) -> Dictionary:
	if phase == "ended":
		return { "ok": false, "error": "GAME_ENDED" }
	return { "ok": true }

static func hit_block(
	player: Dictionary,
	block: Dictionary,
	now_ms: int,
	rng_value: float = 0.99,
	phase: String = "playing"
) -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	if str(player.get("location", "mine")) != "mine":
		return { "ok": false, "error": "NOT_IN_MINE" }
	if int(block.get("hp", 0)) <= 0 or int(block.get("tier", -1)) < 0:
		return { "ok": false, "error": "BLOCK_ALREADY_EMPTY" }

	var upgrades: Dictionary = player["upgrades"]
	var swing_lv: int = int(upgrades.get("swing_speed", 0))
	var cooldown_ms: float = Config.calc_swing_cooldown_ms(swing_lv)
	var last_swing: int = int(player.get("last_swing_ms", -100000))
	if float(now_ms - last_swing) < cooldown_ms:
		return { "ok": false, "error": "COOLDOWN_ACTIVE" }

	player["last_swing_ms"] = now_ms
	var pickaxe_tier: int = int(player.get("pickaxe_tier", 0))
	var dmg_lv: int = int(upgrades.get("damage_boost", 0))
	var dmg: int = Config.calc_damage(pickaxe_tier, dmg_lv)
	var new_hp: int = maxi(0, int(block["hp"]) - dmg)
	block["hp"] = new_hp

	var broken: bool = new_hp <= 0
	var drop_count: int = 0
	var tier: int = int(block["tier"])
	if broken:
		var fortune_lv: int = int(upgrades.get("fortune", 0))
		var chance: float = Config.calc_fortune_chance(fortune_lv)
		drop_count = 2 if rng_value < chance else 1
		var inv: Array = player["inventory"]
		inv[tier] = int(inv[tier]) + drop_count
		player["total_blocks_mined"] = int(player.get("total_blocks_mined", 0)) + 1

	return {
		"ok": true,
		"damage": dmg,
		"remaining_hp": new_hp,
		"max_hp": int(block.get("max_hp", Config.base_block_hp(tier))),
		"broken": broken,
		"tier": tier,
		"drop_count": drop_count,
	}

static func award_block_drop(player: Dictionary, tier: int, rng_value: float = 0.99, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	var clamped: int = clampi(tier, 0, Config.TIER_COUNT - 1)
	var upgrades: Dictionary = player["upgrades"]
	var fortune_lv: int = int(upgrades.get("fortune", 0))
	var chance: float = Config.calc_fortune_chance(fortune_lv)
	var drop_count: int = 2 if rng_value < chance else 1
	var inv: Array = player["inventory"]
	inv[clamped] = int(inv[clamped]) + drop_count
	player["total_blocks_mined"] = int(player.get("total_blocks_mined", 0)) + 1
	return { "ok": true, "tier": clamped, "drop_count": drop_count }

static func start_return_hold(player: Dictionary, now_ms: int, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	if str(player.get("location", "mine")) == "home":
		return { "ok": false, "error": "ALREADY_AT_HOME" }
	if int(player.get("return_hold_started_at", -1)) < 0:
		player["return_hold_started_at"] = now_ms
	return { "ok": true, "started_at": int(player["return_hold_started_at"]) }

static func cancel_return_hold(player: Dictionary) -> void:
	player["return_hold_started_at"] = -1

static func tick_return_hold(player: Dictionary, now_ms: int, phase: String = "playing") -> Dictionary:
	if phase == "ended":
		player["return_hold_started_at"] = -1
		return { "ok": false, "error": "GAME_ENDED", "progress": 0.0, "teleported": false }
	var started_at: int = int(player.get("return_hold_started_at", -1))
	if started_at < 0 or str(player.get("location", "mine")) == "home":
		return { "ok": true, "progress": 0.0, "teleported": false }
	var elapsed: int = maxi(0, now_ms - started_at)
	var progress: float = clampf(float(elapsed) / float(Config.RETURN_HOME_HOLD_MS), 0.0, 1.0)
	if elapsed >= Config.RETURN_HOME_HOLD_MS:
		player["location"] = "home"
		player["return_hold_started_at"] = -1
		return { "ok": true, "progress": 1.0, "teleported": true }
	return { "ok": true, "progress": progress, "teleported": false }

static func enter_mine(player: Dictionary, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	player["location"] = "mine"
	player["return_hold_started_at"] = -1
	return { "ok": true }

static func discard_blocks(player: Dictionary, tier: int, quantity: int, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	if tier < 0 or tier >= Config.TIER_COUNT:
		return { "ok": false, "error": "INVALID_TIER" }
	if quantity <= 0:
		return { "ok": false, "error": "INVALID_QUANTITY" }
	var inv: Array = player["inventory"]
	var have: int = int(inv[tier])
	var dropped: int = mini(have, quantity)
	if dropped <= 0:
		return { "ok": false, "error": "INSUFFICIENT_BLOCKS" }
	inv[tier] = have - dropped
	return { "ok": true, "tier": tier, "quantity": dropped }

static func sell_blocks(player: Dictionary, tier: int, quantity: int, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	if tier < 0 or tier >= Config.TIER_COUNT:
		return { "ok": false, "error": "INVALID_TIER" }
	if quantity <= 0:
		return { "ok": false, "error": "INVALID_QUANTITY" }
	var inv: Array = player["inventory"]
	var have: int = int(inv[tier])
	if quantity > have:
		return { "ok": false, "error": "INSUFFICIENT_BLOCKS" }
	var haggle_lv: int = int(player["upgrades"].get("haggle", 0))
	var payout: int = Config.calc_sell_payout(tier, quantity, haggle_lv)
	inv[tier] = have - quantity
	player["cash"] = int(player["cash"]) + payout
	return { "ok": true, "tier": tier, "quantity": quantity, "payout": payout, "cash": int(player["cash"]) }

static func sell_excess_keep_10(player: Dictionary, tier: int, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	if tier < 0 or tier >= Config.TIER_COUNT:
		return { "ok": false, "error": "INVALID_TIER" }
	var inv: Array = player["inventory"]
	var excess: int = int(inv[tier]) - Config.PICKAXE_CRAFT_COST
	if excess <= 0:
		return { "ok": false, "error": "NO_EXCESS_BLOCKS" }
	return sell_blocks(player, tier, excess, phase)

static func sell_all_blocks(player: Dictionary, keep_for_next_pickaxe: bool = false, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	var total_sold: int = 0
	var total_payout: int = 0
	var next_tier: int = int(player.get("pickaxe_tier", 0)) + 1
	var keep_tier: int = Config.get_craft_ingredient_tier(next_tier) if next_tier < Config.TIER_COUNT else -1
	var inv: Array = player["inventory"]
	for tier in range(Config.TIER_COUNT):
		var have: int = int(inv[tier])
		if have <= 0:
			continue
		var qty: int = have
		if keep_for_next_pickaxe and tier == keep_tier:
			qty = maxi(0, have - Config.PICKAXE_CRAFT_COST)
		if qty > 0:
			var res: Dictionary = sell_blocks(player, tier, qty, phase)
			if bool(res["ok"]):
				total_sold += qty
				total_payout += int(res["payout"])
	return { "ok": true, "quantity": total_sold, "payout": total_payout, "cash": int(player["cash"]) }

static func craft_pickaxe(player: Dictionary, target_tier: int, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	var current_tier: int = int(player.get("pickaxe_tier", 0))
	if target_tier <= current_tier or target_tier >= Config.TIER_COUNT or target_tier != current_tier + 1:
		return { "ok": false, "error": "INVALID_PICKAXE_UPGRADE" }
	var inv: Array = player["inventory"]
	var req_tier: int = Config.get_craft_ingredient_tier(target_tier)
	var have: int = int(inv[req_tier])
	if have < Config.PICKAXE_CRAFT_COST:
		return { "ok": false, "error": "INSUFFICIENT_BLOCKS" }
	inv[req_tier] = have - Config.PICKAXE_CRAFT_COST
	player["pickaxe_tier"] = target_tier
	return { "ok": true, "pickaxe_tier": target_tier, "ingredient_tier": req_tier }

static func buy_upgrade(player: Dictionary, upgrade_id: String, phase: String = "playing") -> Dictionary:
	var g: Dictionary = _guard_active(phase)
	if not bool(g["ok"]):
		return g
	if not Config.UPGRADES.has(upgrade_id):
		return { "ok": false, "error": "INVALID_UPGRADE" }
	var upgrades: Dictionary = player["upgrades"]
	var current_lv: int = int(upgrades.get(upgrade_id, 0))
	var info: Dictionary = Config.UPGRADES[upgrade_id]
	var max_lv: int = int(info["max_level"])
	if current_lv >= max_lv:
		return { "ok": false, "error": "MAX_LEVEL_REACHED" }
	var cost: int = Config.get_upgrade_cost(upgrade_id, current_lv)
	var cash: int = int(player.get("cash", 0))
	if cash < cost:
		return { "ok": false, "error": "INSUFFICIENT_CASH" }
	player["cash"] = cash - cost
	upgrades[upgrade_id] = current_lv + 1
	return { "ok": true, "upgrade_id": upgrade_id, "level": current_lv + 1, "cost": cost, "cash": int(player["cash"]) }

static func rank_players(players: Array) -> Array:
	var sorted: Array = players.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = int(a.get("cash", 0))
		var cb: int = int(b.get("cash", 0))
		if ca != cb:
			return ca > cb
		var pa: int = int(a.get("pickaxe_tier", 0))
		var pb: int = int(b.get("pickaxe_tier", 0))
		if pa != pb:
			return pa > pb
		var ma: int = int(a.get("total_blocks_mined", 0))
		var mb: int = int(b.get("total_blocks_mined", 0))
		if ma != mb:
			return ma > mb
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	return sorted
