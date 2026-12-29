extends PanelContainer

## 局域网 / 直连 IP 合作联机界面（2–4 人）：主机创建 / 客户端加入 / 共享金币开关 / 在线玩家列表。

@onready var _ip_input: LineEdit = $VBox/IpRow/IpInput
@onready var _port_input: LineEdit = $VBox/PortRow/PortInput
@onready var _chk_shared_gold: CheckBox = $VBox/ChkSharedGold
@onready var _status_label: Label = $VBox/StatusLabel
@onready var _btn_host: Button = $VBox/BtnRow/BtnHost
@onready var _btn_join: Button = $VBox/BtnRow/BtnJoin
@onready var _btn_disc: Button = $VBox/BtnRow/BtnDisconnect
@onready var _btn_close: Button = $VBox/BtnClose


func _ready() -> void:
	_btn_host.pressed.connect(_on_host)
	_btn_join.pressed.connect(_on_join)
	_btn_disc.pressed.connect(_on_disconnect)
	_btn_close.pressed.connect(func() -> void: queue_free())
	EventBus.net_status_changed.connect(_on_status)


func _on_host() -> void:
	var port: int = clampi(_port_input.text.to_int(), 1024, 65535)
	WorldState.shared_gold = _chk_shared_gold.button_pressed
	var err: Error = Net.host_server(port, 4)
	if err == OK:
		_status_label.text = "已开服：端口 %d（等待玩家加入）" % port
	else:
		_status_label.text = "开服失败：%d" % err


func _on_join() -> void:
	var addr: String = _ip_input.text.strip_edges()
	if addr == "":
		addr = "127.0.0.1"
	var port: int = clampi(_port_input.text.to_int(), 1024, 65535)
	var err: Error = Net.join_server(addr, port)
	if err == OK:
		_status_label.text = "正在连接 %s:%d ..." % [addr, port]
	else:
		_status_label.text = "连接失败：%d" % err


func _on_disconnect() -> void:
	Net.disconnect_session()
	_status_label.text = "已断开，返回单机模式"


func _on_status(status: String, peer_id: int) -> void:
	_status_label.text = "状态: %s (id=%d) 在线=%d" % [status, peer_id, WorldState.connected_players.size()]
