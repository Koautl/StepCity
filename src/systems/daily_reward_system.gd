class_name StepCityDailyRewardSystem
extends RefCounted

## Calendar rewards with server-time support, grace-day streaks, and an explicit
## claim transaction. The system never trusts a device time that moves backward.

signal reward_available(day_index: int, reward: Dictionary)
signal reward_claimed(day_index: int, reward: Dictionary, streak: int)
signal streak_changed(current: int, best: int)
signal cycle_completed(cycle: int)
signal state_changed()

const SCHEMA_VERSION := 1
const CYCLE_DAYS := 28
const DAY_SECONDS := 86400
const MAX_BACKWARD_DRIFT_SECONDS := 300

const REWARD_CALENDAR: Array[Dictionary] = [
	{"day": 1, "label": "Welcome Back", "rewards": {"coins": 100}},
	{"day": 2, "label": "Building Supplies", "rewards": {"wood": 3}},
	{"day": 3, "label": "Stride Parcel", "rewards": {"strides": 20}},
	{"day": 4, "label": "Stone Crate", "rewards": {"stone": 3}},
	{"day": 5, "label": "Town Treasury", "rewards": {"coins": 225}},
	{"day": 6, "label": "Fresh Produce", "rewards": {"food": 5}},
	{"day": 7, "label": "Weekly Chest", "rewards": {"coins": 350, "gems": 2}},
	{"day": 8, "label": "Welcome Back", "rewards": {"coins": 150}},
	{"day": 9, "label": "Lumber Stack", "rewards": {"wood": 5}},
	{"day": 10, "label": "Stride Parcel", "rewards": {"strides": 30}},
	{"day": 11, "label": "Mason's Pack", "rewards": {"stone": 5}},
	{"day": 12, "label": "Town Treasury", "rewards": {"coins": 300}},
	{"day": 13, "label": "Market Basket", "rewards": {"food": 7}},
	{"day": 14, "label": "Weekly Chest", "rewards": {"coins": 500, "gems": 3}},
	{"day": 15, "label": "Welcome Back", "rewards": {"coins": 225}},
	{"day": 16, "label": "Builder's Bundle", "rewards": {"wood": 6, "stone": 3}},
	{"day": 17, "label": "Stride Parcel", "rewards": {"strides": 45}},
	{"day": 18, "label": "Mason's Bundle", "rewards": {"stone": 6, "wood": 3}},
	{"day": 19, "label": "Town Treasury", "rewards": {"coins": 425}},
	{"day": 20, "label": "Harvest Box", "rewards": {"food": 10}},
	{"day": 21, "label": "Weekly Chest", "rewards": {"coins": 700, "gems": 4}},
	{"day": 22, "label": "Welcome Back", "rewards": {"coins": 300}},
	{"day": 23, "label": "Craft Crate", "rewards": {"wood": 8, "stone": 5}},
	{"day": 24, "label": "Stride Parcel", "rewards": {"strides": 60}},
	{"day": 25, "label": "Community Gift", "rewards": {"happiness": 8}},
	{"day": 26, "label": "Town Treasury", "rewards": {"coins": 600}},
	{"day": 27, "label": "Festival Pantry", "rewards": {"food": 15}},
	{"day": 28, "label": "Mayor's Chest", "rewards": {"coins": 1200, "gems": 8, "strides": 100}}
]

var current_streak := 0
var best_streak := 0
var total_claims := 0
var cycle_number := 0
var last_claim_day := ""
var last_claim_unix := 0
var last_observed_unix := 0
var pending_day_key := ""
var grace_tokens := 1
var max_grace_tokens := 1
var time_suspicious := false
var claim_history: Array[Dictionary] = []

func refresh(now_unix: int = 0, server_unix: int = 0) -> Dictionary:
	var resolved_now := _resolve_time(now_unix, server_unix)
	if resolved_now <= 0:
		return {"available": false, "reason": "invalid_time"}
	var day_key := Time.get_date_string_from_unix_time(resolved_now)
	var available := day_key != last_claim_day and not time_suspicious
	pending_day_key = day_key if available else ""
	if available:
		var reward := get_current_reward()
		reward_available.emit(int(reward.get("day", 1)), reward.duplicate(true))
	state_changed.emit()
	return {
		"available": available,
		"day_key": day_key,
		"reward": get_current_reward(),
		"streak": current_streak,
		"time_suspicious": time_suspicious
	}

func claim(wallet: StepCityWallet, now_unix: int = 0, server_unix: int = 0) -> Dictionary:
	var availability := refresh(now_unix, server_unix)
	if not bool(availability.get("available", false)):
		return {"ok": false, "reason": availability.get("reason", "not_available"), "details": availability}
	if wallet == null:
		return {"ok": false, "reason": "wallet_required"}
	var resolved_now := _resolve_time(now_unix, server_unix)
	var reward_entry := get_current_reward()
	var rewards: Dictionary = reward_entry.get("rewards", {}).duplicate(true)
	var idempotency_key := "daily:%s" % pending_day_key
	var result := wallet.grant(rewards, "daily_reward", idempotency_key)
	if not bool(result.get("ok", false)):
		return {"ok": false, "reason": "wallet_rejected", "details": result}
	var previous_streak := current_streak
	_update_streak(resolved_now)
	last_claim_day = pending_day_key
	last_claim_unix = resolved_now
	last_observed_unix = maxi(last_observed_unix, resolved_now)
	pending_day_key = ""
	total_claims += 1
	cycle_number = total_claims / CYCLE_DAYS
	var history_entry := {
		"day_key": last_claim_day,
		"claimed_at": resolved_now,
		"calendar_day": int(reward_entry.get("day", 1)),
		"cycle": cycle_number,
		"streak": current_streak,
		"rewards": rewards.duplicate(true)
	}
	claim_history.append(history_entry)
	while claim_history.size() > 60:
		claim_history.pop_front()
	if previous_streak != current_streak:
		streak_changed.emit(current_streak, best_streak)
	reward_claimed.emit(int(reward_entry.get("day", 1)), rewards, current_streak)
	if total_claims % CYCLE_DAYS == 0:
		cycle_completed.emit(cycle_number)
	state_changed.emit()
	return {"ok": true, "entry": history_entry}

