extends Node

## 战斗核心：朝鼠标方向挥砍/射击、暴击、吸血、精英/Boss 击杀回调、封印解锁、死亡掉落回镇与捡回。
class_name CombatSystem

const _StatsSystem = preload("res://src/core/stats_system.gd")
const _LootSystem = preload("res://src/core/loot_system.gd")
const _DungeonGenerator = preload("res://src/core/dungeon_generator.gd")

static var _on_kill_hooks: Array[Callable] = []


static func register() -> void:
	WorldState.register_command_handler("attack", _cmd_attack)
	WorldState.register_command_handler("player_take_damage", _cmd_player_take_damage)
	WorldState.register_command_handler("enter_dungeon_floor", _cmd_enter_dungeon_floor)
	WorldState.register_command_handler("recover_dungeon_drop", _cmd_recover_dungeon_drop)


static func register_on_kill_hook(hook: Callable) -> void:
	if not _on_kill_hooks.has(hook):
		_on_kill_hooks.append(hook)


static func apply_damage_to_entity(player_id: int, entity_id: int, raw_dmg: float, is_skill: bool = false) -> Dictionary:
	if not WorldState.entities.has(entity_id):
		return {"ok": false, "error": "entity_missing"}
	var e: Dictionary = WorldState.entities[entity_id] as Dictionary
	var p: Dictionary = WorldState.get_player(player_id)
	var stats: Dictionary = p.get("stats", {}) as Dictionary
	var crit_rate: float = float(stats.get("crit_rate", 0.05))
	var crit_dmg: float = float(stats.get("crit_dmg", 1.5))
	var is_crit: bool = RngService.roll(&"crit", crit_rate, "%d_%d" % [entity_id, GameClock.minute_of_day])
	var dmg: float = raw_dmg * (float(stats.get("skill_dmg_mult", 1.0)) if is_skill else 1.0)
	if is_crit:
		dmg *= crit_dmg
	var e_def: float = float(e.get("def", 0))
	var final_dmg: int = maxi(1, int(round(dmg - e_def * 0.4)))
	e["hp"] = int(e.get("hp", 1)) - final_dmg

	# 吸血
	var ls: float = float(stats.get("lifesteal", 0.0))
	if ls > 0.0:
		var heal: int = maxi(1, int(round(float(final_dmg) * ls)))
		p["hp"] = mini(int(p.get("max_hp", 100)), int(p.get("hp", 1)) + heal)

	# 禁忌武器代价（如伊格萨斯之牙）
	var eq: Dictionary = p.get("equipment", {}) as Dictionary
	var mh: Variant = eq.get("main_hand", null)
	if typeof(mh) == TYPE_DICTIONARY:
		var idef: Dictionary = Registry.get_item(str((mh as Dictionary).get("item_id", "")))
		var scost: float = float(idef.get("sanity_cost_on_hit", 0.0))
		if scost > 0.0 and not GameClock.is_soft_landing():
			p["sanity"] = maxf(0.0, float(p.get("sanity", 100.0)) - scost)
			EventBus.sanity_changed.emit(player_id, float(p["sanity"]), "weapon_cost")

	var pos: Vector2 = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
	EventBus.combat_hit.emit(player_id, entity_id, final_dmg, is_crit, pos)

	var killed: bool = int(e["hp"]) <= 0
	if killed:
		var mid: String = str(e.get("monster_id", "mine_slime"))
		var mdef: Dictionary = Registry.get_monster(mid)
		var is_elite: bool = bool(e.get("is_elite", mdef.get("elite", false)))
		var is_boss: bool = bool(mdef.get("boss", false))
		var zone_id: String = str(e.get("zone_id", "mine"))
		var floor_num: int = int(e.get("floor", 1))
		WorldState.remove_entity(entity_id)

		# 经验与升级
		var xp_gain: int = int(mdef.get("xp", 15))
		_grant_xp(player_id, xp_gain)

		# 掉落
		_LootSystem.drop_monster_loot(player_id, mid, zone_id, floor_num)

		# 丰收之心遗物：击杀 5% 让农场随机作物生长 1 天
		var relics: Array = p.get("relics", []) as Array
		if relics.has("harvest_heart") and RngService.roll(&"harvest_heart_proc", 0.05, str(entity_id)):
			FarmSystem.grow_random_crop_one_day()

		# 封印解锁
		var seal_id: String = str(mdef.get("seal_id", ""))
		if seal_id != "":
			var seals: Dictionary = WorldState.world_data.get("seals", {}) as Dictionary
			if not bool(seals.get(seal_id, false)):
				seals[seal_id] = true
				WorldState.world_data["seals"] = seals
				EventBus.seal_unlocked.emit(seal_id)

		EventBus.monster_killed.emit(player_id, mid, is_elite, is_boss, pos)
		for hook in _on_kill_hooks:
			hook.call(player_id, mid, is_elite, is_boss, zone_id, floor_num)
	else:
		EventBus.entity_updated.emit(entity_id, e)

	EventBus.player_updated.emit(player_id, p)
	return {"ok": true, "damage": final_dmg, "is_crit": is_crit, "killed": killed}


