class_name StepCityRuralProgression
extends RefCounted

## Farm-specific progression, ribbons, daily chores, and permanent perks.

signal farm_xp_added(amount: int, total: int)
signal farm_level_up(level: int, unlocks: Array[String])
signal ribbon_unlocked(ribbon_id: String, tier: int)
signal chore_completed(chore_id: String)
signal chore_claimed(chore_id: String, reward: Dictionary)
signal progression_changed

const SCHEMA_VERSION := 1
const MAX_FARM_LEVEL := 30
const DAILY_CHORE_SLOTS := 4
const MAX_HISTORY := 220

const RIBBONS: Dictionary = {
	"field_hand": {
		"name": "Field Hand",
		"description": "Harvest crops from your fields.",
		"metric": "harvests",
		"icon": "wheat",
		"tiers": [10, 50, 200, 750, 2000],
		"rewards": [{"coins": 60}, {"strides": 5}, {"coins": 400}, {"strides": 25}, {"coins": 2200, "strides": 50}]
	},
	"green_thumb": {
		"name": "Green Thumb",
		"description": "Water growing crops.",
		"metric": "watered",
		"icon": "water",
		"tiers": [10, 40, 150, 500, 1500],
		"rewards": [{"coins": 50}, {"strides": 4}, {"coins": 320}, {"strides": 20}, {"coins": 1800, "strides": 40}]
	},
	"maker": {
		"name": "Village Maker",
		"description": "Collect finished workshop recipes.",
		"metric": "crafted",
		"icon": "gear",
		"tiers": [5, 30, 120, 450, 1500],
		"rewards": [{"coins": 70}, {"strides": 6}, {"coins": 500}, {"strides": 30}, {"coins": 2600, "strides": 60}]
	},
	"animal_friend": {
		"name": "Animal Friend",
		"description": "Collect animal products.",
		"metric": "animal_collections",
		"icon": "chicken",
		"tiers": [5, 25, 100, 350, 1000],
		"rewards": [{"coins": 70}, {"strides": 6}, {"coins": 450}, {"strides": 28}, {"coins": 2400, "strides": 55}]
	},
	"delivery_driver": {
		"name": "Delivery Driver",
		"description": "Complete delivery-board orders.",
		"metric": "deliveries",
		"icon": "truck",
		"tiers": [5, 25, 100, 400, 1200],
		"rewards": [{"coins": 90}, {"strides": 8}, {"coins": 650}, {"strides": 35}, {"coins": 3200, "strides": 70}]
	},
	"barn_keeper": {
		"name": "Barn Keeper",
		"description": "Upgrade your barn.",
		"metric": "barn_level",
		"icon": "barn",
		"tiers": [2, 3, 4, 6, 8],
		"rewards": [{"coins": 120}, {"strides": 10}, {"coins": 800}, {"strides": 40}, {"coins": 4000, "strides": 80}]
	},
	"walking_farmer": {
		"name": "Walking Farmer",
		"description": "Bring daily movement back to the farm.",
		"metric": "movement_deliveries",
		"icon": "shoe",
		"tiers": [3, 15, 60, 200, 600],
		"rewards": [{"coins": 80}, {"strides": 8}, {"coins": 550}, {"strides": 32}, {"coins": 3000, "strides": 65}]
	},
	"fair_competitor": {
		"name": "Fair Competitor",
		"description": "Submit goods to country-fair events.",
		"metric": "fair_submissions",
		"icon": "ribbon",
		"tiers": [3, 15, 60, 240, 800],
		"rewards": [{"coins": 100}, {"strides": 10}, {"coins": 700}, {"strides": 38}, {"coins": 3600, "strides": 75}]
	}
}

