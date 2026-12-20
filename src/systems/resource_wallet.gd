class_name StepCityWallet
extends RefCounted

## Multi-resource wallet with atomic transactions, balance caps, reservations,
## idempotency, audit history, and serialization. The server remains authoritative
## online; this implementation powers offline play and deterministic prediction.

signal balance_changed(resource: String, old_balance: int, new_balance: int, reason: String)
signal reservation_changed(reservation_id: String, status: String)
signal transaction_committed(transaction: Dictionary)
signal transaction_rejected(error: Dictionary)

const DEFAULT_RESOURCES: Dictionary = {
	"coins": 0,
	"strides": 0,
	"gems": 0,
	"wood": 0,
	"stone": 0,
	"food": 0,
	"happiness": 0
}

const DEFAULT_CAPS: Dictionary = {
	"coins": 999999999,
	"strides": 999999,
	"gems": 999999,
	"wood": 999999,
	"stone": 999999,
	"food": 999999,
	"happiness": 100
}

var _balances: Dictionary = DEFAULT_RESOURCES.duplicate(true)
var _caps: Dictionary = DEFAULT_CAPS.duplicate(true)
var _reservations: Dictionary = {}
var _transactions: Array[Dictionary] = []
var _idempotency_results: Dictionary = {}
var _sequence := 0
var _history_limit := 1000

func configure(initial_balances: Dictionary, caps: Dictionary = {}) -> void:
	_balances = DEFAULT_RESOURCES.duplicate(true)
	_caps = DEFAULT_CAPS.duplicate(true)
	for resource: String in initial_balances:
		var amount := int(initial_balances[resource])
		_register_resource_if_needed(resource)
		_balances[resource] = clampi(amount, 0, int(_caps.get(resource, 999999999)))
	for resource: String in caps:
		var cap := maxi(0, int(caps[resource]))
		_register_resource_if_needed(resource)
		_caps[resource] = cap
		_balances[resource] = mini(int(_balances[resource]), cap)
	_reservations.clear()
	_transactions.clear()
	_idempotency_results.clear()
	_sequence = 0

## Domain-friendly aliases used by higher-level systems. The lower-level credit,
## debit, and transact APIs remain available when a single resource matters.
func initialize(initial_balances: Dictionary, caps: Dictionary = {}) -> void:
	configure(initial_balances, caps)

func grant(
	rewards: Dictionary,
	reason: String,
	idempotency_key: String = "",
	reference_id: String = ""
) -> Dictionary:
	var changes: Dictionary = {}
	for resource: String in rewards:
		var amount := int(rewards[resource])
		if amount < 0:
			return _reject("NEGATIVE_GRANT", "Grant values cannot be negative", resource, amount, reason)
		changes[resource] = amount
	return transact(changes, reason, reference_id, idempotency_key)

func spend(
	costs: Dictionary,
	reason: String,
	idempotency_key: String = "",
	reference_id: String = ""
) -> Dictionary:
	var changes: Dictionary = {}
	for resource: String in costs:
		var amount := int(costs[resource])
		if amount < 0:
			return _reject("NEGATIVE_COST", "Spend costs cannot be negative", resource, amount, reason)
		changes[resource] = -amount
	return transact(changes, reason, reference_id, idempotency_key)

func get_balance(resource: String) -> int:
	return int(_balances.get(resource, 0))

func get_available_balance(resource: String) -> int:
	var reserved := 0
	for reservation: Dictionary in _reservations.values():
		if String(reservation.get("status", "")) != "active":
			continue
		var costs: Dictionary = reservation.get("costs", {})
		reserved += int(costs.get(resource, 0))
	return maxi(0, get_balance(resource) - reserved)

func get_cap(resource: String) -> int:
	return int(_caps.get(resource, 999999999))

func has(costs: Dictionary, use_available: bool = true) -> bool:
	for resource: String in costs:
		var required := maxi(0, int(costs[resource]))
		var balance := get_available_balance(resource) if use_available else get_balance(resource)
		if balance < required:
			return false
	return true

func missing(costs: Dictionary, use_available: bool = true) -> Dictionary:
	var result: Dictionary = {}
	for resource: String in costs:
		var required := maxi(0, int(costs[resource]))
		var balance := get_available_balance(resource) if use_available else get_balance(resource)
		if balance < required:
			result[resource] = required - balance
	return result

