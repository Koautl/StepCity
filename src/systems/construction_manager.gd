class_name StepCityConstructionManager
extends RefCounted

## Owns timed building placement and upgrades. Jobs are deterministic, serializable,
## idempotent, and separated from visuals so background completion remains reliable.

signal job_queued(job: Dictionary)
signal job_started(job: Dictionary)
signal job_progressed(job_id: String, progress: float)
signal job_completed(job: Dictionary)
signal job_cancelled(job: Dictionary, refund: Dictionary)
signal job_failed(job_id: String, error: Dictionary)
signal queue_changed(active_count: int, waiting_count: int)

const STATUS_WAITING := "waiting"
const STATUS_ACTIVE := "active"
const STATUS_COMPLETE := "complete"
const STATUS_CANCELLED := "cancelled"
const STATUS_FAILED := "failed"

var wallet: StepCityWallet
var jobs: Array[Dictionary] = []
var completed_jobs: Array[Dictionary] = []
var builder_slots := 1
var queue_limit := 12
var free_finish_seconds := 30
var refund_ratio := 0.75
var _sequence := 0
var _last_progress: Dictionary = {}

func _init(wallet_value: StepCityWallet = null) -> void:
	wallet = wallet_value

func configure(
	builder_slot_count: int,
	queue_capacity: int = 12,
	free_finish_window: int = 30,
	cancellation_refund_ratio: float = 0.75
) -> void:
	builder_slots = clampi(builder_slot_count, 1, 8)
	queue_limit = clampi(queue_capacity, builder_slots, 100)
	free_finish_seconds = clampi(free_finish_window, 0, 3600)
	refund_ratio = clampf(cancellation_refund_ratio, 0.0, 1.0)
	_start_waiting_jobs(int(Time.get_unix_time_from_system()))

func initialize(wallet_value: StepCityWallet) -> void:
	wallet = wallet_value
	configure(builder_slots, queue_limit, free_finish_seconds, refund_ratio)

func start_construction(catalog_id: String, cell: Vector2i, rotation: int = 0) -> Dictionary:
	var instance_id := "building_%d_%d" % [int(Time.get_unix_time_from_system()), _sequence + 1]
	var result := queue_build(instance_id, catalog_id, cell, rotation, 1, "build:%s" % instance_id)
	if bool(result.get("ok", false)):
		result["operation_id"] = String(result.get("job", {}).get("id", ""))
	return result

func collect(operation_id: String) -> Dictionary:
	for index: int in completed_jobs.size():
		var job: Dictionary = completed_jobs[index]
		if String(job.get("id", "")) != operation_id:
			continue
		if String(job.get("status", "")) != STATUS_COMPLETE:
			return _failure("JOB_NOT_COMPLETE", "Construction is not complete")
		if bool(job.get("claimed", false)):
			return _failure("ALREADY_COLLECTED", "Construction was already collected")
		job["claimed"] = true
		job["claimed_at"] = int(Time.get_unix_time_from_system())
		completed_jobs[index] = job
		var building := {
			"id": String(job.get("instance_id", "")),
			"catalog_id": String(job.get("catalog_id", "")),
			"x": int(job.get("cell_x", 0)),
			"y": int(job.get("cell_y", 0)),
			"rotation": int(job.get("rotation", 0)),
			"level": int(job.get("target_level", 1)),
			"placed_at": int(job.get("completed_at", Time.get_unix_time_from_system()))
		}
		return {"ok": true, "job": job.duplicate(true), "building": building}
	return _failure("JOB_NOT_FOUND", "Construction job not found")

