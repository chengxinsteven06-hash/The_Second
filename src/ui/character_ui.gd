extends PanelContainer

## 角色面板（C 开关）：属性、当前职业、天赋加点、主动技能槽、遗物概览与模糊觉醒征兆提示。

const _HiddenClassSystem = preload("res://src/core/hidden_class_system.gd")

@onready var _info: RichTextLabel = $VBox/InfoLabel
@onready var _btn_t0: Button = $VBox/TalentRow/BtnCol0
@onready var _btn_t1: Button = $VBox/TalentRow/BtnCol1
@onready var _btn_t2: Button = $VBox/TalentRow/BtnCol2
@onready var _btn_close: Button = $VBox/BtnClose


func _ready() -> void:
	visible = false
	_btn_t0.pressed.connect(func() -> void: Net.submit(Commands.allocate_talent("col0_n0")))
	_btn_t1.pressed.connect(func() -> void: Net.submit(Commands.allocate_talent("col1_n0")))
	_btn_t2.pressed.connect(func() -> void: Net.submit(Commands.allocate_talent("col2_n0")))
	_btn_close.pressed.connect(func() -> void: visible = false)
	EventBus.player_updated.connect(func(pid: int, _d: Dictionary) -> void:
		if visible and pid == Net.local_player_id:
			refresh()
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_character"):
		visible = not visible
		if visible:
			refresh()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var pid: int = Net.local_player_id
	var p: Dictionary = WorldState.get_player(pid)
	var cid: String = str(p.get("class_id", ""))
	var cname: String = str(Registry.get_class_def(cid).get("name", "未选职业"))
	var st: Dictionary = p.get("stats", {}) as Dictionary
	var omen_hint: String = _HiddenClassSystem.get_vague_omen_hint(pid)
	_info.text = "职业: %s (Lv.%d)\n天赋点: %d\nHP: %d/%d  MP: %d/%d  SAN: %d/%d\n攻击: %d  防御: %d  暴击: %d%%  幸运: %d\n遗物: %s\n%s" % [
		cname, int(p.get("level", 1)), int(p.get("talent_points", 0)),
		int(p.get("hp", 0)), int(p.get("max_hp", 100)),
		int(p.get("mp", 0)), int(p.get("max_mp", 50)),
		int(p.get("sanity", 100)), int(p.get("max_sanity", 100)),
		int(st.get("atk", 0)), int(st.get("def", 0)),
		int(round(float(st.get("crit_rate", 0.05)) * 100.0)), int(st.get("luck", 5)),
		str(p.get("relics", [])), omen_hint
	]
