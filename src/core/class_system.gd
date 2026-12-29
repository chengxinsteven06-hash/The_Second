extends Node

## 职业、进阶转职、遗忘之水洗点、天赋树、技能释放与技能符文核心系统。
class_name ClassSystem

const _StatsSystem = preload("res://src/core/stats_system.gd")
const _CombatSystem = preload("res://src/core/combat_system.gd")
const _HiddenClassSystem = preload("res://src/core/hidden_class_system.gd")


static func register() -> void:
	WorldState.register_command_handler("select_class", _cmd_select_class)
	WorldState.register_command_handler("advance_class", _cmd_advance_class)
	WorldState.register_command_handler("respec_class", _cmd_respec_class)
	WorldState.register_command_handler("switch_hidden_class", _cmd_switch_hidden_class)
	WorldState.register_command_handler("allocate_talent", _cmd_allocate_talent)
	WorldState.register_command_handler("equip_skill", _cmd_equip_skill)
	WorldState.register_command_handler("cast_skill", _cmd_cast_skill)
	WorldState.register_command_handler("socket_rune", _cmd_socket_rune)
	WorldState.register_command_handler("learn_skill_book", _cmd_learn_skill_book)


static func _cmd_select_class(player_id: int, cmd: Dictionary) -> Dictionary:
	var cid: String = str(cmd.get("class_id", ""))
	var def: Dictionary = Registry.get_class_def(cid)
	if def.is_empty() or str(def.get("tier", "")) != "base":
		return {"ok": false, "error": "invalid_base_class"}
	var p: Dictionary = WorldState.get_player(player_id)
	p["base_class_id"] = cid
	p["class_id"] = cid
	p["active_skills"] = (def.get("skills", []) as Array).duplicate()
	var tflags: Dictionary = WorldState.world_data.get("tutorial_flags", {}) as Dictionary
	tflags["picked_class"] = true
	WorldState.world_data["tutorial_flags"] = tflags
	_StatsSystem.recalc(player_id)
	EventBus.class_changed.emit(player_id, cid)
	return {"ok": true, "class_id": cid}


static func _cmd_advance_class(player_id: int, cmd: Dictionary) -> Dictionary:
	var target: String = str(cmd.get("target_class_id", ""))
	var p: Dictionary = WorldState.get_player(player_id)
	if int(p.get("level", 1)) < 20:
		return {"ok": false, "error": "need_level_20"}
	if not bool(WorldState.world_data.get("sanctum_open", false)) and GameClock.get_total_days() < 7:
		return {"ok": false, "error": "sanctum_closed"}
	var base_cid: String = str(p.get("base_class_id", ""))
	var base_def: Dictionary = Registry.get_class_def(base_cid)
	var allowed: Array = base_def.get("advance_to", []) as Array
	if not allowed.has(target):
		return {"ok": false, "error": "invalid_advance_target"}
	p["class_id"] = target
	_StatsSystem.recalc(player_id)
	EventBus.class_changed.emit(player_id, target)
	return {"ok": true, "class_id": target}


static func _cmd_respec_class(player_id: int, cmd: Dictionary) -> Dictionary:
	var new_base: String = str(cmd.get("new_base_class_id", ""))
	var def: Dictionary = Registry.get_class_def(new_base)
	if def.is_empty() or str(def.get("tier", "")) != "base":
		return {"ok": false, "error": "invalid_base_class"}
	if not InventorySystem.consume_item(player_id, "water_of_oblivion", 1):
		return {"ok": false, "error": "need_water_of_oblivion"}
	var p: Dictionary = WorldState.get_player(player_id)
	# 保留等级与已解锁的隐藏职业，退还天赋点
	p["base_class_id"] = new_base
	p["class_id"] = new_base
	p["active_skills"] = (def.get("skills", []) as Array).duplicate()
	p["talents"] = {}
	p["talent_points"] = int(p.get("level", 1))
	_StatsSystem.recalc(player_id)
	EventBus.talent_changed.emit(player_id)
	EventBus.class_changed.emit(player_id, new_base)
	return {"ok": true, "class_id": new_base, "unlocked_hidden": p.get("unlocked_hidden_classes", [])}


