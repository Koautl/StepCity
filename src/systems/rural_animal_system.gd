class_name StepCityRuralAnimals
extends RefCounted

## Habitat-based animal care. Animals are purchased once, fed as a group, and
## produce claimable goods on persistent timers.

signal habitat_registered(habitat_id: String, animal_id: String)
signal animal_purchased(habitat_id: String, animal_id: String, count: int)
signal habitat_fed(habitat_id: String, ready_at: int)
signal animal_products_ready(habitat_id: String)
signal animal_products_collected(habitat_id: String, products: Dictionary)
signal animal_petted(habitat_id: String, affection: int)
signal animals_changed

const SCHEMA_VERSION := 1
const STATE_HUNGRY := "hungry"
const STATE_PRODUCING := "producing"
const STATE_READY := "ready"
const MAX_HISTORY := 200

var habitats: Dictionary = {}
var history: Array[Dictionary] = []
var lifetime_animals_purchased := 0
var lifetime_feed_used := 0
var lifetime_products_collected := 0
var lifetime_strides_rushing := 0
var _announced_ready: Array[String] = []

func initialize() -> void:
	habitats.clear()
	history.clear()
	lifetime_animals_purchased = 0
	lifetime_feed_used = 0
	lifetime_products_collected = 0
	lifetime_strides_rushing = 0
	_announced_ready.clear()

func register_habitat(habitat_id: String, catalog_id: String, building_level: int = 1, position: Vector2i = Vector2i.ZERO) -> Dictionary:
	if habitat_id.is_empty():
		return _failure("habitat_id_required", "An animal building ID is required.")
	var building := StepCityRuralCatalog.get_farm_building(catalog_id)
	if String(building.get("kind", "")) != "habitat":
		return _failure("not_a_habitat", "That building cannot house farm animals.")
	var animal_id := String(building.get("animal", ""))
	var animal := StepCityRuralCatalog.get_animal(animal_id)
	if animal.is_empty():
		return _failure("animal_not_found", "This habitat has no configured animal.")
	var capacity := clampi(int(building.get("slots", animal.get("max_per_habitat", 1))) + (maxi(1, building_level) - 1) / 2, 1, 8)
	if habitats.has(habitat_id):
		habitats[habitat_id]["catalog_id"] = catalog_id
		habitats[habitat_id]["building_level"] = maxi(1, building_level)
		habitats[habitat_id]["capacity"] = capacity
		habitats[habitat_id]["x"] = position.x
		habitats[habitat_id]["y"] = position.y
		return {"ok": true, "duplicate": true, "habitat": get_habitat_view(habitat_id)}
	var habitat := {
		"id": habitat_id,
		"catalog_id": catalog_id,
		"animal_id": animal_id,
		"building_level": maxi(1, building_level),
		"capacity": capacity,
		"animal_count": 0,
		"state": STATE_HUNGRY,
		"fed_at": 0,
		"ready_at": 0,
		"cycle_seconds": int(animal.get("cycle_seconds", 60)),
		"affection": 0,
		"last_pet_day": "",
		"collection_count": 0,
		"x": position.x,
		"y": position.y
	}
	habitats[habitat_id] = habitat
	_record("habitat_registered", {"habitat_id": habitat_id, "catalog_id": catalog_id, "animal_id": animal_id})
	habitat_registered.emit(habitat_id, animal_id)
	animals_changed.emit()
	return {"ok": true, "habitat": habitat.duplicate(true)}

func unregister_habitat(habitat_id: String, allow_occupied: bool = false) -> Dictionary:
	if not habitats.has(habitat_id):
		return _failure("habitat_not_found", "That habitat does not exist.")
	var habitat: Dictionary = habitats[habitat_id]
	if int(habitat.get("animal_count", 0)) > 0 and not allow_occupied:
		return _failure("habitat_occupied", "Move the animals before removing their habitat.")
	habitats.erase(habitat_id)
	_announced_ready.erase(habitat_id)
	_record("habitat_unregistered", {"habitat_id": habitat_id})
	animals_changed.emit()
	return {"ok": true, "habitat_id": habitat_id}

