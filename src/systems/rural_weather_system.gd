class_name StepCityRuralWeather
extends RefCounted

## Deterministic seven-day farm forecast. Weather changes production decisions
## but never blocks progress or uses real-world location data.

signal forecast_changed(day_key: String)
signal weather_boost_activated(boost_id: String, ends_at: int)
signal weather_changed(weather_id: String)

const SCHEMA_VERSION := 1
const FORECAST_DAYS := 7
const MAX_HISTORY := 100

const WEATHER: Dictionary = {
	"clear": {
		"name": "Clear Skies",
		"icon": "sun",
		"color": "#F4C64F",
		"description": "A calm day with dependable growing conditions.",
		"weight": 30,
		"crop_time": 1.0,
		"crop_yield": 1.0,
		"animal_time": 1.0,
		"workshop_time": 1.0,
		"delivery_coins": 1.0
	},
	"gentle_rain": {
		"name": "Gentle Rain",
		"icon": "rain",
		"color": "#62A9D4",
		"description": "Fields grow faster and count as naturally watered.",
		"weight": 22,
		"crop_time": 0.86,
		"crop_yield": 1.05,
		"animal_time": 1.0,
		"workshop_time": 1.0,
		"delivery_coins": 1.0,
		"auto_water": true
	},
	"warm_breeze": {
		"name": "Warm Breeze",
		"icon": "wind",
		"color": "#75C9B1",
		"description": "Animals are comfortable and finish their cycles sooner.",
		"weight": 18,
		"crop_time": 0.96,
		"crop_yield": 1.0,
		"animal_time": 0.84,
		"workshop_time": 1.0,
		"delivery_coins": 1.0
	},
	"market_sun": {
		"name": "Market Sunshine",
		"icon": "stall",
		"color": "#F59B48",
		"description": "Town visitors pay a little more for fresh deliveries.",
		"weight": 12,
		"crop_time": 1.02,
		"crop_yield": 1.0,
		"animal_time": 1.0,
		"workshop_time": 1.0,
		"delivery_coins": 1.12
	},
	"harvest_glow": {
		"name": "Harvest Glow",
		"icon": "sparkle",
		"color": "#E9A83D",
		"description": "A lucky harvest day with a chance for extra crops.",
		"weight": 9,
		"crop_time": 0.94,
		"crop_yield": 1.25,
		"animal_time": 1.0,
		"workshop_time": 1.0,
		"delivery_coins": 1.02
	},
	"workshop_weather": {
		"name": "Maker's Weather",
		"icon": "gear",
		"color": "#8B83C8",
		"description": "Cool air keeps every rural workshop humming.",
		"weight": 10,
		"crop_time": 1.0,
		"crop_yield": 1.0,
		"animal_time": 1.0,
		"workshop_time": 0.84,
		"delivery_coins": 1.0
	},
	"misty_morning": {
		"name": "Misty Morning",
		"icon": "cloud",
		"color": "#9EB9BC",
		"description": "A quiet valley day with a small boost to every activity.",
		"weight": 13,
		"crop_time": 0.95,
		"crop_yield": 1.05,
		"animal_time": 0.95,
		"workshop_time": 0.95,
		"delivery_coins": 1.05
	},
	"festival_confetti": {
		"name": "Festival Forecast",
		"icon": "star",
		"color": "#ED7397",
		"description": "A rare celebratory day with stronger town rewards.",
		"weight": 3,
		"crop_time": 0.90,
		"crop_yield": 1.20,
		"animal_time": 0.90,
		"workshop_time": 0.90,
		"delivery_coins": 1.18
	}
}

const BOOSTS: Dictionary = {
	"rain_barrel": {"name": "Rain Barrel", "icon": "water", "duration": 1800, "cost": {"strides": 8}, "modifiers": {"crop_time": 0.90, "crop_yield": 1.10}},
	"sunny_picnic": {"name": "Sunny Picnic", "icon": "sun", "duration": 3600, "cost": {"strides": 12}, "modifiers": {"animal_time": 0.88, "delivery_coins": 1.08}},
	"maker_bell": {"name": "Maker Bell", "icon": "gear", "duration": 2700, "cost": {"strides": 10}, "modifiers": {"workshop_time": 0.86}},
	"harvest_song": {"name": "Harvest Song", "icon": "music", "duration": 1200, "cost": {"strides": 15}, "modifiers": {"crop_time": 0.80, "crop_yield": 1.15}}
}

var seed := 18347
var forecast: Array[Dictionary] = []
var forecast_start_day := ""
var active_boosts: Dictionary = {}
var history: Array[Dictionary] = []
var rerolls_today := 0
var reroll_day := ""

func initialize(seed_value: int = 18347, day_key: String = "") -> void:
	seed = seed_value
	forecast.clear()
	forecast_start_day = ""
	active_boosts.clear()
	history.clear()
	rerolls_today = 0
	reroll_day = ""
	ensure_forecast(day_key)