const CHORE_TEMPLATES: Array[Dictionary] = [
	{"id": "harvest_crops", "name": "Morning Harvest", "metric": "harvests", "targets": [3, 5, 8], "icon": "wheat", "reward_base": {"coins": 35, "farm_xp": 12}, "weight": 18},
	{"id": "plant_crops", "name": "Freshly Planted", "metric": "planted", "targets": [3, 6, 10], "icon": "seed", "reward_base": {"coins": 30, "farm_xp": 10}, "weight": 18},
	{"id": "water_crops", "name": "Watering Round", "metric": "watered", "targets": [2, 4, 7], "icon": "water", "reward_base": {"coins": 30, "farm_xp": 10}, "weight": 14},
	{"id": "craft_goods", "name": "Keep the Wheels Turning", "metric": "crafted", "targets": [2, 4, 6], "icon": "gear", "reward_base": {"coins": 45, "farm_xp": 15}, "weight": 16},
	{"id": "feed_animals", "name": "Breakfast for the Animals", "metric": "animals_fed", "targets": [1, 2, 4], "icon": "feed", "reward_base": {"coins": 40, "farm_xp": 14}, "weight": 12},
	{"id": "collect_animals", "name": "Farmyard Collection", "metric": "animal_collections", "targets": [1, 2, 4], "icon": "egg", "reward_base": {"coins": 45, "farm_xp": 16}, "weight": 12},
	{"id": "complete_deliveries", "name": "Town Deliveries", "metric": "deliveries", "targets": [1, 2, 4], "icon": "truck", "reward_base": {"coins": 55, "farm_xp": 18, "strides": 1}, "weight": 14},
	{"id": "sell_goods", "name": "Barn Sale", "metric": "goods_sold", "targets": [3, 8, 15], "icon": "coins", "reward_base": {"coins": 40, "farm_xp": 12}, "weight": 9},
	{"id": "pet_animals", "name": "Friendly Visit", "metric": "animals_petted", "targets": [1, 2, 3], "icon": "heart", "reward_base": {"coins": 30, "farm_xp": 10}, "weight": 8},
	{"id": "fair_goods", "name": "Fair Contribution", "metric": "fair_submissions", "targets": [1, 2, 3], "icon": "ribbon", "reward_base": {"coins": 60, "farm_xp": 20}, "weight": 6}
]

var farm_xp := 0
var farm_level := 1
var lifetime_metrics: Dictionary = {}
var daily_metrics: Dictionary = {}
var ribbon_tiers: Dictionary = {}
var claimed_ribbon_tiers: Dictionary = {}
var daily_chores: Dictionary = {}
var chore_ids: Array[String] = []
var claimed_chore_ids: Array[String] = []
var day_key := ""
var seed := 59331
var history: Array[Dictionary] = []
var lifetime_xp_earned := 0
var level_up_count := 0

func initialize(day: String = "", seed_value: int = 59331) -> void:
	farm_xp = 0
	farm_level = 1
	lifetime_metrics.clear()
	daily_metrics.clear()
	ribbon_tiers.clear()
	claimed_ribbon_tiers.clear()
	daily_chores.clear()
	chore_ids.clear()
	claimed_chore_ids.clear()
	day_key = ""
	seed = seed_value
	history.clear()
	lifetime_xp_earned = 0
	level_up_count = 0
	refresh_day(day, true)

func xp_for_level(level: int) -> int:
	var safe_level := clampi(level, 1, MAX_FARM_LEVEL)
	return int(round(45.0 * pow(float(safe_level - 1), 1.72)))

func xp_to_next_level() -> int:
	return maxi(0, xp_for_level(farm_level + 1) - farm_xp) if farm_level < MAX_FARM_LEVEL else 0

func level_progress() -> float:
	if farm_level >= MAX_FARM_LEVEL:
		return 1.0
	var previous := xp_for_level(farm_level)
	var next := xp_for_level(farm_level + 1)
	return clampf(float(farm_xp - previous) / float(maxi(1, next - previous)), 0.0, 1.0)

func add_xp(amount: int, reason: String = "farm_action", source_id: String = "") -> Dictionary:
	if amount <= 0:
		return {"ok": true, "amount": 0, "level": farm_level}
	var previous_level := farm_level
	farm_xp += amount
	lifetime_xp_earned += amount
	while farm_level < MAX_FARM_LEVEL and farm_xp >= xp_for_level(farm_level + 1):
		farm_level += 1
		level_up_count += 1
		var unlocks := unlocks_at_level(farm_level)
		farm_level_up.emit(farm_level, unlocks)
	_record("farm_xp_added", {"amount": amount, "reason": reason, "source_id": source_id, "level": farm_level})
	farm_xp_added.emit(amount, farm_xp)
	progression_changed.emit()
	return {"ok": true, "amount": amount, "total": farm_xp, "level": farm_level, "levelled_up": farm_level > previous_level, "unlocks": unlocks_between(previous_level + 1, farm_level)}