func update_habitat(habitat_id: String, building_level: int, position: Vector2i) -> void:
	if not habitats.has(habitat_id):
		return
	var habitat: Dictionary = habitats[habitat_id]
	var building := StepCityRuralCatalog.get_farm_building(String(habitat.get("catalog_id", "")))
	habitat["building_level"] = maxi(1, building_level)
	habitat["capacity"] = clampi(int(building.get("slots", 1)) + (maxi(1, building_level) - 1) / 2, int(habitat.get("animal_count", 0)), 8)
	habitat["x"] = position.x
	habitat["y"] = position.y
	habitats[habitat_id] = habitat
	animals_changed.emit()

func evaluate_purchase(habitat_id: String, quantity: int, player_level: int, coin_balance: int) -> Dictionary:
	if not habitats.has(habitat_id):
		return _failure("habitat_not_found", "Build an animal habitat first.")
	var safe_quantity := maxi(1, quantity)
	var habitat: Dictionary = habitats[habitat_id]
	var animal := StepCityRuralCatalog.get_animal(String(habitat.get("animal_id", "")))
	var required_level := int(animal.get("required_level", 1))
	if player_level < required_level:
		return _failure("level_locked", "Reach level %d to raise %s." % [required_level, String(animal.get("plural", "animals"))], {"required_level": required_level})
	var available_slots := int(habitat.get("capacity", 1)) - int(habitat.get("animal_count", 0))
	if safe_quantity > available_slots:
		return _failure("habitat_full", "This habitat has room for %d more." % maxi(0, available_slots), {"available_slots": available_slots})
	var owned := int(habitat.get("animal_count", 0))
	var unit_price := int(animal.get("purchase_coins", 50))
	var total_cost := 0
	for index in safe_quantity:
		total_cost += int(round(float(unit_price) * (1.0 + float(owned + index) * 0.12)))
	if coin_balance < total_cost:
		return _failure("not_enough_coins", "These animals cost %d Coins." % total_cost, {"primary_cost": {"coins": total_cost}})
	return {"ok": true, "habitat_id": habitat_id, "animal_id": habitat.get("animal_id", ""), "quantity": safe_quantity, "primary_cost": {"coins": total_cost}}

func purchase(habitat_id: String, quantity: int, player_level: int, coin_balance: int) -> Dictionary:
	var evaluation := evaluate_purchase(habitat_id, quantity, player_level, coin_balance)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var added := int(evaluation.get("quantity", 1))
	habitats[habitat_id]["animal_count"] = int(habitats[habitat_id].get("animal_count", 0)) + added
	lifetime_animals_purchased += added
	_record("animal_purchased", {"habitat_id": habitat_id, "animal_id": evaluation.get("animal_id", ""), "quantity": added})
	animal_purchased.emit(habitat_id, String(evaluation.get("animal_id", "")), int(habitats[habitat_id]["animal_count"]))
	animals_changed.emit()
	return evaluation

func evaluate_feed(habitat_id: String, inventory: StepCityRuralInventory) -> Dictionary:
	if not habitats.has(habitat_id):
		return _failure("habitat_not_found", "That habitat does not exist.")
	var habitat: Dictionary = habitats[habitat_id]
	if int(habitat.get("animal_count", 0)) <= 0:
		return _failure("no_animals", "Purchase an animal before preparing feed.")
	if String(habitat.get("state", STATE_HUNGRY)) != STATE_HUNGRY:
		return _failure("animals_not_hungry", "These animals are already cared for.")
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var animal := StepCityRuralCatalog.get_animal(String(habitat.get("animal_id", "")))
	var unit_feed: Dictionary = animal.get("feed", {})
	var total_feed := _scale_items(unit_feed, int(habitat.get("animal_count", 0)))
	var missing := inventory.missing_items(total_feed)
	if not missing.is_empty():
		return _failure("missing_feed", "Make more animal feed first.", {"missing": missing, "feed": total_feed})
	return {"ok": true, "habitat_id": habitat_id, "feed": total_feed, "cycle_seconds": cycle_duration(habitat_id), "expected_products": expected_products(habitat_id)}

