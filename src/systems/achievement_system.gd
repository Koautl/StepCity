class_name StepCityAchievementSystem
extends RefCounted

## Permanent, tiered accomplishments. Unlike quests, achievement progress never
## resets. A single metric can unlock several tiers in one operation and rewards
## remain explicitly claimable so a failed wallet write cannot lose them.

signal achievement_progressed(achievement_id: String, tier: int, progress: int, target: int)
signal achievement_unlocked(achievement_id: String, tier: int)
signal achievement_claimed(achievement_id: String, tier: int, rewards: Dictionary)
signal showcase_changed(showcase: Array[String])
signal state_changed()

const SCHEMA_VERSION := 1
const SHOWCASE_LIMIT := 3

const DEFINITIONS: Dictionary = {
	"trailblazer": {
		"title": "Trailblazer", "description": "Record lifetime steps.",
		"metric": "lifetime_steps", "icon": "footprint", "hidden": false,
		"tiers": [
			{"target": 10000, "rewards": {"coins": 250, "gems": 1}},
			{"target": 50000, "rewards": {"coins": 750, "gems": 2}},
			{"target": 100000, "rewards": {"coins": 1400, "gems": 4}},
			{"target": 500000, "rewards": {"coins": 4000, "gems": 10}},
			{"target": 1000000, "rewards": {"coins": 8000, "gems": 20}}
		]
	},
	"city_planner": {
		"title": "City Planner", "description": "Place permanent buildings.",
		"metric": "buildings_placed_total", "icon": "blueprint", "hidden": false,
		"tiers": [
			{"target": 5, "rewards": {"coins": 200, "wood": 4}},
			{"target": 15, "rewards": {"coins": 600, "stone": 6}},
			{"target": 35, "rewards": {"coins": 1200, "gems": 3}},
			{"target": 75, "rewards": {"coins": 3000, "gems": 7}}
		]
	},
	"architect": {
		"title": "Rising Skyline", "description": "Complete building upgrades.",
		"metric": "upgrades_completed_total", "icon": "hammer", "hidden": false,
		"tiers": [
			{"target": 3, "rewards": {"coins": 250}},
			{"target": 15, "rewards": {"coins": 800, "gems": 2}},
			{"target": 40, "rewards": {"coins": 1800, "gems": 4}},
			{"target": 100, "rewards": {"coins": 5000, "gems": 10}}
		]
	},
	"producer": {
		"title": "Local Maker", "description": "Collect crafted goods.",
		"metric": "recipes_collected_total", "icon": "crate", "hidden": false,
		"tiers": [
			{"target": 10, "rewards": {"coins": 200, "food": 4}},
			{"target": 50, "rewards": {"coins": 700, "wood": 8}},
			{"target": 200, "rewards": {"coins": 2000, "gems": 5}},
			{"target": 1000, "rewards": {"coins": 7500, "gems": 16}}
		]
	},
	"neighborly": {
		"title": "Neighborly", "description": "Visit friends' cities.",
		"metric": "friend_visits_total", "icon": "friends", "hidden": false,
		"tiers": [
			{"target": 3, "rewards": {"coins": 150, "happiness": 3}},
			{"target": 20, "rewards": {"coins": 600, "happiness": 8}},
			{"target": 100, "rewards": {"coins": 2000, "gems": 4}},
			{"target": 500, "rewards": {"coins": 6500, "gems": 12}}
		]
	},
	"encourager": {
		"title": "Encourager", "description": "Send positive reactions.",
		"metric": "reactions_sent_total", "icon": "heart", "hidden": false,
		"tiers": [
			{"target": 5, "rewards": {"coins": 150}},
			{"target": 30, "rewards": {"coins": 500, "gems": 1}},
			{"target": 150, "rewards": {"coins": 1500, "gems": 4}}
		]
	},
	"streak_keeper": {
		"title": "Steady Strides", "description": "Reach an activity streak.",
		"metric": "best_active_streak", "icon": "flame", "hidden": false,
		"absolute": true,
		"tiers": [
			{"target": 3, "rewards": {"coins": 200, "strides": 25}},
			{"target": 7, "rewards": {"coins": 500, "strides": 60}},
			{"target": 30, "rewards": {"coins": 2500, "gems": 5}},
			{"target": 100, "rewards": {"coins": 8000, "gems": 15}}
		]
	},
	"prosperous": {
		"title": "Prosperous", "description": "Collect lifetime Coins.",
		"metric": "coins_collected_total", "icon": "coin", "hidden": false,
		"tiers": [
			{"target": 1000, "rewards": {"coins": 200}},
			{"target": 10000, "rewards": {"coins": 800, "gems": 2}},
			{"target": 100000, "rewards": {"coins": 4000, "gems": 8}},
			{"target": 1000000, "rewards": {"coins": 20000, "gems": 25}}
		]
	},
	"decorator": {
		"title": "Personal Touch", "description": "Place decorations and nature items.",
		"metric": "decorations_placed_total", "icon": "flower", "hidden": false,
		"tiers": [
			{"target": 5, "rewards": {"coins": 180}},
			{"target": 20, "rewards": {"coins": 650, "gems": 2}},
			{"target": 60, "rewards": {"coins": 1800, "gems": 5}}
		]
	},
	"district_master": {
		"title": "District Master", "description": "Unlock every launch district.",
		"metric": "districts_unlocked", "icon": "map", "hidden": true,
		"absolute": true,
		"tiers": [
			{"target": 3, "rewards": {"coins": 2500, "gems": 8}}
		]
	},
	"city_star": {
		"title": "Five-Star City", "description": "Reach a five-star city rating.",
		"metric": "city_rating_tenths", "icon": "star", "hidden": true,
		"absolute": true,
		"tiers": [
			{"target": 30, "rewards": {"coins": 500, "gems": 2}},
			{"target": 40, "rewards": {"coins": 1500, "gems": 4}},
			{"target": 50, "rewards": {"coins": 5000, "gems": 12}}
		]
	},
	"early_adopter": {
		"title": "Founding Walker", "description": "Help establish StepCity.",
		"metric": "founder_flag", "icon": "crown", "hidden": true,
		"absolute": true,
		"tiers": [
			{"target": 1, "rewards": {"coins": 500, "gems": 5}}
		]
	}
}

