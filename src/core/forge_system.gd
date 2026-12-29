extends Node

## 锻造与附魔系统：强化(+1~+10，大师铁匠+9不碎)、重铸词缀、镶嵌宝石、异种附魔、守夜人长剑传说重铸。
class_name ForgeSystem

const _StatsSystem = preload("res://src/core/stats_system.gd")
const _LootSystem = preload("res://src/core/loot_system.gd")


static func register() -> void:
	WorldState.register_command_handler("enhance_item", _cmd_enhance)
	WorldState.register_command_handler("reforge_item", _cmd_reforge)
	WorldState.register_command_handler("socket_gem", _cmd_socket_gem)
	WorldState.register_command_handler("enchant_item", _cmd_enchant)
	WorldState.register_command_handler("reforge_legendary_watcher", _cmd_reforge_legendary_watcher)


static func _get_equipped_inst(player_id: int, equip_slot: String) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var eq: Dictionary = p.get("equipment", {}) as Dictionary
	var inst_v: Variant = eq.get(equip_slot, null)
	if typeof(inst_v) == TYPE_DICTIONARY:
		return inst_v as Dictionary
	return {}


static func _cmd_enhance(player_id: int, cmd: Dictionary) -> Dictionary:
	var equip_slot: String = str(cmd.get("equip_slot", "main_hand"))
	var inst: Dictionary = _get_equipped_inst(player_id, equip_slot)
	if inst.is_empty():
		return {"ok": false, "error": "empty_slot"}
	var cur: int = int(inst.get("enhance_level", 0))
	if cur >= 10:
		return {"ok": false, "error": "already_max"}
	var cost: int = 80 * (cur + 1)
	if not WorldState.spend_gold(player_id, cost):
		return {"ok": false, "error": "not_enough_gold"}
	var p: Dictionary = WorldState.get_player(player_id)
	var smith_spec10: String = str(((p.get("life_skills", {}) as Dictionary).get("smithing", {}) as Dictionary).get("spec10", ""))
	var success_rate: float = 1.0
	if cur >= 7:
		if smith_spec10 == "master_smith" and cur < 9:
			success_rate = 1.0
		else:
			success_rate = 0.65 - float(cur - 7) * 0.15
	var ok_roll: bool = bool(cmd.get("force_success", false)) or RngService.roll(&"enhance", success_rate, "%s_%d" % [equip_slot, cur])
	if ok_roll:
		inst["enhance_level"] = cur + 1
		_StatsSystem.recalc(player_id)
	return {"ok": true, "success": ok_roll, "enhance_level": int(inst.get("enhance_level", 0))}


static func _cmd_reforge(player_id: int, cmd: Dictionary) -> Dictionary:
	var equip_slot: String = str(cmd.get("equip_slot", "main_hand"))
	var affix_idx: int = int(cmd.get("affix_idx", 0))
	var inst: Dictionary = _get_equipped_inst(player_id, equip_slot)
	if inst.is_empty():
		return {"ok": false, "error": "empty_slot"}
	if not WorldState.spend_gold(player_id, 100):
		return {"ok": false, "error": "not_enough_gold"}
	var affixes: Array = inst.get("affixes", []) as Array
	var new_list: Array[Dictionary] = _LootSystem.roll_affixes("uncommon", int(inst.get("tier", 1)))
	if new_list.is_empty():
		return {"ok": false, "error": "no_affix_pool"}
	if affixes.is_empty():
		affixes.append(new_list[0])
	else:
		var idx: int = clampi(affix_idx, 0, affixes.size() - 1)
		affixes[idx] = new_list[0]
	inst["affixes"] = affixes
	_StatsSystem.recalc(player_id)
	return {"ok": true, "affix": new_list[0]}


static func _cmd_socket_gem(player_id: int, cmd: Dictionary) -> Dictionary:
	var equip_slot: String = str(cmd.get("equip_slot", "main_hand"))
	var gem_id: String = str(cmd.get("gem_id", ""))
	var inst: Dictionary = _get_equipped_inst(player_id, equip_slot)
	if inst.is_empty():
		return {"ok": false, "error": "empty_slot"}
	var gems: Array = inst.get("gems", []) as Array
	if gems.size() >= int(inst.get("max_gems", 1)):
		return {"ok": false, "error": "no_gem_socket"}
	if not InventorySystem.consume_item(player_id, gem_id, 1):
		return {"ok": false, "error": "missing_gem"}
	gems.append(gem_id)
	inst["gems"] = gems
	_StatsSystem.recalc(player_id)
	return {"ok": true, "gems": gems}


static func _cmd_enchant(player_id: int, cmd: Dictionary) -> Dictionary:
	var equip_slot: String = str(cmd.get("equip_slot", "main_hand"))
	var enchant_id: String = str(cmd.get("enchant_id", "eldritch_edge"))
	var inst: Dictionary = _get_equipped_inst(player_id, equip_slot)
	if inst.is_empty():
		return {"ok": false, "error": "empty_slot"}
	if not InventorySystem.consume_item(player_id, "crop_whisper_pumpkin", 1):
		return {"ok": false, "error": "need_whisper_pumpkin"}
	var estats: Dictionary = {"atk": 8, "skill_dmg_mult": 0.12}
	if enchant_id == "watcher_ward":
		estats = {"def": 6, "sanity_resist": 0.12}
	inst["enchant"] = {"id": enchant_id, "stats": estats}
	_StatsSystem.recalc(player_id)
	return {"ok": true, "enchant": inst["enchant"]}


static func _cmd_reforge_legendary_watcher(player_id: int, _cmd: Dictionary) -> Dictionary:
	var inst: Dictionary = _get_equipped_inst(player_id, "main_hand")
	if inst.is_empty() or str(inst.get("item_id", "")) != "sword_rusty_watcher":
		return {"ok": false, "error": "equip_rusty_watcher"}
	inst["item_id"] = "sword_reforged_watcher"
	inst["rarity"] = "legendary"
	inst["max_gems"] = 2
	_StatsSystem.recalc(player_id)
	return {"ok": true, "item_id": "sword_reforged_watcher"}
