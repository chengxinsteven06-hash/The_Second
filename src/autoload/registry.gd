extends Node

## 数据注册中心：启动时加载 res://data/*.json，统一对外提供只读查询。

var items: Dictionary = {}
var crops: Dictionary = {}
var classes: Dictionary = {}
var skills: Dictionary = {}
var monsters: Dictionary = {}
var affixes: Dictionary = {}
var loot_tables: Dictionary = {}
var dungeon_rooms: Dictionary = {}
var npcs: Dictionary = {}
var dialogues: Dictionary = {}
var quests: Dictionary = {}
var relics: Dictionary = {}
var recipes: Dictionary = {}
var buildings: Dictionary = {}
var festivals: Dictionary = {}
var endings: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	items = _load_json_dict("res://data/items.json")
	crops = _load_json_dict("res://data/crops.json")
	classes = _load_json_dict("res://data/classes.json")
	skills = _load_json_dict("res://data/skills.json")
	monsters = _load_json_dict("res://data/monsters.json")
	affixes = _load_json_dict("res://data/affixes.json")
	loot_tables = _load_json_dict("res://data/loot_tables.json")
	dungeon_rooms = _load_json_dict("res://data/dungeon_rooms.json")
	npcs = _load_json_dict("res://data/npcs.json")
	dialogues = _load_json_dict("res://data/dialogues.json")
	quests = _load_json_dict("res://data/quests.json")
	relics = _load_json_dict("res://data/relics.json")
	recipes = _load_json_dict("res://data/recipes.json")
	buildings = _load_json_dict("res://data/buildings.json")
	festivals = _load_json_dict("res://data/festivals.json")
	endings = _load_json_dict("res://data/endings.json")


func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed as Dictionary
	push_warning("Registry failed to parse JSON dictionary: " + path)
	return {}


func get_item(item_id: String) -> Dictionary:
	if items.has(item_id):
		return items[item_id] as Dictionary
	return {}


func get_crop(crop_id: String) -> Dictionary:
	if crops.has(crop_id):
		return crops[crop_id] as Dictionary
	return {}


func get_class_def(class_id: String) -> Dictionary:
	if classes.has(class_id):
		return classes[class_id] as Dictionary
	return {}


func get_base_classes() -> Array[String]:
	var out: Array[String] = []
	for cid in classes.keys():
		var def: Dictionary = classes[cid] as Dictionary
		if str(def.get("tier", "")) == "base":
			out.append(str(cid))
	out.sort()
	return out


func hidden_classes_for(base_class_id: String, event_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cid in classes.keys():
		var def: Dictionary = classes[cid] as Dictionary
		if str(def.get("tier", "")) != "hidden":
			continue
		var required_base: String = str(def.get("base_class", "any"))
		if required_base != "any" and required_base != base_class_id:
			continue
		var trigger: Dictionary = def.get("trigger", {}) as Dictionary
		if str(trigger.get("event", "")) == event_name:
			var copy_def: Dictionary = def.duplicate(true)
			copy_def["id"] = str(cid)
			out.append(copy_def)
	return out


func get_skill(skill_id: String) -> Dictionary:
	if skills.has(skill_id):
		return skills[skill_id] as Dictionary
	return {}


func get_monster(monster_id: String) -> Dictionary:
	if monsters.has(monster_id):
		return monsters[monster_id] as Dictionary
	return {}


func get_npc(npc_id: String) -> Dictionary:
	if npcs.has(npc_id):
		return npcs[npc_id] as Dictionary
	return {}


func get_quest(quest_id: String) -> Dictionary:
	if quests.has(quest_id):
		return quests[quest_id] as Dictionary
	return {}


func get_relic(relic_id: String) -> Dictionary:
	if relics.has(relic_id):
		return relics[relic_id] as Dictionary
	return {}


func get_recipe(recipe_id: String) -> Dictionary:
	if recipes.has(recipe_id):
		return recipes[recipe_id] as Dictionary
	return {}


func get_building(building_id: String) -> Dictionary:
	if buildings.has(building_id):
		return buildings[building_id] as Dictionary
	return {}