var metric_values: Dictionary = {}
var achievement_states: Dictionary = {}
var processed_event_ids: Array[String] = []
var showcase: Array[String] = []
var discovered_hidden: Dictionary = {}

func initialize() -> void:
	for achievement_id: String in DEFINITIONS:
		_ensure_state(achievement_id)
	state_changed.emit()

func add_progress(metric: String, amount: int = 1, event_id: String = "") -> Dictionary:
	if metric.is_empty() or amount <= 0:
		return {"accepted": false, "reason": "invalid_progress"}
	if not event_id.is_empty() and event_id in processed_event_ids:
		return {"accepted": false, "reason": "duplicate_event"}
	_remember_event(event_id)
	metric_values[metric] = int(metric_values.get(metric, 0)) + amount
	var changed := _evaluate_metric(metric)
	state_changed.emit()
	return {"accepted": true, "metric": metric, "value": metric_values[metric], "changed": changed}

func set_absolute(metric: String, value: int, event_id: String = "") -> Dictionary:
	if metric.is_empty() or value < 0:
		return {"accepted": false, "reason": "invalid_value"}
	if not event_id.is_empty() and event_id in processed_event_ids:
		return {"accepted": false, "reason": "duplicate_event"}
	_remember_event(event_id)
	var previous := int(metric_values.get(metric, 0))
	if value <= previous:
		return {"accepted": false, "reason": "not_an_increase", "value": previous}
	metric_values[metric] = value
	var changed := _evaluate_metric(metric)
	state_changed.emit()
	return {"accepted": true, "metric": metric, "value": value, "changed": changed}

func claim(achievement_id: String, tier_index: int, wallet: StepCityWallet = null) -> Dictionary:
	if not DEFINITIONS.has(achievement_id):
		return {"ok": false, "reason": "unknown_achievement"}
	var definition: Dictionary = DEFINITIONS[achievement_id]
	var tiers: Array = definition.get("tiers", [])
	if tier_index < 0 or tier_index >= tiers.size():
		return {"ok": false, "reason": "invalid_tier"}
	var state := _ensure_state(achievement_id)
	var unlocked_tier := int(state.get("unlocked_tier", -1))
	if tier_index > unlocked_tier:
		return {"ok": false, "reason": "tier_locked"}
	var claimed: Array = state.get("claimed_tiers", [])
	if tier_index in claimed:
		return {"ok": false, "reason": "already_claimed"}
	var tier: Dictionary = tiers[tier_index]
	var rewards: Dictionary = tier.get("rewards", {}).duplicate(true)
	if wallet != null and not rewards.is_empty():
		var grant := wallet.grant(rewards, "achievement_reward", "achievement:%s:%d" % [achievement_id, tier_index])
		if not bool(grant.get("ok", false)):
			return {"ok": false, "reason": "wallet_rejected", "details": grant}
	claimed.append(tier_index)
	claimed.sort()
	state["claimed_tiers"] = claimed
	state["last_claimed_at"] = int(Time.get_unix_time_from_system())
	achievement_states[achievement_id] = state
	achievement_claimed.emit(achievement_id, tier_index, rewards)
	state_changed.emit()
	return {"ok": true, "achievement_id": achievement_id, "tier": tier_index, "rewards": rewards}

