class_name StepCityFarmLayoutBonuses
extends RefCounted

## Evaluates rural building adjacency and turns thoughtful city placement into
## small, transparent bonuses. The system reads footprints rather than pixels,
## so results remain deterministic through rotation, saves, and mobile devices.

signal layout_changed(score: int, tier: int)
signal synergy_discovered(synergy_id: String)
signal milestone_claimed(number: int, reward: Dictionary)

const SCHEMA_VERSION := 1
const MAX_HISTORY := 160

const TIERS: Array[Dictionary] = [
	{"tier": 0, "name": "Working Farm", "score": 0, "color": "#91A59A"},
	{"tier": 1, "name": "Cozy Homestead", "score": 25, "color": "#77AF68"},
	{"tier": 2, "name": "Thriving Farmstead", "score": 60, "color": "#5EAA91"},
	{"tier": 3, "name": "Valley Showpiece", "score": 120, "color": "#D4A840"},
	{"tier": 4, "name": "Legendary Countryside", "score": 200, "color": "#C879AE"}
]

const MILESTONES: Array[Dictionary] = [
	{"score": 25, "reward": {"coins": 150, "farm_xp": 30}},
	{"score": 60, "reward": {"strides": 6, "marker_stake": 1, "farm_xp": 55}},
	{"score": 120, "reward": {"coins": 700, "strides": 12, "mallet": 1, "farm_xp": 100}},
	{"score": 200, "reward": {"coins": 1600, "strides": 25, "land_deed": 1, "farm_xp": 180}}
]

const CHAIN_RULES: Array[Dictionary] = [
	{"id": "feed_to_flock", "name": "Breakfast Next Door", "description": "Keep a Feed Mill close to an animal habitat.", "left": ["feed_mill"], "right": ["chicken_coop", "cow_pasture", "sheep_pen", "goat_yard"], "range": 2, "points": 8, "modifier": "animal_time", "factor": 0.985},
	{"id": "grain_to_flour", "name": "Field to Windmill", "description": "Grow crops beside the Windmill.", "left": ["farm_plot"], "right": ["windmill"], "range": 2, "points": 6, "modifier": "workshop_time", "factor": 0.990},
	{"id": "flour_to_bakery", "name": "Baker's Lane", "description": "Place the Windmill and Bakery near one another.", "left": ["windmill"], "right": ["bakery"], "range": 3, "points": 12, "modifier": "workshop_time", "factor": 0.975},
	{"id": "meadow_dairy", "name": "Meadow Dairy", "description": "Fresh milk travels quickly from pasture to dairy.", "left": ["cow_pasture"], "right": ["dairy"], "range": 3, "points": 14, "modifier": "animal_time", "factor": 0.975},
	{"id": "sweet_preserves", "name": "Preserver's Row", "description": "Keep the Sugar Mill near the Preserves Kitchen.", "left": ["sugar_mill"], "right": ["preserves_kitchen"], "range": 3, "points": 12, "modifier": "workshop_time", "factor": 0.980},
	{"id": "wool_to_loom", "name": "Wool Walk", "description": "Cloud Sheep can see the Weaver's Loom.", "left": ["sheep_pen"], "right": ["loom"], "range": 3, "points": 14, "modifier": "workshop_time", "factor": 0.975},
	{"id": "sunflower_press", "name": "Golden Oil Row", "description": "Sunflowers grow beside the rural Oil Press.", "left": ["farm_plot"], "right": ["oil_press"], "range": 2, "points": 8, "modifier": "crop_yield", "factor": 1.015},
	{"id": "bee_pollination", "name": "Busy Pollinators", "description": "A Bee Garden pollinates nearby Crop Fields.", "left": ["bee_garden"], "right": ["farm_plot"], "range": 3, "points": 10, "modifier": "crop_yield", "factor": 1.025},
	{"id": "kitchen_garden", "name": "Kitchen Garden", "description": "Fresh crops grow beside the Farm Kitchen.", "left": ["farm_kitchen"], "right": ["farm_plot"], "range": 2, "points": 8, "modifier": "delivery_coins", "factor": 1.015},
	{"id": "goat_dairy", "name": "Hillside Dairy Route", "description": "The Goat Yard connects to the Dairy.", "left": ["goat_yard"], "right": ["dairy"], "range": 3, "points": 12, "modifier": "animal_time", "factor": 0.980}
]

