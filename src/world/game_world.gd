extends Node2D

## 游戏世界容器：基于 Kenney 16x16 CC0 图集的 TileMapLayer 像素世界，
## 含农场光标、腐土/作物精灵、真实怪物节点、漂浮伤害数字、挥砍与技能特效、昼夜调色。

const _PixelTileset = preload("res://src/world/pixel_tileset.gd")
const _MonsterActorScript = preload("res://src/entities/monsters/monster_actor.gd")
const _NpcActorScript = preload("res://src/entities/npcs/npc_actor.gd")

const TILE_SIZE: int = 16
const ZONE_BOUNDS: Dictionary = {
	"farm": Vector2i(32, 20),
	"town": Vector2i(34, 22),
	"forest": Vector2i(32, 22),
	"coast": Vector2i(32, 20),
	"mine": Vector2i(28, 20),
	"ruins": Vector2i(28, 20),
	"frost": Vector2i(30, 20),
	"abyss": Vector2i(32, 22),
}
const ZONE_TINTS: Dictionary = {
	"farm": Color(0.92, 0.90, 0.88, 1.0),
	"town": Color(0.86, 0.86, 0.92, 1.0),
	"forest": Color(0.72, 0.85, 0.74, 1.0),
	"coast": Color(0.74, 0.84, 0.96, 1.0),
	"mine": Color(0.68, 0.66, 0.74, 1.0),
	"ruins": Color(0.84, 0.78, 0.66, 1.0),
	"frost": Color(0.74, 0.86, 0.98, 1.0),
	"abyss": Color(0.66, 0.48, 0.78, 1.0),
}

@onready var _canvas_mod: CanvasModulate = $CanvasModulate
@onready var _ground_layer: TileMapLayer = $GroundTileMap
@onready var _decor_layer: TileMapLayer = $DecorTileMap
@onready var _farm_layer: Node2D = $FarmOverlay
@onready var _wall_body: StaticBody2D = $WallBody
@onready var _entity_layer: Node2D = $Entities
@onready var _vfx_layer: Node2D = $VFXLayer
@onready var _sanity_rect: ColorRect = $PostFX/SanityRect
@onready var _hud: CanvasLayer = $HUD

var _local_player: CharacterBody2D = null
var _remote_players: Dictionary = {} # player_id -> Node2D
var _monster_nodes: Dictionary = {}  # entity_id -> Node2D
var _npc_nodes: Array[Node2D] = []
var _current_zone: String = "farm"
var _current_floor: int = 0
var _fx_time: float = 0.0
var _cursor_rect: ReferenceRect = null
var _weed_tex: Texture2D = null


func _ready() -> void:
	var ts: TileSet = _PixelTileset.get_tileset()
	_ground_layer.tile_set = ts
	_decor_layer.tile_set = ts
	var wp: String = "res://assets/third_party/ninja_adventure/content/destroyable/grass.png"
	if ResourceLoader.exists(wp):
		_weed_tex = load(wp) as Texture2D

	_cursor_rect = ReferenceRect.new()
	_cursor_rect.size = Vector2(TILE_SIZE, TILE_SIZE)
	_cursor_rect.border_color = Color(1.0, 0.92, 0.48, 0.9)
	_cursor_rect.border_width = 1.0
	_cursor_rect.editor_only = false
	_cursor_rect.visible = false
	_vfx_layer.add_child(_cursor_rect)

	_spawn_local_player()
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.time_changed.connect(_on_time_changed)
	EventBus.farm_tile_changed.connect(_on_farm_tile_changed)
	EventBus.sanity_changed.connect(_on_sanity_changed)
	EventBus.settings_changed.connect(_update_post_fx)
	EventBus.net_player_joined.connect(_on_net_player_joined)
	EventBus.net_player_left.connect(_on_net_player_left)
	EventBus.entity_spawned.connect(_on_entity_spawned)
	EventBus.entity_removed.connect(_on_entity_removed)
	EventBus.combat_hit.connect(_on_combat_hit)
	EventBus.skill_cast.connect(_on_skill_cast)

	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	_load_zone(str(p.get("zone_id", "farm")), int(p.get("floor", 0)))
	_update_day_night_tint()
	_update_post_fx()


