class_name StepCityRuralWorkshops
extends RefCounted

## Multi-slot production queues for feed mills, bakeries, dairies, looms, and
## later rural machines. Ingredients are consumed when queued; outputs remain
## claimable until the barn has room.

signal machine_registered(machine_id: String, group_id: String)
signal job_queued(job_id: String, machine_id: String, recipe_id: String)
signal job_started(job_id: String, completes_at: int)
signal job_ready(job_id: String)
signal job_collected(job_id: String, outputs: Dictionary)
signal job_cancelled(job_id: String)
signal workshops_changed

const SCHEMA_VERSION := 1
const STATUS_WAITING := "waiting"
const STATUS_ACTIVE := "active"
const STATUS_READY := "ready"
const MAX_QUEUE_PER_MACHINE := 12
const MAX_HISTORY := 250

var machines: Dictionary = {}
var jobs: Dictionary = {}
var machine_job_ids: Dictionary = {}
var history: Array[Dictionary] = []
var lifetime_jobs_queued := 0
var lifetime_jobs_collected := 0
var lifetime_goods_produced := 0
var lifetime_strides_rushing := 0
var _serial := 0
var _announced_ready: Array[String] = []

func initialize() -> void:
	machines.clear()
	jobs.clear()
	machine_job_ids.clear()
	history.clear()
	lifetime_jobs_queued = 0
	lifetime_jobs_collected = 0
	lifetime_goods_produced = 0
	lifetime_strides_rushing = 0
	_serial = 0
	_announced_ready.clear()

func register_machine(machine_id: String, catalog_id: String, building_level: int = 1, position: Vector2i = Vector2i.ZERO) -> Dictionary:
	if machine_id.is_empty():
		return _failure("machine_id_required", "A production building ID is required.")
	var farm_building := StepCityRuralCatalog.get_farm_building(catalog_id)
	if String(farm_building.get("kind", "")) != "machine":
		return _failure("not_a_machine", "That building does not produce farm goods.")
	var group_id := String(farm_building.get("group", ""))
	var base_slots := int(farm_building.get("slots", 1))
	var slots := clampi(base_slots + (maxi(1, building_level) - 1) / 2, 1, 6)
	if machines.has(machine_id):
		machines[machine_id]["catalog_id"] = catalog_id
		machines[machine_id]["group_id"] = group_id
		machines[machine_id]["building_level"] = maxi(1, building_level)
		machines[machine_id]["slots"] = slots
		machines[machine_id]["x"] = position.x
		machines[machine_id]["y"] = position.y
		return {"ok": true, "duplicate": true, "machine": get_machine_view(machine_id)}
	var machine := {
		"id": machine_id,
		"catalog_id": catalog_id,
		"group_id": group_id,
		"building_level": maxi(1, building_level),
		"slots": slots,
		"queue_limit": mini(MAX_QUEUE_PER_MACHINE, slots + 4),
		"x": position.x,
		"y": position.y,
		"production_count": 0,
		"last_collected_at": 0
	}
	machines[machine_id] = machine
	machine_job_ids[machine_id] = []
	_record("machine_registered", {"machine_id": machine_id, "catalog_id": catalog_id, "group_id": group_id})
	machine_registered.emit(machine_id, group_id)
	workshops_changed.emit()
	return {"ok": true, "machine": machine.duplicate(true)}

func unregister_machine(machine_id: String, allow_active: bool = false) -> Dictionary:
	if not machines.has(machine_id):
		return _failure("machine_not_found", "That workshop does not exist.")
	var ids := _machine_ids(machine_id)
	if not ids.is_empty() and not allow_active:
		return _failure("machine_busy", "Collect or cancel this workshop's queue first.")
	for job_id: String in ids:
		jobs.erase(job_id)
	machine_job_ids.erase(machine_id)
	machines.erase(machine_id)
	_record("machine_unregistered", {"machine_id": machine_id, "removed_jobs": ids.size()})
	workshops_changed.emit()
	return {"ok": true, "machine_id": machine_id}

