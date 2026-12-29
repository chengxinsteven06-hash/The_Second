extends Node

## 农场核心系统：腐土净化、耕作、浇水、按天生长结算、品质、异种作物异变光环、洒水器与售卖箱。
class_name FarmSystem

const MUTATION_CHANCE: float = 0.08


static func register() -> void:
	WorldState.register_command_handler("use_tool", _cmd_use_tool)
	WorldState.register_command_handler("purify_soil", _cmd_purify_soil)
	WorldState.register_command_handler("plant", _cmd_plant)
	WorldState.register_command_handler("harvest", _cmd_harvest)
	WorldState.register_command_handler("ship_item", _cmd_ship_item)
	WorldState.register_command_handler("place_farm_object", _cmd_place_farm_object)
	WorldState.register_day_advance_hook(settle_new_day)


static func pos_key(tx: int, ty: int) -> String:
	return "%d,%d" % [tx, ty]


static func get_tile(tx: int, ty: int) -> Dictionary:
	var tiles: Dictionary = WorldState.world_data.get("farm_tiles", {}) as Dictionary
	var key: String = pos_key(tx, ty)
	if tiles.has(key):
		return tiles[key] as Dictionary
	return {"state": "grass", "crop_id": "", "days_grown": 0, "mature": false, "obj": "", "has_weed": false}


static func set_tile(tx: int, ty: int, data: Dictionary) -> void:
	var tiles: Dictionary = WorldState.world_data.get("farm_tiles", {}) as Dictionary
	var key: String = pos_key(tx, ty)
	tiles[key] = data
	WorldState.world_data["farm_tiles"] = tiles
	EventBus.farm_tile_changed.emit(key, data)


static func seed_initial_farm_layout() -> void:
	var tiles: Dictionary = WorldState.world_data.get("farm_tiles", {}) as Dictionary
	if not tiles.is_empty():
		return
	# 初始可用耕作区 (8..18, 6..11)，边缘散布腐化土地与杂草供玩家清理/净化
	for ty in range(5, 13):
		for tx in range(7, 21):
			if tx >= 18 or ty >= 11:
				set_tile(tx, ty, {"state": "corrupt", "crop_id": "", "days_grown": 0, "mature": false, "obj": "", "has_weed": false})
			elif (tx + ty) % 7 == 0 and tx >= 9 and ty <= 10:
				set_tile(tx, ty, {"state": "grass", "crop_id": "", "days_grown": 0, "mature": false, "obj": "", "has_weed": true})


static func settle_new_day() -> void:
	_settle_shipping_bin()
	_settle_crops_and_sprinklers()


static func _settle_shipping_bin() -> void:
	var bin: Array = WorldState.world_data.get("shipping_bin", []) as Array
	if bin.is_empty():
		return
	var total: int = 0
	for entry_var in bin:
		var entry: Dictionary = entry_var as Dictionary
		var item_id: String = str(entry.get("item_id", ""))
		var qty: int = int(entry.get("qty", 0))
		var quality: int = int(entry.get("quality", 0))
		var def: Dictionary = Registry.get_item(item_id)
		var base_price: int = int(def.get("sell_price", 5))
		var q_mult: float = 1.0 + float(quality) * 0.25
		# 农夫专精（任意玩家 Lv5 农夫则 +10%）
		if _any_player_has_spec("farming", "spec5", "farmer"):
			q_mult *= 1.1
		total += int(round(float(base_price) * q_mult)) * qty
	WorldState.world_data["shipping_bin"] = []
	if total > 0:
		WorldState.add_gold(1, total)
		EventBus.shipping_settled.emit(total)


