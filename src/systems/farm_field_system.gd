class_name StepCityFarmFields
extends RefCounted

## Timed crop fields backed by physical farm-plot buildings. Field state is
## deterministic and independent from UI animation.

signal field_registered(field_id: String)
signal crop_planted(field_id: String, crop_id: String, ready_at: int)
signal crop_watered(field_id: String)
signal crop_fertilized(field_id: String)
signal crop_ready(field_id: String, crop_id: String)
signal crop_harvested(field_id: String, crop_id: String, quantity: int)
signal field_upgraded(field_id: String, level: int)
signal fields_changed

const SCHEMA_VERSION := 1
const STATE_EMPTY := "empty"
const STATE_GROWING := "growing"
const STATE_READY := "ready"
const MAX_FIELD_LEVEL := 5
const MAX_HISTORY := 220

var fields: Dictionary = {}
var crop_harvests: Dictionary = {}
var crop_quantities: Dictionary = {}
var history: Array[Dictionary] = []
var lifetime_harvests := 0
var lifetime_crops_collected := 0
var lifetime_seed_coins := 0
var lifetime_strides_rushing := 0
var _announced_ready: Array[String] = []

func initialize() -> void:
	fields.clear()
	crop_harvests.clear()
	crop_quantities.clear()
	history.clear()
	lifetime_harvests = 0
	lifetime_crops_collected = 0
	lifetime_seed_coins = 0
	lifetime_strides_rushing = 0
	_announced_ready.clear()

func register_field(field_id: String, position: Vector2i = Vector2i.ZERO, plot_id: String = "") -> Dictionary:
	if field_id.is_empty():
		return _failure("field_id_required", "A field building ID is required.")
	if fields.has(field_id):
		var existing: Dictionary = fields[field_id]
		existing["x"] = position.x
		existing["y"] = position.y
		if not plot_id.is_empty():
			existing["plot_id"] = plot_id
		fields[field_id] = existing
		return {"ok": true, "duplicate": true, "field": get_field_view(field_id)}
	var field := {
		"id": field_id,
		"x": position.x,
		"y": position.y,
		"plot_id": plot_id,
		"level": 1,
		"state": STATE_EMPTY,
		"crop_id": "",
		"planted_at": 0,
		"ready_at": 0,
		"base_duration": 0,
		"watered": false,
		"fertilized": false,
		"speed_multiplier": 1.0,
		"yield_bonus": 0,
		"harvest_count": 0,
		"last_harvest_at": 0
	}
	fields[field_id] = field
	_record("field_registered", {"field_id": field_id, "position": [position.x, position.y], "plot_id": plot_id})
	field_registered.emit(field_id)
	fields_changed.emit()
	return {"ok": true, "field": field.duplicate(true)}

func unregister_field(field_id: String, allow_active: bool = false) -> Dictionary:
	if not fields.has(field_id):
		return _failure("field_not_found", "That field does not exist.")
	var field: Dictionary = fields[field_id]
	if String(field.get("state", STATE_EMPTY)) != STATE_EMPTY and not allow_active:
		return _failure("field_in_use", "Harvest this field before removing it.")
	fields.erase(field_id)
	_announced_ready.erase(field_id)
	_record("field_unregistered", {"field_id": field_id})
	fields_changed.emit()
	return {"ok": true, "field_id": field_id}

func update_field_location(field_id: String, position: Vector2i, plot_id: String = "") -> void:
	if not fields.has(field_id):
		return
	fields[field_id]["x"] = position.x
	fields[field_id]["y"] = position.y
	if not plot_id.is_empty():
		fields[field_id]["plot_id"] = plot_id
	fields_changed.emit()

func evaluate_plant(field_id: String, crop_id: String, player_level: int, coin_balance: int) -> Dictionary:
	if not fields.has(field_id):
		return _failure("field_not_found", "Place a crop field first.")
	var field: Dictionary = fields[field_id]
	if String(field.get("state", STATE_EMPTY)) != STATE_EMPTY:
		return _failure("field_busy", "This field already has a crop.")
	var crop := StepCityRuralCatalog.get_crop(crop_id)
	if crop.is_empty():
		return _failure("crop_not_found", "That crop is unavailable.")
	var required_level := int(crop.get("required_level", 1))
	if player_level < required_level:
		return _failure("level_locked", "Reach level %d to plant %s." % [required_level, String(crop.get("short_name", crop_id))], {"required_level": required_level})
	var seed_cost := seed_cost_for(field_id, crop_id)
	if coin_balance < seed_cost:
		return _failure("not_enough_coins", "Planting needs %d Coins." % seed_cost, {"primary_cost": {"coins": seed_cost}})
	return {
		"ok": true,
		"field_id": field_id,
		"crop_id": crop_id,
		"primary_cost": {"coins": seed_cost},
		"base_duration": int(crop.get("grow_seconds", 60)),
		"expected_yield": projected_yield(field_id, crop_id)
	}