func feed(habitat_id: String, inventory: StepCityRuralInventory, now: int = -1, cycle_multiplier: float = 1.0) -> Dictionary:
	var evaluation := evaluate_feed(habitat_id, inventory)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var consume := inventory.remove_many(evaluation.get("feed", {}), "animal_feed", "animal-feed:%s:%d" % [habitat_id, _now(now)])
	if not bool(consume.get("ok", false)):
		return consume
	var current_time := _now(now)
	var duration := maxi(10, int(round(float(int(evaluation.get("cycle_seconds", 60))) * clampf(cycle_multiplier, 0.25, 3.0))))
	habitats[habitat_id]["state"] = STATE_PRODUCING
	habitats[habitat_id]["fed_at"] = current_time
	habitats[habitat_id]["ready_at"] = current_time + duration
	lifetime_feed_used += _sum(Dictionary(evaluation.get("feed", {})))
	_announced_ready.erase(habitat_id)
	_record("habitat_fed", {"habitat_id": habitat_id, "feed": evaluation.get("feed", {}), "ready_at": current_time + duration})
	habitat_fed.emit(habitat_id, current_time + duration)
	animals_changed.emit()
	return {"ok": true, "habitat_id": habitat_id, "ready_at": current_time + duration, "duration": duration, "feed": evaluation.get("feed", {}), "products": evaluation.get("expected_products", {})}

func poll(now: int = -1) -> Array[String]:
	var current_time := _now(now)
	var newly_ready: Array[String] = []
	for habitat_id: String in habitats:
		var habitat: Dictionary = habitats[habitat_id]
		if String(habitat.get("state", STATE_HUNGRY)) != STATE_PRODUCING:
			continue
		if current_time < int(habitat.get("ready_at", current_time + 1)):
			continue
		habitat["state"] = STATE_READY
		habitats[habitat_id] = habitat
		newly_ready.append(habitat_id)
		if habitat_id not in _announced_ready:
			_announced_ready.append(habitat_id)
			animal_products_ready.emit(habitat_id)
	if not newly_ready.is_empty():
		animals_changed.emit()
	return newly_ready

func collect(habitat_id: String, inventory: StepCityRuralInventory, now: int = -1) -> Dictionary:
	if not habitats.has(habitat_id):
		return _failure("habitat_not_found", "That habitat does not exist.")
	poll(now)
	var habitat: Dictionary = habitats[habitat_id]
	if String(habitat.get("state", STATE_HUNGRY)) != STATE_READY:
		return _failure("products_not_ready", "The animals are not ready yet.", {"remaining_seconds": remaining_seconds(habitat_id, now)})
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var products := expected_products(habitat_id)
	var storage := inventory.add_many(products, "animal_collection", "animal-products:%s:%d" % [habitat_id, int(habitat.get("fed_at", 0))])
	if not bool(storage.get("ok", false)):
		return storage
	habitat["state"] = STATE_HUNGRY
	habitat["fed_at"] = 0
	habitat["ready_at"] = 0
	habitat["collection_count"] = int(habitat.get("collection_count", 0)) + 1
	habitat["affection"] = mini(100, int(habitat.get("affection", 0)) + 2)
	habitats[habitat_id] = habitat
	_announced_ready.erase(habitat_id)
	var quantity := _sum(products)
	lifetime_products_collected += quantity
	var animal := StepCityRuralCatalog.get_animal(String(habitat.get("animal_id", "")))
	var xp := int(animal.get("xp", 1)) * int(habitat.get("animal_count", 0))
	_record("animal_products_collected", {"habitat_id": habitat_id, "products": products, "farm_xp": xp})
	animal_products_collected.emit(habitat_id, products.duplicate(true))
	animals_changed.emit()
	return {"ok": true, "habitat_id": habitat_id, "products": products, "farm_xp": xp, "storage": storage}

func pet(habitat_id: String, day_key: String = "") -> Dictionary:
	if not habitats.has(habitat_id):
		return _failure("habitat_not_found", "That habitat does not exist.")
	if int(habitats[habitat_id].get("animal_count", 0)) <= 0:
		return _failure("no_animals", "There are no animals here yet.")
	var safe_day := day_key if not day_key.is_empty() else Time.get_date_string_from_system()
	if String(habitats[habitat_id].get("last_pet_day", "")) == safe_day:
		return _failure("already_petted", "You already visited these animals today.")
	habitats[habitat_id]["last_pet_day"] = safe_day
	habitats[habitat_id]["affection"] = mini(100, int(habitats[habitat_id].get("affection", 0)) + 5)
	var affection := int(habitats[habitat_id]["affection"])
	_record("animal_petted", {"habitat_id": habitat_id, "day_key": safe_day, "affection": affection})
	animal_petted.emit(habitat_id, affection)
	animals_changed.emit()
	return {"ok": true, "habitat_id": habitat_id, "affection": affection, "farm_xp": 2}

