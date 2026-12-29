extends Node

## 隐藏职业觉醒系统：判定概率加成、征兆值保底、觉醒道具与试炼任务接取。
class_name HiddenClassSystem

const _CombatSystem = preload("res://src/core/combat_system.gd")
const _QuestSystem = preload("res://src/core/quest_system.gd")

const OMEN_ITEMS: Dictionary = {
	"blood_pact_blade": "omen_blood_pact",
	"astral_hunter": "omen_astral_hunter",
	"forbidden_whisperer": "omen_forbidden_whisperer",
	"old_watcher": "omen_old_watcher",
	"flesh_shaper": "omen_flesh_shaper",
	"faceless": "omen_faceless",
}


static func register() -> void:
	_CombatSystem.register_on_kill_hook(_on_monster_killed)


static func _on_monster_killed(player_id: int, _mid: String, is_elite: bool, _is_boss: bool, zone_id: String, floor_num: int) -> void:
	var ctx: Dictionary = {"is_elite": is_elite, "zone_id": zone_id, "floor": floor_num}
	if is_elite:
		roll_event(player_id, "kill_elite", ctx)
	roll_event(player_id, "kill_monster", ctx)


static func compute_chance(player: Dictionary, hc_def: Dictionary) -> float:
	var chance: float = float(hc_def.get("base_chance", 0.005))
	var luck: float = float((player.get("stats", {}) as Dictionary).get("luck", 5.0))
	chance *= pow(1.1, luck / 10.0)
	if float(player.get("sanity", 100.0)) < 30.0:
		chance *= 1.5
	var relics: Array = player.get("relics", []) as Array
	if relics.has("nameless_mask"):
		chance *= 2.0
	return minf(chance, 1.0)


static func _condition_met(player: Dictionary, condition: String, ctx: Dictionary) -> bool:
	if condition == "" or condition == "always":
		return true
	if condition.begins_with("hp_ratio_below:"):
		var threshold: float = condition.split(":")[1].to_float()
		var ratio: float = float(player.get("hp", 100)) / maxf(1.0, float(player.get("max_hp", 100)))
		return ratio <= threshold
	if condition.begins_with("sanity_below:"):
		var threshold_s: float = condition.split(":")[1].to_float()
		return float(player.get("sanity", 100.0)) < threshold_s
	if condition == "clear_night_outdoors":
		var zone_id: String = str(ctx.get("zone_id", player.get("zone_id", "farm")))
		var outdoors: bool = zone_id in ["farm", "town", "forest", "coast"]
		return GameClock.weather == "clear" and GameClock.minute_of_day >= 1320 and outdoors
	if condition == "abyss_depth_30":
		return str(ctx.get("zone_id", "")) == "abyss" and int(ctx.get("floor", 0)) >= 30
	if condition == "all_defenses_intact":
		return bool(ctx.get("all_defenses_intact", false))
	return false


static func roll_event(player_id: int, event_name: String, ctx: Dictionary = {}) -> String:
	var p: Dictionary = WorldState.get_player(player_id)
	var base_cid: String = str(p.get("base_class_id", p.get("class_id", "")))
	var candidates: Array[Dictionary] = Registry.hidden_classes_for(base_cid, event_name)
	var unlocked: Array = p.get("unlocked_hidden_classes", []) as Array
	var omen_map: Dictionary = p.get("omen", {}) as Dictionary

	for hc in candidates:
		var hcid: String = str(hc.get("id", ""))
		if unlocked.has(hcid):
			continue
		var trigger: Dictionary = hc.get("trigger", {}) as Dictionary
		if not _condition_met(p, str(trigger.get("condition", "")), ctx):
			continue
		var chance: float = compute_chance(p, hc)
		var pity: int = maxi(1, int(hc.get("pity", 150)))
		var cur_omen: int = int(omen_map.get(hcid, 0))
		var forced: bool = (cur_omen + 1 >= pity)
		if forced or RngService.roll(&"hidden_class", chance, "%s_%d" % [hcid, cur_omen]):
			omen_map[hcid] = 0
			p["omen"] = omen_map
			p["active_omen_class"] = hcid
			p["active_omen_days_left"] = 7
			var omen_item: String = str(OMEN_ITEMS.get(hcid, ""))
			if omen_item != "":
				InventorySystem.add_item(player_id, omen_item, 1)
			var trial_q: String = str(hc.get("trial_quest", ""))
			if trial_q != "":
				_QuestSystem.accept(player_id, trial_q)
			var text: String = str(hc.get("omen_text", "你感到某种东西在注视你……"))
			EventBus.hidden_class_omen.emit(player_id, hcid, text)
			EventBus.player_updated.emit(player_id, p)
			return hcid
		else:
			omen_map[hcid] = cur_omen + 1
			p["omen"] = omen_map
	return ""


static func get_vague_omen_hint(player_id: int) -> String:
	var p: Dictionary = WorldState.get_player(player_id)
	var active: String = str(p.get("active_omen_class", ""))
	if active != "":
		var def: Dictionary = Registry.get_class_def(active)
		return "【觉醒征兆】%s（剩余 %d 天完成试炼）" % [str(def.get("omen_text", "命运的丝线正在颤动……")), int(p.get("active_omen_days_left", 0))]
	var omen_map: Dictionary = p.get("omen", {}) as Dictionary
	var max_ratio: float = 0.0
	for cid_var in omen_map.keys():
		var cid: String = str(cid_var)
		var def_o: Dictionary = Registry.get_class_def(cid)
		var pity: float = maxf(1.0, float(def_o.get("pity", 150)))
		max_ratio = maxf(max_ratio, float(omen_map[cid_var]) / pity)
	if max_ratio >= 0.7:
		return "你感到某种不可名状的目光正死死锁定着你……"
	if max_ratio >= 0.35:
		return "空气中隐约传来低沉的回响，似乎有什么在回应你的力量。"
	return "你的命运线平静无波。"