func plant(field_id: String, crop_id: String, player_level: int, coin_balance: int, now: int = -1, environment_multiplier: float = 1.0) -> Dictionary:
	var evaluation := evaluate_plant(field_id, crop_id, player_level, coin_balance)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var current_time := _now(now)
	var field: Dictionary = fields[field_id]
	var crop := StepCityRuralCatalog.get_crop(crop_id)
	var mastery := get_crop_mastery(crop_id)
	var field_speed := field_speed_multiplier(int(field.get("level", 1)))
	var mastery_speed := float(mastery.get("time_multiplier", 1.0))
	var combined_speed := clampf(field_speed * mastery_speed * environment_multiplier, 0.30, 2.0)
	var duration := maxi(5, int(round(float(int(crop.get("grow_seconds", 60))) * combined_speed)))
	field["state"] = STATE_GROWING
	field["crop_id"] = crop_id
	field["planted_at"] = current_time
	field["ready_at"] = current_time + duration
	field["base_duration"] = int(crop.get("grow_seconds", duration))
	field["watered"] = false
	field["fertilized"] = false
	field["speed_multiplier"] = combined_speed
	field["yield_bonus"] = 0
	fields[field_id] = field
	lifetime_seed_coins += int(Dictionary(evaluation.get("primary_cost", {})).get("coins", 0))
	_announced_ready.erase(field_id)
	_record("crop_planted", {"field_id": field_id, "crop_id": crop_id, "ready_at": current_time + duration, "duration": duration})
	crop_planted.emit(field_id, crop_id, current_time + duration)
	fields_changed.emit()
	return {
		"ok": true,
		"field_id": field_id,
		"crop_id": crop_id,
		"ready_at": current_time + duration,
		"duration": duration,
		"primary_cost": evaluation.get("primary_cost", {}),
		"expected_yield": projected_yield(field_id, crop_id)
	}

func water(field_id: String, now: int = -1) -> Dictionary:
	if not fields.has(field_id):
		return _failure("field_not_found", "That field does not exist.")
	var field: Dictionary = fields[field_id]
	if String(field.get("state", STATE_EMPTY)) != STATE_GROWING:
		return _failure("not_growing", "Only a growing crop can be watered.")
	if bool(field.get("watered", false)):
		return _failure("already_watered", "This crop has already been watered.")
	var current_time := _now(now)
	var remaining := maxi(0, int(field.get("ready_at", current_time)) - current_time)
	var seconds_saved := maxi(2, int(round(float(remaining) * 0.15)))
	field["ready_at"] = maxi(current_time + 1, int(field.get("ready_at", current_time + 1)) - seconds_saved)
	field["watered"] = true
	field["yield_bonus"] = int(field.get("yield_bonus", 0)) + (1 if int(field.get("level", 1)) >= 3 else 0)
	fields[field_id] = field
	_record("crop_watered", {"field_id": field_id, "seconds_saved": seconds_saved})
	crop_watered.emit(field_id)
	fields_changed.emit()
	return {"ok": true, "field_id": field_id, "seconds_saved": seconds_saved, "ready_at": field["ready_at"]}

func fertilize(field_id: String, available_strides: int, now: int = -1) -> Dictionary:
	if not fields.has(field_id):
		return _failure("field_not_found", "That field does not exist.")
	var field: Dictionary = fields[field_id]
	if String(field.get("state", STATE_EMPTY)) != STATE_GROWING:
		return _failure("not_growing", "Only a growing crop can be fertilized.")
	if bool(field.get("fertilized", false)):
		return _failure("already_fertilized", "This crop is already fertilized.")
	var stride_cost := maxi(1, int(ceil(float(int(field.get("base_duration", 60))) / 600.0)))
	if available_strides < stride_cost:
		return _failure("not_enough_strides", "Fertilizer needs %d Strides." % stride_cost, {"primary_cost": {"strides": stride_cost}})
	var current_time := _now(now)
	var remaining := maxi(0, int(field.get("ready_at", current_time)) - current_time)
	var seconds_saved := maxi(3, int(round(float(remaining) * 0.25)))
	field["ready_at"] = maxi(current_time + 1, int(field.get("ready_at", current_time + 1)) - seconds_saved)
	field["fertilized"] = true
	field["yield_bonus"] = int(field.get("yield_bonus", 0)) + 1
	fields[field_id] = field
	_record("crop_fertilized", {"field_id": field_id, "stride_cost": stride_cost, "seconds_saved": seconds_saved})
	crop_fertilized.emit(field_id)
	fields_changed.emit()
	return {"ok": true, "field_id": field_id, "primary_cost": {"strides": stride_cost}, "seconds_saved": seconds_saved, "ready_at": field["ready_at"]}