func update_machine(machine_id: String, building_level: int, position: Vector2i) -> void:
	if not machines.has(machine_id):
		return
	var machine: Dictionary = machines[machine_id]
	var definition := StepCityRuralCatalog.get_farm_building(String(machine.get("catalog_id", "")))
	machine["building_level"] = maxi(1, building_level)
	machine["slots"] = clampi(int(definition.get("slots", 1)) + (maxi(1, building_level) - 1) / 2, 1, 6)
	machine["queue_limit"] = mini(MAX_QUEUE_PER_MACHINE, int(machine["slots"]) + 4)
	machine["x"] = position.x
	machine["y"] = position.y
	machines[machine_id] = machine
	workshops_changed.emit()

func evaluate_queue(machine_id: String, recipe_id: String, player_level: int, inventory: StepCityRuralInventory) -> Dictionary:
	if not machines.has(machine_id):
		return _failure("machine_not_found", "Build the required workshop first.")
	var machine: Dictionary = machines[machine_id]
	var recipe := StepCityRuralCatalog.get_recipe(recipe_id)
	if recipe.is_empty():
		return _failure("recipe_not_found", "That recipe is unavailable.")
	if String(recipe.get("group", "")) != String(machine.get("group_id", "")):
		return _failure("wrong_machine", "This recipe belongs in another workshop.")
	var required_level := int(recipe.get("required_level", 1))
	if player_level < required_level:
		return _failure("level_locked", "Reach level %d to make %s." % [required_level, String(recipe.get("name", recipe_id))], {"required_level": required_level})
	var queue_size := _machine_ids(machine_id).size()
	if queue_size >= int(machine.get("queue_limit", 5)):
		return _failure("queue_full", "This production queue is full.")
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var inputs: Dictionary = recipe.get("inputs", {})
	var missing := inventory.missing_items(inputs)
	if not missing.is_empty():
		return _failure("missing_ingredients", "More ingredients are needed.", {"missing": missing, "inputs": inputs.duplicate(true)})
	return {
		"ok": true,
		"machine_id": machine_id,
		"recipe_id": recipe_id,
		"inputs": inputs.duplicate(true),
		"outputs": Dictionary(recipe.get("outputs", {})).duplicate(true),
		"duration": production_duration(machine_id, recipe_id),
		"will_start": _active_count(machine_id) < int(machine.get("slots", 1))
	}

func queue(machine_id: String, recipe_id: String, player_level: int, inventory: StepCityRuralInventory, now: int = -1, duration_multiplier: float = 1.0) -> Dictionary:
	var evaluation := evaluate_queue(machine_id, recipe_id, player_level, inventory)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var current_time := _now(now)
	_serial += 1
	var job_id := "craft-%d-%05d" % [current_time, _serial]
	var consume := inventory.remove_many(evaluation.get("inputs", {}), "production_queued", "production-input:%s" % job_id)
	if not bool(consume.get("ok", false)):
		return consume
	var starts_now := bool(evaluation.get("will_start", false))
	var duration := maxi(5, int(round(float(int(evaluation.get("duration", 60))) * clampf(duration_multiplier, 0.25, 3.0))))
	var job := {
		"id": job_id,
		"machine_id": machine_id,
		"recipe_id": recipe_id,
		"status": STATUS_ACTIVE if starts_now else STATUS_WAITING,
		"inputs": Dictionary(evaluation.get("inputs", {})).duplicate(true),
		"outputs": Dictionary(evaluation.get("outputs", {})).duplicate(true),
		"duration": duration,
		"queued_at": current_time,
		"started_at": current_time if starts_now else 0,
		"completes_at": current_time + duration if starts_now else 0,
		"ready_at": 0,
		"rushes": 0
	}
	jobs[job_id] = job
	var ids := _machine_ids(machine_id)
	ids.append(job_id)
	machine_job_ids[machine_id] = ids
	lifetime_jobs_queued += 1
	_record("job_queued", {"job_id": job_id, "machine_id": machine_id, "recipe_id": recipe_id, "starts_now": starts_now})
	job_queued.emit(job_id, machine_id, recipe_id)
	if starts_now:
		job_started.emit(job_id, current_time + duration)
	workshops_changed.emit()
	return {"ok": true, "job": get_job_view(job_id, current_time), "consumed": evaluation.get("inputs", {})}

