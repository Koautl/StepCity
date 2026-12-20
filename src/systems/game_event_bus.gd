class_name StepCityEventBus
extends RefCounted

## Typed application event bus. Systems communicate through explicit signals,
## which keeps UI, simulation, persistence, and networking independently testable.

signal session_started(session_id: String, started_at: int)
signal session_paused(paused_at: int)
signal session_resumed(resumed_at: int)
signal session_ended(session_id: String, ended_at: int)

signal wallet_changed(resource: String, old_balance: int, new_balance: int, reason: String)
signal wallet_transaction_failed(resource: String, amount: int, reason: String, error_code: String)
signal step_sync_started(day_key: String, reported_steps: int)
signal step_sync_completed(day_key: String, reported_steps: int, credited_strides: int)
signal step_sync_failed(day_key: String, error_code: String)

signal building_placement_started(catalog_id: String)
signal building_placed(instance_id: String, catalog_id: String, cell: Vector2i)
signal building_moved(instance_id: String, from_cell: Vector2i, to_cell: Vector2i)
signal building_rotated(instance_id: String, rotation: int)
signal building_upgrade_started(instance_id: String, target_level: int, completion_at: int)
signal building_upgrade_completed(instance_id: String, new_level: int)
signal building_collected(instance_id: String, rewards: Dictionary)
signal building_selected(instance_id: String)
signal building_deselected(instance_id: String)

signal construction_queue_changed(active_count: int, waiting_count: int)
signal construction_completed(job_id: String, instance_id: String)
signal production_started(job_id: String, instance_id: String, recipe_id: String)
signal production_completed(job_id: String, instance_id: String, rewards: Dictionary)
signal production_collected(job_id: String, rewards: Dictionary)

signal quest_progressed(quest_id: String, progress: int, target: int)
signal quest_completed(quest_id: String)
signal quest_claimed(quest_id: String, rewards: Dictionary)
signal achievement_unlocked(achievement_id: String, tier: int)
signal level_increased(old_level: int, new_level: int, rewards: Dictionary)
signal city_rating_changed(old_rating: int, new_rating: int)

signal friend_request_received(request_id: String, sender_id: String)
signal friendship_changed(friend_id: String, status: String)
signal friend_city_opened(friend_id: String, snapshot_version: int)
signal reaction_sent(friend_id: String, reaction_id: String)
signal player_blocked(player_id: String)

signal screen_changed(previous_screen: String, next_screen: String)
signal overlay_opened(overlay_id: String)
signal overlay_closed(overlay_id: String)
signal toast_requested(message: String, kind: String, duration: float)
signal celebration_requested(celebration_id: String, payload: Dictionary)
signal haptic_requested(pattern: String)
signal audio_requested(cue_id: String, volume: float)

signal save_started(reason: String)
signal save_completed(reason: String, byte_count: int)
signal save_failed(reason: String, error_code: String)
signal network_status_changed(is_online: bool)
signal request_queued(request_id: String, endpoint: String)
signal request_completed(request_id: String, endpoint: String, status_code: int)
signal request_failed(request_id: String, endpoint: String, error_code: String)

var _session_id := ""
var _session_started_at := 0
var _event_sequence := 0
var _recent_events: Array[Dictionary] = []
var _recent_event_limit := 100

func begin_session(session_id: String, timestamp: int = -1) -> void:
	_session_id = session_id
	_session_started_at = _now(timestamp)
	_record("session_started", {"session_id": session_id, "timestamp": _session_started_at})
	session_started.emit(session_id, _session_started_at)

func pause_session(timestamp: int = -1) -> void:
	var value := _now(timestamp)
	_record("session_paused", {"timestamp": value})
	session_paused.emit(value)

func resume_session(timestamp: int = -1) -> void:
	var value := _now(timestamp)
	_record("session_resumed", {"timestamp": value})
	session_resumed.emit(value)

func end_session(timestamp: int = -1) -> void:
	var value := _now(timestamp)
	_record("session_ended", {"session_id": _session_id, "timestamp": value})
	session_ended.emit(_session_id, value)
	_session_id = ""
	_session_started_at = 0

func request_toast(message: String, kind: String = "info", duration: float = 2.4) -> void:
	var safe_duration := clampf(duration, 0.8, 10.0)
	_record("toast_requested", {"message": message, "kind": kind, "duration": safe_duration})
	toast_requested.emit(message, kind, safe_duration)

func request_audio(cue_id: String, volume: float = 1.0) -> void:
	var safe_volume := clampf(volume, 0.0, 1.0)
	_record("audio_requested", {"cue_id": cue_id, "volume": safe_volume})
	audio_requested.emit(cue_id, safe_volume)

func request_haptic(pattern: String = "light") -> void:
	var allowed := ["selection", "light", "medium", "heavy", "success", "warning", "error"]
	var safe_pattern := pattern if pattern in allowed else "light"
	_record("haptic_requested", {"pattern": safe_pattern})
	haptic_requested.emit(safe_pattern)

func request_celebration(celebration_id: String, payload: Dictionary = {}) -> void:
	_record("celebration_requested", {"celebration_id": celebration_id, "payload": payload.duplicate(true)})
	celebration_requested.emit(celebration_id, payload.duplicate(true))

func record_custom_event(event_name: String, payload: Dictionary = {}) -> void:
	_record(event_name, payload)

func get_recent_events() -> Array[Dictionary]:
	return _recent_events.duplicate(true)

func clear_recent_events() -> void:
	_recent_events.clear()

func set_recent_event_limit(value: int) -> void:
	_recent_event_limit = clampi(value, 10, 1000)
	while _recent_events.size() > _recent_event_limit:
		_recent_events.pop_front()

func get_session_duration(now_timestamp: int = -1) -> int:
	if _session_started_at <= 0:
		return 0
	return maxi(0, _now(now_timestamp) - _session_started_at)

func get_session_id() -> String:
	return _session_id

func _record(event_name: String, payload: Dictionary) -> void:
	_event_sequence += 1
	_recent_events.append({
		"sequence": _event_sequence,
		"name": event_name,
		"session_id": _session_id,
		"recorded_at": int(Time.get_unix_time_from_system()),
		"payload": payload.duplicate(true)
	})
	while _recent_events.size() > _recent_event_limit:
		_recent_events.pop_front()

func _now(override_value: int) -> int:
	return override_value if override_value >= 0 else int(Time.get_unix_time_from_system())

