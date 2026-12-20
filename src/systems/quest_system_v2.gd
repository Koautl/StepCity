class_name StepCityQuestSystem
extends RefCounted

## Deterministic daily and weekly quest engine.
##
## Quest progress is driven by named metrics rather than UI actions. That keeps
## health imports, offline earnings, construction, and future server events on
## one path. Generated quest sets are stable for a player and date, preventing
## rerolls caused by clock changes or a restarted client.

signal quest_added(quest: Dictionary)
signal quest_progressed(quest_id: String, current: int, target: int)
signal quest_completed(quest_id: String)
signal quest_claimed(quest_id: String, rewards: Dictionary)
signal quest_rerolled(previous_id: String, replacement: Dictionary)
signal season_progressed(points: int, tier: int)
signal state_changed()

const SCHEMA_VERSION := 2
const DAILY_SLOT_COUNT := 3
const WEEKLY_SLOT_COUNT := 3
const FREE_DAILY_REROLLS := 1
const MAX_EVENT_IDS := 256

const QUEST_LIBRARY: Dictionary = {
	"daily_steps_easy": {
		"scope": "daily", "title": "Morning Momentum",
		"description": "Record 2,500 steps today.", "metric": "steps_today",
		"target": 2500, "min_level": 1, "weight": 18,
		"rewards": {"coins": 90, "strides": 15, "season_points": 20},
		"tags": ["health", "starter"]
	},
	"daily_steps_medium": {
		"scope": "daily", "title": "Neighborhood Loop",
		"description": "Record 5,000 steps today.", "metric": "steps_today",
		"target": 5000, "min_level": 2, "weight": 14,
		"rewards": {"coins": 150, "strides": 25, "season_points": 30},
		"tags": ["health"]
	},
	"daily_steps_high": {
		"scope": "daily", "title": "Citywide Stroll",
		"description": "Record 8,000 steps today.", "metric": "steps_today",
		"target": 8000, "min_level": 4, "weight": 8,
		"rewards": {"coins": 240, "strides": 40, "season_points": 45},
		"tags": ["health"]
	},
	"daily_collect_coins": {
		"scope": "daily", "title": "Open for Business",
		"description": "Collect 250 Coins from buildings.", "metric": "coins_collected",
		"target": 250, "min_level": 1, "weight": 14,
		"rewards": {"coins": 80, "xp": 20, "season_points": 20},
		"tags": ["economy"]
	},
	"daily_collect_food": {
		"scope": "daily", "title": "Fresh Delivery",
		"description": "Collect 8 Food.", "metric": "food_collected",
		"target": 8, "min_level": 3, "weight": 9,
		"rewards": {"coins": 110, "xp": 25, "season_points": 25},
		"tags": ["production"]
	},
	"daily_start_recipe": {
		"scope": "daily", "title": "Busy Workshop",
		"description": "Start 3 production recipes.", "metric": "recipes_started",
		"target": 3, "min_level": 3, "weight": 11,
		"rewards": {"coins": 120, "wood": 3, "season_points": 25},
		"tags": ["production"]
	},
	"daily_finish_recipe": {
		"scope": "daily", "title": "Made in StepCity",
		"description": "Finish 2 production recipes.", "metric": "recipes_collected",
		"target": 2, "min_level": 3, "weight": 11,
		"rewards": {"coins": 135, "xp": 25, "season_points": 25},
		"tags": ["production"]
	},
	"daily_build": {
		"scope": "daily", "title": "Room to Grow",
		"description": "Place a new building or decoration.", "metric": "buildings_placed",
		"target": 1, "min_level": 1, "weight": 13,
		"rewards": {"coins": 100, "xp": 25, "season_points": 25},
		"tags": ["building"]
	},
	"daily_upgrade": {
		"scope": "daily", "title": "Polished Plans",
		"description": "Complete one building upgrade.", "metric": "upgrades_completed",
		"target": 1, "min_level": 2, "weight": 10,
		"rewards": {"coins": 130, "strides": 15, "season_points": 30},
		"tags": ["building"]
	},
	"daily_visit": {
		"scope": "daily", "title": "Friendly Face",
		"description": "Visit a neighbor's city.", "metric": "friend_visits",
		"target": 1, "min_level": 3, "weight": 10,
		"rewards": {"coins": 90, "happiness": 2, "season_points": 20},
		"tags": ["social"]
	},
	"daily_react": {
		"scope": "daily", "title": "Leave Some Love",
		"description": "Send a positive city reaction.", "metric": "reactions_sent",
		"target": 1, "min_level": 3, "weight": 8,
		"rewards": {"coins": 80, "happiness": 2, "season_points": 20},
		"tags": ["social"]
	},
	"daily_move": {
		"scope": "daily", "title": "Perfect Placement",
		"description": "Move a building to a new tile.", "metric": "buildings_moved",
		"target": 1, "min_level": 2, "weight": 8,
		"rewards": {"coins": 70, "xp": 15, "season_points": 15},
		"tags": ["building"]
	},
	"weekly_steps": {
		"scope": "weekly", "title": "A Week in Motion",
		"description": "Record 35,000 steps this week.", "metric": "steps_week",
		"target": 35000, "min_level": 1, "weight": 18,
		"rewards": {"coins": 750, "strides": 120, "gems": 3, "season_points": 120},
		"tags": ["health"]
	},
	"weekly_active_days": {
		"scope": "weekly", "title": "Keep the Rhythm",
		"description": "Record activity on 5 different days.", "metric": "active_days_week",
		"target": 5, "min_level": 2, "weight": 16,
		"rewards": {"coins": 600, "strides": 90, "season_points": 100},
		"tags": ["health"]
	},
	"weekly_build": {
		"scope": "weekly", "title": "Neighborhood Expansion",
		"description": "Place 5 buildings or decorations.", "metric": "buildings_placed",
		"target": 5, "min_level": 2, "weight": 13,
		"rewards": {"coins": 650, "wood": 10, "stone": 8, "season_points": 100},
		"tags": ["building"]
	},
	"weekly_upgrade": {
		"scope": "weekly", "title": "Better Every Day",
		"description": "Complete 4 building upgrades.", "metric": "upgrades_completed",
		"target": 4, "min_level": 3, "weight": 11,
		"rewards": {"coins": 700, "gems": 2, "season_points": 110},
		"tags": ["building"]
	},
	"weekly_production": {
		"scope": "weekly", "title": "Local Industry",
		"description": "Collect 15 production recipes.", "metric": "recipes_collected",
		"target": 15, "min_level": 3, "weight": 12,
		"rewards": {"coins": 700, "food": 12, "season_points": 110},
		"tags": ["production"]
	},
	"weekly_neighbors": {
		"scope": "weekly", "title": "Good Neighbor",
		"description": "Visit friends on 4 occasions.", "metric": "friend_visits",
		"target": 4, "min_level": 4, "weight": 10,
		"rewards": {"coins": 550, "happiness": 8, "gems": 2, "season_points": 90},
		"tags": ["social"]
	},
	"weekly_income": {
		"scope": "weekly", "title": "Thriving Town",
		"description": "Collect 3,000 Coins from buildings.", "metric": "coins_collected",
		"target": 3000, "min_level": 4, "weight": 11,
		"rewards": {"coins": 800, "gems": 2, "season_points": 110},
		"tags": ["economy"]
	}
}