func get_current_reward() -> Dictionary:
	var index := posmod(total_claims, CYCLE_DAYS)
	return REWARD_CALENDAR[index].duplicate(true)

func get_calendar_view() -> Array[Dictionary]:
	var view: Array[Dictionary] = []
	var current_index := posmod(total_claims, CYCLE_DAYS)
	for index: int in REWARD_CALENDAR.size():
		var entry := REWARD_CALENDAR[index].duplicate(true)
		entry["status"] = "claimed" if index < current_index else ("available" if index == current_index and not pending_day_key.is_empty() else "upcoming")
		entry["cycle"] = cycle_number
		view.append(entry)
	return view

func seconds_until_next_claim(now_unix: int = 0) -> int:
	var resolved_now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	var date := Time.get_date_dict_from_unix_time(resolved_now)
	var next_midnight := Time.get_unix_time_from_datetime_dict({
		"year": int(date.get("year", 1970)),
		"month": int(date.get("month", 1)),
		"day": int(date.get("day", 1)),
		"hour": 0, "minute": 0, "second": 0
	}) + DAY_SECONDS
	return maxi(0, int(next_midnight) - resolved_now)

func grant_grace_token(amount: int = 1) -> void:
	grace_tokens = clampi(grace_tokens + amount, 0, max_grace_tokens)
	state_changed.emit()

func clear_suspicious_time(server_unix: int) -> bool:
	if server_unix <= 0:
		return false
	last_observed_unix = server_unix
	time_suspicious = false
	state_changed.emit()
	return true

func _resolve_time(local_unix: int, server_unix: int) -> int:
	var resolved := server_unix if server_unix > 0 else local_unix
	if resolved <= 0:
		resolved = int(Time.get_unix_time_from_system())
	if last_observed_unix > 0 and resolved < last_observed_unix - MAX_BACKWARD_DRIFT_SECONDS and server_unix <= 0:
		time_suspicious = true
	else:
		last_observed_unix = maxi(last_observed_unix, resolved)
		if server_unix > 0:
			time_suspicious = false
	return resolved

func _update_streak(now_unix: int) -> void:
	if last_claim_unix <= 0:
		current_streak = 1
		best_streak = maxi(best_streak, current_streak)
		return
	var elapsed_days := int(floor(float(now_unix - last_claim_unix) / float(DAY_SECONDS)))
	if elapsed_days <= 1:
		current_streak += 1
	elif elapsed_days == 2 and grace_tokens > 0:
		grace_tokens -= 1
		current_streak += 1
	else:
		current_streak = 1
	best_streak = maxi(best_streak, current_streak)

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"current_streak": current_streak,
		"best_streak": best_streak,
		"total_claims": total_claims,
		"cycle_number": cycle_number,
		"last_claim_day": last_claim_day,
		"last_claim_unix": last_claim_unix,
		"last_observed_unix": last_observed_unix,
		"grace_tokens": grace_tokens,
		"max_grace_tokens": max_grace_tokens,
		"claim_history": claim_history.duplicate(true)
	}

func restore(data: Dictionary) -> Dictionary:
	if int(data.get("schema_version", 1)) > SCHEMA_VERSION:
		return {"ok": false, "reason": "unsupported_schema"}
	current_streak = maxi(0, int(data.get("current_streak", 0)))
	best_streak = maxi(current_streak, int(data.get("best_streak", current_streak)))
	total_claims = maxi(0, int(data.get("total_claims", 0)))
	cycle_number = total_claims / CYCLE_DAYS
	last_claim_day = String(data.get("last_claim_day", ""))
	last_claim_unix = maxi(0, int(data.get("last_claim_unix", 0)))
	last_observed_unix = maxi(last_claim_unix, int(data.get("last_observed_unix", last_claim_unix)))
	max_grace_tokens = maxi(0, int(data.get("max_grace_tokens", 1)))
	grace_tokens = clampi(int(data.get("grace_tokens", 1)), 0, max_grace_tokens)
	claim_history = data.get("claim_history", []).duplicate(true) if data.get("claim_history", []) is Array else []
	time_suspicious = false
	pending_day_key = ""
	state_changed.emit()
	return {"ok": true}

func validate_calendar() -> Array[String]:
	var errors: Array[String] = []
	if REWARD_CALENDAR.size() != CYCLE_DAYS:
		errors.append("calendar must contain %d days" % CYCLE_DAYS)
	for index: int in REWARD_CALENDAR.size():
		var entry: Dictionary = REWARD_CALENDAR[index]
		if int(entry.get("day", 0)) != index + 1:
			errors.append("calendar day %d is out of order" % (index + 1))
		var rewards: Dictionary = entry.get("rewards", {})
		if rewards.is_empty():
			errors.append("calendar day %d has no rewards" % (index + 1))
		for resource: String in rewards:
			if int(rewards[resource]) <= 0:
				errors.append("calendar day %d has invalid %s reward" % [index + 1, resource])
	return errors
