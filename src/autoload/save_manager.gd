extends Node

## 存档管理：严格拆分 world.json 与 players/<player_id>.json，带 schema_version。

const DEFAULT_BASE_DIR: String = "user://saves"
const SCHEMA_VERSION: int = 1


func get_slot_dir(slot: String, base_dir: String = DEFAULT_BASE_DIR) -> String:
	return "%s/%s" % [base_dir, slot]


func save_slot(slot: String, base_dir: String = DEFAULT_BASE_DIR) -> bool:
	var slot_dir: String = get_slot_dir(slot, base_dir)
	var players_dir: String = "%s/players" % slot_dir
	DirAccess.make_dir_recursive_absolute(players_dir)

	var world_path: String = "%s/world.json" % slot_dir
	var snap: Dictionary = WorldState.serialize_world_snapshot()
	snap["schema_version"] = SCHEMA_VERSION
	if not _write_json(world_path, snap):
		return false

	for pid_var in WorldState.players.keys():
		var pid: int = int(pid_var)
		var p_path: String = "%s/%d.json" % [players_dir, pid]
		var p_data: Dictionary = WorldState.serialize_player(pid)
		p_data["schema_version"] = SCHEMA_VERSION
		if not _write_json(p_path, p_data):
			return false
	return true


func load_slot(slot: String, base_dir: String = DEFAULT_BASE_DIR) -> bool:
	var slot_dir: String = get_slot_dir(slot, base_dir)
	var world_path: String = "%s/world.json" % slot_dir
	if not FileAccess.file_exists(world_path):
		return false
	var snap: Dictionary = _read_json(world_path)
	if snap.is_empty():
		return false
	WorldState.apply_world_snapshot(snap)

	var players_dir: String = "%s/players" % slot_dir
	if DirAccess.dir_exists_absolute(players_dir):
		var dir: DirAccess = DirAccess.open(players_dir)
		if dir != null:
			WorldState.players.clear()
			WorldState.connected_players.clear()
			dir.list_dir_begin()
			var fname: String = dir.get_next()
			while fname != "":
				if not dir.current_is_dir() and fname.ends_with(".json"):
					var pid_str: String = fname.trim_suffix(".json")
					if pid_str.is_valid_int():
						var pid: int = pid_str.to_int()
						var p_data: Dictionary = _read_json("%s/%s" % [players_dir, fname])
						if not p_data.is_empty():
							WorldState.apply_player_data(pid, p_data)
				fname = dir.get_next()
			dir.list_dir_end()
	WorldState.ensure_player(Net.local_player_id)
	return true


func has_slot(slot: String, base_dir: String = DEFAULT_BASE_DIR) -> bool:
	return FileAccess.file_exists("%s/world.json" % get_slot_dir(slot, base_dir))


func _write_json(path: String, data: Dictionary) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func _read_json(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed as Dictionary
	return {}
