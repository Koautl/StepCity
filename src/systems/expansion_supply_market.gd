class_name StepCityExpansionMarket
extends RefCounted

## Deterministic daily market for exchanging expansion supplies.

signal market_refreshed(day_key: String, offer_ids: Array[String])
signal offer_purchased(offer_id: String, receive: Dictionary)
signal free_refresh_available
signal state_changed

const SCHEMA_VERSION := 1
const DAILY_SLOTS := 6
const MAX_REROLLS_PER_DAY := 3
const REROLL_COIN_COSTS: Array[int] = [0, 120, 260]

var player_seed := 7319
var day_key := ""
var active_offer_ids: Array[String] = []
var purchase_counts: Dictionary = {}
var rerolls_used := 0
var free_refresh_claimed := false
var last_refresh_at := 0
var purchase_history: Array[Dictionary] = []

func initialize(seed_value: int, player_level: int, requested_day_key: String = "") -> void:
	player_seed = absi(seed_value) if seed_value != 0 else 7319
	day_key = requested_day_key if not requested_day_key.is_empty() else Time.get_date_string_from_system()
	active_offer_ids = _generate_offers(player_level, day_key, 0)
	purchase_counts.clear()
	rerolls_used = 0
	free_refresh_claimed = false
	last_refresh_at = int(Time.get_unix_time_from_system())
	market_refreshed.emit(day_key, active_offer_ids)
	state_changed.emit()

func ensure_current_day(player_level: int, requested_day_key: String = "") -> Dictionary:
	var target_day := requested_day_key if not requested_day_key.is_empty() else Time.get_date_string_from_system()
	if target_day == day_key and not active_offer_ids.is_empty():
		return {"ok": true, "changed": false, "day_key": day_key}
	day_key = target_day
	active_offer_ids = _generate_offers(player_level, day_key, 0)
	purchase_counts.clear()
	rerolls_used = 0
	free_refresh_claimed = false
	last_refresh_at = int(Time.get_unix_time_from_system())
	market_refreshed.emit(day_key, active_offer_ids)
	state_changed.emit()
	return {"ok": true, "changed": true, "day_key": day_key, "offers": active_offer_ids.duplicate()}

func get_offer_view(offer_id: String, context: Dictionary, expansion: StepCityPlotExpansion) -> Dictionary:
	var offer := StepCityExpansionContent.get_market_offer(offer_id)
	if offer.is_empty():
		return {}
	offer["id"] = offer_id
	var purchased := int(purchase_counts.get(offer_id, 0))
	var limit := int(offer.get("daily_limit", 1))
	offer["purchased"] = purchased
	offer["remaining"] = maxi(0, limit - purchased)
	offer["sold_out"] = purchased >= limit
	var evaluation := evaluate_purchase(offer_id, context, expansion)
	offer["evaluation"] = evaluation
	offer["affordable"] = bool(evaluation.get("ok", false))
	return offer

func get_market_view(context: Dictionary, expansion: StepCityPlotExpansion) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for offer_id: String in active_offer_ids:
		result.append(get_offer_view(offer_id, context, expansion))
	return result

func evaluate_purchase(offer_id: String, context: Dictionary, expansion: StepCityPlotExpansion) -> Dictionary:
	if offer_id not in active_offer_ids:
		return _failure("inactive_offer", "That offer is no longer on the market board.")
	var offer := StepCityExpansionContent.get_market_offer(offer_id)
	if offer.is_empty():
		return _failure("unknown_offer", "That offer could not be found.")
	var level := int(context.get("level", 1))
	if level < int(offer.get("level", 1)):
		return _failure("level_required", "Reach level %d to use this offer." % int(offer.get("level", 1)))
	var purchased := int(purchase_counts.get(offer_id, 0))
	if purchased >= int(offer.get("daily_limit", 1)):
		return _failure("sold_out", "This offer is sold out for today.")
	var give: Dictionary = offer.get("give", {})
	var missing: Dictionary = {}
	for resource_id: String in give:
		var current := int(context.get(resource_id, 0)) if resource_id in ["coins", "strides"] else expansion.get_inventory_balance(resource_id)
		var required := int(give[resource_id])
		if current < required:
			missing[resource_id] = {"required": required, "current": current, "missing": required - current}
	if not missing.is_empty():
		return {"ok": false, "reason": "missing_resources", "missing": missing, "give": give.duplicate(true)}
	var receive: Dictionary = offer.get("receive", {})
	var capacity_blocked: Dictionary = {}
	for resource_id: String in receive:
		if resource_id not in StepCityPlotExpansion.MATERIAL_IDS:
			continue
		var limit := int(StepCityPlotExpansion.INVENTORY_LIMITS.get(resource_id, 999))
		var current := expansion.get_inventory_balance(resource_id)
		if current + int(receive[resource_id]) > limit:
			capacity_blocked[resource_id] = {"current": current, "limit": limit, "incoming": int(receive[resource_id])}
	if not capacity_blocked.is_empty():
		return {"ok": false, "reason": "inventory_full", "capacity": capacity_blocked}
	return {
		"ok": true,
		"offer_id": offer_id,
		"give": give.duplicate(true),
		"receive": receive.duplicate(true),
		"primary_cost": _primary_part(give),
		"material_cost": _material_part(give),
		"primary_reward": _primary_part(receive),
		"material_reward": _material_part(receive)
	}

