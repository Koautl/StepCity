class_name StepCityDeliveryBoard
extends RefCounted

## Deterministic rotating delivery orders that turn farm goods into Coins,
## Strides, XP, expansion materials, and a visible fulfillment streak.

signal board_refreshed(day_key: String)
signal order_completed(order_id: String, reward: Dictionary)
signal order_replaced(order_id: String)
signal order_pinned(order_id: String, pinned: bool)
signal help_requested(order_id: String)
signal delivery_streak_changed(streak: int)
signal deliveries_changed

const SCHEMA_VERSION := 1
const BOARD_SLOTS := 6
const MAX_HISTORY := 250
const MAX_COMPLETED_IDS := 400
const FREE_REPLACE_SECONDS := 15 * 60

var orders: Dictionary = {}
var slot_order_ids: Array[String] = []
var completed_order_ids: Array[String] = []
var pinned_order_ids: Array[String] = []
var help_order_ids: Array[String] = []
var replace_available_at: Dictionary = {}
var history: Array[Dictionary] = []
var board_day_key := ""
var seed := 94621
var sequence := 0
var delivery_streak := 0
var best_delivery_streak := 0
var last_delivery_day := ""
var deliveries_today := 0
var lifetime_deliveries := 0
var lifetime_coins := 0
var lifetime_strides := 0
var lifetime_xp := 0
var lifetime_goods_sent := 0
var daily_bonus_claimed := false

func initialize(player_level: int = 1, day_key: String = "", seed_value: int = 94621, now: int = -1) -> void:
	orders.clear()
	slot_order_ids.clear()
	completed_order_ids.clear()
	pinned_order_ids.clear()
	help_order_ids.clear()
	replace_available_at.clear()
	history.clear()
	seed = seed_value
	sequence = 0
	delivery_streak = 0
	best_delivery_streak = 0
	last_delivery_day = ""
	deliveries_today = 0
	lifetime_deliveries = 0
	lifetime_coins = 0
	lifetime_strides = 0
	lifetime_xp = 0
	lifetime_goods_sent = 0
	daily_bonus_claimed = false
	refresh_day(player_level, day_key, now, true)

func refresh_day(player_level: int, day_key: String = "", now: int = -1, force: bool = false) -> Dictionary:
	var safe_day := day_key if not day_key.is_empty() else Time.get_date_string_from_system()
	if safe_day == board_day_key and not force and slot_order_ids.size() == BOARD_SLOTS:
		return {"ok": true, "duplicate": true, "orders": get_orders()}
	board_day_key = safe_day
	deliveries_today = 0
	daily_bonus_claimed = false
	var carried: Array[String] = []
	for order_id: String in slot_order_ids:
		if order_id in pinned_order_ids and orders.has(order_id):
			carried.append(order_id)
	var old_orders := orders.duplicate(true)
	orders.clear()
	slot_order_ids.clear()
	for order_id: String in carried:
		orders[order_id] = old_orders[order_id]
		slot_order_ids.append(order_id)
	while slot_order_ids.size() < BOARD_SLOTS:
		var order := _generate_order(player_level, slot_order_ids.size(), safe_day, now)
		orders[String(order["id"])] = order
		slot_order_ids.append(String(order["id"]))
	_record("board_refreshed", {"day_key": safe_day, "player_level": player_level, "carried": carried})
	board_refreshed.emit(safe_day)
	deliveries_changed.emit()
	return {"ok": true, "orders": get_orders(), "carried": carried}

func evaluate_order(order_id: String, inventory: StepCityRuralInventory) -> Dictionary:
	if not orders.has(order_id):
		return _failure("order_not_found", "That delivery has already left the board.")
	if order_id in completed_order_ids:
		return _failure("order_completed", "That delivery was already completed.")
	if inventory == null:
		return _failure("inventory_required", "The barn is unavailable.")
	var order: Dictionary = orders[order_id]
	var items: Dictionary = order.get("items", {})
	var contributed: Dictionary = order.get("help_contributions", {})
	var player_items: Dictionary = {}
	for good_id: String in items:
		var quantity := maxi(0, int(items[good_id]) - int(contributed.get(good_id, 0)))
		if quantity > 0:
			player_items[good_id] = quantity
	var missing := inventory.missing_items(player_items)
	if not missing.is_empty():
		return _failure("missing_goods", "Produce the remaining goods before sending this delivery.", {"missing": missing, "items": items.duplicate(true), "player_items": player_items})
	return {"ok": true, "order": get_order_view(order_id, inventory), "items": items.duplicate(true), "player_items": player_items, "reward": Dictionary(order.get("reward", {})).duplicate(true)}

