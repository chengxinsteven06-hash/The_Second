extends Node

## 角色属性重算系统：汇总基础等级、职业加成、天赋、装备基础属性、随机词缀、强化(+1~+10)、宝石、附魔、套装与遗物。
class_name StatsSystem


static func register() -> void:
	WorldState.register_command_handler("equip_item", _cmd_equip_item)
	WorldState.register_command_handler("unequip_item", _cmd_unequip_item)


static func recalc(player_id: int) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var lvl: int = int(p.get("level", 1))
	var stats: Dictionary = {
		"atk": 6 + lvl * 2,
		"def": 1 + lvl / 2,
		"crit_rate": 0.05,
		"crit_dmg": 1.5,
		"atk_speed": 1.0,
		"move_speed": 88.0,
		"luck": 5,
		"sanity_resist": 0.0,
		"lifesteal": 0.0,
		"mining_speed": 1.0,
		"skill_dmg_mult": 1.0,
		"max_hp": 100 + (lvl - 1) * 10,
		"max_mp": 50 + (lvl - 1) * 4,
		"max_sanity": 100.0,
	}

	# 1. 职业加成
	var cid: String = str(p.get("class_id", ""))
	if cid != "":
		var cdef: Dictionary = Registry.get_class_def(cid)
		_apply_stat_map(stats, cdef.get("bonus", {}) as Dictionary)

	# 2. 天赋点加成（每个节点提供轻量被动）
	var talents: Dictionary = p.get("talents", {}) as Dictionary
	for node_var in talents.keys():
		var ranks: int = int(talents[node_var])
		var nkey: String = str(node_var)
		if nkey.begins_with("col0"):
			stats["atk"] = float(stats["atk"]) + float(ranks * 2)
		elif nkey.begins_with("col1"):
			stats["max_hp"] = float(stats["max_hp"]) + float(ranks * 12)
			stats["def"] = float(stats["def"]) + float(ranks)
		else:
			stats["crit_rate"] = float(stats["crit_rate"]) + float(ranks) * 0.015
			stats["luck"] = float(stats["luck"]) + float(ranks)

	# 3. 装备 + 强化 + 词缀 + 宝石 + 附魔 + 套装计数
	var set_counts: Dictionary = {}
	var equip: Dictionary = p.get("equipment", {}) as Dictionary
	for slot_var in equip.keys():
		var item_inst_var: Variant = equip[slot_var]
		if typeof(item_inst_var) != TYPE_DICTIONARY:
			continue
		var inst: Dictionary = item_inst_var as Dictionary
		var idef: Dictionary = Registry.get_item(str(inst.get("item_id", "")))
		var base_stats: Dictionary = idef.get("base_stats", {}) as Dictionary
		_apply_stat_map(stats, base_stats)
		var enh: int = int(inst.get("enhance_level", 0))
		if enh > 0:
			if str(idef.get("type", "")) == "weapon":
				stats["atk"] = float(stats["atk"]) + float(enh * 3)
			else:
				stats["def"] = float(stats["def"]) + float(enh * 2)
		var aff_list: Array = inst.get("affixes", []) as Array
		for a_var in aff_list:
			var a: Dictionary = a_var as Dictionary
			var sk: String = str(a.get("stat", ""))
			if sk != "":
				stats[sk] = float(stats.get(sk, 0.0)) + float(a.get("value", 0.0))
			var pen: float = float(a.get("penalty_sanity_max", 0.0))
			if pen > 0.0:
				stats["max_sanity"] = maxf(20.0, float(stats["max_sanity"]) - pen)
		var gems: Array = inst.get("gems", []) as Array
		for gid_var in gems:
			var gdef: Dictionary = Registry.get_item(str(gid_var))
			_apply_stat_map(stats, gdef.get("stats", {}) as Dictionary)
		var enchant: Dictionary = inst.get("enchant", {}) as Dictionary
		if not enchant.is_empty():
			_apply_stat_map(stats, enchant.get("stats", {}) as Dictionary)
		var set_id: String = str(idef.get("set_id", ""))
		if set_id != "":
			set_counts[set_id] = int(set_counts.get(set_id, 0)) + 1

	# 4. 套装加成
	var sets_def: Dictionary = Registry.affixes.get("sets", {}) as Dictionary
	for sid_var in set_counts.keys():
		var cnt: int = int(set_counts[sid_var])
		var sdef: Dictionary = sets_def.get(str(sid_var), {}) as Dictionary
		if cnt >= 2:
			_apply_stat_map(stats, sdef.get("bonus_2", {}) as Dictionary)
		if cnt >= 4:
			_apply_stat_map(stats, sdef.get("bonus_4", {}) as Dictionary)

	# 5. 遗物被动加成
	var relics: Array = p.get("relics", []) as Array
	for rid_var in relics:
		var rdef: Dictionary = Registry.get_relic(str(rid_var))
		_apply_stat_map(stats, rdef.get("stats", {}) as Dictionary)
		var san_pen: float = float(rdef.get("max_sanity_penalty", 0.0))
		if san_pen > 0.0:
			stats["max_sanity"] = maxf(20.0, float(stats["max_sanity"]) - san_pen)
		if str(rid_var) == "rainfrog_amulet" and GameClock.is_raining():
			stats["atk"] = float(stats["atk"]) * 1.1
			stats["def"] = float(stats["def"]) * 1.1
		elif str(rid_var) == "abyss_heart" and float(p.get("sanity", 100.0)) < 30.0:
			stats["atk"] = float(stats["atk"]) * 1.6

	# 6. 成为容器结局永久祝福
	if bool(p.get("vessel_blessing", false)):
		stats["atk"] = float(stats["atk"]) * 1.3
		stats["def"] = float(stats["def"]) * 1.3

	# 回写整数/浮点字段
	p["max_hp"] = int(round(float(stats["max_hp"])))
	p["hp"] = mini(int(p.get("hp", p["max_hp"])), int(p["max_hp"]))
	p["max_mp"] = float(stats["max_mp"])
	p["mp"] = minf(float(p.get("mp", p["max_mp"])), float(p["max_mp"]))
	p["max_sanity"] = float(stats["max_sanity"])
	p["sanity"] = minf(float(p.get("sanity", p["max_sanity"])), float(p["max_sanity"]))
	stats.erase("max_hp")
	stats.erase("max_mp")
	stats.erase("max_sanity")
	p["stats"] = stats
	EventBus.player_updated.emit(player_id, p)
	return stats


