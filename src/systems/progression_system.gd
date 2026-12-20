class_name StepCityProgression
extends RefCounted

## City-level progression with a deterministic XP curve, level rewards,
## catalog unlock discovery, prestige-ready state, and serialization.

signal xp_changed(old_xp: int, new_xp: int, reason: String)
signal level_changed(old_level: int, new_level: int, rewards: Dictionary)
signal content_unlocked(content_type: String, content_id: String, level: int)
signal prestige_available(prestige_level: int)

const MAX_LEVEL := 100
const XP_BASE := 80
const XP_EXPONENT := 1.82

const LEVEL_REWARDS: Dictionary = {
	2: {"coins": 150, "strides": 8, "gems": 1},
	3: {"coins": 220, "strides": 10, "gems": 1},
	4: {"coins": 320, "strides": 12, "gems": 2},
	5: {"coins": 480, "strides": 15, "gems": 2, "builder_slots": 1},
	6: {"coins": 620, "strides": 18, "gems": 2},
	7: {"coins": 800, "strides": 20, "gems": 3},
	8: {"coins": 1000, "strides": 24, "gems": 3},
	9: {"coins": 1250, "strides": 28, "gems": 3},
	10: {"coins": 1600, "strides": 35, "gems": 5, "builder_slots": 1},
	15: {"coins": 3500, "strides": 60, "gems": 8, "builder_slots": 1},
	20: {"coins": 7000, "strides": 95, "gems": 12, "builder_slots": 1}
}

var total_xp := 0
var current_level := 1
var prestige_level := 0
var claimed_level_rewards: Dictionary = {}
var discovered_unlocks: Dictionary = {}
var xp_history: Array[Dictionary] = []
var history_limit := 500

var level: int:
	get:
		return current_level

func initialize(starting_level: int = 1, starting_xp_into_level: int = 0) -> void:
	var safe_level := clampi(starting_level, 1, MAX_LEVEL)
	configure(xp_for_level(safe_level) + maxi(0, starting_xp_into_level), 0)

func configure(starting_xp: int = 0, starting_prestige: int = 0) -> void:
	total_xp = maxi(0, starting_xp)
	current_level = level_for_xp(total_xp)
	prestige_level = maxi(0, starting_prestige)
	claimed_level_rewards.clear()
	discovered_unlocks.clear()
	xp_history.clear()
	_discover_unlocks(0, current_level)

func add_xp(amount: int, reason: String, reference_id: String = "") -> Dictionary:
	if amount < 0:
		return {"ok": false, "code": "NEGATIVE_XP", "message": "XP cannot be negative"}
	if amount == 0:
		return {"ok": true, "added": 0, "level": current_level, "levels_gained": 0, "rewards": {}}
	var old_xp := total_xp
	var old_level := current_level
	total_xp = mini(xp_for_level(MAX_LEVEL), total_xp + amount)
	current_level = level_for_xp(total_xp)
	var record := {
		"amount": total_xp - old_xp,
		"reason": reason,
		"reference_id": reference_id,
		"xp_before": old_xp,
		"xp_after": total_xp,
		"level_before": old_level,
		"level_after": current_level,
		"created_at": int(Time.get_unix_time_from_system())
	}
	xp_history.append(record)
	while xp_history.size() > history_limit:
		xp_history.pop_front()
	xp_changed.emit(old_xp, total_xp, reason)
	var combined_rewards: Dictionary = {}
	if current_level > old_level:
		for level in range(old_level + 1, current_level + 1):
			var rewards := get_level_reward(level)
			_merge_resources(combined_rewards, rewards)
		level_changed.emit(old_level, current_level, combined_rewards.duplicate(true))
		_discover_unlocks(old_level, current_level)
		if current_level >= MAX_LEVEL:
			prestige_available.emit(prestige_level + 1)
	return {
		"ok": true,
		"added": total_xp - old_xp,
		"xp": total_xp,
		"level": current_level,
		"levels_gained": current_level - old_level,
		"rewards": combined_rewards
	}

func claim_level_reward(level: int) -> Dictionary:
	if level > current_level or level < 2:
		return {"ok": false, "code": "LEVEL_NOT_REACHED"}
	if bool(claimed_level_rewards.get(str(level), false)):
		return {"ok": false, "code": "ALREADY_CLAIMED"}
	var rewards := get_level_reward(level)
	claimed_level_rewards[str(level)] = true
	return {"ok": true, "level": level, "rewards": rewards}

func get_unclaimed_level_rewards() -> Array[int]:
	var result: Array[int] = []
	for level in range(2, current_level + 1):
		if not bool(claimed_level_rewards.get(str(level), false)):
			result.append(level)
	return result

func get_level_reward(level: int) -> Dictionary:
	if LEVEL_REWARDS.has(level):
		return Dictionary(LEVEL_REWARDS[level]).duplicate(true)
	var milestone_bonus := 2 if level % 5 == 0 else 0
	return {
		"coins": 100 + level * level * 12,
		"strides": 5 + int(floor(float(level) * 1.8)),
		"gems": 1 + milestone_bonus
	}

