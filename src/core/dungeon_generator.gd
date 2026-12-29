extends Node

## 地下城随机楼层生成器：使用世界种子 + 区域 + 层数生成确定性房间布局与电梯存档点（每 5 层）。
class_name DungeonGenerator


static func generate_floor(zone_id: String, floor_num: int) -> Dictionary:
	var rng: RandomNumberGenerator = RngService.derive_rng(&"dungeon_floor", "%s_%d" % [zone_id, floor_num])
	var templates: Array = Registry.dungeon_rooms.get("templates", ["combat", "treasure", "trap"]) as Array
	var room_count: int = clampi(4 + rng.randi_range(0, 3), 4, 8)
	var rooms: Array[Dictionary] = []
	for i in range(room_count):
		var rtype: String = "combat"
		if i == 0:
			rtype = "entrance"
		elif (floor_num % 10 == 0 or (zone_id == "ruins" and floor_num == 20) or (zone_id == "frost" and floor_num == 60)) and i == room_count - 1:
			rtype = "boss" if ((zone_id == "ruins" and floor_num == 20) or (zone_id == "frost" and floor_num == 60)) else "elite"
		else:
			rtype = str(templates[rng.randi_range(0, templates.size() - 1)])
			if rtype == "boss":
				rtype = "combat"
		rooms.append({"index": i, "type": rtype, "x": i * 160, "y": 0})

	var ore_id: String = "ore_iron"
	if zone_id == "abyss":
		ore_id = "ore_abyss"
	elif zone_id == "frost":
		ore_id = "ore_frost"
	elif floor_num >= 15:
		ore_id = "ore_shadow"

	var monster_id: String = "mine_slime"
	match zone_id:
		"mine": monster_id = "mine_goblin" if floor_num >= 5 else "mine_slime"
		"ruins": monster_id = "ruins_hound"
		"frost": monster_id = "frost_wraith"
		"abyss": monster_id = "abyss_spawn"

	return {
		"zone_id": zone_id,
		"floor": floor_num,
		"seed": rng.seed,
		"has_elevator": (floor_num == 1 or floor_num % 5 == 0),
		"rooms": rooms,
		"ore_id": ore_id,
		"ore_count": rng.randi_range(3, 6),
		"monster_id": monster_id,
		"monster_count": rng.randi_range(3, 6),
		"loot_tier": clampi(1 + floor_num / 10, 1, 5),
	}


static func unlock_elevator(zone_id: String, floor_num: int) -> void:
	if floor_num != 1 and floor_num % 5 != 0:
		return
	var elevs: Dictionary = WorldState.world_data.get("unlocked_elevators", {}) as Dictionary
	var list: Array = elevs.get(zone_id, [1]) as Array
	if not list.has(floor_num):
		list.append(floor_num)
		list.sort()
		elevs[zone_id] = list
		WorldState.world_data["unlocked_elevators"] = elevs
