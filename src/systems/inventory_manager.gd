class_name StepCityInventory
extends RefCounted

## Stack-based goods inventory for production outputs, quest items, consumable
## boosts, and cosmetic unlock tokens. Currency remains in StepCityWallet.

signal item_added(item_id: String, amount: int, new_total: int)
signal item_removed(item_id: String, amount: int, new_total: int)
signal capacity_changed(used: int, capacity: int)
signal item_expired(item_id: String, amount: int)
signal inventory_changed()

const SCHEMA_VERSION := 1
const DEFAULT_CAPACITY := 60
const MAX_CAPACITY := 1000
const MAX_TRANSACTIONS := 200

const ITEMS: Dictionary = {
	"bread": {"name": "Fresh Bread", "category": "goods", "stack_size": 20, "sell_price": 18},
	"pastry": {"name": "Berry Pastry", "category": "goods", "stack_size": 20, "sell_price": 32},
	"flour": {"name": "Flour Sack", "category": "goods", "stack_size": 30, "sell_price": 10},
	"planks": {"name": "Smooth Planks", "category": "materials", "stack_size": 30, "sell_price": 16},
	"bricks": {"name": "Fired Bricks", "category": "materials", "stack_size": 30, "sell_price": 20},
	"tools": {"name": "Builder Tools", "category": "materials", "stack_size": 15, "sell_price": 45},
	"flower_bundle": {"name": "Flower Bundle", "category": "goods", "stack_size": 25, "sell_price": 14},
	"picnic_basket": {"name": "Picnic Basket", "category": "goods", "stack_size": 10, "sell_price": 70},
	"lantern_set": {"name": "Lantern Set", "category": "goods", "stack_size": 10, "sell_price": 62},
	"speed_boost_5m": {"name": "5-Minute Speed Boost", "category": "boost", "stack_size": 10, "sell_price": 0},
	"income_boost_1h": {"name": "Town Income Boost", "category": "boost", "stack_size": 5, "sell_price": 0},
	"streak_shield": {"name": "Streak Shield", "category": "consumable", "stack_size": 3, "sell_price": 0},
	"spring_token": {"name": "Spring Token", "category": "event", "stack_size": 99, "sell_price": 0},
	"festival_ticket": {"name": "Festival Ticket", "category": "event", "stack_size": 99, "sell_price": 0},
	"blueprint_fragment": {"name": "Blueprint Fragment", "category": "quest", "stack_size": 50, "sell_price": 0}
}

var quantities: Dictionary = {}
var item_metadata: Dictionary = {}
var capacity := DEFAULT_CAPACITY
var reserved: Dictionary = {}
var transactions: Array[Dictionary] = []
var processed_keys: Array[String] = []

func add(item_id: String, amount: int, reason: String = "grant", idempotency_key: String = "", metadata: Dictionary = {}) -> Dictionary:
	if not ITEMS.has(item_id):
		return {"ok": false, "reason": "unknown_item"}
	if amount <= 0:
		return {"ok": false, "reason": "invalid_amount"}
	if not idempotency_key.is_empty() and idempotency_key in processed_keys:
		return {"ok": true, "duplicate": true, "total": get_quantity(item_id)}
	var available_slots := capacity - get_used_slots()
	var current := get_quantity(item_id)
	var stack_size := int(ITEMS[item_id].get("stack_size", 1))
	var current_slots := _slots_for(current, stack_size)
	var max_total_slots := current_slots + available_slots
	var max_quantity := max_total_slots * stack_size
	var accepted := mini(amount, maxi(0, max_quantity - current))
	if accepted <= 0:
		return {"ok": false, "reason": "inventory_full", "needed_slots": _additional_slots(item_id, amount)}
	quantities[item_id] = current + accepted
	if not metadata.is_empty():
		item_metadata[item_id] = metadata.duplicate(true)
	_remember_key(idempotency_key)
	_record(item_id, accepted, reason)
	item_added.emit(item_id, accepted, int(quantities[item_id]))
	capacity_changed.emit(get_used_slots(), capacity)
	inventory_changed.emit()
	return {"ok": true, "accepted": accepted, "rejected": amount - accepted, "total": int(quantities[item_id]), "partial": accepted < amount}

