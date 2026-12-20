class_name StepCityProductionManager
extends RefCounted

## Per-building production queues with resource reservations, offline completion,
## collection caps, rush pricing, deterministic ordering, and persistence.

signal job_queued(job: Dictionary)
signal job_started(job: Dictionary)
signal job_completed(job: Dictionary)
signal job_collected(job: Dictionary, rewards: Dictionary)
signal job_cancelled(job: Dictionary)
signal queue_changed(instance_id: String, queued_count: int, completed_count: int)

const STATUS_WAITING := "waiting"
const STATUS_ACTIVE := "active"
const STATUS_READY := "ready"
const STATUS_COLLECTED := "collected"
const STATUS_CANCELLED := "cancelled"

var wallet: StepCityWallet
var jobs: Array[Dictionary] = []
var archived_jobs: Array[Dictionary] = []
var building_slots: Dictionary = {}
var default_slots := 1
var max_ready_per_building := 20
var _sequence := 0

func _init(wallet_value: StepCityWallet = null) -> void:
	wallet = wallet_value

func configure(default_slot_count: int = 1, ready_capacity: int = 20) -> void:
	default_slots = clampi(default_slot_count, 1, 10)
	max_ready_per_building = clampi(ready_capacity, 1, 100)

func initialize(wallet_value: StepCityWallet) -> void:
	wallet = wallet_value
	configure(default_slots, max_ready_per_building)

func set_building_slots(instance_id: String, count: int) -> void:
	building_slots[instance_id] = clampi(count, 1, 10)
	_start_waiting(instance_id, int(Time.get_unix_time_from_system()))

func get_building_slots(instance_id: String) -> int:
	return int(building_slots.get(instance_id, default_slots))

func queue_recipe(
	instance_id: String,
	building_catalog_id: String,
	recipe_id: String,
	player_level: int,
	idempotency_key: String = "",
	now_timestamp: int = -1
) -> Dictionary:
	if instance_id.is_empty():
		return _failure("MISSING_INSTANCE", "A production building is required")
	var existing: Variant = _find_by_idempotency(idempotency_key)
	if existing != null:
		var replay_job: Dictionary = existing
		return {"ok": true, "job": replay_job.duplicate(true), "replayed": true}
	var building := StepCityContentCatalog.get_building(building_catalog_id)
	var recipe := StepCityContentCatalog.get_recipe(recipe_id)
	if building.is_empty() or recipe.is_empty():
		return _failure("UNKNOWN_CONTENT", "The building or recipe is unavailable")
	if String(building.get("recipe_group", "")) != String(recipe.get("group", "")):
		return _failure("RECIPE_MISMATCH", "This recipe cannot be made in that building")
	if player_level < int(recipe.get("required_level", 1)):
		return _failure("RECIPE_LOCKED", "The recipe unlocks at a later city level")
	if get_queue_count(instance_id) >= get_building_slots(instance_id) + max_ready_per_building:
		return _failure("QUEUE_FULL", "This production queue is full")
	var cost: Dictionary = recipe.get("cost", {})
	if wallet == null or not wallet.has(cost):
		return {
			"ok": false,
			"code": "INSUFFICIENT_RESOURCES",
			"missing": wallet.missing(cost) if wallet != null else cost
		}
	var now := _now(now_timestamp)
	_sequence += 1
	var job_id := "production_%d_%d" % [now, _sequence]
	var reservation_id := "production:%s" % job_id
	var reservation := wallet.reserve(reservation_id, cost, "recipe:%s" % recipe_id)
	if not bool(reservation.get("ok", false)):
		return reservation
	var active_count := get_active_count(instance_id)
	var slot_count := get_building_slots(instance_id)
	var status := STATUS_ACTIVE if active_count < slot_count else STATUS_WAITING
	var duration := maxi(1, int(recipe.get("duration", 60)))
	var job := {
		"id": job_id,
		"status": status,
		"instance_id": instance_id,
		"building_catalog_id": building_catalog_id,
		"recipe_id": recipe_id,
		"duration": duration,
		"queued_at": now,
		"started_at": now if status == STATUS_ACTIVE else 0,
		"completes_at": now + duration if status == STATUS_ACTIVE else 0,
		"reservation_id": reservation_id,
		"cost": cost.duplicate(true),
		"reward": Dictionary(recipe.get("reward", {})).duplicate(true),
		"idempotency_key": idempotency_key,
		"rushes": 0
	}
	jobs.append(job)
	job_queued.emit(job.duplicate(true))
	if status == STATUS_ACTIVE:
		_commit_cost(job)
		job_started.emit(job.duplicate(true))
	_emit_queue(instance_id)
	return {"ok": true, "job": job.duplicate(true), "replayed": false}