static func _cmd_switch_hidden_class(player_id: int, cmd: Dictionary) -> Dictionary:
	var hcid: String = str(cmd.get("hidden_class_id", ""))
	var p: Dictionary = WorldState.get_player(player_id)
	var unlocked: Array = p.get("unlocked_hidden_classes", []) as Array
	if not unlocked.has(hcid):
		return {"ok": false, "error": "hidden_class_locked"}
	var def: Dictionary = Registry.get_class_def(hcid)
	p["class_id"] = hcid
	p["active_skills"] = (def.get("skills", []) as Array).duplicate()
	_StatsSystem.recalc(player_id)
	EventBus.class_changed.emit(player_id, hcid)
	return {"ok": true, "class_id": hcid}


static func _cmd_allocate_talent(player_id: int, cmd: Dictionary) -> Dictionary:
	var node_id: String = str(cmd.get("node_id", ""))
	var p: Dictionary = WorldState.get_player(player_id)
	var pts: int = int(p.get("talent_points", 0))
	if pts <= 0:
		return {"ok": false, "error": "no_talent_points"}
	var talents: Dictionary = p.get("talents", {}) as Dictionary
	var cur_rank: int = int(talents.get(node_id, 0))
	if cur_rank >= 3:
		return {"ok": false, "error": "max_rank"}
	talents[node_id] = cur_rank + 1
	p["talents"] = talents
	p["talent_points"] = pts - 1
	_StatsSystem.recalc(player_id)
	EventBus.talent_changed.emit(player_id)
	return {"ok": true, "node_id": node_id, "rank": cur_rank + 1}


static func _cmd_equip_skill(player_id: int, cmd: Dictionary) -> Dictionary:
	var slot_idx: int = clampi(int(cmd.get("slot_idx", 0)), 0, 2)
	var skill_id: String = str(cmd.get("skill_id", ""))
	if Registry.get_skill(skill_id).is_empty():
		return {"ok": false, "error": "unknown_skill"}
	var p: Dictionary = WorldState.get_player(player_id)
	var active: Array = p.get("active_skills", []) as Array
	while active.size() < 3:
		active.append("")
	active[slot_idx] = skill_id
	p["active_skills"] = active
	EventBus.player_updated.emit(player_id, p)
	return {"ok": true, "active_skills": active}


static func _cmd_socket_rune(player_id: int, cmd: Dictionary) -> Dictionary:
	var skill_id: String = str(cmd.get("skill_id", ""))
	var rune_id: String = str(cmd.get("rune_id", ""))
	if not InventorySystem.consume_item(player_id, rune_id, 1):
		return {"ok": false, "error": "missing_rune"}
	var p: Dictionary = WorldState.get_player(player_id)
	var runes: Dictionary = p.get("skill_runes", {}) as Dictionary
	runes[skill_id] = rune_id
	p["skill_runes"] = runes
	return {"ok": true, "skill_id": skill_id, "rune_id": rune_id}


static func _cmd_learn_skill_book(player_id: int, cmd: Dictionary) -> Dictionary:
	var book_id: String = str(cmd.get("item_id", ""))
	var idef: Dictionary = Registry.get_item(book_id)
	var skill_id: String = str(idef.get("skill_id", ""))
	if skill_id == "":
		return {"ok": false, "error": "not_skill_book"}
	if not InventorySystem.consume_item(player_id, book_id, 1):
		return {"ok": false, "error": "missing_book"}
	var p: Dictionary = WorldState.get_player(player_id)
	var learned: Array = p.get("learned_universal_skills", []) as Array
	if not learned.has(skill_id):
		learned.append(skill_id)
		p["learned_universal_skills"] = learned
	return {"ok": true, "skill_id": skill_id}


