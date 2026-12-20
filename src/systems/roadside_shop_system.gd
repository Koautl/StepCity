class_name StepCityRoadsideShop
extends RefCounted

## Persistent roadside market where players list barn goods and simulated valley
## visitors buy them over time. Listings are deterministic and work offline;
## future multiplayer can replace visitors without changing the save format.

signal listing_created(listing_id: String, good_id: String, quantity: int)
signal listing_sold(listing_id: String, buyer_name: String, coins: int)
signal listing_cancelled(listing_id: String)
signal proceeds_collected(coins: int)
signal shop_changed

const SCHEMA_VERSION := 1
const BASE_SLOTS := 6
const MAX_SLOTS := 12
const MAX_LISTING_QUANTITY := 20
const MAX_HISTORY := 220
const LISTING_LIFETIME_SECONDS := 24 * 60 * 60

const VISITORS: Array[Dictionary] = [
	{"id": "mara", "name": "Mara", "title": "Village Baker", "likes": ["crop", "ingredient"], "color": "#D68D55"},
	{"id": "rowan", "name": "Rowan", "title": "School Coach", "likes": ["crop", "animal"], "color": "#65A9C7"},
	{"id": "june", "name": "June", "title": "Market Merchant", "likes": ["ingredient", "product"], "color": "#8B75C4"},
	{"id": "niko", "name": "Niko", "title": "River Captain", "likes": ["product", "animal"], "color": "#4C9D9A"},
	{"id": "clover", "name": "Ms. Clover", "title": "Garden Club", "likes": ["crop"], "color": "#72A95B"},
	{"id": "amara", "name": "Amara", "title": "Harbor Chef", "likes": ["animal", "ingredient", "product"], "color": "#D96E65"},
	{"id": "bea", "name": "Bea", "title": "Valley Builder", "likes": ["feed", "crop"], "color": "#D6A13E"},
	{"id": "sol", "name": "Sol", "title": "Train Conductor", "likes": ["product"], "color": "#526FAD"},
	{"id": "tessa", "name": "Tessa", "title": "Festival Planner", "likes": ["product", "ingredient"], "color": "#D96F99"},
	{"id": "hazel", "name": "Hazel", "title": "Town Mayor", "likes": ["crop", "animal", "ingredient", "product"], "color": "#B77D45"}
]

var listings: Dictionary = {}
var slot_listing_ids: Array[String] = []
var history: Array[Dictionary] = []
var shop_level := 1
var slot_count := BASE_SLOTS
var reputation := 0
var unclaimed_coins := 0
var seed := 48271
var sequence := 0
var lifetime_listed := 0
var lifetime_sold := 0
var lifetime_cancelled := 0
var lifetime_goods_sold := 0
var lifetime_coins_earned := 0
var lifetime_advertisements := 0
var last_poll_at := 0

func initialize(seed_value: int = 48271, now: int = -1) -> void:
	listings.clear()
	slot_listing_ids.clear()
	history.clear()
	shop_level = 1
	slot_count = BASE_SLOTS
	reputation = 0
	unclaimed_coins = 0
	seed = seed_value
	sequence = 0
	lifetime_listed = 0
	lifetime_sold = 0
	lifetime_cancelled = 0
	lifetime_goods_sold = 0
	lifetime_coins_earned = 0
	lifetime_advertisements = 0
	last_poll_at = _now(now)
	_resize_slots()

func suggested_unit_price(good_id: String) -> int:
	var good := StepCityRuralCatalog.get_good(good_id)
	if good.is_empty():
		return 0
	var reputation_bonus := 1.0 + minf(0.20, float(reputation) * 0.001)
	return maxi(1, int(round(float(int(good.get("sell_price", 1))) * 1.25 * reputation_bonus)))

