class_name StepCityCelebrationEffects
extends Control

## Lightweight canvas celebrations that do not require external particle assets.
## Effects honor reduced-motion settings and cap particle counts for mobile GPUs.

signal effect_started(effect_id: String, kind: String)
signal effect_finished(effect_id: String)

const MAX_PARTICLES := 160
const GRAVITY := Vector2(0, 620)
const COIN_GRAVITY := Vector2(0, 280)

var reduced_motion := false
var particles: Array[Dictionary] = []
var floating_labels: Array[Dictionary] = []
var screen_flash_color := Color.TRANSPARENT
var screen_flash_time := 0.0
var screen_flash_duration := 0.0
var _effect_sequence := 0
var _active_effect_counts: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if value and particles.size() > 24:
		particles.resize(24)

func celebrate_level_up(origin: Vector2, level: int) -> String:
	var effect_id := _new_effect("level_up")
	flash(StepCityDesign.alpha(StepCityDesign.COLOR_GOLD, 0.20), 0.34)
	burst(origin, StepCityDesign.COLOR_GOLD, 34 if not reduced_motion else 10, "star", effect_id)
	burst(origin, StepCityDesign.COLOR_CORAL, 22 if not reduced_motion else 6, "confetti", effect_id)
	floating_text(origin + Vector2(0, -42), "LEVEL %d" % level, StepCityDesign.COLOR_GOLD_DARK, effect_id)
	return effect_id

func celebrate_quest(origin: Vector2, reward_text: String) -> String:
	var effect_id := _new_effect("quest")
	burst(origin, StepCityDesign.COLOR_GREEN, 24 if not reduced_motion else 8, "spark", effect_id)
	floating_text(origin + Vector2(0, -24), reward_text, StepCityDesign.COLOR_GREEN_DARK, effect_id)
	return effect_id

func celebrate_build(origin: Vector2) -> String:
	var effect_id := _new_effect("build")
	burst(origin, StepCityDesign.COLOR_GOLD, 16 if not reduced_motion else 5, "spark", effect_id)
	burst(origin, Color("#E8D3A5"), 10 if not reduced_motion else 3, "dust", effect_id)
	return effect_id

func coin_trail(from: Vector2, to: Vector2, count: int = 8) -> String:
	var effect_id := _new_effect("coin_trail")
	var total := clampi(count, 1, 20 if not reduced_motion else 5)
	for index: int in total:
		var delay := float(index) * 0.045
		particles.append({
			"kind": "coin", "position": from, "velocity": Vector2.ZERO,
			"color": StepCityDesign.COLOR_GOLD, "age": -delay, "lifetime": 0.75,
			"size": 7.0, "rotation": 0.0, "spin": 8.0,
			"target": to, "start": from, "effect_id": effect_id
		})
	_start_processing()
	return effect_id

func burst(origin: Vector2, color: Color, count: int, kind: String = "confetti", effect_id: String = "") -> void:
	var resolved_id := effect_id if not effect_id.is_empty() else _new_effect(kind)
	var available := MAX_PARTICLES - particles.size()
	var total := mini(maxi(0, count), available)
	for index: int in total:
		var angle := TAU * float(index) / float(maxi(1, total)) + randf_range(-0.18, 0.18)
		var speed := randf_range(110.0, 310.0)
		var velocity := Vector2(cos(angle), sin(angle)) * speed
		velocity.y -= randf_range(60.0, 160.0)
		particles.append({
			"kind": kind, "position": origin + Vector2(randf_range(-5, 5), randf_range(-5, 5)),
			"velocity": velocity, "color": color.lerp(Color.WHITE, randf_range(0.0, 0.28)),
			"age": 0.0, "lifetime": randf_range(0.65, 1.25), "size": randf_range(3.0, 8.0),
			"rotation": randf_range(0.0, TAU), "spin": randf_range(-9.0, 9.0),
			"effect_id": resolved_id
		})
	_start_processing()

func floating_text(origin: Vector2, text_value: String, color: Color, effect_id: String = "") -> void:
	var resolved_id := effect_id if not effect_id.is_empty() else _new_effect("text")
	floating_labels.append({"position": origin, "text": text_value.left(48), "color": color, "age": 0.0, "lifetime": 1.15, "effect_id": resolved_id})
	_start_processing()

func flash(color: Color, duration: float = 0.25) -> void:
	if reduced_motion:
		return
	screen_flash_color = color
	screen_flash_duration = maxf(0.05, duration)
	screen_flash_time = screen_flash_duration
	_start_processing()

func clear_effects() -> void:
	particles.clear()
	floating_labels.clear()
	screen_flash_time = 0.0
	_active_effect_counts.clear()
	set_process(false)
	queue_redraw()

