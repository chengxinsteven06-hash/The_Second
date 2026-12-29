extends SceneTree

## M9 自动化双进程局域网回环测试（127.0.0.1:24567）：
## 验证：客户端连接拿 player_id=2、独立职业、联机耕种同步、全员睡觉才推进天数。

var _role: String = "host"
var _port: int = 24567
var _elapsed: float = 0.0
var _step: int = 0
var _ready_flag: bool = false
var _systems: GDScript = null
var _net: Node = null
var _ws: Node = null
var _clock: Node = null
var _eb: Node = null


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		elif arg.begins_with("--port="):
			_port = arg.trim_prefix("--port=").to_int()
	call_deferred("_setup")


func _setup() -> void:
	_systems = load("res://src/core/game_systems.gd") as GDScript
	_systems.call("register_all")
	_net = root.get_node("Net")
	_ws = root.get_node("WorldState")
	_clock = root.get_node("GameClock")
	_eb = root.get_node("EventBus")
	_ws.call("reset_world", 909)
	var farm_cls: GDScript = load("res://src/core/farm_system.gd") as GDScript
	var inv_cls: GDScript = load("res://src/core/inventory_system.gd") as GDScript
	farm_cls.call("seed_initial_farm_layout")
	inv_cls.call("grant_starter_kit", 1)

	if _role == "host":
		var err: Error = _net.call("host_server", _port, 4) as Error
		if err != OK:
			printerr("MP_HOST_FAIL: bind error ", err)
			quit(1)
			return
		_net.call("submit", {"type": "select_class", "class_id": "swordsman"})
		_eb.connect("net_player_joined", _on_host_peer_joined)
		_eb.connect("day_advanced", _on_day_advanced)
		print("MP_HOST_LISTENING port=%d" % _port)
	else:
		_eb.connect("net_status_changed", _on_client_status)
		_eb.connect("day_advanced", _on_day_advanced)
		var err_c: Error = _net.call("join_server", "127.0.0.1", _port) as Error
		if err_c != OK:
			printerr("MP_CLIENT_FAIL: connect error ", err_c)
			quit(1)
			return
		print("MP_CLIENT_CONNECTING port=%d" % _port)
	_ready_flag = true


func _on_host_peer_joined(pid: int, _name: String) -> void:
	print("MP_HOST_PEER_JOINED pid=%d" % pid)
	_net.call("submit", {"type": "add_item", "player_id": pid, "item_id": "seed_ash_wheat", "qty": 4})
	_net.call("submit", {"type": "use_tool", "player_id": 1, "tool_id": "tool_hoe", "tx": 10, "ty": 8})
	_step = 1


func _on_client_status(status: String, peer_id: int) -> void:
	print("MP_CLIENT_STATUS %s id=%d" % [status, peer_id])
	if status == "ready":
		_step = 1


func _on_day_advanced(_y: int, _s: String, day: int, _w: String) -> void:
	if _role == "host":
		print("MP_HOST_DAY=%d" % day)
		if day == 2:
			_step = 99
	else:
		print("MP_CLIENT_DAY=%d" % day)
		if day == 2:
			_step = 99


func _process(delta: float) -> bool:
	if not _ready_flag:
		return false
	_elapsed += delta
	if _elapsed > 10.0:
		printerr("MP_%s_TIMEOUT step=%d" % [_role.to_upper(), _step])
		_net.call("disconnect_session")
		quit(1)
		return true

	if _role == "client":
		if _step == 1 and _elapsed > 0.3:
			_step = 2
			_net.call("submit", {"type": "select_class", "class_id": "arcanist"})
			_net.call("submit", {"type": "plant", "tx": 10, "ty": 8, "seed_id": "seed_ash_wheat"})
		elif _step == 2 and _elapsed > 0.8:
			_step = 3
			_net.call("submit", {"type": "request_sleep"})
		elif _step == 99:
			var cp: Dictionary = _ws.call("get_player", int(_net.get("local_player_id"))) as Dictionary
			var ok_class: bool = (str(cp.get("class_id", "")) == "arcanist")
			var ok_day: bool = (int(_clock.get("day")) == 2)
			var ok_pid: bool = (int(_net.get("local_player_id")) == 2)
			_net.call("disconnect_session")
			if ok_class and ok_day and ok_pid:
				print("MP_CLIENT_PASS pid=2 class=arcanist day=2")
				quit(0)
			else:
				printerr("MP_CLIENT_FAIL pid=%s class=%s day=%s" % [str(_net.get("local_player_id")), str(cp.get("class_id", "")), str(_clock.get("day"))])
				quit(1)
			return true
	else:
		if _step == 1 and _elapsed > 0.6:
			_step = 2
			var sleep_r: Dictionary = _net.call("submit", {"type": "request_sleep"}) as Dictionary
			print("MP_HOST_SLEEP_ALONE day_advanced=%s" % str(sleep_r.get("day_advanced", false)))
			if bool(sleep_r.get("day_advanced", false)):
				printerr("MP_HOST_FAIL day advanced before client slept")
				quit(1)
				return true
		elif _step == 99:
			_step = 100
			_elapsed = 0.0
		elif _step == 100 and _elapsed > 0.35:
			var hp: Dictionary = _ws.call("get_player", 1) as Dictionary
			var cp_on_host: Dictionary = _ws.call("get_player", 2) as Dictionary
			var tiles: Dictionary = (_ws.get("world_data") as Dictionary).get("farm_tiles", {}) as Dictionary
			var tile10_8: Dictionary = tiles.get("10,8", {}) as Dictionary
			var ok_h: bool = (str(hp.get("class_id", "")) == "swordsman")
			var ok_c: bool = (str(cp_on_host.get("class_id", "")) == "arcanist")
			var ok_crop: bool = (str(tile10_8.get("crop_id", "")) == "ash_wheat")
			_net.call("disconnect_session")
			if ok_h and ok_c and ok_crop:
				print("MP_HOST_PASS host_class=swordsman client_class=arcanist crop=ash_wheat day=2")
				quit(0)
			else:
				printerr("MP_HOST_FAIL h=%s c=%s crop=%s" % [str(hp.get("class_id", "")), str(cp_on_host.get("class_id", "")), str(tile10_8.get("crop_id", ""))])
				quit(1)
			return true
	return false
