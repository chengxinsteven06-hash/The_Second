extends Node2D

## 游戏世界容器：管理当前区域渲染（低开销：只模拟当前区域）、昼夜调色、农场瓦片、NPC、怪物与联机远端玩家。

const TILE_SIZE: int = 16
const ZONE_BOUNDS: Dictionary = {
	"farm": Vector2i(30, 18),
	"town": Vector2i(32, 20),
	"forest": Vector2i(34, 22),
	"coast": Vector2i(34, 20),
	"mine": Vector2i(28, 20),
	"ruins": Vector2i(28, 20),
	"frost": Vector2i(30, 20),
	"abyss": Vector2i(32, 22),
}
const ZONE_TINTS: Dictionary = {
	"farm": Color(0.95, 0.94, 0.92, 1.0),
	"town": Color(0.90, 0.90, 0.94, 1.0),
	"forest": Color(0.76, 0.88, 0.78, 1.0),
	"coast": Color(0.78, 0.86, 0.96, 1.0),
	"mine": Color(0.62, 0.62, 0.70, 1.0),
	"ruins": Color(0.84, 0.78, 0.66, 1.0),
	"frost": Color(0.74, 0.86, 0.98, 1.0),
	"abyss": Color(0.64, 0.48, 0.74, 1.0),
}

@onready var _canvas_mod: CanvasModulate = $CanvasModulate
@onready var _ground_layer: Node2D = $GroundLayer
@onready var _farm_layer: Node2D = $FarmOverlay
@onready var _entity_layer: Node2D = $Entities
@onready var _sanity_rect: ColorRect = $PostFX/SanityRect
@onready var _hud: CanvasLayer = $HUD

var _local_player: CharacterBody2D = null
var _remote_players: Dictionary = {} # player_id -> Node2D
var _current_zone: String = "farm"
var _current_floor: int = 0
var _fx_time: float = 0.0
var _interact_hint: String = ""


func _ready() -> void:
	_spawn_local_player()
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.time_changed.connect(_on_time_changed)
	EventBus.farm_tile_changed.connect(_on_farm_tile_changed)
	EventBus.sanity_changed.connect(_on_sanity_changed)
	EventBus.settings_changed.connect(_update_post_fx)
	EventBus.net_player_joined.connect(_on_net_player_joined)
	EventBus.net_player_left.connect(_on_net_player_left)
	_load_zone(str(WorldState.get_player(Net.local_player_id).get("zone_id", "farm")), int(WorldState.get_player(Net.local_player_id).get("floor", 0)))
	_update_day_night_tint()
	_update_post_fx()


func _process(delta: float) -> void:
	if _sanity_rect != null and _sanity_rect.visible:
		_fx_time += delta
		var mat: ShaderMaterial = _sanity_rect.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("time_sec", _fx_time)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("primary_action"):
		_handle_primary_action()
	elif event.is_action_pressed("interact"):
		_handle_interact()
	elif event.is_action_pressed("skill_1"):
		_handle_skill(0)
	elif event.is_action_pressed("skill_2"):
		_handle_skill(1)
	elif event.is_action_pressed("skill_3"):
		_handle_skill(2)


func _spawn_local_player() -> void:
	var packed: PackedScene = load("res://src/entities/player/player.tscn") as PackedScene
	if packed == null:
		return
	_local_player = packed.instantiate() as CharacterBody2D
	_local_player.call("setup_player", Net.local_player_id, true)
	_entity_layer.add_child(_local_player)
	for pid in WorldState.connected_players:
		if pid != Net.local_player_id:
			_spawn_remote_player(pid)


func _spawn_remote_player(pid: int) -> void:
	if _remote_players.has(pid):
		return
	var packed: PackedScene = load("res://src/entities/player/player.tscn") as PackedScene
	if packed == null:
		return
	var rp: CharacterBody2D = packed.instantiate() as CharacterBody2D
	rp.call("setup_player", pid, false)
	_entity_layer.add_child(rp)
	_remote_players[pid] = rp


func _on_net_player_joined(pid: int, _name: String) -> void:
	if pid != Net.local_player_id:
		_spawn_remote_player(pid)


