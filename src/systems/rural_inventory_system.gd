class_name StepCityRuralInventory
extends RefCounted

## Capacity-limited barn for crops, animal products, ingredients, and finished
## goods. Mutations are atomic, bounded, and safe to serialize.

signal inventory_changed
signal good_added(good_id: String, quantity: int, total: int)
signal good_removed(good_id: String, quantity: int, total: int)
signal capacity_changed(used: int, capacity: int)
signal overflow_added(entry_id: String)
signal barn_upgraded(level: int, capacity: int)

const SCHEMA_VERSION := 1
const MAX_TRANSACTIONS := 250
const MAX_PROCESSED_KEYS := 500
const MAX_OVERFLOW_ENTRIES := 30

var quantities: Dictionary = {}
var reservations: Dictionary = {}
var overflow: Array[Dictionary] = []
var transactions: Array[Dictionary] = []
var processed_keys: Array[String] = []
var barn_level := 1
var capacity := 80
var lifetime_goods_added := 0
var lifetime_goods_removed := 0
var lifetime_goods_sold := 0
var lifetime_coins_from_sales := 0
var _serial := 0

func initialize(starter_goods: Dictionary = {}) -> void:
	quantities.clear()
	reservations.clear()
	overflow.clear()
	transactions.clear()
	processed_keys.clear()
	barn_level = 1
	capacity = int(StepCityRuralCatalog.barn_upgrade(1).get("capacity", 80))
	lifetime_goods_added = 0
	lifetime_goods_removed = 0
	lifetime_goods_sold = 0
	lifetime_coins_from_sales = 0
	_serial = 0
	if starter_goods.is_empty():
		starter_goods = {"wheat": 6, "corn": 4}
	add_many(starter_goods, "starter_goods", "starter-goods")

func get_quantity(good_id: String) -> int:
	return maxi(0, int(quantities.get(good_id, 0)))

func get_reserved_quantity(good_id: String) -> int:
	var total := 0
	for reservation: Dictionary in reservations.values():
		total += maxi(0, int(Dictionary(reservation.get("items", {})).get(good_id, 0)))
	return total

func get_available(good_id: String) -> int:
	return maxi(0, get_quantity(good_id) - get_reserved_quantity(good_id))

func get_used_capacity() -> int:
	var total := 0
	for good_id: String in quantities:
		total += maxi(0, int(quantities[good_id]))
	return total

func get_free_capacity() -> int:
	return maxi(0, capacity - get_used_capacity())

func capacity_ratio() -> float:
	return clampf(float(get_used_capacity()) / float(maxi(1, capacity)), 0.0, 1.0)

func is_full() -> bool:
	return get_used_capacity() >= capacity

func can_add(items: Dictionary) -> bool:
	var requested := 0
	for good_id: String in items:
		if not StepCityRuralCatalog.GOODS.has(good_id) or int(items[good_id]) <= 0:
			return false
		requested += int(items[good_id])
	return requested <= get_free_capacity()

func can_remove(items: Dictionary, include_reserved: bool = false) -> bool:
	return missing_items(items, include_reserved).is_empty()

func missing_items(items: Dictionary, include_reserved: bool = false) -> Dictionary:
	var missing: Dictionary = {}
	for good_id: String in items:
		var requested := maxi(0, int(items[good_id]))
		var available := get_quantity(good_id) if include_reserved else get_available(good_id)
		if requested > available:
			missing[good_id] = {
				"required": requested,
				"available": available,
				"missing": requested - available
			}
	return missing

func add(good_id: String, quantity: int, reason: String = "grant", idempotency_key: String = "") -> Dictionary:
	if not StepCityRuralCatalog.GOODS.has(good_id):
		return _failure("unknown_good", "That item does not belong in the barn.", {"good_id": good_id})
	if quantity <= 0:
		return _failure("invalid_quantity", "Quantity must be positive.")
	if _is_processed(idempotency_key):
		return {"ok": true, "duplicate": true, "good_id": good_id, "total": get_quantity(good_id)}
	if quantity > get_free_capacity():
		return _failure("barn_full", "The barn needs %d more spaces." % (quantity - get_free_capacity()), {
			"requested": quantity,
			"free_capacity": get_free_capacity(),
			"capacity": capacity
		})
	quantities[good_id] = get_quantity(good_id) + quantity
	lifetime_goods_added += quantity
	_remember_key(idempotency_key)
	_record("add", {"good_id": good_id, "quantity": quantity, "reason": reason})
	good_added.emit(good_id, quantity, get_quantity(good_id))
	_emit_changed()
	return {"ok": true, "good_id": good_id, "quantity": quantity, "total": get_quantity(good_id)}

