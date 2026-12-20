class_name StepCitySeasonPass
extends RefCounted

## Free seasonal progression track. A premium track is modeled for future use but
## remains opt-in and contains no gameplay power. Rewards are individually claimed
## with idempotent wallet keys.

signal points_added(amount: int, total: int)
signal tier_unlocked(tier: int)
signal reward_claimed(tier: int, track: String, rewards: Dictionary)
signal season_completed(season_id: String)
signal state_changed()

const SCHEMA_VERSION := 1
const MAX_TIER := 30
const BASE_TIER_POINTS := 100

var season_id := "spring_bloom"
var season_name := "Spring Bloom"
var starts_at := 0
var ends_at := 0
var points := 0
var unlocked_tier := 0
var claimed_free: Array[int] = []
var claimed_premium: Array[int] = []
var premium_unlocked := false
var reward_track: Array[Dictionary] = []

func initialize(config: Dictionary = {}) -> void:
	season_id = String(config.get("season_id", season_id))
	season_name = String(config.get("season_name", season_name))
	starts_at = maxi(0, int(config.get("starts_at", starts_at)))
	ends_at = maxi(starts_at, int(config.get("ends_at", ends_at)))
	if config.get("rewards", []) is Array and not config.get("rewards", []).is_empty():
		reward_track = _sanitize_track(config["rewards"])
	else:
		reward_track = _default_track()
	unlocked_tier = _tier_for_points(points)
	state_changed.emit()

func add_points(amount: int, source: String = "gameplay") -> Dictionary:
	if amount <= 0:
		return {"ok": false, "reason": "invalid_amount"}
	if not is_active() and (starts_at > 0 or ends_at > 0):
		return {"ok": false, "reason": "season_inactive"}
	var previous_tier := unlocked_tier
	points += amount
	unlocked_tier = _tier_for_points(points)
	points_added.emit(amount, points)
	if unlocked_tier > previous_tier:
		for tier: int in range(previous_tier + 1, unlocked_tier + 1):
			tier_unlocked.emit(tier)
	if previous_tier < MAX_TIER and unlocked_tier >= MAX_TIER:
		season_completed.emit(season_id)
	state_changed.emit()
	return {"ok": true, "amount": amount, "source": source, "total": points, "tier": unlocked_tier, "tiers_gained": unlocked_tier - previous_tier}

func claim(tier: int, track: String, wallet: StepCityWallet) -> Dictionary:
	if tier < 1 or tier > MAX_TIER:
		return {"ok": false, "reason": "invalid_tier"}
	if tier > unlocked_tier:
		return {"ok": false, "reason": "tier_locked"}
	if track not in ["free", "premium"]:
		return {"ok": false, "reason": "invalid_track"}
	if track == "premium" and not premium_unlocked:
		return {"ok": false, "reason": "premium_locked"}
	var claimed := claimed_free if track == "free" else claimed_premium
	if tier in claimed:
		return {"ok": false, "reason": "already_claimed"}
	var tier_data := get_tier(tier)
	var rewards: Dictionary = tier_data.get(track, {}).duplicate(true)
	if rewards.is_empty():
		return {"ok": false, "reason": "no_reward"}
	if wallet == null:
		return {"ok": false, "reason": "wallet_required"}
	var result := wallet.grant(rewards, "season_reward", "season:%s:%s:%d" % [season_id, track, tier])
	if not bool(result.get("ok", false)):
		return {"ok": false, "reason": "wallet_rejected", "details": result}
	claimed.append(tier)
	claimed.sort()
	if track == "free": claimed_free = claimed
	else: claimed_premium = claimed
	reward_claimed.emit(tier, track, rewards)
	state_changed.emit()
	return {"ok": true, "tier": tier, "track": track, "rewards": rewards}

func unlock_premium(receipt_reference: String) -> Dictionary:
	if receipt_reference.strip_edges().is_empty():
		return {"ok": false, "reason": "verified_receipt_required"}
	premium_unlocked = true
	state_changed.emit()
	return {"ok": true}

func get_tier(tier: int) -> Dictionary:
	if tier < 1 or tier > reward_track.size(): return {}
	return reward_track[tier - 1].duplicate(true)