func record_metric(metric: String, amount: int = 1, source_id: String = "") -> Dictionary:
	if metric.is_empty() or amount <= 0:
		return {"ok": false, "reason": "invalid_metric"}
	lifetime_metrics[metric] = int(lifetime_metrics.get(metric, 0)) + amount
	daily_metrics[metric] = int(daily_metrics.get(metric, 0)) + amount
	var ribbons_unlocked: Array[Dictionary] = []
	for ribbon_id: String in RIBBONS:
		var ribbon: Dictionary = RIBBONS[ribbon_id]
		if String(ribbon.get("metric", "")) != metric:
			continue
		var old_tier := int(ribbon_tiers.get(ribbon_id, 0))
		var new_tier := _ribbon_tier_for(ribbon_id)
		if new_tier > old_tier:
			ribbon_tiers[ribbon_id] = new_tier
			for tier in range(old_tier + 1, new_tier + 1):
				ribbons_unlocked.append({"ribbon_id": ribbon_id, "tier": tier})
				ribbon_unlocked.emit(ribbon_id, tier)
	var chores_completed: Array[String] = []
	for chore_id: String in chore_ids:
		var chore: Dictionary = daily_chores.get(chore_id, {})
		if String(chore.get("metric", "")) == metric and get_chore_progress(chore_id) >= int(chore.get("target", 1)):
			if not bool(chore.get("completion_announced", false)):
				chore["completion_announced"] = true
				daily_chores[chore_id] = chore
				chores_completed.append(chore_id)
				chore_completed.emit(chore_id)
	_record("metric_recorded", {"metric": metric, "amount": amount, "source_id": source_id})
	progression_changed.emit()
	return {"ok": true, "metric": metric, "lifetime": lifetime_metrics[metric], "daily": daily_metrics[metric], "ribbons_unlocked": ribbons_unlocked, "chores_completed": chores_completed}

func set_metric(metric: String, value: int) -> Dictionary:
	var current := int(lifetime_metrics.get(metric, 0))
	if value <= current:
		return {"ok": true, "changed": false, "metric": metric, "value": current}
	return record_metric(metric, value - current, "absolute_update")

func refresh_day(requested_day: String = "", force: bool = false) -> Dictionary:
	var safe_day := requested_day if not requested_day.is_empty() else Time.get_date_string_from_system()
	if safe_day == day_key and not force and chore_ids.size() == DAILY_CHORE_SLOTS:
		return {"ok": true, "duplicate": true, "chores": get_chores()}
	day_key = safe_day
	daily_metrics.clear()
	daily_chores.clear()
	chore_ids.clear()
	claimed_chore_ids.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + safe_day.hash() * 17 + farm_level * 101
	var templates := CHORE_TEMPLATES.duplicate(true)
	for slot in DAILY_CHORE_SLOTS:
		if templates.is_empty():
			break
		var index := _weighted_chore_index(templates, rng)
		var template: Dictionary = templates[index]
		templates.remove_at(index)
		var targets: Array = template.get("targets", [1])
		var difficulty := clampi((farm_level + slot) / 5, 0, targets.size() - 1)
		var target := int(targets[difficulty])
		var reward := Dictionary(template.get("reward_base", {})).duplicate(true)
		for resource_id: String in reward:
			reward[resource_id] = maxi(1, int(round(float(int(reward[resource_id])) * (1.0 + float(farm_level - 1) * 0.07))))
		var chore_id := "%s-%s-%d" % [safe_day, String(template.get("id", "chore")), slot]
		var chore := {
			"id": chore_id,
			"template_id": template.get("id", ""),
			"name": template.get("name", "Farm Chore"),
			"metric": template.get("metric", ""),
			"target": target,
			"icon": template.get("icon", "goals"),
			"reward": reward,
			"completion_announced": false
		}
		daily_chores[chore_id] = chore
		chore_ids.append(chore_id)
	_record("chores_refreshed", {"day_key": safe_day, "chore_ids": chore_ids.duplicate()})
	progression_changed.emit()
	return {"ok": true, "chores": get_chores()}