func rush(habitat_id: String, available_strides: int, now: int = -1) -> Dictionary:
	if not habitats.has(habitat_id):
		return _failure("habitat_not_found", "That habitat does not exist.")
	var habitat: Dictionary = habitats[habitat_id]
	if String(habitat.get("state", STATE_HUNGRY)) != STATE_PRODUCING:
		return _failure("not_producing", "Only an active animal timer can be rushed.")
	var cost := rush_cost(remaining_seconds(habitat_id, now))
	if available_strides < cost:
		return _failure("not_enough_strides", "Rushing needs %d Strides." % cost, {"primary_cost": {"strides": cost}})
	habitat["state"] = STATE_READY
	habitat["ready_at"] = _now(now)
	habitats[habitat_id] = habitat
	lifetime_strides_rushing += cost
	if habitat_id not in _announced_ready:
		_announced_ready.append(habitat_id)
		animal_products_ready.emit(habitat_id)
	_record("animal_cycle_rushed", {"habitat_id": habitat_id, "stride_cost": cost})
	animals_changed.emit()
	return {"ok": true, "habitat_id": habitat_id, "primary_cost": {"strides": cost}, "state": STATE_READY}

func rush_cost(remaining: int) -> int:
	return maxi(1, int(ceil(float(maxi(0, remaining)) / 300.0)))

func cycle_duration(habitat_id: String) -> int:
	if not habitats.has(habitat_id):
		return 0
	var habitat: Dictionary = habitats[habitat_id]
	var animal := StepCityRuralCatalog.get_animal(String(habitat.get("animal_id", "")))
	var building_level := int(habitat.get("building_level", 1))
	var affection := int(habitat.get("affection", 0))
	var level_multiplier := clampf(1.0 - float(maxi(0, building_level - 1)) * 0.04, 0.75, 1.0)
	var affection_multiplier := clampf(1.0 - float(affection) * 0.0015, 0.85, 1.0)
	return maxi(10, int(round(float(int(animal.get("cycle_seconds", 60))) * level_multiplier * affection_multiplier)))

func expected_products(habitat_id: String) -> Dictionary:
	if not habitats.has(habitat_id):
		return {}
	var habitat: Dictionary = habitats[habitat_id]
	var animal := StepCityRuralCatalog.get_animal(String(habitat.get("animal_id", "")))
	var count := int(habitat.get("animal_count", 0))
	var products := _scale_items(Dictionary(animal.get("product", {})), count)
	var bonus := int(habitat.get("affection", 0)) / 40
	if bonus > 0 and not products.is_empty():
		var first_good := String(products.keys()[0])
		products[first_good] = int(products[first_good]) + bonus
	return products

func remaining_seconds(habitat_id: String, now: int = -1) -> int:
	if not habitats.has(habitat_id):
		return 0
	var habitat: Dictionary = habitats[habitat_id]
	return maxi(0, int(habitat.get("ready_at", _now(now))) - _now(now)) if String(habitat.get("state", "")) == STATE_PRODUCING else 0

func get_progress(habitat_id: String, now: int = -1) -> float:
	if not habitats.has(habitat_id):
		return 0.0
	var habitat: Dictionary = habitats[habitat_id]
	var state := String(habitat.get("state", STATE_HUNGRY))
	if state == STATE_READY:
		return 1.0
	if state != STATE_PRODUCING:
		return 0.0
	var fed_at := int(habitat.get("fed_at", _now(now)))
	var ready_at := int(habitat.get("ready_at", fed_at + 1))
	return clampf(float(_now(now) - fed_at) / float(maxi(1, ready_at - fed_at)), 0.0, 1.0)

func get_habitat(habitat_id: String) -> Dictionary:
	return Dictionary(habitats.get(habitat_id, {})).duplicate(true)

func get_habitat_view(habitat_id: String, now: int = -1) -> Dictionary:
	if not habitats.has(habitat_id):
		return {}
	var habitat: Dictionary = habitats[habitat_id].duplicate(true)
	var animal_id := String(habitat.get("animal_id", ""))
	habitat["animal"] = StepCityRuralCatalog.get_animal(animal_id)
	habitat["remaining_seconds"] = remaining_seconds(habitat_id, now)
	habitat["progress"] = get_progress(habitat_id, now)
	habitat["products"] = expected_products(habitat_id)
	habitat["feed"] = _scale_items(Dictionary(StepCityRuralCatalog.get_animal(animal_id).get("feed", {})), int(habitat.get("animal_count", 0)))
	habitat["available_slots"] = maxi(0, int(habitat.get("capacity", 0)) - int(habitat.get("animal_count", 0)))
	habitat["rush_stride_cost"] = rush_cost(int(habitat.get("remaining_seconds", 0))) if int(habitat.get("remaining_seconds", 0)) > 0 else 0
	return habitat