func price_bounds(good_id: String) -> Vector2i:
	var base := int(StepCityRuralCatalog.get_good(good_id).get("sell_price", 0))
	if base <= 0:
		return Vector2i.ZERO
	return Vector2i(maxi(1, int(floor(float(base) * 0.5))), maxi(2, int(ceil(float(base) * 3.0))))

func evaluate_listing(slot: int, good_id: String, quantity: int, unit_price: int, inventory: StepCityRuralInventory) -> Dictionary:
	if slot < 0 or slot >= slot_count:
		return _failure("slot_invalid", "Choose an open roadside-shop crate.")
	if not String(slot_listing_ids[slot]).is_empty():
		return _failure("slot_occupied", "Collect or cancel this crate first.")
	var good := StepCityRuralCatalog.get_good(good_id)
	if good.is_empty():
		return _failure("unknown_good", "That item cannot be listed for sale.")
	var safe_quantity := clampi(quantity, 1, MAX_LISTING_QUANTITY)
	if inventory == null or inventory.get_available(good_id) < safe_quantity:
		return _failure("missing_goods", "You need %d available %s." % [safe_quantity, String(good.get("name", good_id))], {"required": safe_quantity, "available": inventory.get_available(good_id) if inventory != null else 0})
	var bounds := price_bounds(good_id)
	if unit_price < bounds.x or unit_price > bounds.y:
		return _failure("price_out_of_bounds", "Set a price from %d to %d Coins each." % [bounds.x, bounds.y], {"minimum": bounds.x, "maximum": bounds.y})
	return {
		"ok": true,
		"slot": slot,
		"good_id": good_id,
		"quantity": safe_quantity,
		"unit_price": unit_price,
		"total_price": safe_quantity * unit_price,
		"demand": demand_score(good_id, unit_price)
	}

func create_listing(slot: int, good_id: String, quantity: int, unit_price: int, inventory: StepCityRuralInventory, now: int = -1) -> Dictionary:
	var evaluation := evaluate_listing(slot, good_id, quantity, unit_price, inventory)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var current_time := _now(now)
	sequence += 1
	var listing_id := "stall-%d-%05d" % [current_time, sequence]
	var removal := inventory.remove(good_id, int(evaluation["quantity"]), "roadside_listing", "roadside-list:%s" % listing_id)
	if not bool(removal.get("ok", false)):
		return removal
	var delay := _sale_delay(good_id, int(evaluation["unit_price"]), listing_id)
	var visitor := _select_visitor(good_id, listing_id)
	var listing := {
		"id": listing_id,
		"slot": slot,
		"good_id": good_id,
		"quantity": int(evaluation["quantity"]),
		"unit_price": int(evaluation["unit_price"]),
		"total_price": int(evaluation["total_price"]),
		"status": "listed",
		"listed_at": current_time,
		"sale_due_at": current_time + delay,
		"expires_at": current_time + LISTING_LIFETIME_SECONDS,
		"sold_at": 0,
		"buyer_id": String(visitor.get("id", "visitor")),
		"buyer_name": String(visitor.get("name", "Valley visitor")),
		"buyer_title": String(visitor.get("title", "Valley visitor")),
		"advertised": false,
		"advertisement_count": 0
	}
	listings[listing_id] = listing
	slot_listing_ids[slot] = listing_id
	lifetime_listed += 1
	_record("listing_created", {"listing_id": listing_id, "slot": slot, "good_id": good_id, "quantity": evaluation["quantity"], "unit_price": evaluation["unit_price"]})
	listing_created.emit(listing_id, good_id, int(evaluation["quantity"]))
	shop_changed.emit()
	return {"ok": true, "listing": get_listing_view(listing_id, current_time), "removed": removal}

