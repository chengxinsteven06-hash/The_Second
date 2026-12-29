extends Node

## 全局核心系统注册入口：按顺序注册所有 pure-core 指令处理器（使用 const preload 避免类缓存依赖）。
class_name GameSystems

const _InventorySystem = preload("res://src/core/inventory_system.gd")
const _FarmSystem = preload("res://src/core/farm_system.gd")
const _NpcSystem = preload("res://src/core/npc_system.gd")
const _QuestSystem = preload("res://src/core/quest_system.gd")
const _StatsSystem = preload("res://src/core/stats_system.gd")
const _CombatSystem = preload("res://src/core/combat_system.gd")
const _HiddenClassSystem = preload("res://src/core/hidden_class_system.gd")
const _ClassSystem = preload("res://src/core/class_system.gd")
const _ForgeSystem = preload("res://src/core/forge_system.gd")
const _RelicSystem = preload("res://src/core/relic_system.gd")
const _BuildingSystem = preload("res://src/core/building_system.gd")
const _LifeSkillsSystem = preload("res://src/core/life_skills_system.gd")
const _SanitySystem = preload("res://src/core/sanity_system.gd")
const _BloodMoonSystem = preload("res://src/core/blood_moon_system.gd")
const _EndingSystem = preload("res://src/core/ending_system.gd")

static var _registered: bool = false


static func register_all() -> void:
	if _registered:
		return
	_registered = true
	_InventorySystem.register()
	_FarmSystem.register()
	_NpcSystem.register()
	_QuestSystem.register()
	_StatsSystem.register()
	_CombatSystem.register()
	_HiddenClassSystem.register()
	_ClassSystem.register()
	_ForgeSystem.register()
	_RelicSystem.register()
	_BuildingSystem.register()
	_LifeSkillsSystem.register()
	_SanitySystem.register()
	_BloodMoonSystem.register()
	_EndingSystem.register()
