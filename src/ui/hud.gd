extends CanvasLayer

## HUD：640x360 清晰 12px 像素字体布局，带标签与数值的四大状态条、快捷按钮与滚轮快捷栏。

@onready var _date_label: Label = $TopRight/DateLabel
@onready var _time_label: Label = $TopRight/TimeLabel
@onready var _gold_label: Label = $TopRight/GoldLabel
@onready var _zone_label: Label = $TopLeft/ZoneLabel
@onready var _soft_label: Label = $TopLeft/SoftLandingLabel
@onready var _hp_bar: ProgressBar = $BottomLeft/HPRow/HPBar
@onready var _hp_val: Label = $BottomLeft/HPRow/Val
@onready var _sta_bar: ProgressBar = $BottomLeft/STARow/STABar
@onready var _sta_val: Label = $BottomLeft/STARow/Val
@onready var _mp_bar: ProgressBar = $BottomLeft/MPRow/MPBar
@onready var _mp_val: Label = $BottomLeft/MPRow/Val
@onready var _san_bar: ProgressBar = $BottomLeft/SANRow/SANBar
@onready var _san_val: Label = $BottomLeft/SANRow/Val
@onready var _toast_label: Label = $ToastLabel
@onready var _hotbar_container: HBoxContainer = $Hotbar/Slots
@onready var _btn_guide: Button = $QuickBar/BtnGuide
@onready var _btn_inv: Button = $QuickBar/BtnInv
@onready var _btn_char: Button = $QuickBar/BtnChar
@onready var _btn_quest: Button = $QuickBar/BtnQuest
@onready var _btn_map: Button = $QuickBar/BtnMap
@onready var _btn_menu: Button = $QuickBar/BtnMenu

var _toast_timer: float = 0.0
var _hotbar_buttons: Array[Button] = []


func _ready() -> void:
	_build_hotbar()
	_btn_guide.pressed.connect(func() -> void: _toggle_child("GuideUI"))
	_btn_inv.pressed.connect(func() -> void: _toggle_child("InventoryUI"))
	_btn_char.pressed.connect(func() -> void: _toggle_child("CharacterUI"))
	_btn_quest.pressed.connect(func() -> void: _toggle_child("QuestUI"))
	_btn_map.pressed.connect(func() -> void: _toggle_child("MapUI"))
	_btn_menu.pressed.connect(func() -> void: _toggle_child("PauseMenuUI"))
	EventBus.time_changed.connect(_on_time_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.player_updated.connect(_on_player_updated)
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.hotbar_selection_changed.connect(_on_hotbar_changed)
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.soft_landing_changed.connect(_on_soft_landing_changed)
	EventBus.toast_requested.connect(_on_toast)
	_refresh_all()


func _toggle_child(node_name: String) -> void:
	var n: Node = get_node_or_null(node_name)
	if n != null and n is CanvasItem:
		var ci: CanvasItem = n as CanvasItem
		ci.visible = not ci.visible
		if ci.visible and n.has_method("refresh"):
			n.call("refresh")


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
	elif event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			var cur: int = int(WorldState.get_player(Net.local_player_id).get("hotbar_index", 0))
			Net.submit({"type": "select_hotbar", "slot_index": (cur + 9) % 10})
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var cur2: int = int(WorldState.get_player(Net.local_player_id).get("hotbar_index", 0))
			Net.submit({"type": "select_hotbar", "slot_index": (cur2 + 1) % 10})


func _build_hotbar() -> void:
	for i in range(10):
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(44, 28)
		btn.text = str((i + 1) % 10)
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
			btn.text = "%s%s" % [short_name, str(qty) if qty > 1 else ""]
			btn.tooltip_text = "%s x%d" % [item_name, qty]
		else:
			btn.text = str((i + 1) % 10)
			btn.tooltip_text = ""
		btn.modulate = Color(1.0, 0.9, 0.5, 1.0) if i == selected else Color.WHITE


func _on_time_changed(_y: int, _s: String, _d: int, _m: int) -> void:
	_date_label.text = "%s · %s" % [GameClock.get_date_text(), GameClock.get_weather_cn()]
	_time_label.text = GameClock.get_time_text()


func _on_weather_changed(_w: String) -> void:
	_date_label.text = "%s · %s" % [GameClock.get_date_text(), GameClock.get_weather_cn()]


func _on_player_updated(pid: int, p: Dictionary) -> void:
	if pid != Net.local_player_id:
		return
	_gold_label.text = "金币 %d" % WorldState.get_gold(pid)
	var hp: int = int(p.get("hp", 100))
	var max_hp: int = maxi(1, int(p.get("max_hp", 100)))
	var sta: int = int(round(float(p.get("sta", 100.0))))
	var max_sta: int = maxi(1, int(round(float(p.get("max_sta", 100.0)))))
	var mp: int = int(round(float(p.get("mp", 50.0))))
	var max_mp: int = maxi(1, int(round(float(p.get("max_mp", 50.0)))))
	var san: int = int(round(float(p.get("sanity", 100.0))))
	var max_san: int = maxi(1, int(round(float(p.get("max_sanity", 100.0)))))
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_val.text = "%d/%d" % [hp, max_hp]
	_sta_bar.max_value = max_sta
	_sta_bar.value = sta
	_sta_val.text = "%d/%d" % [sta, max_sta]
	_mp_bar.max_value = max_mp
	_mp_bar.value = mp
	_mp_val.text = "%d/%d" % [mp, max_mp]
	_san_bar.max_value = max_san
	_san_bar.value = san
	_san_val.text = "%d/%d" % [san, max_san]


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
		"farm": "自家农场",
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
	_toast_timer = 2.8