static func _cmd_cast_skill(player_id: int, cmd: Dictionary) -> Dictionary:
	var slot_idx: int = int(cmd.get("slot_idx", 0))
	var dir: Vector2 = Vector2(float(cmd.get("dir_x", 0.0)), float(cmd.get("dir_y", 1.0))).normalized()
	var p: Dictionary = WorldState.get_player(player_id)
	var active: Array = p.get("active_skills", []) as Array
	if slot_idx < 0 or slot_idx >= active.size():
		return {"ok": false, "error": "no_skill_equipped"}
	var skill_id: String = str(active[slot_idx])
	var sdef: Dictionary = Registry.get_skill(skill_id)
	if sdef.is_empty():
		return {"ok": false, "error": "unknown_skill"}

	var mp_cost: float = float(sdef.get("mp_cost", 0.0))
	var hp_cost: int = int(sdef.get("hp_cost", 0))
	var god: bool = bool(p.get("godmode", false))
	if not god:
		if float(p.get("mp", 0.0)) < mp_cost:
			return {"ok": false, "error": "not_enough_mp"}
		if hp_cost > 0 and int(p.get("hp", 0)) <= hp_cost:
			return {"ok": false, "error": "not_enough_hp"}
		p["mp"] = maxf(0.0, float(p.get("mp", 0.0)) - mp_cost)
		p["hp"] = maxi(1, int(p.get("hp", 1)) - hp_cost)
		var scost: float = float(sdef.get("sanity_cost", 0.0))
		if scost > 0.0 and not GameClock.is_soft_landing():
			p["sanity"] = maxf(0.0, float(p.get("sanity", 100.0)) - scost)
			EventBus.sanity_changed.emit(player_id, float(p["sanity"]), "skill_cost")

	# 符文增幅
	var runes: Dictionary = p.get("skill_runes", {}) as Dictionary
	var rune_id: String = str(runes.get(skill_id, ""))
	var rune_bonus_mult: float = 1.0
	if rune_id == "rune_split":
		rune_bonus_mult = 1.45
	elif rune_id == "rune_ember":
		rune_bonus_mult = 1.3

	# 治疗 / 理智恢复技能
	var heal_amt: int = int(sdef.get("heal", 0))
	if heal_amt > 0:
		p["hp"] = mini(int(p.get("max_hp", 100)), int(p.get("hp", 1)) + heal_amt)
	var san_heal: float = float(sdef.get("sanity_heal", 0.0))
	if san_heal > 0.0:
		p["sanity"] = minf(float(p.get("max_sanity", 100.0)), float(p.get("sanity", 0.0)) + san_heal)

	# 范围伤害技能
	var hits: int = 0
	var dmg_mult: float = float(sdef.get("dmg_mult", 0.0)) * rune_bonus_mult
	if dmg_mult > 0.0:
		var radius: float = float(sdef.get("radius", 80.0))
		var atk: float = float((p.get("stats", {}) as Dictionary).get("atk", 10.0))
		var pos: Vector2 = Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0)))
		var ents: Array[Dictionary] = WorldState.get_entities_in_zone(str(p.get("zone_id", "farm")), int(p.get("floor", 0)))
		for e in ents:
			if str(e.get("kind", "")) != "monster":
				continue
			var ep: Vector2 = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
			if ep.distance_to(pos) <= radius:
				_CombatSystem.apply_damage_to_entity(player_id, int(e.get("entity_id", -1)), atk * dmg_mult, true)
				hits += 1

	# 触发隐藏职业（如禁典低语者：理智 < 30 施法）
	_HiddenClassSystem.roll_event(player_id, "cast_skill", {})

	EventBus.skill_cast.emit(player_id, skill_id, dir)
	EventBus.player_updated.emit(player_id, p)
	return {"ok": true, "skill_id": skill_id, "hits": hits, "rune_id": rune_id}