func ensure_forecast(day_key: String = "") -> void:
	var today := day_key if not day_key.is_empty() else Time.get_date_string_from_system()
	if forecast_start_day == today and forecast.size() == FORECAST_DAYS:
		return
	forecast_start_day = today
	forecast.clear()
	var start_unix := Time.get_unix_time_from_datetime_string(today + "T00:00:00")
	for offset in FORECAST_DAYS:
		var date := Time.get_date_string_from_unix_time(start_unix + offset * 86400)
		forecast.append(_generate_day(date, offset, 0))
	if reroll_day != today:
		reroll_day = today
		rerolls_today = 0
	_record("forecast_generated", {"start_day": today})
	forecast_changed.emit(today)

func current_weather(day_key: String = "") -> Dictionary:
	ensure_forecast(day_key)
	return forecast[0].duplicate(true) if not forecast.is_empty() else _weather_view("clear", forecast_start_day)

func get_forecast(day_key: String = "") -> Array[Dictionary]:
	ensure_forecast(day_key)
	return forecast.duplicate(true)

func reroll_tomorrow(available_strides: int, day_key: String = "") -> Dictionary:
	ensure_forecast(day_key)
	var cost := 4 + rerolls_today * 4
	if available_strides < cost:
		return {"ok": false, "reason": "not_enough_strides", "message": "A new forecast costs %d Strides." % cost, "primary_cost": {"strides": cost}}
	if forecast.size() < 2:
		return {"ok": false, "reason": "forecast_unavailable"}
	rerolls_today += 1
	var date := String(forecast[1].get("day_key", ""))
	var previous_id := String(forecast[1].get("id", ""))
	var replacement := _generate_day(date, 1, rerolls_today)
	if String(replacement.get("id", "")) == previous_id:
		replacement = _generate_day(date, 1, rerolls_today + 17)
	forecast[1] = replacement
	_record("forecast_rerolled", {"day_key": date, "old_weather": previous_id, "new_weather": replacement.get("id", ""), "stride_cost": cost})
	forecast_changed.emit(forecast_start_day)
	return {"ok": true, "weather": replacement.duplicate(true), "primary_cost": {"strides": cost}, "rerolls_today": rerolls_today}

func evaluate_boost(boost_id: String, available_strides: int, now: int = -1) -> Dictionary:
	if not BOOSTS.has(boost_id):
		return {"ok": false, "reason": "boost_not_found", "message": "That farm boost is unavailable."}
	poll(now)
	if active_boosts.has(boost_id):
		return {"ok": false, "reason": "boost_active", "message": "That boost is already active."}
	var boost: Dictionary = BOOSTS[boost_id]
	var cost := int(Dictionary(boost.get("cost", {})).get("strides", 0))
	if available_strides < cost:
		return {"ok": false, "reason": "not_enough_strides", "message": "This boost costs %d Strides." % cost, "primary_cost": {"strides": cost}}
	return {"ok": true, "boost_id": boost_id, "primary_cost": {"strides": cost}, "duration": int(boost.get("duration", 0)), "modifiers": Dictionary(boost.get("modifiers", {})).duplicate(true)}

func activate_boost(boost_id: String, available_strides: int, now: int = -1) -> Dictionary:
	var evaluation := evaluate_boost(boost_id, available_strides, now)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var current_time := _now(now)
	var ends_at := current_time + int(evaluation.get("duration", 0))
	active_boosts[boost_id] = {
		"id": boost_id,
		"started_at": current_time,
		"ends_at": ends_at,
		"modifiers": Dictionary(evaluation.get("modifiers", {})).duplicate(true)
	}
	_record("weather_boost_activated", {"boost_id": boost_id, "ends_at": ends_at, "cost": evaluation.get("primary_cost", {})})
	weather_boost_activated.emit(boost_id, ends_at)
	return {"ok": true, "boost_id": boost_id, "ends_at": ends_at, "primary_cost": evaluation.get("primary_cost", {}), "modifiers": evaluation.get("modifiers", {})}

func poll(now: int = -1) -> Array[String]:
	var current_time := _now(now)
	var expired: Array[String] = []
	for boost_id: String in active_boosts:
		if current_time >= int(active_boosts[boost_id].get("ends_at", 0)):
			expired.append(boost_id)
	for boost_id: String in expired:
		active_boosts.erase(boost_id)
		_record("weather_boost_expired", {"boost_id": boost_id})
	return expired

func combined_modifiers(day_key: String = "", now: int = -1) -> Dictionary:
	poll(now)
	var weather := current_weather(day_key)
	var result := {
		"crop_time": float(weather.get("crop_time", 1.0)),
		"crop_yield": float(weather.get("crop_yield", 1.0)),
		"animal_time": float(weather.get("animal_time", 1.0)),
		"workshop_time": float(weather.get("workshop_time", 1.0)),
		"delivery_coins": float(weather.get("delivery_coins", 1.0)),
		"auto_water": bool(weather.get("auto_water", false))
	}
	for boost: Dictionary in active_boosts.values():
		for modifier: String in Dictionary(boost.get("modifiers", {})):
			if modifier == "auto_water":
				result[modifier] = bool(result.get(modifier, false)) or bool(boost["modifiers"][modifier])
			else:
				result[modifier] = float(result.get(modifier, 1.0)) * float(boost["modifiers"][modifier])
	for modifier: String in ["crop_time", "animal_time", "workshop_time"]:
		result[modifier] = clampf(float(result[modifier]), 0.35, 2.0)
	for modifier: String in ["crop_yield", "delivery_coins"]:
		result[modifier] = clampf(float(result[modifier]), 0.5, 3.0)
	return result