static func _settle_crops_and_sprinklers() -> void:
	var tiles: Dictionary = WorldState.world_data.get("farm_tiles", {}) as Dictionary
	var raining: bool = GameClock.is_raining()
	var eldritch_positions: Array[Vector2i] = []
	var has_xenobotanist: bool = _any_player_has_spec("farming", "spec10", "xenobotanist")

	# 1. 收集洒水器覆盖格
	var sprinkled: Dictionary = {}
	for key_var in tiles.keys():
		var t: Dictionary = tiles[key_var] as Dictionary
		var obj_id: String = str(t.get("obj", ""))
		if obj_id.begins_with("sprinkler_t"):
			var tier: int = int(obj_id.trim_prefix("sprinkler_t"))
			var parts: PackedStringArray = str(key_var).split(",")
			var sx: int = parts[0].to_int()
			var sy: int = parts[1].to_int()
			var radius: int = tier
			for dy in range(-radius, radius + 1):
				for dx in range(-radius, radius + 1):
					if tier == 1 and abs(dx) + abs(dy) > 1:
						continue
					sprinkled[pos_key(sx + dx, sy + dy)] = true

	# 2. 作物生长
	for key_var in tiles.keys():
		var key: String = str(key_var)
		var t: Dictionary = tiles[key_var] as Dictionary
		var state: String = str(t.get("state", "grass"))
		var crop_id: String = str(t.get("crop_id", ""))
		var watered: bool = (state == "watered") or raining or sprinkled.has(key)
		if crop_id != "":
			var cdef: Dictionary = Registry.get_crop(crop_id)
			var grow_days: int = maxi(1, int(cdef.get("grow_days", 4)))
			var seasons: Array = cdef.get("seasons", []) as Array
			var in_season: bool = seasons.is_empty() or seasons.has(GameClock.season) or bool(t.get("greenhouse", false))
			if watered and in_season and not bool(t.get("mature", false)):
				var grown: int = int(t.get("days_grown", 0)) + 1
				t["days_grown"] = grown
				if grown >= grow_days:
					t["mature"] = true
			if bool(cdef.get("eldritch", false)):
				var parts: PackedStringArray = key.split(",")
				eldritch_positions.append(Vector2i(parts[0].to_int(), parts[1].to_int()))
		# 新的一天干湿重置（雨天/洒水器会再次湿润）
		if state == "watered":
			t["state"] = "tilled"
		if raining and str(t.get("state", "")) == "tilled":
			t["state"] = "watered"
		elif sprinkled.has(key) and str(t.get("state", "")) == "tilled":
			t["state"] = "watered"
		tiles[key] = t
		EventBus.farm_tile_changed.emit(key, t)

	# 3. 异种作物邻近异变光环
	if not has_xenobotanist:
		for ep in eldritch_positions:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nk: String = pos_key(ep.x + dx, ep.y + dy)
					if not tiles.has(nk):
						continue
					var nt: Dictionary = tiles[nk] as Dictionary
					var ncid: String = str(nt.get("crop_id", ""))
					if ncid == "":
						continue
					var ncdef: Dictionary = Registry.get_crop(ncid)
					if bool(ncdef.get("eldritch", false)):
						continue
					if RngService.roll(&"crop_mutation", MUTATION_CHANCE, "%d_%s" % [GameClock.get_total_days(), nk]):
						nt["crop_id"] = "whisper_pumpkin"
						nt["days_grown"] = 0
						nt["mature"] = false
						tiles[nk] = nt
						EventBus.farm_tile_changed.emit(nk, nt)


static func grow_random_crop_one_day() -> bool:
	var tiles: Dictionary = WorldState.world_data.get("farm_tiles", {}) as Dictionary
	var candidates: Array[String] = []
	for key_var in tiles.keys():
		var t: Dictionary = tiles[key_var] as Dictionary
		if str(t.get("crop_id", "")) != "" and not bool(t.get("mature", false)):
			candidates.append(str(key_var))
	if candidates.is_empty():
		return false
	var chosen_key: String = str(RngService.pick_one(&"harvest_heart", candidates, str(GameClock.minute_of_day)))
	var tile: Dictionary = tiles[chosen_key] as Dictionary
	var cdef: Dictionary = Registry.get_crop(str(tile.get("crop_id", "")))
	var grow_days: int = maxi(1, int(cdef.get("grow_days", 4)))
	tile["days_grown"] = int(tile.get("days_grown", 0)) + 1
	if int(tile["days_grown"]) >= grow_days:
		tile["mature"] = true
	tiles[chosen_key] = tile
	EventBus.farm_tile_changed.emit(chosen_key, tile)
	return true


