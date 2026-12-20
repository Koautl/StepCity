class_name StepCityRemoteConfig
extends RefCounted

## Typed remote configuration with safe local defaults, rollout bucketing,
## validation, expiration, and last-known-good fallback. Balance values are
## clamped to launch-safe ranges before gameplay can observe them.

signal config_applied(version: int, source: String)
signal config_rejected(reason: String)
signal experiment_assignment_changed(experiment_id: String, variant: String)

const SCHEMA_VERSION := 1
const MAX_CONFIG_AGE_SECONDS := 7 * 86400
const DEFAULTS: Dictionary = {
	"version": 1,
	"features": {
		"social_visits": true,
		"friend_requests": true,
		"curated_reactions": true,
		"season_pass": true,
		"daily_rewards": true,
		"production_queues": true,
		"cloud_save": false,
		"pvp_preview": false,
		"freeform_chat": false,
		"personalized_ads": false
	},
	"balance": {
		"steps_per_stride": 100,
		"daily_step_reward_cap": 200,
		"offline_income_cap_hours": 8,
		"base_builder_slots": 1,
		"max_builder_slots": 3,
		"construction_refund_percent": 80,
		"production_queue_base": 3,
		"friend_visit_reward_coins": 20,
		"daily_reward_visits": 10
	},
	"limits": {
		"max_friends": 100,
		"max_buildings": 500,
		"max_city_name": 32,
		"max_display_name": 24,
		"max_reactions_per_friend_day": 3
	},
	"presentation": {
		"default_season": "spring_bloom",
		"event_banner": "",
		"minimum_supported_version": "0.1.0",
		"recommended_version": "0.1.0"
	},
	"experiments": {}
}

const BALANCE_RANGES: Dictionary = {
	"steps_per_stride": Vector2i(25, 500),
	"daily_step_reward_cap": Vector2i(20, 1000),
	"offline_income_cap_hours": Vector2i(1, 24),
	"base_builder_slots": Vector2i(1, 3),
	"max_builder_slots": Vector2i(1, 6),
	"construction_refund_percent": Vector2i(0, 100),
	"production_queue_base": Vector2i(1, 10),
	"friend_visit_reward_coins": Vector2i(0, 500),
	"daily_reward_visits": Vector2i(0, 100)
}

var active_config: Dictionary = DEFAULTS.duplicate(true)
var last_known_good: Dictionary = DEFAULTS.duplicate(true)
var fetched_at := 0
var expires_at := 0
var source := "defaults"
var player_bucket_seed := "local"
var experiment_assignments: Dictionary = {}

func initialize(stable_player_id: String) -> void:
	player_bucket_seed = stable_player_id if not stable_player_id.is_empty() else "local"
	_recalculate_experiments()

func apply_server_config(payload: Dictionary, now_unix: int = 0) -> Dictionary:
	var validation := validate(payload)
	if not bool(validation.get("ok", false)):
		config_rejected.emit(String(validation.get("reason", "invalid_config")))
		return validation
	var sanitized := _sanitize(payload)
	var version := int(sanitized.get("version", 0))
	if version < int(active_config.get("version", 0)):
		return {"ok": false, "reason": "stale_version"}
	active_config = _deep_merge(DEFAULTS, sanitized)
	last_known_good = active_config.duplicate(true)
	fetched_at = now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	expires_at = fetched_at + clampi(int(payload.get("ttl_seconds", 3600)), 60, MAX_CONFIG_AGE_SECONDS)
	source = "server"
	_recalculate_experiments()
	config_applied.emit(version, source)
	return {"ok": true, "version": version, "expires_at": expires_at}

func use_cached(payload: Dictionary, cached_at: int) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	if cached_at <= 0 or now - cached_at > MAX_CONFIG_AGE_SECONDS:
		return {"ok": false, "reason": "cache_expired"}
	var validation := validate(payload)
	if not bool(validation.get("ok", false)):
		return validation
	active_config = _deep_merge(DEFAULTS, _sanitize(payload))
	last_known_good = active_config.duplicate(true)
	fetched_at = cached_at
	expires_at = cached_at + MAX_CONFIG_AGE_SECONDS
	source = "cache"
	_recalculate_experiments()
	config_applied.emit(int(active_config.get("version", 1)), source)
	return {"ok": true}

func reset_to_defaults() -> void:
	active_config = DEFAULTS.duplicate(true)
	source = "defaults"
	fetched_at = 0
	expires_at = 0
	_recalculate_experiments()
	config_applied.emit(int(active_config["version"]), source)

func is_feature_enabled(feature: String) -> bool:
	return bool(active_config.get("features", {}).get(feature, false))

