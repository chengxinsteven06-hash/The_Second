extends Node2D

## 怪物表现层：0.2s 一次 AI 决策（巡逻 / 追击 / 红色地面前摇预警 / 攻击），低开销高可读性。

const AI_TICK: float = 0.2

@export var entity_id: int = -1
var _ai_timer: float = 0.0
var _telegraph_timer: float = 0.0
var _sprite: Sprite2D = null
var _hp_bar: ColorRect = null
var _telegraph: ColorRect = null


func _ready() -> void:
	_sprite = Sprite2D.new()
	var img: Image = Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.68, 0.22, 0.28, 1.0))
	_sprite.texture = ImageTexture.create_from_image(img)
	add_child(_sprite)

	_telegraph = ColorRect.new()
	_telegraph.color = Color(0.95, 0.15, 0.15, 0.35)
	_telegraph.size = Vector2(28, 28)
	_telegraph.position = Vector2(-14, -14)
	_telegraph.visible = false
	add_child(_telegraph)

	_hp_bar = ColorRect.new()
	_hp_bar.color = Color(0.9, 0.2, 0.2, 0.9)
	_hp_bar.size = Vector2(16, 2)
	_hp_bar.position = Vector2(-8, -12)
	add_child(_hp_bar)


func _process(delta: float) -> void:
	if entity_id <= 0 or not WorldState.entities.has(entity_id):
		queue_free()
		return
	var e: Dictionary = WorldState.entities[entity_id] as Dictionary
	position = Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
	var max_hp: float = maxf(1.0, float(e.get("max_hp", 1)))
	_hp_bar.size.x = 16.0 * clampf(float(e.get("hp", 0)) / max_hp, 0.0, 1.0)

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
	var diff: Vector2 = tp - position
	var dist: float = diff.length()
	if dist < 30.0:
		_telegraph_timer = 0.45
	elif dist < 130.0:
		var step: Vector2 = diff.normalized() * 8.0
		e["x"] = position.x + step.x
		e["y"] = position.y + step.y


func _execute_attack(e: Dictionary) -> void:
	var mdef: Dictionary = Registry.get_monster(str(e.get("monster_id", "mine_slime")))
	var target: Dictionary = WorldState.get_player(Net.local_player_id)
	var tp: Vector2 = Vector2(float(target.get("x", 0.0)), float(target.get("y", 0.0)))
	if tp.distance_to(position) <= 34.0:
		Net.submit({"type": "player_take_damage", "amount": float(mdef.get("atk", 6))})
