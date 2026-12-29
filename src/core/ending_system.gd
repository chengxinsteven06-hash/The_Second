extends Node

## 三结局系统：重铸封印、成为容器、迎接苏醒（解锁梦境模式 NG+），通关后均可继续游玩。
class_name EndingSystem

const _StatsSystem = preload("res://src/core/stats_system.gd")


static func register() -> void:
	WorldState.register_command_handler("trigger_ending", _cmd_trigger_ending)


static func all_seals_unlocked() -> bool:
	var seals: Dictionary = WorldState.world_data.get("seals", {}) as Dictionary
	for k in ["east_forest", "south_coast", "west_ruins", "north_frost"]:
		if not bool(seals.get(k, false)):
			return false
	return true


static func _cmd_trigger_ending(player_id: int, cmd: Dictionary) -> Dictionary:
	var ending_id: String = str(cmd.get("ending_id", ""))
	if not Registry.endings.has(ending_id):
		return {"ok": false, "error": "unknown_ending"}
	var p: Dictionary = WorldState.get_player(player_id)
	match ending_id:
		"reforge_seal":
			if not all_seals_unlocked():
				return {"ok": false, "error": "seals_incomplete"}
		"become_vessel":
			if not all_seals_unlocked():
				return {"ok": false, "error": "seals_incomplete"}
			var sr: float = float((p.get("stats", {}) as Dictionary).get("sanity_resist", 0.0))
			if sr < 0.2 and str(p.get("class_id", "")) != "old_watcher":
				return {"ok": false, "error": "need_sanity_resist"}
			p["vessel_blessing"] = true
			_StatsSystem.recalc(player_id)
		"embrace_awakening":
			var unlocked: Array = p.get("unlocked_hidden_classes", []) as Array
			var favor: int = int(WorldState.world_data.get("cult_favor", 0))
			if favor < 50 and not unlocked.has("faceless"):
				return {"ok": false, "error": "need_cult_or_faceless"}
			WorldState.world_data["ng_plus_dream"] = true
	WorldState.world_data["ending_reached"] = ending_id
	EventBus.ending_triggered.emit(ending_id)
	return {"ok": true, "ending_id": ending_id, "can_continue": true}
