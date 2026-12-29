extends CanvasLayer

## HUD：仅通过 EventBus 信号更新（不在 _process 中分配字符串）。

@onready var _date_label: Label = $TopRight/DateLabel
@onready var _time_label: Label = $TopRight/TimeLabel
@onready var _gold_label: Label = $TopRight/GoldLabel
@onready var _zone_label: Label = $TopLeft/ZoneLabel
@onready var _soft_label: Label = $TopLeft/SoftLandingLabel
@onready var _hp_bar: ProgressBar = $BottomLeft/HPBar
@onready var _sta_bar: ProgressBar = $BottomLeft/STABar
@onready var _mp_bar: ProgressBar = $BottomLeft/MPBar
@onready var _san_bar: ProgressBar = $BottomLeft/SANBar
@onready var _toast_label: Label = $ToastLabel
@onready var _hotbar_container: HBoxContainer = $Hotbar/Slots

var _toast_timer: float = 0.0
var _hotbar_buttons: Array[Button] = []


func _ready() -> void:
	_build_hotbar()
	EventBus.time_changed.connect(_on_time_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.player_updated.connect(_on_player_updated)
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.hotbar_selection_changed.connect(_on_hotbar_changed)
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.soft_landing_changed.connect(_on_soft_landing_changed)
	EventBus.toast_requested.connect(_on_toast)
	_refresh_all()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		if ke.keycode >= KEY_1 and ke.keycode <= KEY_9:
			Net.submit({"type": "select_hotbar", "slot_index": ke.keycode - KEY_1})
		elif ke.keycode == KEY_0:
			Net.submit({"type": "select_hotbar", "slot_index": 9})


func _build_hotbar() -> void:
	for i in range(10):
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(28, 22)
		btn.text = str((i + 1) % 10)
		btn.add_theme_font_size_override("font_size", 8)
		var slot_idx: int = i
		btn.pressed.connect(func() -> void: Net.submit({"type": "select_hotbar", "slot_index": slot_idx}))
		_hotbar_container.add_child(btn)
		_hotbar_buttons.append(btn)


func _refresh_all() -> void:
	_on_time_changed(GameClock.year, GameClock.season, GameClock.day, GameClock.minute_of_day)
	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	_on_player_updated(Net.local_player_id, p)
	_on_zone_changed(Net.local_player_id, str(p.get("zone_id", "farm")), int(p.get("floor", 0)))
	_on_soft_landing_changed(GameClock.is_soft_landing())
	_refresh_hotbar()


func _refresh_hotbar() -> void:
	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	var inv: Array = p.get("inventory", []) as Array
	var selected: int = int(p.get("hotbar_index", 0))
	for i in range(_hotbar_buttons.size()):
		var btn: Button = _hotbar_buttons[i]
		if i < inv.size():
			var entry: Dictionary = inv[i] as Dictionary
			var item_id: String = str(entry.get("item_id", ""))
			var item_name: String = str(Registry.get_item(item_id).get("name", item_id))
			var short_name: String = item_name.left(2)
			var qty: int = int(entry.get("qty", 1))
			btn.text = "%s%s" % [short_name, ("x%d" % qty) if qty > 1 else ""]
		else:
			btn.text = str((i + 1) % 10)
		btn.modulate = Color(1.0, 0.92, 0.55, 1.0) if i == selected else Color.WHITE


func _on_time_changed(_y: int, _s: String, _d: int, _m: int) -> void:
	_date_label.text = "%s · %s" % [GameClock.get_date_text(), GameClock.get_weather_cn()]
	_time_label.text = GameClock.get_time_text()


func _on_weather_changed(_w: String) -> void:
	_date_label.text = "%s · %s" % [GameClock.get_date_text(), GameClock.get_weather_cn()]


func _on_player_updated(pid: int, p: Dictionary) -> void:
	if pid != Net.local_player_id:
		return
	_gold_label.text = "金币 %d" % WorldState.get_gold(pid)
	_hp_bar.max_value = float(p.get("max_hp", 100))
	_hp_bar.value = float(p.get("hp", 100))
	_sta_bar.max_value = float(p.get("max_sta", 100))
	_sta_bar.value = float(p.get("sta", 100))
	_mp_bar.max_value = float(p.get("max_mp", 50))
	_mp_bar.value = float(p.get("mp", 50))
	_san_bar.max_value = float(p.get("max_sanity", 100))
	_san_bar.value = float(p.get("sanity", 100))


func _on_inventory_changed(pid: int) -> void:
	if pid == Net.local_player_id:
		_refresh_hotbar()


func _on_hotbar_changed(pid: int, _idx: int) -> void:
	if pid == Net.local_player_id:
		_refresh_hotbar()


func _on_zone_changed(pid: int, zone_id: String, floor_num: int) -> void:
	if pid != Net.local_player_id:
		return
	var names: Dictionary = {
		"farm": "农场",
		"town": "灰雾镇",
		"forest": "迷雾森林",
		"coast": "沉船海岸",
		"mine": "矿洞",
		"ruins": "无名古迹",
		"frost": "霜骨矿脉",
		"abyss": "梦渊",
	}
	var label_txt: String = str(names.get(zone_id, zone_id))
	if floor_num > 0:
		label_txt += " %d层" % floor_num
	_zone_label.text = label_txt


func _on_soft_landing_changed(active: bool) -> void:
	_soft_label.visible = active
	_soft_label.text = "软着陆保护：前3天理智不下降"


func _on_toast(message: String, _cat: String) -> void:
	if message == "":
		return
	_toast_label.text = message
	_toast_label.visible = true
	_toast_timer = 2.6