func queue_build(
	instance_id: String,
	catalog_id: String,
	cell: Vector2i,
	rotation: int,
	level: int = 1,
	idempotency_key: String = "",
	now_timestamp: int = -1
) -> Dictionary:
	if instance_id.is_empty() or catalog_id.is_empty():
		return _failure("INVALID_BUILD_REQUEST", "Building identity is required")
	if _find_job_by_idempotency(idempotency_key) != null:
		var existing: Dictionary = _find_job_by_idempotency(idempotency_key)
		return {"ok": true, "job": existing.duplicate(true), "replayed": true}
	if get_pending_count() >= queue_limit:
		return _failure("QUEUE_FULL", "The construction queue is full")
	if not StepCityContentCatalog.BUILDINGS.has(catalog_id):
		return _failure("UNKNOWN_BUILDING", "The building is not in the active catalog")
	var cost := StepCityContentCatalog.get_build_cost(catalog_id, level)
	if wallet == null:
		return _failure("WALLET_UNAVAILABLE", "The wallet is not configured")
	if not wallet.has(cost):
		return {
			"ok": false,
			"code": "INSUFFICIENT_RESOURCES",
			"message": "More resources are required",
			"missing": wallet.missing(cost)
		}
	var now := _now(now_timestamp)
	_sequence += 1
	var job_id := "build_%d_%d" % [now, _sequence]
	var reservation_id := "construction:%s" % job_id
	var reservation := wallet.reserve(reservation_id, cost, "build:%s" % catalog_id)
	if not bool(reservation.get("ok", false)):
		return reservation
	var duration := StepCityContentCatalog.get_build_seconds(catalog_id, level)
	var status := STATUS_ACTIVE if get_active_count() < builder_slots else STATUS_WAITING
	var job := {
		"id": job_id,
		"kind": "build",
		"status": status,
		"instance_id": instance_id,
		"catalog_id": catalog_id,
		"cell_x": cell.x,
		"cell_y": cell.y,
		"rotation": rotation % 4,
		"from_level": 0,
		"target_level": level,
		"duration": duration,
		"queued_at": now,
		"started_at": now if status == STATUS_ACTIVE else 0,
		"completes_at": now + duration if status == STATUS_ACTIVE else 0,
		"cost": cost.duplicate(true),
		"reservation_id": reservation_id,
		"idempotency_key": idempotency_key,
		"speedups_used": 0
	}
	jobs.append(job)
	job_queued.emit(job.duplicate(true))
	if status == STATUS_ACTIVE:
		job_started.emit(job.duplicate(true))
	_emit_queue_changed()
	if duration <= 0:
		tick(now)
	return {"ok": true, "job": job.duplicate(true), "replayed": false}

func queue_upgrade(
	instance_id: String,
	catalog_id: String,
	current_level: int,
	idempotency_key: String = "",
	now_timestamp: int = -1
) -> Dictionary:
	if instance_id.is_empty() or catalog_id.is_empty():
		return _failure("INVALID_UPGRADE_REQUEST", "Building identity is required")
	if _find_job_by_idempotency(idempotency_key) != null:
		var existing: Dictionary = _find_job_by_idempotency(idempotency_key)
		return {"ok": true, "job": existing.duplicate(true), "replayed": true}
	if has_pending_job_for_instance(instance_id):
		return _failure("INSTANCE_BUSY", "That building is already under construction")
	if not StepCityContentCatalog.can_upgrade(catalog_id, current_level):
		return _failure("MAX_LEVEL", "The building is already at maximum level")
	if get_pending_count() >= queue_limit:
		return _failure("QUEUE_FULL", "The construction queue is full")
	var target_level := current_level + 1
	var cost := StepCityContentCatalog.get_upgrade_cost(catalog_id, current_level)
	if wallet == null or not wallet.has(cost):
		return {
			"ok": false,
			"code": "INSUFFICIENT_RESOURCES",
			"message": "More resources are required",
			"missing": wallet.missing(cost) if wallet != null else cost
		}
	var now := _now(now_timestamp)
	_sequence += 1
	var job_id := "upgrade_%d_%d" % [now, _sequence]
	var reservation_id := "construction:%s" % job_id
	var reservation := wallet.reserve(reservation_id, cost, "upgrade:%s" % catalog_id)
	if not bool(reservation.get("ok", false)):
		return reservation
	var duration := StepCityContentCatalog.get_build_seconds(catalog_id, target_level)
	var status := STATUS_ACTIVE if get_active_count() < builder_slots else STATUS_WAITING
	var job := {
		"id": job_id,
		"kind": "upgrade",
		"status": status,
		"instance_id": instance_id,
		"catalog_id": catalog_id,
		"from_level": current_level,
		"target_level": target_level,
		"duration": duration,
		"queued_at": now,
		"started_at": now if status == STATUS_ACTIVE else 0,
		"completes_at": now + duration if status == STATUS_ACTIVE else 0,
		"cost": cost.duplicate(true),
		"reservation_id": reservation_id,
		"idempotency_key": idempotency_key,
		"speedups_used": 0
	}
	jobs.append(job)
	job_queued.emit(job.duplicate(true))
	if status == STATUS_ACTIVE:
		job_started.emit(job.duplicate(true))
	_emit_queue_changed()
	return {"ok": true, "job": job.duplicate(true), "replayed": false}