func queue_multiple(machine_id: String, recipe_id: String, quantity: int, player_level: int, inventory: StepCityRuralInventory, now: int = -1, duration_multiplier: float = 1.0) -> Dictionary:
	var safe_quantity := clampi(quantity, 1, MAX_QUEUE_PER_MACHINE)
	var queued: Array[Dictionary] = []
	for _index in safe_quantity:
		var result := queue(machine_id, recipe_id, player_level, inventory, now, duration_multiplier)
		if not bool(result.get("ok", false)):
			return {"ok": not queued.is_empty(), "partial": true, "queued": queued, "count": queued.size(), "stopped_reason": result.get("reason", "queue_failed"), "message": result.get("message", "Queue stopped.")}
		queued.append(result.get("job", {}))
	return {"ok": true, "queued": queued, "count": queued.size()}

func poll(now: int = -1) -> Array[String]:
	var current_time := _now(now)
	var newly_ready: Array[String] = []
	var affected_machines: Dictionary = {}
	for job_id: String in jobs:
		var job: Dictionary = jobs[job_id]
		if String(job.get("status", "")) != STATUS_ACTIVE:
			continue
		if current_time < int(job.get("completes_at", current_time + 1)):
			continue
		job["status"] = STATUS_READY
		job["ready_at"] = current_time
		jobs[job_id] = job
		newly_ready.append(job_id)
		affected_machines[String(job.get("machine_id", ""))] = true
		if job_id not in _announced_ready:
			_announced_ready.append(job_id)
			job_ready.emit(job_id)
	for machine_id: String in affected_machines:
		_start_waiting(machine_id, current_time)
	if not newly_ready.is_empty():
		workshops_changed.emit()
	return newly_ready

func collect(job_id: String, inventory: StepCityRuralInventory, now: int = -1) -> Dictionary:
	if not jobs.has(job_id):
		return _failure("job_not_found", "That production job no longer exists.")
	poll(now)
	var job: Dictionary = jobs[job_id]
	if String(job.get("status", "")) != STATUS_READY:
		return _failure("job_not_ready", "Production is not ready to collect.", {"remaining_seconds": remaining_seconds(job_id, now)})
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var outputs: Dictionary = job.get("outputs", {})
	var storage := inventory.add_many(outputs, "production_collected", "production-output:%s" % job_id)
	if not bool(storage.get("ok", false)):
		return storage
	var machine_id := String(job.get("machine_id", ""))
	var recipe := StepCityRuralCatalog.get_recipe(String(job.get("recipe_id", "")))
	jobs.erase(job_id)
	var ids := _machine_ids(machine_id)
	ids.erase(job_id)
	machine_job_ids[machine_id] = ids
	_announced_ready.erase(job_id)
	if machines.has(machine_id):
		machines[machine_id]["production_count"] = int(machines[machine_id].get("production_count", 0)) + 1
		machines[machine_id]["last_collected_at"] = _now(now)
	lifetime_jobs_collected += 1
	lifetime_goods_produced += _sum(outputs)
	_start_waiting(machine_id, _now(now))
	var xp := int(recipe.get("xp", 1))
	_record("job_collected", {"job_id": job_id, "machine_id": machine_id, "outputs": outputs.duplicate(true), "farm_xp": xp})
	job_collected.emit(job_id, outputs.duplicate(true))
	workshops_changed.emit()
	return {"ok": true, "job": job.duplicate(true), "outputs": outputs.duplicate(true), "farm_xp": xp, "storage": storage}

func collect_all(machine_id: String, inventory: StepCityRuralInventory, now: int = -1) -> Dictionary:
	poll(now)
	var ready_ids: Array[String] = []
	for job_id: String in _machine_ids(machine_id):
		if jobs.has(job_id) and String(jobs[job_id].get("status", "")) == STATUS_READY:
			ready_ids.append(job_id)
	var collected: Array[Dictionary] = []
	var outputs: Dictionary = {}
	var total_xp := 0
	for job_id: String in ready_ids:
		var result := collect(job_id, inventory, now)
		if not bool(result.get("ok", false)):
			return {"ok": not collected.is_empty(), "partial": true, "collected": collected, "outputs": outputs, "farm_xp": total_xp, "reason": result.get("reason", "collect_failed"), "message": result.get("message", "Collection stopped.")}
		collected.append(result)
		for good_id: String in Dictionary(result.get("outputs", {})):
			outputs[good_id] = int(outputs.get(good_id, 0)) + int(result["outputs"][good_id])
		total_xp += int(result.get("farm_xp", 0))
	return {"ok": true, "collected": collected, "outputs": outputs, "farm_xp": total_xp}

