class_name StepCityCountryFair
extends RefCounted

## Recurring asynchronous country fair. Players submit goods for points and
## claim milestone rewards; simulated neighbor scores provide friendly context
## without pretending to be live multiplayer.

signal fair_started(fair_id: String)
signal goods_submitted(fair_id: String, good_id: String, quantity: int, points: int)
signal milestone_unlocked(fair_id: String, milestone: int)
signal milestone_claimed(fair_id: String, milestone: int, reward: Dictionary)
signal fair_ended(fair_id: String, placement: int)
signal fair_changed

const SCHEMA_VERSION := 1
const FAIR_DURATION_SECONDS := 3 * 24 * 60 * 60
const MAX_HISTORY := 160

const THEMES: Array[Dictionary] = [
	{"id": "golden_harvest", "name": "Golden Harvest Fair", "icon": "wheat", "color": "#E9B83E", "categories": ["crop"], "featured": ["wheat", "corn", "pumpkin"], "featured_multiplier": 1.6},
	{"id": "bakery_showcase", "name": "Village Bakery Showcase", "icon": "bread", "color": "#D7884D", "categories": ["product", "ingredient"], "featured": ["bread", "cornbread", "apple_pie", "festival_cake"], "featured_multiplier": 1.8},
	{"id": "barnyard_days", "name": "Barnyard Days", "icon": "chicken", "color": "#77A85A", "categories": ["animal", "feed"], "featured": ["egg", "milk", "wool", "honey"], "featured_multiplier": 1.7},
	{"id": "makers_market", "name": "Makers' Market", "icon": "gear", "color": "#8B78C3", "categories": ["ingredient", "product"], "featured": ["yarn", "cotton_fabric", "lavender_candle", "market_tote"], "featured_multiplier": 1.8},
	{"id": "rainbow_pantry", "name": "Rainbow Pantry Fair", "icon": "basket", "color": "#E76D8C", "categories": ["crop", "animal", "ingredient", "product"], "featured": ["strawberry", "blueberry", "carrot_muffin", "blueberry_tea"], "featured_multiplier": 1.5}
]

const MILESTONES: Array[Dictionary] = [
	{"points": 50, "reward": {"coins": 80, "farm_xp": 20}},
	{"points": 150, "reward": {"strides": 5, "permit_fragment": 1}},
	{"points": 350, "reward": {"coins": 350, "farm_xp": 60}},
	{"points": 700, "reward": {"strides": 15, "land_deed": 1}},
	{"points": 1200, "reward": {"coins": 1200, "farm_xp": 180, "survey_ticket": 1}},
	{"points": 2000, "reward": {"strides": 35, "land_deed": 1, "mallet": 2}},
	{"points": 3500, "reward": {"coins": 3500, "strides": 50, "farm_xp": 400}}
]

const NPC_NAMES := ["Maya", "Rowan", "Hazel", "Niko", "June", "Amara", "Bea", "Sol", "Clover", "Lio", "Tessa"]

var current_fair: Dictionary = {}
var fair_history: Array[Dictionary] = []
var submitted_by_good: Dictionary = {}
var total_points := 0
var submissions := 0
var claimed_milestones: Array[int] = []
var announced_milestones: Array[int] = []
var npc_scores: Array[Dictionary] = []
var seed := 77123
var sequence := 0

func initialize(seed_value: int = 77123, now: int = -1) -> void:
	current_fair.clear()
	fair_history.clear()
	submitted_by_good.clear()
	total_points = 0
	submissions = 0
	claimed_milestones.clear()
	announced_milestones.clear()
	npc_scores.clear()
	seed = seed_value
	sequence = 0
	start_new_fair(now)

