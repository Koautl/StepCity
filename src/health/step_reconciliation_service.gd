class_name StepCityStepReconciliation
extends RefCounted

## Reconciles cumulative daily totals from HealthKit or Health Connect into an
## append-only reward ledger. It supports corrected totals, timezone changes,
## multiple devices, idempotency, caps, and audit-friendly delivery records.

signal steps_reconciled(day_key: String, credited_steps: int, reward: int)
signal correction_observed(day_key: String, previous_total: int, corrected_total: int)
signal delivery_rejected(day_key: String, reason: String)
signal ledger_changed()

const SCHEMA_VERSION := 2
const DEFAULT_STEPS_PER_STRIDE := 100
const DEFAULT_DAILY_REWARD_CAP := 200
const MAX_DAILY_STEPS := 200000
const MAX_BACKFILL_DAYS := 14
const SOURCE_NAMES := ["healthkit", "health_connect", "simulator", "manual_test"]

var day_ledger: Dictionary = {}
var deliveries: Array[Dictionary] = []
var processed_sample_hashes: Array[String] = []
var steps_per_stride := DEFAULT_STEPS_PER_STRIDE
var daily_reward_cap := DEFAULT_DAILY_REWARD_CAP
var last_sync_unix := 0

func configure(config: Dictionary) -> void:
	steps_per_stride = clampi(int(config.get("steps_per_stride", DEFAULT_STEPS_PER_STRIDE)), 25, 500)
	daily_reward_cap = clampi(int(config.get("daily_reward_cap", DEFAULT_DAILY_REWARD_CAP)), 20, 1000)

func reconcile(day_key: String, cumulative_steps: int, source: String, sample_hash: String, options: Dictionary = {}) -> Dictionary:
	var validation := _validate_input(day_key, cumulative_steps, source, sample_hash, options)
	if not bool(validation.get("ok", false)):
		delivery_rejected.emit(day_key, String(validation.get("reason", "invalid_input")))
		return validation
	if sample_hash in processed_sample_hashes:
		return {"ok": true, "duplicate": true, "credited_steps": 0, "reward": 0, "day": get_day(day_key)}
	var now := int(options.get("observed_at", Time.get_unix_time_from_system()))
	var existing: Dictionary = day_ledger.get(day_key, _new_day(day_key))
	var previous_observed := int(existing.get("observed_steps", 0))
	var previously_credited := int(existing.get("credited_steps", 0))
	var previously_rewarded := int(existing.get("reward_credited", 0))
	if cumulative_steps < previous_observed:
		correction_observed.emit(day_key, previous_observed, cumulative_steps)
	var monotonic_observed := maxi(previous_observed, cumulative_steps)
	var eligible_steps := mini(MAX_DAILY_STEPS, monotonic_observed)
	var eligible_reward := mini(daily_reward_cap, eligible_steps / steps_per_stride)
	var new_reward := maxi(0, eligible_reward - previously_rewarded)
	var creditable_step_floor := eligible_reward * steps_per_stride
	var new_credited_steps := maxi(0, creditable_step_floor - previously_credited)
	existing["observed_steps"] = monotonic_observed
	existing["latest_reported_steps"] = cumulative_steps
	existing["credited_steps"] = previously_credited + new_credited_steps
	existing["reward_credited"] = previously_rewarded + new_reward
	existing["source"] = source
	existing["timezone"] = String(options.get("timezone", Time.get_time_zone_from_system().get("name", "local")))
	existing["updated_at"] = now
	existing["sync_count"] = int(existing.get("sync_count", 0)) + 1
	if cumulative_steps < previous_observed:
		existing["correction_count"] = int(existing.get("correction_count", 0)) + 1
	day_ledger[day_key] = existing
	processed_sample_hashes.append(sample_hash)
	while processed_sample_hashes.size() > 1000:
		processed_sample_hashes.pop_front()
	var delivery := {
		"id": "steps:%s:%s" % [day_key, sample_hash.left(16)],
		"day_key": day_key,
		"reported_steps": cumulative_steps,
		"credited_steps": new_credited_steps,
		"reward": new_reward,
		"source": source,
		"sample_hash": sample_hash,
		"observed_at": now,
		"device_bucket": String(options.get("device_bucket", "primary")).left(32)
	}
	deliveries.append(delivery)
	while deliveries.size() > 500:
		deliveries.pop_front()
	last_sync_unix = maxi(last_sync_unix, now)
	steps_reconciled.emit(day_key, new_credited_steps, new_reward)
	ledger_changed.emit()
	return {"ok": true, "duplicate": false, "credited_steps": new_credited_steps, "reward": new_reward, "day": existing.duplicate(true), "delivery": delivery}