var active_quests: Dictionary = {}
var completed_history: Dictionary = {}
var metric_totals: Dictionary = {}
var processed_event_ids: Array[String] = []
var current_day_key := ""
var current_week_key := ""
var player_level := 1
var rerolls_remaining := FREE_DAILY_REROLLS
var season_points := 0
var season_tier := 0
var season_tier_size := 100
var season_id := "spring_bloom"

func initialize(level: int, day_key: String = "", week_key: String = "") -> void:
	player_level = maxi(1, level)
	var resolved_day := day_key if not day_key.is_empty() else Time.get_date_string_from_system()
	var resolved_week := week_key if not week_key.is_empty() else _week_key_from_unix(Time.get_unix_time_from_system())
	if resolved_day != current_day_key:
		_start_new_day(resolved_day)
	if resolved_week != current_week_key:
		_start_new_week(resolved_week)
	_fill_open_slots("daily", DAILY_SLOT_COUNT, current_day_key)
	_fill_open_slots("weekly", WEEKLY_SLOT_COUNT, current_week_key)
	state_changed.emit()

func record_metric(metric: String, amount: int = 1, event_id: String = "") -> Dictionary:
	if metric.is_empty() or amount <= 0:
		return {"accepted": false, "reason": "invalid_metric"}
	if not event_id.is_empty() and event_id in processed_event_ids:
		return {"accepted": false, "reason": "duplicate_event"}
	if not event_id.is_empty():
		processed_event_ids.append(event_id)
		while processed_event_ids.size() > MAX_EVENT_IDS:
			processed_event_ids.pop_front()
	metric_totals[metric] = int(metric_totals.get(metric, 0)) + amount
	var changed_quests: Array[String] = []
	for quest_id: String in active_quests:
		var quest: Dictionary = active_quests[quest_id]
		if String(quest.get("metric", "")) != metric or bool(quest.get("claimed", false)):
			continue
		var previous := int(quest.get("progress", 0))
		var target := int(quest.get("target", 1))
		var next := mini(target, previous + amount)
		if next == previous:
			continue
		quest["progress"] = next
		quest["completed"] = next >= target
		active_quests[quest_id] = quest
		changed_quests.append(quest_id)
		quest_progressed.emit(quest_id, next, target)
		if next >= target and previous < target:
			quest_completed.emit(quest_id)
	state_changed.emit()
	return {"accepted": true, "metric": metric, "amount": amount, "quests": changed_quests}