func get_view() -> Dictionary:
	var next_tier := mini(MAX_TIER, unlocked_tier + 1)
	var current_threshold := points_required_for_tier(unlocked_tier)
	var next_threshold := points_required_for_tier(next_tier)
	return {"season_id": season_id, "season_name": season_name, "points": points, "tier": unlocked_tier, "max_tier": MAX_TIER, "tier_progress": points - current_threshold, "tier_target": maxi(1, next_threshold - current_threshold), "premium_unlocked": premium_unlocked, "claimable_free": _claimable_count("free"), "claimable_premium": _claimable_count("premium"), "ends_at": ends_at, "seconds_remaining": maxi(0, ends_at - int(Time.get_unix_time_from_system())) if ends_at > 0 else 0}

func is_active(now_unix: int = 0) -> bool:
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	return (starts_at <= 0 or now >= starts_at) and (ends_at <= 0 or now < ends_at)

func points_required_for_tier(tier: int) -> int:
	var clamped := clampi(tier, 0, MAX_TIER)
	return clamped * BASE_TIER_POINTS + (clamped * maxi(0, clamped - 1) / 2) * 5

func _tier_for_points(total: int) -> int:
	var tier := 0
	for candidate: int in range(1, MAX_TIER + 1):
		if total >= points_required_for_tier(candidate): tier = candidate
		else: break
	return tier

func _claimable_count(track: String) -> int:
	if track == "premium" and not premium_unlocked: return 0
	var claimed := claimed_free if track == "free" else claimed_premium
	var count := 0
	for tier: int in range(1, unlocked_tier + 1):
		if tier not in claimed and not get_tier(tier).get(track, {}).is_empty(): count += 1
	return count

func _default_track() -> Array[Dictionary]:
	var track: Array[Dictionary] = []
	for tier: int in range(1, MAX_TIER + 1):
		var free_reward: Dictionary = {"coins": 100 + tier * 20}
		var premium_reward: Dictionary = {"coins": 180 + tier * 30}
		if tier % 3 == 0: free_reward["strides"] = 15 + tier
		if tier % 5 == 0: free_reward["gems"] = 1 + tier / 10
		if tier % 2 == 0: premium_reward["wood"] = 2 + tier / 4
		if tier % 4 == 0: premium_reward["stone"] = 2 + tier / 5
		if tier % 5 == 0: premium_reward["gems"] = 2 + tier / 10
		track.append({"tier": tier, "required_points": points_required_for_tier(tier), "free": free_reward, "premium": premium_reward})
	return track

func _sanitize_track(raw_track: Array) -> Array[Dictionary]:
	var track: Array[Dictionary] = []
	for tier: int in range(1, MAX_TIER + 1):
		var source: Dictionary = raw_track[tier - 1] if tier - 1 < raw_track.size() and raw_track[tier - 1] is Dictionary else {}
		track.append({"tier": tier, "required_points": points_required_for_tier(tier), "free": source.get("free", {}).duplicate(true), "premium": source.get("premium", {}).duplicate(true)})
	return track

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "season_id": season_id, "season_name": season_name, "starts_at": starts_at, "ends_at": ends_at, "points": points, "claimed_free": claimed_free.duplicate(), "claimed_premium": claimed_premium.duplicate(), "premium_unlocked": premium_unlocked, "reward_track": reward_track.duplicate(true)}

func restore(data: Dictionary) -> Dictionary:
	season_id = String(data.get("season_id", "spring_bloom")); season_name = String(data.get("season_name", "Spring Bloom")); starts_at = int(data.get("starts_at", 0)); ends_at = int(data.get("ends_at", 0)); points = maxi(0, int(data.get("points", 0))); premium_unlocked = bool(data.get("premium_unlocked", false))
	claimed_free.clear(); for tier: Variant in data.get("claimed_free", []): claimed_free.append(int(tier))
	claimed_premium.clear(); for tier: Variant in data.get("claimed_premium", []): claimed_premium.append(int(tier))
	reward_track = _sanitize_track(data.get("reward_track", [])) if data.get("reward_track", []) is Array and not data.get("reward_track", []).is_empty() else _default_track()
	unlocked_tier = _tier_for_points(points); state_changed.emit(); return {"ok": true}
