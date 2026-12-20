class_name StepCityParcelObstacles
extends RefCounted

## Deterministic obstacle generation and clearing for unlocked parcels.

signal parcel_seeded(plot_id: String, obstacle_count: int)
signal clearing_started(obstacle_id: String, ends_at: int)
signal clearing_ready(obstacle_id: String)
signal obstacle_cleared(obstacle_id: String, reward: Dictionary)
signal obstacle_moved(obstacle_id: String, cell: Vector2i)
signal state_changed

const SCHEMA_VERSION := 1
const MAX_OBSTACLES_PER_PLOT := 9
const MAX_HISTORY := 200

var world_seed := 925771
var obstacles: Dictionary = {}
var plot_obstacle_ids: Dictionary = {}
var seeded_plots: Array[String] = []
var active_clearing: Dictionary = {}
var announced_ready: Array[String] = []
var cleared_obstacle_ids: Array[String] = []
var history: Array[Dictionary] = []
var lifetime_obstacles_cleared := 0
var lifetime_clear_seconds := 0
var lifetime_tools_spent: Dictionary = {}
var _serial := 0

func initialize(seed_value: int = 925771) -> void:
	world_seed = absi(seed_value) if seed_value != 0 else 925771
	obstacles.clear()
	plot_obstacle_ids.clear()
	seeded_plots.clear()
	active_clearing.clear()
	announced_ready.clear()
	cleared_obstacle_ids.clear()
	history.clear()
	lifetime_obstacles_cleared = 0
	lifetime_clear_seconds = 0
	lifetime_tools_spent.clear()
	_serial = 0
	state_changed.emit()

func seed_plot(plot_id: String, occupied_cells: Dictionary = {}, mastery_tier: int = 0) -> Dictionary:
	if not StepCityPlotCatalog.PLOTS.has(plot_id):
		return _failure("unknown_plot", "That parcel does not exist.")
	if plot_id in seeded_plots:
		return {"ok": true, "duplicate": true, "obstacles": get_plot_obstacles(plot_id)}
	var plot := StepCityPlotCatalog.get_plot(plot_id)
	var bounds: Rect2i = plot.get("bounds", Rect2i())
	var biome_id := String(plot.get("biome", "village"))
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed ^ plot_id.hash()
	var target_count := _target_obstacle_count(plot, rng)
	var generated: Array[Dictionary] = []
	var reserved := occupied_cells.duplicate(true)
	var attempts := 0
	while generated.size() < target_count and attempts < 120:
		attempts += 1
		var obstacle_id := StepCityExpansionContent.pick_obstacle(biome_id, rng.randi(), mastery_tier)
		var definition := StepCityExpansionContent.get_obstacle(obstacle_id)
		if definition.is_empty():
			continue
		var footprint: Vector2i = definition.get("footprint", Vector2i.ONE)
		var max_x := bounds.end.x - footprint.x
		var max_y := bounds.end.y - footprint.y
		if max_x < bounds.position.x or max_y < bounds.position.y:
			continue
		var cell := Vector2i(rng.randi_range(bounds.position.x, max_x), rng.randi_range(bounds.position.y, max_y))
		if not _cells_are_free(cell, footprint, reserved):
			continue
		_serial += 1
		var instance_id := "obstacle-%s-%03d" % [plot_id, _serial]
		var instance := {
			"id": instance_id,
			"catalog_id": obstacle_id,
			"plot_id": plot_id,
			"x": cell.x,
			"y": cell.y,
			"rotation": rng.randi_range(0, 3),
			"variant": rng.randi_range(0, 7),
			"created_at": int(Time.get_unix_time_from_system()),
			"state": "idle"
		}
		obstacles[instance_id] = instance
		generated.append(instance.duplicate(true))
		_mark_reserved(cell, footprint, reserved)
	seeded_plots.append(plot_id)
	plot_obstacle_ids[plot_id] = _ids_from_views(generated)
	_record("plot_seeded", {"plot_id": plot_id, "count": generated.size()})
	parcel_seeded.emit(plot_id, generated.size())
	state_changed.emit()
	return {"ok": true, "plot_id": plot_id, "obstacles": generated}

