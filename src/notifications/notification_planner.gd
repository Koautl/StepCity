class_name StepCityNotificationPlanner
extends RefCounted

## Produces privacy-safe local notification plans. A native bridge is responsible
## for actual scheduling and can mirror these IDs on iOS and Android.

signal plan_changed(notifications: Array[Dictionary])
signal notification_suppressed(kind: String, reason: String)

const SCHEMA_VERSION := 1
const MAX_SCHEDULED := 16
const QUIET_HOUR_START := 21
const QUIET_HOUR_END := 8
const COPY: Dictionary = {
	"production_ready": {"title": "Your workshop is ready", "body": "Goods are waiting to be collected in StepCity."},
	"construction_ready": {"title": "Construction complete", "body": "A new city building is ready to unveil."},
	"daily_reward": {"title": "A gift arrived", "body": "Today's city reward is ready to claim."},
	"streak_reminder": {"title": "Keep your rhythm", "body": "A short walk can keep your city streak going."},
	"friend_request": {"title": "A new neighbor", "body": "Someone sent you a friend request."},
	"season_ending": {"title": "The season is ending", "body": "Claim your unlocked seasonal rewards before they leave."}
}

var enabled := false
var kind_preferences: Dictionary = {"production_ready": true, "construction_ready": true, "daily_reward": true, "streak_reminder": true, "friend_request": true, "season_ending": true}
var scheduled: Dictionary = {}
var timezone_name := "local"
var last_plan_at := 0

func set_enabled(value: bool) -> void:
	enabled = value
	if not value: scheduled.clear()
	_emit_plan()

func set_kind_enabled(kind: String, value: bool) -> bool:
	if not kind_preferences.has(kind): return false
	kind_preferences[kind] = value
	if not value:
		for notification_id: String in scheduled.keys():
			if String(scheduled[notification_id].get("kind", "")) == kind: scheduled.erase(notification_id)
	_emit_plan(); return true

func schedule(kind: String, fire_at: int, context: Dictionary = {}) -> Dictionary:
	if not enabled: return _suppress(kind, "notifications_disabled")
	if not COPY.has(kind): return _suppress(kind, "unknown_kind")
	if not bool(kind_preferences.get(kind, false)): return _suppress(kind, "kind_disabled")
	if fire_at <= int(Time.get_unix_time_from_system()): return _suppress(kind, "time_in_past")
	var adjusted := _move_out_of_quiet_hours(fire_at)
	var notification_id := String(context.get("id", "%s:%d" % [kind, adjusted]))
	var copy: Dictionary = COPY[kind]
	var notification := {"id": notification_id, "kind": kind, "title": String(copy["title"]), "body": String(copy["body"]), "fire_at": adjusted, "original_fire_at": fire_at, "timezone": timezone_name, "deep_link": _safe_deep_link(kind, context), "metadata": _safe_metadata(context)}
	scheduled[notification_id] = notification
	_prune()
	_emit_plan()
	return {"ok": true, "notification": notification.duplicate(true), "adjusted_for_quiet_hours": adjusted != fire_at}

func cancel(notification_id: String) -> bool:
	if not scheduled.has(notification_id): return false
	scheduled.erase(notification_id); _emit_plan(); return true

func cancel_kind(kind: String) -> int:
	var removed := 0
	for notification_id: String in scheduled.keys():
		if String(scheduled[notification_id].get("kind", "")) == kind: scheduled.erase(notification_id); removed += 1
	if removed > 0: _emit_plan()
	return removed

func reconcile(now_unix: int = 0) -> Array[Dictionary]:
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	for notification_id: String in scheduled.keys():
		if int(scheduled[notification_id].get("fire_at", 0)) <= now: scheduled.erase(notification_id)
	_emit_plan(); return get_plan()

func get_plan() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for notification: Dictionary in scheduled.values(): result.append(notification.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["fire_at"]) < int(b["fire_at"]))
	return result

func _move_out_of_quiet_hours(unix_time: int) -> int:
	var date := Time.get_datetime_dict_from_unix_time(unix_time)
	var hour := int(date.get("hour", 12))
	if hour >= QUIET_HOUR_START:
		return unix_time + (24 - hour + QUIET_HOUR_END) * 3600 - int(date.get("minute", 0)) * 60 - int(date.get("second", 0))
	if hour < QUIET_HOUR_END:
		return unix_time + (QUIET_HOUR_END - hour) * 3600 - int(date.get("minute", 0)) * 60 - int(date.get("second", 0))
	return unix_time

func _safe_deep_link(kind: String, context: Dictionary) -> String:
	match kind:
		"production_ready": return "stepcity://city/production"
		"construction_ready": return "stepcity://city/construction"
		"daily_reward": return "stepcity://rewards/daily"
		"friend_request": return "stepcity://friends/requests"
		"season_ending": return "stepcity://season"
		_: return "stepcity://city"

func _safe_metadata(context: Dictionary) -> Dictionary:
	var safe: Dictionary = {}
	for key: String in ["building_id", "operation_id", "season_id"]:
		if context.has(key): safe[key] = String(context[key]).left(64)
	return safe

func _prune() -> void:
	var plan := get_plan()
	while plan.size() > MAX_SCHEDULED:
		var removed: Dictionary = plan.pop_back(); scheduled.erase(String(removed["id"]))

func _suppress(kind: String, reason: String) -> Dictionary:
	notification_suppressed.emit(kind, reason); return {"ok": false, "reason": reason}

func _emit_plan() -> void:
	last_plan_at = int(Time.get_unix_time_from_system()); plan_changed.emit(get_plan())

func serialize() -> Dictionary: return {"schema_version": SCHEMA_VERSION, "enabled": enabled, "kind_preferences": kind_preferences.duplicate(true), "scheduled": scheduled.duplicate(true), "timezone_name": timezone_name, "last_plan_at": last_plan_at}
func restore(data: Dictionary) -> Dictionary:
	enabled = bool(data.get("enabled", false)); kind_preferences = data.get("kind_preferences", kind_preferences).duplicate(true); scheduled = data.get("scheduled", {}).duplicate(true) if enabled and data.get("scheduled", {}) is Dictionary else {}; timezone_name = String(data.get("timezone_name", "local")); last_plan_at = int(data.get("last_plan_at", 0)); reconcile(); return {"ok": true}
