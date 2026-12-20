class_name SimulatedStepProvider
extends StepProvider

var _today_steps: int = 4200

func is_available() -> bool:
	return true

func get_provider_name() -> String:
	return "Prototype Step Simulator"

func get_today_steps() -> int:
	return _today_steps

func request_read_permission() -> bool:
	return true

func set_today_steps(value: int) -> void:
	_today_steps = clampi(value, 0, 100000)
	steps_changed.emit(_today_steps)

func add_steps(value: int) -> void:
	set_today_steps(_today_steps + value)