var current_score := 0
var best_score := 0
var current_tier := 0
var discovered_synergies: Array[String] = []
var claimed_milestones: Array[int] = []
var active_synergies: Array[Dictionary] = []
var current_modifiers: Dictionary = {}
var building_count := 0
var field_cluster_size := 0
var history: Array[Dictionary] = []

func initialize() -> void:
	current_score = 0
	best_score = 0
	current_tier = 0
	discovered_synergies.clear()
	claimed_milestones.clear()
	active_synergies.clear()
	current_modifiers = _base_modifiers()
	building_count = 0
	field_cluster_size = 0
	history.clear()

func analyze(buildings: Array[Dictionary]) -> Dictionary:
	var previous_score := current_score
	var rural: Array[Dictionary] = []
	for building: Dictionary in buildings:
		if not StepCityRuralCatalog.get_farm_building(String(building.get("catalog_id", ""))).is_empty():
			rural.append(_building_view(building))
	building_count = rural.size()
	active_synergies.clear()
	current_modifiers = _base_modifiers()
	current_score = 0
	field_cluster_size = _largest_field_cluster(rural)
	if field_cluster_size >= 2:
		var cluster_points := mini(40, (field_cluster_size - 1) * 5)
		_add_synergy({"id": "field_cluster", "name": "Patchwork Fields", "description": "%d connected Crop Fields share paths and irrigation." % field_cluster_size, "count": field_cluster_size, "points": cluster_points, "modifier": "crop_time", "factor": maxf(0.90, 1.0 - float(field_cluster_size - 1) * 0.012)})
	for rule: Dictionary in CHAIN_RULES:
		var matches := _rule_matches(rule, rural)
		if matches <= 0:
			continue
		var synergy := rule.duplicate(true)
		synergy["count"] = matches
		synergy["points"] = int(rule.get("points", 0)) * mini(matches, 4)
		var base_factor := float(rule.get("factor", 1.0))
		synergy["factor"] = pow(base_factor, mini(matches, 4))
		_add_synergy(synergy)
	var nature_matches := _nature_habitat_matches(buildings, rural)
	if nature_matches > 0:
		_add_synergy({"id": "shady_habitats", "name": "Shady Pastures", "description": "Trees and gardens keep nearby animals comfortable.", "count": nature_matches, "points": mini(30, nature_matches * 5), "modifier": "animal_time", "factor": pow(0.99, mini(nature_matches, 8))})
	current_tier = _tier_for_score(current_score)
	best_score = maxi(best_score, current_score)
	if current_score != previous_score:
		_record("layout_analyzed", {"score": current_score, "tier": current_tier, "synergies": active_synergies.size(), "buildings": building_count})
		layout_changed.emit(current_score, current_tier)
	return get_summary()

func get_modifiers() -> Dictionary:
	return current_modifiers.duplicate(true)

func get_synergies() -> Array[Dictionary]:
	return active_synergies.duplicate(true)

func get_milestones() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in MILESTONES.size():
		var number := index + 1
		var view: Dictionary = MILESTONES[index].duplicate(true)
		view["number"] = number
		view["reached"] = best_score >= int(view.get("score", 0))
		view["claimed"] = number in claimed_milestones
		view["claimable"] = bool(view["reached"]) and not bool(view["claimed"])
		result.append(view)
	return result

func claim_milestone(number: int) -> Dictionary:
	if number < 1 or number > MILESTONES.size():
		return _failure("milestone_not_found", "That farm-layout reward is unavailable.")
	if number in claimed_milestones:
		return _failure("already_claimed", "That farm-layout reward was already claimed.")
	if best_score < int(MILESTONES[number - 1].get("score", 0)):
		return _failure("milestone_locked", "Improve your farm layout to reach this reward.")
	claimed_milestones.append(number)
	var reward: Dictionary = MILESTONES[number - 1].get("reward", {}).duplicate(true)
	_record("layout_milestone_claimed", {"number": number, "reward": reward})
	milestone_claimed.emit(number, reward.duplicate(true))
	return _reward_result(reward, number)

