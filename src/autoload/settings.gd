extends Node

## 设置管理：帧率上限、失焦降帧、省电模式、音量、缩放、震动与语言。

const SETTINGS_PATH: String = "user://settings.json"
const MIN_FPS: int = 120
const UNFOCUSED_FPS: int = 30

var target_fps: int = 120
var power_saving_mode: bool = false
var vsync_enabled: bool = false
var fullscreen: bool = false
var window_scale: int = 2
var master_volume: float = 0.8
var music_volume: float = 0.65
var sfx_volume: float = 0.8
var reduced_shake: bool = false
var colorblind_mode: bool = false
var language: String = "zh_CN"

var _is_focused: bool = true


func _ready() -> void:
	load_settings()
	apply_settings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_is_focused = false
		_apply_fps_cap()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_is_focused = true
		_apply_fps_cap()


func load_settings(path: String = SETTINGS_PATH) -> void:
	if not FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed as Dictionary
	var loaded_fps: int = int(d.get("target_fps", target_fps))
	target_fps = 0 if loaded_fps <= 0 else maxi(MIN_FPS, loaded_fps)
	power_saving_mode = bool(d.get("power_saving_mode", power_saving_mode))
	vsync_enabled = bool(d.get("vsync_enabled", vsync_enabled))
	fullscreen = bool(d.get("fullscreen", fullscreen))
	window_scale = clampi(int(d.get("window_scale", window_scale)), 1, 4)
	master_volume = clampf(float(d.get("master_volume", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(d.get("music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(d.get("sfx_volume", sfx_volume)), 0.0, 1.0)
	reduced_shake = bool(d.get("reduced_shake", reduced_shake))
	colorblind_mode = bool(d.get("colorblind_mode", colorblind_mode))
	language = str(d.get("language", language))


func save_settings(path: String = SETTINGS_PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return true


func to_dict() -> Dictionary:
	return {
		"target_fps": target_fps,
		"power_saving_mode": power_saving_mode,
		"vsync_enabled": vsync_enabled,
		"fullscreen": fullscreen,
		"window_scale": window_scale,
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"reduced_shake": reduced_shake,
		"colorblind_mode": colorblind_mode,
		"language": language,
	}


func apply_settings() -> void:
	_apply_fps_cap()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
		)
		if fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(640 * window_scale, 360 * window_scale))
	_apply_bus_volume(&"Master", master_volume)
	_apply_bus_volume(&"Music", music_volume)
	_apply_bus_volume(&"SFX", sfx_volume)
	EventBus.settings_changed.emit()


func set_power_saving(enabled: bool) -> void:
	power_saving_mode = enabled
	apply_settings()


func is_focused() -> bool:
	return _is_focused


func get_effective_fps_cap() -> int:
	if not _is_focused:
		return UNFOCUSED_FPS
	if power_saving_mode:
		return MIN_FPS
	if target_fps <= 0:
		return 0
	return maxi(MIN_FPS, target_fps)


func _apply_fps_cap() -> void:
	Engine.max_fps = get_effective_fps_cap()


func _apply_bus_volume(bus_name: StringName, linear_val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped: float = clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.001)))
