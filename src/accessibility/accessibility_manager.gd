class_name StepCityAccessibility
extends RefCounted

## Accessibility preferences and helpers shared by UI, city rendering, effects,
## audio, and notifications. Defaults follow the operating system when available.

signal preference_changed(key: String, value: Variant)
signal profile_changed(profile: Dictionary)

const SCHEMA_VERSION := 1
const TEXT_SCALES := {"small": 0.90, "default": 1.0, "large": 1.15, "extra_large": 1.30}
const COLOR_MODES := ["default", "deuteranopia", "protanopia", "tritanopia", "high_contrast"]

var reduced_motion := false
var text_scale := "default"
var color_mode := "default"
var screen_reader_hints := true
var haptics := true
var sound_captions := false
var hold_to_confirm := false
var left_handed_layout := false
var simplified_city_effects := false
var auto_collect_focus := false

func initialize_from_system() -> void:
	# Godot does not expose every native preference on all platforms. Keep the
	# profile conservative and allow native plugins to call apply_system_profile.
	reduced_motion = bool(ProjectSettings.get_setting("accessibility/reduce_motion_default", false))
	profile_changed.emit(get_profile())

func apply_system_profile(profile: Dictionary) -> void:
	if profile.has("reduced_motion"): set_preference("reduced_motion", bool(profile["reduced_motion"]))
	if profile.has("text_scale"):
		var requested := String(profile["text_scale"])
		if TEXT_SCALES.has(requested): set_preference("text_scale", requested)
	if profile.has("high_contrast") and bool(profile["high_contrast"]): set_preference("color_mode", "high_contrast")

func set_preference(key: String, value: Variant) -> Dictionary:
	match key:
		"reduced_motion": reduced_motion = bool(value)
		"text_scale":
			if not TEXT_SCALES.has(String(value)): return {"ok": false, "reason": "invalid_text_scale"}
			text_scale = String(value)
		"color_mode":
			if String(value) not in COLOR_MODES: return {"ok": false, "reason": "invalid_color_mode"}
			color_mode = String(value)
		"screen_reader_hints": screen_reader_hints = bool(value)
		"haptics": haptics = bool(value)
		"sound_captions": sound_captions = bool(value)
		"hold_to_confirm": hold_to_confirm = bool(value)
		"left_handed_layout": left_handed_layout = bool(value)
		"simplified_city_effects": simplified_city_effects = bool(value)
		"auto_collect_focus": auto_collect_focus = bool(value)
		_: return {"ok": false, "reason": "unknown_preference"}
	preference_changed.emit(key, value); profile_changed.emit(get_profile()); return {"ok": true}

func get_profile() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "reduced_motion": reduced_motion, "text_scale": text_scale, "text_scale_multiplier": float(TEXT_SCALES[text_scale]), "color_mode": color_mode, "screen_reader_hints": screen_reader_hints, "haptics": haptics, "sound_captions": sound_captions, "hold_to_confirm": hold_to_confirm, "left_handed_layout": left_handed_layout, "simplified_city_effects": simplified_city_effects, "auto_collect_focus": auto_collect_focus}

func apply_to_theme(theme: Theme) -> void:
	if theme == null: return
	var multiplier := float(TEXT_SCALES[text_scale])
	theme.default_font_size = int(round(StepCityDesign.FONT_BODY * multiplier))
	if color_mode == "high_contrast":
		theme.set_color("font_color", "Label", Color("#0B1114")); theme.set_color("font_color", "Button", Color("#0B1114")); theme.set_color("font_outline_color", "Label", Color.WHITE)

func remap_color(color: Color, semantic: String = "") -> Color:
	if color_mode == "default": return color
	if color_mode == "high_contrast":
		if semantic in ["success", "nature"]: return Color("#08783B")
		if semantic in ["danger", "error"]: return Color("#B40022")
		if semantic in ["info", "water"]: return Color("#005FB8")
		return color.darkened(0.12) if color.get_luminance() > 0.55 else color.lightened(0.10)
	var matrix := _color_matrix(color_mode)
	return Color(clampf(color.r * matrix[0].x + color.g * matrix[0].y + color.b * matrix[0].z, 0, 1), clampf(color.r * matrix[1].x + color.g * matrix[1].y + color.b * matrix[1].z, 0, 1), clampf(color.r * matrix[2].x + color.g * matrix[2].y + color.b * matrix[2].z, 0, 1), color.a)

func make_accessible_name(primary: String, state: String = "", value: String = "", hint: String = "") -> String:
	var parts: Array[String] = [primary]
	if not state.is_empty(): parts.append(state)
	if not value.is_empty(): parts.append(value)
	if screen_reader_hints and not hint.is_empty(): parts.append(hint)
	return ". ".join(parts)

func recommended_animation_duration(base_duration: float) -> float:
	return 0.0 if reduced_motion else base_duration

func recommended_particle_count(base_count: int) -> int:
	if simplified_city_effects: return mini(8, base_count)
	if reduced_motion: return mini(12, base_count)
	return base_count

func _color_matrix(mode: String) -> Array[Vector3]:
	match mode:
		"deuteranopia": return [Vector3(0.625, 0.375, 0.0), Vector3(0.70, 0.30, 0.0), Vector3(0.0, 0.30, 0.70)]
		"protanopia": return [Vector3(0.567, 0.433, 0.0), Vector3(0.558, 0.442, 0.0), Vector3(0.0, 0.242, 0.758)]
		"tritanopia": return [Vector3(0.95, 0.05, 0.0), Vector3(0.0, 0.433, 0.567), Vector3(0.0, 0.475, 0.525)]
		_: return [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]

func serialize() -> Dictionary: return get_profile()

func restore(data: Dictionary) -> Dictionary:
	for key: String in ["reduced_motion", "text_scale", "color_mode", "screen_reader_hints", "haptics", "sound_captions", "hold_to_confirm", "left_handed_layout", "simplified_city_effects", "auto_collect_focus"]:
		if data.has(key): set_preference(key, data[key])
	profile_changed.emit(get_profile()); return {"ok": true}
