extends Node

## 任务与委托系统：支持主线、城镇委托、个人任务与隐藏职业觉醒试炼。
class_name QuestSystem


static func register() -> void:
	WorldState.register_command_handler("accept_quest", _cmd_accept_quest)
	WorldState.register_command_handler("complete_quest", _cmd_complete_quest)


static func accept(player_id: int, quest_id: String) -> bool:
	var qdef: Dictionary = Registry.get_quest(quest_id)
	if qdef.is_empty():
		return false
	var p: Dictionary = WorldState.get_player(player_id)
	var qs: Dictionary = p.get("quests", {}) as Dictionary
	if qs.has(quest_id):
		return false
	qs[quest_id] = {"status": "active", "progress": 0}
	p["quests"] = qs
	EventBus.quest_updated.emit(player_id, quest_id, "active")
	return true


static func record_progress(player_id: int, quest_id: String, amount: int = 1) -> void:
	var p: Dictionary = WorldState.get_player(player_id)
	var qs: Dictionary = p.get("quests", {}) as Dictionary
	if not qs.has(quest_id):
		return
	var st: Dictionary = qs[quest_id] as Dictionary
	if str(st.get("status", "")) != "active":
		return
	st["progress"] = int(st.get("progress", 0)) + amount
	qs[quest_id] = st
	p["quests"] = qs


static func complete(player_id: int, quest_id: String) -> Dictionary:
	var qdef: Dictionary = Registry.get_quest(quest_id)
	if qdef.is_empty():
		return {"ok": false, "error": "unknown_quest"}
	var p: Dictionary = WorldState.get_player(player_id)
	var qs: Dictionary = p.get("quests", {}) as Dictionary
	if not qs.has(quest_id):
		return {"ok": false, "error": "not_accepted"}
	var st: Dictionary = qs[quest_id] as Dictionary
	if str(st.get("status", "")) == "completed":
		return {"ok": false, "error": "already_completed"}

	var goal: Dictionary = qdef.get("goal", {}) as Dictionary
	if str(goal.get("kind", "")) == "deliver_item":
		var item_id: String = str(goal.get("item_id", ""))
		var qty: int = int(goal.get("qty", 1))
		if not InventorySystem.consume_item(player_id, item_id, qty):
			return {"ok": false, "error": "missing_delivery_items"}

	st["status"] = "completed"
	qs[quest_id] = st
	p["quests"] = qs

	var reward_gold: int = int(qdef.get("reward_gold", 0))
	if reward_gold > 0:
		WorldState.add_gold(player_id, reward_gold)
	var reward_items: Dictionary = qdef.get("reward_items", {}) as Dictionary
	for iid_var in reward_items.keys():
		InventorySystem.add_item(player_id, str(iid_var), int(reward_items[iid_var]))
	var reward_relic: String = str(qdef.get("reward_relic", ""))
	if reward_relic != "":
		var comp: Array = p.get("relic_compendium", []) as Array
		if not comp.has(reward_relic):
			comp.append(reward_relic)
			p["relic_compendium"] = comp
		EventBus.relic_changed.emit(player_id)

	if str(qdef.get("type", "")) == "hidden_trial":
		var hcid: String = str(qdef.get("hidden_class", ""))
		if hcid != "":
			var unlocked: Array = p.get("unlocked_hidden_classes", []) as Array
			if not unlocked.has(hcid):
				unlocked.append(hcid)
				p["unlocked_hidden_classes"] = unlocked
			p["class_id"] = hcid
			p["active_omen_class"] = ""
			p["active_omen_days_left"] = 0
			EventBus.hidden_class_unlocked.emit(player_id, hcid)
			EventBus.class_changed.emit(player_id, hcid)

	EventBus.quest_updated.emit(player_id, quest_id, "completed")
	return {"ok": true, "reward_gold": reward_gold}


static func _cmd_accept_quest(player_id: int, cmd: Dictionary) -> Dictionary:
	return {"ok": accept(player_id, str(cmd.get("quest_id", "")))}


static func _cmd_complete_quest(player_id: int, cmd: Dictionary) -> Dictionary:
	return complete(player_id, str(cmd.get("quest_id", "")))
