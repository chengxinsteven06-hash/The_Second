extends PanelContainer

## 守夜人公会 / 转职圣堂面板：基础选职、Lv20 进阶、遗忘之水重选与切换已解锁隐藏职业。

@onready var _status: Label = $VBox/Status
@onready var _buttons_box: VBoxContainer = $VBox/Buttons
@onready var _btn_close: Button = $VBox/BtnClose


func _ready() -> void:
	visible = false
	_btn_close.pressed.connect(func() -> void: visible = false)


func open_panel() -> void:
	visible = true
	refresh()


func refresh() -> void:
	for c in _buttons_box.get_children():
		c.queue_free()
	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	var base_cid: String = str(p.get("base_class_id", ""))
	var cur_cid: String = str(p.get("class_id", ""))
	_status.text = "当前职业: %s  Lv.%d" % [str(Registry.get_class_def(cur_cid).get("name", "未选")), int(p.get("level", 1))]

	if base_cid == "":
		for cid in Registry.get_base_classes():
			var cdef: Dictionary = Registry.get_class_def(cid)
			_add_btn("选择 %s" % str(cdef.get("name", cid)), func() -> void:
				Net.submit(Commands.select_class(cid))
				refresh()
			)
	else:
		var bdef: Dictionary = Registry.get_class_def(base_cid)
		if int(p.get("level", 1)) >= 20:
			for adv_var in (bdef.get("advance_to", []) as Array):
				var adv_id: String = str(adv_var)
				var adef: Dictionary = Registry.get_class_def(adv_id)
				_add_btn("进阶: %s" % str(adef.get("name", adv_id)), func() -> void:
					Net.submit(Commands.advance_class(adv_id))
					refresh()
				)
		for hc_var in (p.get("unlocked_hidden_classes", []) as Array):
			var hcid: String = str(hc_var)
			var hdef: Dictionary = Registry.get_class_def(hcid)
			_add_btn("切换隐藏职业: %s" % str(hdef.get("name", hcid)), func() -> void:
				Net.submit(Commands.switch_hidden_class(hcid))
				refresh()
			)


func _add_btn(label_txt: String, cb: Callable) -> void:
	var btn: Button = Button.new()
	btn.text = label_txt
	btn.add_theme_font_size_override("font_size", 9)
	btn.pressed.connect(cb)
	_buttons_box.add_child(btn)
