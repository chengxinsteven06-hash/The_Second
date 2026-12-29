extends Node

## 轻量对象池：复用伤害数字、投射物与掉落物节点，避免战斗高峰频繁分配/释放。
class_name PoolManager

var _pools: Dictionary = {} # key -> Array[Node]
var _reuse_count: int = 0
var _create_count: int = 0


func acquire(pool_key: String, factory: Callable) -> Node:
	if not _pools.has(pool_key):
		_pools[pool_key] = []
	var arr: Array = _pools[pool_key] as Array
	if not arr.is_empty():
		var node: Node = arr.pop_back() as Node
		_reuse_count += 1
		if node is CanvasItem:
			(node as CanvasItem).visible = true
		return node
	_create_count += 1
	return factory.call() as Node


func release(pool_key: String, node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is CanvasItem:
		(node as CanvasItem).visible = false
	if not _pools.has(pool_key):
		_pools[pool_key] = []
	(_pools[pool_key] as Array).append(node)


func get_stats() -> Dictionary:
	return {"created": _create_count, "reused": _reuse_count}
