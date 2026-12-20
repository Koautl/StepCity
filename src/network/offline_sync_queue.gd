class_name StepCityOfflineSyncQueue
extends RefCounted

## Durable command queue for offline-first play. Operations are dependency-aware,
## idempotent, retry with bounded exponential backoff, and move to a dead-letter
## list after terminal failures so one bad mutation cannot block the city.

signal operation_enqueued(operation: Dictionary)
signal operation_started(operation_id: String)
signal operation_succeeded(operation_id: String, response: Dictionary)
signal operation_retry_scheduled(operation_id: String, attempt: int, next_attempt_at: int)
signal operation_dead_lettered(operation_id: String, reason: String)
signal queue_changed(pending_count: int)

const SCHEMA_VERSION := 1
const MAX_OPERATIONS := 1000
const MAX_DEAD_LETTERS := 100
const MAX_ATTEMPTS := 8
const BASE_RETRY_SECONDS := 2
const MAX_RETRY_SECONDS := 300
const COMPLETED_ID_LIMIT := 500

enum OperationState { PENDING, IN_FLIGHT, SUCCEEDED, FAILED, CANCELLED }

var operations: Array[Dictionary] = []
var dead_letters: Array[Dictionary] = []
var completed_ids: Array[String] = []
var paused := false
var is_online := true
var active_operation_id := ""
var sequence := 0

func enqueue(kind: String, payload: Dictionary, options: Dictionary = {}) -> Dictionary:
	if kind.is_empty():
		return {"ok": false, "reason": "kind_required"}
	if operations.size() >= MAX_OPERATIONS:
		return {"ok": false, "reason": "queue_full"}
	var idempotency_key := String(options.get("idempotency_key", ""))
	if not idempotency_key.is_empty():
		var existing := find_by_idempotency_key(idempotency_key)
		if not existing.is_empty():
			return {"ok": true, "duplicate": true, "operation": existing}
	sequence += 1
	var now := int(Time.get_unix_time_from_system())
	var operation_id := String(options.get("operation_id", "op-%d-%06d" % [now, sequence]))
	var dependencies: Array[String] = []
	for dependency: Variant in options.get("dependencies", []):
		dependencies.append(String(dependency))
	var operation := {
		"id": operation_id,
		"kind": kind,
		"payload": payload.duplicate(true),
		"state": OperationState.PENDING,
		"priority": clampi(int(options.get("priority", 50)), 0, 100),
		"attempts": 0,
		"max_attempts": clampi(int(options.get("max_attempts", MAX_ATTEMPTS)), 1, MAX_ATTEMPTS),
		"created_at": now,
		"updated_at": now,
		"next_attempt_at": now,
		"expires_at": maxi(0, int(options.get("expires_at", 0))),
		"idempotency_key": idempotency_key if not idempotency_key.is_empty() else operation_id,
		"dependencies": dependencies,
		"last_error": "",
		"response": {},
		"metadata": options.get("metadata", {}).duplicate(true)
	}
	operations.append(operation)
	_sort_queue()
	operation_enqueued.emit(operation.duplicate(true))
	queue_changed.emit(get_pending_count())
	return {"ok": true, "operation": operation.duplicate(true)}

func next_ready(now_unix: int = 0) -> Dictionary:
	if paused or not is_online or not active_operation_id.is_empty():
		return {}
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	_expire_operations(now)
	for index: int in operations.size():
		var operation: Dictionary = operations[index]
		if int(operation.get("state", OperationState.PENDING)) != OperationState.PENDING:
			continue
		if int(operation.get("next_attempt_at", 0)) > now:
			continue
		if not _dependencies_satisfied(operation):
			continue
		operation["state"] = OperationState.IN_FLIGHT
		operation["attempts"] = int(operation.get("attempts", 0)) + 1
		operation["updated_at"] = now
		operations[index] = operation
		active_operation_id = String(operation["id"])
		operation_started.emit(active_operation_id)
		queue_changed.emit(get_pending_count())
		return operation.duplicate(true)
	return {}

func complete(operation_id: String, response: Dictionary = {}) -> Dictionary:
	var index := _index_of(operation_id)
	if index < 0:
		return {"ok": false, "reason": "unknown_operation"}
	var operation: Dictionary = operations[index]
	if int(operation.get("state", -1)) != OperationState.IN_FLIGHT:
		return {"ok": false, "reason": "operation_not_in_flight"}
	operation["state"] = OperationState.SUCCEEDED
	operation["response"] = response.duplicate(true)
	operation["updated_at"] = int(Time.get_unix_time_from_system())
	operations[index] = operation
	_remember_completed(operation_id)
	active_operation_id = ""
	operation_succeeded.emit(operation_id, response.duplicate(true))
	_prune_succeeded()
	queue_changed.emit(get_pending_count())
	return {"ok": true}

