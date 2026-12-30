extends PanelContainer

## 暂停菜单（Esc 开关）：继续、游戏指南、设置、立即存档、返回主菜单。

signal return_to_title_requested()

@onready var _btn_resume: Button = $VBox/BtnResume
@onready var _btn_guide: Button = $VBox/BtnGuide
@onready var _btn_settings: Button = $VBox/BtnSettings
@onready var _btn_save: Button = $VBox/BtnSave
@onready var _btn_title: Button = $VBox/BtnTitle


func _ready() -> void:
	visible = false
	_btn_resume.pressed.connect(func() -> void: visible = false)
	_btn_guide.pressed.connect(func() -> void:
		visible = false
		var p: Node = get_parent().get_node_or_null("GuideUI")
		if p != null:
			p.call("open_panel")
	)
	_btn_settings.pressed.connect(func() -> void:
		visible = false
		var s: Node = get_parent().get_node_or_null("SettingsUI")
		if s != null:
			s.call("open_panel")
		else:
			var main_node: Node = get_tree().current_scene
			if main_node != null and main_node.has_method("_on_open_settings"):
				main_node.call("_on_open_settings")
	)
	_btn_save.pressed.connect(func() -> void:
		var ok: bool = SaveManager.save_slot("autosave")
		EventBus.toast_requested.emit("存档已保存！" if ok else "存档失败", "info")
		visible = false
	)
	_btn_title.pressed.connect(func() -> void:
		visible = false
		return_to_title_requested.emit()
		var main_node: Node = get_tree().current_scene
		if main_node != null and main_node.has_method("return_to_title"):
			main_node.call("return_to_title")
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_menu"):
		visible = not visible
		get_viewport().set_input_as_handled()