func _on_net_player_left(pid: int) -> void:
	if _remote_players.has(pid):
		var node: Node = _remote_players[pid] as Node
		if is_instance_valid(node):
			node.queue_free()
		_remote_players.erase(pid)


func _load_zone(zone_id: String, floor_num: int) -> void:
	_current_zone = zone_id
	_current_floor = floor_num
	for c in _ground_layer.get_children():
		c.queue_free()
	for c in _farm_layer.get_children():
		c.queue_free()

	var bounds: Vector2i = ZONE_BOUNDS.get(zone_id, Vector2i(30, 18)) as Vector2i
	var bg_col: Color = _zone_floor_color(zone_id)
	var floor_rect: ColorRect = ColorRect.new()
	floor_rect.position = Vector2.ZERO
	floor_rect.size = Vector2(bounds.x * TILE_SIZE, bounds.y * TILE_SIZE)
	floor_rect.color = bg_col
	_ground_layer.add_child(floor_rect)

	# 边界碰撞墙
	var walls: StaticBody2D = StaticBody2D.new()
	var w_px: float = float(bounds.x * TILE_SIZE)
	var h_px: float = float(bounds.y * TILE_SIZE)
	_add_wall_rect(walls, Vector2(w_px * 0.5, -8.0), Vector2(w_px, 16.0))
	_add_wall_rect(walls, Vector2(w_px * 0.5, h_px + 8.0), Vector2(w_px, 16.0))
	_add_wall_rect(walls, Vector2(-8.0, h_px * 0.5), Vector2(16.0, h_px))
	_add_wall_rect(walls, Vector2(w_px + 8.0, h_px * 0.5), Vector2(16.0, h_px))
	_ground_layer.add_child(walls)

	if zone_id == "farm":
		_build_farm_visuals()
	elif zone_id == "town":
		_build_town_markers()

	_update_day_night_tint()


func _add_wall_rect(body: StaticBody2D, pos: Vector2, sz: Vector2) -> void:
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = sz
	cs.shape = rect
	cs.position = pos
	body.add_child(cs)


func _zone_floor_color(zone_id: String) -> Color:
	match zone_id:
		"farm": return Color(0.18, 0.27, 0.16, 1.0)
		"town": return Color(0.26, 0.25, 0.23, 1.0)
		"forest": return Color(0.11, 0.20, 0.13, 1.0)
		"coast": return Color(0.15, 0.24, 0.30, 1.0)
		"mine": return Color(0.14, 0.13, 0.16, 1.0)
		"ruins": return Color(0.22, 0.19, 0.14, 1.0)
		"frost": return Color(0.22, 0.28, 0.36, 1.0)
		"abyss": return Color(0.09, 0.05, 0.14, 1.0)
	return Color(0.15, 0.18, 0.15, 1.0)


func _build_farm_visuals() -> void:
	# 农舍床铺、售卖箱、前往小镇传送口提示
	_add_marker(_farm_layer, Vector2(4 * TILE_SIZE, 5 * TILE_SIZE), Vector2(32, 24), Color(0.45, 0.28, 0.18, 1.0), "农舍/床 [右键睡]")
	_add_marker(_farm_layer, Vector2(7 * TILE_SIZE, 4 * TILE_SIZE), Vector2(18, 14), Color(0.58, 0.40, 0.16, 1.0), "售卖箱")
	_add_marker(_farm_layer, Vector2(28 * TILE_SIZE, 9 * TILE_SIZE), Vector2(24, 48), Color(0.32, 0.48, 0.62, 0.8), "灰雾镇 →")
	_add_marker(_farm_layer, Vector2(14 * TILE_SIZE, 16 * TILE_SIZE), Vector2(48, 20), Color(0.20, 0.42, 0.22, 0.8), "迷雾森林 ↓")
	var tiles: Dictionary = WorldState.world_data.get("farm_tiles", {}) as Dictionary
	for key_var in tiles.keys():
		_refresh_farm_tile_visual(str(key_var), tiles[key_var] as Dictionary)