func get_balance(key: String, fallback: int = 0) -> int:
	return int(active_config.get("balance", {}).get(key, fallback))

func get_limit(key: String, fallback: int = 0) -> int:
	return int(active_config.get("limits", {}).get(key, fallback))

func get_presentation(key: String, fallback: Variant = null) -> Variant:
	return active_config.get("presentation", {}).get(key, fallback)

func get_experiment_variant(experiment_id: String, fallback: String = "control") -> String:
	return String(experiment_assignments.get(experiment_id, fallback))

func is_expired(now_unix: int = 0) -> bool:
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	return expires_at > 0 and now >= expires_at

func validate(payload: Dictionary) -> Dictionary:
	if int(payload.get("schema_version", SCHEMA_VERSION)) > SCHEMA_VERSION:
		return {"ok": false, "reason": "unsupported_schema"}
	if int(payload.get("version", 0)) <= 0:
		return {"ok": false, "reason": "invalid_version"}
	for section: String in ["features", "balance", "limits", "presentation", "experiments"]:
		if payload.has(section) and not payload[section] is Dictionary:
			return {"ok": false, "reason": "invalid_section", "section": section}
	if payload.has("features"):
		for key: String in payload["features"]:
			if not payload["features"][key] is bool:
				return {"ok": false, "reason": "feature_not_boolean", "key": key}
	return {"ok": true}

func _sanitize(payload: Dictionary) -> Dictionary:
	var safe: Dictionary = {"schema_version": SCHEMA_VERSION, "version": maxi(1, int(payload.get("version", 1)))}
	for section: String in ["features", "limits", "presentation", "experiments"]:
		if payload.get(section, {}) is Dictionary:
			safe[section] = payload.get(section, {}).duplicate(true)
	var balance: Dictionary = {}
	for key: String in payload.get("balance", {}):
		if BALANCE_RANGES.has(key):
			var bounds: Vector2i = BALANCE_RANGES[key]
			balance[key] = clampi(int(payload["balance"][key]), bounds.x, bounds.y)
	safe["balance"] = balance
	if safe.get("features", {}).get("freeform_chat", false):
		safe["features"]["freeform_chat"] = false
	if safe.get("features", {}).get("personalized_ads", false):
		safe["features"]["personalized_ads"] = false
	return safe

func _recalculate_experiments() -> void:
	var previous := experiment_assignments.duplicate(true)
	experiment_assignments.clear()
	var experiments: Dictionary = active_config.get("experiments", {})
	for experiment_id: String in experiments:
		var experiment: Dictionary = experiments[experiment_id]
		if not bool(experiment.get("enabled", false)):
			continue
		var rollout := clampi(int(experiment.get("rollout_percent", 100)), 0, 100)
		var bucket := posmod((player_bucket_seed + ":" + experiment_id).hash(), 100)
		if bucket >= rollout:
			continue
		var variants: Dictionary = experiment.get("variants", {"control": 100})
		var variant := _pick_weighted_variant(experiment_id, variants)
		experiment_assignments[experiment_id] = variant
		if String(previous.get(experiment_id, "")) != variant:
			experiment_assignment_changed.emit(experiment_id, variant)

func _pick_weighted_variant(experiment_id: String, variants: Dictionary) -> String:
	var total := 0
	var names: Array[String] = []
	for variant: String in variants:
		names.append(variant)
		total += maxi(0, int(variants[variant]))
	names.sort()
	if total <= 0: return "control"
	var cursor := posmod((player_bucket_seed + ":" + experiment_id + ":variant").hash(), total)
	for variant: String in names:
		cursor -= maxi(0, int(variants[variant]))
		if cursor < 0: return variant
	return names.back() if not names.is_empty() else "control"

func _deep_merge(base: Dictionary, override: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	for key: String in override:
		if result.get(key) is Dictionary and override[key] is Dictionary:
			result[key] = _deep_merge(result[key], override[key])
		else:
			result[key] = override[key]
	return result

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "last_known_good": last_known_good.duplicate(true), "fetched_at": fetched_at, "expires_at": expires_at, "source": source, "player_bucket_seed": player_bucket_seed, "experiment_assignments": experiment_assignments.duplicate(true)}

func restore(data: Dictionary) -> Dictionary:
	player_bucket_seed = String(data.get("player_bucket_seed", "local"))
	var cached: Variant = data.get("last_known_good", {})
	if cached is Dictionary and not cached.is_empty():
		var result := use_cached(cached, int(data.get("fetched_at", 0)))
		if bool(result.get("ok", false)): return result
	reset_to_defaults()
	return {"ok": true, "source": "defaults"}