func cancel(job_id: String, inventory: StepCityRuralInventory) -> Dictionary:
	if not jobs.has(job_id):
		return _failure("job_not_found", "That production job no longer exists.")
	var job: Dictionary = jobs[job_id]
	if String(job.get("status", "")) == STATUS_READY:
		return _failure("job_ready", "Collect ready goods instead of cancelling them.")
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var inputs: Dictionary = job.get("inputs", {})
	var refund: Dictionary = {}
	var refund_rate := 1.0 if String(job.get("status", "")) == STATUS_WAITING else 0.5
	for good_id: String in inputs:
		var quantity := int(floor(float(int(inputs[good_id])) * refund_rate))
		if quantity > 0:
			refund[good_id] = quantity
	if not refund.is_empty():
		var storage := inventory.add_many(refund, "production_cancelled", "production-refund:%s" % job_id)
		if not bool(storage.get("ok", false)):
			return storage
	var machine_id := String(job.get("machine_id", ""))
	jobs.erase(job_id)
	var ids := _machine_ids(machine_id)
	ids.erase(job_id)
	machine_job_ids[machine_id] = ids
	_announced_ready.erase(job_id)
	_start_waiting(machine_id, int(Time.get_unix_time_from_system()))
	_record("job_cancelled", {"job_id": job_id, "refund": refund.duplicate(true)})
	job_cancelled.emit(job_id)
	workshops_changed.emit()
	return {"ok": true, "job": job.duplicate(true), "refund": refund}

func rush(job_id: String, available_strides: int, now: int = -1) -> Dictionary:
	if not jobs.has(job_id):
		return _failure("job_not_found", "That production job no longer exists.")
	var job: Dictionary = jobs[job_id]
	if String(job.get("status", "")) != STATUS_ACTIVE:
		return _failure("job_not_active", "Only active production can be rushed.")
	var cost := rush_cost(remaining_seconds(job_id, now))
	if available_strides < cost:
		return _failure("not_enough_strides", "Rushing needs %d Strides." % cost, {"primary_cost": {"strides": cost}})
	job["status"] = STATUS_READY
	job["completes_at"] = _now(now)
	job["ready_at"] = _now(now)
	job["rushes"] = int(job.get("rushes", 0)) + 1
	jobs[job_id] = job
	lifetime_strides_rushing += cost
	if job_id not in _announced_ready:
		_announced_ready.append(job_id)
		job_ready.emit(job_id)
	_start_waiting(String(job.get("machine_id", "")), _now(now))
	_record("job_rushed", {"job_id": job_id, "stride_cost": cost})
	workshops_changed.emit()
	return {"ok": true, "job_id": job_id, "primary_cost": {"strides": cost}, "state": STATUS_READY}

func rush_cost(remaining: int) -> int:
	return maxi(1, int(ceil(float(maxi(0, remaining)) / 240.0)))

func production_duration(machine_id: String, recipe_id: String) -> int:
	var recipe := StepCityRuralCatalog.get_recipe(recipe_id)
	var machine: Dictionary = machines.get(machine_id, {})
	var building_level := int(machine.get("building_level", 1))
	var level_multiplier := clampf(1.0 - float(maxi(0, building_level - 1)) * 0.05, 0.70, 1.0)
	return maxi(5, int(round(float(int(recipe.get("duration", 60))) * level_multiplier)))

func remaining_seconds(job_id: String, now: int = -1) -> int:
	if not jobs.has(job_id):
		return 0
	var job: Dictionary = jobs[job_id]
	return maxi(0, int(job.get("completes_at", _now(now))) - _now(now)) if String(job.get("status", "")) == STATUS_ACTIVE else 0

func get_job(job_id: String) -> Dictionary:
	return Dictionary(jobs.get(job_id, {})).duplicate(true)

func get_job_view(job_id: String, now: int = -1) -> Dictionary:
	if not jobs.has(job_id):
		return {}
	var job: Dictionary = jobs[job_id].duplicate(true)
	var recipe_id := String(job.get("recipe_id", ""))
	job["recipe"] = StepCityRuralCatalog.get_recipe(recipe_id)
	job["remaining_seconds"] = remaining_seconds(job_id, now)
	job["progress"] = job_progress(job_id, now)
	job["rush_stride_cost"] = rush_cost(int(job.get("remaining_seconds", 0))) if int(job.get("remaining_seconds", 0)) > 0 else 0
	return job