func add_many(items: Dictionary, reason: String = "grant", idempotency_key: String = "") -> Dictionary:
	if _is_processed(idempotency_key):
		return {"ok": true, "duplicate": true, "items": items.duplicate(true)}
	var validation := _validate_item_map(items)
	if not bool(validation.get("ok", false)):
		return validation
	var requested := _sum(items)
	if requested > get_free_capacity():
		return _failure("barn_full", "The barn needs %d more spaces." % (requested - get_free_capacity()), {
			"requested": requested,
			"free_capacity": get_free_capacity(),
			"capacity": capacity
		})
	for good_id: String in items:
		var amount := int(items[good_id])
		quantities[good_id] = get_quantity(good_id) + amount
		good_added.emit(good_id, amount, get_quantity(good_id))
	lifetime_goods_added += requested
	_remember_key(idempotency_key)
	_record("add_many", {"items": items.duplicate(true), "reason": reason})
	_emit_changed()
	return {"ok": true, "items": items.duplicate(true), "used": get_used_capacity(), "capacity": capacity}

func store_or_overflow(items: Dictionary, reason: String, source_id: String = "") -> Dictionary:
	var stored := add_many(items, reason, "store:%s" % source_id if not source_id.is_empty() else "")
	if bool(stored.get("ok", false)):
		stored["overflowed"] = false
		return stored
	if String(stored.get("reason", "")) != "barn_full":
		return stored
	if overflow.size() >= MAX_OVERFLOW_ENTRIES:
		return _failure("overflow_full", "The collection shelf is full. Make barn space first.")
	_serial += 1
	var entry_id := "overflow-%d-%04d" % [int(Time.get_unix_time_from_system()), _serial]
	var entry := {
		"id": entry_id,
		"items": items.duplicate(true),
		"reason": reason,
		"source_id": source_id,
		"created_at": int(Time.get_unix_time_from_system())
	}
	overflow.append(entry)
	_record("overflow_added", entry)
	overflow_added.emit(entry_id)
	inventory_changed.emit()
	return {"ok": true, "overflowed": true, "entry": entry.duplicate(true)}

func claim_overflow(entry_id: String) -> Dictionary:
	var index := _overflow_index(entry_id)
	if index < 0:
		return _failure("overflow_not_found", "That collection is no longer waiting.")
	var entry: Dictionary = overflow[index]
	var items: Dictionary = entry.get("items", {})
	var result := add_many(items, "overflow_claim", "overflow-claim:%s" % entry_id)
	if not bool(result.get("ok", false)):
		return result
	overflow.remove_at(index)
	_record("overflow_claimed", {"entry_id": entry_id, "items": items.duplicate(true)})
	inventory_changed.emit()
	return {"ok": true, "entry_id": entry_id, "items": items.duplicate(true)}

func remove(good_id: String, quantity: int, reason: String = "consume", idempotency_key: String = "") -> Dictionary:
	if quantity <= 0:
		return _failure("invalid_quantity", "Quantity must be positive.")
	if _is_processed(idempotency_key):
		return {"ok": true, "duplicate": true, "good_id": good_id, "total": get_quantity(good_id)}
	if get_available(good_id) < quantity:
		return _failure("not_enough_goods", "You need more %s." % String(StepCityRuralCatalog.get_good(good_id).get("name", good_id.capitalize())), {
			"good_id": good_id,
			"required": quantity,
			"available": get_available(good_id)
		})
	quantities[good_id] = get_quantity(good_id) - quantity
	if int(quantities[good_id]) <= 0:
		quantities.erase(good_id)
	lifetime_goods_removed += quantity
	_remember_key(idempotency_key)
	_record("remove", {"good_id": good_id, "quantity": quantity, "reason": reason})
	good_removed.emit(good_id, quantity, get_quantity(good_id))
	_emit_changed()
	return {"ok": true, "good_id": good_id, "quantity": quantity, "total": get_quantity(good_id)}

func remove_many(items: Dictionary, reason: String = "consume", idempotency_key: String = "") -> Dictionary:
	if _is_processed(idempotency_key):
		return {"ok": true, "duplicate": true, "items": items.duplicate(true)}
	var validation := _validate_item_map(items)
	if not bool(validation.get("ok", false)):
		return validation
	var missing := missing_items(items)
	if not missing.is_empty():
		return _failure("not_enough_goods", "Some requested goods are missing.", {"missing": missing})
	for good_id: String in items:
		var amount := int(items[good_id])
		quantities[good_id] = get_quantity(good_id) - amount
		if int(quantities[good_id]) <= 0:
			quantities.erase(good_id)
		good_removed.emit(good_id, amount, get_quantity(good_id))
	lifetime_goods_removed += _sum(items)
	_remember_key(idempotency_key)
	_record("remove_many", {"items": items.duplicate(true), "reason": reason})
	_emit_changed()
	return {"ok": true, "items": items.duplicate(true), "used": get_used_capacity()}