func get_active_boost_views(now: int = -1) -> Array[Dictionary]:
	poll(now)
	var result: Array[Dictionary] = []
	for boost_id: String in active_boosts:
		var view: Dictionary = BOOSTS[boost_id].duplicate(true)
		view["id"] = boost_id
		view["started_at"] = active_boosts[boost_id].get("started_at", 0)
		view["ends_at"] = active_boosts[boost_id].get("ends_at", 0)
		view["remaining_seconds"] = maxi(0, int(view["ends_at"]) - _now(now))
		result.append(view)
	return result

func get_boost_catalog(available_strides: int = 0, now: int = -1) -> Array[Dictionary]:
	poll(now)
	var result: Array[Dictionary] = []
	for boost_id: String in BOOSTS:
		var view: Dictionary = BOOSTS[boost_id].duplicate(true)
		view["id"] = boost_id
		view["active"] = active_boosts.has(boost_id)
		view["affordable"] = available_strides >= int(Dictionary(view.get("cost", {})).get("strides", 0))
		if active_boosts.has(boost_id):
			view["remaining_seconds"] = maxi(0, int(active_boosts[boost_id].get("ends_at", 0)) - _now(now))
		result.append(view)
	return result

func get_summary(day_key: String = "", now: int = -1) -> Dictionary:
	var weather := current_weather(day_key)
	return {
		"weather": weather,
		"modifiers": combined_modifiers(day_key, now),
		"forecast": get_forecast(day_key),
		"active_boosts": get_active_boost_views(now),
		"rerolls_today": rerolls_today,
		"next_reroll_cost": 4 + rerolls_today * 4
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	if forecast.size() != FORECAST_DAYS:
		errors.append("weather forecast has wrong length")
	for day: Dictionary in forecast:
		if not WEATHER.has(String(day.get("id", ""))):
			errors.append("forecast references unknown weather")
	for boost_id: String in active_boosts:
		if not BOOSTS.has(boost_id):
			errors.append("unknown active boost %s" % boost_id)
		if int(active_boosts[boost_id].get("ends_at", 0)) <= int(active_boosts[boost_id].get("started_at", 0)):
			errors.append("boost %s has invalid timer" % boost_id)
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"seed": seed,
		"forecast": forecast.duplicate(true),
		"forecast_start_day": forecast_start_day,
		"active_boosts": active_boosts.duplicate(true),
		"history": history.duplicate(true),
		"rerolls_today": rerolls_today,
		"reroll_day": reroll_day
	}

func restore(data: Dictionary, day_key: String = "", now: int = -1) -> Dictionary:
	seed = int(data.get("seed", 18347))
	forecast = []
	for entry: Variant in data.get("forecast", []):
		if entry is Dictionary:
			forecast.append(Dictionary(entry).duplicate(true))
	forecast_start_day = String(data.get("forecast_start_day", ""))
	active_boosts = Dictionary(data.get("active_boosts", {})).duplicate(true) if data.get("active_boosts", {}) is Dictionary else {}
	history = []
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	rerolls_today = maxi(0, int(data.get("rerolls_today", 0)))
	reroll_day = String(data.get("reroll_day", ""))
	_trim_history()
	poll(now)
	ensure_forecast(day_key)
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_weather_state", "errors": errors}
	return {"ok": true}

func _generate_day(day_key: String, offset: int, reroll: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + day_key.hash() * 53 + offset * 193 + reroll * 997
	var total_weight := 0
	for weather: Dictionary in WEATHER.values():
		total_weight += maxi(1, int(weather.get("weight", 1)))
	var roll := rng.randi_range(1, maxi(1, total_weight))
	var cursor := 0
	var chosen := "clear"
	for weather_id: String in WEATHER:
		cursor += maxi(1, int(WEATHER[weather_id].get("weight", 1)))
		if roll <= cursor:
			chosen = weather_id
			break
	return _weather_view(chosen, day_key)

func _weather_view(weather_id: String, day_key: String) -> Dictionary:
	var result: Dictionary = WEATHER.get(weather_id, WEATHER["clear"]).duplicate(true)
	result["id"] = weather_id
	result["day_key"] = day_key
	return result

func _record(action: String, payload: Dictionary) -> void:
	history.append({"action": action, "payload": payload.duplicate(true), "occurred_at": int(Time.get_unix_time_from_system())})
	_trim_history()

func _trim_history() -> void:
	while history.size() > MAX_HISTORY:
		history.pop_front()

func _now(value: int) -> int:
	return value if value >= 0 else int(Time.get_unix_time_from_system())