func poll(now: int = -1) -> Array[String]:
	var current_time := _now(now)
	var newly_ready: Array[String] = []
	for field_id: String in fields:
		var field: Dictionary = fields[field_id]
		if String(field.get("state", STATE_EMPTY)) != STATE_GROWING:
			continue
		if current_time < int(field.get("ready_at", current_time + 1)):
			continue
		field["state"] = STATE_READY
		fields[field_id] = field
		newly_ready.append(field_id)
		if field_id not in _announced_ready:
			_announced_ready.append(field_id)
			crop_ready.emit(field_id, String(field.get("crop_id", "")))
	if not newly_ready.is_empty():
		fields_changed.emit()
	return newly_ready

func harvest(field_id: String, inventory: StepCityRuralInventory, now: int = -1, yield_multiplier: float = 1.0) -> Dictionary:
	if not fields.has(field_id):
		return _failure("field_not_found", "That field does not exist.")
	poll(now)
	var field: Dictionary = fields[field_id]
	if String(field.get("state", STATE_EMPTY)) != STATE_READY:
		var remaining := maxi(0, int(field.get("ready_at", _now(now))) - _now(now))
		return _failure("crop_not_ready", "This crop is still growing.", {"remaining_seconds": remaining})
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var crop_id := String(field.get("crop_id", ""))
	var crop := StepCityRuralCatalog.get_crop(crop_id)
	var quantity := maxi(1, int(round(float(projected_yield(field_id, crop_id) + int(field.get("yield_bonus", 0))) * clampf(yield_multiplier, 0.5, 3.0))))
	var storage := inventory.add(crop_id, quantity, "crop_harvest", "harvest:%s:%d" % [field_id, int(field.get("planted_at", 0))])
	if not bool(storage.get("ok", false)):
		return storage
	lifetime_harvests += 1
	lifetime_crops_collected += quantity
	crop_harvests[crop_id] = int(crop_harvests.get(crop_id, 0)) + 1
	crop_quantities[crop_id] = int(crop_quantities.get(crop_id, 0)) + quantity
	field["state"] = STATE_EMPTY
	field["crop_id"] = ""
	field["planted_at"] = 0
	field["ready_at"] = 0
	field["base_duration"] = 0
	field["watered"] = false
	field["fertilized"] = false
	field["speed_multiplier"] = 1.0
	field["yield_bonus"] = 0
	field["harvest_count"] = int(field.get("harvest_count", 0)) + 1
	field["last_harvest_at"] = _now(now)
	fields[field_id] = field
	_announced_ready.erase(field_id)
	var xp := int(crop.get("xp", 1)) * quantity
	_record("crop_harvested", {"field_id": field_id, "crop_id": crop_id, "quantity": quantity, "xp": xp})
	crop_harvested.emit(field_id, crop_id, quantity)
	fields_changed.emit()
	return {
		"ok": true,
		"field_id": field_id,
		"crop_id": crop_id,
		"quantity": quantity,
		"farm_xp": xp,
		"mastery": get_crop_mastery(crop_id),
		"storage": storage
	}

func harvest_all(inventory: StepCityRuralInventory, now: int = -1, yield_multiplier: float = 1.0) -> Dictionary:
	poll(now)
	var ready_ids: Array[String] = []
	for field_id: String in fields:
		if String(fields[field_id].get("state", "")) == STATE_READY:
			ready_ids.append(field_id)
	var harvested: Array[Dictionary] = []
	var combined: Dictionary = {}
	var total_xp := 0
	for field_id: String in ready_ids:
		var result := harvest(field_id, inventory, now, yield_multiplier)
		if not bool(result.get("ok", false)):
			return {"ok": false, "reason": result.get("reason", "harvest_failed"), "message": result.get("message", "Harvest stopped."), "harvested": harvested, "goods": combined, "farm_xp": total_xp}
		harvested.append(result)
		var crop_id := String(result.get("crop_id", ""))
		combined[crop_id] = int(combined.get(crop_id, 0)) + int(result.get("quantity", 0))
		total_xp += int(result.get("farm_xp", 0))
	return {"ok": true, "harvested": harvested, "goods": combined, "farm_xp": total_xp}