func complete(order_id: String, inventory: StepCityRuralInventory, player_level: int, weekly_steps: int = 0, day_key: String = "", now: int = -1, external_reward_multiplier: float = 1.0) -> Dictionary:
	var evaluation := evaluate_order(order_id, inventory)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var order: Dictionary = orders[order_id]
	var items: Dictionary = order.get("items", {})
	var contributed: Dictionary = order.get("help_contributions", {})
	var player_items: Dictionary = {}
	for good_id: String in items:
		var quantity := maxi(0, int(items[good_id]) - int(contributed.get(good_id, 0)))
		if quantity > 0:
			player_items[good_id] = quantity
	var consume := {"ok": true}
	if not player_items.is_empty():
		consume = inventory.remove_many(player_items, "delivery_order", "delivery:%s" % order_id)
	if not bool(consume.get("ok", false)):
		return consume
	var safe_day := day_key if not day_key.is_empty() else Time.get_date_string_from_system()
	_update_streak(safe_day)
	var reward: Dictionary = Dictionary(order.get("reward", {})).duplicate(true)
	var movement_bonus := movement_reward_multiplier(weekly_steps)
	reward["coins"] = int(round(float(int(reward.get("coins", 0))) * movement_bonus * clampf(external_reward_multiplier, 0.5, 3.0)))
	if delivery_streak > 0 and delivery_streak % 5 == 0:
		reward["strides"] = int(reward.get("strides", 0)) + maxi(1, delivery_streak / 5)
	if deliveries_today >= 2:
		reward["coins"] = int(round(float(int(reward.get("coins", 0))) * 1.05))
	completed_order_ids.append(order_id)
	pinned_order_ids.erase(order_id)
	help_order_ids.erase(order_id)
	lifetime_deliveries += 1
	deliveries_today += 1
	lifetime_coins += int(reward.get("coins", 0))
	lifetime_strides += int(reward.get("strides", 0))
	lifetime_xp += int(reward.get("city_xp", 0))
	lifetime_goods_sent += _sum(player_items)
	var slot := slot_order_ids.find(order_id)
	orders.erase(order_id)
	if slot >= 0:
		var replacement := _generate_order(player_level, slot, board_day_key, now)
		orders[String(replacement["id"])] = replacement
		slot_order_ids[slot] = String(replacement["id"])
	_trim_completed()
	_record("order_completed", {"order_id": order_id, "items": items.duplicate(true), "player_items": player_items.duplicate(true), "reward": reward.duplicate(true), "movement_multiplier": movement_bonus, "external_multiplier": external_reward_multiplier, "streak": delivery_streak})
	order_completed.emit(order_id, reward.duplicate(true))
	deliveries_changed.emit()
	return {
		"ok": true,
		"order": order.duplicate(true),
		"items": items.duplicate(true),
		"player_items": player_items.duplicate(true),
		"reward": reward,
		"primary_reward": reward.duplicate(true),
		"movement_multiplier": movement_bonus,
		"streak": delivery_streak,
		"daily_progress": daily_bonus_progress(),
		"replacement_id": slot_order_ids[slot] if slot >= 0 else ""
	}

func replace(order_id: String, player_level: int, available_coins: int, now: int = -1, force_cost: int = -1) -> Dictionary:
	if not orders.has(order_id):
		return _failure("order_not_found", "That delivery is no longer available.")
	if order_id in pinned_order_ids:
		return _failure("order_pinned", "Unpin this delivery before replacing it.")
	var current_time := _now(now)
	var free_at := int(replace_available_at.get(order_id, 0))
	var coin_cost := force_cost if force_cost >= 0 else (0 if current_time >= free_at else maxi(10, int(ceil(float(free_at - current_time) / 60.0)) * 2))
	if available_coins < coin_cost:
		return _failure("not_enough_coins", "Replacing now costs %d Coins." % coin_cost, {"primary_cost": {"coins": coin_cost}})
	var slot := slot_order_ids.find(order_id)
	if slot < 0:
		return _failure("order_slot_missing", "The delivery board needs to refresh.")
	orders.erase(order_id)
	help_order_ids.erase(order_id)
	replace_available_at.erase(order_id)
	var replacement := _generate_order(player_level, slot, board_day_key, current_time)
	var replacement_id := String(replacement["id"])
	orders[replacement_id] = replacement
	slot_order_ids[slot] = replacement_id
	replace_available_at[replacement_id] = current_time + FREE_REPLACE_SECONDS
	_record("order_replaced", {"old_order_id": order_id, "new_order_id": replacement_id, "coin_cost": coin_cost})
	order_replaced.emit(replacement_id)
	deliveries_changed.emit()
	return {"ok": true, "old_order_id": order_id, "order": replacement.duplicate(true), "primary_cost": {"coins": coin_cost} if coin_cost > 0 else {}, "next_free_at": current_time + FREE_REPLACE_SECONDS}

