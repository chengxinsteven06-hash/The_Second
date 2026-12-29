extends Node

## 网络适配层：单机使用 LocalAdapter 直接调用 WorldState.apply_command；
## 联机模式（M9）使用 ENetMultiplayerPeer 实现主机权威同步。

const MODE_LOCAL: String = "local"
const MODE_HOST: String = "host"
const MODE_CLIENT: String = "client"
const DEFAULT_PORT: int = 24567

var mode: String = MODE_LOCAL
var local_player_id: int = 1
var last_command_result: Dictionary = {}

var _peer: ENetMultiplayerPeer = null
var _peer_to_player_id: Dictionary = {}  # peer_id (int) -> player_id (int)
var _next_player_id: int = 2
var _sync_timer: float = 0.0
var _sync_interval: float = 0.1


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if mode != MODE_HOST:
		return
	_sync_timer += delta
	if _sync_timer >= _sync_interval:
		_sync_timer = 0.0
		_broadcast_positions()


func is_host() -> bool:
	return mode == MODE_HOST


func is_client() -> bool:
	return mode == MODE_CLIENT


func is_online() -> bool:
	return mode != MODE_LOCAL


func submit(cmd: Dictionary) -> Dictionary:
	var out_cmd: Dictionary = cmd.duplicate(true)
	if not out_cmd.has("player_id"):
		out_cmd["player_id"] = local_player_id

	if mode == MODE_CLIENT:
		_rpc_submit_command.rpc_id(1, out_cmd)
		last_command_result = {"ok": true, "sent": true}
		return last_command_result

	var res: Dictionary = WorldState.apply_command(out_cmd)
	last_command_result = res
	if mode == MODE_HOST and bool(res.get("ok", false)):
		_rpc_apply_event.rpc(out_cmd, res)
	return res


func host_server(port: int = DEFAULT_PORT, max_players: int = 4) -> Error:
	disconnect_session()
	var enet: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = enet.create_server(port, clampi(max_players, 2, 4))
	if err != OK:
		return err
	_peer = enet
	multiplayer.multiplayer_peer = enet
	mode = MODE_HOST
	local_player_id = 1
	_peer_to_player_id.clear()
	_peer_to_player_id[1] = 1
	_next_player_id = 2
	WorldState.connected_players = [1]
	EventBus.net_status_changed.emit("host", 1)
	return OK


func join_server(address: String, port: int = DEFAULT_PORT) -> Error:
	disconnect_session()
	var enet: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = enet.create_client(address, port)
	if err != OK:
		return err
	_peer = enet
	multiplayer.multiplayer_peer = enet
	mode = MODE_CLIENT
	EventBus.net_status_changed.emit("connecting", 0)
	return OK


func disconnect_session() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null
	mode = MODE_LOCAL
	local_player_id = 1
	_peer_to_player_id.clear()
	WorldState.connected_players = [1]
	EventBus.net_status_changed.emit("local", 1)


func get_peer_player_map() -> Dictionary:
	return _peer_to_player_id.duplicate()


func _on_peer_connected(peer_id: int) -> void:
	if mode != MODE_HOST:
		return
	var assigned_pid: int = _next_player_id
	_next_player_id += 1
	_peer_to_player_id[peer_id] = assigned_pid
	var pdata: Dictionary = WorldState.ensure_player(assigned_pid, "旅人#%d" % assigned_pid)
	var snap: Dictionary = WorldState.serialize_world_snapshot()
	var all_players: Dictionary = {}
	for pid_var in WorldState.players.keys():
		var pid: int = int(pid_var)
		all_players[pid] = WorldState.serialize_player(pid)
	_rpc_receive_welcome.rpc_id(peer_id, assigned_pid, snap, all_players)
	_rpc_peer_joined.rpc(assigned_pid, str(pdata.get("name", "旅人")))
	EventBus.net_player_joined.emit(assigned_pid, str(pdata.get("name", "旅人")))


