class_name StepCityAdaptiveQuality
extends Node

## Runtime performance sampler that recommends conservative visual quality tiers.

signal quality_changed(previous: int, current: int, reason: String)
signal sample_ready(sample: Dictionary)

enum QualityTier { LOW, MEDIUM, HIGH }

var quality_tier := QualityTier.HIGH
var automatic := true
var target_fps := 55.0
var sample_interval := 2.0
var samples: Array[Dictionary] = []
var _elapsed := 0.0
var _low_streak := 0
var _high_streak := 0

func _ready() -> void: set_process(true)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < sample_interval: return
	_elapsed = 0.0
	var fps := float(Engine.get_frames_per_second())
	var memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var sample := {"fps": fps, "memory_bytes": memory, "draw_calls": draw_calls, "tier": quality_tier, "sampled_at": int(Time.get_unix_time_from_system())}
	samples.append(sample); while samples.size() > 30: samples.pop_front()
	sample_ready.emit(sample)
	if automatic: _evaluate(fps)

func _evaluate(fps: float) -> void:
	if fps < target_fps - 12.0: _low_streak += 1; _high_streak = 0
	elif fps > target_fps + 2.0: _high_streak += 1; _low_streak = 0
	else: _low_streak = maxi(0, _low_streak - 1); _high_streak = maxi(0, _high_streak - 1)
	if _low_streak >= 3 and quality_tier > QualityTier.LOW: set_quality(quality_tier - 1, "sustained_low_fps"); _low_streak = 0
	elif _high_streak >= 8 and quality_tier < QualityTier.HIGH: set_quality(quality_tier + 1, "sustained_high_fps"); _high_streak = 0

func set_quality(tier: int, reason: String = "manual") -> void:
	var clamped := clampi(tier, QualityTier.LOW, QualityTier.HIGH)
	if clamped == quality_tier: return
	var previous := quality_tier; quality_tier = clamped; quality_changed.emit(previous, quality_tier, reason)

func get_budget() -> Dictionary:
	match quality_tier:
		QualityTier.LOW: return {"city_fps": 20, "ambient_people": 4, "particles": 20, "clouds": 2, "shadows": false, "water_details": false}
		QualityTier.MEDIUM: return {"city_fps": 30, "ambient_people": 8, "particles": 70, "clouds": 4, "shadows": true, "water_details": false}
		_: return {"city_fps": 30, "ambient_people": 14, "particles": 160, "clouds": 7, "shadows": true, "water_details": true}

func get_average_fps() -> float:
	if samples.is_empty(): return 0.0
	var total := 0.0; for sample: Dictionary in samples: total += float(sample["fps"])
	return total / float(samples.size())

func serialize() -> Dictionary: return {"quality_tier": quality_tier, "automatic": automatic, "target_fps": target_fps}
func restore(data: Dictionary) -> void: quality_tier = clampi(int(data.get("quality_tier", QualityTier.HIGH)), QualityTier.LOW, QualityTier.HIGH); automatic = bool(data.get("automatic", true)); target_fps = clampf(float(data.get("target_fps", 55.0)), 30.0, 120.0)