func plant_all(crop_id: String, player_level: int, coin_balance: int, now: int = -1, environment_multiplier: float = 1.0) -> Dictionary:
	var empty_ids: Array[String] = []
	for field_id: String in fields:
		if String(fields[field_id].get("state", STATE_EMPTY)) == STATE_EMPTY:
			empty_ids.append(field_id)
	if empty_ids.is_empty():
		return _failure("no_empty_fields", "Every field is already planted.")
	var planted: Array[Dictionary] = []
	var total_cost := 0
	var remaining_coins := coin_balance
	for field_id: String in empty_ids:
		var result := plant(field_id, crop_id, player_level, remaining_coins, now, environment_multiplier)
		if not bool(result.get("ok", false)):
			break
		var cost := int(Dictionary(result.get("primary_cost", {})).get("coins", 0))
		remaining_coins -= cost
		total_cost += cost
		planted.append(result)
	if planted.is_empty():
		return _failure("planting_failed", "No fields could be planted.")
	return {"ok": true, "planted": planted, "count": planted.size(), "primary_cost": {"coins": total_cost}}

func rush(field_id: String, available_strides: int, now: int = -1) -> Dictionary:
	if not fields.has(field_id):
		return _failure("field_not_found", "That field does not exist.")
	var field: Dictionary = fields[field_id]
	if String(field.get("state", STATE_EMPTY)) != STATE_GROWING:
		return _failure("not_growing", "Only a growing field can be rushed.")
	var current_time := _now(now)
	var remaining := maxi(0, int(field.get("ready_at", current_time)) - current_time)
	var stride_cost := rush_cost(remaining)
	if available_strides < stride_cost:
		return _failure("not_enough_strides", "Rushing needs %d Strides." % stride_cost, {"primary_cost": {"strides": stride_cost}})
	field["ready_at"] = current_time
	field["state"] = STATE_READY
	fields[field_id] = field
	lifetime_strides_rushing += stride_cost
	if field_id not in _announced_ready:
		_announced_ready.append(field_id)
		crop_ready.emit(field_id, String(field.get("crop_id", "")))
	_record("crop_rushed", {"field_id": field_id, "stride_cost": stride_cost})
	fields_changed.emit()
	return {"ok": true, "field_id": field_id, "primary_cost": {"strides": stride_cost}, "state": STATE_READY}

func rush_cost(remaining_seconds: int) -> int:
	return maxi(1, int(ceil(float(maxi(0, remaining_seconds)) / 180.0)))

func cancel_crop(field_id: String, now: int = -1) -> Dictionary:
	if not fields.has(field_id):
		return _failure("field_not_found", "That field does not exist.")
	var field: Dictionary = fields[field_id]
	if String(field.get("state", STATE_EMPTY)) == STATE_EMPTY:
		return _failure("field_empty", "There is no crop to remove.")
	var crop_id := String(field.get("crop_id", ""))
	var refund := 0
	if String(field.get("state", "")) == STATE_GROWING:
		var progress := get_progress(field_id, now)
		refund = int(floor(float(seed_cost_for(field_id, crop_id)) * maxf(0.0, 0.5 - progress * 0.5)))
	_reset_field_crop(field_id)
	_record("crop_cancelled", {"field_id": field_id, "crop_id": crop_id, "coin_refund": refund})
	fields_changed.emit()
	return {"ok": true, "field_id": field_id, "crop_id": crop_id, "primary_reward": {"coins": refund} if refund > 0 else {}}

func evaluate_upgrade(field_id: String, coin_balance: int, stride_balance: int) -> Dictionary:
	if not fields.has(field_id):
		return _failure("field_not_found", "That field does not exist.")
	var current_level := int(fields[field_id].get("level", 1))
	if current_level >= MAX_FIELD_LEVEL:
		return _failure("max_level", "This field is fully upgraded.")
	var cost := {
		"coins": 80 * current_level * current_level,
		"strides": 3 * current_level
	}
	if coin_balance < int(cost["coins"]) or stride_balance < int(cost["strides"]):
		return _failure("missing_resources", "Upgrade needs %d Coins and %d Strides." % [cost["coins"], cost["strides"]], {"primary_cost": cost})
	return {"ok": true, "field_id": field_id, "next_level": current_level + 1, "primary_cost": cost}