func cancel_listing(listing_id: String, inventory: StepCityRuralInventory, now: int = -1) -> Dictionary:
	poll(now)
	if not listings.has(listing_id):
		return _failure("listing_not_found", "That market crate is no longer available.")
	var listing: Dictionary = listings[listing_id]
	if String(listing.get("status", "")) != "listed":
		return _failure("listing_not_active", "Sold crates must be collected rather than cancelled.")
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var refund := {String(listing.get("good_id", "")): int(listing.get("quantity", 0))}
	var storage := inventory.add_many(refund, "roadside_cancelled", "roadside-refund:%s" % listing_id)
	if not bool(storage.get("ok", false)):
		return storage
	_clear_listing(listing_id)
	lifetime_cancelled += 1
	_record("listing_cancelled", {"listing_id": listing_id, "refund": refund})
	listing_cancelled.emit(listing_id)
	shop_changed.emit()
	return {"ok": true, "listing_id": listing_id, "refund": refund}

func advertise_listing(listing_id: String, available_strides: int, now: int = -1) -> Dictionary:
	poll(now)
	if not listings.has(listing_id) or String(listings[listing_id].get("status", "")) != "listed":
		return _failure("listing_not_active", "Only an active crate can be advertised.")
	var listing: Dictionary = listings[listing_id]
	var count := int(listing.get("advertisement_count", 0))
	var cost := 2 + count * 2
	if available_strides < cost:
		return _failure("not_enough_strides", "Advertising needs %d Strides." % cost, {"primary_cost": {"strides": cost}})
	var current_time := _now(now)
	var remaining := maxi(1, int(listing.get("sale_due_at", current_time)) - current_time)
	listing["sale_due_at"] = current_time + maxi(5, int(round(float(remaining) * 0.35)))
	listing["advertised"] = true
	listing["advertisement_count"] = count + 1
	listings[listing_id] = listing
	lifetime_advertisements += 1
	_record("listing_advertised", {"listing_id": listing_id, "stride_cost": cost, "new_sale_due_at": listing["sale_due_at"]})
	shop_changed.emit()
	return {"ok": true, "listing_id": listing_id, "sale_due_at": listing["sale_due_at"], "primary_cost": {"strides": cost}}

func poll(now: int = -1) -> Array[String]:
	var current_time := _now(now)
	var newly_sold: Array[String] = []
	for listing_id: String in listings:
		var listing: Dictionary = listings[listing_id]
		if String(listing.get("status", "")) != "listed":
			continue
		if current_time >= int(listing.get("sale_due_at", current_time + 1)):
			listing["status"] = "sold"
			listing["sold_at"] = current_time
			listings[listing_id] = listing
			newly_sold.append(listing_id)
			lifetime_sold += 1
			lifetime_goods_sold += int(listing.get("quantity", 0))
			reputation += _reputation_for_listing(listing)
			_record("listing_sold", {"listing_id": listing_id, "buyer_name": listing.get("buyer_name", "Visitor"), "coins": listing.get("total_price", 0)})
			listing_sold.emit(listing_id, String(listing.get("buyer_name", "Visitor")), int(listing.get("total_price", 0)))
		elif current_time >= int(listing.get("expires_at", current_time + 1)):
			# Expired listings remain cancelable so inventory is never lost.
			listing["status"] = "expired"
			listings[listing_id] = listing
	last_poll_at = maxi(last_poll_at, current_time)
	if not newly_sold.is_empty():
		shop_changed.emit()
	return newly_sold

func collect_listing(listing_id: String, now: int = -1) -> Dictionary:
	poll(now)
	if not listings.has(listing_id):
		return _failure("listing_not_found", "That market sale no longer exists.")
	var listing: Dictionary = listings[listing_id]
	if String(listing.get("status", "")) != "sold":
		return _failure("listing_not_sold", "A visitor has not purchased this crate yet.")
	var coins := maxi(0, int(listing.get("total_price", 0)))
	lifetime_coins_earned += coins
	_clear_listing(listing_id)
	_record("listing_collected", {"listing_id": listing_id, "coins": coins})
	proceeds_collected.emit(coins)
	shop_changed.emit()
	return {"ok": true, "listing_id": listing_id, "listing": listing.duplicate(true), "coins": coins, "primary_reward": {"coins": coins}}