func get_chore_progress(chore_id: String) -> int:
	if not daily_chores.has(chore_id):
		return 0
	return mini(int(daily_metrics.get(String(daily_chores[chore_id].get("metric", "")), 0)), int(daily_chores[chore_id].get("target", 1)))

func can_claim_chore(chore_id: String) -> bool:
	return daily_chores.has(chore_id) and chore_id not in claimed_chore_ids and get_chore_progress(chore_id) >= int(daily_chores[chore_id].get("target", 1))

func claim_chore(chore_id: String) -> Dictionary:
	if not daily_chores.has(chore_id):
		return {"ok": false, "reason": "chore_not_found", "message": "That farm chore is unavailable."}
	if chore_id in claimed_chore_ids:
		return {"ok": false, "reason": "already_claimed", "message": "That reward was already claimed."}
	if not can_claim_chore(chore_id):
		return {"ok": false, "reason": "not_complete", "message": "This farm chore is still in progress."}
	claimed_chore_ids.append(chore_id)
	var reward: Dictionary = daily_chores[chore_id].get("reward", {})
	_record("chore_claimed", {"chore_id": chore_id, "reward": reward.duplicate(true)})
	chore_claimed.emit(chore_id, reward.duplicate(true))
	progression_changed.emit()
	return {"ok": true, "chore_id": chore_id, "reward": reward.duplicate(true), "primary_reward": _primary_part(reward), "farm_xp": int(reward.get("farm_xp", 0))}

func get_chore_view(chore_id: String) -> Dictionary:
	if not daily_chores.has(chore_id):
		return {}
	var view: Dictionary = daily_chores[chore_id].duplicate(true)
	view["progress"] = get_chore_progress(chore_id)
	view["complete"] = get_chore_progress(chore_id) >= int(view.get("target", 1))
	view["claimed"] = chore_id in claimed_chore_ids
	view["claimable"] = can_claim_chore(chore_id)
	return view

func get_chores() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for chore_id: String in chore_ids:
		result.append(get_chore_view(chore_id))
	return result

func get_ribbon_view(ribbon_id: String) -> Dictionary:
	if not RIBBONS.has(ribbon_id):
		return {}
	var ribbon: Dictionary = RIBBONS[ribbon_id].duplicate(true)
	var metric := String(ribbon.get("metric", ""))
	var value := int(lifetime_metrics.get(metric, 0))
	var tier := int(ribbon_tiers.get(ribbon_id, _ribbon_tier_for(ribbon_id)))
	var targets: Array = ribbon.get("tiers", [])
	var next_target := int(targets[tier]) if tier < targets.size() else value
	var claimed := _claimed_tiers(ribbon_id)
	var claimable: Array[int] = []
	for unlocked_tier in range(1, tier + 1):
		if unlocked_tier not in claimed:
			claimable.append(unlocked_tier)
	ribbon["id"] = ribbon_id
	ribbon["value"] = value
	ribbon["tier"] = tier
	ribbon["next_target"] = next_target
	ribbon["progress"] = clampf(float(value) / float(maxi(1, next_target)), 0.0, 1.0) if tier < targets.size() else 1.0
	ribbon["claimed_tiers"] = claimed
	ribbon["claimable_tiers"] = claimable
	return ribbon

func get_ribbons() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for ribbon_id: String in RIBBONS:
		result.append(get_ribbon_view(ribbon_id))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("tier", 0)) > int(b.get("tier", 0)) if int(a.get("tier", 0)) != int(b.get("tier", 0)) else String(a.get("name", "")) < String(b.get("name", ""))
	)
	return result