func tick(now_timestamp: int = -1) -> Array[Dictionary]:
	var now := _now(now_timestamp)
	var finished: Array[Dictionary] = []
	for index in range(jobs.size() - 1, -1, -1):
		var job: Dictionary = jobs[index]
		if String(job.get("status", "")) != STATUS_ACTIVE:
			continue
		var completes_at := int(job.get("completes_at", 0))
		var duration := maxi(0, int(job.get("duration", 0)))
		var started_at := int(job.get("started_at", now))
		var progress := 1.0 if duration <= 0 else clampf(float(now - started_at) / float(duration), 0.0, 1.0)
		var previous_progress := float(_last_progress.get(String(job["id"]), -1.0))
		if previous_progress < 0.0 or absf(progress - previous_progress) >= 0.02:
			_last_progress[String(job["id"])] = progress
			job_progressed.emit(String(job["id"]), progress)
		if completes_at <= now:
			var result := _complete_job(index, now)
			if bool(result.get("ok", false)):
				finished.append(result["job"])
	_start_waiting_jobs(now)
	if not finished.is_empty():
		_emit_queue_changed()
	return finished

func complete_free(job_id: String, now_timestamp: int = -1) -> Dictionary:
	var index := _find_job_index(job_id)
	if index < 0:
		return _failure("JOB_NOT_FOUND", "Construction job not found")
	var job: Dictionary = jobs[index]
	if String(job.get("status", "")) != STATUS_ACTIVE:
		return _failure("JOB_NOT_ACTIVE", "Only active construction can be finished")
	var now := _now(now_timestamp)
	var remaining := maxi(0, int(job.get("completes_at", now)) - now)
	if remaining > free_finish_seconds:
		return {
			"ok": false,
			"code": "NOT_IN_FREE_WINDOW",
			"remaining": remaining,
			"free_finish_seconds": free_finish_seconds
		}
	var result := _complete_job(index, now)
	_start_waiting_jobs(now)
	_emit_queue_changed()
	return result

func speed_up_with_gems(job_id: String, seconds: int, now_timestamp: int = -1) -> Dictionary:
	var index := _find_job_index(job_id)
	if index < 0:
		return _failure("JOB_NOT_FOUND", "Construction job not found")
	var job: Dictionary = jobs[index]
	if String(job.get("status", "")) != STATUS_ACTIVE:
		return _failure("JOB_NOT_ACTIVE", "Only active construction can be accelerated")
	var safe_seconds := maxi(1, seconds)
	var now := _now(now_timestamp)
	var remaining := maxi(0, int(job.get("completes_at", now)) - now)
	var applied_seconds := mini(remaining, safe_seconds)
	var gem_cost := calculate_speedup_cost(applied_seconds)
	if wallet == null:
		return _failure("WALLET_UNAVAILABLE", "The wallet is not configured")
	var charge := wallet.debit("gems", gem_cost, "construction_speedup", job_id)
	if not bool(charge.get("ok", false)):
		return charge
	job["completes_at"] = int(job["completes_at"]) - applied_seconds
	job["speedups_used"] = int(job.get("speedups_used", 0)) + 1
	jobs[index] = job
	var completed := int(job["completes_at"]) <= now
	if completed:
		var completion := _complete_job(index, now)
		_start_waiting_jobs(now)
		_emit_queue_changed()
		return {
			"ok": true,
			"gem_cost": gem_cost,
			"seconds_removed": applied_seconds,
			"completed": true,
			"completion": completion
		}
	return {
		"ok": true,
		"gem_cost": gem_cost,
		"seconds_removed": applied_seconds,
		"completed": false,
		"job": job.duplicate(true)
	}