func collect_all(now: int = -1) -> Dictionary:
	poll(now)
	var sold_ids: Array[String] = []
	for listing_id: String in listings:
		if String(listings[listing_id].get("status", "")) == "sold":
			sold_ids.append(listing_id)
	var collected: Array[Dictionary] = []
	var total := 0
	for listing_id: String in sold_ids:
		var result := collect_listing(listing_id, now)
		if bool(result.get("ok", false)):
			collected.append(result)
			total += int(result.get("coins", 0))
	return {"ok": true, "count": collected.size(), "collected": collected, "coins": total, "primary_reward": {"coins": total} if total > 0 else {}}

func recover_expired(listing_id: String, inventory: StepCityRuralInventory, now: int = -1) -> Dictionary:
	poll(now)
	if not listings.has(listing_id) or String(listings[listing_id].get("status", "")) != "expired":
		return _failure("listing_not_expired", "That crate has not expired.")
	var listing: Dictionary = listings[listing_id]
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var goods := {String(listing.get("good_id", "")): int(listing.get("quantity", 0))}
	var storage := inventory.store_or_overflow(goods, "roadside_expired", listing_id)
	if not bool(storage.get("ok", false)):
		return storage
	_clear_listing(listing_id)
	_record("expired_listing_recovered", {"listing_id": listing_id, "goods": goods})
	shop_changed.emit()
	return {"ok": true, "listing_id": listing_id, "goods": goods, "storage": storage}

func get_listing(listing_id: String) -> Dictionary:
	return Dictionary(listings.get(listing_id, {})).duplicate(true)

func get_listing_view(listing_id: String, now: int = -1) -> Dictionary:
	if not listings.has(listing_id):
		return {}
	var current_time := _now(now)
	var listing: Dictionary = listings[listing_id].duplicate(true)
	var good_id := String(listing.get("good_id", ""))
	listing["good"] = StepCityRuralCatalog.get_good(good_id)
	listing["remaining_seconds"] = maxi(0, int(listing.get("sale_due_at", current_time)) - current_time) if String(listing.get("status", "")) == "listed" else 0
	listing["expires_remaining_seconds"] = maxi(0, int(listing.get("expires_at", current_time)) - current_time)
	listing["advertise_stride_cost"] = 2 + int(listing.get("advertisement_count", 0)) * 2
	listing["demand"] = demand_score(good_id, int(listing.get("unit_price", 1)))
	return listing

func get_slots(now: int = -1) -> Array[Dictionary]:
	poll(now)
	var result: Array[Dictionary] = []
	for slot in slot_count:
		var listing_id := String(slot_listing_ids[slot])
		if listing_id.is_empty():
			result.append({"slot": slot, "empty": true})
		else:
			var view := get_listing_view(listing_id, now)
			view["empty"] = false
			result.append(view)
	return result

func demand_score(good_id: String, unit_price: int) -> float:
	var suggested := maxi(1, suggested_unit_price(good_id))
	var price_ratio := float(unit_price) / float(suggested)
	var value := 1.20 - (price_ratio - 0.75) * 0.55
	return clampf(value, 0.25, 1.35)

func get_summary(now: int = -1) -> Dictionary:
	poll(now)
	var active := 0
	var sold := 0
	var expired := 0
	var next_sale_at := 0
	var collectible := 0
	for listing: Dictionary in listings.values():
		match String(listing.get("status", "")):
			"listed":
				active += 1
				var sale_due_at := int(listing.get("sale_due_at", 0))
				if next_sale_at <= 0 or sale_due_at < next_sale_at:
					next_sale_at = sale_due_at
			"sold":
				sold += 1
				collectible += int(listing.get("total_price", 0))
			"expired": expired += 1
	return {
		"level": shop_level,
		"slots": slot_count,
		"open_slots": slot_count - listings.size(),
		"active": active,
		"sold": sold,
		"expired": expired,
		"collectible_coins": collectible,
		"next_sale_at": next_sale_at,
		"next_remaining_seconds": maxi(0, next_sale_at - _now(now)) if next_sale_at > 0 else 0,
		"reputation": reputation,
		"lifetime_listed": lifetime_listed,
		"lifetime_sold": lifetime_sold,
		"lifetime_goods_sold": lifetime_goods_sold,
		"lifetime_coins_earned": lifetime_coins_earned
	}