func claim_ribbon(ribbon_id: String, tier: int) -> Dictionary:
	if not RIBBONS.has(ribbon_id):
		return {"ok": false, "reason": "ribbon_not_found"}
	var unlocked := int(ribbon_tiers.get(ribbon_id, _ribbon_tier_for(ribbon_id)))
	if tier < 1 or tier > unlocked:
		return {"ok": false, "reason": "tier_locked", "message": "That ribbon tier is not unlocked."}
	var claimed := _claimed_tiers(ribbon_id)
	if tier in claimed:
		return {"ok": false, "reason": "already_claimed", "message": "That ribbon reward was already claimed."}
	claimed.append(tier)
	claimed_ribbon_tiers[ribbon_id] = claimed
	var rewards: Array = RIBBONS[ribbon_id].get("rewards", [])
	var reward: Dictionary = Dictionary(rewards[tier - 1]).duplicate(true) if tier - 1 < rewards.size() else {}
	_record("ribbon_claimed", {"ribbon_id": ribbon_id, "tier": tier, "reward": reward})
	progression_changed.emit()
	return {"ok": true, "ribbon_id": ribbon_id, "tier": tier, "reward": reward.duplicate(true), "primary_reward": _primary_part(reward)}

func unlocks_at_level(level: int) -> Array[String]:
	var result: Array[String] = []
	for crop_id: String in StepCityRuralCatalog.CROPS:
		if int(StepCityRuralCatalog.CROPS[crop_id].get("required_level", 1)) == level:
			result.append(crop_id)
	for building_id: String in StepCityRuralCatalog.FARM_BUILDINGS:
		if int(StepCityRuralCatalog.FARM_BUILDINGS[building_id].get("required_level", 1)) == level:
			result.append(building_id)
	for recipe_id: String in StepCityRuralCatalog.RECIPES:
		if int(StepCityRuralCatalog.RECIPES[recipe_id].get("required_level", 1)) == level:
			result.append(recipe_id)
	return result

func unlocks_between(first_level: int, last_level: int) -> Array[String]:
	var result: Array[String] = []
	for level in range(first_level, last_level + 1):
		result.append_array(unlocks_at_level(level))
	return result

func get_perks() -> Dictionary:
	return {
		"crop_time_multiplier": clampf(1.0 - float(farm_level - 1) * 0.006, 0.86, 1.0),
		"workshop_time_multiplier": clampf(1.0 - float(farm_level - 1) * 0.004, 0.90, 1.0),
		"animal_time_multiplier": clampf(1.0 - float(farm_level - 1) * 0.004, 0.90, 1.0),
		"delivery_coin_multiplier": 1.0 + float(farm_level - 1) * 0.005,
		"barn_capacity_bonus": (farm_level / 5) * 5,
		"fair_point_multiplier": 1.0 + float(farm_level - 1) * 0.004
	}

func get_summary() -> Dictionary:
	var claimable_chores := 0
	for chore: Dictionary in get_chores():
		if bool(chore.get("claimable", false)):
			claimable_chores += 1
	var claimable_ribbons := 0
	for ribbon: Dictionary in get_ribbons():
		claimable_ribbons += Array(ribbon.get("claimable_tiers", [])).size()
	return {
		"farm_xp": farm_xp,
		"farm_level": farm_level,
		"progress": level_progress(),
		"xp_to_next": xp_to_next_level(),
		"day_key": day_key,
		"chores": chore_ids.size(),
		"claimable_chores": claimable_chores,
		"ribbons": RIBBONS.size(),
		"claimable_ribbons": claimable_ribbons,
		"perks": get_perks(),
		"lifetime_xp_earned": lifetime_xp_earned,
		"level_up_count": level_up_count
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	if farm_level < 1 or farm_level > MAX_FARM_LEVEL:
		errors.append("farm level is invalid")
	if farm_xp < xp_for_level(farm_level):
		errors.append("farm XP is below its level threshold")
	for ribbon_id: String in ribbon_tiers:
		if not RIBBONS.has(ribbon_id):
			errors.append("unknown ribbon %s" % ribbon_id)
	for chore_id: String in chore_ids:
		if not daily_chores.has(chore_id):
			errors.append("chore index references missing chore %s" % chore_id)
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"farm_xp": farm_xp,
		"farm_level": farm_level,
		"lifetime_metrics": lifetime_metrics.duplicate(true),
		"daily_metrics": daily_metrics.duplicate(true),
		"ribbon_tiers": ribbon_tiers.duplicate(true),
		"claimed_ribbon_tiers": claimed_ribbon_tiers.duplicate(true),
		"daily_chores": daily_chores.duplicate(true),
		"chore_ids": chore_ids.duplicate(),
		"claimed_chore_ids": claimed_chore_ids.duplicate(),
		"day_key": day_key,
		"seed": seed,
		"history": history.duplicate(true),
		"lifetime_xp_earned": lifetime_xp_earned,
		"level_up_count": level_up_count
	}

