extends Node

## 带种子的确定性随机数服务：所有影响游戏结果的随机必须经由此处。

var world_seed: int = 20261230
var _counters: Dictionary = {}


func seed_world(seed_val: int) -> void:
	world_seed = seed_val
	_counters.clear()


func derive_rng(domain: StringName, salt: String = "") -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var key: String = "%d|%s|%s" % [world_seed, str(domain), salt]
	rng.seed = int(key.hash())
	return rng


func next_rng(domain: StringName, salt: String = "") -> RandomNumberGenerator:
	var counter_key: String = "%s|%s" % [str(domain), salt]
	var step: int = int(_counters.get(counter_key, 0))
	_counters[counter_key] = step + 1
	return derive_rng(domain, "%s#%d" % [salt, step])


func roll(domain: StringName, chance: float, salt: String = "") -> bool:
	if chance <= 0.0:
		return false
	if chance >= 1.0:
		return true
	var rng: RandomNumberGenerator = next_rng(domain, salt)
	return rng.randf() < chance


func randi_range_d(domain: StringName, from_val: int, to_val: int, salt: String = "") -> int:
	if from_val >= to_val:
		return from_val
	var rng: RandomNumberGenerator = next_rng(domain, salt)
	return rng.randi_range(from_val, to_val)


func randf_range_d(domain: StringName, from_val: float, to_val: float, salt: String = "") -> float:
	var rng: RandomNumberGenerator = next_rng(domain, salt)
	return rng.randf_range(from_val, to_val)


func pick_one(domain: StringName, options: Array, salt: String = "") -> Variant:
	if options.is_empty():
		return null
	var idx: int = randi_range_d(domain, 0, options.size() - 1, salt)
	return options[idx]


func pick_weighted(domain: StringName, weights: Dictionary, salt: String = "") -> String:
	var total: float = 0.0
	for k in weights.keys():
		total += maxf(0.0, float(weights[k]))
	if total <= 0.0:
		return ""
	var r: float = next_rng(domain, salt).randf() * total
	var acc: float = 0.0
	var keys: Array = weights.keys()
	keys.sort()
	for k in keys:
		acc += maxf(0.0, float(weights[k]))
		if r <= acc:
			return str(k)
	return str(keys[keys.size() - 1])