func toggle_pin(order_id: String) -> Dictionary:
	if not orders.has(order_id):
		return _failure("order_not_found", "That delivery is no longer available.")
	var pinned := order_id not in pinned_order_ids
	if pinned:
		if pinned_order_ids.size() >= 2:
			return _failure("pin_limit", "You can pin up to two deliveries.")
		pinned_order_ids.append(order_id)
	else:
		pinned_order_ids.erase(order_id)
	_record("order_pin_toggled", {"order_id": order_id, "pinned": pinned})
	order_pinned.emit(order_id, pinned)
	deliveries_changed.emit()
	return {"ok": true, "order_id": order_id, "pinned": pinned}

func request_help(order_id: String) -> Dictionary:
	if not orders.has(order_id):
		return _failure("order_not_found", "That delivery is no longer available.")
	if order_id in help_order_ids:
		return _failure("help_already_requested", "Neighbors can already see this request.")
	if help_order_ids.size() >= 3:
		return _failure("help_limit", "Only three delivery requests can ask for help at once.")
	help_order_ids.append(order_id)
	_record("delivery_help_requested", {"order_id": order_id})
	help_requested.emit(order_id)
	deliveries_changed.emit()
	return {"ok": true, "order_id": order_id, "privacy": "Only requested goods are shared; step totals remain private."}

func cancel_help(order_id: String) -> Dictionary:
	if order_id not in help_order_ids:
		return _failure("help_not_active", "This delivery is not asking for help.")
	help_order_ids.erase(order_id)
	_record("delivery_help_cancelled", {"order_id": order_id})
	deliveries_changed.emit()
	return {"ok": true, "order_id": order_id}

func contribute_help(order_id: String, contribution: Dictionary, inventory: StepCityRuralInventory, helper_id: String = "neighbor") -> Dictionary:
	if order_id not in help_order_ids or not orders.has(order_id):
		return _failure("help_not_active", "This delivery is not accepting neighbor help.")
	var order: Dictionary = orders[order_id]
	var required: Dictionary = order.get("items", {})
	var accepted: Dictionary = {}
	for good_id: String in contribution:
		var remaining := maxi(0, int(required.get(good_id, 0)) - int(Dictionary(order.get("help_contributions", {})).get(good_id, 0)))
		var quantity := mini(remaining, maxi(0, int(contribution[good_id])))
		if quantity > 0:
			accepted[good_id] = quantity
	if accepted.is_empty():
		return _failure("nothing_needed", "Those goods are not needed for this delivery.")
	if inventory == null or not inventory.can_remove(accepted):
		return _failure("missing_goods", "The helper does not have those goods.")
	var removal := inventory.remove_many(accepted, "neighbor_delivery_help", "delivery-help:%s:%s" % [order_id, helper_id])
	if not bool(removal.get("ok", false)):
		return removal
	var totals: Dictionary = order.get("help_contributions", {})
	for good_id: String in accepted:
		totals[good_id] = int(totals.get(good_id, 0)) + int(accepted[good_id])
	order["help_contributions"] = totals
	orders[order_id] = order
	_record("delivery_help_contributed", {"order_id": order_id, "helper_id": helper_id, "items": accepted})
	deliveries_changed.emit()
	return {"ok": true, "order_id": order_id, "items": accepted, "helper_reward": {"coins": maxi(5, StepCityRuralCatalog.base_order_value(accepted) / 3), "neighbor_token": 1}}

