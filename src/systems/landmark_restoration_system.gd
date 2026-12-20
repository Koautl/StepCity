class_name StepCityLandmarks
extends RefCounted

## Repairable signature landmark in every parcel.

signal restoration_started(plot_id: String, ends_at: int)
signal restoration_ready(plot_id: String)
signal landmark_restored(plot_id: String, landmark_id: String)
signal state_changed

const SCHEMA_VERSION := 1

var restored_plots: Array[String] = []
var restored_at: Dictionary = {}
var active_repairs: Dictionary = {}
var ready_announcements: Array[String] = []
var repair_history: Array[Dictionary] = []
var lifetime_landmarks_restored := 0

func initialize() -> void:
	restored_plots.clear()
	restored_at.clear()
	active_repairs.clear()
	ready_announcements.clear()
	repair_history.clear()
	lifetime_landmarks_restored = 0
	for plot_id: String in StepCityPlotCatalog.STARTER_PLOTS:
		var landmark := StepCityExpansionContent.get_landmark(plot_id)
		if int(landmark.get("repair_seconds", 0)) <= 0:
			restored_plots.append(plot_id)
			restored_at[plot_id] = 0
	state_changed.emit()

func is_restored(plot_id: String) -> bool:
	return plot_id in restored_plots

func get_state(plot_id: String, now: int = -1) -> String:
	if not StepCityExpansionContent.LANDMARKS.has(plot_id):
		return "unknown"
	if plot_id in restored_plots:
		return "restored"
	if active_repairs.has(plot_id):
		return "ready" if _now(now) >= int(active_repairs[plot_id].get("ends_at", 0)) else "repairing"
	return "damaged"

func get_view(plot_id: String, now: int = -1) -> Dictionary:
	var landmark := StepCityExpansionContent.get_landmark(plot_id)
	if landmark.is_empty():
		return {}
	landmark["plot_id"] = plot_id
	landmark["state"] = get_state(plot_id, now)
	landmark["restored_at"] = int(restored_at.get(plot_id, 0))
	if active_repairs.has(plot_id):
		landmark["repair"] = get_repair_view(plot_id, now)
	return landmark

func evaluate_start(plot_id: String, unlocked_plot_ids: Array[String], context: Dictionary, expansion: StepCityPlotExpansion) -> Dictionary:
	if not StepCityExpansionContent.LANDMARKS.has(plot_id):
		return _failure("unknown_landmark", "That parcel has no landmark.")
	if plot_id not in unlocked_plot_ids:
		return _failure("plot_locked", "Unlock the parcel before restoring its landmark.")
	if plot_id in restored_plots:
		return _failure("already_restored", "This landmark is already restored.")
	if active_repairs.has(plot_id):
		return _failure("repair_active", "A landmark crew is already working here.")
	var landmark := StepCityExpansionContent.get_landmark(plot_id)
	var cost: Dictionary = landmark.get("repair_cost", {})
	var missing: Dictionary = {}
	for resource_id: String in cost:
		var current := int(context.get(resource_id, 0)) if resource_id in ["coins", "strides"] else expansion.get_inventory_balance(resource_id)
		var required := int(cost[resource_id])
		if current < required:
			missing[resource_id] = {"required": required, "current": current, "missing": required - current}
	if not missing.is_empty():
		return {"ok": false, "reason": "missing_resources", "missing": missing, "cost": cost}
	return {
		"ok": true,
		"plot_id": plot_id,
		"landmark_id": landmark.get("id", ""),
		"duration_seconds": int(landmark.get("repair_seconds", 0)),
		"material_cost": _material_part(cost),
		"primary_cost": _primary_part(cost)
	}

func start(plot_id: String, unlocked_plot_ids: Array[String], context: Dictionary, expansion: StepCityPlotExpansion, now: int = -1) -> Dictionary:
	var evaluation := evaluate_start(plot_id, unlocked_plot_ids, context, expansion)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var current_time := _now(now)
	var material_cost: Dictionary = evaluation.get("material_cost", {})
	var spend := expansion.consume_materials(material_cost, "landmark:%s" % plot_id, current_time)
	if not bool(spend.get("ok", false)):
		return spend
	var duration := maxi(1, int(evaluation.get("duration_seconds", 1)))
	active_repairs[plot_id] = {
		"plot_id": plot_id,
		"started_at": current_time,
		"ends_at": current_time + duration,
		"duration_seconds": duration,
		"material_cost": material_cost.duplicate(true),
		"primary_cost": Dictionary(evaluation.get("primary_cost", {})).duplicate(true)
	}
	repair_history.append({"type": "started", "plot_id": plot_id, "at": current_time})
	restoration_started.emit(plot_id, current_time + duration)
	state_changed.emit()
	return {"ok": true, "plot_id": plot_id, "ends_at": current_time + duration, "primary_cost": evaluation.get("primary_cost", {})}

func get_repair_view(plot_id: String, now: int = -1) -> Dictionary:
	if not active_repairs.has(plot_id):
		return {}
	var current_time := _now(now)
	var repair: Dictionary = active_repairs[plot_id].duplicate(true)
	var started := int(repair.get("started_at", current_time))
	var ends := int(repair.get("ends_at", current_time))
	var duration := maxi(1, ends - started)
	var remaining := maxi(0, ends - current_time)
	repair["remaining_seconds"] = remaining
	repair["progress"] = clampf(1.0 - float(remaining) / float(duration), 0.0, 1.0)
	repair["ready"] = remaining <= 0
	repair["rush_stride_cost"] = rush_cost(plot_id, current_time)
	return repair

