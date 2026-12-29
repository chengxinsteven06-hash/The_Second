extends PanelContainer

## 地图与四座封印总览面板（M 开关）+ 快捷传送调试入口。

@onready var _info: RichTextLabel = $VBox/Info
@onready var _btn_close: Button = $VBox/BtnClose


func _ready() -> void:
	visible = false
	_btn_close.pressed.connect(func() -> void: visible = false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_map"):
		visible = not visible
		if visible:
			refresh()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var seals: Dictionary = WorldState.world_data.get("seals", {}) as Dictionary
	var tf: Dictionary = WorldState.world_data.get("tutorial_flags", {}) as Dictionary
	_info.text = "【沉眠之谷 封印状态】\n东·迷雾森林: %s\n南·沉船海岸: %s\n西·无名古迹: %s\n北·霜骨矿脉: %s\n\n【新手指引】\n清理杂草:%s  种植:%s  进镇:%s  选职:%s  下矿:%s" % [
		"已重铸" if bool(seals.get("east_forest", false)) else "松动",
		"已重铸" if bool(seals.get("south_coast", false)) else "松动",
		"已重铸" if bool(seals.get("west_ruins", false)) else "松动",
		"已重铸" if bool(seals.get("north_frost", false)) else "松动",
		"✓" if bool(tf.get("cleared_weed", false)) else "○",
		"✓" if bool(tf.get("planted_crop", false)) else "○",
		"✓" if bool(tf.get("visited_town", false)) else "○",
		"✓" if bool(tf.get("picked_class", false)) else "○",
		"✓" if bool(tf.get("entered_mine", false)) else "○",
	]
