class_name StepCityParcelMastery
extends RefCounted

## Per-parcel long-term progression driven by clearing, building, and visits.

signal mastery_points_added(plot_id: String, points: int, total: int)
signal mastery_tier_unlocked(plot_id: String, tier: int, reward: Dictionary)
signal mastery_reward_claimed(plot_id: String, tier: int)
signal state_changed

const SCHEMA_VERSION := 1
const POINT_RULES: Dictionary = {
	"obstacle_cleared": 8,
	"building_placed": 12,
	"building_upgraded": 10,
	"production_collected": 3,
	"friend_reaction": 5,
	"landmark_repaired": 60,
	"daily_visit": 2,
	"decoration_placed": 4,
	"road_connected": 6,
	"order_completed": 7
}

var points_by_plot: Dictionary = {}
var unlocked_tiers_by_plot: Dictionary = {}
var claimed_tiers_by_plot: Dictionary = {}
var metric_counts_by_plot: Dictionary = {}
var last_daily_visit_key: Dictionary = {}
var lifetime_points := 0
var lifetime_tiers_unlocked := 0
var history: Array[Dictionary] = []

func initialize() -> void:
	points_by_plot.clear()
	unlocked_tiers_by_plot.clear()
	claimed_tiers_by_plot.clear()
	metric_counts_by_plot.clear()
	last_daily_visit_key.clear()
	lifetime_points = 0
	lifetime_tiers_unlocked = 0
	history.clear()
	state_changed.emit()

func ensure_plot(plot_id: String) -> void:
	if not StepCityPlotCatalog.PLOTS.has(plot_id):
		return
	if not points_by_plot.has(plot_id):
		points_by_plot[plot_id] = 0
	if not unlocked_tiers_by_plot.has(plot_id):
		unlocked_tiers_by_plot[plot_id] = [0]
	if not claimed_tiers_by_plot.has(plot_id):
		claimed_tiers_by_plot[plot_id] = [0]
	if not metric_counts_by_plot.has(plot_id):
		metric_counts_by_plot[plot_id] = {}

func record_event(plot_id: String, metric: String, amount: int = 1, idempotency_key: String = "") -> Dictionary:
	if not StepCityPlotCatalog.PLOTS.has(plot_id):
		return _failure("unknown_plot", "That parcel does not exist.")
	if not POINT_RULES.has(metric):
		return _failure("unknown_metric", "That action does not award parcel mastery.")
	if amount <= 0:
		return _failure("invalid_amount", "Mastery event amount must be positive.")
	if not idempotency_key.is_empty() and _has_idempotency_key(idempotency_key):
		return {"ok": true, "duplicate": true, "points": 0}
	ensure_plot(plot_id)
	var metrics: Dictionary = metric_counts_by_plot[plot_id]
	metrics[metric] = int(metrics.get(metric, 0)) + amount
	metric_counts_by_plot[plot_id] = metrics
	var points := int(POINT_RULES[metric]) * amount
	return add_points(plot_id, points, metric, idempotency_key)

func record_daily_visit(plot_id: String, day_key: String) -> Dictionary:
	if String(last_daily_visit_key.get(plot_id, "")) == day_key:
		return {"ok": true, "duplicate": true, "points": 0}
	last_daily_visit_key[plot_id] = day_key
	return record_event(plot_id, "daily_visit", 1, "visit:%s:%s" % [plot_id, day_key])

