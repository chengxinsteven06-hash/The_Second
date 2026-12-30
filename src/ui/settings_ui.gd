extends PanelContainer

## 设置菜单：帧率（最低 120 FPS，最高不限）、省电模式、垂直同步、全屏、音量、减少震动。

@onready var _fps_opt: OptionButton = $VBox/FpsRow/FpsOpt
@onready var _chk_power: CheckBox = $VBox/ChkPowerSave
@onready var _chk_vsync: CheckBox = $VBox/ChkVsync
@onready var _chk_full: CheckBox = $VBox/ChkFullscreen
@onready var _chk_shake: CheckBox = $VBox/ChkShake
@onready var _sld_master: HSlider = $VBox/MasterRow/Slider
@onready var _sld_music: HSlider = $VBox/MusicRow/Slider
@onready var _sld_sfx: HSlider = $VBox/SfxRow/Slider
@onready var _btn_save: Button = $VBox/BtnRow/BtnSave
@onready var _btn_close: Button = $VBox/BtnRow/BtnClose


func _ready() -> void:
	_fps_opt.clear()
	_fps_opt.add_item("120 FPS (最低)", 120)
	_fps_opt.add_item("144 FPS", 144)
	_fps_opt.add_item("240 FPS", 240)
	_fps_opt.add_item("不限帧率", 0)
	_load_from_settings()
	_btn_save.pressed.connect(_on_save)
	_btn_close.pressed.connect(func() -> void: visible = false)


func open_panel() -> void:
	_load_from_settings()
	visible = true


func _load_from_settings() -> void:
	var idx: int = 0
	if Settings.target_fps == 0:
		idx = 3
	elif Settings.target_fps >= 240:
		idx = 2
	elif Settings.target_fps >= 144:
		idx = 1
	else:
		idx = 0
	_fps_opt.select(idx)
	_chk_power.button_pressed = Settings.power_saving_mode
	_chk_vsync.button_pressed = Settings.vsync_enabled
	_chk_full.button_pressed = Settings.fullscreen
	_chk_shake.button_pressed = Settings.reduced_shake
	_sld_master.value = Settings.master_volume
	_sld_music.value = Settings.music_volume
	_sld_sfx.value = Settings.sfx_volume


func _on_save() -> void:
	var chosen_fps: int = int(_fps_opt.get_selected_id())
	Settings.target_fps = 0 if chosen_fps <= 0 else maxi(Settings.MIN_FPS, chosen_fps)
	Settings.power_saving_mode = _chk_power.button_pressed
	Settings.vsync_enabled = _chk_vsync.button_pressed
	Settings.fullscreen = _chk_full.button_pressed
	Settings.reduced_shake = _chk_shake.button_pressed
	Settings.master_volume = float(_sld_master.value)
	Settings.music_volume = float(_sld_music.value)
	Settings.sfx_volume = float(_sld_sfx.value)
	Settings.apply_settings()
	Settings.save_settings()
	visible = false