func set_metric(metric: String, absolute_value: int, event_id: String = "") -> Dictionary:
	var previous := int(metric_totals.get(metric, 0))
	var delta := maxi(0, absolute_value - previous)
	if delta == 0:
		return {"accepted": false, "reason": "no_increase"}
	return record_metric(metric, delta, event_id)

func claim(quest_id: String, wallet: StepCityWallet = null, progression: StepCityProgression = null) -> Dictionary:
	if not active_quests.has(quest_id):
		return {"ok": false, "reason": "unknown_quest"}
	var quest: Dictionary = active_quests[quest_id]
	if bool(quest.get("claimed", false)):
		return {"ok": false, "reason": "already_claimed"}
	if not bool(quest.get("completed", false)):
		return {"ok": false, "reason": "not_complete"}
	var rewards: Dictionary = quest.get("rewards", {}).duplicate(true)
	var wallet_rewards := rewards.duplicate(true)
	var xp := int(wallet_rewards.get("xp", 0))
	var earned_season_points := int(wallet_rewards.get("season_points", 0))
	wallet_rewards.erase("xp")
	wallet_rewards.erase("season_points")
	if wallet != null and not wallet_rewards.is_empty():
		var grant := wallet.grant(wallet_rewards, "quest_reward", "quest:%s" % quest_id)
		if not bool(grant.get("ok", false)):
			return {"ok": false, "reason": "wallet_rejected", "details": grant}
	if progression != null and xp > 0:
		progression.add_xp(xp, "quest:%s" % quest_id)
	if earned_season_points > 0:
		_add_season_points(earned_season_points)
	quest["claimed"] = true
	quest["claimed_at"] = int(Time.get_unix_time_from_system())
	active_quests[quest_id] = quest
	completed_history[quest_id] = int(completed_history.get(quest_id, 0)) + 1
	quest_claimed.emit(quest_id, rewards)
	state_changed.emit()
	return {"ok": true, "quest_id": quest_id, "rewards": rewards}

func reroll(quest_id: String) -> Dictionary:
	if not active_quests.has(quest_id):
		return {"ok": false, "reason": "unknown_quest"}
	var existing: Dictionary = active_quests[quest_id]
	if String(existing.get("scope", "")) != "daily":
		return {"ok": false, "reason": "daily_only"}
	if bool(existing.get("completed", false)) or bool(existing.get("claimed", false)):
		return {"ok": false, "reason": "quest_locked"}
	if rerolls_remaining <= 0:
		return {"ok": false, "reason": "no_rerolls"}
	var excluded: Array[String] = []
	for active_id: String in active_quests:
		excluded.append(String(active_quests[active_id].get("template_id", active_id)))
	var candidates := _eligible_templates("daily", excluded)
	if candidates.is_empty():
		return {"ok": false, "reason": "no_replacement"}
	rerolls_remaining -= 1
	active_quests.erase(quest_id)
	var seed_text := "%s:%s:%d" % [current_day_key, quest_id, rerolls_remaining]
	var template_id := _weighted_pick(candidates, _stable_seed(seed_text))
	var replacement := _make_quest(template_id, "daily", active_quests.size())
	active_quests[String(replacement["id"])] = replacement
	quest_rerolled.emit(quest_id, replacement.duplicate(true))
	state_changed.emit()
	return {"ok": true, "previous_id": quest_id, "quest": replacement.duplicate(true)}