func credit(
	resource: String,
	amount: int,
	reason: String,
	reference_id: String = "",
	idempotency_key: String = ""
) -> Dictionary:
	if amount < 0:
		return _reject("NEGATIVE_CREDIT", "Credit amount cannot be negative", resource, amount, reason)
	if amount == 0:
		return _success_noop(resource, reason, reference_id, idempotency_key)
	var replay := _get_replay(idempotency_key)
	if not replay.is_empty():
		return replay
	_register_resource_if_needed(resource)
	var old_balance := get_balance(resource)
	var cap := get_cap(resource)
	var new_balance := mini(cap, old_balance + amount)
	var applied := new_balance - old_balance
	var overflow := amount - applied
	_balances[resource] = new_balance
	var transaction := _make_transaction(
		resource, applied, old_balance, new_balance, reason,
		reference_id, idempotency_key, overflow
	)
	_commit_transaction(transaction)
	return {
		"ok": true,
		"transaction": transaction.duplicate(true),
		"applied": applied,
		"overflow": overflow,
		"balance": new_balance,
		"replayed": false
	}

func debit(
	resource: String,
	amount: int,
	reason: String,
	reference_id: String = "",
	idempotency_key: String = "",
	allow_reserved: bool = false
) -> Dictionary:
	if amount < 0:
		return _reject("NEGATIVE_DEBIT", "Debit amount cannot be negative", resource, amount, reason)
	if amount == 0:
		return _success_noop(resource, reason, reference_id, idempotency_key)
	var replay := _get_replay(idempotency_key)
	if not replay.is_empty():
		return replay
	_register_resource_if_needed(resource)
	var available := get_balance(resource) if allow_reserved else get_available_balance(resource)
	if available < amount:
		return _reject("INSUFFICIENT_RESOURCE", "Not enough %s" % resource, resource, amount, reason)
	var old_balance := get_balance(resource)
	var new_balance := old_balance - amount
	_balances[resource] = new_balance
	var transaction := _make_transaction(
		resource, -amount, old_balance, new_balance, reason,
		reference_id, idempotency_key, 0
	)
	_commit_transaction(transaction)
	return {
		"ok": true,
		"transaction": transaction.duplicate(true),
		"applied": amount,
		"overflow": 0,
		"balance": new_balance,
		"replayed": false
	}

func transact(
	changes: Dictionary,
	reason: String,
	reference_id: String = "",
	idempotency_key: String = ""
) -> Dictionary:
	var replay := _get_replay(idempotency_key)
	if not replay.is_empty():
		return replay
	var costs: Dictionary = {}
	for resource: String in changes:
		var delta := int(changes[resource])
		if delta < 0:
			costs[resource] = -delta
	if not has(costs):
		return {
			"ok": false,
			"code": "INSUFFICIENT_RESOURCES",
			"message": "The transaction cannot be afforded",
			"missing": missing(costs),
			"replayed": false
		}

	var before := _balances.duplicate(true)
	var applied_changes: Dictionary = {}
	var overflow: Dictionary = {}
	for resource: String in changes:
		_register_resource_if_needed(resource)
		var old_balance := get_balance(resource)
		var requested_delta := int(changes[resource])
		var new_balance := clampi(old_balance + requested_delta, 0, get_cap(resource))
		var applied_delta := new_balance - old_balance
		_balances[resource] = new_balance
		applied_changes[resource] = applied_delta
		if requested_delta > applied_delta:
			overflow[resource] = requested_delta - applied_delta

	_sequence += 1
	var transaction := {
		"id": "wallet_tx_%d" % _sequence,
		"sequence": _sequence,
		"kind": "multi",
		"changes": applied_changes.duplicate(true),
		"balances_before": before,
		"balances_after": _balances.duplicate(true),
		"reason": reason,
		"reference_id": reference_id,
		"idempotency_key": idempotency_key,
		"overflow": overflow,
		"created_at": int(Time.get_unix_time_from_system())
	}
	_transactions.append(transaction)
	_trim_history()
	var result := {
		"ok": true,
		"transaction": transaction.duplicate(true),
		"balances": _balances.duplicate(true),
		"overflow": overflow.duplicate(true),
		"replayed": false
	}
	_store_replay(idempotency_key, result)
	for resource: String in applied_changes:
		var old_value := int(before.get(resource, 0))
		var new_value := int(_balances.get(resource, 0))
		if old_value != new_value:
			balance_changed.emit(resource, old_value, new_value, reason)
	transaction_committed.emit(transaction.duplicate(true))
	return result