func cancel_job(job_id: String, now_timestamp: int = -1) -> Dictionary:
	var index := _find_job_index(job_id)
	if index < 0:
		return _failure("JOB_NOT_FOUND", "Construction job not found")
	var job: Dictionary = jobs[index]
	var status := String(job.get("status", ""))
	if status != STATUS_ACTIVE and status != STATUS_WAITING:
		return _failure("JOB_NOT_CANCELLABLE", "That construction cannot be cancelled")
	var now := _now(now_timestamp)
	var refund: Dictionary = {}
	var cost: Dictionary = job.get("cost", {})
	var reservation_id := String(job.get("reservation_id", ""))
	if wallet != null:
		wallet.release_reservation(reservation_id, "construction_cancelled")
		if status == STATUS_ACTIVE:
			# Active reservations have not yet been committed. A partial refund ratio is
			# represented by immediately charging the non-refundable portion.
			var retained_cost: Dictionary = {}
			for resource: String in cost:
				var retained := int(round(float(int(cost[resource])) * (1.0 - refund_ratio)))
				var refunded := int(cost[resource]) - retained
				if retained > 0:
					retained_cost[resource] = -retained
				if refunded > 0:
					refund[resource] = refunded
			if not retained_cost.is_empty():
				wallet.transact(retained_cost, "construction_cancellation_fee", job_id)
		else:
			refund = cost.duplicate(true)
	job["status"] = STATUS_CANCELLED
	job["cancelled_at"] = now
	job["refund"] = refund.duplicate(true)
	jobs.remove_at(index)
	completed_jobs.append(job)
	_last_progress.erase(job_id)
	job_cancelled.emit(job.duplicate(true), refund.duplicate(true))
	_start_waiting_jobs(now)
	_emit_queue_changed()
	return {"ok": true, "job": job.duplicate(true), "refund": refund}

func get_job(job_id: String) -> Dictionary:
	var index := _find_job_index(job_id)
	return jobs[index].duplicate(true) if index >= 0 else {}

func get_job_for_instance(instance_id: String) -> Dictionary:
	for job: Dictionary in jobs:
		if String(job.get("instance_id", "")) == instance_id:
			return job.duplicate(true)
	return {}

func has_pending_job_for_instance(instance_id: String) -> bool:
	return not get_job_for_instance(instance_id).is_empty()

func get_active_jobs() -> Array[Dictionary]:
	return _filter_by_status(STATUS_ACTIVE)

func get_waiting_jobs() -> Array[Dictionary]:
	return _filter_by_status(STATUS_WAITING)

func get_active_count() -> int:
	return get_active_jobs().size()

func get_waiting_count() -> int:
	return get_waiting_jobs().size()

func get_pending_count() -> int:
	return jobs.size()

func get_progress(job_id: String, now_timestamp: int = -1) -> float:
	var job := get_job(job_id)
	if job.is_empty():
		return 0.0
	var status := String(job.get("status", ""))
	if status == STATUS_WAITING:
		return 0.0
	if status == STATUS_COMPLETE:
		return 1.0
	var duration := maxi(0, int(job.get("duration", 0)))
	if duration <= 0:
		return 1.0
	var now := _now(now_timestamp)
	return clampf(float(now - int(job.get("started_at", now))) / float(duration), 0.0, 1.0)

func get_remaining_seconds(job_id: String, now_timestamp: int = -1) -> int:
	var job := get_job(job_id)
	if job.is_empty() or String(job.get("status", "")) != STATUS_ACTIVE:
		return 0
	return maxi(0, int(job.get("completes_at", 0)) - _now(now_timestamp))

func calculate_speedup_cost(seconds: int) -> int:
	if seconds <= 0:
		return 0
	var minutes := ceili(float(seconds) / 60.0)
	if minutes <= 5:
		return maxi(1, minutes)
	if minutes <= 60:
		return 5 + ceili(float(minutes - 5) / 5.0)
	return 16 + ceili(float(minutes - 60) / 15.0)

