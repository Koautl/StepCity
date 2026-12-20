class_name StepCityAnimationDirector
extends Node

## Consistent screen and component motion with cancellation, reduced-motion
## handling, and semantic transitions. Screens do not need to handcraft tweens.

signal transition_started(id: String, kind: String)
signal transition_finished(id: String)
signal transition_cancelled(id: String)

var reduced_motion := false
var active_tweens: Dictionary = {}
var sequence := 0

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if value:
		for transition_id: String in active_tweens.keys():
			var tween: Tween = active_tweens[transition_id]
			if tween != null and tween.is_valid(): tween.custom_step(10.0)

func present_screen(control: Control, direction: String = "right") -> String:
	var id := _begin("present_screen")
	if reduced_motion:
		control.visible = true; control.modulate = Color.WHITE; _finish.call_deferred(id); return id
	var distance := 32.0
	var offset := Vector2.ZERO
	match direction:
		"left": offset = Vector2(-distance, 0)
		"up": offset = Vector2(0, -distance)
		"down": offset = Vector2(0, distance)
		_: offset = Vector2(distance, 0)
	var final_position := control.position
	control.position = final_position + offset; control.modulate = Color(1, 1, 1, 0); control.visible = true
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "position", final_position, StepCityDesign.MOTION_STANDARD)
	tween.tween_property(control, "modulate", Color.WHITE, StepCityDesign.MOTION_FAST)
	_track(id, tween); return id

func dismiss_screen(control: Control, direction: String = "left") -> String:
	var id := _begin("dismiss_screen")
	if reduced_motion:
		control.visible = false; _finish.call_deferred(id); return id
	var offset := Vector2(-24, 0) if direction == "left" else Vector2(24, 0)
	if direction == "up": offset = Vector2(0, -24)
	if direction == "down": offset = Vector2(0, 24)
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(control, "position", control.position + offset, StepCityDesign.MOTION_FAST)
	tween.tween_property(control, "modulate", Color(1, 1, 1, 0), StepCityDesign.MOTION_FAST)
	tween.chain().tween_callback(func() -> void: control.visible = false)
	_track(id, tween); return id

func pop_in(control: Control, delay: float = 0.0) -> String:
	var id := _begin("pop_in")
	control.visible = true
	if reduced_motion:
		control.scale = Vector2.ONE; control.modulate = Color.WHITE; _finish.call_deferred(id); return id
	var pivot := control.size * 0.5; control.pivot_offset = pivot; control.scale = Vector2(0.82, 0.82); control.modulate = Color(1, 1, 1, 0)
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if delay > 0: tween.tween_interval(delay)
	tween.tween_property(control, "scale", Vector2.ONE, StepCityDesign.MOTION_EMPHASIS).set_delay(delay)
	tween.tween_property(control, "modulate", Color.WHITE, StepCityDesign.MOTION_FAST).set_delay(delay)
	_track(id, tween); return id

func pulse(control: Control, strength: float = 0.08) -> String:
	var id := _begin("pulse")
	if reduced_motion: _finish.call_deferred(id); return id
	control.pivot_offset = control.size * 0.5
	var scale_up := Vector2.ONE * (1.0 + clampf(strength, 0.02, 0.20))
	var tween := create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(control, "scale", scale_up, StepCityDesign.MOTION_FAST * 0.6).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE, StepCityDesign.MOTION_FAST).set_ease(Tween.EASE_IN_OUT)
	_track(id, tween); return id

func shake(control: Control, magnitude: float = 8.0) -> String:
	var id := _begin("shake")
	if reduced_motion:
		var original := control.modulate; control.modulate = StepCityDesign.COLOR_RED.lerp(Color.WHITE, 0.3)
		var tween := create_tween(); tween.tween_property(control, "modulate", original, 0.16); _track(id, tween); return id
	var origin := control.position; var tween := create_tween()
	for multiplier: float in [1.0, -0.8, 0.6, -0.4, 0.2]: tween.tween_property(control, "position", origin + Vector2(magnitude * multiplier, 0), 0.045)
	tween.tween_property(control, "position", origin, 0.045); _track(id, tween); return id

func count_label(label: Label, from_value: int, to_value: int, duration: float = 0.4, formatter: Callable = Callable()) -> String:
	var id := _begin("count_label")
	if reduced_motion or from_value == to_value:
		label.text = formatter.call(to_value) if formatter.is_valid() else str(to_value); _finish.call_deferred(id); return id
	var proxy := {"value": float(from_value)}
	var tween := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(value: float) -> void: label.text = formatter.call(int(round(value))) if formatter.is_valid() else str(int(round(value))), float(from_value), float(to_value), duration)
	_track(id, tween); return id

func stagger_in(controls: Array[Control], spacing: float = 0.045) -> Array[String]:
	var ids: Array[String] = []
	for index: int in controls.size(): ids.append(pop_in(controls[index], float(index) * spacing))
	return ids

func cancel(transition_id: String) -> bool:
	if not active_tweens.has(transition_id): return false
	var tween: Tween = active_tweens[transition_id]
	if tween != null and tween.is_valid(): tween.kill()
	active_tweens.erase(transition_id); transition_cancelled.emit(transition_id); return true

func cancel_all() -> void:
	for transition_id: String in active_tweens.keys(): cancel(transition_id)

func _begin(kind: String) -> String:
	sequence += 1; var id := "%s-%d" % [kind, sequence]; transition_started.emit(id, kind); return id

func _track(id: String, tween: Tween) -> void:
	active_tweens[id] = tween; tween.finished.connect(_finish.bind(id))

func _finish(id: String) -> void:
	active_tweens.erase(id); transition_finished.emit(id)