func purchase(offer_id: String, context: Dictionary, expansion: StepCityPlotExpansion, now: int = -1) -> Dictionary:
	if expansion == null:
		return _failure("expansion_required", "Expansion inventory is unavailable.")
	var evaluation := evaluate_purchase(offer_id, context, expansion)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var current_time := now if now >= 0 else int(Time.get_unix_time_from_system())
	var material_cost: Dictionary = evaluation.get("material_cost", {})
	var spend := expansion.consume_materials(material_cost, "expansion_market:%s" % offer_id, current_time)
	if not bool(spend.get("ok", false)):
		return spend
	var material_reward: Dictionary = evaluation.get("material_reward", {})
	expansion.grant_materials(material_reward, "expansion_market:%s" % offer_id, "market:%s:%s:%d" % [day_key, offer_id, int(purchase_counts.get(offer_id, 0))], current_time)
	purchase_counts[offer_id] = int(purchase_counts.get(offer_id, 0)) + 1
	var record := {
		"offer_id": offer_id,
		"day_key": day_key,
		"at": current_time,
		"give": evaluation.get("give", {}).duplicate(true),
		"receive": evaluation.get("receive", {}).duplicate(true)
	}
	purchase_history.append(record)
	if purchase_history.size() > 100:
		purchase_history.pop_front()
	offer_purchased.emit(offer_id, evaluation.get("receive", {}))
	state_changed.emit()
	return {
		"ok": true,
		"offer_id": offer_id,
		"primary_cost": evaluation.get("primary_cost", {}),
		"material_cost": material_cost,
		"primary_reward": evaluation.get("primary_reward", {}),
		"material_reward": material_reward,
		"remaining": maxi(0, int(StepCityExpansionContent.MARKET_OFFERS[offer_id].get("daily_limit", 1)) - int(purchase_counts[offer_id]))
	}

func get_refresh_cost() -> Dictionary:
	if rerolls_used >= MAX_REROLLS_PER_DAY:
		return {}
	var coin_cost := REROLL_COIN_COSTS[mini(rerolls_used, REROLL_COIN_COSTS.size() - 1)]
	return {} if coin_cost <= 0 else {"coins": coin_cost}

func can_refresh(context: Dictionary) -> Dictionary:
	if rerolls_used >= MAX_REROLLS_PER_DAY:
		return _failure("refresh_limit", "The market board has reached today's refresh limit.")
	var cost := get_refresh_cost()
	if int(context.get("coins", 0)) < int(cost.get("coins", 0)):
		return {"ok": false, "reason": "not_enough_coins", "cost": cost, "current": int(context.get("coins", 0))}
	return {"ok": true, "cost": cost, "free": cost.is_empty()}

func refresh(player_level: int, context: Dictionary, now: int = -1) -> Dictionary:
	var evaluation := can_refresh(context)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	rerolls_used += 1
	if bool(evaluation.get("free", false)):
		free_refresh_claimed = true
	active_offer_ids = _generate_offers(player_level, day_key, rerolls_used)
	last_refresh_at = now if now >= 0 else int(Time.get_unix_time_from_system())
	market_refreshed.emit(day_key, active_offer_ids)
	state_changed.emit()
	return {"ok": true, "offers": active_offer_ids.duplicate(), "primary_cost": evaluation.get("cost", {}), "rerolls_used": rerolls_used}

func time_until_daily_refresh(now: int = -1) -> int:
	var current_time := now if now >= 0 else int(Time.get_unix_time_from_system())
	var date := Time.get_date_dict_from_unix_time(current_time)
	var next_day := {
		"year": int(date.get("year", 1970)),
		"month": int(date.get("month", 1)),
		"day": int(date.get("day", 1)),
		"hour": 0,
		"minute": 0,
		"second": 0
	}
	var midnight := int(Time.get_unix_time_from_datetime_dict(next_day)) + 86400
	return maxi(0, midnight - current_time)