func get_machine(machine_id: String) -> Dictionary:
	return Dictionary(machines.get(machine_id, {})).duplicate(true)

func get_machine_view(machine_id: String, now: int = -1) -> Dictionary:
	if not machines.has(machine_id):
		return {}
	var machine: Dictionary = machines[machine_id].duplicate(true)
	var queue_views: Array[Dictionary] = []
	for job_id: String in _machine_ids(machine_id):
		if jobs.has(job_id):
			queue_views.append(get_job_view(job_id, now))
	machine["jobs"] = queue_views
	machine["queue_count"] = queue_views.size()
	machine["active_count"] = _active_count(machine_id)
	machine["ready_count"] = _ready_count(machine_id)
	machine["available_queue_slots"] = maxi(0, int(machine.get("queue_limit", 5)) - queue_views.size())
	machine["recipes"] = StepCityRuralCatalog.recipes_for_group(String(machine.get("group_id", "")))
	return machine

func get_machines(now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for machine_id: String in machines:
		result.append(get_machine_view(machine_id, now))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_depth := int(a.get("x", 0)) + int(a.get("y", 0))
		var b_depth := int(b.get("x", 0)) + int(b.get("y", 0))
		return String(a.get("id", "")) < String(b.get("id", "")) if a_depth == b_depth else a_depth < b_depth
	)
	return result

func job_progress(job_id: String, now: int = -1) -> float:
	if not jobs.has(job_id):
		return 0.0
	var job: Dictionary = jobs[job_id]
	var status := String(job.get("status", ""))
	if status == STATUS_READY:
		return 1.0
	if status != STATUS_ACTIVE:
		return 0.0
	var started_at := int(job.get("started_at", _now(now)))
	var completes_at := int(job.get("completes_at", started_at + 1))
	return clampf(float(_now(now) - started_at) / float(maxi(1, completes_at - started_at)), 0.0, 1.0)

func get_summary(now: int = -1) -> Dictionary:
	poll(now)
	var active := 0
	var waiting := 0
	var ready := 0
	var next_ready_at := 0
	for job: Dictionary in jobs.values():
		match String(job.get("status", "")):
			STATUS_ACTIVE:
				active += 1
				var completes_at := int(job.get("completes_at", 0))
				if next_ready_at <= 0 or completes_at < next_ready_at:
					next_ready_at = completes_at
			STATUS_WAITING: waiting += 1
			STATUS_READY: ready += 1
	return {
		"machine_count": machines.size(),
		"job_count": jobs.size(),
		"active": active,
		"waiting": waiting,
		"ready": ready,
		"next_ready_at": next_ready_at,
		"next_remaining_seconds": maxi(0, next_ready_at - _now(now)) if next_ready_at > 0 else 0,
		"lifetime_jobs_queued": lifetime_jobs_queued,
		"lifetime_jobs_collected": lifetime_jobs_collected,
		"lifetime_goods_produced": lifetime_goods_produced,
		"lifetime_strides_rushing": lifetime_strides_rushing
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	for machine_id: String in machines:
		var machine: Dictionary = machines[machine_id]
		if String(machine.get("id", "")) != machine_id:
			errors.append("machine key mismatch: %s" % machine_id)
		if not StepCityRuralCatalog.FARM_BUILDINGS.has(String(machine.get("catalog_id", ""))):
			errors.append("machine %s has unknown catalog ID" % machine_id)
		if _machine_ids(machine_id).size() > int(machine.get("queue_limit", MAX_QUEUE_PER_MACHINE)):
			errors.append("machine %s exceeds queue limit" % machine_id)
	for job_id: String in jobs:
		var job: Dictionary = jobs[job_id]
		if String(job.get("id", "")) != job_id:
			errors.append("job key mismatch: %s" % job_id)
		var machine_id := String(job.get("machine_id", ""))
		if not machines.has(machine_id):
			errors.append("job %s references missing machine" % job_id)
		if job_id not in _machine_ids(machine_id):
			errors.append("job %s missing from machine index" % job_id)
		if not StepCityRuralCatalog.RECIPES.has(String(job.get("recipe_id", ""))):
			errors.append("job %s has unknown recipe" % job_id)
		if String(job.get("status", "")) not in [STATUS_WAITING, STATUS_ACTIVE, STATUS_READY]:
			errors.append("job %s has invalid state" % job_id)
	for machine_id: String in machine_job_ids:
		for job_id: String in _machine_ids(machine_id):
			if not jobs.has(job_id):
				errors.append("machine %s indexes missing job %s" % [machine_id, job_id])
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"machines": machines.duplicate(true),
		"jobs": jobs.duplicate(true),
		"machine_job_ids": machine_job_ids.duplicate(true),
		"history": history.duplicate(true),
		"lifetime_jobs_queued": lifetime_jobs_queued,
		"lifetime_jobs_collected": lifetime_jobs_collected,
		"lifetime_goods_produced": lifetime_goods_produced,
		"lifetime_strides_rushing": lifetime_strides_rushing,
		"serial": _serial,
		"announced_ready": _announced_ready.duplicate()
	}

