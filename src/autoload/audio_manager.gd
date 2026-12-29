extends Node

## 音频管理：按区域切换 CC0 Ninja Adventure .ogg 背景音乐，并路由到 Music/SFX 总线。

const ZONE_TRACKS: Dictionary = {
	"farm": "res://assets/third_party/ninja_adventure/audio/music/theme_plain.ogg",
	"town": "res://assets/third_party/ninja_adventure/audio/music/theme_plain.ogg",
	"forest": "res://assets/third_party/ninja_adventure/audio/music/theme_lost_village.ogg",
	"ruins": "res://assets/third_party/ninja_adventure/audio/music/theme_lost_village.ogg",
	"coast": "res://assets/third_party/ninja_adventure/audio/music/theme_swamp.ogg",
	"mine": "res://assets/third_party/ninja_adventure/audio/music/theme_dream.ogg",
	"frost": "res://assets/third_party/ninja_adventure/audio/music/theme_dream.ogg",
	"abyss": "res://assets/third_party/ninja_adventure/audio/music/theme_dream.ogg",
}

var current_track: String = ""
var _bgm_player: AudioStreamPlayer = null


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"Music"
	add_child(_bgm_player)
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.blood_moon_started.connect(func(_w: int) -> void:
		play_track("res://assets/third_party/ninja_adventure/audio/music/theme_swamp.ogg")
	)


func get_track_for_zone(zone_id: String) -> String:
	return str(ZONE_TRACKS.get(zone_id, ZONE_TRACKS["farm"]))


func play_track(res_path: String) -> void:
	if res_path == current_track:
		return
	current_track = res_path
	if DisplayServer.get_name() == "headless":
		return
	if ResourceLoader.exists(res_path):
		var stream: AudioStream = load(res_path) as AudioStream
		if stream != null:
			_bgm_player.stream = stream
			_bgm_player.play()


func _on_zone_changed(pid: int, zone_id: String, _floor: int) -> void:
	if pid == Net.local_player_id:
		play_track(get_track_for_zone(zone_id))