func poll(now: int = -1) -> Array[String]:
	var current_time := _now(now)
	var ready: Array[String] = []
	for plot_id: String in active_repairs:
		if current_time >= int(active_repairs[plot_id].get("ends_at", 0)):
			ready.append(plot_id)
			if plot_id not in ready_announcements:
				ready_announcements.append(plot_id)
				restoration_ready.emit(plot_id)
	return ready

func claim(plot_id: String, expansion: StepCityPlotExpansion, now: int = -1) -> Dictionary:
	if not active_repairs.has(plot_id):
		return _failure("repair_not_found", "No landmark repair is active here.")
	var current_time := _now(now)
	if current_time < int(active_repairs[plot_id].get("ends_at", 0)):
		return {"ok": false, "reason": "repair_not_ready", "remaining_seconds": int(active_repairs[plot_id].get("ends_at", 0)) - current_time}
	var landmark := StepCityExpansionContent.get_landmark(plot_id)
	var reward: Dictionary = landmark.get("reward", {})
	var material_reward := _material_part(reward)
	expansion.grant_materials(material_reward, "landmark_restored", "landmark:%s" % plot_id, current_time)
	active_repairs.erase(plot_id)
	ready_announcements.erase(plot_id)
	restored_plots.append(plot_id)
	restored_at[plot_id] = current_time
	lifetime_landmarks_restored += 1
	repair_history.append({"type": "restored", "plot_id": plot_id, "at": current_time, "reward": reward})
	if repair_history.size() > 100:
		repair_history.pop_front()
	landmark_restored.emit(plot_id, String(landmark.get("id", "")))
	state_changed.emit()
	return {
		"ok": true,
		"plot_id": plot_id,
		"landmark_id": landmark.get("id", ""),
		"reward": reward.duplicate(true),
		"material_reward": material_reward,
		"primary_reward": _primary_part(reward),
		"bonus": Dictionary(landmark.get("bonus", {})).duplicate(true)
	}

func rush(plot_id: String, available_strides: int, expansion: StepCityPlotExpansion, now: int = -1) -> Dictionary:
	if not active_repairs.has(plot_id):
		return _failure("repair_not_found", "No landmark repair is active here.")
	var current_time := _now(now)
	var cost := rush_cost(plot_id, current_time)
	if available_strides < cost:
		return {"ok": false, "reason": "not_enough_strides", "primary_cost": {"strides": cost}}
	active_repairs[plot_id]["ends_at"] = current_time
	var result := claim(plot_id, expansion, current_time)
	result["primary_cost"] = {"strides": cost}
	return result

func rush_cost(plot_id: String, now: int = -1) -> int:
	if not active_repairs.has(plot_id):
		return 0
	var remaining := maxi(0, int(active_repairs[plot_id].get("ends_at", 0)) - _now(now))
	return clampi(int(ceil(float(remaining) / 180.0)), 1, 180) if remaining > 0 else 0

func combined_bonuses() -> Dictionary:
	var result: Dictionary = {}
	for plot_id: String in restored_plots:
		var bonus: Dictionary = StepCityExpansionContent.get_landmark(plot_id).get("bonus", {})
		for bonus_id: String in bonus:
			var value := float(bonus[bonus_id])
			if bonus_id.ends_with("_multiplier"):
				result[bonus_id] = float(result.get(bonus_id, 1.0)) * value
			else:
				result[bonus_id] = float(result.get(bonus_id, 0.0)) + value
	return result

func valley_landmark_view(unlocked_plot_ids: Array[String], now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for plot_id: String in StepCityPlotCatalog.get_plot_ids():
		var view := get_view(plot_id, now)
		view["plot_unlocked"] = plot_id in unlocked_plot_ids
		result.append(view)
	return result

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "restored_plots": restored_plots.duplicate(), "restored_at": restored_at.duplicate(true), "active_repairs": active_repairs.duplicate(true), "ready_announcements": ready_announcements.duplicate(), "repair_history": repair_history.duplicate(true), "lifetime_landmarks_restored": lifetime_landmarks_restored}

func restore(data: Dictionary) -> Dictionary:
	if data.is_empty():
		initialize()
		return {"ok": true, "initialized": true}
	restored_plots = _valid_plot_array(data.get("restored_plots", []))
	restored_at = Dictionary(data.get("restored_at", {})).duplicate(true) if data.get("restored_at", {}) is Dictionary else {}
	active_repairs = Dictionary(data.get("active_repairs", {})).duplicate(true) if data.get("active_repairs", {}) is Dictionary else {}
	ready_announcements = _valid_plot_array(data.get("ready_announcements", []))
	repair_history.clear()
	for entry: Variant in data.get("repair_history", []):
		if entry is Dictionary:
			repair_history.append(Dictionary(entry).duplicate(true))
	lifetime_landmarks_restored = maxi(0, int(data.get("lifetime_landmarks_restored", restored_plots.size())))
	poll()
	state_changed.emit()
	return {"ok": true}

func _valid_plot_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item: Variant in value:
			var plot_id := String(item)
			if StepCityExpansionContent.LANDMARKS.has(plot_id):
				result.append(plot_id)
	return result

func _material_part(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in values:
		if resource_id in StepCityPlotExpansion.MATERIAL_IDS:
			result[resource_id] = int(values[resource_id])
	return result

func _primary_part(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in ["coins", "strides", "city_xp"]:
		if int(values.get(resource_id, 0)) > 0:
			result[resource_id] = int(values[resource_id])
	return result

func _failure(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}

func _now(value: int) -> int:
	return value if value >= 0 else int(Time.get_unix_time_from_system())