func reconcile_batch(days: Array[Dictionary], source: String, options: Dictionary = {}) -> Dictionary:
	var sorted := days.duplicate(true)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.get("day_key", "")) < String(b.get("day_key", "")))
	var results: Array[Dictionary] = []
	var total_reward := 0
	var total_credited_steps := 0
	var accepted := 0
	for day: Dictionary in sorted:
		var result := reconcile(String(day.get("day_key", "")), int(day.get("steps", 0)), source, String(day.get("sample_hash", _fallback_hash(day))), options.merged(day.get("options", {}), true))
		results.append(result)
		if bool(result.get("ok", false)):
			accepted += 1
			total_reward += int(result.get("reward", 0))
			total_credited_steps += int(result.get("credited_steps", 0))
	return {"ok": accepted == days.size(), "accepted": accepted, "total": days.size(), "total_reward": total_reward, "total_credited_steps": total_credited_steps, "results": results}

func get_day(day_key: String) -> Dictionary:
	return day_ledger.get(day_key, _new_day(day_key)).duplicate(true)

func get_recent_days(limit: int = 14) -> Array[Dictionary]:
	var keys: Array[String] = []
	for day_key: String in day_ledger:
		keys.append(day_key)
	keys.sort()
	keys.reverse()
	var result: Array[Dictionary] = []
	for index: int in mini(limit, keys.size()):
		result.append(day_ledger[keys[index]].duplicate(true))
	return result

func get_summary(days: int = 7) -> Dictionary:
	var recent := get_recent_days(days)
	var observed := 0
	var credited := 0
	var rewards := 0
	var active_days := 0
	for day: Dictionary in recent:
		observed += int(day.get("observed_steps", 0))
		credited += int(day.get("credited_steps", 0))
		rewards += int(day.get("reward_credited", 0))
		if int(day.get("observed_steps", 0)) > 0: active_days += 1
	return {"days": recent.size(), "observed_steps": observed, "credited_steps": credited, "rewards": rewards, "active_days": active_days, "average_steps": 0 if recent.is_empty() else observed / recent.size()}

func reward_for_steps(steps: int) -> int:
	return mini(daily_reward_cap, maxi(0, steps) / maxi(1, steps_per_stride))

func _validate_input(day_key: String, steps: int, source: String, sample_hash: String, options: Dictionary) -> Dictionary:
	if not _valid_day_key(day_key): return {"ok": false, "reason": "invalid_day_key"}
	if steps < 0 or steps > MAX_DAILY_STEPS * 2: return {"ok": false, "reason": "implausible_step_total"}
	if source not in SOURCE_NAMES: return {"ok": false, "reason": "unknown_source"}
	if sample_hash.length() < 8 or sample_hash.length() > 128: return {"ok": false, "reason": "invalid_sample_hash"}
	var today_unix := int(Time.get_unix_time_from_system())
	var day_unix := int(Time.get_unix_time_from_datetime_string(day_key + "T12:00:00"))
	if day_unix > today_unix + 86400: return {"ok": false, "reason": "future_day"}
	if today_unix - day_unix > MAX_BACKFILL_DAYS * 86400 and not bool(options.get("allow_historical_import", false)):
		return {"ok": false, "reason": "outside_backfill_window"}
	return {"ok": true}

func _valid_day_key(value: String) -> bool:
	if value.length() != 10 or value[4] != "-" or value[7] != "-": return false
	var parts := value.split("-")
	if parts.size() != 3: return false
	var year := int(parts[0]); var month := int(parts[1]); var day := int(parts[2])
	return year >= 2020 and month >= 1 and month <= 12 and day >= 1 and day <= 31

func _new_day(day_key: String) -> Dictionary:
	return {"day_key": day_key, "observed_steps": 0, "latest_reported_steps": 0, "credited_steps": 0, "reward_credited": 0, "source": "", "timezone": "", "updated_at": 0, "sync_count": 0, "correction_count": 0}

func _fallback_hash(day: Dictionary) -> String:
	var context := HashingContext.new(); context.start(HashingContext.HASH_SHA256); context.update(JSON.stringify(day).to_utf8_buffer()); return context.finish().hex_encode()

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "day_ledger": day_ledger.duplicate(true), "deliveries": deliveries.duplicate(true), "processed_sample_hashes": processed_sample_hashes.duplicate(), "steps_per_stride": steps_per_stride, "daily_reward_cap": daily_reward_cap, "last_sync_unix": last_sync_unix}

func restore(data: Dictionary) -> Dictionary:
	day_ledger = data.get("day_ledger", {}).duplicate(true) if data.get("day_ledger", {}) is Dictionary else {}
	deliveries = data.get("deliveries", []).duplicate(true) if data.get("deliveries", []) is Array else []
	processed_sample_hashes.clear()
	for hash_value: Variant in data.get("processed_sample_hashes", []): processed_sample_hashes.append(String(hash_value))
	steps_per_stride = clampi(int(data.get("steps_per_stride", DEFAULT_STEPS_PER_STRIDE)), 25, 500)
	daily_reward_cap = clampi(int(data.get("daily_reward_cap", DEFAULT_DAILY_REWARD_CAP)), 20, 1000)
	last_sync_unix = maxi(0, int(data.get("last_sync_unix", 0)))
	ledger_changed.emit()
	return {"ok": true}