func evaluate_upgrade(coin_balance: int, stride_balance: int) -> Dictionary:
	if slot_count >= MAX_SLOTS:
		return _failure("max_level", "The roadside shop has every available crate.")
	var next_level := shop_level + 1
	var coin_cost := 500 * next_level * next_level
	var stride_cost := 8 * next_level
	if coin_balance < coin_cost or stride_balance < stride_cost:
		return _failure("not_affordable", "Shop upgrade needs %d Coins and %d Strides." % [coin_cost, stride_cost], {"primary_cost": {"coins": coin_cost, "strides": stride_cost}})
	return {"ok": true, "next_level": next_level, "next_slots": mini(MAX_SLOTS, BASE_SLOTS + (next_level - 1) * 2), "primary_cost": {"coins": coin_cost, "strides": stride_cost}}

func apply_upgrade() -> Dictionary:
	if slot_count >= MAX_SLOTS:
		return _failure("max_level", "The roadside shop is fully upgraded.")
	shop_level += 1
	slot_count = mini(MAX_SLOTS, BASE_SLOTS + (shop_level - 1) * 2)
	_resize_slots()
	_record("shop_upgraded", {"level": shop_level, "slots": slot_count})
	shop_changed.emit()
	return {"ok": true, "level": shop_level, "slots": slot_count}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	if slot_count < BASE_SLOTS or slot_count > MAX_SLOTS or slot_listing_ids.size() != slot_count:
		errors.append("roadside shop slot count is invalid")
	var seen: Dictionary = {}
	for slot in slot_count:
		var listing_id := String(slot_listing_ids[slot])
		if listing_id.is_empty():
			continue
		if not listings.has(listing_id):
			errors.append("shop slot references missing listing %s" % listing_id)
		elif seen.has(listing_id):
			errors.append("listing %s occupies multiple slots" % listing_id)
		seen[listing_id] = true
	for listing_id: String in listings:
		var listing: Dictionary = listings[listing_id]
		if String(listing.get("id", "")) != listing_id:
			errors.append("roadside listing key mismatch %s" % listing_id)
		if not StepCityRuralCatalog.GOODS.has(String(listing.get("good_id", ""))):
			errors.append("roadside listing %s has unknown good" % listing_id)
		if String(listing.get("status", "")) not in ["listed", "sold", "expired"]:
			errors.append("roadside listing %s has invalid status" % listing_id)
		if int(listing.get("quantity", 0)) <= 0 or int(listing.get("unit_price", 0)) <= 0:
			errors.append("roadside listing %s has invalid value" % listing_id)
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"listings": listings.duplicate(true),
		"slot_listing_ids": slot_listing_ids.duplicate(),
		"history": history.duplicate(true),
		"shop_level": shop_level,
		"slot_count": slot_count,
		"reputation": reputation,
		"unclaimed_coins": unclaimed_coins,
		"seed": seed,
		"sequence": sequence,
		"lifetime_listed": lifetime_listed,
		"lifetime_sold": lifetime_sold,
		"lifetime_cancelled": lifetime_cancelled,
		"lifetime_goods_sold": lifetime_goods_sold,
		"lifetime_coins_earned": lifetime_coins_earned,
		"lifetime_advertisements": lifetime_advertisements,
		"last_poll_at": last_poll_at
	}