func set_showcase(achievement_ids: Array[String]) -> Dictionary:
	if achievement_ids.size() > SHOWCASE_LIMIT:
		return {"ok": false, "reason": "too_many_items"}
	var unique: Array[String] = []
	for achievement_id: String in achievement_ids:
		if achievement_id in unique:
			continue
		if not DEFINITIONS.has(achievement_id):
			return {"ok": false, "reason": "unknown_achievement", "id": achievement_id}
		var state := _ensure_state(achievement_id)
		if int(state.get("unlocked_tier", -1)) < 0:
			return {"ok": false, "reason": "achievement_locked", "id": achievement_id}
		unique.append(achievement_id)
	showcase = unique
	showcase_changed.emit(showcase.duplicate())
	state_changed.emit()
	return {"ok": true, "showcase": showcase.duplicate()}

func get_all(include_hidden_locked: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for achievement_id: String in DEFINITIONS:
		var definition: Dictionary = DEFINITIONS[achievement_id]
		var hidden := bool(definition.get("hidden", false))
		if hidden and not include_hidden_locked and not discovered_hidden.has(achievement_id):
			continue
		result.append(get_view(achievement_id))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_claimable := int(a.get("claimable_count", 0))
		var b_claimable := int(b.get("claimable_count", 0))
		if a_claimable != b_claimable:
			return a_claimable > b_claimable
		var a_complete := bool(a.get("fully_completed", false))
		var b_complete := bool(b.get("fully_completed", false))
		if a_complete != b_complete:
			return not a_complete
		return String(a.get("title", "")) < String(b.get("title", ""))
	)
	return result

func get_view(achievement_id: String) -> Dictionary:
	if not DEFINITIONS.has(achievement_id):
		return {}
	var definition: Dictionary = DEFINITIONS[achievement_id]
	var state := _ensure_state(achievement_id)
	var tiers: Array = definition.get("tiers", [])
	var metric := String(definition.get("metric", ""))
	var progress := int(metric_values.get(metric, 0))
	var unlocked_tier := int(state.get("unlocked_tier", -1))
	var next_tier := unlocked_tier + 1
	var next_target := int(tiers[next_tier].get("target", 0)) if next_tier < tiers.size() else int(tiers.back().get("target", 0))
	var claimed: Array = state.get("claimed_tiers", [])
	var claimable := 0
	for tier_index: int in range(unlocked_tier + 1):
		if tier_index not in claimed:
			claimable += 1
	return {
		"id": achievement_id,
		"title": String(definition.get("title", achievement_id)),
		"description": String(definition.get("description", "")),
		"icon": String(definition.get("icon", "star")),
		"hidden": bool(definition.get("hidden", false)),
		"discovered": not bool(definition.get("hidden", false)) or discovered_hidden.has(achievement_id),
		"progress": progress,
		"next_target": next_target,
		"unlocked_tier": unlocked_tier,
		"tier_count": tiers.size(),
		"claimable_count": claimable,
		"fully_completed": unlocked_tier >= tiers.size() - 1,
		"showcased": achievement_id in showcase,
		"claimed_tiers": claimed.duplicate(),
		"tiers": tiers.duplicate(true)
	}

func get_claimable_count() -> int:
	var total := 0
	for achievement_id: String in DEFINITIONS:
		total += int(get_view(achievement_id).get("claimable_count", 0))
	return total

func get_completion_summary() -> Dictionary:
	var unlocked_tiers := 0
	var total_tiers := 0
	var fully_completed := 0
	for achievement_id: String in DEFINITIONS:
		var tiers: Array = DEFINITIONS[achievement_id].get("tiers", [])
		var state := _ensure_state(achievement_id)
		var unlocked := int(state.get("unlocked_tier", -1))
		total_tiers += tiers.size()
		unlocked_tiers += unlocked + 1
		if unlocked >= tiers.size() - 1:
			fully_completed += 1
	return {
		"unlocked_tiers": unlocked_tiers,
		"total_tiers": total_tiers,
		"fully_completed": fully_completed,
		"total_achievements": DEFINITIONS.size(),
		"ratio": 0.0 if total_tiers == 0 else float(unlocked_tiers) / float(total_tiers)
	}

