extends Control

## 主场景入口：展示主菜单（单机 / 联机合作 / 设置 / 退出），点击开始后进入世界视图。

@onready var _title_label: Label = $MenuPanel/VBox/TitleLabel
@onready var _sub_label: Label = $MenuPanel/VBox/SubLabel
@onready var _fps_label: Label = $TopRight/FpsLabel
@onready var _btn_new: Button = $MenuPanel/VBox/BtnNew
@onready var _btn_load: Button = $MenuPanel/VBox/BtnLoad
@onready var _btn_mp: Button = $MenuPanel/VBox/BtnMultiplayer
@onready var _btn_settings: Button = $MenuPanel/VBox/BtnSettings
@onready var _btn_quit: Button = $MenuPanel/VBox/BtnQuit
@onready var _menu_panel: Control = $MenuPanel

var _game_world: Node = null
var _fps_accum: float = 0.0
var _settings_overlay: Control = null
var _mp_overlay: Control = null


func _ready() -> void:
	GameSystems.register_all()
	_btn_new.pressed.connect(_on_new_game)
	_btn_load.pressed.connect(_on_load_game)
	_btn_mp.pressed.connect(_on_open_multiplayer)
	_btn_settings.pressed.connect(_on_open_settings)
	_btn_quit.pressed.connect(_on_quit)
	_btn_load.disabled = not SaveManager.has_slot("autosave")
	_title_label.text = "沉眠之谷"
	_sub_label.text = "The Sleeping Vale · v0.1"
	EventBus.net_status_changed.connect(_on_net_status_changed)


func _process(delta: float) -> void:
	_fps_accum += delta
	if _fps_accum >= 0.5:
		_fps_accum = 0.0
		_fps_label.text = "FPS %d / %d" % [Engine.get_frames_per_second(), Settings.get_effective_fps_cap()]


func _on_new_game() -> void:
	WorldState.reset_world(20261230)
	InventorySystem.grant_starter_kit(Net.local_player_id)
	FarmSystem.seed_initial_farm_layout()
	_enter_world()


func _on_load_game() -> void:
	if SaveManager.load_slot("autosave"):
		_enter_world()


func _enter_world() -> void:
	_menu_panel.visible = false
	if _game_world != null and is_instance_valid(_game_world):
		_game_world.queue_free()
	if ResourceLoader.exists("res://src/world/game_world.tscn"):
		var packed: PackedScene = load("res://src/world/game_world.tscn") as PackedScene
		if packed != null:
			_game_world = packed.instantiate()
			add_child(_game_world)
			move_child(_game_world, 0)


func _on_open_multiplayer() -> void:
	if ResourceLoader.exists("res://src/ui/multiplayer_ui.tscn"):
		if _mp_overlay != null and is_instance_valid(_mp_overlay):
			_mp_overlay.queue_free()
		var packed: PackedScene = load("res://src/ui/multiplayer_ui.tscn") as PackedScene
		if packed != null:
			_mp_overlay = packed.instantiate() as Control
			add_child(_mp_overlay)
	else:
		EventBus.toast_requested.emit("联机界面将在 M9 开放", "info")


func _on_open_settings() -> void:
	if ResourceLoader.exists("res://src/ui/settings_ui.tscn"):
		if _settings_overlay != null and is_instance_valid(_settings_overlay):
			_settings_overlay.queue_free()
		var packed: PackedScene = load("res://src/ui/settings_ui.tscn") as PackedScene
		if packed != null:
			_settings_overlay = packed.instantiate() as Control
			add_child(_settings_overlay)
	else:
		EventBus.toast_requested.emit("设置菜单将在 M8 开放", "info")


func _on_net_status_changed(status: String, _peer_id: int) -> void:
	if status == "ready" or status == "host":
		if _game_world == null or not is_instance_valid(_game_world):
			if status == "host":
				InventorySystem.grant_starter_kit(1)
				FarmSystem.seed_initial_farm_layout()
			_enter_world()


func _on_quit() -> void:
	get_tree().quit()