static func _grant_xp(player_id: int, xp_gain: int) -> void:
	var p: Dictionary = WorldState.get_player(player_id)
	var xp: int = int(p.get("xp", 0)) + xp_gain
	var lvl: int = int(p.get("level", 1))
	while lvl < 50 and xp >= lvl * 50:
		xp -= lvl * 50
		lvl += 1
		p["talent_points"] = int(p.get("talent_points", 0)) + 1
	p["xp"] = xp
	p["level"] = lvl
	_StatsSystem.recalc(player_id)


static func _cmd_attack(player_id: int, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	var px: float = float(p.get("x", 0.0))
	var py: float = float(p.get("y", 0.0))
	var dir: Vector2 = Vector2(float(cmd.get("dir_x", 0.0)), float(cmd.get("dir_y", 1.0))).normalized()
	var zone_id: String = str(p.get("zone_id", "farm"))
	var floor_num: int = int(p.get("floor", 0))
	var atk: float = float((p.get("stats", {}) as Dictionary).get("atk", 10.0))
	var hits: Array[Dictionary] = []

	var ents: Array[Dictionary] = WorldState.get_entities_in_zone(zone_id, floor_num)
	for e in ents:
		if str(e.get("kind", "")) != "monster":
			continue
		var ep: Vector2 = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var diff: Vector2 = ep - Vector2(px, py)
		if diff.length() <= 56.0 and (diff.length() < 12.0 or diff.normalized().dot(dir) >= 0.0):
			var res: Dictionary = apply_damage_to_entity(player_id, int(e.get("entity_id", -1)), atk, false)
			hits.append(res)
	return {"ok": true, "hits": hits.size(), "details": hits}


static func _cmd_player_take_damage(player_id: int, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	if bool(p.get("godmode", false)):
		return {"ok": true, "damage": 0, "died": false}
	var raw: float = float(cmd.get("amount", 10.0))
	var p_def: float = float((p.get("stats", {}) as Dictionary).get("def", 0.0))
	var relics: Array = p.get("relics", []) as Array
	if relics.has("greedy_skull"):
		raw *= 1.2
	var dmg: int = maxi(1, int(round(raw - p_def * 0.5)))
	p["hp"] = maxi(0, int(p.get("hp", 100)) - dmg)
	var died: bool = int(p["hp"]) <= 0
	if died:
		var zone_id: String = str(p.get("zone_id", "farm"))
		var floor_num: int = int(p.get("floor", 0))
		var loss: int = mini(1000, int(floor(float(WorldState.get_gold(player_id)) * 0.1)))
		WorldState.spend_gold(player_id, loss)
		# 地下城死亡：随机掉落 1 件非装备物品留在当前层供捡回
		if floor_num > 0:
			var inv: Array = p.get("inventory", []) as Array
			for i in range(inv.size()):
				var slot: Dictionary = inv[i] as Dictionary
				var t: String = str(Registry.get_item(str(slot.get("item_id", ""))).get("type", ""))
				if t not in ["tool", "weapon", "armor", "accessory"]:
					var dropped: Dictionary = InventorySystem.remove_at_slot(player_id, i, 1)
					var dkey: String = "%s_%d" % [zone_id, floor_num]
					var drops_map: Dictionary = WorldState.world_data.get("dungeon_drops", {}) as Dictionary
					var flist: Array = drops_map.get(dkey, []) as Array
					flist.append(dropped)
					drops_map[dkey] = flist
					WorldState.world_data["dungeon_drops"] = drops_map
					break
		p["hp"] = int(p.get("max_hp", 100)) / 2
		p["zone_id"] = "town"
		p["floor"] = 0
		p["x"] = 120.0
		p["y"] = 180.0
		EventBus.player_died.emit(player_id, zone_id, floor_num, loss)
		EventBus.zone_changed.emit(player_id, "town", 0)
	EventBus.player_updated.emit(player_id, p)
	return {"ok": true, "damage": dmg, "died": died}


static func _cmd_enter_dungeon_floor(player_id: int, cmd: Dictionary) -> Dictionary:
	var zone_id: String = str(cmd.get("zone_id", "mine"))
	var floor_num: int = maxi(1, int(cmd.get("floor", 1)))
	var layout: Dictionary = _DungeonGenerator.generate_floor(zone_id, floor_num)
	_DungeonGenerator.unlock_elevator(zone_id, floor_num)
	# 清理旧层怪物并生成新层怪物
	var existing: Array[Dictionary] = WorldState.get_entities_in_zone(zone_id, floor_num)
	for e in existing:
		WorldState.remove_entity(int(e.get("entity_id", -1)))
	var mid: String = str(layout.get("monster_id", "mine_slime"))
	var mdef: Dictionary = Registry.get_monster(mid)
	var scale: float = 1.0 + float(floor_num - 1) * 0.08
	for i in range(int(layout.get("monster_count", 3))):
		WorldState.spawn_entity({
			"kind": "monster",
			"monster_id": mid,
			"zone_id": zone_id,
			"floor": floor_num,
			"x": 140.0 + float(i) * 42.0,
			"y": 120.0,
			"hp": int(round(float(mdef.get("hp", 26)) * scale)),
			"max_hp": int(round(float(mdef.get("hp", 26)) * scale)),
			"def": int(round(float(mdef.get("def", 1)) * scale)),
			"is_elite": (i == 0 and floor_num % 5 == 0),
		})
	var p: Dictionary = WorldState.get_player(player_id)
	p["zone_id"] = zone_id
	p["floor"] = floor_num
	p["x"] = 120.0
	p["y"] = 120.0
	EventBus.zone_changed.emit(player_id, zone_id, floor_num)
	return {"ok": true, "layout": layout}


static func _cmd_recover_dungeon_drop(player_id: int, cmd: Dictionary) -> Dictionary:
	var zone_id: String = str(cmd.get("zone_id", "mine"))
	var floor_num: int = int(cmd.get("floor", 1))
	var dkey: String = "%s_%d" % [zone_id, floor_num]
	var drops_map: Dictionary = WorldState.world_data.get("dungeon_drops", {}) as Dictionary
	var flist: Array = drops_map.get(dkey, []) as Array
	if flist.is_empty():
		return {"ok": false, "error": "no_drops"}
	var recovered: int = 0
	for item_var in flist:
		var it: Dictionary = item_var as Dictionary
		InventorySystem.add_item(player_id, str(it.get("item_id", "")), int(it.get("qty", 1)), it)
		recovered += 1
	drops_map[dkey] = []
	WorldState.world_data["dungeon_drops"] = drops_map
	return {"ok": true, "recovered": recovered}