func _evaluate_metric(metric: String) -> Array[Dictionary]:
	var changed: Array[Dictionary] = []
	var progress := int(metric_values.get(metric, 0))
	for achievement_id: String in DEFINITIONS:
		var definition: Dictionary = DEFINITIONS[achievement_id]
		if String(definition.get("metric", "")) != metric:
			continue
		var state := _ensure_state(achievement_id)
		var previous_tier := int(state.get("unlocked_tier", -1))
		var unlocked_tier := previous_tier
		var tiers: Array = definition.get("tiers", [])
		for tier_index: int in tiers.size():
			if progress >= int(tiers[tier_index].get("target", 1)):
				unlocked_tier = tier_index
		if unlocked_tier >= 0 and bool(definition.get("hidden", false)):
			discovered_hidden[achievement_id] = true
		state["progress"] = progress
		state["unlocked_tier"] = unlocked_tier
		state["updated_at"] = int(Time.get_unix_time_from_system())
		achievement_states[achievement_id] = state
		var next_index := mini(unlocked_tier + 1, tiers.size() - 1)
		achievement_progressed.emit(achievement_id, unlocked_tier, progress, int(tiers[next_index].get("target", 1)))
		if unlocked_tier > previous_tier:
			for tier_index: int in range(previous_tier + 1, unlocked_tier + 1):
				achievement_unlocked.emit(achievement_id, tier_index)
			changed.append({"id": achievement_id, "from_tier": previous_tier, "to_tier": unlocked_tier})
	return changed

func _ensure_state(achievement_id: String) -> Dictionary:
	if achievement_states.has(achievement_id):
		return achievement_states[achievement_id]
	var state := {
		"progress": 0,
		"unlocked_tier": -1,
		"claimed_tiers": [],
		"updated_at": 0,
		"last_claimed_at": 0
	}
	achievement_states[achievement_id] = state
	return state

func _remember_event(event_id: String) -> void:
	if event_id.is_empty():
		return
	processed_event_ids.append(event_id)
	while processed_event_ids.size() > 512:
		processed_event_ids.pop_front()

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"metric_values": metric_values.duplicate(true),
		"achievement_states": achievement_states.duplicate(true),
		"processed_event_ids": processed_event_ids.duplicate(),
		"showcase": showcase.duplicate(),
		"discovered_hidden": discovered_hidden.duplicate(true)
	}

func restore(data: Dictionary) -> Dictionary:
	if int(data.get("schema_version", 1)) > SCHEMA_VERSION:
		return {"ok": false, "reason": "unsupported_schema"}
	metric_values = data.get("metric_values", {}).duplicate(true) if data.get("metric_values", {}) is Dictionary else {}
	achievement_states = data.get("achievement_states", {}).duplicate(true) if data.get("achievement_states", {}) is Dictionary else {}
	processed_event_ids.clear()
	for event: Variant in data.get("processed_event_ids", []):
		processed_event_ids.append(String(event))
	showcase.clear()
	for achievement_id: Variant in data.get("showcase", []):
		if DEFINITIONS.has(String(achievement_id)) and showcase.size() < SHOWCASE_LIMIT:
			showcase.append(String(achievement_id))
	discovered_hidden = data.get("discovered_hidden", {}).duplicate(true) if data.get("discovered_hidden", {}) is Dictionary else {}
	initialize()
	return {"ok": true}

func validate_definitions() -> Array[String]:
	var errors: Array[String] = []
	for achievement_id: String in DEFINITIONS:
		var definition: Dictionary = DEFINITIONS[achievement_id]
		if String(definition.get("title", "")).is_empty():
			errors.append("%s has no title" % achievement_id)
		if String(definition.get("metric", "")).is_empty():
			errors.append("%s has no metric" % achievement_id)
		var tiers: Array = definition.get("tiers", [])
		if tiers.is_empty():
			errors.append("%s has no tiers" % achievement_id)
		var previous_target := 0
		for tier_index: int in tiers.size():
			var target := int(tiers[tier_index].get("target", 0))
			if target <= previous_target:
				errors.append("%s tier %d is not increasing" % [achievement_id, tier_index])
			previous_target = target
	return errors