func _process(delta: float) -> void:
	if _sanity_rect != null and _sanity_rect.visible:
		_fx_time += delta
		var mat: ShaderMaterial = _sanity_rect.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("time_sec", _fx_time)
	if _cursor_rect != null and _current_zone == "farm":
		var mw: Vector2 = get_global_mouse_position()
		var tx: int = int(floor(mw.x / float(TILE_SIZE)))
		var ty: int = int(floor(mw.y / float(TILE_SIZE)))
		_cursor_rect.position = Vector2(tx * TILE_SIZE, ty * TILE_SIZE)
		_cursor_rect.visible = true
	elif _cursor_rect != null:
		_cursor_rect.visible = false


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
	_ground_layer.clear()
	_decor_layer.clear()
	for c in _farm_layer.get_children():
		c.queue_free()
	for c in _wall_body.get_children():
		c.queue_free()
	for eid_var in _monster_nodes.keys():
		var mn: Node = _monster_nodes[eid_var] as Node
		if is_instance_valid(mn):
			mn.queue_free()
	_monster_nodes.clear()
	for nn in _npc_nodes:
		if is_instance_valid(nn):
			nn.queue_free()
	_npc_nodes.clear()

	var bounds: Vector2i = ZONE_BOUNDS.get(zone_id, Vector2i(32, 20)) as Vector2i
	var w_px: float = float(bounds.x * TILE_SIZE)
	var h_px: float = float(bounds.y * TILE_SIZE)
	_add_wall_rect(Vector2(w_px * 0.5, -8.0), Vector2(w_px, 16.0))
	_add_wall_rect(Vector2(w_px * 0.5, h_px + 8.0), Vector2(w_px, 16.0))
	_add_wall_rect(Vector2(-8.0, h_px * 0.5), Vector2(16.0, h_px))
	_add_wall_rect(Vector2(w_px + 8.0, h_px * 0.5), Vector2(16.0, h_px))

	match zone_id:
		"farm":
			_paint_farm(bounds)
		"town":
			_paint_town(bounds)
		"forest":
			_paint_forest(bounds)
			_ensure_outdoor_monsters("forest", "forest_wolf", 4)
		"coast":
			_paint_coast(bounds)
			_ensure_outdoor_monsters("coast", "coast_drowned", 4)
		_:
			_paint_dungeon(bounds, zone_id)

	# 绑定当前区域怪物
	for e in WorldState.get_entities_in_zone(zone_id, floor_num):
		if str(e.get("kind", "")) == "monster":
			_spawn_monster_node(int(e.get("entity_id", -1)))

	# 生成当前区域可见 NPC（若脚本已加载）
	_spawn_zone_npcs(zone_id)
	_update_day_night_tint()


func _add_wall_rect(pos: Vector2, sz: Vector2) -> void:
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = sz
	cs.shape = rect
	cs.position = pos
	_wall_body.add_child(cs)


func _paint_grass_base(bounds: Vector2i, dark_forest: bool = false) -> void:
	for y in range(bounds.y):
		for x in range(bounds.x):
			var h: int = abs((x * 37 + y * 17) % 11)
			var tile: Vector2i = Vector2i(0, 0)
			if h == 0:
				tile = Vector2i(2, 0)
			elif h <= 3:
				tile = Vector2i(1, 0)
			_ground_layer.set_cell(Vector2i(x, y), 0, tile)
			if x == 0 or y == 0 or x == bounds.x - 1 or y == bounds.y - 1:
				if dark_forest or (x + y) % 2 == 0:
					_decor_layer.set_cell(Vector2i(x, y), 0, Vector2i(4, 1))
			elif dark_forest and h == 5 and x > 2 and x < bounds.x - 3 and y > 2 and y < bounds.y - 3:
				_decor_layer.set_cell(Vector2i(x, y), 0, Vector2i(5, 2))