func reserve(reservation_id: String, items: Dictionary, reason: String = "reservation") -> Dictionary:
	if reservation_id.is_empty():
		return _failure("reservation_id_required", "A reservation ID is required.")
	if reservations.has(reservation_id):
		var existing: Dictionary = reservations[reservation_id]
		if Dictionary(existing.get("items", {})) == items:
			return {"ok": true, "duplicate": true, "reservation": existing.duplicate(true)}
		return _failure("reservation_conflict", "That reservation ID already has different goods.")
	var validation := _validate_item_map(items)
	if not bool(validation.get("ok", false)):
		return validation
	var missing := missing_items(items)
	if not missing.is_empty():
		return _failure("not_enough_goods", "Some goods are already committed elsewhere.", {"missing": missing})
	var reservation := {
		"id": reservation_id,
		"items": items.duplicate(true),
		"reason": reason,
		"created_at": int(Time.get_unix_time_from_system())
	}
	reservations[reservation_id] = reservation
	_record("reserved", reservation)
	inventory_changed.emit()
	return {"ok": true, "reservation": reservation.duplicate(true)}

func release_reservation(reservation_id: String) -> Dictionary:
	if not reservations.has(reservation_id):
		return _failure("reservation_not_found", "That goods reservation no longer exists.")
	var reservation: Dictionary = reservations[reservation_id]
	reservations.erase(reservation_id)
	_record("reservation_released", {"reservation_id": reservation_id})
	inventory_changed.emit()
	return {"ok": true, "reservation": reservation.duplicate(true)}

func commit_reservation(reservation_id: String, reason: String = "reserved_consume") -> Dictionary:
	if not reservations.has(reservation_id):
		return _failure("reservation_not_found", "That goods reservation no longer exists.")
	var reservation: Dictionary = reservations[reservation_id]
	var items: Dictionary = reservation.get("items", {})
	# Remove the reservation first so the committed goods become available to the
	# atomic removal. Restore it if validation unexpectedly fails.
	reservations.erase(reservation_id)
	var result := remove_many(items, reason, "reservation:%s" % reservation_id)
	if not bool(result.get("ok", false)):
		reservations[reservation_id] = reservation
		return result
	result["reservation"] = reservation.duplicate(true)
	return result

func quote_sale(items: Dictionary, bonus_multiplier: float = 1.0) -> Dictionary:
	var validation := _validate_item_map(items)
	if not bool(validation.get("ok", false)):
		return validation
	var missing := missing_items(items)
	if not missing.is_empty():
		return _failure("not_enough_goods", "Those goods are not available to sell.", {"missing": missing})
	var base_coins := 0
	for good_id: String in items:
		base_coins += int(StepCityRuralCatalog.GOODS[good_id].get("sell_price", 0)) * int(items[good_id])
	return {
		"ok": true,
		"items": items.duplicate(true),
		"base_coins": base_coins,
		"bonus_multiplier": clampf(bonus_multiplier, 0.1, 5.0),
		"coins": maxi(0, int(round(float(base_coins) * clampf(bonus_multiplier, 0.1, 5.0))))
	}

func sell(items: Dictionary, bonus_multiplier: float = 1.0, idempotency_key: String = "") -> Dictionary:
	if _is_processed(idempotency_key):
		return {"ok": true, "duplicate": true, "coins": 0}
	var quote := quote_sale(items, bonus_multiplier)
	if not bool(quote.get("ok", false)):
		return quote
	var removal := remove_many(items, "barn_sale", idempotency_key)
	if not bool(removal.get("ok", false)):
		return removal
	var sold_count := _sum(items)
	lifetime_goods_sold += sold_count
	lifetime_coins_from_sales += int(quote.get("coins", 0))
	_record("sale", {"items": items.duplicate(true), "coins": quote.get("coins", 0)})
	return {
		"ok": true,
		"items": items.duplicate(true),
		"quantity": sold_count,
		"coins": int(quote.get("coins", 0))
	}

func discard(items: Dictionary) -> Dictionary:
	var result := remove_many(items, "discard")
	if bool(result.get("ok", false)):
		_record("discard", {"items": items.duplicate(true)})
	return result