func restore(data: Dictionary, now: int = -1) -> Dictionary:
	machines = Dictionary(data.get("machines", {})).duplicate(true) if data.get("machines", {}) is Dictionary else {}
	jobs = Dictionary(data.get("jobs", {})).duplicate(true) if data.get("jobs", {}) is Dictionary else {}
	machine_job_ids = Dictionary(data.get("machine_job_ids", {})).duplicate(true) if data.get("machine_job_ids", {}) is Dictionary else {}
	history = []
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	lifetime_jobs_queued = maxi(0, int(data.get("lifetime_jobs_queued", 0)))
	lifetime_jobs_collected = maxi(0, int(data.get("lifetime_jobs_collected", 0)))
	lifetime_goods_produced = maxi(0, int(data.get("lifetime_goods_produced", 0)))
	lifetime_strides_rushing = maxi(0, int(data.get("lifetime_strides_rushing", 0)))
	_serial = maxi(0, int(data.get("serial", jobs.size())))
	_announced_ready.clear()
	for job_id: Variant in data.get("announced_ready", []):
		_announced_ready.append(String(job_id))
	_trim_history()
	poll(now)
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_workshop_state", "errors": errors}
	workshops_changed.emit()
	return {"ok": true}

func _start_waiting(machine_id: String, now: int) -> void:
	if not machines.has(machine_id):
		return
	var available_slots := int(machines[machine_id].get("slots", 1)) - _active_count(machine_id)
	if available_slots <= 0:
		return
	for job_id: String in _machine_ids(machine_id):
		if available_slots <= 0:
			break
		if not jobs.has(job_id):
			continue
		var job: Dictionary = jobs[job_id]
		if String(job.get("status", "")) != STATUS_WAITING:
			continue
		job["status"] = STATUS_ACTIVE
		job["started_at"] = now
		job["completes_at"] = now + maxi(1, int(job.get("duration", 60)))
		jobs[job_id] = job
		available_slots -= 1
		job_started.emit(job_id, int(job["completes_at"]))

func _machine_ids(machine_id: String) -> Array[String]:
	var result: Array[String] = []
	for value: Variant in machine_job_ids.get(machine_id, []):
		result.append(String(value))
	return result

func _active_count(machine_id: String) -> int:
	var count := 0
	for job_id: String in _machine_ids(machine_id):
		if jobs.has(job_id) and String(jobs[job_id].get("status", "")) == STATUS_ACTIVE:
			count += 1
	return count

func _ready_count(machine_id: String) -> int:
	var count := 0
	for job_id: String in _machine_ids(machine_id):
		if jobs.has(job_id) and String(jobs[job_id].get("status", "")) == STATUS_READY:
			count += 1
	return count

func _sum(items: Dictionary) -> int:
	var total := 0
	for key: String in items:
		total += maxi(0, int(items[key]))
	return total

func _record(action: String, payload: Dictionary) -> void:
	history.append({"action": action, "payload": payload.duplicate(true), "occurred_at": int(Time.get_unix_time_from_system())})
	_trim_history()

func _trim_history() -> void:
	while history.size() > MAX_HISTORY:
		history.pop_front()

func _now(value: int) -> int:
	return value if value >= 0 else int(Time.get_unix_time_from_system())

func _failure(reason: String, message: String, details: Dictionary = {}) -> Dictionary:
	var result := {"ok": false, "reason": reason, "message": message}
	for key: String in details:
		result[key] = details[key]
	return result
