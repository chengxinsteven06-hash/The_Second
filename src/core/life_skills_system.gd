extends Node

## 生活技能（Lv1-10 + Lv5/Lv10 专精）、制作/炼金/异种药剂（触发血肉塑形师）与简化钓鱼系统。
class_name LifeSkillsSystem

const _HiddenClassSystem = preload("res://src/core/hidden_class_system.gd")
const _RelicSystem = preload("res://src/core/relic_system.gd")


static func register() -> void:
	WorldState.register_command_handler("add_life_xp", _cmd_add_life_xp)
	WorldState.register_command_handler("choose_life_spec", _cmd_choose_life_spec)
	WorldState.register_command_handler("craft_recipe", _cmd_craft_recipe)
	WorldState.register_command_handler("catch_fish", _cmd_catch_fish)


static func add_xp(player_id: int, skill_id: String, amount: int) -> int:
	var p: Dictionary = WorldState.get_player(player_id)
	var ls: Dictionary = p.get("life_skills", {}) as Dictionary
	if not ls.has(skill_id):
		return 0
	var s: Dictionary = ls[skill_id] as Dictionary
	var lvl: int = int(s.get("level", 1))
	var xp: int = int(s.get("xp", 0)) + amount
	while lvl < 10 and xp >= lvl * 40:
		xp -= lvl * 40
		lvl += 1
		EventBus.life_skill_changed.emit(player_id, skill_id, lvl)
	s["level"] = lvl
	s["xp"] = xp
	ls[skill_id] = s
	p["life_skills"] = ls
	return lvl


static func _cmd_add_life_xp(player_id: int, cmd: Dictionary) -> Dictionary:
	var lvl: int = add_xp(player_id, str(cmd.get("skill_id", "farming")), int(cmd.get("amount", 20)))
	return {"ok": lvl > 0, "level": lvl}


static func _cmd_choose_life_spec(player_id: int, cmd: Dictionary) -> Dictionary:
	var skill_id: String = str(cmd.get("skill_id", ""))
	var tier: int = int(cmd.get("tier", 5))
	var spec: String = str(cmd.get("spec", ""))
	var p: Dictionary = WorldState.get_player(player_id)
	var ls: Dictionary = p.get("life_skills", {}) as Dictionary
	if not ls.has(skill_id):
		return {"ok": false, "error": "unknown_skill"}
	var s: Dictionary = ls[skill_id] as Dictionary
	if int(s.get("level", 1)) < tier:
		return {"ok": false, "error": "level_too_low"}
	s["spec5" if tier == 5 else "spec10"] = spec
	ls[skill_id] = s
	p["life_skills"] = ls
	return {"ok": true, "skill_id": skill_id, "spec": spec}


static func _cmd_craft_recipe(player_id: int, cmd: Dictionary) -> Dictionary:
	var recipe_id: String = str(cmd.get("recipe_id", ""))
	var rdef: Dictionary = Registry.get_recipe(recipe_id)
	if rdef.is_empty():
		return {"ok": false, "error": "unknown_recipe"}
	var ings: Dictionary = rdef.get("ingredients", {}) as Dictionary
	for iid_var in ings.keys():
		if InventorySystem.count_item(player_id, str(iid_var)) < int(ings[iid_var]):
			return {"ok": false, "error": "missing_ingredient:" + str(iid_var)}
	for iid_var in ings.keys():
		InventorySystem.consume_item(player_id, str(iid_var), int(ings[iid_var]))
	var out_item: String = str(rdef.get("output", ""))
	var out_qty: int = int(rdef.get("qty", 1))
	InventorySystem.add_item(player_id, out_item, out_qty)
	add_xp(player_id, str(rdef.get("skill", "cooking")), int(rdef.get("xp", 15)))
	var omen_hc: String = ""
	if bool(rdef.get("eldritch", false)):
		omen_hc = _HiddenClassSystem.roll_event(player_id, "craft_eldritch_potion", {})
	return {"ok": true, "output": out_item, "qty": out_qty, "omen": omen_hc}


static func _cmd_catch_fish(player_id: int, _cmd: Dictionary) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var is_abyss: bool = str(p.get("zone_id", "")) in ["coast", "abyss"] and GameClock.is_night()
	var fish_id: String = "fish_abyss_eel" if is_abyss else "fish_silver_carp"
	InventorySystem.add_item(player_id, fish_id, 1)
	var lvl: int = add_xp(player_id, "fishing", 25)
	var fishing_spec: String = str(((p.get("life_skills", {}) as Dictionary).get("fishing", {}) as Dictionary).get("spec10", ""))
	if fishing_spec == "deep_angler" and RngService.roll(&"fish_relic", 0.15, str(GameClock.minute_of_day)):
		_RelicSystem.grant_relic(player_id, "drowned_bell")
	return {"ok": true, "fish_id": fish_id, "fishing_level": lvl}