func add_many(items: Dictionary, reason: String = "grant", idempotency_key: String = "") -> Dictionary:
	if not idempotency_key.is_empty() and idempotency_key in processed_keys:
		return {"ok": true, "duplicate": true}
	var required_slots := 0
	for item_id: String in items:
		if not ITEMS.has(item_id) or int(items[item_id]) <= 0:
			return {"ok": false, "reason": "invalid_item", "item_id": item_id}
		required_slots += _additional_slots(item_id, int(items[item_id]))
	if get_used_slots() + required_slots > capacity:
		return {"ok": false, "reason": "inventory_full", "required_slots": required_slots, "available_slots": capacity - get_used_slots()}
	var results: Dictionary = {}
	for item_id: String in items:
		results[item_id] = add(item_id, int(items[item_id]), reason)
	_remember_key(idempotency_key)
	return {"ok": true, "results": results}

func remove(item_id: String, amount: int, reason: String = "consume", idempotency_key: String = "") -> Dictionary:
	if amount <= 0:
		return {"ok": false, "reason": "invalid_amount"}
	if not idempotency_key.is_empty() and idempotency_key in processed_keys:
		return {"ok": true, "duplicate": true, "total": get_quantity(item_id)}
	var available := get_available(item_id)
	if available < amount:
		return {"ok": false, "reason": "not_enough_items", "available": available, "required": amount}
	quantities[item_id] = get_quantity(item_id) - amount
	if int(quantities[item_id]) <= 0:
		quantities.erase(item_id)
		item_metadata.erase(item_id)
	_remember_key(idempotency_key)
	_record(item_id, -amount, reason)
	item_removed.emit(item_id, amount, get_quantity(item_id))
	capacity_changed.emit(get_used_slots(), capacity)
	inventory_changed.emit()
	return {"ok": true, "total": get_quantity(item_id)}

func remove_many(items: Dictionary, reason: String = "consume", idempotency_key: String = "") -> Dictionary:
	if not can_remove(items):
		return {"ok": false, "reason": "missing_items", "missing": missing_items(items)}
	for item_id: String in items:
		var result := remove(item_id, int(items[item_id]), reason)
		if not bool(result.get("ok", false)):
			return result
	_remember_key(idempotency_key)
	return {"ok": true}

func reserve(reservation_id: String, items: Dictionary) -> Dictionary:
	if reservation_id.is_empty():
		return {"ok": false, "reason": "reservation_id_required"}
	if reserved.has(reservation_id):
		return {"ok": false, "reason": "reservation_exists"}
	if not can_remove(items):
		return {"ok": false, "reason": "missing_items", "missing": missing_items(items)}
	reserved[reservation_id] = {"items": items.duplicate(true), "created_at": int(Time.get_unix_time_from_system())}
	inventory_changed.emit()
	return {"ok": true}

func commit_reservation(reservation_id: String, reason: String = "reserved_consume") -> Dictionary:
	if not reserved.has(reservation_id):
		return {"ok": false, "reason": "unknown_reservation"}
	var items: Dictionary = reserved[reservation_id].get("items", {})
	reserved.erase(reservation_id)
	return remove_many(items, reason, "reservation:%s" % reservation_id)

func release_reservation(reservation_id: String) -> bool:
	if not reserved.has(reservation_id): return false
	reserved.erase(reservation_id); inventory_changed.emit(); return true

func sell(item_id: String, amount: int, wallet: StepCityWallet) -> Dictionary:
	if not ITEMS.has(item_id): return {"ok": false, "reason": "unknown_item"}
	var unit_price := int(ITEMS[item_id].get("sell_price", 0))
	if unit_price <= 0: return {"ok": false, "reason": "not_sellable"}
	if wallet == null: return {"ok": false, "reason": "wallet_required"}
	var removal := remove(item_id, amount, "sell")
	if not bool(removal.get("ok", false)): return removal
	var total_price := unit_price * amount
	var grant := wallet.grant({"coins": total_price}, "inventory_sale")
	if not bool(grant.get("ok", false)):
		add(item_id, amount, "sale_rollback")
		return {"ok": false, "reason": "wallet_rejected"}
	return {"ok": true, "coins": total_price}