static func _any_player_has_spec(skill_id: String, tier_key: String, spec_name: String) -> bool:
	for pid_var in WorldState.players.keys():
		var p: Dictionary = WorldState.players[pid_var] as Dictionary
		var ls: Dictionary = p.get("life_skills", {}) as Dictionary
		var s: Dictionary = ls.get(skill_id, {}) as Dictionary
		if str(s.get(tier_key, "")) == spec_name:
			return true
	return false


static func _consume_sta(player_id: int, cost: float) -> bool:
	var p: Dictionary = WorldState.get_player(player_id)
	if bool(p.get("godmode", false)):
		return true
	var sta: float = float(p.get("sta", 0.0))
	if sta < cost:
		return false
	p["sta"] = maxf(0.0, sta - cost)
	EventBus.player_updated.emit(player_id, p)
	return true


static func _cmd_use_tool(player_id: int, cmd: Dictionary) -> Dictionary:
	var tool_id: String = str(cmd.get("tool_id", ""))
	var tx: int = int(cmd.get("tx", 0))
	var ty: int = int(cmd.get("ty", 0))
	var t: Dictionary = get_tile(tx, ty)
	var state: String = str(t.get("state", "grass"))

	match tool_id:
		"tool_hoe":
			if state == "corrupt":
				return {"ok": false, "error": "soil_is_corrupt"}
			if not _consume_sta(player_id, 2.0):
				return {"ok": false, "error": "no_stamina"}
			if state == "grass" and not bool(t.get("has_weed", false)):
				t["state"] = "tilled"
				set_tile(tx, ty, t)
				return {"ok": true, "state": "tilled"}
			return {"ok": false, "error": "cannot_till"}
		"tool_watering_can":
			if state != "tilled" and state != "watered":
				return {"ok": false, "error": "not_tilled"}
			if not _consume_sta(player_id, 1.5):
				return {"ok": false, "error": "no_stamina"}
			t["state"] = "watered"
			set_tile(tx, ty, t)
			return {"ok": true, "state": "watered"}
		"tool_scythe":
			if bool(t.get("has_weed", false)):
				t["has_weed"] = false
				set_tile(tx, ty, t)
				InventorySystem.add_item(player_id, "fiber", 1)
				var tflags: Dictionary = WorldState.world_data.get("tutorial_flags", {}) as Dictionary
				tflags["cleared_weed"] = true
				WorldState.world_data["tutorial_flags"] = tflags
				return {"ok": true, "cleared": "weed"}
			return {"ok": false, "error": "nothing_to_cut"}
		"tool_axe", "tool_pickaxe":
			if not _consume_sta(player_id, 3.0):
				return {"ok": false, "error": "no_stamina"}
			return {"ok": true, "tool": tool_id}
	return {"ok": false, "error": "unknown_tool"}


static func _cmd_purify_soil(player_id: int, cmd: Dictionary) -> Dictionary:
	var tx: int = int(cmd.get("tx", 0))
	var ty: int = int(cmd.get("ty", 0))
	var t: Dictionary = get_tile(tx, ty)
	if str(t.get("state", "grass")) != "corrupt":
		return {"ok": false, "error": "not_corrupt"}
	if not InventorySystem.consume_item(player_id, "purification_salt", 1):
		return {"ok": false, "error": "need_purification_salt"}
	t["state"] = "grass"
	set_tile(tx, ty, t)
	return {"ok": true, "state": "grass"}