func _stamp_house(top_left: Vector2i, red_roof: bool, label_text: String) -> void:
	var ox: int = 4 if red_roof else 0
	for dy in range(4):
		for dx in range(3):
			_decor_layer.set_cell(top_left + Vector2i(dx, dy), 0, Vector2i(ox + dx, 4 + dy))
	_add_world_label(Vector2((top_left.x + 1.5) * TILE_SIZE, top_left.y * TILE_SIZE - 14), label_text)


func _paint_farm(bounds: Vector2i) -> void:
	_paint_grass_base(bounds, false)
	# 农舍与水井、木推车售卖箱
	_stamp_house(Vector2i(2, 2), false, "农舍 [右键睡觉]")
	_decor_layer.set_cell(Vector2i(6, 4), 0, Vector2i(8, 7))
	_decor_layer.set_cell(Vector2i(6, 5), 0, Vector2i(8, 8))
	_decor_layer.set_cell(Vector2i(6, 2), 0, Vector2i(9, 4))
	_add_world_label(Vector2(6.5 * TILE_SIZE, 1.3 * TILE_SIZE), "售卖箱")

	# 木栅栏围起耕地
	for tx in range(7, 21):
		_decor_layer.set_cell(Vector2i(tx, 4), 0, Vector2i(9, 6))
		_decor_layer.set_cell(Vector2i(tx, 13), 0, Vector2i(9, 6))

	# 向右通往灰雾镇的石子路 & 向下通往迷雾森林的土路
	for x in range(18, bounds.x):
		_ground_layer.set_cell(Vector2i(x, 8), 0, Vector2i(1, 2))
		_ground_layer.set_cell(Vector2i(x, 9), 0, Vector2i(1, 2))
	_decor_layer.set_cell(Vector2i(bounds.x - 3, 7), 0, Vector2i(11, 6))
	_add_world_label(Vector2((bounds.x - 3) * TILE_SIZE, 6.2 * TILE_SIZE), "灰雾镇 → [右键]")

	for y in range(13, bounds.y):
		_ground_layer.set_cell(Vector2i(13, y), 0, Vector2i(1, 2))
		_ground_layer.set_cell(Vector2i(14, y), 0, Vector2i(1, 2))
	_decor_layer.set_cell(Vector2i(12, bounds.y - 2), 0, Vector2i(11, 6))
	_add_world_label(Vector2(14 * TILE_SIZE, (bounds.y - 2.6) * TILE_SIZE), "迷雾森林 ↓ [右键]")

	# 树木点缀
	for pt in [Vector2i(22, 2), Vector2i(24, 3), Vector2i(27, 2), Vector2i(23, 13), Vector2i(26, 14), Vector2i(3, 14), Vector2i(6, 15)]:
		_decor_layer.set_cell(pt, 0, Vector2i(4, 0))
		_decor_layer.set_cell(pt + Vector2i(0, 1), 0, Vector2i(4, 1))

	var tiles: Dictionary = WorldState.world_data.get("farm_tiles", {}) as Dictionary
	for key_var in tiles.keys():
		_refresh_farm_tile_visual(str(key_var), tiles[key_var] as Dictionary)