func seed_unlocked_plots(unlocked_plot_ids: Array[String], occupied_cells: Dictionary = {}, mastery_by_plot: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for plot_id: String in unlocked_plot_ids:
		if plot_id in StepCityPlotCatalog.STARTER_PLOTS:
			continue
		result.append(seed_plot(plot_id, occupied_cells, int(mastery_by_plot.get(plot_id, 0))))
	return result

func get_obstacle(instance_id: String) -> Dictionary:
	return Dictionary(obstacles.get(instance_id, {})).duplicate(true)

func get_obstacle_view(instance_id: String, now: int = -1) -> Dictionary:
	var instance := get_obstacle(instance_id)
	if instance.is_empty():
		return {}
	var definition := StepCityExpansionContent.get_obstacle(String(instance.get("catalog_id", "")))
	for key: String in definition:
		if not instance.has(key):
			instance[key] = definition[key]
	instance["state"] = get_obstacle_state(instance_id, now)
	instance["clearing"] = get_clearing_view(instance_id, now)
	return instance

func get_plot_obstacles(plot_id: String, include_cleared: bool = false, now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for instance_id: String in plot_obstacle_ids.get(plot_id, []):
		if not obstacles.has(instance_id):
			continue
		if not include_cleared and instance_id in cleared_obstacle_ids:
			continue
		result.append(get_obstacle_view(instance_id, now))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("x", 0)) + int(a.get("y", 0)) < int(b.get("x", 0)) + int(b.get("y", 0))
	)
	return result