static func _cmd_plant(player_id: int, cmd: Dictionary) -> Dictionary:
	var tx: int = int(cmd.get("tx", 0))
	var ty: int = int(cmd.get("ty", 0))
	var seed_id: String = str(cmd.get("seed_id", ""))
	var t: Dictionary = get_tile(tx, ty)
	var state: String = str(t.get("state", "grass"))
	if state != "tilled" and state != "watered":
		return {"ok": false, "error": "soil_not_tilled"}
	if str(t.get("crop_id", "")) != "":
		return {"ok": false, "error": "already_planted"}
	var sdef: Dictionary = Registry.get_item(seed_id)
	var crop_id: String = str(sdef.get("crop_id", ""))
	if crop_id == "":
		return {"ok": false, "error": "invalid_seed"}
	var cdef: Dictionary = Registry.get_crop(crop_id)
	var seasons: Array = cdef.get("seasons", []) as Array
	if not seasons.is_empty() and not seasons.has(GameClock.season) and not bool(t.get("greenhouse", false)):
		return {"ok": false, "error": "wrong_season"}
	if not InventorySystem.consume_item(player_id, seed_id, 1):
		return {"ok": false, "error": "no_seed"}
	t["crop_id"] = crop_id
	t["days_grown"] = 0
	t["mature"] = false
	set_tile(tx, ty, t)
	var tflags: Dictionary = WorldState.world_data.get("tutorial_flags", {}) as Dictionary
	tflags["planted_crop"] = true
	WorldState.world_data["tutorial_flags"] = tflags
	return {"ok": true, "crop_id": crop_id}


static func _cmd_harvest(player_id: int, cmd: Dictionary) -> Dictionary:
	var tx: int = int(cmd.get("tx", 0))
	var ty: int = int(cmd.get("ty", 0))
	var t: Dictionary = get_tile(tx, ty)
	var crop_id: String = str(t.get("crop_id", ""))
	if crop_id == "" or not bool(t.get("mature", false)):
		return {"ok": false, "error": "not_ready"}
	var cdef: Dictionary = Registry.get_crop(crop_id)
	var harvest_item: String = str(cdef.get("harvest_item", crop_id))
	var p: Dictionary = WorldState.get_player(player_id)
	var ls: Dictionary = p.get("life_skills", {}) as Dictionary
	var farm_lvl: int = int((ls.get("farming", {}) as Dictionary).get("level", 1))
	var r: float = RngService.next_rng(&"crop_quality", "%d_%d" % [tx, ty]).randf()
	var bonus: float = float(farm_lvl) * 0.03
	if str((ls.get("farming", {}) as Dictionary).get("spec10", "")) == "bountiful":
		bonus += 0.2
	var quality: int = 0
	if r < 0.05 + bonus * 0.3:
		quality = 3
	elif r < 0.18 + bonus * 0.6:
		quality = 2
	elif r < 0.40 + bonus:
		quality = 1
	InventorySystem.add_item(player_id, harvest_item, 1, {"quality": quality})
	t["crop_id"] = ""
	t["days_grown"] = 0
	t["mature"] = false
	set_tile(tx, ty, t)
	EventBus.crop_harvested.emit(player_id, harvest_item, 1, quality)
	return {"ok": true, "item_id": harvest_item, "quality": quality}


static func _cmd_ship_item(player_id: int, cmd: Dictionary) -> Dictionary:
	var slot_index: int = int(cmd.get("slot_index", -1))
	var qty: int = int(cmd.get("qty", 1))
	var removed: Dictionary = InventorySystem.remove_at_slot(player_id, slot_index, qty)
	if removed.is_empty():
		return {"ok": false, "error": "empty_slot"}
	var bin: Array = WorldState.world_data.get("shipping_bin", []) as Array
	bin.append({
		"item_id": str(removed.get("item_id", "")),
		"qty": int(removed.get("qty", 1)),
		"quality": int(removed.get("quality", 0)),
	})
	WorldState.world_data["shipping_bin"] = bin
	return {"ok": true, "shipped": removed}


static func _cmd_place_farm_object(player_id: int, cmd: Dictionary) -> Dictionary:
	var obj_id: String = str(cmd.get("obj_id", ""))
	var tx: int = int(cmd.get("tx", 0))
	var ty: int = int(cmd.get("ty", 0))
	if not InventorySystem.consume_item(player_id, obj_id, 1):
		return {"ok": false, "error": "missing_object"}
	var t: Dictionary = get_tile(tx, ty)
	t["obj"] = obj_id
	set_tile(tx, ty, t)
	return {"ok": true, "obj": obj_id}
