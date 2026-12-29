extends Node

## 掉落与词缀生成系统：支持 6 档稀有度、T1–T5 词缀等级、夜晚/梦渊/血月禁忌掉落与低理智 +20% 加成。
class_name LootSystem


static func roll_rarity(tier: int = 1, allow_forbidden: bool = false, luck: float = 5.0) -> String:
	var rdef: Dictionary = Registry.affixes.get("rarities", {}) as Dictionary
	var weights: Dictionary = {}
	for k_var in rdef.keys():
		var k: String = str(k_var)
		if k == "forbidden" and not allow_forbidden:
			continue
		var w: float = float((rdef[k_var] as Dictionary).get("weight", 1.0))
		if k != "common":
			w *= (1.0 + float(tier - 1) * 0.25 + luck * 0.02)
		weights[k] = w
	var picked: String = RngService.pick_weighted(&"loot_rarity", weights, "t%d" % tier)
	return picked if picked != "" else "common"


static func roll_affixes(rarity: String, tier: int = 1) -> Array[Dictionary]:
	var rdef: Dictionary = Registry.affixes.get("rarities", {}) as Dictionary
	var count: int = int((rdef.get(rarity, {}) as Dictionary).get("affix_count", 0))
	var prefixes: Array = Registry.affixes.get("prefixes", []) as Array
	var suffixes: Array = Registry.affixes.get("suffixes", []) as Array
	var out: Array[Dictionary] = []
	for i in range(count):
		var use_prefix: bool = (i % 2 == 0)
		var pool: Array = prefixes if use_prefix else suffixes
		if pool.is_empty():
			continue
		var chosen: Dictionary = RngService.pick_one(&"affix", pool, "%s_%d_%d" % [rarity, tier, i]) as Dictionary
		var scale: float = 1.0 + float(clampi(tier, 1, 5) - 1) * 0.45
		var entry: Dictionary = {
			"id": str(chosen.get("id", "")),
			"name": str(chosen.get("name", "")),
			"stat": str(chosen.get("stat", "")),
			"value": snappedf(float(chosen.get("base", 1.0)) * scale, 0.01),
			"tier": clampi(tier, 1, 5),
		}
		if chosen.has("penalty_sanity_max"):
			entry["penalty_sanity_max"] = float(chosen.get("penalty_sanity_max", 0.0))
		out.append(entry)
	return out


static func generate_gear(item_id: String, tier: int = 1, allow_forbidden: bool = false, luck: float = 5.0) -> Dictionary:
	var rarity: String = roll_rarity(tier, allow_forbidden, luck)
	var affixes: Array[Dictionary] = roll_affixes(rarity, tier)
	return {
		"uid": WorldState.alloc_entity_id(),
		"item_id": item_id,
		"qty": 1,
		"rarity": rarity,
		"tier": clampi(tier, 1, 5),
		"affixes": affixes,
		"enhance_level": 0,
		"gems": [],
		"max_gems": 2 if rarity in ["epic", "legendary", "forbidden"] else 1,
		"enchant": {},
	}


static func drop_monster_loot(player_id: int, monster_id: String, zone_id: String, floor_num: int) -> Array[Dictionary]:
	var p: Dictionary = WorldState.get_player(player_id)
	var mdef: Dictionary = Registry.get_monster(monster_id)
	var gold: int = int(mdef.get("gold", 10))
	var relics: Array = p.get("relics", []) as Array
	if relics.has("greedy_skull"):
		gold = int(round(float(gold) * 1.5))
	var sanity: float = float(p.get("sanity", 100.0))
	var drop_mult: float = 1.2 if sanity < 30.0 else 1.0
	if GameClock.is_night():
		drop_mult *= 1.15
	WorldState.add_gold(player_id, int(round(float(gold) * drop_mult)))

	var drops: Array[Dictionary] = []
	var tier: int = clampi(1 + floor_num / 10, 1, 5)
	var allow_forbidden: bool = GameClock.is_night() or GameClock.is_blood_moon() or zone_id == "abyss"
	var luck: float = float((p.get("stats", {}) as Dictionary).get("luck", 5.0))
	var gear_chance: float = (0.35 if bool(mdef.get("boss", false)) or bool(mdef.get("elite", false)) else 0.18) * drop_mult
	if RngService.roll(&"monster_gear_drop", gear_chance, "%s_%d" % [monster_id, floor_num]):
		var table_key: String = "high_tier" if (zone_id == "abyss" or bool(mdef.get("boss", false))) else "mine_default"
		var pool: Array = Registry.loot_tables.get(table_key, ["sword_rusty_watcher"]) as Array
		var chosen_id: String = str(RngService.pick_one(&"gear_id", pool, monster_id))
		var gear: Dictionary = generate_gear(chosen_id, tier, allow_forbidden, luck)
		InventorySystem.add_item(player_id, chosen_id, 1, gear)
		drops.append(gear)
		EventBus.loot_dropped.emit(gear, Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0))))
	return drops