func snapshot() -> Dictionary:
	return {
		"jobs": jobs.duplicate(true),
		"completed_jobs": completed_jobs.duplicate(true),
		"builder_slots": builder_slots,
		"queue_limit": queue_limit,
		"free_finish_seconds": free_finish_seconds,
		"refund_ratio": refund_ratio,
		"sequence": _sequence
	}

func serialize() -> Dictionary:
	return snapshot()

func restore(data: Dictionary, now_timestamp: int = -1) -> Dictionary:
	var jobs_value: Variant = data.get("jobs", [])
	var completed_value: Variant = data.get("completed_jobs", [])
	jobs = []
	completed_jobs = []
	if jobs_value is Array:
		jobs.assign(jobs_value)
	if completed_value is Array:
		completed_jobs.assign(completed_value)
	builder_slots = clampi(int(data.get("builder_slots", 1)), 1, 8)
	queue_limit = clampi(int(data.get("queue_limit", 12)), builder_slots, 100)
	free_finish_seconds = clampi(int(data.get("free_finish_seconds", 30)), 0, 3600)
	refund_ratio = clampf(float(data.get("refund_ratio", 0.75)), 0.0, 1.0)
	_sequence = maxi(0, int(data.get("sequence", 0)))
	_last_progress.clear()
	var completed := tick(_now(now_timestamp))
	return {"ok": true, "completed_while_away": completed}

func _complete_job(index: int, now: int) -> Dictionary:
	if index < 0 or index >= jobs.size():
		return _failure("JOB_NOT_FOUND", "Construction job not found")
	var job: Dictionary = jobs[index]
	var reservation_id := String(job.get("reservation_id", ""))
	if wallet != null:
		var commit := wallet.commit_reservation(reservation_id, "commit:%s" % String(job.get("id", "")))
		if not bool(commit.get("ok", false)):
			job["status"] = STATUS_FAILED
			job["failed_at"] = now
			job["failure"] = commit.duplicate(true)
			jobs.remove_at(index)
			completed_jobs.append(job)
			job_failed.emit(String(job.get("id", "")), commit.duplicate(true))
			return {"ok": false, "error": commit}
	job["status"] = STATUS_COMPLETE
	job["completed_at"] = now
	jobs.remove_at(index)
	completed_jobs.append(job)
	_last_progress.erase(String(job.get("id", "")))
	job_completed.emit(job.duplicate(true))
	return {"ok": true, "job": job.duplicate(true)}

func _start_waiting_jobs(now: int) -> void:
	var available_slots := builder_slots - get_active_count()
	if available_slots <= 0:
		return
	for index in jobs.size():
		if available_slots <= 0:
			break
		var job: Dictionary = jobs[index]
		if String(job.get("status", "")) != STATUS_WAITING:
			continue
		job["status"] = STATUS_ACTIVE
		job["started_at"] = now
		job["completes_at"] = now + maxi(0, int(job.get("duration", 0)))
		jobs[index] = job
		available_slots -= 1
		job_started.emit(job.duplicate(true))

func _find_job_index(job_id: String) -> int:
	for index in jobs.size():
		if String(jobs[index].get("id", "")) == job_id:
			return index
	return -1

func _find_job_by_idempotency(idempotency_key: String) -> Variant:
	if idempotency_key.is_empty():
		return null
	for job: Dictionary in jobs:
		if String(job.get("idempotency_key", "")) == idempotency_key:
			return job
	for job: Dictionary in completed_jobs:
		if String(job.get("idempotency_key", "")) == idempotency_key:
			return job
	return null

func _filter_by_status(status: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for job: Dictionary in jobs:
		if String(job.get("status", "")) == status:
			result.append(job.duplicate(true))
	return result

func _emit_queue_changed() -> void:
	queue_changed.emit(get_active_count(), get_waiting_count())

func _failure(code: String, message: String) -> Dictionary:
	return {"ok": false, "code": code, "message": message}

func _now(override_value: int) -> int:
	return override_value if override_value >= 0 else int(Time.get_unix_time_from_system())