func _paint_town(bounds: Vector2i) -> void:
	_paint_grass_base(bounds, false)
	# 中央石板广场
	for y in range(7, 15):
		for x in range(8, 25):
			_ground_layer.set_cell(Vector2i(x, y), 0, Vector2i(1, 9))
	# 东西主路
	for x in range(0, bounds.x):
		_ground_layer.set_cell(Vector2i(x, 9), 0, Vector2i(1, 2))
		_ground_layer.set_cell(Vector2i(x, 10), 0, Vector2i(1, 2))
	# 四座小镇建筑
	_stamp_house(Vector2i(9, 3), false, "守夜人公会 [右键]")
	_stamp_house(Vector2i(16, 3), false, "转职圣堂 [右键]")
	_stamp_house(Vector2i(23, 3), true, "铁匠铺 [右键]")
	_stamp_house(Vector2i(12, 13), true, "杂货店")
	# 矿洞拱门入口
	_decor_layer.set_cell(Vector2i(26, 13), 0, Vector2i(3, 9))
	_decor_layer.set_cell(Vector2i(27, 13), 0, Vector2i(4, 9))
	_decor_layer.set_cell(Vector2i(26, 14), 0, Vector2i(3, 10))
	_decor_layer.set_cell(Vector2i(27, 14), 0, Vector2i(4, 10))
	_add_world_label(Vector2(27 * TILE_SIZE, 12.1 * TILE_SIZE), "矿洞入口 [右键]")
	_add_world_label(Vector2(2.5 * TILE_SIZE, 8.2 * TILE_SIZE), "← 回农场 [右键]")
	_add_world_label(Vector2(17 * TILE_SIZE, (bounds.y - 2.4) * TILE_SIZE), "沉船海岸 ↓ [右键]")


func _paint_forest(bounds: Vector2i) -> void:
	_paint_grass_base(bounds, true)
	for pt in [Vector2i(5, 4), Vector2i(9, 3), Vector2i(20, 4), Vector2i(25, 6), Vector2i(6, 15), Vector2i(22, 14), Vector2i(14, 17)]:
		_decor_layer.set_cell(pt, 0, Vector2i(4, 0))
		_decor_layer.set_cell(pt + Vector2i(0, 1), 0, Vector2i(4, 1))
	_decor_layer.set_cell(Vector2i(24, 10), 1, Vector2i(5, 5))
	_add_world_label(Vector2(24.5 * TILE_SIZE, 9.0 * TILE_SIZE), "东方封印石 [右键]")
	_add_world_label(Vector2(6 * TILE_SIZE, 1.5 * TILE_SIZE), "↑ 回农场 [右键]")


func _paint_coast(bounds: Vector2i) -> void:
	for y in range(bounds.y):
		for x in range(bounds.x):
			var is_sand: bool = y < 12
			_ground_layer.set_cell(Vector2i(x, y), 0, Vector2i(1, 2) if is_sand else Vector2i(1, 9))
			if y == 12:
				_ground_layer.set_cell(Vector2i(x, y), 0, Vector2i(0, 8))
	_decor_layer.set_cell(Vector2i(22, 8), 1, Vector2i(5, 5))
	_add_world_label(Vector2(22.5 * TILE_SIZE, 7.0 * TILE_SIZE), "南方封印石 [右键]")
	_add_world_label(Vector2(10 * TILE_SIZE, 11.2 * TILE_SIZE), "钓鱼点 [右键钓鱼]")
	_add_world_label(Vector2(16 * TILE_SIZE, 1.4 * TILE_SIZE), "↑ 回灰雾镇 [右键]")


func _paint_dungeon(bounds: Vector2i, zone_id: String) -> void:
	for y in range(bounds.y):
		for x in range(bounds.x):
			var is_wall: bool = (x == 0 or y <= 1 or x == bounds.x - 1 or y == bounds.y - 1)
			if is_wall:
				_ground_layer.set_cell(Vector2i(x, y), 1, Vector2i(4, 0) if y == 0 else Vector2i(4, 1))
			else:
				_ground_layer.set_cell(Vector2i(x, y), 1, Vector2i(0 + (x + y) % 3, 4))
	# 矿轨与宝箱
	for x in range(5, bounds.x - 5):
		_decor_layer.set_cell(Vector2i(x, 6), 1, Vector2i(8, 6))
	_decor_layer.set_cell(Vector2i(bounds.x - 5, 4), 1, Vector2i(5, 7))
	_decor_layer.set_cell(Vector2i(bounds.x - 5, 11), 1, Vector2i(6, 5))
	_add_world_label(Vector2((bounds.x - 4.5) * TILE_SIZE, 10.0 * TILE_SIZE), "下层 [右键]")
	_add_world_label(Vector2(4.5 * TILE_SIZE, 2.2 * TILE_SIZE), "返回灰雾镇 [右键]")
	if zone_id == "abyss":
		_add_world_label(Vector2(bounds.x * 0.5 * TILE_SIZE, 3.0 * TILE_SIZE), "梦渊深处 · 低语回荡")