func claim_daily_bonus() -> Dictionary:
	if daily_bonus_claimed:
		return _failure("bonus_claimed", "Today's delivery bonus was already claimed.")
	if deliveries_today < 4:
		return _failure("bonus_not_ready", "Complete %d more deliveries today." % (4 - deliveries_today))
	daily_bonus_claimed = true
	var reward := {"coins": 120 + deliveries_today * 15, "strides": 6, "permit_fragment": 1}
	_record("daily_delivery_bonus", {"deliveries": deliveries_today, "reward": reward})
	deliveries_changed.emit()
	return {"ok": true, "reward": reward.duplicate(true), "primary_reward": {"coins": reward["coins"], "strides": reward["strides"]}, "material_reward": {"permit_fragment": 1}}

func daily_bonus_progress() -> Dictionary:
	return {"current": mini(deliveries_today, 4), "target": 4, "ready": deliveries_today >= 4 and not daily_bonus_claimed, "claimed": daily_bonus_claimed}

func get_order(order_id: String) -> Dictionary:
	return Dictionary(orders.get(order_id, {})).duplicate(true)

func get_order_view(order_id: String, inventory: StepCityRuralInventory = null, now: int = -1) -> Dictionary:
	if not orders.has(order_id):
		return {}
	var order: Dictionary = orders[order_id].duplicate(true)
	var item_views: Array[Dictionary] = []
	var complete := true
	for good_id: String in Dictionary(order.get("items", {})):
		var required := int(order["items"][good_id])
		var contributed := int(Dictionary(order.get("help_contributions", {})).get(good_id, 0))
		var player_required := maxi(0, required - contributed)
		var owned := inventory.get_available(good_id) if inventory != null else 0
		var good := StepCityRuralCatalog.get_good(good_id)
		good["id"] = good_id
		good["required"] = required
		good["contributed"] = contributed
		good["player_required"] = player_required
		good["owned"] = owned
		good["enough"] = owned >= player_required
		if owned < player_required:
			complete = false
		item_views.append(good)
	order["item_views"] = item_views
	order["fulfillable"] = complete
	order["pinned"] = order_id in pinned_order_ids
	order["help_requested"] = order_id in help_order_ids
	var free_at := int(replace_available_at.get(order_id, 0))
	order["replace_free_at"] = free_at
	order["replace_remaining_seconds"] = maxi(0, free_at - _now(now))
	order["replace_coin_cost"] = 0 if _now(now) >= free_at else maxi(10, int(ceil(float(free_at - _now(now)) / 60.0)) * 2)
	return order

func get_orders(inventory: StepCityRuralInventory = null, now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for order_id: String in slot_order_ids:
		if orders.has(order_id):
			result.append(get_order_view(order_id, inventory, now))
	return result

func get_summary(inventory: StepCityRuralInventory = null, now: int = -1) -> Dictionary:
	var fulfillable := 0
	for order: Dictionary in get_orders(inventory, now):
		if bool(order.get("fulfillable", false)):
			fulfillable += 1
	return {
		"day_key": board_day_key,
		"order_count": slot_order_ids.size(),
		"fulfillable": fulfillable,
		"pinned": pinned_order_ids.size(),
		"help_requested": help_order_ids.size(),
		"delivery_streak": delivery_streak,
		"best_delivery_streak": best_delivery_streak,
		"deliveries_today": deliveries_today,
		"daily_bonus": daily_bonus_progress(),
		"lifetime_deliveries": lifetime_deliveries,
		"lifetime_coins": lifetime_coins,
		"lifetime_strides": lifetime_strides,
		"lifetime_xp": lifetime_xp,
		"lifetime_goods_sent": lifetime_goods_sent
	}

func movement_reward_multiplier(weekly_steps: int) -> float:
	if weekly_steps >= 70000:
		return 1.20
	if weekly_steps >= 40000:
		return 1.15
	if weekly_steps >= 20000:
		return 1.10
	if weekly_steps >= 7000:
		return 1.05
	return 1.0

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	if slot_order_ids.size() > BOARD_SLOTS:
		errors.append("delivery board exceeds slot count")
	for order_id: String in slot_order_ids:
		if not orders.has(order_id):
			errors.append("slot references missing order %s" % order_id)
	for order_id: String in orders:
		var order: Dictionary = orders[order_id]
		if String(order.get("id", "")) != order_id:
			errors.append("order key mismatch: %s" % order_id)
		for good_id: String in Dictionary(order.get("items", {})):
			if not StepCityRuralCatalog.GOODS.has(good_id) or int(order["items"][good_id]) <= 0:
				errors.append("order %s has invalid good %s" % [order_id, good_id])
	for order_id: String in pinned_order_ids:
		if not orders.has(order_id):
			errors.append("pinned order %s is missing" % order_id)
	for order_id: String in help_order_ids:
		if not orders.has(order_id):
			errors.append("help order %s is missing" % order_id)
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"orders": orders.duplicate(true),
		"slot_order_ids": slot_order_ids.duplicate(),
		"completed_order_ids": completed_order_ids.duplicate(),
		"pinned_order_ids": pinned_order_ids.duplicate(),
		"help_order_ids": help_order_ids.duplicate(),
		"replace_available_at": replace_available_at.duplicate(true),
		"history": history.duplicate(true),
		"board_day_key": board_day_key,
		"seed": seed,
		"sequence": sequence,
		"delivery_streak": delivery_streak,
		"best_delivery_streak": best_delivery_streak,
		"last_delivery_day": last_delivery_day,
		"deliveries_today": deliveries_today,
		"lifetime_deliveries": lifetime_deliveries,
		"lifetime_coins": lifetime_coins,
		"lifetime_strides": lifetime_strides,
		"lifetime_xp": lifetime_xp,
		"lifetime_goods_sent": lifetime_goods_sent,
		"daily_bonus_claimed": daily_bonus_claimed
	}

