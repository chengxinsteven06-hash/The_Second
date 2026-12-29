extends Node

## 权威世界状态：所有修改游戏状态的操作都必须通过 apply_command(cmd) 执行。
## 实体统一使用 int entity_id；玩家统一使用 int player_id（单机固定为 1）。

signal command_handler_registered(cmd_type: String)

var world_seed: int = 20261230
var shared_gold: bool = true
var shared_wallet: int = 500
var next_entity_id: int = 1
var next_building_id: int = 1

var world_data: Dictionary = {}
var players: Dictionary = {}       # player_id (int) -> Dictionary
var entities: Dictionary = {}      # entity_id (int) -> Dictionary
var sleep_requests: Dictionary = {} # player_id (int) -> bool
var connected_players: Array[int] = [1]

var _command_handlers: Dictionary = {} # cmd_type (String) -> Callable
var _day_advance_hooks: Array[Callable] = []


func _ready() -> void:
	reset_world(20261230)


func reset_world(new_seed: int = 20261230) -> void:
	world_seed = new_seed
	RngService.seed_world(new_seed)
	shared_wallet = 500
	next_entity_id = 1
	next_building_id = 1
	entities.clear()
	players.clear()
	sleep_requests.clear()
	connected_players = [1]
	world_data = {
		"world_seed": world_seed,
		"farm_tiles": {},
		"shipping_bin": [],
		"buildings": {},
		"machines": {},
		"animals": {},
		"unlocked_elevators": {"mine": [1], "ruins": [1], "frost": [31], "abyss": [1]},
		"seals": {
			"east_forest": false,
			"south_coast": false,
			"west_ruins": false,
			"north_frost": false,
		},
		"blood_moon_active": false,
		"blood_moon_wave": 0,
		"blood_moon_defenses": {},
		"dungeon_drops": {},
		"ng_plus_dream": false,
		"ending_reached": "",
		"active_festival": "",
		"tutorial_flags": {
			"cleared_weed": false,
			"planted_crop": false,
			"visited_town": false,
			"picked_class": false,
			"entered_mine": false,
		},
		"cult_favor": 0,
		"sanctum_open": false,
	}
	GameClock.reset_clock()
	ensure_player(1, "守夜人")
	EventBus.world_reset.emit()


func register_command_handler(cmd_type: String, handler: Callable) -> void:
	_command_handlers[cmd_type] = handler
	command_handler_registered.emit(cmd_type)


func register_day_advance_hook(hook: Callable) -> void:
	if not _day_advance_hooks.has(hook):
		_day_advance_hooks.append(hook)


func alloc_entity_id() -> int:
	var eid: int = next_entity_id
	next_entity_id += 1
	return eid


func alloc_building_id() -> int:
	var bid: int = next_building_id
	next_building_id += 1
	return bid