func _ensure_outdoor_monsters(zone_id: String, monster_id: String, count: int) -> void:
	var existing: Array[Dictionary] = WorldState.get_entities_in_zone(zone_id, 0)
	if not existing.is_empty():
		return
	var mdef: Dictionary = Registry.get_monster(monster_id)
	for i in range(count):
		WorldState.spawn_entity({
			"kind": "monster",
			"monster_id": monster_id,
			"zone_id": zone_id,
			"floor": 0,
			"x": 160.0 + float(i) * 56.0,
			"y": 130.0 + float((i % 2) * 38),
			"hp": int(mdef.get("hp", 30)),
			"max_hp": int(mdef.get("hp", 30)),
			"def": int(mdef.get("def", 2)),
			"is_elite": (i == count - 1),
		})


func _spawn_zone_npcs(zone_id: String) -> void:
	var npcs: Array[Dictionary] = NpcSystem.get_npcs_in_zone(zone_id)
	for nd in npcs:
		var actor: Node2D = _NpcActorScript.new() as Node2D
		actor.call("setup_npc", nd)
		_entity_layer.add_child(actor)
		_npc_nodes.append(actor)


func _spawn_monster_node(eid: int) -> void:
	if eid <= 0 or _monster_nodes.has(eid):
		return
	var m: Node2D = _MonsterActorScript.new() as Node2D
	m.set("entity_id", eid)
	_entity_layer.add_child(m)
	_monster_nodes[eid] = m


func _add_world_label(pos: Vector2, label_text: String) -> void:
	var lbl: Label = Label.new()
	lbl.position = pos + Vector2(-42, 0)
	lbl.custom_minimum_size = Vector2(84, 14)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = label_text
	lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.80, 0.95))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_farm_layer.add_child(lbl)


func _refresh_farm_tile_visual(key: String, tile_data: Dictionary) -> void:
	if _current_zone != "farm":
		return
	var node_name: String = "Tile_" + key.replace(",", "_")
	var existing: Sprite2D = _farm_layer.get_node_or_null(node_name) as Sprite2D
	if existing == null:
		existing = Sprite2D.new()
		existing.name = node_name
		var parts: PackedStringArray = key.split(",")
		existing.position = Vector2(parts[0].to_int() * TILE_SIZE + 8, parts[1].to_int() * TILE_SIZE + 8)
		_farm_layer.add_child(existing)

	var state: String = str(tile_data.get("state", "grass"))
	var crop_id: String = str(tile_data.get("crop_id", ""))
	if crop_id != "":
		if bool(tile_data.get("mature", false)):
			existing.texture = _PixelTileset.get_atlas_texture(0, Vector2i(5, 0))
			existing.modulate = Color(1.15, 0.95, 0.45, 1.0)
		else:
			existing.texture = _PixelTileset.get_atlas_texture(0, Vector2i(5, 1))
			existing.modulate = Color.WHITE
	elif bool(tile_data.get("has_weed", false)):
		existing.texture = _weed_tex if _weed_tex != null else _PixelTileset.get_atlas_texture(0, Vector2i(4, 2))
		existing.modulate = Color(0.85, 0.95, 0.8, 1.0)
	elif state == "corrupt":
		existing.texture = _PixelTileset.get_atlas_texture(0, Vector2i(1, 2))
		existing.modulate = Color(0.45, 0.22, 0.58, 1.0)
	elif state == "watered":
		existing.texture = _PixelTileset.get_atlas_texture(0, Vector2i(1, 2))
		existing.modulate = Color(0.56, 0.48, 0.44, 1.0)
	elif state == "tilled":
		existing.texture = _PixelTileset.get_atlas_texture(0, Vector2i(1, 2))
		existing.modulate = Color(0.95, 0.85, 0.72, 1.0)
	else:
		existing.texture = null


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
			var r: Dictionary = Net.submit(Commands.use_tool(item_id, tx, ty))
			if not bool(r.get("ok", false)) and item_id in ["tool_axe", "tool_pickaxe"]:
				_local_player.call("play_swing", dir)
				Net.submit(Commands.attack(dir.x, dir.y))
			return
		if item_type == "seed":
			Net.submit(Commands.plant(tx, ty, item_id))
			return
		if item_id == "purification_salt":
			var pr: Dictionary = Net.submit(Commands.purify_soil(tx, ty))
			if bool(pr.get("ok", false)):
				EventBus.toast_requested.emit("腐化土地已净化！", "info")
			return
	_local_player.call("play_swing", dir)
	Net.submit(Commands.attack(dir.x, dir.y))