func reserve(reservation_id: String, costs: Dictionary, reason: String, expires_at: int = 0) -> Dictionary:
	if reservation_id.is_empty():
		return {"ok": false, "code": "MISSING_RESERVATION_ID"}
	if _reservations.has(reservation_id):
		var existing: Dictionary = _reservations[reservation_id]
		return {"ok": true, "reservation": existing.duplicate(true), "replayed": true}
	if not has(costs):
		return {
			"ok": false,
			"code": "INSUFFICIENT_RESOURCES",
			"missing": missing(costs)
		}
	var safe_costs: Dictionary = {}
	for resource: String in costs:
		var amount := maxi(0, int(costs[resource]))
		if amount > 0:
			safe_costs[resource] = amount
	var reservation := {
		"id": reservation_id,
		"costs": safe_costs,
		"reason": reason,
		"status": "active",
		"created_at": int(Time.get_unix_time_from_system()),
		"expires_at": maxi(0, expires_at)
	}
	_reservations[reservation_id] = reservation
	reservation_changed.emit(reservation_id, "active")
	return {"ok": true, "reservation": reservation.duplicate(true), "replayed": false}

func commit_reservation(reservation_id: String, idempotency_key: String = "") -> Dictionary:
	if not _reservations.has(reservation_id):
		return {"ok": false, "code": "RESERVATION_NOT_FOUND"}
	var reservation: Dictionary = _reservations[reservation_id]
	var status := String(reservation.get("status", ""))
	if status == "committed":
		return {"ok": true, "reservation": reservation.duplicate(true), "replayed": true}
	if status != "active":
		return {"ok": false, "code": "RESERVATION_NOT_ACTIVE"}
	var costs: Dictionary = reservation.get("costs", {})
	var changes: Dictionary = {}
	for resource: String in costs:
		changes[resource] = -int(costs[resource])
	var result := transact(
		changes,
		"reservation:%s" % String(reservation.get("reason", "unknown")),
		reservation_id,
		idempotency_key
	)
	if bool(result.get("ok", false)):
		reservation["status"] = "committed"
		reservation["committed_at"] = int(Time.get_unix_time_from_system())
		_reservations[reservation_id] = reservation
		reservation_changed.emit(reservation_id, "committed")
	return result

func release_reservation(reservation_id: String, reason: String = "cancelled") -> Dictionary:
	if not _reservations.has(reservation_id):
		return {"ok": false, "code": "RESERVATION_NOT_FOUND"}
	var reservation: Dictionary = _reservations[reservation_id]
	if String(reservation.get("status", "")) != "active":
		return {"ok": true, "reservation": reservation.duplicate(true), "replayed": true}
	reservation["status"] = "released"
	reservation["release_reason"] = reason
	reservation["released_at"] = int(Time.get_unix_time_from_system())
	_reservations[reservation_id] = reservation
	reservation_changed.emit(reservation_id, "released")
	return {"ok": true, "reservation": reservation.duplicate(true), "replayed": false}

func expire_reservations(now_timestamp: int = -1) -> Array[String]:
	var now := now_timestamp if now_timestamp >= 0 else int(Time.get_unix_time_from_system())
	var expired: Array[String] = []
	for reservation_id: String in _reservations:
		var reservation: Dictionary = _reservations[reservation_id]
		if String(reservation.get("status", "")) != "active":
			continue
		var expires_at := int(reservation.get("expires_at", 0))
		if expires_at > 0 and expires_at <= now:
			release_reservation(reservation_id, "expired")
			expired.append(reservation_id)
	return expired

func set_cap(resource: String, cap: int, convert_overflow_to: String = "") -> Dictionary:
	_register_resource_if_needed(resource)
	var safe_cap := maxi(0, cap)
	var old_balance := get_balance(resource)
	_caps[resource] = safe_cap
	var overflow := maxi(0, old_balance - safe_cap)
	if overflow > 0:
		_balances[resource] = safe_cap
		balance_changed.emit(resource, old_balance, safe_cap, "capacity_changed")
		if not convert_overflow_to.is_empty():
			credit(convert_overflow_to, overflow, "overflow_conversion", resource)
	return {"ok": true, "cap": safe_cap, "overflow": overflow}

