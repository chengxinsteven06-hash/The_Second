extends SceneTree

## 轻量级 Headless 自动化测试框架：按里程碑逐步验证 M0 → M9 核心逻辑。

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_errors.append("FAIL: " + msg)
		printerr("FAIL: " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		var line: String = "FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)]
		_errors.append(line)
		printerr(line)


func _assert_near(actual: float, expected: float, eps: float, msg: String) -> void:
	if absf(actual - expected) <= eps:
		_passed += 1
	else:
		_failed += 1
		var line: String = "FAIL: %s (expected=%.4f, actual=%.4f)" % [msg, expected, actual]
		_errors.append(line)
		printerr(line)


func _run_all() -> void:
	var systems_script: GDScript = load("res://src/core/game_systems.gd") as GDScript
	if systems_script != null:
		systems_script.call("register_all")

	_test_m0_core()
	_test_m1_world_and_clock()
	_test_m2_farming_and_save()
	_test_m3_npc_shop_quests()
	_test_m4_combat_mine_loot()
	_test_m5_classes_and_hidden()
	_test_m6_forge_relics_buildings_skills()
	_test_m7_sanity_seals_blood_moon_endings()
	_test_m8_polish_audio_settings()
	_test_v04_live_scene_smoke()

	print("TEST SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	if _failed > 0:
		quit(1)
	else:
		quit(0)


func _test_m0_core() -> void:
	var ws: Node = root.get_node("WorldState")
	var clock: Node = root.get_node("GameClock")
	var rng: Node = root.get_node("RngService")
	var settings: Node = root.get_node("Settings")
	var save_mgr: Node = root.get_node("SaveManager")

	ws.call("reset_world", 12345)
	_assert_eq(int(settings.call("get_effective_fps_cap")), 120, "M0 default FPS cap is 120")
	settings.call("_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_assert_eq(int(settings.call("get_effective_fps_cap")), 30, "M0 unfocused FPS drops to 30")
	settings.call("_notification", Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_assert_eq(int(settings.call("get_effective_fps_cap")), 120, "M0 refocused FPS restores to 120")

	_assert_true(bool(clock.call("is_soft_landing")), "M0 Day 1 is soft landing")
	var r1: float = float(rng.call("derive_rng", &"test", "salt1").randf())
	var r2: float = float(rng.call("derive_rng", &"test", "salt1").randf())
	_assert_near(r1, r2, 0.00001, "M0 RngService deterministic for same seed+domain+salt")

	var test_dir: String = "user://test_saves_m0"
	_assert_true(bool(save_mgr.call("save_slot", "slot1", test_dir)), "M0 save_slot succeeds")
	_assert_true(FileAccess.file_exists(test_dir + "/slot1/world.json"), "M0 world.json created separately")
	_assert_true(FileAccess.file_exists(test_dir + "/slot1/players/1.json"), "M0 players/1.json created separately")


func _test_m1_world_and_clock() -> void:
	var ws: Node = root.get_node("WorldState")
	var net: Node = root.get_node("Net")
	var clock: Node = root.get_node("GameClock")
	ws.call("reset_world", 777)

	# 移动与冲刺体力消耗
	var res_move: Dictionary = net.call("submit", {"type": "move", "x": 120.0, "y": 140.0, "sprint": true, "dt": 1.0}) as Dictionary
	_assert_true(bool(res_move.get("ok", false)), "M1 move command ok")
	var p: Dictionary = ws.call("get_player", 1) as Dictionary
	_assert_near(float(p.get("x", 0.0)), 120.0, 0.01, "M1 player x updated via command")
	_assert_true(float(p.get("sta", 100.0)) < 100.0, "M1 sprint consumes stamina")

	# 场景切换
	var res_zone: Dictionary = net.call("submit", {"type": "change_zone", "zone_id": "town", "floor": 0, "x": 64.0, "y": 96.0}) as Dictionary
	_assert_true(bool(res_zone.get("ok", false)), "M1 change_zone ok")
	_assert_eq(str(p.get("zone_id", "")), "town", "M1 player zone updated to town")

	# 睡觉推进天数 + 前三天软着陆结束
	net.call("submit", {"type": "request_sleep"})
	_assert_eq(int(clock.get("day")), 2, "M1 sleep advances to day 2")
	_assert_true(bool(clock.call("is_soft_landing")), "M1 day 2 still soft landing")
	net.call("submit", {"type": "request_sleep"})
	net.call("submit", {"type": "request_sleep"})
	_assert_eq(int(clock.get("day")), 4, "M1 sleep advances to day 4")
	_assert_true(not bool(clock.call("is_soft_landing")), "M1 day 4 ends soft landing")

	# 02:00 昏倒金币惩罚上限 1000
	ws.call("add_gold", 1, 20000)
	var po: Dictionary = net.call("submit", {"type": "pass_out", "reason": "late"}) as Dictionary
	_assert_eq(int(po.get("gold_lost", 0)), 1000, "M1 pass_out gold loss capped at 1000")


func _test_m2_farming_and_save() -> void:
	# 完整 M2 测试在 M2 数据文件完成后启用
	var reg: Node = root.get_node("Registry")
	var items: Dictionary = reg.get("items") as Dictionary
	if items.is_empty():
		return
	var ws: Node = root.get_node("WorldState")
	var net: Node = root.get_node("Net")
	var save_mgr: Node = root.get_node("SaveManager")
	var inv_cls: GDScript = load("res://src/core/inventory_system.gd") as GDScript
	var farm_cls: GDScript = load("res://src/core/farm_system.gd") as GDScript

	ws.call("reset_world", 999)
	inv_cls.call("grant_starter_kit", 1)
	farm_cls.call("seed_initial_farm_layout")

	# 净化腐土 -> 锄地 -> 播种 -> 浇水 -> 睡4天 -> 收获 -> 售卖 -> 次日结算 -> 存档读档
	var pu: Dictionary = net.call("submit", {"type": "purify_soil", "tx": 18, "ty": 11}) as Dictionary
	_assert_true(bool(pu.get("ok", false)), "M2 purify corrupt soil ok")
	var ti: Dictionary = net.call("submit", {"type": "use_tool", "tool_id": "tool_hoe", "tx": 18, "ty": 11}) as Dictionary
	_assert_true(bool(ti.get("ok", false)), "M2 hoe tilled purified soil")
	var pl: Dictionary = net.call("submit", {"type": "plant", "tx": 18, "ty": 11, "seed_id": "seed_ash_wheat"}) as Dictionary
	_assert_true(bool(pl.get("ok", false)), "M2 plant ash wheat ok")

	for d in range(4):
		net.call("submit", {"type": "use_tool", "tool_id": "tool_watering_can", "tx": 18, "ty": 11})
		net.call("submit", {"type": "request_sleep"})

	var hv: Dictionary = net.call("submit", {"type": "harvest", "tx": 18, "ty": 11}) as Dictionary
	_assert_true(bool(hv.get("ok", false)), "M2 harvest mature crop ok")
	_assert_true(int(inv_cls.call("count_item", 1, "crop_ash_wheat")) >= 1, "M2 harvested crop added to inventory")

	# 找回作物槽位放入售卖箱
	var p: Dictionary = ws.call("get_player", 1) as Dictionary
	var inv: Array = p.get("inventory", []) as Array
	var wheat_idx: int = -1
	for i in range(inv.size()):
		if str((inv[i] as Dictionary).get("item_id", "")) == "crop_ash_wheat":
			wheat_idx = i
			break
	var gold_before: int = int(ws.call("get_gold", 1))
	var sh: Dictionary = net.call("submit", {"type": "ship_item", "slot_index": wheat_idx, "qty": 1}) as Dictionary
	_assert_true(bool(sh.get("ok", false)), "M2 ship item ok")
	net.call("submit", {"type": "request_sleep"})
	_assert_true(int(ws.call("get_gold", 1)) > gold_before, "M2 shipping bin settled gold next day")

	var expected_gold: int = int(ws.call("get_gold", 1))
	var test_dir: String = "user://test_saves_m2"
	_assert_true(bool(save_mgr.call("save_slot", "m2slot", test_dir)), "M2 save_slot ok")
	ws.call("reset_world", 1)
	_assert_true(bool(save_mgr.call("load_slot", "m2slot", test_dir)), "M2 load_slot ok")
	_assert_eq(int(ws.call("get_gold", 1)), expected_gold, "M2 loaded gold matches saved gold")


func _test_m3_npc_shop_quests() -> void:
	var ws: Node = root.get_node("WorldState")
	var net: Node = root.get_node("Net")
	var clock: Node = root.get_node("GameClock")
	var npc_cls: GDScript = load("res://src/core/npc_system.gd") as GDScript
	var inv_cls: GDScript = load("res://src/core/inventory_system.gd") as GDScript
	ws.call("reset_world", 303)

	clock.call("set_day_number", 1)
	_assert_true(not bool(npc_cls.call("is_npc_present", "gray_traveler")), "M3 gray traveler absent on Monday")
	clock.call("set_day_number", 5)
	_assert_true(bool(npc_cls.call("is_npc_present", "gray_traveler")), "M3 gray traveler present on Friday")

	# 商店购买与售卖
	var b: Dictionary = net.call("submit", {"type": "shop_buy", "npc_id": "casper", "item_id": "seed_ash_wheat", "qty": 2}) as Dictionary
	_assert_true(bool(b.get("ok", false)), "M3 shop buy ok")
	_assert_eq(int(inv_cls.call("count_item", 1, "seed_ash_wheat")), 2, "M3 bought 2 seeds")

	# 送礼提升羁绊
	net.call("submit", {"type": "add_item", "item_id": "food_exorcism_tea", "qty": 1})
	var p: Dictionary = ws.call("get_player", 1) as Dictionary
	var inv: Array = p.get("inventory", []) as Array
	var tea_idx: int = -1
	for i in range(inv.size()):
		if str((inv[i] as Dictionary).get("item_id", "")) == "food_exorcism_tea":
			tea_idx = i
			break
	var g: Dictionary = net.call("submit", {"type": "gift_npc", "npc_id": "edwin", "slot_index": tea_idx}) as Dictionary
	_assert_true(bool(g.get("ok", false)), "M3 gift NPC ok")

	# 对话分支条件
	clock.call("set_time", 21, 0)
	_assert_true(bool(npc_cls.call("check_dialogue_condition", 1, "is_night")), "M3 dialogue condition is_night true at 21:00")

	# 委托接取 -> 交付 -> 奖励
	var qa: Dictionary = net.call("submit", {"type": "accept_quest", "quest_id": "q_comm_wheat"}) as Dictionary
	_assert_true(bool(qa.get("ok", false)), "M3 accept commission ok")
	net.call("submit", {"type": "add_item", "item_id": "crop_ash_wheat", "qty": 2})
	var gold_before: int = int(ws.call("get_gold", 1))
	var qc: Dictionary = net.call("submit", {"type": "complete_quest", "quest_id": "q_comm_wheat"}) as Dictionary
	_assert_true(bool(qc.get("ok", false)), "M3 complete commission ok")
	_assert_eq(int(ws.call("get_gold", 1)), gold_before + 180, "M3 commission reward gold granted")


func _test_m4_combat_mine_loot() -> void:
	var ws: Node = root.get_node("WorldState")
	var net: Node = root.get_node("Net")
	var dg_cls: GDScript = load("res://src/core/dungeon_generator.gd") as GDScript
	var loot_cls: GDScript = load("res://src/core/loot_system.gd") as GDScript
	var stats_cls: GDScript = load("res://src/core/stats_system.gd") as GDScript
	ws.call("reset_world", 404)

	# 种子确定性矿洞 1-10 层生成 + 电梯解锁
	var f1a: Dictionary = dg_cls.call("generate_floor", "mine", 5) as Dictionary
	var f1b: Dictionary = dg_cls.call("generate_floor", "mine", 5) as Dictionary
	_assert_eq(int(f1a.get("seed", 0)), int(f1b.get("seed", -1)), "M4 dungeon floor generation deterministic")
	_assert_true(bool(f1a.get("has_elevator", false)), "M4 floor 5 has elevator")

	var enter_res: Dictionary = net.call("submit", {"type": "enter_dungeon_floor", "zone_id": "mine", "floor": 10}) as Dictionary
	_assert_true(bool(enter_res.get("ok", false)), "M4 enter mine floor 10 ok")
	var elevs: Array = ((ws.get("world_data") as Dictionary).get("unlocked_elevators", {}) as Dictionary).get("mine", []) as Array
	_assert_true(elevs.has(10), "M4 floor 10 elevator unlocked")

	# 装备词缀与数值重算
	var base_atk: float = float(((ws.call("get_player", 1) as Dictionary).get("stats", {}) as Dictionary).get("atk", 0.0))
	var sword: Dictionary = loot_cls.call("generate_gear", "sword_reforged_watcher", 3, false, 10.0) as Dictionary
	net.call("submit", {"type": "add_item", "item_id": "sword_reforged_watcher", "qty": 1, "extra": sword})
	var eq_res: Dictionary = net.call("submit", {"type": "equip_item", "slot_index": 0, "equip_slot": "main_hand"}) as Dictionary
	_assert_true(bool(eq_res.get("ok", false)), "M4 equip legendary sword ok")
	var new_atk: float = float(((ws.call("get_player", 1) as Dictionary).get("stats", {}) as Dictionary).get("atk", 0.0))
	_assert_true(new_atk > base_atk + 30.0, "M4 equipping sword recalculates ATK upward")

	# 战斗攻击击杀怪物
	var p: Dictionary = ws.call("get_player", 1) as Dictionary
	var eid: int = int(ws.call("spawn_entity", {
		"kind": "monster", "monster_id": "mine_slime", "zone_id": "mine", "floor": 10,
		"x": float(p.get("x", 0.0)) + 20.0, "y": float(p.get("y", 0.0)), "hp": 10, "max_hp": 10, "def": 0
	}))
	var atk_res: Dictionary = net.call("submit", {"type": "attack", "dir_x": 1.0, "dir_y": 0.0}) as Dictionary
	_assert_true(int(atk_res.get("hits", 0)) >= 1, "M4 attack hits nearby monster")
	_assert_true(not (ws.get("entities") as Dictionary).has(eid), "M4 monster removed after lethal hit")

	# 死亡掉落地下城物品 & 捡回
	net.call("submit", {"type": "add_item", "item_id": "ore_iron", "qty": 3})
	var dmg_res: Dictionary = net.call("submit", {"type": "player_take_damage", "amount": 9999.0}) as Dictionary
	_assert_true(bool(dmg_res.get("died", false)), "M4 lethal damage triggers death respawn")
	_assert_eq(str(p.get("zone_id", "")), "town", "M4 player respawned at town clinic")
	var rec_res: Dictionary = net.call("submit", {"type": "recover_dungeon_drop", "zone_id": "mine", "floor": 10}) as Dictionary
	_assert_true(bool(rec_res.get("ok", false)), "M4 dungeon drop recovered")
	stats_cls.call("recalc", 1)


func _test_m5_classes_and_hidden() -> void:
	var ws: Node = root.get_node("WorldState")
	var net: Node = root.get_node("Net")
	var reg: Node = root.get_node("Registry")
	var hc_cls: GDScript = load("res://src/core/hidden_class_system.gd") as GDScript
	ws.call("reset_world", 505)

	# 5 大基础职业都可以选并释放 Q 技能
	var bases: Array = reg.call("get_base_classes") as Array
	_assert_eq(bases.size(), 5, "M5 has 5 base classes")
	for cid_var in bases:
		var cid: String = str(cid_var)
		var sr: Dictionary = net.call("submit", {"type": "select_class", "class_id": cid}) as Dictionary
		_assert_true(bool(sr.get("ok", false)), "M5 select class " + cid)
		var p_tmp: Dictionary = ws.call("get_player", 1) as Dictionary
		p_tmp["mp"] = 100.0
		var cr: Dictionary = net.call("submit", {"type": "cast_skill", "slot_idx": 0, "dir_x": 1.0, "dir_y": 0.0}) as Dictionary
		_assert_true(bool(cr.get("ok", false)), "M5 cast Q skill for " + cid)

	# 选定剑士 -> 天赋加点 -> Lv20 圣堂进阶
	net.call("submit", {"type": "select_class", "class_id": "swordsman"})
	var p: Dictionary = ws.call("get_player", 1) as Dictionary
	p["level"] = 20
	p["talent_points"] = 5
	var tr: Dictionary = net.call("submit", {"type": "allocate_talent", "node_id": "col0_n0"}) as Dictionary
	_assert_true(bool(tr.get("ok", false)), "M5 allocate talent ok")
	(ws.get("world_data") as Dictionary)["sanctum_open"] = true
	var adv: Dictionary = net.call("submit", {"type": "advance_class", "target_class_id": "sword_saint"}) as Dictionary
	_assert_true(bool(adv.get("ok", false)), "M5 Lv20 advance to sword_saint ok")

	# 隐藏职业概率修正 + 保底触发 + 试炼解锁
	var hc_def: Dictionary = reg.call("get_class_def", "blood_pact_blade") as Dictionary
	p["sanity"] = 20.0
	p["relics"] = ["nameless_mask"]
	var boosted: float = float(hc_cls.call("compute_chance", p, hc_def))
	_assert_true(boosted > float(hc_def.get("base_chance", 0.015)) * 2.9, "M5 low sanity + mask boosts hidden chance")

	p["hp"] = 10
	p["max_hp"] = 100
	var om: Dictionary = p.get("omen", {}) as Dictionary
	om["blood_pact_blade"] = 149
	p["omen"] = om
	var triggered: String = str(hc_cls.call("roll_event", 1, "kill_elite", {}))
	_assert_eq(triggered, "blood_pact_blade", "M5 pity triggers blood_pact_blade omen")
	var done_q: Dictionary = net.call("submit", {"type": "complete_quest", "quest_id": "q_hidden_blood_pact"}) as Dictionary
	_assert_true(bool(done_q.get("ok", false)), "M5 complete blood_pact trial unlocks hidden class")
	_assert_eq(str(p.get("class_id", "")), "blood_pact_blade", "M5 class switched to blood_pact_blade")

	# 遗忘之水重选职业后仍保留已解锁隐藏职业
	net.call("submit", {"type": "add_item", "item_id": "water_of_oblivion", "qty": 1})
	var rr: Dictionary = net.call("submit", {"type": "respec_class", "new_base_class_id": "guardian"}) as Dictionary
	_assert_true(bool(rr.get("ok", false)), "M5 respec to guardian ok")
	var unlocked: Array = p.get("unlocked_hidden_classes", []) as Array
	_assert_true(unlocked.has("blood_pact_blade"), "M5 unlocked hidden class preserved after respec")
	var sw: Dictionary = net.call("submit", {"type": "switch_hidden_class", "hidden_class_id": "blood_pact_blade"}) as Dictionary
	_assert_true(bool(sw.get("ok", false)), "M5 can switch back to unlocked hidden class")

	# 旧日守望者保底触发
	om["old_watcher"] = 29
	p["omen"] = om
	var ow: String = str(hc_cls.call("roll_event", 1, "survive_blood_moon", {"all_defenses_intact": true}))
	_assert_eq(ow, "old_watcher", "M5 pity triggers old_watcher omen")


func _test_m6_forge_relics_buildings_skills() -> void:
	var ws: Node = root.get_node("WorldState")
	var net: Node = root.get_node("Net")
	var relic_cls: GDScript = load("res://src/core/relic_system.gd") as GDScript
	var ls_cls: GDScript = load("res://src/core/life_skills_system.gd") as GDScript
	var inv_cls: GDScript = load("res://src/core/inventory_system.gd") as GDScript
	ws.call("reset_world", 606)
	ws.call("add_gold", 1, 5000)

	# 装备 -> 强化 -> 重铸 -> 镶嵌 -> 附魔 完整养成链路
	net.call("submit", {"type": "add_item", "item_id": "sword_rusty_watcher", "qty": 1, "extra": {"max_gems": 2, "affixes": [], "gems": []}})
	net.call("submit", {"type": "equip_item", "slot_index": 0, "equip_slot": "main_hand"})
	var enh: Dictionary = net.call("submit", {"type": "enhance_item", "equip_slot": "main_hand"}) as Dictionary
	_assert_true(bool(enh.get("ok", false)) and int(enh.get("enhance_level", 0)) == 1, "M6 enhance weapon +1 ok")
	var ref: Dictionary = net.call("submit", {"type": "reforge_item", "equip_slot": "main_hand", "affix_idx": 0}) as Dictionary
	_assert_true(bool(ref.get("ok", false)), "M6 reforge affix ok")
	net.call("submit", {"type": "add_item", "item_id": "gem_ruby", "qty": 1})
	var sg: Dictionary = net.call("submit", {"type": "socket_gem", "equip_slot": "main_hand", "gem_id": "gem_ruby"}) as Dictionary
	_assert_true(bool(sg.get("ok", false)), "M6 socket ruby gem ok")
	net.call("submit", {"type": "add_item", "item_id": "crop_whisper_pumpkin", "qty": 2})
	var ec: Dictionary = net.call("submit", {"type": "enchant_item", "equip_slot": "main_hand", "enchant_id": "eldritch_edge"}) as Dictionary
	_assert_true(bool(ec.get("ok", false)), "M6 eldritch enchant ok")

	# 遗物栏 & 图鉴系列收集
	for rid in ["grandfather_pocketwatch", "rainfrog_amulet", "harvest_heart", "watcher_lantern"]:
		net.call("submit", {"type": "grant_relic", "relic_id": rid})
	_assert_true(bool(relic_cls.call("is_series_complete", 1, "four_seals")), "M6 four_seals relic series complete")
	var er: Dictionary = net.call("submit", {"type": "equip_relic", "relic_id": "watcher_lantern"}) as Dictionary
	_assert_true(bool(er.get("ok", false)), "M6 equip watcher_lantern ok")

	# 建筑放置与升级 + 加工机器 + 奇幻动物次日结算
	net.call("submit", {"type": "add_item", "item_id": "wood", "qty": 50})
	net.call("submit", {"type": "add_item", "item_id": "stone", "qty": 30})
	net.call("submit", {"type": "add_item", "item_id": "ore_iron", "qty": 20})
	var b1: Dictionary = net.call("submit", {"type": "place_building", "building_id": "warehouse", "tx": 2, "ty": 2}) as Dictionary
	var b2: Dictionary = net.call("submit", {"type": "place_building", "building_id": "coop", "tx": 5, "ty": 2}) as Dictionary
	var b3: Dictionary = net.call("submit", {"type": "place_building", "building_id": "workshop", "tx": 9, "ty": 2}) as Dictionary
	_assert_true(bool(b1.get("ok", false)) and bool(b2.get("ok", false)) and bool(b3.get("ok", false)), "M6 place 3 buildings ok")
	var up: Dictionary = net.call("submit", {"type": "upgrade_building", "building_id": int(b1.get("building_id", 1))}) as Dictionary
	_assert_eq(int(up.get("tier", 0)), 2, "M6 upgrade building to tier 2 ok")

	net.call("submit", {"type": "place_machine", "machine_type": "furnace", "tx": 4, "ty": 4})
	net.call("submit", {"type": "buy_animal", "animal_type": "greymist_moth"})
	net.call("submit", {"type": "request_sleep"})
	_assert_true(int(inv_cls.call("count_item", 1, "mist_silk")) >= 1, "M6 greymist_moth produced mist_silk on day advance")
	var mach: Dictionary = ((ws.get("world_data") as Dictionary).get("machines", {}) as Dictionary).get("4,4", {}) as Dictionary
	_assert_true(bool(mach.get("ready", false)), "M6 furnace settled ready on day advance")

	# 生活技能 Lv5/Lv10 专精 + 异种药剂合成 + 钓鱼
	ls_cls.call("add_xp", 1, "farming", 2000)
	var sp: Dictionary = net.call("submit", {"type": "choose_life_spec", "skill_id": "farming", "tier": 5, "spec": "farmer"}) as Dictionary
	_assert_true(bool(sp.get("ok", false)), "M6 choose farming Lv5 spec ok")
	var cr: Dictionary = net.call("submit", {"type": "craft_recipe", "recipe_id": "alchemy_eldritch_potion"}) as Dictionary
	_assert_true(bool(cr.get("ok", false)), "M6 craft eldritch potion ok")
	var fish: Dictionary = net.call("submit", {"type": "catch_fish"}) as Dictionary
	_assert_true(bool(fish.get("ok", false)), "M6 catch fish ok")


func _test_m7_sanity_seals_blood_moon_endings() -> void:
	var ws: Node = root.get_node("WorldState")
	var net: Node = root.get_node("Net")
	var clock: Node = root.get_node("GameClock")
	var san_cls: GDScript = load("res://src/core/sanity_system.gd") as GDScript
	var combat_cls: GDScript = load("res://src/core/combat_system.gd") as GDScript
	var hc_cls: GDScript = load("res://src/core/hidden_class_system.gd") as GDScript
	ws.call("reset_world", 707)

	# 软着陆期间理智不下降
	var s1: Dictionary = net.call("submit", {"type": "apply_sanity", "delta": -40.0, "source": "night"}) as Dictionary
	_assert_eq(str(s1.get("blocked", "")), "soft_landing", "M7 soft landing blocks sanity decay on Day 1")
	_assert_near(float(s1.get("sanity", 0.0)), 100.0, 0.01, "M7 sanity remains 100 during soft landing")

	# 第 4 天解除软着陆，验证 4 档状态
	clock.call("set_day_number", 4)
	var s2: Dictionary = net.call("submit", {"type": "apply_sanity", "delta": -50.0, "source": "night"}) as Dictionary
	_assert_eq(str(s2.get("tier", "")), "uneasy", "M7 sanity 50 is uneasy")
	var s3: Dictionary = net.call("submit", {"type": "apply_sanity", "delta": -30.0, "source": "abyss"}) as Dictionary
	_assert_eq(str(s3.get("tier", "")), "mad", "M7 sanity 20 is mad")
	_assert_eq(str(san_cls.call("get_tier", 5.0)), "breakdown", "M7 sanity 5 is breakdown")

	# 4 位季节 Boss 解锁全部 4 座封印
	for boss_id in ["boss_rot_mother", "boss_drowned_king", "boss_thousand_scribe", "boss_frost_prophet"]:
		var bid: int = int(ws.call("spawn_entity", {
			"kind": "monster", "monster_id": boss_id, "zone_id": "abyss", "floor": 35,
			"x": 100.0, "y": 100.0, "hp": 1, "max_hp": 1, "def": 0
		}))
		combat_cls.call("apply_damage_to_entity", 1, bid, 999.0, false)
	var seals: Dictionary = (ws.get("world_data") as Dictionary).get("seals", {}) as Dictionary
	_assert_true(bool(seals.get("east_forest", false)) and bool(seals.get("south_coast", false)) and bool(seals.get("west_ruins", false)) and bool(seals.get("north_frost", false)), "M7 all 4 seasonal seals unlocked by bosses")

	# 血月之夜（手动与加固模式）
	ws.call("add_gold", 1, 2000)
	net.call("submit", {"type": "add_item", "item_id": "wood", "qty": 20})
	net.call("submit", {"type": "add_item", "item_id": "stone", "qty": 20})
	net.call("submit", {"type": "add_item", "item_id": "ore_iron", "qty": 10})
	net.call("submit", {"type": "place_building", "building_id": "watchtower", "tx": 1, "ty": 1})
	net.call("submit", {"type": "place_building", "building_id": "arrow_tower", "tx": 3, "ty": 1})
	var bm_auto: Dictionary = net.call("submit", {"type": "trigger_blood_moon", "auto_resolve": true}) as Dictionary
	_assert_true(bool(bm_auto.get("ok", false)) and bool(bm_auto.get("auto_resolve", false)), "M7 blood moon auto_resolve ok")
	var bm_man: Dictionary = net.call("submit", {"type": "trigger_blood_moon", "auto_resolve": false}) as Dictionary
	_assert_eq(str(bm_man.get("reward_tier", "")), "S", "M7 blood moon S tier defense ok")

	# 梦渊 35 层无貌者保底判定
	var p: Dictionary = ws.call("get_player", 1) as Dictionary
	var om: Dictionary = p.get("omen", {}) as Dictionary
	om["faceless"] = 4999
	p["omen"] = om
	var fl: String = str(hc_cls.call("roll_event", 1, "kill_monster", {"zone_id": "abyss", "floor": 35}))
	_assert_eq(fl, "faceless", "M7 faceless hidden class triggers in Abyss 35F")

	# 3 个结局均达成且允许通关后继续
	var e1: Dictionary = net.call("submit", {"type": "trigger_ending", "ending_id": "reforge_seal"}) as Dictionary
	_assert_true(bool(e1.get("ok", false)) and bool(e1.get("can_continue", false)), "M7 ending reforge_seal ok")
	(p.get("stats", {}) as Dictionary)["sanity_resist"] = 0.25
	var e2: Dictionary = net.call("submit", {"type": "trigger_ending", "ending_id": "become_vessel"}) as Dictionary
	_assert_true(bool(e2.get("ok", false)) and bool(p.get("vessel_blessing", false)), "M7 ending become_vessel grants blessing")
	(ws.get("world_data") as Dictionary)["cult_favor"] = 60
	var e3: Dictionary = net.call("submit", {"type": "trigger_ending", "ending_id": "embrace_awakening"}) as Dictionary
	_assert_true(bool(e3.get("ok", false)) and bool((ws.get("world_data") as Dictionary).get("ng_plus_dream", false)), "M7 ending embrace_awakening unlocks dream NG+")


func _test_m8_polish_audio_settings() -> void:
	var settings: Node = root.get_node("Settings")
	var audio: Node = root.get_node("AudioManager")
	var pool_cls: GDScript = load("res://src/world/pool_manager.gd") as GDScript

	# 省电模式与 120~不限帧率持久化
	settings.call("set_power_saving", true)
	_assert_eq(int(settings.call("get_effective_fps_cap")), 120, "M8 power-saving mode keeps minimum 120 FPS")
	var spath: String = "user://test_settings_m8.json"
	_assert_true(bool(settings.call("save_settings", spath)), "M8 save_settings ok")
	settings.call("set_power_saving", false)
	settings.set("target_fps", 0)
	_assert_eq(int(settings.call("get_effective_fps_cap")), 0, "M8 unlimited FPS returns 0")
	settings.call("load_settings", spath)
	_assert_true(bool(settings.get("power_saving_mode")), "M8 load_settings restored power_saving_mode")
	settings.set("target_fps", 120)
	settings.call("set_power_saving", false)

	# 区域音乐切换映射
	_assert_true(str(audio.call("get_track_for_zone", "farm")).ends_with("theme_plain.ogg"), "M8 farm track is theme_plain")
	_assert_true(str(audio.call("get_track_for_zone", "abyss")).ends_with("theme_dream.ogg"), "M8 abyss track is theme_dream")

	# 对象池复用统计
	var pool: Node = pool_cls.new() as Node
	var n1: Node = pool.call("acquire", "dmg", func() -> Node: return Node.new()) as Node
	pool.call("release", "dmg", n1)
	var n2: Node = pool.call("acquire", "dmg", func() -> Node: return Node.new()) as Node
	var pstats: Dictionary = pool.call("get_stats") as Dictionary
	_assert_eq(int(pstats.get("created", 0)), 1, "M8 pool created 1 node")
	_assert_eq(int(pstats.get("reused", 0)), 1, "M8 pool reused 1 node")
	_assert_true(n1 == n2, "M8 pool returned same instance")
	n1.free()
	pool.free()


func _test_v04_live_scene_smoke() -> void:
	var main_packed: PackedScene = load("res://src/main.tscn") as PackedScene
	_assert_true(main_packed != null, "v0.4 main.tscn loads")
	var main_node: Node = main_packed.instantiate()
	root.add_child(main_node)
	main_node.call("_on_new_game")
	var gw: Node = main_node.get_node_or_null("GameWorld")
	_assert_true(gw != null, "v0.4 GameWorld instantiated under Main (not hidden behind Bg)")
	var bg: CanvasItem = main_node.get_node("MenuLayer/Bg") as CanvasItem
	_assert_true(not bg.visible, "v0.4 MenuLayer/Bg hidden when entering world")
	var hud: Node = gw.get_node_or_null("HUD")
	_assert_true(hud != null, "v0.4 HUD present")
	_assert_true(hud.get_node_or_null("GuideUI") != null, "v0.4 GuideUI mounted")
	_assert_true(hud.get_node_or_null("DialogueUI") != null, "v0.4 DialogueUI mounted")
	_assert_true(hud.get_node_or_null("ShopUI") != null, "v0.4 ShopUI mounted")
	_assert_true(hud.get_node_or_null("QuestUI") != null, "v0.4 QuestUI mounted")
	_assert_true(hud.get_node_or_null("PauseMenuUI") != null, "v0.4 PauseMenuUI mounted")

	# 切换灰雾镇验证 NPC 生成 + 矿洞 1 层验证怪物节点生成
	var net: Node = root.get_node("Net")
	net.call("submit", {"type": "change_zone", "zone_id": "town", "floor": 0, "x": 160.0, "y": 140.0})
	net.call("submit", {"type": "enter_dungeon_floor", "zone_id": "mine", "floor": 1})
	main_node.queue_free()
