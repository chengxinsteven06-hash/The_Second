extends Node

## 全局信号总线：解耦逻辑层（WorldState / core）与表现层（节点 / UI / 音效）。

# 时间与日历
signal time_changed(year: int, season: String, day: int, minute_of_day: int)
signal day_advanced(year: int, season: String, day: int, weather: String)
signal weather_changed(weather: String)
signal soft_landing_changed(active: bool)

# 世界与区域
signal world_reset()
signal zone_changed(player_id: int, zone_id: String, floor_num: int)
signal entity_spawned(entity_id: int, entity_data: Dictionary)
signal entity_updated(entity_id: int, entity_data: Dictionary)
signal entity_removed(entity_id: int)
signal player_updated(player_id: int, player_data: Dictionary)
signal player_passed_out(player_id: int, reason: String, gold_lost: int)
signal sleep_state_changed(player_id: int, sleeping: bool)

# 农场、背包与经济
signal inventory_changed(player_id: int)
signal hotbar_selection_changed(player_id: int, slot_index: int)
signal farm_tile_changed(pos_key: String, tile_data: Dictionary)
signal crop_harvested(player_id: int, item_id: String, quantity: int, quality: int)
signal shipping_settled(total_gold: int)
signal building_changed(building_id: int, building_data: Dictionary)
signal machine_changed(pos_key: String, machine_data: Dictionary)

# 战斗与掉落
signal combat_hit(attacker_id: int, target_id: int, damage: int, is_crit: bool, pos: Vector2)
signal monster_killed(player_id: int, monster_id: String, is_elite: bool, is_boss: bool, pos: Vector2)
signal loot_dropped(item_data: Dictionary, pos: Vector2)
signal player_died(player_id: int, zone_id: String, floor_num: int, gold_lost: int)
signal projectile_requested(data: Dictionary)

# 职业与隐藏职业
signal class_changed(player_id: int, new_class_id: String)
signal talent_changed(player_id: int)
signal skill_cast(player_id: int, skill_id: String, dir: Vector2)
signal hidden_class_omen(player_id: int, hidden_class_id: String, omen_text: String)
signal hidden_class_unlocked(player_id: int, hidden_class_id: String)

# 理智、遗物、任务、对话与剧情
signal sanity_changed(player_id: int, sanity: float, tier: String)
signal relic_changed(player_id: int)
signal life_skill_changed(player_id: int, skill_id: String, level: int)
signal npc_bond_changed(player_id: int, npc_id: String, bond_points: int, hearts: int)
signal dialogue_requested(npc_id: String, node_id: String)
signal shop_requested(npc_id: String)
signal quest_updated(player_id: int, quest_id: String, status: String)
signal seal_unlocked(seal_id: String)
signal blood_moon_started(wave_count: int)
signal blood_moon_ended(intact_ratio: float, reward_tier: String)
signal ending_triggered(ending_id: String)

# 联机与 UI 提示
signal toast_requested(message: String, category: String)
signal net_status_changed(status: String, peer_id: int)
signal net_player_joined(player_id: int, display_name: String)
signal net_player_left(player_id: int)
signal settings_changed()