func evaluate_upgrade(primary_balances: Dictionary, expansion_materials: Dictionary) -> Dictionary:
	var next := StepCityRuralCatalog.next_barn_upgrade(barn_level)
	if next.is_empty():
		return _failure("max_level", "The barn is fully upgraded.")
	var cost: Dictionary = next.get("cost", {})
	var missing: Dictionary = {}
	for resource_id: String in cost:
		var available := int(primary_balances.get(resource_id, 0)) if resource_id in ["coins", "strides"] else int(expansion_materials.get(resource_id, 0))
		if available < int(cost[resource_id]):
			missing[resource_id] = int(cost[resource_id]) - available
	if not missing.is_empty():
		return _failure("missing_resources", "More upgrade supplies are required.", {"missing": missing, "cost": cost.duplicate(true)})
	return {
		"ok": true,
		"next_level": int(next.get("level", barn_level + 1)),
		"new_capacity": int(next.get("capacity", capacity)),
		"cost": cost.duplicate(true),
		"primary_cost": _resource_subset(cost, ["coins", "strides"]),
		"material_cost": _resource_excluding(cost, ["coins", "strides"])
	}

func apply_upgrade() -> Dictionary:
	var next := StepCityRuralCatalog.next_barn_upgrade(barn_level)
	if next.is_empty():
		return _failure("max_level", "The barn is fully upgraded.")
	barn_level = int(next.get("level", barn_level + 1))
	capacity = maxi(capacity, int(next.get("capacity", capacity)))
	_record("barn_upgraded", {"level": barn_level, "capacity": capacity})
	barn_upgraded.emit(barn_level, capacity)
	_emit_changed()
	return {"ok": true, "level": barn_level, "capacity": capacity}

func get_items(category: String = "", include_zero: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for good_id: String in StepCityRuralCatalog.GOODS:
		var definition: Dictionary = StepCityRuralCatalog.GOODS[good_id]
		if not category.is_empty() and String(definition.get("category", "")) != category:
			continue
		var quantity := get_quantity(good_id)
		if quantity <= 0 and not include_zero:
			continue
		var view := definition.duplicate(true)
		view["id"] = good_id
		view["quantity"] = quantity
		view["reserved"] = get_reserved_quantity(good_id)
		view["available"] = get_available(good_id)
		result.append(view)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_category := String(a.get("category", ""))
		var b_category := String(b.get("category", ""))
		return String(a.get("name", "")) < String(b.get("name", "")) if a_category == b_category else a_category < b_category
	)
	return result

func get_category_totals() -> Dictionary:
	var result: Dictionary = {}
	for good_id: String in quantities:
		var category := String(StepCityRuralCatalog.GOODS.get(good_id, {}).get("category", "unknown"))
		result[category] = int(result.get(category, 0)) + get_quantity(good_id)
	return result

func get_summary() -> Dictionary:
	return {
		"level": barn_level,
		"capacity": capacity,
		"used": get_used_capacity(),
		"free": get_free_capacity(),
		"ratio": capacity_ratio(),
		"unique_goods": quantities.size(),
		"reserved_orders": reservations.size(),
		"overflow_entries": overflow.size(),
		"category_totals": get_category_totals(),
		"lifetime_goods_added": lifetime_goods_added,
		"lifetime_goods_removed": lifetime_goods_removed,
		"lifetime_goods_sold": lifetime_goods_sold,
		"lifetime_coins_from_sales": lifetime_coins_from_sales
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	if barn_level < 1 or StepCityRuralCatalog.barn_upgrade(barn_level).is_empty():
		errors.append("barn level is invalid")
	if capacity < get_used_capacity():
		errors.append("barn contains more goods than its capacity")
	for good_id: String in quantities:
		if not StepCityRuralCatalog.GOODS.has(good_id):
			errors.append("unknown good %s" % good_id)
		if int(quantities[good_id]) < 0:
			errors.append("good %s has negative quantity" % good_id)
	for reservation_id: String in reservations:
		var items: Dictionary = reservations[reservation_id].get("items", {})
		for good_id: String in items:
			if int(items[good_id]) <= 0:
				errors.append("reservation %s has invalid quantity" % reservation_id)
			if get_reserved_quantity(good_id) > get_quantity(good_id):
				errors.append("reservations exceed %s stock" % good_id)
	if overflow.size() > MAX_OVERFLOW_ENTRIES:
		errors.append("overflow exceeds safety bound")
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"quantities": quantities.duplicate(true),
		"reservations": reservations.duplicate(true),
		"overflow": overflow.duplicate(true),
		"transactions": transactions.duplicate(true),
		"processed_keys": processed_keys.duplicate(),
		"barn_level": barn_level,
		"capacity": capacity,
		"lifetime_goods_added": lifetime_goods_added,
		"lifetime_goods_removed": lifetime_goods_removed,
		"lifetime_goods_sold": lifetime_goods_sold,
		"lifetime_coins_from_sales": lifetime_coins_from_sales,
		"serial": _serial
	}