func ensure_player(player_id: int, display_name: String = "旅人") -> Dictionary:
	if players.has(player_id):
		return players[player_id] as Dictionary
	var p: Dictionary = {
		"player_id": player_id,
		"name": display_name,
		"zone_id": "farm",
		"floor": 0,
		"x": 240.0,
		"y": 150.0,
		"facing_x": 0.0,
		"facing_y": 1.0,
		"hp": 100,
		"max_hp": 100,
		"sta": 100.0,
		"max_sta": 100.0,
		"mp": 50.0,
		"max_mp": 50.0,
		"sanity": 100.0,
		"max_sanity": 100.0,
		"gold": 500,
		"level": 1,
		"xp": 0,
		"talent_points": 0,
		"talents": {},
		"class_id": "",
		"base_class_id": "",
		"unlocked_hidden_classes": [],
		"omen": {},
		"active_omen_class": "",
		"active_omen_days_left": 0,
		"active_skills": [],
		"skill_runes": {},
		"learned_universal_skills": [],
		"inventory": [],
		"inventory_size": 15,
		"hotbar_index": 0,
		"equipment": {
			"main_hand": null,
			"off_hand": null,
			"head": null,
			"body": null,
			"boots": null,
			"accessory_1": null,
			"accessory_2": null,
		},
		"relics": [],
		"relic_slots": 2,
		"relic_compendium": [],
		"life_skills": {
			"farming": {"level": 1, "xp": 0, "spec5": "", "spec10": ""},
			"foraging": {"level": 1, "xp": 0, "spec5": "", "spec10": ""},
			"mining": {"level": 1, "xp": 0, "spec5": "", "spec10": ""},
			"fishing": {"level": 1, "xp": 0, "spec5": "", "spec10": ""},
			"cooking": {"level": 1, "xp": 0, "spec5": "", "spec10": ""},
			"smithing": {"level": 1, "xp": 0, "spec5": "", "spec10": ""},
		},
		"npc_bonds": {},
		"npc_gifted_today": {},
		"quests": {},
		"companion_npc": "",
		"godmode": false,
		"stats": {
			"atk": 8,
			"def": 2,
			"crit_rate": 0.05,
			"crit_dmg": 1.5,
			"atk_speed": 1.0,
			"move_speed": 88.0,
			"luck": 5,
			"sanity_resist": 0.0,
			"lifesteal": 0.0,
			"mining_speed": 1.0,
			"skill_dmg_mult": 1.0,
		},
		"last_attack_ms": 0,
		"skill_cooldowns": {},
		"active_form": "normal",
		"copied_elite_skill": "",
		"vessel_blessing": false,
	}
	players[player_id] = p
	if not connected_players.has(player_id):
		connected_players.append(player_id)
	return p


func get_player(player_id: int) -> Dictionary:
	if not players.has(player_id):
		return ensure_player(player_id)
	return players[player_id] as Dictionary


func get_gold(player_id: int) -> int:
	if shared_gold:
		return shared_wallet
	return int(get_player(player_id).get("gold", 0))


func add_gold(player_id: int, amount: int) -> void:
	if shared_gold:
		shared_wallet = maxi(0, shared_wallet + amount)
		for pid_var in players.keys():
			var pid: int = int(pid_var)
			var p_ref: Dictionary = players[pid] as Dictionary
			p_ref["gold"] = shared_wallet
			EventBus.player_updated.emit(pid, p_ref)
	else:
		var p: Dictionary = get_player(player_id)
		p["gold"] = maxi(0, int(p.get("gold", 0)) + amount)
		EventBus.player_updated.emit(player_id, p)


func spend_gold(player_id: int, amount: int) -> bool:
	if amount <= 0:
		return true
	if get_gold(player_id) < amount:
		return false
	add_gold(player_id, -amount)
	return true


func spawn_entity(data: Dictionary) -> int:
	var eid: int = alloc_entity_id()
	var copy_d: Dictionary = data.duplicate(true)
	copy_d["entity_id"] = eid
	entities[eid] = copy_d
	EventBus.entity_spawned.emit(eid, copy_d)
	return eid


func remove_entity(eid: int) -> void:
	if entities.has(eid):
		entities.erase(eid)
		EventBus.entity_removed.emit(eid)


