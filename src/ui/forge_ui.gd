extends PanelContainer

## 铁匠锻造面板：强化、重铸词缀、镶嵌宝石、异种附魔。

@onready var _status: Label = $VBox/Status
@onready var _btn_enh: Button = $VBox/BtnEnhance
@onready var _btn_ref: Button = $VBox/BtnReforge
@onready var _btn_enc: Button = $VBox/BtnEnchant
@onready var _btn_close: Button = $VBox/BtnClose


func _ready() -> void:
	visible = false
	_btn_enh.pressed.connect(func() -> void:
		var r: Dictionary = Net.submit(Commands.enhance_item("main_hand"))
		_status.text = "强化结果: " + str(r)
	)
	_btn_ref.pressed.connect(func() -> void:
		var r: Dictionary = Net.submit(Commands.reforge_item("main_hand", 0))
		_status.text = "重铸结果: " + str(r)
	)
	_btn_enc.pressed.connect(func() -> void:
		var r: Dictionary = Net.submit(Commands.enchant_item("main_hand", "eldritch_edge"))
		_status.text = "附魔结果: " + str(r)
	)
	_btn_close.pressed.connect(func() -> void: visible = false)


func open_panel() -> void:
	visible = true
	_status.text = "莉娅铁匠铺：为主手武器锻造加工"