func get_purchase_summary() -> Dictionary:
	var total_purchases := 0
	for value: Variant in purchase_counts.values():
		total_purchases += int(value)
	return {
		"day_key": day_key,
		"active_offers": active_offer_ids.size(),
		"total_purchases_today": total_purchases,
		"rerolls_used": rerolls_used,
		"rerolls_remaining": maxi(0, MAX_REROLLS_PER_DAY - rerolls_used),
		"lifetime_purchase_records": purchase_history.size()
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	for offer_id: String in active_offer_ids:
		if not StepCityExpansionContent.MARKET_OFFERS.has(offer_id):
			errors.append("active market offer is unknown: %s" % offer_id)
	for offer_id: String in purchase_counts:
		if not StepCityExpansionContent.MARKET_OFFERS.has(offer_id):
			errors.append("purchase count references unknown offer: %s" % offer_id)
		if int(purchase_counts[offer_id]) < 0:
			errors.append("purchase count is negative: %s" % offer_id)
	if rerolls_used < 0 or rerolls_used > MAX_REROLLS_PER_DAY:
		errors.append("market reroll count is out of range")
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"player_seed": player_seed,
		"day_key": day_key,
		"active_offer_ids": active_offer_ids.duplicate(),
		"purchase_counts": purchase_counts.duplicate(true),
		"rerolls_used": rerolls_used,
		"free_refresh_claimed": free_refresh_claimed,
		"last_refresh_at": last_refresh_at,
		"purchase_history": purchase_history.duplicate(true)
	}

func restore(data: Dictionary, player_level: int) -> Dictionary:
	if data.is_empty():
		initialize(player_seed, player_level)
		return {"ok": true, "initialized": true}
	player_seed = absi(int(data.get("player_seed", 7319)))
	day_key = String(data.get("day_key", ""))
	active_offer_ids.clear()
	for value: Variant in data.get("active_offer_ids", []):
		var offer_id := String(value)
		if StepCityExpansionContent.MARKET_OFFERS.has(offer_id):
			active_offer_ids.append(offer_id)
	purchase_counts = Dictionary(data.get("purchase_counts", {})).duplicate(true) if data.get("purchase_counts", {}) is Dictionary else {}
	rerolls_used = clampi(int(data.get("rerolls_used", 0)), 0, MAX_REROLLS_PER_DAY)
	free_refresh_claimed = bool(data.get("free_refresh_claimed", false))
	last_refresh_at = int(data.get("last_refresh_at", 0))
	purchase_history.clear()
	for entry: Variant in data.get("purchase_history", []):
		if entry is Dictionary:
			purchase_history.append(Dictionary(entry).duplicate(true))
	ensure_current_day(player_level)
	if active_offer_ids.is_empty():
		active_offer_ids = _generate_offers(player_level, day_key, rerolls_used)
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_market_state", "errors": errors}
	state_changed.emit()
	return {"ok": true}

func _generate_offers(player_level: int, target_day_key: String, reroll_index: int) -> Array[String]:
	var eligible := StepCityExpansionContent.eligible_market_offers(player_level)
	var selected: Array[String] = []
	if eligible.is_empty():
		return selected
	var rng := RandomNumberGenerator.new()
	rng.seed = player_seed ^ target_day_key.hash() ^ (reroll_index * 104729)
	var pool := eligible.duplicate()
	while selected.size() < mini(DAILY_SLOTS, pool.size()):
		var total_weight := 0
		for offer_id: String in pool:
			total_weight += maxi(1, int(StepCityExpansionContent.MARKET_OFFERS[offer_id].get("weight", 1)))
		var roll := rng.randi_range(0, maxi(0, total_weight - 1))
		var chosen := String(pool[0])
		for offer_id: String in pool:
			roll -= maxi(1, int(StepCityExpansionContent.MARKET_OFFERS[offer_id].get("weight", 1)))
			if roll < 0:
				chosen = offer_id
				break
		selected.append(chosen)
		pool.erase(chosen)
	return selected

func _primary_part(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in ["coins", "strides"]:
		if int(values.get(resource_id, 0)) > 0:
			result[resource_id] = int(values[resource_id])
	return result

func _material_part(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in values:
		if resource_id in StepCityPlotExpansion.MATERIAL_IDS and int(values[resource_id]) > 0:
			result[resource_id] = int(values[resource_id])
	return result

func _failure(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}
