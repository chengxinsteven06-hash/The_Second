extends Node

## 建筑放置升级、加工机器与奇幻动物饲养系统（全部按天结算，低开销）。
class_name BuildingSystem

const ANIMAL_OUTPUTS: Dictionary = {
	"chicken": "egg",
	"sheep": "wool",
	"cow": "milk",
	"greymist_moth": "mist_silk",
	"tame_slime": "slime_gel",
	"night_raven": "raven_trinket",
}


static func register() -> void:
	WorldState.register_command_handler("place_building", _cmd_place_building)
	WorldState.register_command_handler("upgrade_building", _cmd_upgrade_building)
	WorldState.register_command_handler("place_machine", _cmd_place_machine)
	WorldState.register_command_handler("buy_animal", _cmd_buy_animal)
	WorldState.register_day_advance_hook(settle_new_day)


static func settle_new_day() -> void:
	# 1. 动物产出
	var animals: Dictionary = WorldState.world_data.get("animals", {}) as Dictionary
	for aid_var in animals.keys():
		var a: Dictionary = animals[aid_var] as Dictionary
		var atype: String = str(a.get("type", "chicken"))
		var out_item: String = str(ANIMAL_OUTPUTS.get(atype, "egg"))
		InventorySystem.add_item(1, out_item, 1)

	# 2. 加工机器结算
	var machines: Dictionary = WorldState.world_data.get("machines", {}) as Dictionary
	for key_var in machines.keys():
		var m: Dictionary = machines[key_var] as Dictionary
		if bool(m.get("processing", false)):
			var days_left: int = int(m.get("days_left", 1)) - 1
			m["days_left"] = maxi(0, days_left)
			if days_left <= 0:
				m["processing"] = false
				m["ready"] = true
			machines[key_var] = m
			EventBus.machine_changed.emit(str(key_var), m)
	WorldState.world_data["machines"] = machines


static func _cmd_place_building(player_id: int, cmd: Dictionary) -> Dictionary:
	var btype: String = str(cmd.get("building_id", ""))
	var def: Dictionary = Registry.get_building(btype)
	if def.is_empty():
		return {"ok": false, "error": "unknown_building"}
	var gold_cost: int = int(def.get("cost_gold", 0))
	if not WorldState.spend_gold(player_id, gold_cost):
		return {"ok": false, "error": "not_enough_gold"}
	var cost_items: Dictionary = def.get("cost_items", {}) as Dictionary
	for iid_var in cost_items.keys():
		var iid: String = str(iid_var)
		var q: int = int(cost_items[iid_var])
		if InventorySystem.count_item(player_id, iid) < q:
			WorldState.add_gold(player_id, gold_cost)
			return {"ok": false, "error": "missing_material:" + iid}
	for iid_var in cost_items.keys():
		InventorySystem.consume_item(player_id, str(iid_var), int(cost_items[iid_var]))
	var bid: int = WorldState.alloc_building_id()
	var bdata: Dictionary = {
		"id": bid,
		"type": btype,
		"tier": 1,
		"tx": int(cmd.get("tx", 0)),
		"ty": int(cmd.get("ty", 0)),
		"hp": 100,
		"defense": int(def.get("defense", 0)),
	}
	var buildings: Dictionary = WorldState.world_data.get("buildings", {}) as Dictionary
	buildings[str(bid)] = bdata
	WorldState.world_data["buildings"] = buildings
	EventBus.building_changed.emit(bid, bdata)
	return {"ok": true, "building_id": bid, "data": bdata}


static func _cmd_upgrade_building(player_id: int, cmd: Dictionary) -> Dictionary:
	var bid_str: String = str(cmd.get("building_id", ""))
	var buildings: Dictionary = WorldState.world_data.get("buildings", {}) as Dictionary
	if not buildings.has(bid_str):
		return {"ok": false, "error": "building_not_found"}
	var bdata: Dictionary = buildings[bid_str] as Dictionary
	var def: Dictionary = Registry.get_building(str(bdata.get("type", "")))
	var cur_tier: int = int(bdata.get("tier", 1))
	if cur_tier >= int(def.get("max_tier", 3)):
		return {"ok": false, "error": "max_tier"}
	if not WorldState.spend_gold(player_id, 250 * cur_tier):
		return {"ok": false, "error": "not_enough_gold"}
	bdata["tier"] = cur_tier + 1
	bdata["hp"] = 100 * (cur_tier + 1)
	buildings[bid_str] = bdata
	WorldState.world_data["buildings"] = buildings
	EventBus.building_changed.emit(int(bdata.get("id", 0)), bdata)
	return {"ok": true, "tier": cur_tier + 1}


static func _cmd_place_machine(_player_id: int, cmd: Dictionary) -> Dictionary:
	var mtype: String = str(cmd.get("machine_type", "furnace"))
	var key: String = "%d,%d" % [int(cmd.get("tx", 0)), int(cmd.get("ty", 0))]
	var machines: Dictionary = WorldState.world_data.get("machines", {}) as Dictionary
	var mdata: Dictionary = {"type": mtype, "processing": true, "days_left": 1, "ready": false}
	machines[key] = mdata
	WorldState.world_data["machines"] = machines
	EventBus.machine_changed.emit(key, mdata)
	return {"ok": true, "key": key}


static func _cmd_buy_animal(player_id: int, cmd: Dictionary) -> Dictionary:
	var atype: String = str(cmd.get("animal_type", "chicken"))
	if not ANIMAL_OUTPUTS.has(atype):
		return {"ok": false, "error": "unknown_animal"}
	if not WorldState.spend_gold(player_id, 150):
		return {"ok": false, "error": "not_enough_gold"}
	var aid: int = WorldState.alloc_entity_id()
	var animals: Dictionary = WorldState.world_data.get("animals", {}) as Dictionary
	animals[str(aid)] = {"id": aid, "type": atype}
	WorldState.world_data["animals"] = animals
	return {"ok": true, "animal_id": aid, "type": atype}