func get_habitats(now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for habitat_id: String in habitats:
		result.append(get_habitat_view(habitat_id, now))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_depth := int(a.get("x", 0)) + int(a.get("y", 0))
		var b_depth := int(b.get("x", 0)) + int(b.get("y", 0))
		return String(a.get("id", "")) < String(b.get("id", "")) if a_depth == b_depth else a_depth < b_depth
	)
	return result

func get_summary(now: int = -1) -> Dictionary:
	poll(now)
	var animal_count := 0
	var hungry := 0
	var producing := 0
	var ready := 0
	var next_ready_at := 0
	for habitat: Dictionary in habitats.values():
		animal_count += int(habitat.get("animal_count", 0))
		match String(habitat.get("state", STATE_HUNGRY)):
			STATE_HUNGRY: hungry += 1
			STATE_PRODUCING:
				producing += 1
				var ready_at := int(habitat.get("ready_at", 0))
				if next_ready_at <= 0 or ready_at < next_ready_at:
					next_ready_at = ready_at
			STATE_READY: ready += 1
	return {
		"habitat_count": habitats.size(),
		"animal_count": animal_count,
		"hungry": hungry,
		"producing": producing,
		"ready": ready,
		"next_ready_at": next_ready_at,
		"next_remaining_seconds": maxi(0, next_ready_at - _now(now)) if next_ready_at > 0 else 0,
		"lifetime_animals_purchased": lifetime_animals_purchased,
		"lifetime_feed_used": lifetime_feed_used,
		"lifetime_products_collected": lifetime_products_collected,
		"lifetime_strides_rushing": lifetime_strides_rushing
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	for habitat_id: String in habitats:
		var habitat: Dictionary = habitats[habitat_id]
		if String(habitat.get("id", "")) != habitat_id:
			errors.append("habitat key mismatch: %s" % habitat_id)
		var animal_id := String(habitat.get("animal_id", ""))
		if not StepCityRuralCatalog.ANIMALS.has(animal_id):
			errors.append("habitat %s has unknown animal" % habitat_id)
		var count := int(habitat.get("animal_count", 0))
		if count < 0 or count > int(habitat.get("capacity", 0)):
			errors.append("habitat %s has invalid animal count" % habitat_id)
		if String(habitat.get("state", "")) not in [STATE_HUNGRY, STATE_PRODUCING, STATE_READY]:
			errors.append("habitat %s has invalid state" % habitat_id)
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"habitats": habitats.duplicate(true),
		"history": history.duplicate(true),
		"lifetime_animals_purchased": lifetime_animals_purchased,
		"lifetime_feed_used": lifetime_feed_used,
		"lifetime_products_collected": lifetime_products_collected,
		"lifetime_strides_rushing": lifetime_strides_rushing,
		"announced_ready": _announced_ready.duplicate()
	}

func restore(data: Dictionary, now: int = -1) -> Dictionary:
	habitats = Dictionary(data.get("habitats", {})).duplicate(true) if data.get("habitats", {}) is Dictionary else {}
	history = []
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	lifetime_animals_purchased = maxi(0, int(data.get("lifetime_animals_purchased", 0)))
	lifetime_feed_used = maxi(0, int(data.get("lifetime_feed_used", 0)))
	lifetime_products_collected = maxi(0, int(data.get("lifetime_products_collected", 0)))
	lifetime_strides_rushing = maxi(0, int(data.get("lifetime_strides_rushing", 0)))
	_announced_ready.clear()
	for habitat_id: Variant in data.get("announced_ready", []):
		_announced_ready.append(String(habitat_id))
	_trim_history()
	poll(now)
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_animal_state", "errors": errors}
	animals_changed.emit()
	return {"ok": true}

func _scale_items(items: Dictionary, multiplier: int) -> Dictionary:
	var result: Dictionary = {}
	for good_id: String in items:
		var quantity := int(items[good_id]) * maxi(0, multiplier)
		if quantity > 0:
			result[good_id] = quantity
	return result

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