func upgrade(field_id: String, coin_balance: int, stride_balance: int) -> Dictionary:
	var evaluation := evaluate_upgrade(field_id, coin_balance, stride_balance)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var next_level := int(evaluation.get("next_level", 1))
	fields[field_id]["level"] = next_level
	_record("field_upgraded", {"field_id": field_id, "level": next_level})
	field_upgraded.emit(field_id, next_level)
	fields_changed.emit()
	return evaluation

func get_field(field_id: String) -> Dictionary:
	return Dictionary(fields.get(field_id, {})).duplicate(true)

func get_field_view(field_id: String, now: int = -1) -> Dictionary:
	if not fields.has(field_id):
		return {}
	var current_time := _now(now)
	var field: Dictionary = fields[field_id].duplicate(true)
	var crop_id := String(field.get("crop_id", ""))
	field["crop"] = StepCityRuralCatalog.get_crop(crop_id) if not crop_id.is_empty() else {}
	field["progress"] = get_progress(field_id, current_time)
	field["remaining_seconds"] = maxi(0, int(field.get("ready_at", current_time)) - current_time) if String(field.get("state", "")) == STATE_GROWING else 0
	field["projected_yield"] = projected_yield(field_id, crop_id) + int(field.get("yield_bonus", 0)) if not crop_id.is_empty() else 0
	field["rush_stride_cost"] = rush_cost(int(field.get("remaining_seconds", 0))) if int(field.get("remaining_seconds", 0)) > 0 else 0
	return field

func get_fields(now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for field_id: String in fields:
		result.append(get_field_view(field_id, now))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_depth := int(a.get("x", 0)) + int(a.get("y", 0))
		var b_depth := int(b.get("x", 0)) + int(b.get("y", 0))
		return String(a.get("id", "")) < String(b.get("id", "")) if a_depth == b_depth else a_depth < b_depth
	)
	return result

func get_progress(field_id: String, now: int = -1) -> float:
	if not fields.has(field_id):
		return 0.0
	var field: Dictionary = fields[field_id]
	var state := String(field.get("state", STATE_EMPTY))
	if state == STATE_READY:
		return 1.0
	if state != STATE_GROWING:
		return 0.0
	var planted_at := int(field.get("planted_at", 0))
	var ready_at := int(field.get("ready_at", planted_at + 1))
	return clampf(float(_now(now) - planted_at) / float(maxi(1, ready_at - planted_at)), 0.0, 1.0)

func projected_yield(field_id: String, crop_id: String) -> int:
	var crop := StepCityRuralCatalog.get_crop(crop_id)
	if crop.is_empty():
		return 0
	var field_level := int(Dictionary(fields.get(field_id, {})).get("level", 1))
	var level_bonus := (field_level - 1) / 2
	var mastery := get_crop_mastery(crop_id)
	return maxi(1, int(crop.get("base_yield", 1)) + level_bonus + int(mastery.get("yield_bonus", 0)))

func seed_cost_for(field_id: String, crop_id: String) -> int:
	var crop := StepCityRuralCatalog.get_crop(crop_id)
	var field_level := int(Dictionary(fields.get(field_id, {})).get("level", 1))
	var discount := minf(0.20, float(maxi(0, field_level - 1)) * 0.05)
	return maxi(1, int(round(float(int(crop.get("seed_cost", 1))) * (1.0 - discount))))

func field_speed_multiplier(level: int) -> float:
	return clampf(1.0 - float(maxi(0, level - 1)) * 0.06, 0.72, 1.0)

func get_crop_mastery(crop_id: String) -> Dictionary:
	var harvest_count := int(crop_harvests.get(crop_id, 0))
	var mastery := StepCityRuralCatalog.crop_mastery_for_harvests(harvest_count)
	mastery["crop_id"] = crop_id
	mastery["harvests"] = harvest_count
	mastery["quantity"] = int(crop_quantities.get(crop_id, 0))
	var next_tier: Dictionary = {}
	for tier: Dictionary in StepCityRuralCatalog.CROP_MASTERY_TIERS:
		if int(tier.get("harvests", 0)) > harvest_count:
			next_tier = tier.duplicate(true)
			break
	mastery["next_tier"] = next_tier
	mastery["next_progress"] = clampf(float(harvest_count) / float(maxi(1, int(next_tier.get("harvests", harvest_count)))), 0.0, 1.0) if not next_tier.is_empty() else 1.0
	return mastery