func get_transactions(limit: int = 100, resource_filter: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in range(_transactions.size() - 1, -1, -1):
		var transaction: Dictionary = _transactions[index]
		if not resource_filter.is_empty():
			var resource := String(transaction.get("resource", ""))
			var changes: Dictionary = transaction.get("changes", {})
			if resource != resource_filter and not changes.has(resource_filter):
				continue
		result.append(transaction.duplicate(true))
		if result.size() >= limit:
			break
	return result

func snapshot() -> Dictionary:
	return {
		"balances": _balances.duplicate(true),
		"caps": _caps.duplicate(true),
		"reservations": _reservations.duplicate(true),
		"transactions": _transactions.duplicate(true),
		"idempotency_results": _idempotency_results.duplicate(true),
		"sequence": _sequence,
		"history_limit": _history_limit
	}

func serialize() -> Dictionary:
	return snapshot()

func restore(data: Dictionary) -> Dictionary:
	if not data.has("balances"):
		return {"ok": false, "code": "MISSING_BALANCES"}
	_balances = DEFAULT_RESOURCES.duplicate(true)
	_caps = DEFAULT_CAPS.duplicate(true)
	var balances_value: Variant = data.get("balances", {})
	var caps_value: Variant = data.get("caps", {})
	if balances_value is Dictionary:
		for resource: String in balances_value:
			_register_resource_if_needed(resource)
			_balances[resource] = maxi(0, int(balances_value[resource]))
	if caps_value is Dictionary:
		for resource: String in caps_value:
			_caps[resource] = maxi(0, int(caps_value[resource]))
	for resource: String in _balances:
		_balances[resource] = mini(int(_balances[resource]), get_cap(resource))
	var reservations_value: Variant = data.get("reservations", {})
	_reservations = reservations_value.duplicate(true) if reservations_value is Dictionary else {}
	var transactions_value: Variant = data.get("transactions", [])
	_transactions = []
	if transactions_value is Array:
		_transactions.assign(transactions_value)
	var replay_value: Variant = data.get("idempotency_results", {})
	_idempotency_results = replay_value.duplicate(true) if replay_value is Dictionary else {}
	_sequence = maxi(0, int(data.get("sequence", 0)))
	_history_limit = clampi(int(data.get("history_limit", 1000)), 100, 10000)
	_trim_history()
	return {"ok": true}

func set_history_limit(value: int) -> void:
	_history_limit = clampi(value, 100, 10000)
	_trim_history()

func _register_resource_if_needed(resource: String) -> void:
	if not _balances.has(resource):
		_balances[resource] = 0
	if not _caps.has(resource):
		_caps[resource] = 999999999

func _make_transaction(
	resource: String,
	delta: int,
	old_balance: int,
	new_balance: int,
	reason: String,
	reference_id: String,
	idempotency_key: String,
	overflow: int
) -> Dictionary:
	_sequence += 1
	return {
		"id": "wallet_tx_%d" % _sequence,
		"sequence": _sequence,
		"kind": "single",
		"resource": resource,
		"delta": delta,
		"balance_before": old_balance,
		"balance_after": new_balance,
		"reason": reason,
		"reference_id": reference_id,
		"idempotency_key": idempotency_key,
		"overflow": overflow,
		"created_at": int(Time.get_unix_time_from_system())
	}

func _commit_transaction(transaction: Dictionary) -> void:
	_transactions.append(transaction)
	_trim_history()
	var resource := String(transaction.get("resource", ""))
	var old_balance := int(transaction.get("balance_before", 0))
	var new_balance := int(transaction.get("balance_after", 0))
	var reason := String(transaction.get("reason", ""))
	var idempotency_key := String(transaction.get("idempotency_key", ""))
	var result := {
		"ok": true,
		"transaction": transaction.duplicate(true),
		"applied": absi(int(transaction.get("delta", 0))),
		"overflow": int(transaction.get("overflow", 0)),
		"balance": new_balance,
		"replayed": false
	}
	_store_replay(idempotency_key, result)
	if old_balance != new_balance:
		balance_changed.emit(resource, old_balance, new_balance, reason)
	transaction_committed.emit(transaction.duplicate(true))

func _reject(code: String, message: String, resource: String, amount: int, reason: String) -> Dictionary:
	var error := {
		"ok": false,
		"code": code,
		"message": message,
		"resource": resource,
		"amount": amount,
		"reason": reason,
		"replayed": false
	}
	transaction_rejected.emit(error.duplicate(true))
	return error

func _success_noop(resource: String, reason: String, reference_id: String, idempotency_key: String) -> Dictionary:
	var replay := _get_replay(idempotency_key)
	if not replay.is_empty():
		return replay
	var result := {
		"ok": true,
		"transaction": {},
		"applied": 0,
		"overflow": 0,
		"balance": get_balance(resource),
		"reason": reason,
		"reference_id": reference_id,
		"replayed": false
	}
	_store_replay(idempotency_key, result)
	return result

func _get_replay(idempotency_key: String) -> Dictionary:
	if idempotency_key.is_empty() or not _idempotency_results.has(idempotency_key):
		return {}
	var result: Dictionary = _idempotency_results[idempotency_key]
	var copy := result.duplicate(true)
	copy["replayed"] = true
	return copy

func _store_replay(idempotency_key: String, result: Dictionary) -> void:
	if not idempotency_key.is_empty():
		_idempotency_results[idempotency_key] = result.duplicate(true)

func _trim_history() -> void:
	while _transactions.size() > _history_limit:
		_transactions.pop_front()