func restore(data: Dictionary, player_level: int = 1, now: int = -1) -> Dictionary:
	orders = Dictionary(data.get("orders", {})).duplicate(true) if data.get("orders", {}) is Dictionary else {}
	slot_order_ids = _string_array(data.get("slot_order_ids", []))
	completed_order_ids = _string_array(data.get("completed_order_ids", []))
	pinned_order_ids = _string_array(data.get("pinned_order_ids", []))
	help_order_ids = _string_array(data.get("help_order_ids", []))
	replace_available_at = Dictionary(data.get("replace_available_at", {})).duplicate(true) if data.get("replace_available_at", {}) is Dictionary else {}
	history = []
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	board_day_key = String(data.get("board_day_key", ""))
	seed = int(data.get("seed", 94621))
	sequence = maxi(0, int(data.get("sequence", orders.size())))
	delivery_streak = maxi(0, int(data.get("delivery_streak", 0)))
	best_delivery_streak = maxi(delivery_streak, int(data.get("best_delivery_streak", delivery_streak)))
	last_delivery_day = String(data.get("last_delivery_day", ""))
	deliveries_today = maxi(0, int(data.get("deliveries_today", 0)))
	lifetime_deliveries = maxi(0, int(data.get("lifetime_deliveries", 0)))
	lifetime_coins = maxi(0, int(data.get("lifetime_coins", 0)))
	lifetime_strides = maxi(0, int(data.get("lifetime_strides", 0)))
	lifetime_xp = maxi(0, int(data.get("lifetime_xp", 0)))
	lifetime_goods_sent = maxi(0, int(data.get("lifetime_goods_sent", 0)))
	daily_bonus_claimed = bool(data.get("daily_bonus_claimed", false))
	_trim_completed()
	_trim_history()
	var today := Time.get_date_string_from_system()
	if board_day_key != today or slot_order_ids.size() != BOARD_SLOTS:
		refresh_day(player_level, today, now)
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_delivery_state", "errors": errors}
	deliveries_changed.emit()
	return {"ok": true}