func restore(data: Dictionary) -> Dictionary:
	farm_xp = maxi(0, int(data.get("farm_xp", 0)))
	farm_level = clampi(int(data.get("farm_level", 1)), 1, MAX_FARM_LEVEL)
	lifetime_metrics = Dictionary(data.get("lifetime_metrics", {})).duplicate(true) if data.get("lifetime_metrics", {}) is Dictionary else {}
	daily_metrics = Dictionary(data.get("daily_metrics", {})).duplicate(true) if data.get("daily_metrics", {}) is Dictionary else {}
	ribbon_tiers = Dictionary(data.get("ribbon_tiers", {})).duplicate(true) if data.get("ribbon_tiers", {}) is Dictionary else {}
	claimed_ribbon_tiers = Dictionary(data.get("claimed_ribbon_tiers", {})).duplicate(true) if data.get("claimed_ribbon_tiers", {}) is Dictionary else {}
	daily_chores = Dictionary(data.get("daily_chores", {})).duplicate(true) if data.get("daily_chores", {}) is Dictionary else {}
	chore_ids = _string_array(data.get("chore_ids", []))
	claimed_chore_ids = _string_array(data.get("claimed_chore_ids", []))
	day_key = String(data.get("day_key", ""))
	seed = int(data.get("seed", 59331))
	history = []
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	lifetime_xp_earned = maxi(farm_xp, int(data.get("lifetime_xp_earned", farm_xp)))
	level_up_count = maxi(0, int(data.get("level_up_count", 0)))
	_trim_history()
	if day_key != Time.get_date_string_from_system() or chore_ids.size() != DAILY_CHORE_SLOTS:
		refresh_day()
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_rural_progression", "errors": errors}
	progression_changed.emit()
	return {"ok": true}

func _ribbon_tier_for(ribbon_id: String) -> int:
	if not RIBBONS.has(ribbon_id):
		return 0
	var ribbon: Dictionary = RIBBONS[ribbon_id]
	var value := int(lifetime_metrics.get(String(ribbon.get("metric", "")), 0))
	var tier := 0
	for target: Variant in ribbon.get("tiers", []):
		if value >= int(target):
			tier += 1
	return tier

func _claimed_tiers(ribbon_id: String) -> Array[int]:
	var result: Array[int] = []
	for value: Variant in claimed_ribbon_tiers.get(ribbon_id, []):
		result.append(int(value))
	return result

func _weighted_chore_index(templates: Array, rng: RandomNumberGenerator) -> int:
	var total := 0
	for template: Dictionary in templates:
		total += maxi(1, int(template.get("weight", 1)))
	var roll := rng.randi_range(1, maxi(1, total))
	var cursor := 0
	for index in templates.size():
		cursor += maxi(1, int(Dictionary(templates[index]).get("weight", 1)))
		if roll <= cursor:
			return index
	return 0

func _primary_part(reward: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in ["coins", "strides", "city_xp"]:
		if int(reward.get(resource_id, 0)) > 0:
			result[resource_id] = int(reward[resource_id])
	return result

func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for entry: Variant in value:
			result.append(String(entry))
	return result

func _record(action: String, payload: Dictionary) -> void:
	history.append({"action": action, "payload": payload.duplicate(true), "occurred_at": int(Time.get_unix_time_from_system())})
	_trim_history()

func _trim_history() -> void:
	while history.size() > MAX_HISTORY:
		history.pop_front()