func start_new_fair(now: int = -1, theme_id: String = "") -> Dictionary:
	var current_time := _now(now)
	sequence += 1
	var theme := _select_theme(theme_id, current_time)
	var fair_id := "fair-%s-%04d" % [String(theme.get("id", "country")), sequence]
	current_fair = {
		"id": fair_id,
		"theme_id": theme.get("id", ""),
		"name": theme.get("name", "Country Fair"),
		"icon": theme.get("icon", "ribbon"),
		"color": theme.get("color", "#E9B83E"),
		"categories": Array(theme.get("categories", [])).duplicate(),
		"featured": Array(theme.get("featured", [])).duplicate(),
		"featured_multiplier": float(theme.get("featured_multiplier", 1.5)),
		"starts_at": current_time,
		"ends_at": current_time + FAIR_DURATION_SECONDS,
		"state": "active"
	}
	submitted_by_good.clear()
	total_points = 0
	submissions = 0
	claimed_milestones.clear()
	announced_milestones.clear()
	_generate_npc_scores(current_time)
	fair_started.emit(fair_id)
	fair_changed.emit()
	return {"ok": true, "fair": get_fair_view(current_time)}

func poll(now: int = -1) -> Dictionary:
	if current_fair.is_empty():
		return start_new_fair(now)
	var current_time := _now(now)
	if String(current_fair.get("state", "")) == "active" and current_time >= int(current_fair.get("ends_at", current_time + 1)):
		current_fair["state"] = "ended"
		var placement := get_placement(current_time)
		var archive := current_fair.duplicate(true)
		archive["points"] = total_points
		archive["submissions"] = submissions
		archive["placement"] = placement
		archive["claimed_milestones"] = claimed_milestones.duplicate()
		fair_history.append(archive)
		while fair_history.size() > 20:
			fair_history.pop_front()
		fair_ended.emit(String(current_fair.get("id", "")), placement)
		fair_changed.emit()
	return {"ok": true, "state": current_fair.get("state", ""), "fair": get_fair_view(current_time)}

func evaluate_submission(good_id: String, quantity: int, inventory: StepCityRuralInventory, now: int = -1) -> Dictionary:
	poll(now)
	if String(current_fair.get("state", "")) != "active":
		return _failure("fair_ended", "This country fair has ended.")
	if not StepCityRuralCatalog.GOODS.has(good_id):
		return _failure("unknown_good", "That item cannot be submitted.")
	var good := StepCityRuralCatalog.get_good(good_id)
	var category := String(good.get("category", ""))
	if category not in Array(current_fair.get("categories", [])):
		return _failure("wrong_category", "This fair is not judging that type of good.")
	var safe_quantity := clampi(quantity, 1, 50)
	if inventory == null or inventory.get_available(good_id) < safe_quantity:
		return _failure("missing_goods", "You do not have enough %s." % String(good.get("name", good_id)), {"required": safe_quantity, "available": inventory.get_available(good_id) if inventory != null else 0})
	var unit_points := points_per_good(good_id)
	return {"ok": true, "good_id": good_id, "quantity": safe_quantity, "unit_points": unit_points, "points": unit_points * safe_quantity, "featured": good_id in Array(current_fair.get("featured", []))}

func submit(good_id: String, quantity: int, inventory: StepCityRuralInventory, now: int = -1, point_multiplier: float = 1.0) -> Dictionary:
	var evaluation := evaluate_submission(good_id, quantity, inventory, now)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var fair_id := String(current_fair.get("id", ""))
	var safe_quantity := int(evaluation.get("quantity", 1))
	var removal := inventory.remove(good_id, safe_quantity, "country_fair", "fair:%s:%s:%d" % [fair_id, good_id, int(submitted_by_good.get(good_id, 0))])
	if not bool(removal.get("ok", false)):
		return removal
	var points := maxi(1, int(round(float(int(evaluation.get("points", 0))) * clampf(point_multiplier, 0.5, 3.0))))
	total_points += points
	submissions += 1
	submitted_by_good[good_id] = int(submitted_by_good.get(good_id, 0)) + safe_quantity
	var unlocked: Array[int] = []
	for index in MILESTONES.size():
		var milestone_number := index + 1
		if total_points >= int(MILESTONES[index].get("points", 0)) and milestone_number not in announced_milestones:
			announced_milestones.append(milestone_number)
			unlocked.append(milestone_number)
			milestone_unlocked.emit(fair_id, milestone_number)
	goods_submitted.emit(fair_id, good_id, safe_quantity, points)
	fair_changed.emit()
	return {"ok": true, "fair_id": fair_id, "good_id": good_id, "quantity": safe_quantity, "points": points, "total_points": total_points, "placement": get_placement(now), "unlocked_milestones": unlocked, "farm_xp": maxi(1, points / 8)}