func _process(delta: float) -> void:
	var finished_effects: Dictionary = {}
	for index: int in range(particles.size() - 1, -1, -1):
		var particle: Dictionary = particles[index]
		particle["age"] = float(particle.get("age", 0.0)) + delta
		if float(particle["age"]) >= float(particle.get("lifetime", 1.0)):
			finished_effects[String(particle.get("effect_id", ""))] = true
			particles.remove_at(index)
			continue
		if float(particle["age"]) < 0.0:
			particles[index] = particle
			continue
		if String(particle.get("kind", "")) == "coin":
			var progress := clampf(float(particle["age"]) / float(particle["lifetime"]), 0.0, 1.0)
			var eased := StepCityDesign.smooth_step(progress)
			var arc := -sin(progress * PI) * 58.0
			particle["position"] = Vector2(particle["start"]).lerp(Vector2(particle["target"]), eased) + Vector2(0, arc)
		else:
			particle["velocity"] = Vector2(particle["velocity"]) + (COIN_GRAVITY if String(particle.get("kind", "")) == "spark" else GRAVITY) * delta
			particle["position"] = Vector2(particle["position"]) + Vector2(particle["velocity"]) * delta
		particle["rotation"] = float(particle.get("rotation", 0.0)) + float(particle.get("spin", 0.0)) * delta
		particles[index] = particle
	for index: int in range(floating_labels.size() - 1, -1, -1):
		var label: Dictionary = floating_labels[index]
		label["age"] = float(label.get("age", 0.0)) + delta
		if float(label["age"]) >= float(label.get("lifetime", 1.0)):
			finished_effects[String(label.get("effect_id", ""))] = true
			floating_labels.remove_at(index)
			continue
		label["position"] = Vector2(label["position"]) + Vector2(0, -34) * delta
		floating_labels[index] = label
	if screen_flash_time > 0.0:
		screen_flash_time = maxf(0.0, screen_flash_time - delta)
	for effect_id: String in finished_effects:
		if not _effect_still_active(effect_id):
			_active_effect_counts.erase(effect_id)
			effect_finished.emit(effect_id)
	if particles.is_empty() and floating_labels.is_empty() and screen_flash_time <= 0.0:
		set_process(false)
	queue_redraw()

func _draw() -> void:
	if screen_flash_time > 0.0 and screen_flash_duration > 0.0:
		var opacity := sin((screen_flash_time / screen_flash_duration) * PI)
		draw_rect(Rect2(Vector2.ZERO, size), StepCityDesign.alpha(screen_flash_color, screen_flash_color.a * opacity))
	for particle: Dictionary in particles:
		if float(particle.get("age", 0.0)) < 0.0: continue
		var progress := clampf(float(particle["age"]) / float(particle["lifetime"]), 0.0, 1.0)
		var color: Color = particle["color"]
		color.a *= 1.0 - StepCityDesign.smooth_step(progress)
		var position: Vector2 = particle["position"]
		var particle_size := float(particle["size"])
		match String(particle.get("kind", "confetti")):
			"coin":
				draw_circle(position, particle_size, color)
				draw_circle(position, particle_size * 0.52, color.darkened(0.18), false, 1.5)
			"star", "spark":
				_draw_star(position, particle_size * 1.5, particle_size * 0.55, color)
			"dust":
				draw_circle(position, particle_size, color)
			_:
				var transform := Transform2D(float(particle["rotation"]), position)
				var shape := PackedVector2Array([Vector2(-particle_size, -particle_size * 0.4), Vector2(particle_size, -particle_size * 0.4), Vector2(particle_size, particle_size * 0.4), Vector2(-particle_size, particle_size * 0.4)])
				for index: int in shape.size(): shape[index] = transform * shape[index]
				draw_colored_polygon(shape, color)
	for label: Dictionary in floating_labels:
		var progress := clampf(float(label["age"]) / float(label["lifetime"]), 0.0, 1.0)
		var color: Color = label["color"]
		color.a *= 1.0 - StepCityDesign.smooth_step(progress)
		var font := ThemeDB.fallback_font
		var text_value := String(label["text"])
		var width := font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		draw_string(font, Vector2(label["position"]) - Vector2(width * 0.5, 0), text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, color)

func _draw_star(center: Vector2, outer: float, inner: float, color: Color) -> void:
	var points := PackedVector2Array()
	for index: int in 10:
		var radius := outer if index % 2 == 0 else inner
		var angle := -PI * 0.5 + TAU * float(index) / 10.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, color)

func _new_effect(kind: String) -> String:
	_effect_sequence += 1
	var effect_id := "%s-%d" % [kind, _effect_sequence]
	_active_effect_counts[effect_id] = true
	effect_started.emit(effect_id, kind)
	return effect_id

func _effect_still_active(effect_id: String) -> bool:
	for particle: Dictionary in particles:
		if String(particle.get("effect_id", "")) == effect_id: return true
	for label: Dictionary in floating_labels:
		if String(label.get("effect_id", "")) == effect_id: return true
	return false

func _start_processing() -> void:
	set_process(true)
	queue_redraw()
