extends PanelContainer

## 背包面板（Tab/I 开关）：显示背包物品、装备栏与遗物图鉴，支持快捷装备与放入售卖箱。

@onready var _list: RichTextLabel = $VBox/List
@onready var _btn_ship_first: Button = $VBox/BtnRow/BtnShip
@onready var _btn_equip_first: Button = $VBox/BtnRow/BtnEquip
@onready var _btn_close: Button = $VBox/BtnRow/BtnClose


func _ready() -> void:
	visible = false
	_btn_ship_first.pressed.connect(func() -> void:
		Net.submit(Commands.ship_item(0, 1))
		refresh()
	)
	_btn_equip_first.pressed.connect(func() -> void:
		Net.submit(Commands.equip_item(0, "main_hand"))
		refresh()
	)
	_btn_close.pressed.connect(func() -> void: visible = false)
	EventBus.inventory_changed.connect(func(pid: int) -> void:
		if visible and pid == Net.local_player_id:
			refresh()
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		visible = not visible
		if visible:
			refresh()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	var inv: Array = p.get("inventory", []) as Array
	var lines: PackedStringArray = PackedStringArray()
	for i in range(inv.size()):
		var it: Dictionary = inv[i] as Dictionary
		var iid: String = str(it.get("item_id", ""))
		var iname: String = str(Registry.get_item(iid).get("name", iid))
		lines.append("[%d] %s x%d" % [i, iname, int(it.get("qty", 1))])
	_list.text = "\n".join(lines) if not lines.is_empty() else "（背包为空）"
