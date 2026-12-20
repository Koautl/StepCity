class_name StepProvider
extends RefCounted

signal steps_changed(total: int)

func is_available() -> bool:
	return false

func get_provider_name() -> String:
	return "Unavailable"

func get_today_steps() -> int:
	return 0

func request_read_permission() -> bool:
	return false

func set_today_steps(_value: int) -> void:
	pass
