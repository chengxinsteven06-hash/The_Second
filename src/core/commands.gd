extends Node

## 基础指令构造器：所有修改游戏状态的操作都必须构造为纯 Dictionary 指令提交至 Net.submit()。
class_name Commands


static func move(x: float, y: float, fx: float = 0.0, fy: float = 1.0, sprint: bool = false, dt: float = 0.0) -> Dictionary:
	return {
		"type": "move",
		"x": x,
		"y": y,
		"facing_x": fx,
		"facing_y": fy,
		"sprint": sprint,
		"dt": dt,
	}


static func change_zone(zone_id: String, floor_num: int = 0, x: float = 240.0, y: float = 150.0) -> Dictionary:
	return {
		"type": "change_zone",
		"zone_id": zone_id,
		"floor": floor_num,
		"x": x,
		"y": y,
	}


static func request_sleep() -> Dictionary:
	return {"type": "request_sleep"}


static func cancel_sleep() -> Dictionary:
	return {"type": "cancel_sleep"}


static func pass_out(reason: String = "late") -> Dictionary:
	return {"type": "pass_out", "reason": reason}


static func inspect_seal() -> Dictionary:
	return {"type": "inspect_seal"}


static func add_item(item_id: String, qty: int = 1, extra: Dictionary = {}) -> Dictionary:
	return {"type": "add_item", "item_id": item_id, "qty": qty, "extra": extra}


static func use_tool(tool_id: String, tx: int, ty: int) -> Dictionary:
	return {"type": "use_tool", "tool_id": tool_id, "tx": tx, "ty": ty}


static func plant(tx: int, ty: int, seed_id: String) -> Dictionary:
	return {"type": "plant", "tx": tx, "ty": ty, "seed_id": seed_id}


static func harvest(tx: int, ty: int) -> Dictionary:
	return {"type": "harvest", "tx": tx, "ty": ty}


static func ship_item(slot_index: int, qty: int = 1) -> Dictionary:
	return {"type": "ship_item", "slot_index": slot_index, "qty": qty}


static func purify_soil(tx: int, ty: int) -> Dictionary:
	return {"type": "purify_soil", "tx": tx, "ty": ty}


static func place_farm_object(obj_id: String, tx: int, ty: int) -> Dictionary:
	return {"type": "place_farm_object", "obj_id": obj_id, "tx": tx, "ty": ty}


static func shop_buy(npc_id: String, item_id: String, qty: int = 1) -> Dictionary:
	return {"type": "shop_buy", "npc_id": npc_id, "item_id": item_id, "qty": qty}


static func shop_sell(npc_id: String, slot_index: int, qty: int = 1) -> Dictionary:
	return {"type": "shop_sell", "npc_id": npc_id, "slot_index": slot_index, "qty": qty}


static func gift_npc(npc_id: String, slot_index: int) -> Dictionary:
	return {"type": "gift_npc", "npc_id": npc_id, "slot_index": slot_index}


static func accept_quest(quest_id: String) -> Dictionary:
	return {"type": "accept_quest", "quest_id": quest_id}


static func complete_quest(quest_id: String) -> Dictionary:
	return {"type": "complete_quest", "quest_id": quest_id}


static func select_class(class_id: String) -> Dictionary:
	return {"type": "select_class", "class_id": class_id}


static func advance_class(target_class_id: String) -> Dictionary:
	return {"type": "advance_class", "target_class_id": target_class_id}


static func respec_class(new_base_class_id: String) -> Dictionary:
	return {"type": "respec_class", "new_base_class_id": new_base_class_id}


static func switch_hidden_class(hidden_class_id: String) -> Dictionary:
	return {"type": "switch_hidden_class", "hidden_class_id": hidden_class_id}


static func allocate_talent(node_id: String) -> Dictionary:
	return {"type": "allocate_talent", "node_id": node_id}


static func equip_skill(slot_idx: int, skill_id: String) -> Dictionary:
	return {"type": "equip_skill", "slot_idx": slot_idx, "skill_id": skill_id}


static func attack(dir_x: float, dir_y: float) -> Dictionary:
	return {"type": "attack", "dir_x": dir_x, "dir_y": dir_y}


static func cast_skill(slot_idx: int, dir_x: float, dir_y: float) -> Dictionary:
	return {"type": "cast_skill", "slot_idx": slot_idx, "dir_x": dir_x, "dir_y": dir_y}


static func equip_item(slot_index: int, equip_slot: String) -> Dictionary:
	return {"type": "equip_item", "slot_index": slot_index, "equip_slot": equip_slot}


static func enhance_item(equip_slot: String) -> Dictionary:
	return {"type": "enhance_item", "equip_slot": equip_slot}


static func reforge_item(equip_slot: String, affix_idx: int = 0) -> Dictionary:
	return {"type": "reforge_item", "equip_slot": equip_slot, "affix_idx": affix_idx}


static func socket_gem(equip_slot: String, gem_id: String) -> Dictionary:
	return {"type": "socket_gem", "equip_slot": equip_slot, "gem_id": gem_id}


static func enchant_item(equip_slot: String, enchant_id: String) -> Dictionary:
	return {"type": "enchant_item", "equip_slot": equip_slot, "enchant_id": enchant_id}


static func equip_relic(relic_id: String) -> Dictionary:
	return {"type": "equip_relic", "relic_id": relic_id}


static func socket_rune(skill_id: String, rune_id: String) -> Dictionary:
	return {"type": "socket_rune", "skill_id": skill_id, "rune_id": rune_id}


static func craft_recipe(recipe_id: String) -> Dictionary:
	return {"type": "craft_recipe", "recipe_id": recipe_id}


static func place_building(building_id: String, tx: int, ty: int) -> Dictionary:
	return {"type": "place_building", "building_id": building_id, "tx": tx, "ty": ty}


static func upgrade_building(bid: int) -> Dictionary:
	return {"type": "upgrade_building", "building_id": bid}


static func trigger_blood_moon(auto_resolve: bool = false) -> Dictionary:
	return {"type": "trigger_blood_moon", "auto_resolve": auto_resolve}


static func trigger_ending(ending_id: String) -> Dictionary:
	return {"type": "trigger_ending", "ending_id": ending_id}
