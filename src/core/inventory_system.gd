extends Node

## 背包与快捷栏核心逻辑（纯数据操作，不依赖节点树）。
class_name InventorySystem

const DEFAULT_MAX_SIZE: int = 15
const MAX_EXPANDED_SIZE: int = 36
const HOTBAR_SIZE: int = 10


static func register() -> void:
	WorldState.register_command_handler("add_item", _cmd_add_item)
	WorldState.register_command_handler("remove_item", _cmd_remove_item)
	WorldState.register_command_handler("select_hotbar", _cmd_select_hotbar)
	WorldState.register_command_handler("expand_inventory", _cmd_expand_inventory)


static func is_stackable(item_id: String) -> bool:
	var def: Dictionary = Registry.get_item(item_id)
	var t: String = str(def.get("type", "material"))
	if t in ["weapon", "armor", "accessory", "tool"]:
		return false
	return true


static func add_item(player_id: int, item_id: String, qty: int = 1, extra: Dictionary = {}) -> bool:
	if qty <= 0 or item_id == "":
		return false
	var p: Dictionary = WorldState.get_player(player_id)
	var inv: Array = p.get("inventory", []) as Array
	var max_size: int = int(p.get("inventory_size", DEFAULT_MAX_SIZE))
	var quality: int = int(extra.get("quality", 0))
	var stackable: bool = is_stackable(item_id) and extra.is_empty() or (is_stackable(item_id) and extra.size() == 1 and extra.has("quality"))

	if stackable:
		for slot_var in inv:
			var slot: Dictionary = slot_var as Dictionary
			if str(slot.get("item_id", "")) == item_id and int(slot.get("quality", 0)) == quality:
				slot["qty"] = int(slot.get("qty", 0)) + qty
				p["inventory"] = inv
				EventBus.inventory_changed.emit(player_id)
				return true

	if stackable:
		if inv.size() >= max_size:
			return false
		var entry: Dictionary = {"item_id": item_id, "qty": qty, "quality": quality}
		inv.append(entry)
		p["inventory"] = inv
		EventBus.inventory_changed.emit(player_id)
		return true

	var added_any: bool = false
	for i in range(qty):
		if inv.size() >= max_size:
			break
		var inst: Dictionary = extra.duplicate(true)
		inst["item_id"] = item_id
		inst["qty"] = 1
		inst["quality"] = quality
		if not inst.has("uid"):
			inst["uid"] = WorldState.alloc_entity_id()
		inv.append(inst)
		added_any = true
	p["inventory"] = inv
	if added_any:
		EventBus.inventory_changed.emit(player_id)
	return added_any


static func count_item(player_id: int, item_id: String) -> int:
	var p: Dictionary = WorldState.get_player(player_id)
	var inv: Array = p.get("inventory", []) as Array
	var total: int = 0
	for slot_var in inv:
		var slot: Dictionary = slot_var as Dictionary
		if str(slot.get("item_id", "")) == item_id:
			total += int(slot.get("qty", 0))
	return total


static func consume_item(player_id: int, item_id: String, qty: int) -> bool:
	if qty <= 0:
		return true
	if count_item(player_id, item_id) < qty:
		return false
	var p: Dictionary = WorldState.get_player(player_id)
	var inv: Array = p.get("inventory", []) as Array
	var remaining: int = qty
	var i: int = inv.size() - 1
	while i >= 0 and remaining > 0:
		var slot: Dictionary = inv[i] as Dictionary
		if str(slot.get("item_id", "")) == item_id:
			var have: int = int(slot.get("qty", 0))
			if have <= remaining:
				remaining -= have
				inv.remove_at(i)
			else:
				slot["qty"] = have - remaining
				remaining = 0
		i -= 1
	p["inventory"] = inv
	EventBus.inventory_changed.emit(player_id)
	return true


static func remove_at_slot(player_id: int, slot_index: int, qty: int = 1) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var inv: Array = p.get("inventory", []) as Array
	if slot_index < 0 or slot_index >= inv.size() or qty <= 0:
		return {}
	var slot: Dictionary = (inv[slot_index] as Dictionary).duplicate(true)
	var have: int = int(slot.get("qty", 0))
	var take: int = mini(have, qty)
	if take >= have:
		inv.remove_at(slot_index)
	else:
		(inv[slot_index] as Dictionary)["qty"] = have - take
	slot["qty"] = take
	p["inventory"] = inv
	EventBus.inventory_changed.emit(player_id)
	return slot


static func get_selected_slot(player_id: int) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var inv: Array = p.get("inventory", []) as Array
	var idx: int = int(p.get("hotbar_index", 0))
	if idx < 0 or idx >= inv.size():
		return {}
	return inv[idx] as Dictionary


static func grant_starter_kit(player_id: int) -> void:
	var p: Dictionary = WorldState.get_player(player_id)
	var inv: Array = p.get("inventory", []) as Array
	if not inv.is_empty():
		return
	add_item(player_id, "tool_hoe", 1)
	add_item(player_id, "tool_watering_can", 1)
	add_item(player_id, "tool_scythe", 1)
	add_item(player_id, "tool_axe", 1)
	add_item(player_id, "tool_pickaxe", 1)
	add_item(player_id, "seed_ash_wheat", 8)
	add_item(player_id, "seed_moon_radish", 4)
	add_item(player_id, "purification_salt", 10)
	add_item(player_id, "sword_rusty_watcher", 1)


static func _cmd_add_item(player_id: int, cmd: Dictionary) -> Dictionary:
	var ok: bool = add_item(
		player_id,
		str(cmd.get("item_id", "")),
		int(cmd.get("qty", 1)),
		cmd.get("extra", {}) as Dictionary
	)
	return {"ok": ok}


static func _cmd_remove_item(player_id: int, cmd: Dictionary) -> Dictionary:
	var ok: bool = consume_item(player_id, str(cmd.get("item_id", "")), int(cmd.get("qty", 1)))
	return {"ok": ok}


static func _cmd_select_hotbar(player_id: int, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var idx: int = clampi(int(cmd.get("slot_index", 0)), 0, HOTBAR_SIZE - 1)
	p["hotbar_index"] = idx
	EventBus.hotbar_selection_changed.emit(player_id, idx)
	return {"ok": true, "slot_index": idx}


static func _cmd_expand_inventory(player_id: int, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var target: int = mini(MAX_EXPANDED_SIZE, int(cmd.get("size", 24)))
	if target <= int(p.get("inventory_size", DEFAULT_MAX_SIZE)):
		return {"ok": false, "error": "already_expanded"}
	var cost: int = int(cmd.get("cost", 1500))
	if not WorldState.spend_gold(player_id, cost):
		return {"ok": false, "error": "not_enough_gold"}
	p["inventory_size"] = target
	EventBus.inventory_changed.emit(player_id)
	return {"ok": true, "inventory_size": target}
