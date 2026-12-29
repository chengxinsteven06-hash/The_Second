extends Node

## 全局核心系统注册入口：按顺序注册所有 pure-core 指令处理器。
class_name GameSystems

static var _registered: bool = false


static func register_all() -> void:
	if _registered:
		return
	_registered = true
	InventorySystem.register()
	FarmSystem.register()
