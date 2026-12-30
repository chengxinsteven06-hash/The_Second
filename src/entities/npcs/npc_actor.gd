extends Node2D

## NPC 表现层：Kenney Tiny Dungeon 16x16 角色精灵 + 头顶姓名与身份提示 + 阴影。

const _PixelTileset = preload("res://src/world/pixel_tileset.gd")

var npc_id: String = ""
var npc_data: Dictionary = {}


func setup_npc(data: Dictionary) -> void:
	npc_data = data
	npc_id = str(data.get("id", ""))
	position = Vector2(float(data.get("x", 160.0)), float(data.get("y", 120.0)))

	var sh_path: String = "res://assets/third_party/ninja_adventure/content/character/Shadow.png"
	if ResourceLoader.exists(sh_path):
		var sh: Sprite2D = Sprite2D.new()
		sh.texture = load(sh_path) as Texture2D
		sh.position = Vector2(0, 6)
		sh.modulate = Color(1, 1, 1, 0.5)
		sh.z_index = -1
		add_child(sh)

	var sp: Sprite2D = Sprite2D.new()
	var tex: AtlasTexture = _PixelTileset.get_npc_atlas(npc_id)
	if tex != null:
		sp.texture = tex
	add_child(sp)

	var lbl: Label = Label.new()
	lbl.text = str(data.get("name", npc_id))
	lbl.position = Vector2(-36, -24)
	lbl.custom_minimum_size = Vector2(72, 12)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.72, 1.0))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	add_child(lbl)