func fail(operation_id: String, reason: String, retryable: bool = true, retry_after_seconds: int = 0) -> Dictionary:
	var index := _index_of(operation_id)
	if index < 0:
		return {"ok": false, "reason": "unknown_operation"}
	var operation: Dictionary = operations[index]
	if int(operation.get("state", -1)) != OperationState.IN_FLIGHT:
		return {"ok": false, "reason": "operation_not_in_flight"}
	var attempts := int(operation.get("attempts", 0))
	var max_attempts := int(operation.get("max_attempts", MAX_ATTEMPTS))
	operation["last_error"] = reason.left(500)
	operation["updated_at"] = int(Time.get_unix_time_from_system())
	active_operation_id = ""
	if not retryable or attempts >= max_attempts:
		operation["state"] = OperationState.FAILED
		operations[index] = operation
		_move_to_dead_letter(index, reason)
		queue_changed.emit(get_pending_count())
		return {"ok": true, "dead_lettered": true}
	var retry_delay := retry_after_seconds if retry_after_seconds > 0 else _retry_delay(attempts, operation_id)
	operation["state"] = OperationState.PENDING
	operation["next_attempt_at"] = int(Time.get_unix_time_from_system()) + retry_delay
	operations[index] = operation
	operation_retry_scheduled.emit(operation_id, attempts, int(operation["next_attempt_at"]))
	_sort_queue()
	queue_changed.emit(get_pending_count())
	return {"ok": true, "retry_scheduled": true, "retry_in": retry_delay}

func cancel(operation_id: String, cascade: bool = false) -> Dictionary:
	var index := _index_of(operation_id)
	if index < 0:
		return {"ok": false, "reason": "unknown_operation"}
	var operation: Dictionary = operations[index]
	if int(operation.get("state", -1)) in [OperationState.SUCCEEDED, OperationState.FAILED]:
		return {"ok": false, "reason": "operation_final"}
	operation["state"] = OperationState.CANCELLED
	operation["updated_at"] = int(Time.get_unix_time_from_system())
	operations[index] = operation
	if active_operation_id == operation_id:
		active_operation_id = ""
	var cancelled: Array[String] = [operation_id]
	if cascade:
		for dependent_index: int in operations.size():
			var dependent: Dictionary = operations[dependent_index]
			if operation_id in dependent.get("dependencies", []) and int(dependent.get("state", -1)) == OperationState.PENDING:
				dependent["state"] = OperationState.CANCELLED
				dependent["last_error"] = "dependency_cancelled:%s" % operation_id
				operations[dependent_index] = dependent
				cancelled.append(String(dependent["id"]))
	queue_changed.emit(get_pending_count())
	return {"ok": true, "cancelled": cancelled}

func retry_dead_letter(operation_id: String) -> Dictionary:
	for index: int in dead_letters.size():
		var operation: Dictionary = dead_letters[index]
		if String(operation.get("id", "")) != operation_id:
			continue
		if operations.size() >= MAX_OPERATIONS:
			return {"ok": false, "reason": "queue_full"}
		dead_letters.remove_at(index)
		operation["state"] = OperationState.PENDING
		operation["attempts"] = 0
		operation["last_error"] = ""
		operation["next_attempt_at"] = int(Time.get_unix_time_from_system())
		operations.append(operation)
		_sort_queue()
		queue_changed.emit(get_pending_count())
		return {"ok": true, "operation": operation.duplicate(true)}
	return {"ok": false, "reason": "not_in_dead_letters"}

func set_online(value: bool) -> void:
	is_online = value

func set_paused(value: bool) -> void:
	paused = value

func find_by_idempotency_key(key: String) -> Dictionary:
	for operation: Dictionary in operations:
		if String(operation.get("idempotency_key", "")) == key:
			return operation.duplicate(true)
	for operation: Dictionary in dead_letters:
		if String(operation.get("idempotency_key", "")) == key:
			return operation.duplicate(true)
	return {}

func get_pending_count() -> int:
	var count := 0
	for operation: Dictionary in operations:
		if int(operation.get("state", -1)) in [OperationState.PENDING, OperationState.IN_FLIGHT]:
			count += 1
	return count

func get_status() -> Dictionary:
	var counts := {"pending": 0, "in_flight": 0, "succeeded": 0, "failed": 0, "cancelled": 0}
	for operation: Dictionary in operations:
		match int(operation.get("state", -1)):
			OperationState.PENDING: counts["pending"] += 1
			OperationState.IN_FLIGHT: counts["in_flight"] += 1
			OperationState.SUCCEEDED: counts["succeeded"] += 1
			OperationState.FAILED: counts["failed"] += 1
			OperationState.CANCELLED: counts["cancelled"] += 1
	return {"counts": counts, "dead_letters": dead_letters.size(), "online": is_online, "paused": paused, "active_operation_id": active_operation_id}

