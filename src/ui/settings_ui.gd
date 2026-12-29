extends PanelContainer

## 设置菜单：帧率(30/60/不限)、省电模式、垂直同步、全屏、音量、减少震动、色盲辅助、语言。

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
	_fps_opt.add_item("30 FPS", 30)
	_fps_opt.add_item("60 FPS", 60)
	_fps_opt.add_item("不限", 0)
	_load_from_settings()
	_btn_save.pressed.connect(_on_save)
	_btn_close.pressed.connect(func() -> void: visible = false)


func _load_from_settings() -> void:
	var idx: int = 1
	if Settings.target_fps == 30:
		idx = 0
	elif Settings.target_fps == 0:
		idx = 2
	_fps_opt.select(idx)
	_chk_power.button_pressed = Settings.power_saving_mode
	_chk_vsync.button_pressed = Settings.vsync_enabled
	_chk_full.button_pressed = Settings.fullscreen
	_chk_shake.button_pressed = Settings.reduced_shake
	_sld_master.value = Settings.master_volume
	_sld_music.value = Settings.music_volume
	_sld_sfx.value = Settings.sfx_volume


func _on_save() -> void:
	Settings.target_fps = int(_fps_opt.get_selected_id())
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
