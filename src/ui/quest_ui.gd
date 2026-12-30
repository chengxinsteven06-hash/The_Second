extends PanelContainer

## 任务与委托面板（J 开关）：显示可接取委托、进行中任务与隐藏职业试炼，支持一键接取与交付领奖。

@onready var _list: VBoxContainer = $VBox/Scroll/List
@onready var _btn_close: Button = $VBox/BtnClose


func _ready() -> void:
	visible = false
	_btn_close.pressed.connect(func() -> void: visible = false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_quests"):
		visible = not visible
		if visible:
			refresh()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	var player_qs: Dictionary = p.get("quests", {}) as Dictionary
	for qid_var in Registry.quests.keys():
		var qid: String = str(qid_var)
		var qdef: Dictionary = Registry.get_quest(qid)
		var qtype: String = str(qdef.get("type", "commission"))
		var status: String = "未接取"
		if player_qs.has(qid):
			status = str((player_qs[qid] as Dictionary).get("status", "active"))
		elif qtype == "hidden_trial":
			continue

		var row: HBoxContainer = HBoxContainer.new()
		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st_cn: String = "已完成" if status == "completed" else ("进行中" if status == "active" else "可接取")
		lbl.text = "%s [%s] +%d金" % [str(qdef.get("name", qid)), st_cn, int(qdef.get("reward_gold", 0))]
		row.add_child(lbl)

		if status == "未接取":
			var b: Button = Button.new()
			b.text = "接取"
			b.pressed.connect(func() -> void:
				Net.submit(Commands.accept_quest(qid))
				refresh()
			)
			row.add_child(b)
		elif status == "active":
			var b2: Button = Button.new()
			b2.text = "交付"
			b2.pressed.connect(func() -> void:
				var r: Dictionary = Net.submit(Commands.complete_quest(qid))
				if bool(r.get("ok", false)):
					EventBus.toast_requested.emit("完成任务，获得 %d 金币！" % int(r.get("reward_gold", 0)), "info")
				else:
					EventBus.toast_requested.emit("未满足交付条件", "warn")
				refresh()
			)
			row.add_child(b2)
		_list.add_child(row)