func tick(now_timestamp: int = -1) -> Array[Dictionary]:
	var now := _now(now_timestamp)
	var newly_ready: Array[Dictionary] = []
	var affected: Dictionary = {}
	for index in jobs.size():
		var job: Dictionary = jobs[index]
		if String(job.get("status", "")) != STATUS_ACTIVE:
			continue
		if int(job.get("completes_at", now + 1)) > now:
			continue
		job["status"] = STATUS_READY
		job["ready_at"] = now
		jobs[index] = job
		newly_ready.append(job.duplicate(true))
		var instance_id := String(job.get("instance_id", ""))
		affected[instance_id] = true
		job_completed.emit(job.duplicate(true))
	for instance_id: String in affected:
		_start_waiting(instance_id, now)
		_emit_queue(instance_id)
	return newly_ready

func collect(job_id: String) -> Dictionary:
	var index := _find_index(job_id)
	if index < 0:
		return _failure("JOB_NOT_FOUND", "Production job not found")
	var job: Dictionary = jobs[index]
	if String(job.get("status", "")) != STATUS_READY:
		return _failure("JOB_NOT_READY", "Production is not ready to collect")
	if wallet == null:
		return _failure("WALLET_UNAVAILABLE", "The wallet is not configured")
	var rewards: Dictionary = job.get("reward", {})
	var changes: Dictionary = {}
	for resource: String in rewards:
		changes[resource] = int(rewards[resource])
	var result := wallet.transact(changes, "production_collection", job_id, "collect:%s" % job_id)
	if not bool(result.get("ok", false)):
		return result
	job["status"] = STATUS_COLLECTED
	job["collected_at"] = int(Time.get_unix_time_from_system())
	jobs.remove_at(index)
	archived_jobs.append(job)
	job_collected.emit(job.duplicate(true), rewards.duplicate(true))
	_emit_queue(String(job.get("instance_id", "")))
	return {"ok": true, "job": job.duplicate(true), "rewards": rewards.duplicate(true), "wallet": result}

func collect_all(instance_id: String) -> Dictionary:
	var collected: Array[Dictionary] = []
	var combined_rewards: Dictionary = {}
	var ready_ids: Array[String] = []
	for job: Dictionary in jobs:
		if String(job.get("instance_id", "")) == instance_id and String(job.get("status", "")) == STATUS_READY:
			ready_ids.append(String(job.get("id", "")))
	for job_id: String in ready_ids:
		var result := collect(job_id)
		if bool(result.get("ok", false)):
			var job: Dictionary = result["job"]
			collected.append(job)
			var rewards: Dictionary = result["rewards"]
			for resource: String in rewards:
				combined_rewards[resource] = int(combined_rewards.get(resource, 0)) + int(rewards[resource])
	return {"ok": true, "jobs": collected, "rewards": combined_rewards}

func cancel(job_id: String) -> Dictionary:
	var index := _find_index(job_id)
	if index < 0:
		return _failure("JOB_NOT_FOUND", "Production job not found")
	var job: Dictionary = jobs[index]
	var status := String(job.get("status", ""))
	if status == STATUS_READY:
		return _failure("READY_JOB_NOT_CANCELLABLE", "Ready goods should be collected")
	if status != STATUS_WAITING and status != STATUS_ACTIVE:
		return _failure("JOB_NOT_CANCELLABLE", "Production cannot be cancelled")
	if wallet != null:
		var reservation_id := String(job.get("reservation_id", ""))
		if status == STATUS_WAITING:
			wallet.release_reservation(reservation_id, "production_cancelled")
		else:
			var refund_changes: Dictionary = {}
			var cost: Dictionary = job.get("cost", {})
			for resource: String in cost:
				var refund := int(floor(float(int(cost[resource])) * 0.5))
				if refund > 0:
					refund_changes[resource] = refund
			if not refund_changes.is_empty():
				wallet.transact(refund_changes, "production_cancel_refund", job_id)
	job["status"] = STATUS_CANCELLED
	job["cancelled_at"] = int(Time.get_unix_time_from_system())
	jobs.remove_at(index)
	archived_jobs.append(job)
	job_cancelled.emit(job.duplicate(true))
	var instance_id := String(job.get("instance_id", ""))
	_start_waiting(instance_id, int(Time.get_unix_time_from_system()))
	_emit_queue(instance_id)
	return {"ok": true, "job": job.duplicate(true)}

func rush(job_id: String, now_timestamp: int = -1) -> Dictionary:
	var index := _find_index(job_id)
	if index < 0:
		return _failure("JOB_NOT_FOUND", "Production job not found")
	var job: Dictionary = jobs[index]
	if String(job.get("status", "")) != STATUS_ACTIVE:
		return _failure("JOB_NOT_ACTIVE", "Only active production can be rushed")
	var now := _now(now_timestamp)
	var remaining := maxi(0, int(job.get("completes_at", now)) - now)
	var gem_cost := calculate_rush_cost(remaining)
	if wallet == null:
		return _failure("WALLET_UNAVAILABLE", "The wallet is not configured")
	var charge := wallet.debit("gems", gem_cost, "production_rush", job_id)
	if not bool(charge.get("ok", false)):
		return charge
	job["completes_at"] = now
	job["rushes"] = int(job.get("rushes", 0)) + 1
	jobs[index] = job
	var completed := tick(now)
	return {"ok": true, "gem_cost": gem_cost, "completed": completed}