func _handle_interact() -> void:
	if _local_player == null:
		return
	var pos: Vector2 = _local_player.position
	# 优先检查附近 NPC 对话
	for nn in _npc_nodes:
		if is_instance_valid(nn) and pos.distance_to(nn.position) < 34.0:
			var npc_id: String = str(nn.get("npc_id"))
			var dlg: Node = _hud.get_node_or_null("DialogueUI")
			if dlg != null:
				dlg.call("open_npc", npc_id)
				return

	if _current_zone == "farm":
		if pos.distance_to(Vector2(3.5 * TILE_SIZE, 5.5 * TILE_SIZE)) < 46.0:
			Net.submit(Commands.request_sleep())
			EventBus.toast_requested.emit("休息一晚，迎来新的一天……", "info")
			return
		if pos.distance_to(Vector2(6.5 * TILE_SIZE, 2.5 * TILE_SIZE)) < 36.0:
			var inv_ui: Node = _hud.get_node_or_null("InventoryUI")
			if inv_ui != null:
				inv_ui.call("refresh")
				(inv_ui as CanvasItem).visible = true
			return
		if pos.x > 27 * TILE_SIZE:
			Net.submit(Commands.change_zone("town", 0, 48.0, 152.0))
			return
		if pos.y > 16 * TILE_SIZE:
			Net.submit(Commands.change_zone("forest", 0, 96.0, 56.0))
			return
		var tx: int = int(floor(pos.x / float(TILE_SIZE)))
		var ty: int = int(floor(pos.y / float(TILE_SIZE)))
		Net.submit(Commands.harvest(tx, ty))
	elif _current_zone == "town":
		if pos.x < 3.5 * TILE_SIZE:
			Net.submit(Commands.change_zone("farm", 0, 420.0, 144.0))
		elif pos.y > 18 * TILE_SIZE:
			Net.submit(Commands.change_zone("coast", 0, 250.0, 48.0))
		elif pos.distance_to(Vector2(10.5 * TILE_SIZE, 6.5 * TILE_SIZE)) < 50.0 or pos.distance_to(Vector2(17.5 * TILE_SIZE, 6.5 * TILE_SIZE)) < 50.0:
			var cs: Node = _hud.get_node_or_null("ClassSanctumUI")
			if cs != null:
				cs.call("open_panel")
		elif pos.distance_to(Vector2(24.5 * TILE_SIZE, 6.5 * TILE_SIZE)) < 48.0:
			var fg: Node = _hud.get_node_or_null("ForgeUI")
			if fg != null:
				fg.call("open_panel")
		elif pos.distance_to(Vector2(26.5 * TILE_SIZE, 14 * TILE_SIZE)) < 48.0:
			Net.submit({"type": "enter_dungeon_floor", "zone_id": "mine", "floor": 1})
	elif _current_zone == "forest":
		if pos.y < 3.5 * TILE_SIZE:
			Net.submit(Commands.change_zone("farm", 0, 224.0, 240.0))
		elif pos.distance_to(Vector2(24 * TILE_SIZE, 10 * TILE_SIZE)) < 40.0:
			Net.submit(Commands.inspect_seal())
			EventBus.toast_requested.emit("你触碰了东方封印石——理智侵蚀已苏醒！", "warn")
	elif _current_zone == "coast":
		if pos.y < 3.5 * TILE_SIZE:
			Net.submit(Commands.change_zone("town", 0, 270.0, 260.0))
		elif pos.y > 10 * TILE_SIZE and pos.y < 14 * TILE_SIZE:
			var fr: Dictionary = Net.submit({"type": "catch_fish"}) as Dictionary
			if bool(fr.get("ok", false)):
				EventBus.toast_requested.emit("钓到了 %s！" % str(Registry.get_item(str(fr.get("fish_id", ""))).get("name", "鱼")), "info")
	else:
		var bounds: Vector2i = ZONE_BOUNDS.get(_current_zone, Vector2i(28, 20)) as Vector2i
		if pos.x < 6 * TILE_SIZE and pos.y < 5 * TILE_SIZE:
			Net.submit(Commands.change_zone("town", 0, 410.0, 220.0))
		elif pos.distance_to(Vector2((bounds.x - 5) * TILE_SIZE, 11 * TILE_SIZE)) < 48.0:
			Net.submit({"type": "enter_dungeon_floor", "zone_id": _current_zone, "floor": _current_floor + 1})