static func _apply_stat_map(target: Dictionary, add: Dictionary) -> void:
	for k_var in add.keys():
		var k: String = str(k_var)
		target[k] = float(target.get(k, 0.0)) + float(add[k_var])


static func _cmd_equip_item(player_id: int, cmd: Dictionary) -> Dictionary:
	var slot_index: int = int(cmd.get("slot_index", -1))
	var equip_slot: String = str(cmd.get("equip_slot", "main_hand"))
	var p: Dictionary = WorldState.get_player(player_id)
	var equip: Dictionary = p.get("equipment", {}) as Dictionary
	if not equip.has(equip_slot):
		return {"ok": false, "error": "invalid_equip_slot"}
	var removed: Dictionary = InventorySystem.remove_at_slot(player_id, slot_index, 1)
	if removed.is_empty():
		return {"ok": false, "error": "empty_slot"}
	var prev: Variant = equip[equip_slot]
	if typeof(prev) == TYPE_DICTIONARY:
		var prev_d: Dictionary = prev as Dictionary
		InventorySystem.add_item(player_id, str(prev_d.get("item_id", "")), 1, prev_d)
	equip[equip_slot] = removed
	p["equipment"] = equip
	var s: Dictionary = recalc(player_id)
	return {"ok": true, "stats": s}


static func _cmd_unequip_item(player_id: int, cmd: Dictionary) -> Dictionary:
	var equip_slot: String = str(cmd.get("equip_slot", "main_hand"))
	var p: Dictionary = WorldState.get_player(player_id)
	var equip: Dictionary = p.get("equipment", {}) as Dictionary
	if not equip.has(equip_slot) or typeof(equip[equip_slot]) != TYPE_DICTIONARY:
		return {"ok": false, "error": "slot_empty"}
	var prev_d: Dictionary = equip[equip_slot] as Dictionary
	equip[equip_slot] = null
	p["equipment"] = equip
	InventorySystem.add_item(player_id, str(prev_d.get("item_id", "")), 1, prev_d)
	recalc(player_id)
	return {"ok": true}
