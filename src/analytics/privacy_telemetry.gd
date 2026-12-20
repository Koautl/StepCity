class_name StepCityTelemetry
extends RefCounted

## Consent-gated, data-minimized product telemetry. Health values, names, friend
## codes, coordinates, free text, and stable device identifiers are never accepted.

signal consent_changed(enabled: bool)
signal event_recorded(name: String)
signal batch_ready(events: Array[Dictionary])
signal event_dropped(name: String, reason: String)

const SCHEMA_VERSION := 1
const MAX_EVENTS := 200
const BATCH_SIZE := 20
const FLUSH_INTERVAL_SECONDS := 30
const SESSION_PROPERTY_LIMIT := 12
const ALLOWED_EVENTS: Dictionary = {
	"app_open": ["source", "days_since_last_open"],
	"app_background": ["session_seconds"],
	"onboarding_step": ["step", "completed"],
	"screen_view": ["screen", "previous_screen"],
	"health_permission_result": ["platform", "result"],
	"step_delivery": ["reward_bucket", "source", "was_incremental"],
	"building_placed": ["catalog_id", "category", "level", "player_level"],
	"building_upgraded": ["catalog_id", "from_level", "to_level"],
	"production_started": ["recipe_id", "building_id", "duration_bucket"],
	"production_collected": ["recipe_id", "queue_depth"],
	"quest_completed": ["quest_id", "scope"],
	"quest_claimed": ["quest_id", "scope"],
	"achievement_unlocked": ["achievement_id", "tier"],
	"friend_visit": ["friend_level_bucket", "snapshot_age_bucket"],
	"reaction_sent": ["reaction_id"],
	"save_recovery": ["source", "schema_version"],
	"network_result": ["route_group", "method", "status_group", "latency_bucket"],
	"performance_sample": ["screen", "fps_bucket", "memory_bucket"],
	"error_shown": ["code", "screen", "recoverable"],
	"accessibility_changed": ["setting", "enabled"]
}

const FORBIDDEN_KEY_FRAGMENTS := ["step_count", "steps_exact", "email", "name", "friend_code", "token", "password", "latitude", "longitude", "location", "device_id", "health", "message", "details", "text"]

var consent_enabled := false
var session_id := ""
var session_started_at := 0
var session_properties: Dictionary = {}
var event_queue: Array[Dictionary] = []
var sequence := 0
var last_flush_at := 0
var dropped_event_count := 0

func start_session(properties: Dictionary = {}) -> void:
	session_started_at = int(Time.get_unix_time_from_system())
	session_id = _random_session_id()
	sequence = 0
	session_properties = _sanitize_session_properties(properties)
	last_flush_at = session_started_at
	record("app_open", {"source": String(properties.get("source", "direct")), "days_since_last_open": clampi(int(properties.get("days_since_last_open", 0)), 0, 3650)})

func end_session() -> Array[Dictionary]:
	if session_started_at > 0:
		record("app_background", {"session_seconds": clampi(int(Time.get_unix_time_from_system()) - session_started_at, 0, 86400)})
	var batch := take_batch(MAX_EVENTS)
	session_id = ""
	session_started_at = 0
	return batch

func set_consent(enabled: bool) -> void:
	if consent_enabled == enabled:
		return
	consent_enabled = enabled
	if not enabled:
		event_queue.clear()
	consent_changed.emit(enabled)

func record(event_name: String, properties: Dictionary = {}) -> Dictionary:
	if not consent_enabled:
		event_dropped.emit(event_name, "no_consent")
		return {"accepted": false, "reason": "no_consent"}
	if not ALLOWED_EVENTS.has(event_name):
		_drop(event_name, "event_not_allowlisted")
		return {"accepted": false, "reason": "event_not_allowlisted"}
	var sanitized := _sanitize_properties(event_name, properties)
	if not bool(sanitized.get("ok", false)):
		_drop(event_name, String(sanitized.get("reason", "invalid_properties")))
		sanitized["accepted"] = false
		return sanitized
	sequence += 1
	var event := {
		"name": event_name,
		"properties": sanitized.get("properties", {}),
		"session_id": session_id,
		"sequence": sequence,
		"occurred_at": int(Time.get_unix_time_from_system()),
		"session": session_properties.duplicate(true)
	}
	event_queue.append(event)
	while event_queue.size() > MAX_EVENTS:
		event_queue.pop_front()
		dropped_event_count += 1
	event_recorded.emit(event_name)
	if event_queue.size() >= BATCH_SIZE or int(Time.get_unix_time_from_system()) - last_flush_at >= FLUSH_INTERVAL_SECONDS:
		batch_ready.emit(peek_batch(BATCH_SIZE))
	return {"accepted": true, "sequence": sequence}

func peek_batch(limit: int = BATCH_SIZE) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in mini(limit, event_queue.size()):
		result.append(event_queue[index].duplicate(true))
	return result

func take_batch(limit: int = BATCH_SIZE) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for _index: int in mini(limit, event_queue.size()):
		result.append(event_queue.pop_front())
	last_flush_at = int(Time.get_unix_time_from_system())
	return result

func requeue_batch(events: Array[Dictionary]) -> void:
	for index: int in range(events.size() - 1, -1, -1):
		event_queue.push_front(events[index].duplicate(true))
	while event_queue.size() > MAX_EVENTS:
		event_queue.pop_back()
		dropped_event_count += 1

func _sanitize_properties(event_name: String, properties: Dictionary) -> Dictionary:
	var allowed: Array = ALLOWED_EVENTS[event_name]
	var safe: Dictionary = {}
	for key: String in properties:
		var lower := key.to_lower()
		for forbidden: String in FORBIDDEN_KEY_FRAGMENTS:
			if forbidden in lower:
				return {"ok": false, "reason": "forbidden_property:%s" % key}
		if key not in allowed:
			continue
		var value: Variant = properties[key]
		if value is String:
			safe[key] = String(value).left(64)
		elif value is int or value is float or value is bool:
			safe[key] = value
		else:
			return {"ok": false, "reason": "unsupported_property_type:%s" % key}
	return {"ok": true, "properties": safe}

func _sanitize_session_properties(properties: Dictionary) -> Dictionary:
	var allowed := ["app_version", "platform", "locale", "install_age_bucket", "player_level_bucket", "graphics_tier", "source"]
	var safe: Dictionary = {}
	for key: String in allowed:
		if properties.has(key) and safe.size() < SESSION_PROPERTY_LIMIT:
			var value: Variant = properties[key]
			if value is String: safe[key] = String(value).left(64)
			elif value is int or value is bool: safe[key] = value
	return safe

func _drop(event_name: String, reason: String) -> void:
	dropped_event_count += 1
	event_dropped.emit(event_name, reason)

func _random_session_id() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	return bytes.hex_encode()

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "consent_enabled": consent_enabled, "event_queue": event_queue.duplicate(true), "sequence": sequence, "last_flush_at": last_flush_at, "dropped_event_count": dropped_event_count}

func restore(data: Dictionary) -> Dictionary:
	consent_enabled = bool(data.get("consent_enabled", false))
	event_queue.clear()
	var stored_events: Variant = data.get("event_queue", [])
	if consent_enabled and stored_events is Array:
		event_queue.assign(stored_events)
	sequence = maxi(0, int(data.get("sequence", 0)))
	last_flush_at = maxi(0, int(data.get("last_flush_at", 0)))
	dropped_event_count = maxi(0, int(data.get("dropped_event_count", 0)))
	return {"ok": true}