func get_active(scope: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for quest_id: String in active_quests:
		var quest: Dictionary = active_quests[quest_id]
		if scope.is_empty() or String(quest.get("scope", "")) == scope:
			result.append(quest.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if String(a.get("scope", "")) != String(b.get("scope", "")):
			return String(a.get("scope", "")) < String(b.get("scope", ""))
		return int(a.get("slot", 0)) < int(b.get("slot", 0))
	)
	return result

func get_claimable_count() -> int:
	var count := 0
	for quest: Dictionary in active_quests.values():
		if bool(quest.get("completed", false)) and not bool(quest.get("claimed", false)):
			count += 1
	return count

func get_completion_ratio(scope: String) -> float:
	var total := 0
	var completed := 0
	for quest: Dictionary in active_quests.values():
		if String(quest.get("scope", "")) != scope:
			continue
		total += 1
		if bool(quest.get("completed", false)):
			completed += 1
	return 0.0 if total == 0 else float(completed) / float(total)

func set_player_level(value: int) -> void:
	player_level = maxi(1, value)

func _start_new_day(day_key: String) -> void:
	current_day_key = day_key
	rerolls_remaining = FREE_DAILY_REROLLS
	for quest_id: String in active_quests.keys():
		if String(active_quests[quest_id].get("scope", "")) == "daily":
			active_quests.erase(quest_id)
	for metric: String in ["steps_today"]:
		metric_totals[metric] = 0

func _start_new_week(week_key: String) -> void:
	current_week_key = week_key
	for quest_id: String in active_quests.keys():
		if String(active_quests[quest_id].get("scope", "")) == "weekly":
			active_quests.erase(quest_id)
	for metric: String in ["steps_week", "active_days_week"]:
		metric_totals[metric] = 0

func _fill_open_slots(scope: String, desired_count: int, seed_key: String) -> void:
	var current: Array[Dictionary] = get_active(scope)
	var excluded: Array[String] = []
	for quest: Dictionary in current:
		excluded.append(String(quest.get("template_id", "")))
	while current.size() < desired_count:
		var candidates := _eligible_templates(scope, excluded)
		if candidates.is_empty():
			break
		var template_id := _weighted_pick(candidates, _stable_seed("%s:%s:%d" % [seed_key, scope, current.size()]))
		var quest := _make_quest(template_id, scope, current.size())
		active_quests[String(quest["id"])] = quest
		current.append(quest)
		excluded.append(template_id)
		quest_added.emit(quest.duplicate(true))

func _eligible_templates(scope: String, excluded: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for template_id: String in QUEST_LIBRARY:
		var data: Dictionary = QUEST_LIBRARY[template_id]
		if String(data.get("scope", "")) != scope:
			continue
		if int(data.get("min_level", 1)) > player_level:
			continue
		if template_id in excluded:
			continue
		result.append(template_id)
	result.sort()
	return result

func _weighted_pick(candidates: Array[String], seed_value: int) -> String:
	if candidates.is_empty():
		return ""
	var total_weight := 0
	for template_id: String in candidates:
		total_weight += maxi(1, int(QUEST_LIBRARY[template_id].get("weight", 1)))
	var cursor := posmod(seed_value, total_weight)
	for template_id: String in candidates:
		cursor -= maxi(1, int(QUEST_LIBRARY[template_id].get("weight", 1)))
		if cursor < 0:
			return template_id
	return candidates.back()

func _make_quest(template_id: String, scope: String, slot: int) -> Dictionary:
	var template: Dictionary = QUEST_LIBRARY[template_id]
	var period := current_day_key if scope == "daily" else current_week_key
	return {
		"id": "%s:%s:%d" % [period, scope, slot],
		"template_id": template_id,
		"scope": scope,
		"slot": slot,
		"title": String(template.get("title", template_id)),
		"description": String(template.get("description", "")),
		"metric": String(template.get("metric", "")),
		"target": int(template.get("target", 1)),
		"progress": 0,
		"completed": false,
		"claimed": false,
		"rewards": template.get("rewards", {}).duplicate(true),
		"tags": template.get("tags", []).duplicate(),
		"period": period
	}

func _add_season_points(amount: int) -> void:
	if amount <= 0:
		return
	season_points += amount
	season_tier = season_points / maxi(1, season_tier_size)
	season_progressed.emit(season_points, season_tier)

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"active_quests": active_quests.duplicate(true),
		"completed_history": completed_history.duplicate(true),
		"metric_totals": metric_totals.duplicate(true),
		"processed_event_ids": processed_event_ids.duplicate(),
		"current_day_key": current_day_key,
		"current_week_key": current_week_key,
		"player_level": player_level,
		"rerolls_remaining": rerolls_remaining,
		"season_points": season_points,
		"season_tier": season_tier,
		"season_tier_size": season_tier_size,
		"season_id": season_id
	}

func restore(data: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	if int(data.get("schema_version", 1)) > SCHEMA_VERSION:
		errors.append("unsupported_schema")
	active_quests = _dictionary_or_empty(data.get("active_quests", {}))
	completed_history = _dictionary_or_empty(data.get("completed_history", {}))
	metric_totals = _dictionary_or_empty(data.get("metric_totals", {}))
	processed_event_ids.clear()
	var stored_events: Variant = data.get("processed_event_ids", [])
	if stored_events is Array:
		for event: Variant in stored_events:
			processed_event_ids.append(String(event))
	current_day_key = String(data.get("current_day_key", ""))
	current_week_key = String(data.get("current_week_key", ""))
	player_level = maxi(1, int(data.get("player_level", 1)))
	rerolls_remaining = clampi(int(data.get("rerolls_remaining", FREE_DAILY_REROLLS)), 0, FREE_DAILY_REROLLS)
	season_points = maxi(0, int(data.get("season_points", 0)))
	season_tier_size = maxi(1, int(data.get("season_tier_size", 100)))
	season_tier = season_points / season_tier_size
	season_id = String(data.get("season_id", "spring_bloom"))
	state_changed.emit()
	return {"ok": errors.is_empty(), "errors": errors}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	var period_slots: Dictionary = {}
	for quest_id: String in active_quests:
		var quest: Dictionary = active_quests[quest_id]
		var template_id := String(quest.get("template_id", ""))
		if not QUEST_LIBRARY.has(template_id):
			errors.append("%s has unknown template" % quest_id)
		continue
		var target := int(quest.get("target", 0))
		var progress := int(quest.get("progress", 0))
		if target <= 0:
			errors.append("%s has invalid target" % quest_id)
		if progress < 0 or progress > target:
			errors.append("%s has invalid progress" % quest_id)
		if bool(quest.get("claimed", false)) and not bool(quest.get("completed", false)):
			errors.append("%s claimed before completion" % quest_id)
		var slot_key := "%s:%d" % [String(quest.get("scope", "")), int(quest.get("slot", -1))]
		if period_slots.has(slot_key):
			errors.append("duplicate quest slot %s" % slot_key)
		period_slots[slot_key] = true
	return errors

func _stable_seed(text: String) -> int:
	var hash_value := 2166136261
	for index: int in text.length():
		hash_value = hash_value ^ text.unicode_at(index)
		hash_value = int((hash_value * 16777619) & 0x7fffffff)
	return hash_value

func _week_key_from_unix(unix_time: float) -> String:
	var date := Time.get_date_dict_from_unix_time(int(unix_time))
	var year := int(date.get("year", 1970))
	var start_of_year := int(Time.get_unix_time_from_datetime_dict({
		"year": year, "month": 1, "day": 1,
		"hour": 0, "minute": 0, "second": 0
	}))
	var day_of_year := int(floor((unix_time - float(start_of_year)) / 86400.0)) + 1
	var week_number := int(floor(float(day_of_year - 1) / 7.0)) + 1
	return "%04d-W%02d" % [year, week_number]

func _dictionary_or_empty(value: Variant) -> Dictionary:
	return value.duplicate(true) if value is Dictionary else {}