func _on_peer_disconnected(peer_id: int) -> void:
	if mode != MODE_HOST:
		return
	if not _peer_to_player_id.has(peer_id):
		return
	var pid: int = int(_peer_to_player_id[peer_id])
	_peer_to_player_id.erase(peer_id)
	WorldState.connected_players.erase(pid)
	WorldState.sleep_requests.erase(pid)
	_rpc_peer_left.rpc(pid)
	EventBus.net_player_left.emit(pid)


func _on_connected_to_server() -> void:
	EventBus.net_status_changed.emit("connected", multiplayer.get_unique_id())


func _on_connection_failed() -> void:
	disconnect_session()
	EventBus.net_status_changed.emit("failed", 0)


func _on_server_disconnected() -> void:
	disconnect_session()
	EventBus.net_status_changed.emit("disconnected", 0)


func _broadcast_positions() -> void:
	if _peer_to_player_id.size() <= 1:
		return
	var positions: Dictionary = {}
	for pid in WorldState.connected_players:
		var p: Dictionary = WorldState.get_player(pid)
		positions[pid] = {
			"x": float(p.get("x", 0.0)),
			"y": float(p.get("y", 0.0)),
			"zone_id": str(p.get("zone_id", "farm")),
			"floor": int(p.get("floor", 0)),
		}
	_rpc_sync_positions.rpc(positions)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit_command(cmd: Dictionary) -> void:
	if mode != MODE_HOST:
		return
	var sender_peer: int = multiplayer.get_remote_sender_id()
	var auth_pid: int = int(_peer_to_player_id.get(sender_peer, -1))
	if auth_pid <= 0:
		return
	# 主机强制覆盖 player_id，防止伪造
	var sanitized: Dictionary = cmd.duplicate(true)
	sanitized["player_id"] = auth_pid
	var res: Dictionary = WorldState.apply_command(sanitized)
	if bool(res.get("ok", false)):
		_rpc_apply_event.rpc(sanitized, res)
	_rpc_command_ack.rpc_id(sender_peer, str(sanitized.get("type", "")), res)


@rpc("authority", "call_remote", "reliable")
func _rpc_apply_event(cmd: Dictionary, _res: Dictionary) -> void:
	if mode != MODE_CLIENT:
		return
	WorldState.apply_command(cmd)


@rpc("authority", "call_remote", "reliable")
func _rpc_command_ack(_cmd_type: String, res: Dictionary) -> void:
	last_command_result = res


@rpc("authority", "call_remote", "reliable")
func _rpc_receive_welcome(assigned_pid: int, snap: Dictionary, all_players: Dictionary) -> void:
	local_player_id = assigned_pid
	WorldState.apply_world_snapshot(snap)
	WorldState.players.clear()
	WorldState.connected_players.clear()
	for pid_var in all_players.keys():
		var pid: int = int(pid_var)
		WorldState.apply_player_data(pid, all_players[pid_var] as Dictionary)
	EventBus.net_status_changed.emit("ready", assigned_pid)


@rpc("authority", "call_remote", "reliable")
func _rpc_peer_joined(pid: int, display_name: String) -> void:
	if mode != MODE_CLIENT:
		return
	WorldState.ensure_player(pid, display_name)
	EventBus.net_player_joined.emit(pid, display_name)


@rpc("authority", "call_remote", "reliable")
func _rpc_peer_left(pid: int) -> void:
	if mode != MODE_CLIENT:
		return
	WorldState.connected_players.erase(pid)
	EventBus.net_player_left.emit(pid)


@rpc("authority", "call_remote", "unreliable")
func _rpc_sync_positions(positions: Dictionary) -> void:
	if mode != MODE_CLIENT:
		return
	for pid_var in positions.keys():
		var pid: int = int(pid_var)
		if pid == local_player_id:
			continue
		var d: Dictionary = positions[pid_var] as Dictionary
		var p: Dictionary = WorldState.get_player(pid)
		p["x"] = float(d.get("x", p.get("x", 0.0)))
		p["y"] = float(d.get("y", p.get("y", 0.0)))
		p["zone_id"] = str(d.get("zone_id", p.get("zone_id", "farm")))
		p["floor"] = int(d.get("floor", p.get("floor", 0)))
		EventBus.player_updated.emit(pid, p)
