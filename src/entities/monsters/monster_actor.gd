extends Node2D

## 怪物表现层：Kenney Tiny Dungeon 16x16 真实像素怪物贴图 + 精英/Boss 缩放 + 受击闪白 + 0.2s AI + 红色攻击前摇。

const _PixelTileset = preload("res://src/world/pixel_tileset.gd")
const AI_TICK: float = 0.2

@export var entity_id: int = -1
var _ai_timer: float = 0.0
var _telegraph_timer: float = 0.0
var _flash_timer: float = 0.0
var _sprite: Sprite2D = null
var _hp_bar_bg: ColorRect = null
var _hp_bar: ColorRect = null
var _telegraph: ColorRect = null
var _name_label: Label = null


func _ready() -> void:
	var e: Dictionary = WorldState.entities.get(entity_id, {}) as Dictionary
	var mid: String = str(e.get("monster_id", "mine_slime"))
	var mdef: Dictionary = Registry.get_monster(mid)
	var is_boss: bool = bool(mdef.get("boss", false))
	var is_elite: bool = bool(e.get("is_elite", mdef.get("elite", false)))

	_telegraph = ColorRect.new()
	_telegraph.color = Color(0.95, 0.14, 0.16, 0.34)
	var tr: float = 42.0 if is_boss else 30.0
	_telegraph.size = Vector2(tr, tr)
	_telegraph.position = Vector2(-tr * 0.5, -tr * 0.5)
	_telegraph.visible = false
	add_child(_telegraph)

	_sprite = Sprite2D.new()
	var tex: AtlasTexture = _PixelTileset.get_monster_atlas(mid)
	if tex != null:
		_sprite.texture = tex
	else:
		var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.68, 0.22, 0.28, 1.0))
		_sprite.texture = ImageTexture.create_from_image(img)
	var sc: float = 1.8 if is_boss else (1.35 if is_elite else 1.0)
	_sprite.scale = Vector2(sc, sc)
	if is_elite:
		_sprite.modulate = Color(1.0, 0.72, 0.9, 1.0)
	elif is_boss:
		_sprite.modulate = Color(1.0, 0.55, 0.55, 1.0)
	add_child(_sprite)

	_hp_bar_bg = ColorRect.new()
	_hp_bar_bg.color = Color(0.08, 0.06, 0.08, 0.85)
	var bw: float = 28.0 if is_boss else 18.0
	_hp_bar_bg.size = Vector2(bw, 3)
	_hp_bar_bg.position = Vector2(-bw * 0.5, -13.0 * sc)
	add_child(_hp_bar_bg)

	_hp_bar = ColorRect.new()
	_hp_bar.color = Color(0.92, 0.22, 0.22, 1.0)
	_hp_bar.size = Vector2(bw, 3)
	_hp_bar.position = Vector2(-bw * 0.5, -13.0 * sc)
	add_child(_hp_bar)

	if is_boss or is_elite:
		_name_label = Label.new()
		_name_label.text = str(mdef.get("name", mid))
		_name_label.position = Vector2(-48, -28.0 * sc)
		_name_label.custom_minimum_size = Vector2(96, 12)
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.modulate = Color(1.0, 0.65, 0.65, 1.0) if is_boss else Color(0.95, 0.78, 1.0, 1.0)
		add_child(_name_label)


func flash_hit() -> void:
	_flash_timer = 0.12
	if _sprite != null:
		_sprite.modulate = Color(2.5, 2.5, 2.5, 1.0)


func _process(delta: float) -> void:
	if entity_id <= 0 or not WorldState.entities.has(entity_id):
		queue_free()
		return
	var e: Dictionary = WorldState.entities[entity_id] as Dictionary
	position = position.lerp(Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0))), clampf(delta * 10.0, 0.0, 1.0)) if position.distance_to(Vector2.ZERO) > 0.1 else Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
	var max_hp: float = maxf(1.0, float(e.get("max_hp", 1)))
	var bw: float = _hp_bar_bg.size.x
	_hp_bar.size.x = bw * clampf(float(e.get("hp", 0)) / max_hp, 0.0, 1.0)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _sprite != null:
			_sprite.modulate = Color.WHITE

	if _telegraph_timer > 0.0:
		_telegraph_timer -= delta
		_telegraph.visible = true
		if _telegraph_timer <= 0.0:
			_telegraph.visible = false
			if not Net.is_client():
				_execute_attack(e)
		return

	_ai_timer += delta
	if _ai_timer >= AI_TICK:
		_ai_timer = 0.0
		if not Net.is_client():
			_decide_ai(e)


func _decide_ai(e: Dictionary) -> void:
	var target: Dictionary = WorldState.get_player(Net.local_player_id)
	if str(target.get("zone_id", "")) != str(e.get("zone_id", "")):
		return
	var tp: Vector2 = Vector2(float(target.get("x", 0.0)), float(target.get("y", 0.0)))
	var cur: Vector2 = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
	var diff: Vector2 = tp - cur
	var dist: float = diff.length()
	if dist < 28.0:
		_telegraph_timer = 0.45
	elif dist < 150.0:
		var step: Vector2 = diff.normalized() * 8.0
		e["x"] = cur.x + step.x
		e["y"] = cur.y + step.y


func _execute_attack(e: Dictionary) -> void:
	var mdef: Dictionary = Registry.get_monster(str(e.get("monster_id", "mine_slime")))
	var target: Dictionary = WorldState.get_player(Net.local_player_id)
	var tp: Vector2 = Vector2(float(target.get("x", 0.0)), float(target.get("y", 0.0)))
	var cur: Vector2 = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
	if tp.distance_to(cur) <= 34.0:
		Net.submit({"type": "player_take_damage", "amount": float(mdef.get("atk", 6))})
