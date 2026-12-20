class_name NativeStepProvider
extends StepProvider

const SINGLETON_NAME := "StepCityHealth"

var _bridge: Object

func _init() -> void:
	if bridge_is_registered():
		_bridge = Engine.get_singleton(SINGLETON_NAME)

static func bridge_is_registered() -> bool:
	return Engine.has_singleton(SINGLETON_NAME)

func is_available() -> bool:
	if _bridge == null or not _bridge.has_method("is_available"):
		return false
	return bool(_bridge.call("is_available"))

func get_provider_name() -> String:
	if _bridge != null and _bridge.has_method("get_provider_name"):
		return String(_bridge.call("get_provider_name"))
	return "System Health Store"

func request_read_permission() -> bool:
	if _bridge == null or not _bridge.has_method("request_read_permission"):
		return false
	return bool(_bridge.call("request_read_permission"))

func get_today_steps() -> int:
	if _bridge == null or not _bridge.has_method("get_daily_steps"):
		return 0
	var time_zone: Dictionary = Time.get_time_zone_from_system()
	var value: Variant = _bridge.call(
		"get_daily_steps",
		Time.get_date_string_from_system(),
		String(time_zone.get("name", "UTC"))
	)
	return maxi(0, int(value))