func restore(data: Dictionary, now: int = -1) -> Dictionary:
	listings = Dictionary(data.get("listings", {})).duplicate(true) if data.get("listings", {}) is Dictionary else {}
	slot_listing_ids.clear()
	for value: Variant in data.get("slot_listing_ids", []): slot_listing_ids.append(String(value))
	history.clear()
	for entry: Variant in data.get("history", []):
		if entry is Dictionary: history.append(Dictionary(entry).duplicate(true))
	shop_level = clampi(int(data.get("shop_level", 1)), 1, 10)
	slot_count = clampi(int(data.get("slot_count", BASE_SLOTS)), BASE_SLOTS, MAX_SLOTS)
	reputation = maxi(0, int(data.get("reputation", 0)))
	unclaimed_coins = maxi(0, int(data.get("unclaimed_coins", 0)))
	seed = int(data.get("seed", 48271))
	sequence = maxi(0, int(data.get("sequence", listings.size())))
	lifetime_listed = maxi(0, int(data.get("lifetime_listed", 0)))
	lifetime_sold = maxi(0, int(data.get("lifetime_sold", 0)))
	lifetime_cancelled = maxi(0, int(data.get("lifetime_cancelled", 0)))
	lifetime_goods_sold = maxi(0, int(data.get("lifetime_goods_sold", 0)))
	lifetime_coins_earned = maxi(0, int(data.get("lifetime_coins_earned", 0)))
	lifetime_advertisements = maxi(0, int(data.get("lifetime_advertisements", 0)))
	last_poll_at = maxi(0, int(data.get("last_poll_at", _now(now))))
	_resize_slots()
	_trim_history()
	poll(now)
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_roadside_shop", "errors": errors}
	shop_changed.emit()
	return {"ok": true}

func _sale_delay(good_id: String, unit_price: int, listing_id: String) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + listing_id.hash() * 31 + good_id.hash() * 7
	var demand := demand_score(good_id, unit_price)
	var base := rng.randi_range(90, 720)
	var reputation_speed := clampf(1.0 - float(reputation) * 0.0015, 0.62, 1.0)
	return maxi(30, int(round(float(base) / demand * reputation_speed)))

func _select_visitor(good_id: String, listing_id: String) -> Dictionary:
	var good := StepCityRuralCatalog.get_good(good_id)
	var category := String(good.get("category", "crop"))
	var preferred: Array[Dictionary] = []
	for visitor: Dictionary in VISITORS:
		if category in Array(visitor.get("likes", [])):
			preferred.append(visitor)
	var pool := preferred if not preferred.is_empty() else VISITORS
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + listing_id.hash() * 13
	return pool[rng.randi_range(0, pool.size() - 1)].duplicate(true)

func _reputation_for_listing(listing: Dictionary) -> int:
	var demand := demand_score(String(listing.get("good_id", "")), int(listing.get("unit_price", 1)))
	return 2 if demand >= 0.95 else 1

func _clear_listing(listing_id: String) -> void:
	if not listings.has(listing_id):
		return
	var slot := int(listings[listing_id].get("slot", -1))
	if slot >= 0 and slot < slot_listing_ids.size() and String(slot_listing_ids[slot]) == listing_id:
		slot_listing_ids[slot] = ""
	listings.erase(listing_id)

func _resize_slots() -> void:
	while slot_listing_ids.size() < slot_count: slot_listing_ids.append("")
	while slot_listing_ids.size() > slot_count: slot_listing_ids.pop_back()

func _record(action: String, payload: Dictionary) -> void:
	history.append({"action": action, "payload": payload.duplicate(true), "occurred_at": int(Time.get_unix_time_from_system())})
	_trim_history()

func _trim_history() -> void:
	while history.size() > MAX_HISTORY: history.pop_front()

func _now(value: int) -> int:
	return value if value >= 0 else int(Time.get_unix_time_from_system())

func _failure(reason: String, message: String, details: Dictionary = {}) -> Dictionary:
	var result := {"ok": false, "reason": reason, "message": message}
	result.merge(details, true)
	return result