func get_all_active_obstacles(now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for instance_id: String in obstacles:
		if instance_id not in cleared_obstacle_ids:
			result.append(get_obstacle_view(instance_id, now))
	return result

func obstacle_at_cell(cell: Vector2i) -> String:
	for instance_id: String in obstacles:
		if instance_id in cleared_obstacle_ids:
			continue
		var instance: Dictionary = obstacles[instance_id]
		var definition := StepCityExpansionContent.get_obstacle(String(instance.get("catalog_id", "")))
		var footprint: Vector2i = definition.get("footprint", Vector2i.ONE)
		var position := Vector2i(int(instance.get("x", 0)), int(instance.get("y", 0)))
		if Rect2i(position, footprint).has_point(cell):
			return instance_id
	return ""

func occupied_cell_keys() -> Dictionary:
	var result: Dictionary = {}
	for instance_id: String in obstacles:
		if instance_id in cleared_obstacle_ids:
			continue
		var instance: Dictionary = obstacles[instance_id]
		var definition := StepCityExpansionContent.get_obstacle(String(instance.get("catalog_id", "")))
		var footprint: Vector2i = definition.get("footprint", Vector2i.ONE)
		_mark_reserved(Vector2i(int(instance.get("x", 0)), int(instance.get("y", 0))), footprint, result)
	return result

func get_obstacle_state(instance_id: String, now: int = -1) -> String:
	if not obstacles.has(instance_id):
		return "unknown"
	if instance_id in cleared_obstacle_ids:
		return "cleared"
	if active_clearing.has(instance_id):
		return "ready" if _now(now) >= int(active_clearing[instance_id].get("ends_at", 0)) else "clearing"
	return "idle"

func evaluate_clear(instance_id: String, material_inventory: Dictionary, primary_balances: Dictionary = {}) -> Dictionary:
	if not obstacles.has(instance_id):
		return _failure("unknown_obstacle", "That obstacle is no longer here.")
	if instance_id in cleared_obstacle_ids:
		return _failure("already_cleared", "That space has already been cleared.")
	if active_clearing.has(instance_id):
		return _failure("clearing_active", "A clearing crew is already working here.")
	var instance: Dictionary = obstacles[instance_id]
	var definition := StepCityExpansionContent.get_obstacle(String(instance.get("catalog_id", "")))
	var cost: Dictionary = definition.get("clear_cost", {})
	var missing: Dictionary = {}
	for resource_id: String in cost:
		var source := primary_balances if resource_id in ["coins", "strides"] else material_inventory
		var required := int(cost[resource_id])
		var current := int(source.get(resource_id, 0))
		if current < required:
			missing[resource_id] = {"required": required, "current": current, "missing": required - current}
	if not missing.is_empty():
		return {"ok": false, "reason": "missing_resources", "missing": missing, "cost": cost.duplicate(true)}
	return {
		"ok": true,
		"instance_id": instance_id,
		"cost": cost.duplicate(true),
		"material_cost": _material_part(cost),
		"primary_cost": _primary_part(cost),
		"duration_seconds": int(definition.get("clear_seconds", 0)),
		"reward": Dictionary(definition.get("reward", {})).duplicate(true)
	}

func begin_clear(instance_id: String, expansion: StepCityPlotExpansion, primary_balances: Dictionary = {}, now: int = -1) -> Dictionary:
	if expansion == null:
		return _failure("expansion_required", "Expansion inventory is unavailable.")
	var current_time := _now(now)
	var evaluation := evaluate_clear(instance_id, expansion.inventory, primary_balances)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var material_cost: Dictionary = evaluation.get("material_cost", {})
	var spend := expansion.consume_materials(material_cost, "clear_obstacle:%s" % instance_id, current_time)
	if not bool(spend.get("ok", false)):
		return spend
	for resource_id: String in material_cost:
		lifetime_tools_spent[resource_id] = int(lifetime_tools_spent.get(resource_id, 0)) + int(material_cost[resource_id])
	var duration := maxi(1, int(evaluation.get("duration_seconds", 1)))
	active_clearing[instance_id] = {
		"instance_id": instance_id,
		"started_at": current_time,
		"ends_at": current_time + duration,
		"duration_seconds": duration,
		"material_cost": material_cost.duplicate(true),
		"primary_cost": Dictionary(evaluation.get("primary_cost", {})).duplicate(true)
	}
	obstacles[instance_id]["state"] = "clearing"
	_record("clearing_started", {"instance_id": instance_id, "ends_at": current_time + duration})
	clearing_started.emit(instance_id, current_time + duration)
	state_changed.emit()
	return {
		"ok": true,
		"action": "clearing_started",
		"instance_id": instance_id,
		"ends_at": current_time + duration,
		"primary_cost": evaluation.get("primary_cost", {})
	}

func get_clearing_view(instance_id: String, now: int = -1) -> Dictionary:
	if not active_clearing.has(instance_id):
		return {}
	var current_time := _now(now)
	var clearing: Dictionary = active_clearing[instance_id].duplicate(true)
	var started := int(clearing.get("started_at", current_time))
	var ends := int(clearing.get("ends_at", current_time))
	var duration := maxi(1, ends - started)
	var remaining := maxi(0, ends - current_time)
	clearing["remaining_seconds"] = remaining
	clearing["progress"] = clampf(1.0 - float(remaining) / float(duration), 0.0, 1.0)
	clearing["ready"] = remaining <= 0
	clearing["rush_stride_cost"] = rush_cost(instance_id, current_time)
	return clearing

func poll(now: int = -1) -> Array[String]:
	var current_time := _now(now)
	var ready: Array[String] = []
	for instance_id: String in active_clearing:
		if current_time >= int(active_clearing[instance_id].get("ends_at", 0)):
			ready.append(instance_id)
			if instance_id not in announced_ready:
				announced_ready.append(instance_id)
				clearing_ready.emit(instance_id)
	return ready

func claim_clear(instance_id: String, expansion: StepCityPlotExpansion, now: int = -1) -> Dictionary:
	if not active_clearing.has(instance_id):
		return _failure("clearing_not_found", "No clearing job is active here.")
	var current_time := _now(now)
	if current_time < int(active_clearing[instance_id].get("ends_at", 0)):
		return {
			"ok": false,
			"reason": "clearing_not_ready",
			"remaining_seconds": int(active_clearing[instance_id].get("ends_at", 0)) - current_time,
			"rush_stride_cost": rush_cost(instance_id, current_time)
		}
	var instance: Dictionary = obstacles.get(instance_id, {})
	var definition := StepCityExpansionContent.get_obstacle(String(instance.get("catalog_id", "")))
	var reward: Dictionary = definition.get("reward", {})
	var material_reward := _material_part(reward)
	if expansion != null:
		expansion.grant_materials(material_reward, "obstacle_cleared", "obstacle:%s" % instance_id, current_time)
	var clearing: Dictionary = active_clearing[instance_id]
	lifetime_clear_seconds += int(clearing.get("duration_seconds", 0))
	lifetime_obstacles_cleared += 1
	active_clearing.erase(instance_id)
	announced_ready.erase(instance_id)
	cleared_obstacle_ids.append(instance_id)
	obstacles[instance_id]["state"] = "cleared"
	obstacles[instance_id]["cleared_at"] = current_time
	_record("obstacle_cleared", {"instance_id": instance_id, "reward": reward})
	obstacle_cleared.emit(instance_id, reward)
	state_changed.emit()
	return {
		"ok": true,
		"action": "obstacle_cleared",
		"instance_id": instance_id,
		"plot_id": instance.get("plot_id", ""),
		"reward": reward.duplicate(true),
		"material_reward": material_reward,
		"primary_reward": _primary_part(reward),
		"mastery_points": _mastery_points_for(definition)
	}

func rush_clear(instance_id: String, available_strides: int, expansion: StepCityPlotExpansion, now: int = -1) -> Dictionary:
	if not active_clearing.has(instance_id):
		return _failure("clearing_not_found", "No clearing job is active here.")
	var current_time := _now(now)
	var cost := rush_cost(instance_id, current_time)
	if available_strides < cost:
		return {"ok": false, "reason": "not_enough_strides", "primary_cost": {"strides": cost}}
	active_clearing[instance_id]["ends_at"] = current_time
	_record("clearing_rushed", {"instance_id": instance_id, "stride_cost": cost})
	var result := claim_clear(instance_id, expansion, current_time)
	result["primary_cost"] = {"strides": cost}
	return result

func rush_cost(instance_id: String, now: int = -1) -> int:
	if not active_clearing.has(instance_id):
		return 0
	var remaining := maxi(0, int(active_clearing[instance_id].get("ends_at", 0)) - _now(now))
	return clampi(int(ceil(float(remaining) / 120.0)), 1, 90) if remaining > 0 else 0

func cancel_clear(instance_id: String, expansion: StepCityPlotExpansion, now: int = -1) -> Dictionary:
	if not active_clearing.has(instance_id):
		return _failure("clearing_not_found", "No clearing job is active here.")
	var clearing: Dictionary = active_clearing[instance_id]
	var refund: Dictionary = {}
	for resource_id: String in Dictionary(clearing.get("material_cost", {})):
		refund[resource_id] = int(clearing["material_cost"][resource_id])
	if expansion != null:
		expansion.grant_materials(refund, "obstacle_clear_cancelled", "", _now(now))
	active_clearing.erase(instance_id)
	announced_ready.erase(instance_id)
	obstacles[instance_id]["state"] = "idle"
	_record("clearing_cancelled", {"instance_id": instance_id, "refund": refund})
	state_changed.emit()
	return {"ok": true, "instance_id": instance_id, "material_refund": refund}

func move_obstacle(instance_id: String, target_cell: Vector2i, unlocked_cells: Dictionary, blocked_cells: Dictionary = {}) -> Dictionary:
	if not obstacles.has(instance_id):
		return _failure("unknown_obstacle", "That obstacle is no longer here.")
	if instance_id in cleared_obstacle_ids:
		return _failure("already_cleared", "A cleared obstacle cannot be moved.")
	if active_clearing.has(instance_id):
		return _failure("clearing_active", "Wait for the clearing job to finish.")
	var instance: Dictionary = obstacles[instance_id]
	var plot_id := String(instance.get("plot_id", ""))
	var plot := StepCityPlotCatalog.get_plot(plot_id)
	var bounds: Rect2i = plot.get("bounds", Rect2i())
	var definition := StepCityExpansionContent.get_obstacle(String(instance.get("catalog_id", "")))
	var footprint: Vector2i = definition.get("footprint", Vector2i.ONE)
	if not bounds.encloses(Rect2i(target_cell, footprint)):
		return _failure("outside_plot", "Obstacles must stay inside their original parcel.")
	for x_offset in footprint.x:
		for y_offset in footprint.y:
			var cell := target_cell + Vector2i(x_offset, y_offset)
			var key := _cell_key(cell)
			if not unlocked_cells.is_empty() and not unlocked_cells.has(key):
				return _failure("locked_cell", "That cell is not unlocked.")
			if blocked_cells.has(key):
				return _failure("blocked_cell", "Another object is already there.")
			var other_id := obstacle_at_cell(cell)
			if not other_id.is_empty() and other_id != instance_id:
				return _failure("obstacle_overlap", "Another obstacle is already there.")
	instance["x"] = target_cell.x
	instance["y"] = target_cell.y
	obstacles[instance_id] = instance
	_record("obstacle_moved", {"instance_id": instance_id, "cell": [target_cell.x, target_cell.y]})
	obstacle_moved.emit(instance_id, target_cell)
	state_changed.emit()
	return {"ok": true, "instance_id": instance_id, "cell": target_cell}

func plot_progress(plot_id: String) -> Dictionary:
	var ids: Array = plot_obstacle_ids.get(plot_id, [])
	var cleared := 0
	var active := 0
	for instance_id: String in ids:
		if instance_id in cleared_obstacle_ids:
			cleared += 1
		elif active_clearing.has(instance_id):
			active += 1
	return {
		"plot_id": plot_id,
		"seeded": plot_id in seeded_plots,
		"total": ids.size(),
		"cleared": cleared,
		"remaining": maxi(0, ids.size() - cleared),
		"active": active,
		"ratio": float(cleared) / float(maxi(1, ids.size())),
		"complete": not ids.is_empty() and cleared >= ids.size()
	}

func global_progress() -> Dictionary:
	var total := obstacles.size()
	var cleared := cleared_obstacle_ids.size()
	return {
		"seeded_plots": seeded_plots.size(),
		"total": total,
		"cleared": cleared,
		"remaining": maxi(0, total - cleared),
		"active": active_clearing.size(),
		"ratio": float(cleared) / float(maxi(1, total)),
		"lifetime_obstacles_cleared": lifetime_obstacles_cleared,
		"lifetime_clear_seconds": lifetime_clear_seconds,
		"lifetime_tools_spent": lifetime_tools_spent.duplicate(true)
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	for instance_id: String in obstacles:
		var instance: Dictionary = obstacles[instance_id]
		if not StepCityExpansionContent.OBSTACLES.has(String(instance.get("catalog_id", ""))):
			errors.append("%s has unknown obstacle content" % instance_id)
		if not StepCityPlotCatalog.PLOTS.has(String(instance.get("plot_id", ""))):
			errors.append("%s has unknown plot" % instance_id)
	for plot_id: String in plot_obstacle_ids:
		if not StepCityPlotCatalog.PLOTS.has(plot_id):
			errors.append("obstacle index has unknown plot %s" % plot_id)
		for instance_id: String in plot_obstacle_ids[plot_id]:
			if not obstacles.has(instance_id):
				errors.append("plot %s indexes missing obstacle %s" % [plot_id, instance_id])
	for instance_id: String in active_clearing:
		if not obstacles.has(instance_id):
			errors.append("clearing references missing obstacle %s" % instance_id)
		if instance_id in cleared_obstacle_ids:
			errors.append("cleared obstacle %s still has a timer" % instance_id)
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"world_seed": world_seed,
		"obstacles": obstacles.duplicate(true),
		"plot_obstacle_ids": plot_obstacle_ids.duplicate(true),
		"seeded_plots": seeded_plots.duplicate(),
		"active_clearing": active_clearing.duplicate(true),
		"announced_ready": announced_ready.duplicate(),
		"cleared_obstacle_ids": cleared_obstacle_ids.duplicate(),
		"history": history.duplicate(true),
		"lifetime_obstacles_cleared": lifetime_obstacles_cleared,
		"lifetime_clear_seconds": lifetime_clear_seconds,
		"lifetime_tools_spent": lifetime_tools_spent.duplicate(true),
		"serial": _serial
	}

func restore(data: Dictionary) -> Dictionary:
	if data.is_empty():
		initialize(world_seed)
		return {"ok": true, "initialized": true}
	world_seed = absi(int(data.get("world_seed", 925771)))
	obstacles = Dictionary(data.get("obstacles", {})).duplicate(true) if data.get("obstacles", {}) is Dictionary else {}
	plot_obstacle_ids = Dictionary(data.get("plot_obstacle_ids", {})).duplicate(true) if data.get("plot_obstacle_ids", {}) is Dictionary else {}
	seeded_plots = _string_array(data.get("seeded_plots", []))
	active_clearing = Dictionary(data.get("active_clearing", {})).duplicate(true) if data.get("active_clearing", {}) is Dictionary else {}
	announced_ready = _string_array(data.get("announced_ready", []))
	cleared_obstacle_ids = _string_array(data.get("cleared_obstacle_ids", []))
	history.clear()
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	if history.size() > MAX_HISTORY:
		history = history.slice(history.size() - MAX_HISTORY, history.size())
	lifetime_obstacles_cleared = maxi(0, int(data.get("lifetime_obstacles_cleared", cleared_obstacle_ids.size())))
	lifetime_clear_seconds = maxi(0, int(data.get("lifetime_clear_seconds", 0)))
	lifetime_tools_spent = Dictionary(data.get("lifetime_tools_spent", {})).duplicate(true) if data.get("lifetime_tools_spent", {}) is Dictionary else {}
	_serial = maxi(obstacles.size(), int(data.get("serial", obstacles.size())))
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_obstacle_state", "errors": errors}
	poll()
	state_changed.emit()
	return {"ok": true}

func _target_obstacle_count(plot: Dictionary, rng: RandomNumberGenerator) -> int:
	var difficulty := int(plot.get("difficulty", 1))
	var base := 3 + difficulty / 2
	return clampi(base + rng.randi_range(0, 2), 3, MAX_OBSTACLES_PER_PLOT)

func _cells_are_free(position: Vector2i, footprint: Vector2i, reserved: Dictionary) -> bool:
	for x_offset in footprint.x:
		for y_offset in footprint.y:
			if reserved.has(_cell_key(position + Vector2i(x_offset, y_offset))):
				return false
	return true

func _mark_reserved(position: Vector2i, footprint: Vector2i, reserved: Dictionary) -> void:
	for x_offset in footprint.x:
		for y_offset in footprint.y:
			reserved[_cell_key(position + Vector2i(x_offset, y_offset))] = true

func _ids_from_views(views: Array[Dictionary]) -> Array[String]:
	var result: Array[String] = []
	for view: Dictionary in views:
		result.append(String(view.get("id", "")))
	return result

func _material_part(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in values:
		if resource_id in StepCityPlotExpansion.MATERIAL_IDS:
			result[resource_id] = int(values[resource_id])
	return result

func _primary_part(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in ["coins", "strides"]:
		if int(values.get(resource_id, 0)) > 0:
			result[resource_id] = int(values[resource_id])
	return result

func _mastery_points_for(definition: Dictionary) -> int:
	var seconds := int(definition.get("clear_seconds", 0))
	var footprint: Vector2i = definition.get("footprint", Vector2i.ONE)
	return clampi(5 + seconds / 120 + footprint.x * footprint.y * 2, 5, 40)

func _record(event_type: String, payload: Dictionary) -> void:
	history.append({"type": event_type, "at": int(Time.get_unix_time_from_system()), "payload": payload.duplicate(true)})
	if history.size() > MAX_HISTORY:
		history.pop_front()

func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item: Variant in value:
			result.append(String(item))
	return result

func _failure(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}

func _cell_key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]

func _now(value: int) -> int:
	return value if value >= 0 else int(Time.get_unix_time_from_system())
