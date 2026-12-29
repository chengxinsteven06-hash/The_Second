extends CharacterBody2D

## 玩家表现层：读取键鼠输入并构造 Command 经由 Net.submit() 执行；
## 远端联机玩家（player_id != Net.local_player_id）仅做插值同步。

@export var player_id: int = 1
@export var is_local: bool = true

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _camera: Camera2D = $Camera2D
@onready var _lantern: PointLight2D = $LanternLight
@onready var _name_label: Label = $NameLabel

var _anim_timer: float = 0.0
var _walk_frame: int = 0
var _facing: Vector2 = Vector2.DOWN
var _net_send_accum: float = 0.0


func _ready() -> void:
	_camera.enabled = is_local
	_load_sprite()
	_sync_from_state()
	EventBus.player_updated.connect(_on_player_updated)
	EventBus.settings_changed.connect(_update_lantern)
	EventBus.time_changed.connect(_on_time_changed)
	_update_lantern()


func _load_sprite() -> void:
	var tex_path: String = "res://assets/third_party/ninja_adventure/content/character/ninja_blue/sprite.png"
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex != null:
			_sprite.texture = tex
			_sprite.hframes = 4
			_sprite.vframes = 4
			_sprite.frame = 0
			return
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.35, 0.55, 0.85, 1.0))
	_sprite.texture = ImageTexture.create_from_image(img)
	_sprite.hframes = 1
	_sprite.vframes = 1


func setup_player(pid: int, local_flag: bool) -> void:
	player_id = pid
	is_local = local_flag
	if _camera != null:
		_camera.enabled = local_flag
	_sync_from_state()


func _sync_from_state() -> void:
	var p: Dictionary = WorldState.get_player(player_id)
	position = Vector2(float(p.get("x", 240.0)), float(p.get("y", 150.0)))
	if _name_label != null:
		_name_label.text = str(p.get("name", "守夜人"))
		_name_label.visible = Net.is_online() and not is_local


func _physics_process(delta: float) -> void:
	if not is_local:
		var rp: Dictionary = WorldState.get_player(player_id)
		var target_pos: Vector2 = Vector2(float(rp.get("x", position.x)), float(rp.get("y", position.y)))
		position = position.lerp(target_pos, clampf(delta * 12.0, 0.0, 1.0))
		return

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var p: Dictionary = WorldState.get_player(player_id)
	var base_speed: float = float((p.get("stats", {}) as Dictionary).get("move_speed", 88.0))
	var want_sprint: bool = Input.is_action_pressed("sprint") and input_vec.length_squared() > 0.01 and float(p.get("sta", 0.0)) > 1.0
	var speed: float = base_speed * (1.45 if want_sprint else 1.0)

	if input_vec.length_squared() > 0.01:
		_facing = input_vec.normalized()
		velocity = _facing * speed
		move_and_slide()
		_update_walk_anim(delta, _facing)
		_net_send_accum += delta
		if not Net.is_online() or _net_send_accum >= 0.05:
			_net_send_accum = 0.0
			Net.submit(Commands.move(position.x, position.y, _facing.x, _facing.y, want_sprint, delta))
	else:
		velocity = Vector2.ZERO
		if _sprite.hframes >= 4:
			_sprite.frame = _dir_to_col(_facing)


func _update_walk_anim(delta: float, dir: Vector2) -> void:
	if _sprite.hframes < 4:
		return
	_anim_timer += delta
	if _anim_timer >= 0.14:
		_anim_timer = 0.0
		_walk_frame = (_walk_frame + 1) % 4
	var col: int = _dir_to_col(dir)
	_sprite.frame = _walk_frame * 4 + col


func _dir_to_col(dir: Vector2) -> int:
	if absf(dir.x) > absf(dir.y):
		return 3 if dir.x > 0.0 else 2
	return 1 if dir.y < 0.0 else 0


func _on_player_updated(pid: int, data: Dictionary) -> void:
	if pid != player_id:
		return
	if is_local:
		var state_pos: Vector2 = Vector2(float(data.get("x", position.x)), float(data.get("y", position.y)))
		if position.distance_to(state_pos) > 32.0:
			position = state_pos


func _on_time_changed(_y: int, _s: String, _d: int, _m: int) -> void:
	_update_lantern()


func _update_lantern() -> void:
	if _lantern == null:
		return
	if Settings.power_saving_mode:
		_lantern.enabled = false
		return
	_lantern.enabled = GameClock.is_night() or str(WorldState.get_player(player_id).get("zone_id", "farm")) in ["mine", "ruins", "frost", "abyss"]