func add_points(plot_id: String, points: int, reason: String, idempotency_key: String = "") -> Dictionary:
	if not StepCityPlotCatalog.PLOTS.has(plot_id):
		return _failure("unknown_plot", "That parcel does not exist.")
	if points <= 0:
		return _failure("invalid_points", "Mastery points must be positive.")
	if not idempotency_key.is_empty() and _has_idempotency_key(idempotency_key):
		return {"ok": true, "duplicate": true, "points": 0}
	ensure_plot(plot_id)
	var previous := int(points_by_plot.get(plot_id, 0))
	var next := clampi(previous + points, 0, 1000000)
	var accepted := next - previous
	points_by_plot[plot_id] = next
	lifetime_points += accepted
	var new_tiers: Array[int] = []
	var unlocked: Array = unlocked_tiers_by_plot[plot_id]
	for tier: Dictionary in StepCityExpansionContent.MASTERY_TIERS:
		var tier_number := int(tier.get("tier", 0))
		if next >= int(tier.get("points", 0)) and tier_number not in unlocked:
			unlocked.append(tier_number)
			new_tiers.append(tier_number)
			lifetime_tiers_unlocked += 1
			mastery_tier_unlocked.emit(plot_id, tier_number, Dictionary(tier.get("reward", {})).duplicate(true))
	unlocked_tiers_by_plot[plot_id] = unlocked
	var record := {
		"type": "mastery_points_added",
		"plot_id": plot_id,
		"points": accepted,
		"total": next,
		"reason": reason,
		"idempotency_key": idempotency_key,
		"new_tiers": new_tiers,
		"at": int(Time.get_unix_time_from_system())
	}
	history.append(record)
	if history.size() > 200:
		history.pop_front()
	mastery_points_added.emit(plot_id, accepted, next)
	state_changed.emit()
	return {"ok": true, "points": accepted, "total": next, "new_tiers": new_tiers}

func get_points(plot_id: String) -> int:
	return int(points_by_plot.get(plot_id, 0))

func get_tier(plot_id: String) -> int:
	return int(StepCityExpansionContent.mastery_tier_for_points(get_points(plot_id)).get("tier", 0))

func get_view(plot_id: String) -> Dictionary:
	ensure_plot(plot_id)
	var points := get_points(plot_id)
	var current := StepCityExpansionContent.mastery_tier_for_points(points)
	var next := StepCityExpansionContent.next_mastery_tier(points)
	var current_threshold := int(current.get("points", 0))
	var next_threshold := int(next.get("points", current_threshold))
	var progress := 1.0
	if not next.is_empty() and next_threshold > current_threshold:
		progress = clampf(float(points - current_threshold) / float(next_threshold - current_threshold), 0.0, 1.0)
	var claimable: Array[Dictionary] = []
	for tier_number: int in unlocked_tiers_by_plot.get(plot_id, []):
		if tier_number in claimed_tiers_by_plot.get(plot_id, []):
			continue
		var definition := _tier_definition(tier_number)
		if not definition.is_empty() and not Dictionary(definition.get("reward", {})).is_empty():
			claimable.append(definition)
	return {
		"plot_id": plot_id,
		"points": points,
		"tier": int(current.get("tier", 0)),
		"tier_name": String(current.get("name", "New Ground")),
		"tier_icon": String(current.get("icon", "map")),
		"current_threshold": current_threshold,
		"next_tier": next,
		"progress": progress,
		"unlocked_tiers": Array(unlocked_tiers_by_plot.get(plot_id, [])).duplicate(),
		"claimed_tiers": Array(claimed_tiers_by_plot.get(plot_id, [])).duplicate(),
		"claimable": claimable,
		"metrics": Dictionary(metric_counts_by_plot.get(plot_id, {})).duplicate(true)
	}

func claim_reward(plot_id: String, tier_number: int, expansion: StepCityPlotExpansion) -> Dictionary:
	ensure_plot(plot_id)
	if tier_number not in unlocked_tiers_by_plot[plot_id]:
		return _failure("tier_locked", "That parcel mastery tier is still locked.")
	if tier_number in claimed_tiers_by_plot[plot_id]:
		return _failure("already_claimed", "That mastery reward was already claimed.")
	var definition := _tier_definition(tier_number)
	if definition.is_empty():
		return _failure("unknown_tier", "That mastery tier does not exist.")
	var reward: Dictionary = definition.get("reward", {})
	var material_reward: Dictionary = {}
	var primary_reward: Dictionary = {}
	for resource_id: String in reward:
		if resource_id in StepCityPlotExpansion.MATERIAL_IDS:
			material_reward[resource_id] = int(reward[resource_id])
		elif resource_id in ["coins", "strides", "city_xp"]:
			primary_reward[resource_id] = int(reward[resource_id])
	if expansion != null:
		expansion.grant_materials(material_reward, "parcel_mastery", "mastery:%s:%d" % [plot_id, tier_number])
	var claimed: Array = claimed_tiers_by_plot[plot_id]
	claimed.append(tier_number)
	claimed_tiers_by_plot[plot_id] = claimed
	history.append({"type": "mastery_reward_claimed", "plot_id": plot_id, "tier": tier_number, "at": int(Time.get_unix_time_from_system())})
	mastery_reward_claimed.emit(plot_id, tier_number)
	state_changed.emit()
	return {"ok": true, "plot_id": plot_id, "tier": tier_number, "reward": reward, "material_reward": material_reward, "primary_reward": primary_reward}