func get_summary(now: int = -1) -> Dictionary:
	poll(now)
	var states := {STATE_EMPTY: 0, STATE_GROWING: 0, STATE_READY: 0}
	var next_ready_at := 0
	for field: Dictionary in fields.values():
		var state := String(field.get("state", STATE_EMPTY))
		states[state] = int(states.get(state, 0)) + 1
		if state == STATE_GROWING:
			var ready_at := int(field.get("ready_at", 0))
			if next_ready_at <= 0 or ready_at < next_ready_at:
				next_ready_at = ready_at
	return {
		"field_count": fields.size(),
		"empty": states[STATE_EMPTY],
		"growing": states[STATE_GROWING],
		"ready": states[STATE_READY],
		"next_ready_at": next_ready_at,
		"next_remaining_seconds": maxi(0, next_ready_at - _now(now)) if next_ready_at > 0 else 0,
		"lifetime_harvests": lifetime_harvests,
		"lifetime_crops_collected": lifetime_crops_collected,
		"lifetime_seed_coins": lifetime_seed_coins,
		"lifetime_strides_rushing": lifetime_strides_rushing
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	for field_id: String in fields:
		var field: Dictionary = fields[field_id]
		if String(field.get("id", "")) != field_id:
			errors.append("field key does not match field ID: %s" % field_id)
		var state := String(field.get("state", ""))
		if state not in [STATE_EMPTY, STATE_GROWING, STATE_READY]:
			errors.append("field %s has invalid state" % field_id)
		var crop_id := String(field.get("crop_id", ""))
		if state == STATE_EMPTY and not crop_id.is_empty():
			errors.append("empty field %s still has a crop" % field_id)
		if state != STATE_EMPTY and not StepCityRuralCatalog.CROPS.has(crop_id):
			errors.append("field %s has unknown crop" % field_id)
		if int(field.get("level", 0)) < 1 or int(field.get("level", 0)) > MAX_FIELD_LEVEL:
			errors.append("field %s has invalid level" % field_id)
	for crop_id: String in crop_harvests:
		if not StepCityRuralCatalog.CROPS.has(crop_id) or int(crop_harvests[crop_id]) < 0:
			errors.append("invalid crop mastery entry %s" % crop_id)
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"fields": fields.duplicate(true),
		"crop_harvests": crop_harvests.duplicate(true),
		"crop_quantities": crop_quantities.duplicate(true),
		"history": history.duplicate(true),
		"lifetime_harvests": lifetime_harvests,
		"lifetime_crops_collected": lifetime_crops_collected,
		"lifetime_seed_coins": lifetime_seed_coins,
		"lifetime_strides_rushing": lifetime_strides_rushing,
		"announced_ready": _announced_ready.duplicate()
	}

func restore(data: Dictionary, now: int = -1) -> Dictionary:
	fields = Dictionary(data.get("fields", {})).duplicate(true) if data.get("fields", {}) is Dictionary else {}
	crop_harvests = Dictionary(data.get("crop_harvests", {})).duplicate(true) if data.get("crop_harvests", {}) is Dictionary else {}
	crop_quantities = Dictionary(data.get("crop_quantities", {})).duplicate(true) if data.get("crop_quantities", {}) is Dictionary else {}
	history = []
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	lifetime_harvests = maxi(0, int(data.get("lifetime_harvests", 0)))
	lifetime_crops_collected = maxi(0, int(data.get("lifetime_crops_collected", 0)))
	lifetime_seed_coins = maxi(0, int(data.get("lifetime_seed_coins", 0)))
	lifetime_strides_rushing = maxi(0, int(data.get("lifetime_strides_rushing", 0)))
	_announced_ready.clear()
	for field_id: Variant in data.get("announced_ready", []):
		_announced_ready.append(String(field_id))
	_trim_history()
	poll(now)
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_field_state", "errors": errors}
	fields_changed.emit()
	return {"ok": true}

func _reset_field_crop(field_id: String) -> void:
	if not fields.has(field_id):
		return
	fields[field_id]["state"] = STATE_EMPTY
	fields[field_id]["crop_id"] = ""
	fields[field_id]["planted_at"] = 0
	fields[field_id]["ready_at"] = 0
	fields[field_id]["base_duration"] = 0
	fields[field_id]["watered"] = false
	fields[field_id]["fertilized"] = false
	fields[field_id]["speed_multiplier"] = 1.0
	fields[field_id]["yield_bonus"] = 0
	_announced_ready.erase(field_id)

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
