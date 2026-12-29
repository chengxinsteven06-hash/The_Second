extends Node

## NPC 与商店系统：日程解析（含灰袍旅人周五出现）、买卖（含卡斯珀夜间黑市）、送礼羁绊与同伴邀请。
class_name NpcSystem

const POINTS_PER_HEART: int = 100
const MAX_HEARTS: int = 10


static func register() -> void:
	WorldState.register_command_handler("shop_buy", _cmd_shop_buy)
	WorldState.register_command_handler("shop_sell", _cmd_shop_sell)
	WorldState.register_command_handler("gift_npc", _cmd_gift_npc)
	WorldState.register_command_handler("pray_church", _cmd_pray_church)
	WorldState.register_command_handler("set_companion", _cmd_set_companion)


static func is_npc_present(npc_id: String) -> bool:
	var def: Dictionary = Registry.get_npc(npc_id)
	if def.is_empty():
		return false
	if def.has("weekday_only"):
		return GameClock.get_weekday() == int(def.get("weekday_only", 4))
	return true


static func get_npcs_in_zone(zone_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for npc_id_var in Registry.npcs.keys():
		var npc_id: String = str(npc_id_var)
		if not is_npc_present(npc_id):
			continue
		var def: Dictionary = Registry.get_npc(npc_id)
		if str(def.get("zone", "town")) == zone_id:
			var copy_d: Dictionary = def.duplicate(true)
			copy_d["id"] = npc_id
			out.append(copy_d)
	return out


static func get_bond_hearts(player_id: int, npc_id: String) -> int:
	var p: Dictionary = WorldState.get_player(player_id)
	var bonds: Dictionary = p.get("npc_bonds", {}) as Dictionary
	return mini(MAX_HEARTS, int(bonds.get(npc_id, 0)) / POINTS_PER_HEART)


static func add_bond(player_id: int, npc_id: String, points: int) -> void:
	var p: Dictionary = WorldState.get_player(player_id)
	var bonds: Dictionary = p.get("npc_bonds", {}) as Dictionary
	var relics: Array = p.get("relics", []) as Array
	var actual: int = points
	if actual > 0 and relics.has("nameless_mask"):
		actual = int(round(float(actual) * 0.5))
	var updated: int = clampi(int(bonds.get(npc_id, 0)) + actual, 0, MAX_HEARTS * POINTS_PER_HEART)
	bonds[npc_id] = updated
	p["npc_bonds"] = bonds
	EventBus.npc_bond_changed.emit(player_id, npc_id, updated, updated / POINTS_PER_HEART)


static func check_dialogue_condition(player_id: int, condition: String) -> bool:
	if condition == "":
		return true
	var p: Dictionary = WorldState.get_player(player_id)
	if condition == "is_night":
		return GameClock.is_night()
	if condition == "low_sanity":
		return float(p.get("sanity", 100.0)) < 30.0
	if condition.begins_with("bond_at_least:"):
		var parts: PackedStringArray = condition.split(":")
		if parts.size() >= 3:
			return get_bond_hearts(player_id, parts[1]) >= parts[2].to_int()
	return true


static func _cmd_shop_buy(player_id: int, cmd: Dictionary) -> Dictionary:
	var npc_id: String = str(cmd.get("npc_id", ""))
	var item_id: String = str(cmd.get("item_id", ""))
	var qty: int = maxi(1, int(cmd.get("qty", 1)))
	if not is_npc_present(npc_id):
		return {"ok": false, "error": "npc_absent"}
	var ndef: Dictionary = Registry.get_npc(npc_id)
	var shop: Array = ndef.get("shop", []) as Array
	if not shop.has(item_id):
		return {"ok": false, "error": "item_not_sold"}
	var idef: Dictionary = Registry.get_item(item_id)
	var price: int = int(idef.get("buy_price", 0)) * qty
	if price <= 0 or not WorldState.spend_gold(player_id, price):
		return {"ok": false, "error": "not_enough_gold"}
	InventorySystem.add_item(player_id, item_id, qty)
	return {"ok": true, "spent": price, "item_id": item_id, "qty": qty}


static func _cmd_shop_sell(player_id: int, cmd: Dictionary) -> Dictionary:
	var npc_id: String = str(cmd.get("npc_id", ""))
	var slot_index: int = int(cmd.get("slot_index", -1))
	var qty: int = maxi(1, int(cmd.get("qty", 1)))
	var removed: Dictionary = InventorySystem.remove_at_slot(player_id, slot_index, qty)
	if removed.is_empty():
		return {"ok": false, "error": "empty_slot"}
	var item_id: String = str(removed.get("item_id", ""))
	var idef: Dictionary = Registry.get_item(item_id)
	var ndef: Dictionary = Registry.get_npc(npc_id)
	var unit_price: int = int(idef.get("sell_price", 5))
	var tags: Array = idef.get("tags", []) as Array
	if bool(ndef.get("buys_forbidden_at_night", false)) and GameClock.is_night() and tags.has("forbidden"):
		unit_price = int(round(float(unit_price) * 1.5))
	var earned: int = unit_price * int(removed.get("qty", 1))
	WorldState.add_gold(player_id, earned)
	return {"ok": true, "earned": earned}


static func _cmd_gift_npc(player_id: int, cmd: Dictionary) -> Dictionary:
	var npc_id: String = str(cmd.get("npc_id", ""))
	var slot_index: int = int(cmd.get("slot_index", -1))
	var p: Dictionary = WorldState.get_player(player_id)
	var gifted: Dictionary = p.get("npc_gifted_today", {}) as Dictionary
	if bool(gifted.get(npc_id, false)):
		return {"ok": false, "error": "already_gifted_today"}
	var removed: Dictionary = InventorySystem.remove_at_slot(player_id, slot_index, 1)
	if removed.is_empty():
		return {"ok": false, "error": "empty_slot"}
	var ndef: Dictionary = Registry.get_npc(npc_id)
	var favs: Array = ndef.get("favorite_gifts", []) as Array
	var gain: int = 80 if favs.has(str(removed.get("item_id", ""))) else 35
	gifted[npc_id] = true
	p["npc_gifted_today"] = gifted
	add_bond(player_id, npc_id, gain)
	return {"ok": true, "gain": gain, "hearts": get_bond_hearts(player_id, npc_id)}


static func _cmd_pray_church(player_id: int, _cmd: Dictionary) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	p["sanity"] = float(p.get("max_sanity", 100.0))
	EventBus.sanity_changed.emit(player_id, float(p["sanity"]), "lucid")
	EventBus.player_updated.emit(player_id, p)
	return {"ok": true, "sanity": p["sanity"]}


static func _cmd_set_companion(player_id: int, cmd: Dictionary) -> Dictionary:
	var npc_id: String = str(cmd.get("npc_id", ""))
	if npc_id == "":
		WorldState.get_player(player_id)["companion_npc"] = ""
		return {"ok": true, "companion": ""}
	var ndef: Dictionary = Registry.get_npc(npc_id)
	if not bool(ndef.get("companion", false)):
		return {"ok": false, "error": "not_a_companion"}
	if get_bond_hearts(player_id, npc_id) < 2:
		return {"ok": false, "error": "bond_too_low"}
	WorldState.get_player(player_id)["companion_npc"] = npc_id
	return {"ok": true, "companion": npc_id}
