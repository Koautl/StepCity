class_name StepCityLiveEvents
extends RefCounted

## Validates and evaluates time-bounded live events received through remote config.

signal event_started(event_id: String)
signal event_ended(event_id: String)
signal active_events_changed(events: Array[Dictionary])

const SCHEMA_VERSION := 1
const MAX_EVENTS := 20
const ALLOWED_MODIFIERS := ["income_multiplier", "production_speed_multiplier", "construction_speed_multiplier", "quest_reward_multiplier", "friend_reward_multiplier", "season_point_multiplier"]

var definitions: Dictionary = {}
var previously_active: Array[String] = []
var last_evaluated_at := 0

func apply_definitions(events: Array) -> Dictionary:
	if events.size() > MAX_EVENTS: return {"ok": false, "reason": "too_many_events"}
	var next: Dictionary = {}
	for raw: Variant in events:
		if not raw is Dictionary: return {"ok": false, "reason": "event_not_dictionary"}
		var validation := validate_event(raw)
		if not bool(validation.get("ok", false)): return validation
		var event_id := String(raw["id"]); next[event_id] = _sanitize(raw)
	definitions = next; evaluate(); return {"ok": true, "count": definitions.size()}

func validate_event(event: Dictionary) -> Dictionary:
	var event_id := String(event.get("id", ""))
	if event_id.is_empty() or event_id.length() > 64: return {"ok": false, "reason": "invalid_id"}
	var starts_at := int(event.get("starts_at", 0)); var ends_at := int(event.get("ends_at", 0))
	if starts_at <= 0 or ends_at <= starts_at: return {"ok": false, "reason": "invalid_window", "id": event_id}
	if ends_at - starts_at > 45 * 86400: return {"ok": false, "reason": "event_too_long", "id": event_id}
	if not event.get("modifiers", {}) is Dictionary: return {"ok": false, "reason": "invalid_modifiers"}
	for key: String in event.get("modifiers", {}):
		if key not in ALLOWED_MODIFIERS: return {"ok": false, "reason": "modifier_not_allowed", "modifier": key}
		var value := float(event["modifiers"][key]); if value < 0.5 or value > 3.0: return {"ok": false, "reason": "modifier_out_of_range", "modifier": key}
	return {"ok": true}

func evaluate(now_unix: int = 0) -> Array[Dictionary]:
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system()); last_evaluated_at = now
	var current := get_active(now); var current_ids: Array[String] = []
	for event: Dictionary in current: current_ids.append(String(event["id"]))
	for event_id: String in current_ids:
		if event_id not in previously_active: event_started.emit(event_id)
	for event_id: String in previously_active:
		if event_id not in current_ids: event_ended.emit(event_id)
	if current_ids != previously_active: previously_active = current_ids; active_events_changed.emit(current)
	return current

func get_active(now_unix: int = 0) -> Array[Dictionary]:
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system()); var active: Array[Dictionary] = []
	for event: Dictionary in definitions.values():
		if now >= int(event["starts_at"]) and now < int(event["ends_at"]): active.append(event.duplicate(true))
	active.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("priority", 0)) > int(b.get("priority", 0)))
	return active

func get_upcoming(now_unix: int = 0, limit: int = 3) -> Array[Dictionary]:
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system()); var upcoming: Array[Dictionary] = []
	for event: Dictionary in definitions.values():
		if int(event["starts_at"]) > now: upcoming.append(event.duplicate(true))
	upcoming.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["starts_at"]) < int(b["starts_at"]))
	return upcoming.slice(0, mini(limit, upcoming.size()))

func combined_modifier(modifier: String, now_unix: int = 0) -> float:
	if modifier not in ALLOWED_MODIFIERS: return 1.0
	var value := 1.0
	for event: Dictionary in get_active(now_unix): value *= float(event.get("modifiers", {}).get(modifier, 1.0))
	return clampf(value, 0.5, 4.0)

func get_banner(now_unix: int = 0) -> Dictionary:
	var active := get_active(now_unix)
	for event: Dictionary in active:
		if not String(event.get("banner", "")).is_empty(): return {"event_id": event["id"], "title": event["name"], "message": event["banner"], "color": event.get("color", "#FF7B4D"), "ends_at": event["ends_at"]}
	return {}

func _sanitize(raw: Dictionary) -> Dictionary:
	var modifiers: Dictionary = {}
	for key: String in raw.get("modifiers", {}): modifiers[key] = clampf(float(raw["modifiers"][key]), 0.5, 3.0)
	return {"id": String(raw["id"]), "name": String(raw.get("name", "City Event")).left(48), "description": String(raw.get("description", "")).left(240), "banner": String(raw.get("banner", "")).left(120), "color": String(raw.get("color", "#FF7B4D")).left(16), "starts_at": int(raw["starts_at"]), "ends_at": int(raw["ends_at"]), "priority": clampi(int(raw.get("priority", 0)), 0, 100), "modifiers": modifiers, "tags": raw.get("tags", []).slice(0, 8)}

func serialize() -> Dictionary: return {"schema_version": SCHEMA_VERSION, "definitions": definitions.duplicate(true), "previously_active": previously_active.duplicate(), "last_evaluated_at": last_evaluated_at}
func restore(data: Dictionary) -> Dictionary:
	definitions = data.get("definitions", {}).duplicate(true) if data.get("definitions", {}) is Dictionary else {}
	previously_active.clear()
	for event_id: Variant in data.get("previously_active", []):
		previously_active.append(String(event_id))
	last_evaluated_at = int(data.get("last_evaluated_at", 0))
	evaluate()
	return {"ok": true}