func points_per_good(good_id: String) -> int:
	var good := StepCityRuralCatalog.get_good(good_id)
	if good.is_empty():
		return 0
	var base := maxi(1, int(round(sqrt(float(int(good.get("sell_price", 1)))) * 3.0)))
	if good_id in Array(current_fair.get("featured", [])):
		base = int(round(float(base) * float(current_fair.get("featured_multiplier", 1.5))))
	return base

func can_claim_milestone(number: int) -> bool:
	if number < 1 or number > MILESTONES.size() or number in claimed_milestones:
		return false
	return total_points >= int(MILESTONES[number - 1].get("points", 0))

func claim_milestone(number: int) -> Dictionary:
	if number < 1 or number > MILESTONES.size():
		return _failure("milestone_not_found", "That fair milestone does not exist.")
	if number in claimed_milestones:
		return _failure("already_claimed", "That fair reward was already claimed.")
	if not can_claim_milestone(number):
		return _failure("milestone_locked", "Earn more fair points first.")
	claimed_milestones.append(number)
	var reward: Dictionary = MILESTONES[number - 1].get("reward", {})
	milestone_claimed.emit(String(current_fair.get("id", "")), number, reward.duplicate(true))
	fair_changed.emit()
	return {"ok": true, "milestone": number, "reward": reward.duplicate(true), "primary_reward": _primary_part(reward), "material_reward": _material_part(reward), "farm_xp": int(reward.get("farm_xp", 0))}

func get_milestone_views() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in MILESTONES.size():
		var number := index + 1
		var view: Dictionary = MILESTONES[index].duplicate(true)
		view["number"] = number
		view["unlocked"] = total_points >= int(view.get("points", 0))
		view["claimed"] = number in claimed_milestones
		view["claimable"] = can_claim_milestone(number)
		result.append(view)
	return result

func get_placement(now: int = -1) -> int:
	var placement := 1
	for npc: Dictionary in get_npc_scores(now):
		if int(npc.get("score", 0)) > total_points:
			placement += 1
	return placement

func get_npc_scores(now: int = -1) -> Array[Dictionary]:
	var current_time := _now(now)
	var start := int(current_fair.get("starts_at", current_time))
	var end := int(current_fair.get("ends_at", start + FAIR_DURATION_SECONDS))
	var progress := clampf(float(current_time - start) / float(maxi(1, end - start)), 0.0, 1.0)
	var result: Array[Dictionary] = []
	for npc: Dictionary in npc_scores:
		var view := npc.duplicate(true)
		view["score"] = int(round(float(int(npc.get("final_score", 0))) * (0.18 + progress * 0.82)))
		result.append(view)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("score", 0)) > int(b.get("score", 0)))
	return result

func get_fair_view(now: int = -1) -> Dictionary:
	if current_fair.is_empty():
		return {}
	var view := current_fair.duplicate(true)
	view["remaining_seconds"] = maxi(0, int(view.get("ends_at", _now(now))) - _now(now))
	view["points"] = total_points
	view["submissions"] = submissions
	view["submitted_by_good"] = submitted_by_good.duplicate(true)
	view["milestones"] = get_milestone_views()
	view["placement"] = get_placement(now)
	view["npc_scores"] = get_npc_scores(now)
	view["next_milestone"] = _next_milestone()
	return view

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	if not current_fair.is_empty():
		if int(current_fair.get("ends_at", 0)) <= int(current_fair.get("starts_at", 0)):
			errors.append("country fair has invalid timer")
		if String(current_fair.get("state", "")) not in ["active", "ended"]:
			errors.append("country fair has invalid state")
	for good_id: String in submitted_by_good:
		if not StepCityRuralCatalog.GOODS.has(good_id) or int(submitted_by_good[good_id]) < 0:
			errors.append("invalid submitted fair good %s" % good_id)
	for number: int in claimed_milestones:
		if number < 1 or number > MILESTONES.size():
			errors.append("invalid claimed fair milestone")
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"current_fair": current_fair.duplicate(true),
		"fair_history": fair_history.duplicate(true),
		"submitted_by_good": submitted_by_good.duplicate(true),
		"total_points": total_points,
		"submissions": submissions,
		"claimed_milestones": claimed_milestones.duplicate(),
		"announced_milestones": announced_milestones.duplicate(),
		"npc_scores": npc_scores.duplicate(true),
		"seed": seed,
		"sequence": sequence
	}