func calculate_rush_cost(remaining_seconds: int) -> int:
	return maxi(1, ceili(float(maxi(0, remaining_seconds)) / 300.0))

func get_jobs_for_building(instance_id: String, include_ready: bool = true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for job: Dictionary in jobs:
		if String(job.get("instance_id", "")) != instance_id:
			continue
		if not include_ready and String(job.get("status", "")) == STATUS_READY:
			continue
		result.append(job.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("queued_at", 0)) < int(b.get("queued_at", 0))
	)
	return result

func get_queue_count(instance_id: String) -> int:
	return get_jobs_for_building(instance_id).size()

func get_active_count(instance_id: String) -> int:
	var count := 0
	for job: Dictionary in jobs:
		if String(job.get("instance_id", "")) == instance_id and String(job.get("status", "")) == STATUS_ACTIVE:
			count += 1
	return count

func get_ready_count(instance_id: String) -> int:
	var count := 0
	for job: Dictionary in jobs:
		if String(job.get("instance_id", "")) == instance_id and String(job.get("status", "")) == STATUS_READY:
			count += 1
	return count

func get_progress(job_id: String, now_timestamp: int = -1) -> float:
	var index := _find_index(job_id)
	if index < 0:
		return 0.0
	var job: Dictionary = jobs[index]
	var status := String(job.get("status", ""))
	if status == STATUS_READY:
		return 1.0
	if status == STATUS_WAITING:
		return 0.0
	var duration := maxi(1, int(job.get("duration", 1)))
	var now := _now(now_timestamp)
	return clampf(float(now - int(job.get("started_at", now))) / float(duration), 0.0, 1.0)

func snapshot() -> Dictionary:
	return {
		"jobs": jobs.duplicate(true),
		"archived_jobs": archived_jobs.duplicate(true),
		"building_slots": building_slots.duplicate(true),
		"default_slots": default_slots,
		"max_ready_per_building": max_ready_per_building,
		"sequence": _sequence
	}

func serialize() -> Dictionary:
	return snapshot()

func restore(data: Dictionary, now_timestamp: int = -1) -> Dictionary:
	jobs = []
	archived_jobs = []
	var jobs_value: Variant = data.get("jobs", [])
	var archived_value: Variant = data.get("archived_jobs", [])
	if jobs_value is Array:
		jobs.assign(jobs_value)
	if archived_value is Array:
		archived_jobs.assign(archived_value)
	var slots_value: Variant = data.get("building_slots", {})
	building_slots = slots_value.duplicate(true) if slots_value is Dictionary else {}
	default_slots = clampi(int(data.get("default_slots", 1)), 1, 10)
	max_ready_per_building = clampi(int(data.get("max_ready_per_building", 20)), 1, 100)
	_sequence = maxi(0, int(data.get("sequence", 0)))
	var completed := tick(_now(now_timestamp))
	return {"ok": true, "completed_while_away": completed}

func _start_waiting(instance_id: String, now: int) -> void:
	var available := get_building_slots(instance_id) - get_active_count(instance_id)
	if available <= 0 or get_ready_count(instance_id) >= max_ready_per_building:
		return
	for index in jobs.size():
		if available <= 0:
			break
		var job: Dictionary = jobs[index]
		if String(job.get("instance_id", "")) != instance_id:
			continue
		if String(job.get("status", "")) != STATUS_WAITING:
			continue
		job["status"] = STATUS_ACTIVE
		job["started_at"] = now
		job["completes_at"] = now + maxi(1, int(job.get("duration", 60)))
		jobs[index] = job
		_commit_cost(job)
		job_started.emit(job.duplicate(true))
		available -= 1

func _commit_cost(job: Dictionary) -> void:
	if wallet == null:
		return
	var reservation_id := String(job.get("reservation_id", ""))
	wallet.commit_reservation(reservation_id, "production_start:%s" % String(job.get("id", "")))

func _find_index(job_id: String) -> int:
	for index in jobs.size():
		if String(jobs[index].get("id", "")) == job_id:
			return index
	return -1

func _find_by_idempotency(idempotency_key: String) -> Variant:
	if idempotency_key.is_empty():
		return null
	for job: Dictionary in jobs:
		if String(job.get("idempotency_key", "")) == idempotency_key:
			return job
	for job: Dictionary in archived_jobs:
		if String(job.get("idempotency_key", "")) == idempotency_key:
			return job
	return null

func _emit_queue(instance_id: String) -> void:
	queue_changed.emit(instance_id, get_queue_count(instance_id), get_ready_count(instance_id))

func _failure(code: String, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message}

func _now(override_value: int) -> int:
	return override_value if override_value >= 0 else int(Time.get_unix_time_from_system())
