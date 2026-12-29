extends Node

## 理智（SAN）系统：4 档状态 + 前三天软着陆强制免疫 + 低理智高风险高回报。
class_name SanitySystem


static func register() -> void:
	WorldState.register_command_handler("apply_sanity", _cmd_apply_sanity)


static func get_tier(sanity: float) -> String:
	if sanity >= 70.0:
		return "lucid"
	if sanity >= 30.0:
		return "uneasy"
	if sanity >= 10.0:
		return "mad"
	return "breakdown"


static func apply_delta(player_id: int, delta: float, source: String = "") -> Dictionary:
	var p: Dictionary = WorldState.get_player(player_id)
	if delta < 0.0:
		# 前三天软着陆：除非提前触碰封印石，否则完全免疫理智下降
		if GameClock.is_soft_landing():
			return {"ok": true, "blocked": "soft_landing", "sanity": float(p.get("sanity", 100.0)), "tier": get_tier(float(p.get("sanity", 100.0)))}
		# 旧日守望者完全免疫理智伤害
		if str(p.get("class_id", "")) == "old_watcher":
			return {"ok": true, "blocked": "old_watcher_immune", "sanity": float(p.get("sanity", 100.0)), "tier": get_tier(float(p.get("sanity", 100.0)))}
		var resist: float = clampf(float((p.get("stats", {}) as Dictionary).get("sanity_resist", 0.0)), 0.0, 0.8)
		delta *= (1.0 - resist)
		if source == "night" and (p.get("relics", []) as Array).has("watcher_lantern"):
			delta *= 0.7

	var max_san: float = float(p.get("max_sanity", 100.0))
	var next_san: float = clampf(float(p.get("sanity", 100.0)) + delta, 0.0, max_san)
	p["sanity"] = next_san
	var tier: String = get_tier(next_san)
	if tier == "breakdown" and delta < 0.0 and not bool(p.get("godmode", false)):
		p["hp"] = maxi(0, int(p.get("hp", 100)) - 5)
		if int(p["hp"]) <= 0 or next_san <= 0.0:
			WorldState.apply_command({"type": "pass_out", "player_id": player_id, "reason": "sanity_collapse"})
	EventBus.sanity_changed.emit(player_id, next_san, tier)
	EventBus.player_updated.emit(player_id, p)
	return {"ok": true, "sanity": next_san, "tier": tier}


static func _cmd_apply_sanity(player_id: int, cmd: Dictionary) -> Dictionary:
	return apply_delta(player_id, float(cmd.get("delta", 0.0)), str(cmd.get("source", "")))
