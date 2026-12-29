extends Node

## 遗物栏（2–5 格）、遗物图鉴与系列收集奖励系统。
class_name RelicSystem

const _StatsSystem = preload("res://src/core/stats_system.gd")


static func register() -> void:
	WorldState.register_command_handler("grant_relic", _cmd_grant_relic)
	WorldState.register_command_handler("equip_relic", _cmd_equip_relic)
	WorldState.register_command_handler("unequip_relic", _cmd_unequip_relic)
	WorldState.register_command_handler("unlock_relic_slot", _cmd_unlock_relic_slot)


static func grant_relic(player_id: int, relic_id: String) -> bool:
	if Registry.get_relic(relic_id).is_empty():
		return false
	var p: Dictionary = WorldState.get_player(player_id)
	var comp: Array = p.get("relic_compendium", []) as Array
	if not comp.has(relic_id):
		comp.append(relic_id)
		p["relic_compendium"] = comp
	EventBus.relic_changed.emit(player_id)
	return true


static func is_series_complete(player_id: int, series_id: String) -> bool:
	var p: Dictionary = WorldState.get_player(player_id)
	var comp: Array = p.get("relic_compendium", []) as Array
	var count: int = 0
	for rid_var in Registry.relics.keys():
		var rdef: Dictionary = Registry.get_relic(str(rid_var))
		if str(rdef.get("series", "")) == series_id:
			count += 1
			if not comp.has(str(rid_var)):
				return false
	return count > 0


static func _cmd_grant_relic(player_id: int, cmd: Dictionary) -> Dictionary:
	return {"ok": grant_relic(player_id, str(cmd.get("relic_id", "")))}


static func _cmd_equip_relic(player_id: int, cmd: Dictionary) -> Dictionary:
	var relic_id: String = str(cmd.get("relic_id", ""))
	var p: Dictionary = WorldState.get_player(player_id)
	var comp: Array = p.get("relic_compendium", []) as Array
	if not comp.has(relic_id):
		return {"ok": false, "error": "relic_not_owned"}
	var relics: Array = p.get("relics", []) as Array
	if relics.has(relic_id):
		return {"ok": true, "already_equipped": true}
	if relics.size() >= int(p.get("relic_slots", 2)):
		return {"ok": false, "error": "relic_slots_full"}
	relics.append(relic_id)
	p["relics"] = relics
	_StatsSystem.recalc(player_id)
	EventBus.relic_changed.emit(player_id)
	return {"ok": true, "relics": relics}


static func _cmd_unequip_relic(player_id: int, cmd: Dictionary) -> Dictionary:
	var relic_id: String = str(cmd.get("relic_id", ""))
	var p: Dictionary = WorldState.get_player(player_id)
	var relics: Array = p.get("relics", []) as Array
	relics.erase(relic_id)
	p["relics"] = relics
	_StatsSystem.recalc(player_id)
	EventBus.relic_changed.emit(player_id)
	return {"ok": true, "relics": relics}


static func _cmd_unlock_relic_slot(player_id: int, _cmd: Dictionary) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var slots: int = int(p.get("relic_slots", 2))
	if slots >= 5:
		return {"ok": false, "error": "max_slots"}
	if not WorldState.spend_gold(player_id, 600 * (slots - 1)):
		return {"ok": false, "error": "not_enough_gold"}
	p["relic_slots"] = slots + 1
	EventBus.relic_changed.emit(player_id)
	return {"ok": true, "relic_slots": slots + 1}