func get_progress() -> float:
	if current_level >= MAX_LEVEL:
		return 1.0
	var current_threshold := xp_for_level(current_level)
	var next_threshold := xp_for_level(current_level + 1)
	return clampf(float(total_xp - current_threshold) / float(next_threshold - current_threshold), 0.0, 1.0)

func get_xp_into_level() -> int:
	return maxi(0, total_xp - xp_for_level(current_level))

func get_xp_needed_for_next_level() -> int:
	if current_level >= MAX_LEVEL:
		return 0
	return xp_for_level(current_level + 1) - xp_for_level(current_level)

func get_xp_remaining() -> int:
	if current_level >= MAX_LEVEL:
		return 0
	return maxi(0, xp_for_level(current_level + 1) - total_xp)

func can_prestige() -> bool:
	return current_level >= MAX_LEVEL

func perform_prestige() -> Dictionary:
	if not can_prestige():
		return {"ok": false, "code": "MAX_LEVEL_REQUIRED"}
	prestige_level += 1
	var reward := {
		"prestige_tokens": 1,
		"gems": 50 + prestige_level * 10,
		"cosmetic_tier": prestige_level
	}
	return {"ok": true, "prestige_level": prestige_level, "rewards": reward}

func is_building_unlocked(catalog_id: String) -> bool:
	return StepCityContentCatalog.is_unlocked(catalog_id, current_level)

func get_new_buildings_at_level(level: int) -> Array[String]:
	var result: Array[String] = []
	for catalog_id: String in StepCityContentCatalog.BUILDINGS:
		var building: Dictionary = StepCityContentCatalog.BUILDINGS[catalog_id]
		if int(building.get("required_level", 1)) == level:
			result.append(catalog_id)
	return result

func get_new_districts_at_level(level: int) -> Array[String]:
	var result: Array[String] = []
	for district_id: String in StepCityContentCatalog.DISTRICTS:
		var district: Dictionary = StepCityContentCatalog.DISTRICTS[district_id]
		if int(district.get("required_level", 1)) == level:
			result.append(district_id)
	return result

static func xp_for_level(level: int) -> int:
	var safe_level := clampi(level, 1, MAX_LEVEL)
	if safe_level <= 1:
		return 0
	return int(round(float(XP_BASE) * pow(float(safe_level - 1), XP_EXPONENT)))

static func level_for_xp(xp: int) -> int:
	var safe_xp := maxi(0, xp)
	var low := 1
	var high := MAX_LEVEL
	while low < high:
		var middle := int(ceil(float(low + high) / 2.0))
		if xp_for_level(middle) <= safe_xp:
			low = middle
		else:
			high = middle - 1
	return low

func snapshot() -> Dictionary:
	return {
		"total_xp": total_xp,
		"current_level": current_level,
		"prestige_level": prestige_level,
		"claimed_level_rewards": claimed_level_rewards.duplicate(true),
		"discovered_unlocks": discovered_unlocks.duplicate(true),
		"xp_history": xp_history.duplicate(true),
		"history_limit": history_limit
	}

func serialize() -> Dictionary:
	return snapshot()

func restore(data: Dictionary) -> Dictionary:
	total_xp = maxi(0, int(data.get("total_xp", 0)))
	current_level = level_for_xp(total_xp)
	prestige_level = maxi(0, int(data.get("prestige_level", 0)))
	var claimed_value: Variant = data.get("claimed_level_rewards", {})
	claimed_level_rewards = claimed_value.duplicate(true) if claimed_value is Dictionary else {}
	var unlocks_value: Variant = data.get("discovered_unlocks", {})
	discovered_unlocks = unlocks_value.duplicate(true) if unlocks_value is Dictionary else {}
	xp_history = []
	var history_value: Variant = data.get("xp_history", [])
	if history_value is Array:
		xp_history.assign(history_value)
	history_limit = clampi(int(data.get("history_limit", 500)), 50, 5000)
	while xp_history.size() > history_limit:
		xp_history.pop_front()
	return {"ok": true, "level": current_level}

func _discover_unlocks(old_level: int, new_level: int) -> void:
	for level in range(maxi(1, old_level + 1), new_level + 1):
		for building_id: String in get_new_buildings_at_level(level):
			var key := "building:%s" % building_id
			if not discovered_unlocks.has(key):
				discovered_unlocks[key] = level
				content_unlocked.emit("building", building_id, level)
		for district_id: String in get_new_districts_at_level(level):
			var key := "district:%s" % district_id
			if not discovered_unlocks.has(key):
				discovered_unlocks[key] = level
				content_unlocked.emit("district", district_id, level)

func _merge_resources(target: Dictionary, source: Dictionary) -> void:
	for resource: String in source:
		if resource == "builder_slots" or resource == "cosmetic_tier":
			target[resource] = int(target.get(resource, 0)) + int(source[resource])
		else:
			target[resource] = int(target.get(resource, 0)) + int(source[resource])
