extends RefCounted

## 共享 16x16 CC0 像素图集构建器（Kenney Tiny Town = source 0, Kenney Tiny Dungeon = source 1）。
class_name PixelTileset

const TOWN_PATH: String = "res://assets/third_party/kenney_tiny_town/Tilemap/tilemap_packed.png"
const DUNGEON_PATH: String = "res://assets/third_party/kenney_tiny_dungeon/Tilemap/tilemap_packed.png"
const TILE_SIZE: int = 16

static var _cached_tileset: TileSet = null
static var _cached_town_tex: Texture2D = null
static var _cached_dungeon_tex: Texture2D = null


static func get_town_texture() -> Texture2D:
	if _cached_town_tex == null and ResourceLoader.exists(TOWN_PATH):
		_cached_town_tex = load(TOWN_PATH) as Texture2D
	return _cached_town_tex


static func get_dungeon_texture() -> Texture2D:
	if _cached_dungeon_tex == null and ResourceLoader.exists(DUNGEON_PATH):
		_cached_dungeon_tex = load(DUNGEON_PATH) as Texture2D
	return _cached_dungeon_tex


static func get_atlas_texture(source_id: int, coord: Vector2i) -> AtlasTexture:
	var base: Texture2D = get_town_texture() if source_id == 0 else get_dungeon_texture()
	if base == null:
		return null
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = base
	atlas.region = Rect2(coord.x * TILE_SIZE, coord.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	return atlas


static func get_tileset() -> TileSet:
	if _cached_tileset != null:
		return _cached_tileset
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)

	var town_tex: Texture2D = get_town_texture()
	if town_tex != null:
		var src0: TileSetAtlasSource = TileSetAtlasSource.new()
		src0.texture = town_tex
		src0.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
		for y in range(11):
			for x in range(12):
				src0.create_tile(Vector2i(x, y))
		ts.add_source(src0, 0)

	var dungeon_tex: Texture2D = get_dungeon_texture()
	if dungeon_tex != null:
		var src1: TileSetAtlasSource = TileSetAtlasSource.new()
		src1.texture = dungeon_tex
		src1.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
		for y in range(11):
			for x in range(12):
				src1.create_tile(Vector2i(x, y))
		ts.add_source(src1, 1)

	_cached_tileset = ts
	return ts


static func get_monster_atlas(monster_id: String) -> AtlasTexture:
	match monster_id:
		"mine_slime": return get_atlas_texture(1, Vector2i(0, 9))
		"mine_bat": return get_atlas_texture(1, Vector2i(0, 10))
		"mine_goblin": return get_atlas_texture(1, Vector2i(1, 9))
		"mine_golem": return get_atlas_texture(1, Vector2i(1, 9))
		"mine_gazer": return get_atlas_texture(1, Vector2i(2, 10))
		"forest_wolf": return get_atlas_texture(1, Vector2i(3, 10))
		"ruins_hound": return get_atlas_texture(1, Vector2i(4, 10))
		"coast_drowned": return get_atlas_texture(1, Vector2i(2, 9))
		"frost_wraith": return get_atlas_texture(1, Vector2i(1, 10))
		"abyss_spawn": return get_atlas_texture(1, Vector2i(1, 10))
		"boss_rot_mother": return get_atlas_texture(1, Vector2i(2, 10))
		"boss_drowned_king": return get_atlas_texture(1, Vector2i(2, 9))
		"boss_thousand_scribe": return get_atlas_texture(1, Vector2i(3, 9))
		"boss_frost_prophet": return get_atlas_texture(1, Vector2i(3, 9))
		"boss_ygsath_avatar": return get_atlas_texture(1, Vector2i(3, 9))
	return get_atlas_texture(1, Vector2i(0, 9))


static func get_npc_atlas(npc_id: String) -> AtlasTexture:
	match npc_id:
		"edwin": return get_atlas_texture(1, Vector2i(3, 7))
		"leah": return get_atlas_texture(1, Vector2i(2, 7))
		"casper": return get_atlas_texture(1, Vector2i(1, 7))
		"martina": return get_atlas_texture(1, Vector2i(3, 8))
		"victor": return get_atlas_texture(1, Vector2i(4, 7))
		"tom": return get_atlas_texture(1, Vector2i(4, 8))
		"irene": return get_atlas_texture(1, Vector2i(0, 7))
		"noah": return get_atlas_texture(1, Vector2i(2, 8))
		"gray_traveler": return get_atlas_texture(1, Vector2i(0, 7))
		"hobbs": return get_atlas_texture(1, Vector2i(0, 8))
	return get_atlas_texture(1, Vector2i(1, 7))