func get_summary() -> Dictionary:
	var tier: Dictionary = TIERS[current_tier].duplicate(true)
	var next_tier: Dictionary = TIERS[current_tier + 1].duplicate(true) if current_tier + 1 < TIERS.size() else {}
	var claimable := 0
	for milestone: Dictionary in get_milestones():
		if bool(milestone.get("claimable", false)): claimable += 1
	return {"score": current_score, "best_score": best_score, "tier": current_tier, "tier_name": tier.get("name", "Working Farm"), "tier_color": tier.get("color", "#91A59A"), "next_tier": next_tier, "next_progress": clampf(float(current_score) / float(maxi(1, int(next_tier.get("score", current_score)))), 0.0, 1.0) if not next_tier.is_empty() else 1.0, "building_count": building_count, "field_cluster_size": field_cluster_size, "active_synergies": active_synergies.size(), "discovered_synergies": discovered_synergies.size(), "claimable_milestones": claimable, "modifiers": get_modifiers()}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	if current_score < 0 or best_score < current_score: errors.append("farm layout score is invalid")
	if current_tier < 0 or current_tier >= TIERS.size(): errors.append("farm layout tier is invalid")
	for synergy_id: String in discovered_synergies:
		if synergy_id != "field_cluster" and synergy_id != "shady_habitats" and not _rule_exists(synergy_id): errors.append("unknown farm synergy %s" % synergy_id)
	for number: int in claimed_milestones:
		if number < 1 or number > MILESTONES.size(): errors.append("invalid claimed layout milestone")
	return errors

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "current_score": current_score, "best_score": best_score, "current_tier": current_tier, "discovered_synergies": discovered_synergies.duplicate(), "claimed_milestones": claimed_milestones.duplicate(), "active_synergies": active_synergies.duplicate(true), "current_modifiers": current_modifiers.duplicate(true), "building_count": building_count, "field_cluster_size": field_cluster_size, "history": history.duplicate(true)}

func restore(data: Dictionary, buildings: Array[Dictionary] = []) -> Dictionary:
	current_score = maxi(0, int(data.get("current_score", 0)))
	best_score = maxi(current_score, int(data.get("best_score", current_score)))
	current_tier = clampi(int(data.get("current_tier", 0)), 0, TIERS.size() - 1)
	discovered_synergies = _string_array(data.get("discovered_synergies", []))
	claimed_milestones = _int_array(data.get("claimed_milestones", []))
	active_synergies.clear()
	for entry: Variant in data.get("active_synergies", []):
		if entry is Dictionary: active_synergies.append(Dictionary(entry).duplicate(true))
	current_modifiers = Dictionary(data.get("current_modifiers", _base_modifiers())).duplicate(true)
	building_count = maxi(0, int(data.get("building_count", 0)))
	field_cluster_size = maxi(0, int(data.get("field_cluster_size", 0)))
	history.clear()
	for entry: Variant in data.get("history", []):
		if entry is Dictionary: history.append(Dictionary(entry).duplicate(true))
	_trim_history()
	if not buildings.is_empty(): analyze(buildings)
	var errors := validate_state()
	if not errors.is_empty(): return {"ok": false, "reason": "invalid_farm_layout", "errors": errors}
	return {"ok": true}

func _add_synergy(synergy: Dictionary) -> void:
	active_synergies.append(synergy.duplicate(true))
	current_score += maxi(0, int(synergy.get("points", 0)))
	var modifier := String(synergy.get("modifier", ""))
	if not modifier.is_empty(): current_modifiers[modifier] = float(current_modifiers.get(modifier, 1.0)) * float(synergy.get("factor", 1.0))
	var synergy_id := String(synergy.get("id", ""))
	if not synergy_id.is_empty() and synergy_id not in discovered_synergies:
		discovered_synergies.append(synergy_id)
		synergy_discovered.emit(synergy_id)

func _rule_matches(rule: Dictionary, rural: Array[Dictionary]) -> int:
	var count := 0
	var seen_pairs: Dictionary = {}
	for left: Dictionary in rural:
		if String(left.get("catalog_id", "")) not in Array(rule.get("left", [])): continue
		for right: Dictionary in rural:
			if String(right.get("id", "")) == String(left.get("id", "")) or String(right.get("catalog_id", "")) not in Array(rule.get("right", [])): continue
			var pair := [String(left.get("id", "")), String(right.get("id", ""))]
			pair.sort()
			var key := "%s|%s" % [pair[0], pair[1]]
			if seen_pairs.has(key): continue
			if _footprint_distance(left, right) <= int(rule.get("range", 2)):
				seen_pairs[key] = true
				count += 1
	return count