func restore(data: Dictionary) -> Dictionary:
	quantities = Dictionary(data.get("quantities", {})).duplicate(true) if data.get("quantities", {}) is Dictionary else {}
	reservations = Dictionary(data.get("reservations", {})).duplicate(true) if data.get("reservations", {}) is Dictionary else {}
	overflow = []
	for entry: Variant in data.get("overflow", []):
		if entry is Dictionary:
			overflow.append(Dictionary(entry).duplicate(true))
	transactions = []
	for entry: Variant in data.get("transactions", []):
		if entry is Dictionary:
			transactions.append(Dictionary(entry).duplicate(true))
	processed_keys.clear()
	for key: Variant in data.get("processed_keys", []):
		processed_keys.append(String(key))
	barn_level = clampi(int(data.get("barn_level", 1)), 1, StepCityRuralCatalog.BARN_UPGRADES.size())
	var level_capacity := int(StepCityRuralCatalog.barn_upgrade(barn_level).get("capacity", 80))
	capacity = maxi(maxi(level_capacity, int(data.get("capacity", level_capacity))), get_used_capacity())
	lifetime_goods_added = maxi(0, int(data.get("lifetime_goods_added", get_used_capacity())))
	lifetime_goods_removed = maxi(0, int(data.get("lifetime_goods_removed", 0)))
	lifetime_goods_sold = maxi(0, int(data.get("lifetime_goods_sold", 0)))
	lifetime_coins_from_sales = maxi(0, int(data.get("lifetime_coins_from_sales", 0)))
	_serial = maxi(0, int(data.get("serial", overflow.size())))
	_trim_history()
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_inventory_state", "errors": errors}
	inventory_changed.emit()
	return {"ok": true}

func _validate_item_map(items: Dictionary) -> Dictionary:
	if items.is_empty():
		return _failure("empty_items", "At least one item is required.")
	for good_id: String in items:
		if not StepCityRuralCatalog.GOODS.has(good_id):
			return _failure("unknown_good", "Unknown barn item: %s" % good_id, {"good_id": good_id})
		if int(items[good_id]) <= 0:
			return _failure("invalid_quantity", "Every item quantity must be positive.", {"good_id": good_id})
	return {"ok": true}

func _sum(items: Dictionary) -> int:
	var total := 0
	for good_id: String in items:
		total += maxi(0, int(items[good_id]))
	return total

func _resource_subset(source: Dictionary, allowed: Array[String]) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in source:
		if resource_id in allowed:
			result[resource_id] = int(source[resource_id])
	return result

func _resource_excluding(source: Dictionary, excluded: Array[String]) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in source:
		if resource_id not in excluded:
			result[resource_id] = int(source[resource_id])
	return result

func _overflow_index(entry_id: String) -> int:
	for index in overflow.size():
		if String(overflow[index].get("id", "")) == entry_id:
			return index
	return -1

func _is_processed(key: String) -> bool:
	return not key.is_empty() and key in processed_keys

func _remember_key(key: String) -> void:
	if key.is_empty() or key in processed_keys:
		return
	processed_keys.append(key)
	while processed_keys.size() > MAX_PROCESSED_KEYS:
		processed_keys.pop_front()

func _record(action: String, payload: Dictionary) -> void:
	transactions.append({
		"action": action,
		"payload": payload.duplicate(true),
		"occurred_at": int(Time.get_unix_time_from_system())
	})
	_trim_history()

func _trim_history() -> void:
	while transactions.size() > MAX_TRANSACTIONS:
		transactions.pop_front()
	while processed_keys.size() > MAX_PROCESSED_KEYS:
		processed_keys.pop_front()
	while overflow.size() > MAX_OVERFLOW_ENTRIES:
		overflow.pop_front()

func _emit_changed() -> void:
	capacity_changed.emit(get_used_capacity(), capacity)
	inventory_changed.emit()

func _failure(reason: String, message: String, details: Dictionary = {}) -> Dictionary:
	var result := {"ok": false, "reason": reason, "message": message}
	for key: String in details:
		result[key] = details[key]
	return result