func _build_town_markers() -> void:
	_add_marker(_farm_layer, Vector2(1 * TILE_SIZE, 9 * TILE_SIZE), Vector2(24, 48), Color(0.28, 0.48, 0.30, 0.8), "← 农场")
	_add_marker(_farm_layer, Vector2(10 * TILE_SIZE, 5 * TILE_SIZE), Vector2(44, 28), Color(0.36, 0.30, 0.48, 1.0), "守夜人公会")
	_add_marker(_farm_layer, Vector2(18 * TILE_SIZE, 5 * TILE_SIZE), Vector2(44, 28), Color(0.48, 0.42, 0.32, 1.0), "转职圣堂")
	_add_marker(_farm_layer, Vector2(25 * TILE_SIZE, 6 * TILE_SIZE), Vector2(36, 26), Color(0.46, 0.28, 0.22, 1.0), "铁匠铺")
	_add_marker(_farm_layer, Vector2(26 * TILE_SIZE, 14 * TILE_SIZE), Vector2(32, 24), Color(0.24, 0.22, 0.28, 1.0), "矿洞入口")


func _add_marker(parent: Node, pos: Vector2, sz: Vector2, col: Color, label_text: String) -> void:
	var rect: ColorRect = ColorRect.new()
	rect.position = pos
	rect.size = sz
	rect.color = col
	parent.add_child(rect)
	var lbl: Label = Label.new()
	lbl.position = pos + Vector2(-10, -14)
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84, 1.0))
	parent.add_child(lbl)


func _refresh_farm_tile_visual(key: String, tile_data: Dictionary) -> void:
	if _current_zone != "farm":
		return
	var node_name: String = "Tile_" + key.replace(",", "_")
	var existing: ColorRect = _farm_layer.get_node_or_null(node_name) as ColorRect
	if existing == null:
		existing = ColorRect.new()
		existing.name = node_name
		var parts: PackedStringArray = key.split(",")
		existing.position = Vector2(parts[0].to_int() * TILE_SIZE, parts[1].to_int() * TILE_SIZE)
		existing.size = Vector2(TILE_SIZE - 1, TILE_SIZE - 1)
		_farm_layer.add_child(existing)

	var state: String = str(tile_data.get("state", "grass"))
	var crop_id: String = str(tile_data.get("crop_id", ""))
	if crop_id != "":
		if bool(tile_data.get("mature", false)):
			existing.color = Color(0.95, 0.82, 0.28, 1.0)
		else:
			existing.color = Color(0.32, 0.72, 0.36, 1.0)
	elif bool(tile_data.get("has_weed", false)):
		existing.color = Color(0.28, 0.44, 0.22, 1.0)
	elif state == "corrupt":
		existing.color = Color(0.28, 0.12, 0.32, 1.0)
	elif state == "watered":
		existing.color = Color(0.24, 0.17, 0.12, 1.0)
	elif state == "tilled":
		existing.color = Color(0.42, 0.28, 0.18, 1.0)
	else:
		existing.color = Color(0.20, 0.31, 0.18, 0.65)


func _handle_primary_action() -> void:
	if _local_player == null:
		return
	var mouse_world: Vector2 = get_global_mouse_position()
	var dir: Vector2 = (mouse_world - _local_player.position).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.DOWN
	var tx: int = int(floor(mouse_world.x / float(TILE_SIZE)))
	var ty: int = int(floor(mouse_world.y / float(TILE_SIZE)))
	var slot: Dictionary = InventorySystem.get_selected_slot(Net.local_player_id)
	var item_id: String = str(slot.get("item_id", ""))
	var def: Dictionary = Registry.get_item(item_id)
	var item_type: String = str(def.get("type", ""))
	if _current_zone == "farm":
		if item_type == "tool":
			Net.submit(Commands.use_tool(item_id, tx, ty))
			return
		if item_type == "seed":
			Net.submit(Commands.plant(tx, ty, item_id))
			return
		if item_id == "purification_salt":
			Net.submit(Commands.purify_soil(tx, ty))
			return
	if item_type == "weapon":
		Net.submit(Commands.attack(dir.x, dir.y))