func get_valley_summary(unlocked_plot_ids: Array[String]) -> Dictionary:
	var total_points := 0
	var total_tiers := 0
	var mastered_plots := 0
	var highest_plot := ""
	var highest_points := -1
	for plot_id: String in unlocked_plot_ids:
		var points := get_points(plot_id)
		total_points += points
		total_tiers += get_tier(plot_id)
		if get_tier(plot_id) >= 5:
			mastered_plots += 1
		if points > highest_points:
			highest_points = points
			highest_plot = plot_id
	return {
		"total_points": total_points,
		"average_points": float(total_points) / float(maxi(1, unlocked_plot_ids.size())),
		"total_tiers": total_tiers,
		"mastered_plots": mastered_plots,
		"unlocked_plots": unlocked_plot_ids.size(),
		"highest_plot": highest_plot,
		"highest_points": maxi(0, highest_points),
		"lifetime_points": lifetime_points,
		"lifetime_tiers_unlocked": lifetime_tiers_unlocked
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	for plot_id: String in points_by_plot:
		if not StepCityPlotCatalog.PLOTS.has(plot_id):
			errors.append("mastery references unknown plot %s" % plot_id)
		if int(points_by_plot[plot_id]) < 0:
			errors.append("mastery points are negative for %s" % plot_id)
	for plot_id: String in unlocked_tiers_by_plot:
		for tier_number: int in unlocked_tiers_by_plot[plot_id]:
			if _tier_definition(tier_number).is_empty():
				errors.append("unknown mastery tier %d for %s" % [tier_number, plot_id])
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"points_by_plot": points_by_plot.duplicate(true),
		"unlocked_tiers_by_plot": unlocked_tiers_by_plot.duplicate(true),
		"claimed_tiers_by_plot": claimed_tiers_by_plot.duplicate(true),
		"metric_counts_by_plot": metric_counts_by_plot.duplicate(true),
		"last_daily_visit_key": last_daily_visit_key.duplicate(true),
		"lifetime_points": lifetime_points,
		"lifetime_tiers_unlocked": lifetime_tiers_unlocked,
		"history": history.duplicate(true)
	}

func restore(data: Dictionary) -> Dictionary:
	if data.is_empty():
		initialize()
		return {"ok": true, "initialized": true}
	points_by_plot = _dict(data.get("points_by_plot", {}))
	unlocked_tiers_by_plot = _dict(data.get("unlocked_tiers_by_plot", {}))
	claimed_tiers_by_plot = _dict(data.get("claimed_tiers_by_plot", {}))
	metric_counts_by_plot = _dict(data.get("metric_counts_by_plot", {}))
	last_daily_visit_key = _dict(data.get("last_daily_visit_key", {}))
	lifetime_points = maxi(0, int(data.get("lifetime_points", 0)))
	lifetime_tiers_unlocked = maxi(0, int(data.get("lifetime_tiers_unlocked", 0)))
	history.clear()
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	if history.size() > 200:
		history = history.slice(history.size() - 200, history.size())
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_mastery_state", "errors": errors}
	state_changed.emit()
	return {"ok": true}

func _tier_definition(tier_number: int) -> Dictionary:
	for tier: Dictionary in StepCityExpansionContent.MASTERY_TIERS:
		if int(tier.get("tier", -1)) == tier_number:
			return tier.duplicate(true)
	return {}

func _has_idempotency_key(key: String) -> bool:
	for entry: Dictionary in history:
		if String(entry.get("idempotency_key", "")) == key:
			return true
	return false

func _dict(value: Variant) -> Dictionary:
	return Dictionary(value).duplicate(true) if value is Dictionary else {}

func _failure(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}