func _generate_order(player_level: int, slot: int, day_key: String, now: int = -1) -> Dictionary:
	sequence += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + day_key.hash() * 31 + sequence * 1009 + slot * 97
	var archetype := _weighted_archetype(player_level, rng)
	var category_pool: Array = archetype.get("categories", ["crop"])
	var item_range: Array = archetype.get("item_count", [1, 2])
	var target_count := rng.randi_range(int(item_range[0]), int(item_range[1]))
	var candidates: Array[String] = []
	for category_value: Variant in category_pool:
		for good_id: String in _goods_for_level_category(String(category_value), player_level):
			if good_id not in candidates:
				candidates.append(good_id)
	if candidates.is_empty():
		candidates = StepCityRuralCatalog.crop_ids_for_level(player_level)
	_shuffle(candidates, rng)
	var items: Dictionary = {}
	var quantity_range: Array = archetype.get("quantity", [1, 3])
	for index in mini(target_count, candidates.size()):
		var good_id := candidates[index]
		var base_quantity := rng.randi_range(int(quantity_range[0]), int(quantity_range[1]))
		var price := int(StepCityRuralCatalog.get_good(good_id).get("sell_price", 1))
		var difficulty_scale := clampf(18.0 / float(maxi(2, price)), 0.45, 2.0)
		items[good_id] = maxi(1, int(round(float(base_quantity) * difficulty_scale)))
	var base_value := StepCityRuralCatalog.base_order_value(items)
	var coin_reward := maxi(12, int(round(float(base_value) * float(archetype.get("coin_multiplier", 1.3)))))
	var xp_reward := maxi(4, int(round(float(_sum(items) * (3.0 + float(player_level) * 0.35)) * float(archetype.get("xp_multiplier", 1.0)))))
	var strides_reward := 1 if rng.randf() < minf(0.55, 0.15 + float(player_level) * 0.025) else 0
	var reward := {"coins": coin_reward, "city_xp": xp_reward, "farm_xp": maxi(2, xp_reward / 2)}
	if strides_reward > 0:
		reward["strides"] = strides_reward
	var order_id := "delivery-%s-%05d" % [day_key.replace("-", ""), sequence]
	return {
		"id": order_id,
		"slot": slot,
		"archetype_id": String(archetype.get("id", "delivery")),
		"name": String(archetype.get("name", "Town Delivery")),
		"character": String(archetype.get("character", "Town Neighbor")),
		"icon": String(archetype.get("icon", "truck")),
		"items": items,
		"reward": reward,
		"created_at": _now(now),
		"day_key": day_key,
		"help_contributions": {}
	}

func _weighted_archetype(player_level: int, rng: RandomNumberGenerator) -> Dictionary:
	var eligible: Array[Dictionary] = []
	var total_weight := 0
	for archetype: Dictionary in StepCityRuralCatalog.DELIVERY_ARCHETYPES:
		if player_level >= int(archetype.get("min_level", 1)):
			eligible.append(archetype)
			total_weight += maxi(1, int(archetype.get("weight", 1)))
	if eligible.is_empty():
		return StepCityRuralCatalog.DELIVERY_ARCHETYPES[0]
	var roll := rng.randi_range(1, maxi(1, total_weight))
	var cursor := 0
	for archetype: Dictionary in eligible:
		cursor += maxi(1, int(archetype.get("weight", 1)))
		if roll <= cursor:
			return archetype
	return eligible.back()

func _goods_for_level_category(category: String, player_level: int) -> Array[String]:
	var result: Array[String] = []
	for good_id: String in StepCityRuralCatalog.GOODS:
		var good: Dictionary = StepCityRuralCatalog.GOODS[good_id]
		if String(good.get("category", "")) == category and _good_required_level(good_id) <= player_level:
			result.append(good_id)
	return result

func _good_required_level(good_id: String) -> int:
	if StepCityRuralCatalog.CROPS.has(good_id):
		return int(StepCityRuralCatalog.CROPS[good_id].get("required_level", 1))
	for animal: Dictionary in StepCityRuralCatalog.ANIMALS.values():
		if Dictionary(animal.get("product", {})).has(good_id):
			return int(animal.get("required_level", 1))
	for recipe: Dictionary in StepCityRuralCatalog.RECIPES.values():
		if Dictionary(recipe.get("outputs", {})).has(good_id):
			return int(recipe.get("required_level", 1))
	return 1

func _update_streak(day_key: String) -> void:
	if last_delivery_day.is_empty():
		delivery_streak = 1
	elif day_key == last_delivery_day:
		delivery_streak += 1
	else:
		var last_time := Time.get_unix_time_from_datetime_string(last_delivery_day + "T00:00:00")
		var current_time := Time.get_unix_time_from_datetime_string(day_key + "T00:00:00")
		delivery_streak = delivery_streak + 1 if current_time - last_time <= 86400 else 1
	last_delivery_day = day_key
	best_delivery_streak = maxi(best_delivery_streak, delivery_streak)
	delivery_streak_changed.emit(delivery_streak)

func _shuffle(values: Array[String], rng: RandomNumberGenerator) -> void:
	for index in range(values.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var value := values[index]
		values[index] = values[swap_index]
		values[swap_index] = value

func _sum(items: Dictionary) -> int:
	var total := 0
	for key: String in items:
		total += maxi(0, int(items[key]))
	return total

func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for entry: Variant in value:
			result.append(String(entry))
	return result

func _trim_completed() -> void:
	while completed_order_ids.size() > MAX_COMPLETED_IDS:
		completed_order_ids.pop_front()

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
