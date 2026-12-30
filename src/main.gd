extends Node

## 主场景入口：MenuLayer 为屏幕空间 UI 层，GameWorld 挂载在 Main 下不受 Bg 遮挡。

@onready var _bg: ColorRect = $MenuLayer/Bg
@onready var _menu_panel: Control = $MenuLayer/MenuPanel
@onready var _title_label: Label = $MenuLayer/MenuPanel/VBox/TitleLabel
@onready var _sub_label: Label = $MenuLayer/MenuPanel/VBox/SubLabel
@onready var _fps_label: Label = $MenuLayer/TopRight/FpsLabel
@onready var _btn_new: Button = $MenuLayer/MenuPanel/VBox/BtnNew
@onready var _btn_load: Button = $MenuLayer/MenuPanel/VBox/BtnLoad
@onready var _btn_mp: Button = $MenuLayer/MenuPanel/VBox/BtnMultiplayer
@onready var _btn_guide: Button = $MenuLayer/MenuPanel/VBox/BtnGuide
@onready var _btn_settings: Button = $MenuLayer/MenuPanel/VBox/BtnSettings
@onready var _btn_quit: Button = $MenuLayer/MenuPanel/VBox/BtnQuit
@onready var _menu_layer: CanvasLayer = $MenuLayer

var _game_world: Node = null
var _fps_accum: float = 0.0
var _settings_overlay: Control = null
var _mp_overlay: Control = null
var _guide_overlay: Control = null


func _ready() -> void:
	GameSystems.register_all()
	_btn_new.pressed.connect(_on_new_game)
	_btn_load.pressed.connect(_on_load_game)
	_btn_mp.pressed.connect(_on_open_multiplayer)
	_btn_guide.pressed.connect(_on_open_guide)
	_btn_settings.pressed.connect(_on_open_settings)
	_btn_quit.pressed.connect(_on_quit)
	_btn_load.disabled = not SaveManager.has_slot("autosave")
	_title_label.text = "沉眠之谷"
	_sub_label.text = "The Sleeping Vale · v0.2"
	EventBus.net_status_changed.connect(_on_net_status_changed)
	_refresh_fps_text()


func _process(delta: float) -> void:
	_fps_accum += delta
	if _fps_accum >= 0.4:
		_fps_accum = 0.0
		_refresh_fps_text()


func _refresh_fps_text() -> void:
	var cap: int = Settings.get_effective_fps_cap()
	var cap_txt: String = "不限" if cap <= 0 else str(cap)
	_fps_label.text = "FPS %d / %s" % [Engine.get_frames_per_second(), cap_txt]


func _on_new_game() -> void:
	WorldState.reset_world(20261230)
	InventorySystem.grant_starter_kit(Net.local_player_id)
	FarmSystem.seed_initial_farm_layout()
	_enter_world()


func _on_load_game() -> void:
	if SaveManager.load_slot("autosave"):
		_enter_world()


func _enter_world() -> void:
	_bg.visible = false
	_menu_panel.visible = false
	if _game_world != null and is_instance_valid(_game_world):
		_game_world.queue_free()
	if ResourceLoader.exists("res://src/world/game_world.tscn"):
		var packed: PackedScene = load("res://src/world/game_world.tscn") as PackedScene
		if packed != null:
			_game_world = packed.instantiate()
			add_child(_game_world)


func return_to_title() -> void:
	if _game_world != null and is_instance_valid(_game_world):
		_game_world.queue_free()
		_game_world = null
	_bg.visible = true
	_menu_panel.visible = true
	_btn_load.disabled = not SaveManager.has_slot("autosave")


func _on_open_multiplayer() -> void:
	if ResourceLoader.exists("res://src/ui/multiplayer_ui.tscn"):
		if _mp_overlay != null and is_instance_valid(_mp_overlay):
			_mp_overlay.queue_free()
		var packed: PackedScene = load("res://src/ui/multiplayer_ui.tscn") as PackedScene
		if packed != null:
			_mp_overlay = packed.instantiate() as Control
			_menu_layer.add_child(_mp_overlay)


func _on_open_guide() -> void:
	if ResourceLoader.exists("res://src/ui/guide_ui.tscn"):
		if _guide_overlay != null and is_instance_valid(_guide_overlay):
			_guide_overlay.call("open_panel")
			return
		var packed: PackedScene = load("res://src/ui/guide_ui.tscn") as PackedScene
		if packed != null:
			_guide_overlay = packed.instantiate() as Control
			_menu_layer.add_child(_guide_overlay)
			_guide_overlay.call("open_panel")


func _on_open_settings() -> void:
	if ResourceLoader.exists("res://src/ui/settings_ui.tscn"):
		if _settings_overlay != null and is_instance_valid(_settings_overlay):
			_settings_overlay.call("open_panel")
			return
		var packed: PackedScene = load("res://src/ui/settings_ui.tscn") as PackedScene
		if packed != null:
			_settings_overlay = packed.instantiate() as Control
			_menu_layer.add_child(_settings_overlay)


func _on_net_status_changed(status: String, _peer_id: int) -> void:
	if status == "ready" or status == "host":
		if _game_world == null or not is_instance_valid(_game_world):
			if status == "host":
				InventorySystem.grant_starter_kit(1)
				FarmSystem.seed_initial_farm_layout()
			_enter_world()


func _on_quit() -> void:
	get_tree().quit()
