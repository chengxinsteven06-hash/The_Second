extends Node

## 血月之夜塔防结算系统（每季第 28 天）：支持手动迎战与“加固模式”自动结算，完好防守可触发旧日守望者隐藏职业。
class_name BloodMoonSystem

const _HiddenClassSystem = preload("res://src/core/hidden_class_system.gd")
const _RelicSystem = preload("res://src/core/relic_system.gd")


static func register() -> void:
	WorldState.register_command_handler("trigger_blood_moon", _cmd_trigger_blood_moon)


static func _cmd_trigger_blood_moon(player_id: int, cmd: Dictionary) -> Dictionary:
	var auto_resolve: bool = bool(cmd.get("auto_resolve", false))
	var buildings: Dictionary = WorldState.world_data.get("buildings", {}) as Dictionary
	var total_defense: int = 0
	var def_count: int = 0
	for k_var in buildings.keys():
		var b: Dictionary = buildings[k_var] as Dictionary
		var d: int = int(b.get("defense", 0))
		if d > 0:
			total_defense += d * int(b.get("tier", 1))
			def_count += 1

	WorldState.world_data["blood_moon_active"] = true
	EventBus.blood_moon_started.emit(3)

	var threat: float = 60.0 + float(GameClock.get_total_days()) * 0.5
	var intact_ratio: float = clampf((float(total_defense) + (0.0 if auto_resolve else 40.0)) / maxf(1.0, threat), 0.25, 1.0)
	var all_intact: bool = (intact_ratio >= 0.99)
	var reward_tier: String = "S" if all_intact else ("A" if intact_ratio >= 0.7 else "B")
	var reward_gold: int = 600 if all_intact else (350 if intact_ratio >= 0.7 else 150)
	if auto_resolve:
		reward_gold = int(round(float(reward_gold) * 0.65))
	WorldState.add_gold(player_id, reward_gold)
	InventorySystem.add_item(player_id, "seed_whisper_pumpkin", 2)
	if all_intact:
		_RelicSystem.grant_relic(player_id, "harvest_heart")

	var omen_hc: String = ""
	if all_intact:
		omen_hc = _HiddenClassSystem.roll_event(player_id, "survive_blood_moon", {"all_defenses_intact": true})

	WorldState.world_data["blood_moon_active"] = false
	EventBus.blood_moon_ended.emit(intact_ratio, reward_tier)
	return {
		"ok": true,
		"auto_resolve": auto_resolve,
		"defense_count": def_count,
		"intact_ratio": intact_ratio,
		"reward_tier": reward_tier,
		"reward_gold": reward_gold,
		"omen": omen_hc,
	}