func _dependencies_satisfied(operation: Dictionary) -> bool:
	for dependency: Variant in operation.get("dependencies", []):
		if String(dependency) not in completed_ids:
			return false
	return true

func _retry_delay(attempt: int, operation_id: String) -> int:
	var exponential := mini(MAX_RETRY_SECONDS, BASE_RETRY_SECONDS * int(pow(2.0, float(maxi(0, attempt - 1)))))
	var jitter := posmod(operation_id.hash() + attempt * 31, maxi(1, exponential / 3 + 1))
	return mini(MAX_RETRY_SECONDS, exponential + jitter)

func _expire_operations(now: int) -> void:
	for index: int in range(operations.size() - 1, -1, -1):
		var operation: Dictionary = operations[index]
		var expires_at := int(operation.get("expires_at", 0))
		if expires_at > 0 and expires_at <= now and int(operation.get("state", -1)) == OperationState.PENDING:
			_move_to_dead_letter(index, "expired")

func _move_to_dead_letter(index: int, reason: String) -> void:
	var operation: Dictionary = operations[index]
	operation["state"] = OperationState.FAILED
	operation["last_error"] = reason.left(500)
	operation["failed_at"] = int(Time.get_unix_time_from_system())
	dead_letters.append(operation)
	operations.remove_at(index)
	while dead_letters.size() > MAX_DEAD_LETTERS:
		dead_letters.pop_front()
	operation_dead_lettered.emit(String(operation["id"]), reason)

func _remember_completed(operation_id: String) -> void:
	completed_ids.append(operation_id)
	while completed_ids.size() > COMPLETED_ID_LIMIT:
		completed_ids.pop_front()

func _prune_succeeded() -> void:
	operations = operations.filter(func(operation: Dictionary) -> bool:
		return int(operation.get("state", -1)) != OperationState.SUCCEEDED
	)

func _sort_queue() -> void:
	operations.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("state", 0)) != int(b.get("state", 0)):
			return int(a.get("state", 0)) < int(b.get("state", 0))
		if int(a.get("priority", 50)) != int(b.get("priority", 50)):
			return int(a.get("priority", 50)) > int(b.get("priority", 50))
		if int(a.get("next_attempt_at", 0)) != int(b.get("next_attempt_at", 0)):
			return int(a.get("next_attempt_at", 0)) < int(b.get("next_attempt_at", 0))
		return int(a.get("created_at", 0)) < int(b.get("created_at", 0))
	)

func _index_of(operation_id: String) -> int:
	for index: int in operations.size():
		if String(operations[index].get("id", "")) == operation_id:
			return index
	return -1

func serialize() -> Dictionary:
	var safe_operations := operations.duplicate(true)
	for operation: Dictionary in safe_operations:
		if int(operation.get("state", -1)) == OperationState.IN_FLIGHT:
			operation["state"] = OperationState.PENDING
	return {
		"schema_version": SCHEMA_VERSION,
		"operations": safe_operations,
		"dead_letters": dead_letters.duplicate(true),
		"completed_ids": completed_ids.duplicate(),
		"sequence": sequence
	}

func restore(data: Dictionary) -> Dictionary:
	if int(data.get("schema_version", 1)) > SCHEMA_VERSION:
		return {"ok": false, "reason": "unsupported_schema"}
	operations = data.get("operations", []).duplicate(true) if data.get("operations", []) is Array else []
	dead_letters = data.get("dead_letters", []).duplicate(true) if data.get("dead_letters", []) is Array else []
	completed_ids.clear()
	for completed: Variant in data.get("completed_ids", []):
		completed_ids.append(String(completed))
	sequence = maxi(0, int(data.get("sequence", operations.size())))
	active_operation_id = ""
	for index: int in operations.size():
		if int(operations[index].get("state", -1)) == OperationState.IN_FLIGHT:
			operations[index]["state"] = OperationState.PENDING
	_sort_queue()
	queue_changed.emit(get_pending_count())
	return {"ok": true}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	var ids: Dictionary = {}
	for operation: Dictionary in operations:
		var operation_id := String(operation.get("id", ""))
		if operation_id.is_empty():
			errors.append("operation without id")
		elif ids.has(operation_id):
			errors.append("duplicate operation id:%s" % operation_id)
		ids[operation_id] = true
		if String(operation.get("kind", "")).is_empty():
			errors.append("%s has no kind" % operation_id)
		if int(operation.get("attempts", 0)) < 0:
			errors.append("%s has invalid attempts" % operation_id)
	return errors