func expire_items(now_unix: int = 0) -> Array[Dictionary]:
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	var expired: Array[Dictionary] = []
	for item_id: String in item_metadata.keys():
		var expires_at := int(item_metadata[item_id].get("expires_at", 0))
		if expires_at > 0 and expires_at <= now:
			var amount := get_quantity(item_id)
			quantities.erase(item_id); item_metadata.erase(item_id)
			expired.append({"item_id": item_id, "amount": amount})
			item_expired.emit(item_id, amount)
	if not expired.is_empty(): capacity_changed.emit(get_used_slots(), capacity); inventory_changed.emit()
	return expired

func expand_capacity(new_capacity: int) -> Dictionary:
	if new_capacity <= capacity or new_capacity > MAX_CAPACITY:
		return {"ok": false, "reason": "invalid_capacity"}
	capacity = new_capacity; capacity_changed.emit(get_used_slots(), capacity); inventory_changed.emit(); return {"ok": true}

func get_quantity(item_id: String) -> int: return maxi(0, int(quantities.get(item_id, 0)))
func get_available(item_id: String) -> int:
	var held := 0
	for reservation: Dictionary in reserved.values(): held += int(reservation.get("items", {}).get(item_id, 0))
	return maxi(0, get_quantity(item_id) - held)

func can_remove(items: Dictionary) -> bool: return missing_items(items).is_empty()
func missing_items(items: Dictionary) -> Dictionary:
	var missing: Dictionary = {}
	for item_id: String in items:
		var deficit := int(items[item_id]) - get_available(item_id)
		if deficit > 0: missing[item_id] = deficit
	return missing

func get_used_slots() -> int:
	var used := 0
	for item_id: String in quantities: used += _slots_for(int(quantities[item_id]), int(ITEMS.get(item_id, {}).get("stack_size", 1)))
	return used

func get_items(category: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item_id: String in quantities:
		var definition: Dictionary = ITEMS.get(item_id, {})
		if category.is_empty() or String(definition.get("category", "")) == category:
			var view := definition.duplicate(true); view["id"] = item_id; view["quantity"] = get_quantity(item_id); view["available"] = get_available(item_id); result.append(view)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
	return result

func _additional_slots(item_id: String, amount: int) -> int:
	var stack_size := int(ITEMS[item_id].get("stack_size", 1)); return _slots_for(get_quantity(item_id) + amount, stack_size) - _slots_for(get_quantity(item_id), stack_size)
func _slots_for(amount: int, stack_size: int) -> int: return 0 if amount <= 0 else int(ceil(float(amount) / float(maxi(1, stack_size))))
func _record(item_id: String, delta: int, reason: String) -> void:
	transactions.append({"item_id": item_id, "delta": delta, "reason": reason.left(64), "occurred_at": int(Time.get_unix_time_from_system())}); while transactions.size() > MAX_TRANSACTIONS: transactions.pop_front()
func _remember_key(key: String) -> void:
	if key.is_empty() or key in processed_keys: return
	processed_keys.append(key); while processed_keys.size() > 500: processed_keys.pop_front()

func serialize() -> Dictionary: return {"schema_version": SCHEMA_VERSION, "quantities": quantities.duplicate(true), "item_metadata": item_metadata.duplicate(true), "capacity": capacity, "reserved": reserved.duplicate(true), "transactions": transactions.duplicate(true), "processed_keys": processed_keys.duplicate()}
func restore(data: Dictionary) -> Dictionary:
	quantities = data.get("quantities", {}).duplicate(true) if data.get("quantities", {}) is Dictionary else {}
	item_metadata = data.get("item_metadata", {}).duplicate(true) if data.get("item_metadata", {}) is Dictionary else {}
	capacity = clampi(int(data.get("capacity", DEFAULT_CAPACITY)), DEFAULT_CAPACITY, MAX_CAPACITY)
	reserved = data.get("reserved", {}).duplicate(true) if data.get("reserved", {}) is Dictionary else {}
	transactions = data.get("transactions", []).duplicate(true) if data.get("transactions", []) is Array else []
	processed_keys.clear()
	for key: Variant in data.get("processed_keys", []):
		processed_keys.append(String(key))
	expire_items()
	inventory_changed.emit()
	return {"ok": true}