func _largest_field_cluster(rural: Array[Dictionary]) -> int:
	var fields: Array[Dictionary] = []
	for building: Dictionary in rural:
		if String(building.get("catalog_id", "")) == "farm_plot": fields.append(building)
	var visited: Dictionary = {}
	var best := 0
	for field: Dictionary in fields:
		var field_id := String(field.get("id", ""))
		if visited.has(field_id): continue
		var queue: Array[Dictionary] = [field]
		visited[field_id] = true
		var size := 0
		while not queue.is_empty():
			var current: Dictionary = queue.pop_front()
			size += 1
			for candidate: Dictionary in fields:
				var candidate_id := String(candidate.get("id", ""))
				if not visited.has(candidate_id) and _footprint_distance(current, candidate) <= 1:
					visited[candidate_id] = true
					queue.append(candidate)
		best = maxi(best, size)
	return best

func _nature_habitat_matches(all_buildings: Array[Dictionary], rural: Array[Dictionary]) -> int:
	var nature: Array[Dictionary] = []
	for building: Dictionary in all_buildings:
		if String(BuildingCatalog.get_item(String(building.get("catalog_id", ""))).get("category", "")) == "Nature": nature.append(_building_view(building))
	var matches := 0
	for habitat: Dictionary in rural:
		if String(StepCityRuralCatalog.get_farm_building(String(habitat.get("catalog_id", ""))).get("kind", "")) != "habitat": continue
		for decoration: Dictionary in nature:
			if _footprint_distance(habitat, decoration) <= 2: matches += 1
	return matches

func _building_view(building: Dictionary) -> Dictionary:
	var view := building.duplicate(true)
	view["position"] = Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
	view["footprint"] = BuildingCatalog.get_size(String(building.get("catalog_id", "")), int(building.get("rotation", 0)))
	return view

func _footprint_distance(a: Dictionary, b: Dictionary) -> int:
	var a_position: Vector2i = a.get("position", Vector2i.ZERO)
	var b_position: Vector2i = b.get("position", Vector2i.ZERO)
	var a_size: Vector2i = a.get("footprint", Vector2i.ONE)
	var b_size: Vector2i = b.get("footprint", Vector2i.ONE)
	var dx := maxi(0, maxi(b_position.x - (a_position.x + a_size.x), a_position.x - (b_position.x + b_size.x)))
	var dy := maxi(0, maxi(b_position.y - (a_position.y + a_size.y), a_position.y - (b_position.y + b_size.y)))
	return dx + dy

func _tier_for_score(score: int) -> int:
	var tier := 0
	for definition: Dictionary in TIERS:
		if score >= int(definition.get("score", 0)): tier = int(definition.get("tier", tier))
	return tier

func _base_modifiers() -> Dictionary:
	return {"crop_time": 1.0, "crop_yield": 1.0, "animal_time": 1.0, "workshop_time": 1.0, "delivery_coins": 1.0}

func _reward_result(reward: Dictionary, number: int) -> Dictionary:
	var primary: Dictionary = {}
	var materials: Dictionary = {}
	for resource_id: String in reward:
		if resource_id in ["coins", "strides"]: primary[resource_id] = int(reward[resource_id])
		elif resource_id != "farm_xp": materials[resource_id] = int(reward[resource_id])
	return {"ok": true, "milestone": number, "reward": reward, "primary_reward": primary, "material_reward": materials, "farm_xp": int(reward.get("farm_xp", 0))}

func _rule_exists(synergy_id: String) -> bool:
	for rule: Dictionary in CHAIN_RULES:
		if String(rule.get("id", "")) == synergy_id: return true
	return false

func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	for item: Variant in value: result.append(String(item))
	return result

func _int_array(value: Variant) -> Array[int]:
	var result: Array[int] = []
	for item: Variant in value: result.append(int(item))
	return result

func _record(action: String, payload: Dictionary) -> void:
	history.append({"action": action, "payload": payload.duplicate(true), "occurred_at": int(Time.get_unix_time_from_system())})
	_trim_history()

func _trim_history() -> void:
	while history.size() > MAX_HISTORY: history.pop_front()

func _failure(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}