func get_entities_in_zone(zone_id: String, floor_num: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for eid_var in entities.keys():
		var e: Dictionary = entities[eid_var] as Dictionary
		if str(e.get("zone_id", "")) == zone_id and int(e.get("floor", 0)) == floor_num:
			out.append(e)
	return out


func apply_command(cmd: Dictionary) -> Dictionary:
	var cmd_type: String = str(cmd.get("type", ""))
	var player_id: int = int(cmd.get("player_id", 1))
	if cmd_type == "":
		return {"ok": false, "error": "empty_command"}

	# 内置基础指令（M0/M1）
	match cmd_type:
		"move":
			return _cmd_move(player_id, cmd)
		"change_zone":
			return _cmd_change_zone(player_id, cmd)
		"request_sleep":
			return request_sleep(player_id)
		"cancel_sleep":
			sleep_requests.erase(player_id)
			EventBus.sleep_state_changed.emit(player_id, false)
			return {"ok": true, "sleeping": false}
		"force_advance_day":
			advance_day()
			return {"ok": true, "day": GameClock.day, "season": GameClock.season, "year": GameClock.year}
		"pass_out":
			return _cmd_pass_out(player_id, str(cmd.get("reason", "late")))
		"inspect_seal":
			GameClock.mark_first_seal_inspected()
			return {"ok": true, "soft_landing": GameClock.is_soft_landing()}
		"set_time":
			GameClock.set_time(int(cmd.get("hour", 6)), int(cmd.get("minute", 0)))
			return {"ok": true, "time": GameClock.get_time_text()}
		"set_day":
			GameClock.set_day_number(int(cmd.get("day", 1)))
			return {"ok": true, "day": GameClock.day}
		"set_godmode":
			var pg: Dictionary = get_player(player_id)
			pg["godmode"] = bool(cmd.get("enabled", not bool(pg.get("godmode", false))))
			EventBus.player_updated.emit(player_id, pg)
			return {"ok": true, "godmode": pg["godmode"]}

	if _command_handlers.has(cmd_type):
		var handler: Callable = _command_handlers[cmd_type] as Callable
		return handler.call(player_id, cmd) as Dictionary

	return {"ok": false, "error": "unknown_command:" + cmd_type}


func _cmd_move(player_id: int, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = get_player(player_id)
	var nx: float = float(cmd.get("x", p.get("x", 0.0)))
	var ny: float = float(cmd.get("y", p.get("y", 0.0)))
	var sprint: bool = bool(cmd.get("sprint", false))
	var dt: float = float(cmd.get("dt", 0.0))
	if sprint and dt > 0.0:
		var sta: float = float(p.get("sta", 0.0))
		if sta > 0.0:
			p["sta"] = maxf(0.0, sta - 18.0 * dt)
	p["x"] = nx
	p["y"] = ny
	if cmd.has("facing_x"):
		p["facing_x"] = float(cmd.get("facing_x", 0.0))
	if cmd.has("facing_y"):
		p["facing_y"] = float(cmd.get("facing_y", 1.0))
	EventBus.player_updated.emit(player_id, p)
	return {"ok": true, "x": nx, "y": ny}


func _cmd_change_zone(player_id: int, cmd: Dictionary) -> Dictionary:
	var p: Dictionary = get_player(player_id)
	var zone_id: String = str(cmd.get("zone_id", "farm"))
	var floor_num: int = int(cmd.get("floor", 0))
	p["zone_id"] = zone_id
	p["floor"] = floor_num
	if cmd.has("x"):
		p["x"] = float(cmd.get("x", 240.0))
	if cmd.has("y"):
		p["y"] = float(cmd.get("y", 150.0))
	var tflags: Dictionary = world_data.get("tutorial_flags", {}) as Dictionary
	if zone_id == "town":
		tflags["visited_town"] = true
	elif zone_id == "mine":
		tflags["entered_mine"] = true
	world_data["tutorial_flags"] = tflags
	EventBus.zone_changed.emit(player_id, zone_id, floor_num)
	EventBus.player_updated.emit(player_id, p)
	return {"ok": true, "zone_id": zone_id, "floor": floor_num}


func request_sleep(player_id: int) -> Dictionary:
	sleep_requests[player_id] = true
	EventBus.sleep_state_changed.emit(player_id, true)
	var all_ready: bool = true
	for pid in connected_players:
		if not bool(sleep_requests.get(pid, false)):
			all_ready = false
			break
	if all_ready:
		advance_day()
		return {"ok": true, "day_advanced": true, "day": GameClock.day, "season": GameClock.season, "year": GameClock.year}
	return {"ok": true, "day_advanced": false, "waiting": true}


func advance_day() -> void:
	sleep_requests.clear()
	GameClock.advance_day()
	# 春第 7 天开放转职圣堂
	if GameClock.get_total_days() >= 7:
		world_data["sanctum_open"] = true
	# 玩家每日恢复
	for pid_var in players.keys():
		var pid: int = int(pid_var)
		var p: Dictionary = players[pid] as Dictionary
		p["hp"] = int(p.get("max_hp", 100))
		p["sta"] = float(p.get("max_sta", 100.0))
		p["mp"] = float(p.get("max_mp", 50.0))
		p["sanity"] = float(p.get("max_sanity", 100.0))
		p["npc_gifted_today"] = {}
		var omen_days: int = int(p.get("active_omen_days_left", 0))
		if omen_days > 0:
			omen_days -= 1
			p["active_omen_days_left"] = omen_days
			if omen_days == 0:
				p["active_omen_class"] = ""
		EventBus.sleep_state_changed.emit(pid, false)
		EventBus.player_updated.emit(pid, p)
	# 调用子系统日结算钩子（农场、售卖箱、机器、动物、节日等）
	for hook in _day_advance_hooks:
		hook.call()
	# 每日自动存档
	if not Net.is_client():
		SaveManager.save_slot("autosave")


func _cmd_pass_out(player_id: int, reason: String) -> Dictionary:
	var p: Dictionary = get_player(player_id)
	var cur_gold: int = get_gold(player_id)
	var loss: int = mini(1000, int(floor(float(cur_gold) * 0.1)))
	if not bool(p.get("godmode", false)) and loss > 0:
		spend_gold(player_id, loss)
	p["zone_id"] = "farm"
	p["floor"] = 0
	p["x"] = 240.0
	p["y"] = 120.0
	EventBus.player_passed_out.emit(player_id, reason, loss)
	EventBus.zone_changed.emit(player_id, "farm", 0)
	if reason == "late":
		advance_day()
	return {"ok": true, "gold_lost": loss, "reason": reason}


func serialize_world_snapshot() -> Dictionary:
	return {
		"schema_version": 1,
		"world_seed": world_seed,
		"shared_gold": shared_gold,
		"shared_wallet": shared_wallet,
		"next_entity_id": next_entity_id,
		"next_building_id": next_building_id,
		"clock": GameClock.to_dict(),
		"world_data": world_data.duplicate(true),
		"entities": entities.duplicate(true),
	}


func apply_world_snapshot(snap: Dictionary) -> void:
	world_seed = int(snap.get("world_seed", 20261230))
	RngService.seed_world(world_seed)
	shared_gold = bool(snap.get("shared_gold", true))
	shared_wallet = int(snap.get("shared_wallet", 500))
	next_entity_id = int(snap.get("next_entity_id", 1))
	next_building_id = int(snap.get("next_building_id", 1))
	var wd: Variant = snap.get("world_data", {})
	if typeof(wd) == TYPE_DICTIONARY:
		world_data = (wd as Dictionary).duplicate(true)
	var ents: Variant = snap.get("entities", {})
	entities.clear()
	if typeof(ents) == TYPE_DICTIONARY:
		for k in (ents as Dictionary).keys():
			entities[int(k)] = ((ents as Dictionary)[k] as Dictionary).duplicate(true)
	var clk: Variant = snap.get("clock", {})
	if typeof(clk) == TYPE_DICTIONARY:
		GameClock.from_dict(clk as Dictionary)
	EventBus.world_reset.emit()


func serialize_player(player_id: int) -> Dictionary:
	return get_player(player_id).duplicate(true)


func apply_player_data(player_id: int, data: Dictionary) -> void:
	var copy_d: Dictionary = data.duplicate(true)
	copy_d["player_id"] = player_id
	players[player_id] = copy_d
	if not connected_players.has(player_id):
		connected_players.append(player_id)
	EventBus.player_updated.emit(player_id, copy_d)
