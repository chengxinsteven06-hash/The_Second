extends PanelContainer

## 调试控制台（按 ~ 开关）：支持 give, time, day, level, sanity, tp, omen, spawn, godmode。

@onready var _output: RichTextLabel = $VBox/Output
@onready var _input: LineEdit = $VBox/Input


func _ready() -> void:
	visible = false
	_input.text_submitted.connect(_on_submit)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_console"):
		visible = not visible
		if visible:
			_input.grab_focus()
		get_viewport().set_input_as_handled()


func execute_line(line: String) -> String:
	var parts: PackedStringArray = line.strip_edges().split(" ", false)
	if parts.is_empty():
		return ""
	var cmd: String = parts[0].to_lower()
	var pid: int = Net.local_player_id
	match cmd:
		"give":
			if parts.size() < 2:
				return "用法: give <item_id> [qty]"
			var qty: int = parts[2].to_int() if parts.size() >= 3 else 1
			var r: Dictionary = Net.submit(Commands.add_item(parts[1], qty))
			return "give -> " + str(r)
		"time":
			if parts.size() < 2:
				return "用法: time <hh:mm>"
			var hm: PackedStringArray = parts[1].split(":")
			var h: int = hm[0].to_int()
			var m: int = hm[1].to_int() if hm.size() >= 2 else 0
			return "time -> " + str(Net.submit({"type": "set_time", "hour": h, "minute": m}))
		"day":
			if parts.size() < 2:
				return "用法: day <n>"
			return "day -> " + str(Net.submit({"type": "set_day", "day": parts[1].to_int()}))
		"level":
			if parts.size() < 2:
				return "用法: level <n>"
			var p: Dictionary = WorldState.get_player(pid)
			p["level"] = maxi(1, parts[1].to_int())
			p["talent_points"] = int(p.get("level", 1))
			EventBus.player_updated.emit(pid, p)
			return "level -> %d" % int(p["level"])
		"sanity":
			if parts.size() < 2:
				return "用法: sanity <n>"
			var ps: Dictionary = WorldState.get_player(pid)
			ps["sanity"] = clampf(parts[1].to_float(), 0.0, float(ps.get("max_sanity", 100.0)))
			EventBus.sanity_changed.emit(pid, float(ps["sanity"]), "debug")
			EventBus.player_updated.emit(pid, ps)
			return "sanity -> %.1f" % float(ps["sanity"])
		"tp":
			if parts.size() < 2:
				return "用法: tp <zone> [floor]"
			var fl: int = parts[2].to_int() if parts.size() >= 3 else 0
			return "tp -> " + str(Net.submit(Commands.change_zone(parts[1], fl, 160.0, 120.0)))
		"omen":
			if parts.size() < 3:
				return "用法: omen <hidden_id> <n>"
			var po: Dictionary = WorldState.get_player(pid)
			var omen_map: Dictionary = po.get("omen", {}) as Dictionary
			omen_map[parts[1]] = parts[2].to_int()
			po["omen"] = omen_map
			return "omen[%s] = %d" % [parts[1], parts[2].to_int()]
		"spawn":
			if parts.size() < 2:
				return "用法: spawn <monster_id>"
			var psp: Dictionary = WorldState.get_player(pid)
			var eid: int = WorldState.spawn_entity({
				"kind": "monster",
				"monster_id": parts[1],
				"zone_id": str(psp.get("zone_id", "farm")),
				"floor": int(psp.get("floor", 0)),
				"x": float(psp.get("x", 160.0)) + 48.0,
				"y": float(psp.get("y", 120.0)),
				"hp": 50,
				"max_hp": 50,
			})
			return "spawned entity_id=%d" % eid
		"godmode":
			return "godmode -> " + str(Net.submit({"type": "set_godmode"}))
	return "未知指令: " + cmd


func _on_submit(text: String) -> void:
	var result: String = execute_line(text)
	if result != "":
		_output.append_text("> %s\n%s\n" % [text, result])
	_input.clear()