func _handle_interact() -> void:
	if _local_player == null:
		return
	var pos: Vector2 = _local_player.position
	if _current_zone == "farm":
		if pos.distance_to(Vector2(5 * TILE_SIZE, 6 * TILE_SIZE)) < 40.0:
			Net.submit(Commands.request_sleep())
			EventBus.toast_requested.emit("你躺下休息，迎来新的一天……", "info")
			return
		if pos.x > 26 * TILE_SIZE:
			Net.submit(Commands.change_zone("town", 0, 48.0, 144.0))
			return
		if pos.y > 15 * TILE_SIZE:
			Net.submit(Commands.change_zone("forest", 0, 120.0, 80.0))
			return
		var tx: int = int(floor(pos.x / float(TILE_SIZE)))
		var ty: int = int(floor(pos.y / float(TILE_SIZE)))
		Net.submit(Commands.harvest(tx, ty))
	elif _current_zone == "town":
		if pos.x < 3 * TILE_SIZE:
			Net.submit(Commands.change_zone("farm", 0, 420.0, 144.0))
		elif pos.distance_to(Vector2(10 * TILE_SIZE, 5 * TILE_SIZE)) < 48.0:
			var cs: Node = _hud.get_node_or_null("ClassSanctumUI")
			if cs != null:
				cs.call("open_panel")
		elif pos.distance_to(Vector2(18 * TILE_SIZE, 5 * TILE_SIZE)) < 48.0:
			var cs2: Node = _hud.get_node_or_null("ClassSanctumUI")
			if cs2 != null:
				cs2.call("open_panel")
		elif pos.distance_to(Vector2(25 * TILE_SIZE, 6 * TILE_SIZE)) < 46.0:
			var fg: Node = _hud.get_node_or_null("ForgeUI")
			if fg != null:
				fg.call("open_panel")
		elif pos.distance_to(Vector2(26 * TILE_SIZE, 14 * TILE_SIZE)) < 42.0:
			Net.submit(Commands.change_zone("mine", 1, 160.0, 120.0))


func _handle_skill(slot_idx: int) -> void:
	if _local_player == null:
		return
	var dir: Vector2 = (get_global_mouse_position() - _local_player.position).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.DOWN
	Net.submit(Commands.cast_skill(slot_idx, dir.x, dir.y))


func _on_zone_changed(pid: int, zone_id: String, floor_num: int) -> void:
	if pid == Net.local_player_id:
		_load_zone(zone_id, floor_num)


func _on_time_changed(_y: int, _s: String, _d: int, minute_of_day: int) -> void:
	_update_day_night_tint()
	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	var relics: Array = p.get("relics", []) as Array
	var curfew: int = GameClock.get_curfew_minute(relics.has("grandfather_pocketwatch"))
	if not Net.is_client() and minute_of_day >= curfew:
		Net.submit(Commands.pass_out("late"))


func _on_farm_tile_changed(pos_key_str: String, tile_data: Dictionary) -> void:
	_refresh_farm_tile_visual(pos_key_str, tile_data)


func _on_sanity_changed(pid: int, _sanity: float, _tier: String) -> void:
	if pid == Net.local_player_id:
		_update_post_fx()


func _update_day_night_tint() -> void:
	if _canvas_mod == null:
		return
	var zone_tint: Color = ZONE_TINTS.get(_current_zone, Color.WHITE) as Color
	var m: int = GameClock.minute_of_day
	var time_tint: Color = Color.WHITE
	if GameClock.is_blood_moon():
		time_tint = Color(0.68, 0.24, 0.26, 1.0)
	elif m < 480:
		time_tint = Color(0.84, 0.80, 0.90, 1.0)
	elif m >= 1080 and m < 1200:
		var t: float = float(m - 1080) / 120.0
		time_tint = Color.WHITE.lerp(Color(0.55, 0.45, 0.58, 1.0), t)
	elif m >= 1200:
		time_tint = Color(0.32, 0.34, 0.48, 1.0)
	_canvas_mod.color = zone_tint * time_tint


func _update_post_fx() -> void:
	if _sanity_rect == null:
		return
	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	var sanity: float = float(p.get("sanity", 100.0))
	var max_san: float = maxf(1.0, float(p.get("max_sanity", 100.0)))
	var active: bool = (not Settings.power_saving_mode) and (sanity < 70.0)
	_sanity_rect.visible = active
	if active:
		var mat: ShaderMaterial = _sanity_rect.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("sanity_ratio", clampf(sanity / max_san, 0.0, 1.0))