func _handle_skill(slot_idx: int) -> void:
	if _local_player == null:
		return
	var dir: Vector2 = (get_global_mouse_position() - _local_player.position).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.DOWN
	Net.submit(Commands.cast_skill(slot_idx, dir.x, dir.y))


func _on_entity_spawned(eid: int, data: Dictionary) -> void:
	if str(data.get("kind", "")) == "monster" and str(data.get("zone_id", "")) == _current_zone and int(data.get("floor", 0)) == _current_floor:
		_spawn_monster_node(eid)


func _on_entity_removed(eid: int) -> void:
	if _monster_nodes.has(eid):
		var mn: Node = _monster_nodes[eid] as Node
		if is_instance_valid(mn):
			mn.queue_free()
		_monster_nodes.erase(eid)


func _on_combat_hit(_atk_id: int, target_id: int, damage: int, is_crit: bool, pos: Vector2) -> void:
	if _monster_nodes.has(target_id):
		var mn: Node = _monster_nodes[target_id] as Node
		if is_instance_valid(mn) and mn.has_method("flash_hit"):
			mn.call("flash_hit")
	_spawn_damage_popup(pos + Vector2(0, -14), "-%d%s" % [damage, "!" if is_crit else ""], Color(1.0, 0.85, 0.25) if is_crit else Color(1.0, 0.42, 0.42))


func _on_skill_cast(pid: int, _skill_id: String, dir: Vector2) -> void:
	if pid != Net.local_player_id or _local_player == null:
		return
	var ring: ColorRect = ColorRect.new()
	ring.size = Vector2(36, 36)
	ring.position = _local_player.position + dir * 24.0 - Vector2(18, 18)
	ring.color = Color(0.55, 0.78, 1.0, 0.45)
	_vfx_layer.add_child(ring)
	var tw: Tween = create_tween()
	tw.tween_property(ring, "modulate:a", 0.0, 0.25)
	tw.tween_callback(ring.queue_free)


func _spawn_damage_popup(pos: Vector2, text_val: String, col: Color) -> void:
	var lbl: Label = Label.new()
	lbl.text = text_val
	lbl.position = pos
	lbl.modulate = col
	_vfx_layer.add_child(lbl)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", pos.y - 22.0, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(lbl.queue_free)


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
		time_tint = Color(0.86, 0.84, 0.92, 1.0)
	elif m >= 1080 and m < 1200:
		var t: float = float(m - 1080) / 120.0
		time_tint = Color.WHITE.lerp(Color(0.56, 0.46, 0.60, 1.0), t)
	elif m >= 1200:
		time_tint = Color(0.36, 0.38, 0.52, 1.0)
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