func restore(data: Dictionary, now: int = -1) -> Dictionary:
	current_fair = Dictionary(data.get("current_fair", {})).duplicate(true) if data.get("current_fair", {}) is Dictionary else {}
	fair_history = []
	for entry: Variant in data.get("fair_history", []):
		if entry is Dictionary:
			fair_history.append(Dictionary(entry).duplicate(true))
	submitted_by_good = Dictionary(data.get("submitted_by_good", {})).duplicate(true) if data.get("submitted_by_good", {}) is Dictionary else {}
	total_points = maxi(0, int(data.get("total_points", 0)))
	submissions = maxi(0, int(data.get("submissions", 0)))
	claimed_milestones = _int_array(data.get("claimed_milestones", []))
	announced_milestones = _int_array(data.get("announced_milestones", []))
	npc_scores = []
	for entry: Variant in data.get("npc_scores", []):
		if entry is Dictionary:
			npc_scores.append(Dictionary(entry).duplicate(true))
	seed = int(data.get("seed", 77123))
	sequence = maxi(0, int(data.get("sequence", fair_history.size())))
	if current_fair.is_empty():
		start_new_fair(now)
	poll(now)
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_fair_state", "errors": errors}
	fair_changed.emit()
	return {"ok": true}

func _select_theme(theme_id: String, now: int) -> Dictionary:
	if not theme_id.is_empty():
		for theme: Dictionary in THEMES:
			if String(theme.get("id", "")) == theme_id:
				return theme
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + now / FAIR_DURATION_SECONDS * 313 + sequence * 79
	return THEMES[rng.randi_range(0, THEMES.size() - 1)]

func _generate_npc_scores(now: int) -> void:
	npc_scores.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + now / 86400 * 101 + sequence * 997
	var names := NPC_NAMES.duplicate()
	for _index in 7:
		var name_index := rng.randi_range(0, names.size() - 1)
		var display_name := String(names[name_index])
		names.remove_at(name_index)
		npc_scores.append({"id": "npc-%s" % display_name.to_lower(), "name": display_name, "final_score": rng.randi_range(450, 4200), "is_simulated": true})

func _next_milestone() -> Dictionary:
	for index in MILESTONES.size():
		if total_points < int(MILESTONES[index].get("points", 0)):
			var view: Dictionary = MILESTONES[index].duplicate(true)
			view["number"] = index + 1
			view["remaining"] = int(view.get("points", 0)) - total_points
			return view
	return {}

func _primary_part(reward: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in ["coins", "strides", "city_xp"]:
		if int(reward.get(resource_id, 0)) > 0:
			result[resource_id] = int(reward[resource_id])
	return result

func _material_part(reward: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in reward:
		if resource_id not in ["coins", "strides", "city_xp", "farm_xp"] and int(reward[resource_id]) > 0:
			result[resource_id] = int(reward[resource_id])
	return result

func _int_array(value: Variant) -> Array[int]:
	var result: Array[int] = []
	if value is Array:
		for entry: Variant in value:
			result.append(int(entry))
	return result

func _now(value: int) -> int:
	return value if value >= 0 else int(Time.get_unix_time_from_system())

func _failure(reason: String, message: String, details: Dictionary = {}) -> Dictionary:
	var result := {"ok": false, "reason": reason, "message": message}
	for key: String in details:
		result[key] = details[key]
	return result
