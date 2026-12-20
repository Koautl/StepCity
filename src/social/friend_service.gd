class_name StepCityFriendService
extends RefCounted

## Local social-domain model. It validates state transitions, keeps exact step
## counts private, applies visit/reaction limits, and prepares backend mutations.

signal friend_added(friend: Dictionary)
signal friend_removed(friend_id: String)
signal request_received(request: Dictionary)
signal request_updated(request_id: String, status: String)
signal visit_started(friend_id: String)
signal reaction_sent(friend_id: String, reaction_id: String)
signal social_state_changed()

const SCHEMA_VERSION := 1
const MAX_FRIENDS := 100
const MAX_PENDING_REQUESTS := 50
const DAILY_VISIT_REWARDS := 10
const DAILY_REACTIONS_PER_FRIEND := 3
const FRIEND_CODE_LENGTH := 8

var own_player_id := ""
var own_friend_code := ""
var friends: Dictionary = {}
var incoming_requests: Dictionary = {}
var outgoing_requests: Dictionary = {}
var blocked_player_ids: Dictionary = {}
var visit_log: Array[Dictionary] = []
var reaction_log: Array[Dictionary] = []
var daily_counters: Dictionary = {}

func initialize(player_id: String, friend_code: String) -> Dictionary:
	own_player_id = player_id
	own_friend_code = normalize_friend_code(friend_code)
	if own_player_id.is_empty():
		return {"ok": false, "reason": "player_id_required"}
	if not own_friend_code.is_empty() and not is_valid_friend_code(own_friend_code):
		return {"ok": false, "reason": "invalid_friend_code"}
	_rotate_daily_counters()
	return {"ok": true}

func upsert_friend(profile: Dictionary) -> Dictionary:
	var validation := validate_public_profile(profile)
	if not bool(validation.get("ok", false)):
		return validation
	var friend_id := String(profile.get("player_id", ""))
	if friend_id == own_player_id:
		return {"ok": false, "reason": "cannot_friend_self"}
	if blocked_player_ids.has(friend_id):
		return {"ok": false, "reason": "player_blocked"}
	if not friends.has(friend_id) and friends.size() >= MAX_FRIENDS:
		return {"ok": false, "reason": "friend_limit_reached"}
	var safe_profile := sanitize_public_profile(profile)
	var is_new := not friends.has(friend_id)
	var existing: Dictionary = friends.get(friend_id, {})
	for key: String in safe_profile:
		existing[key] = safe_profile[key]
	existing["friend_since"] = int(existing.get("friend_since", Time.get_unix_time_from_system()))
	existing["last_updated_at"] = int(Time.get_unix_time_from_system())
	existing["favorite"] = bool(existing.get("favorite", false))
	existing["muted"] = bool(existing.get("muted", false))
	friends[friend_id] = existing
	if is_new:
		friend_added.emit(existing.duplicate(true))
	social_state_changed.emit()
	return {"ok": true, "friend": existing.duplicate(true), "created": is_new}

func remove_friend(friend_id: String) -> Dictionary:
	if not friends.has(friend_id):
		return {"ok": false, "reason": "not_friends"}
	friends.erase(friend_id)
	friend_removed.emit(friend_id)
	social_state_changed.emit()
	return {"ok": true}

func create_outgoing_request(friend_code: String) -> Dictionary:
	var normalized := normalize_friend_code(friend_code)
	if not is_valid_friend_code(normalized):
		return {"ok": false, "reason": "invalid_friend_code"}
	if normalized == own_friend_code:
		return {"ok": false, "reason": "cannot_friend_self"}
	if outgoing_requests.size() >= MAX_PENDING_REQUESTS:
		return {"ok": false, "reason": "pending_limit_reached"}
	for request: Dictionary in outgoing_requests.values():
		if String(request.get("friend_code", "")) == normalized and String(request.get("status", "")) == "pending":
			return {"ok": true, "duplicate": true, "request": request.duplicate(true)}
	var request_id := "out-%d-%04d" % [int(Time.get_unix_time_from_system()), randi_range(0, 9999)]
	var request := {"id": request_id, "friend_code": normalized, "status": "pending", "created_at": int(Time.get_unix_time_from_system())}
	outgoing_requests[request_id] = request
	social_state_changed.emit()
	return {"ok": true, "request": request.duplicate(true), "mutation": {"kind": "friend_request", "payload": {"friend_code": normalized}, "idempotency_key": request_id}}

func receive_request(request: Dictionary) -> Dictionary:
	var request_id := String(request.get("id", ""))
	var sender: Dictionary = request.get("sender", {})
	var sender_id := String(sender.get("player_id", ""))
	if request_id.is_empty() or sender_id.is_empty():
		return {"ok": false, "reason": "malformed_request"}
	if sender_id == own_player_id or blocked_player_ids.has(sender_id) or friends.has(sender_id):
		return {"ok": false, "reason": "request_not_allowed"}
	if incoming_requests.size() >= MAX_PENDING_REQUESTS and not incoming_requests.has(request_id):
		return {"ok": false, "reason": "pending_limit_reached"}
	var safe_request := {"id": request_id, "sender": sanitize_public_profile(sender), "status": "pending", "created_at": int(request.get("created_at", Time.get_unix_time_from_system()))}
	incoming_requests[request_id] = safe_request
	request_received.emit(safe_request.duplicate(true))
	social_state_changed.emit()
	return {"ok": true}

func respond_to_request(request_id: String, accept: bool) -> Dictionary:
	if not incoming_requests.has(request_id):
		return {"ok": false, "reason": "unknown_request"}
	var request: Dictionary = incoming_requests[request_id]
	if String(request.get("status", "")) != "pending":
		return {"ok": false, "reason": "request_already_resolved"}
	var status := "accepted" if accept else "declined"
	request["status"] = status
	request["resolved_at"] = int(Time.get_unix_time_from_system())
	incoming_requests[request_id] = request
	if accept:
		var result := upsert_friend(request.get("sender", {}))
		if not bool(result.get("ok", false)):
			request["status"] = "pending"
			incoming_requests[request_id] = request
			return result
	request_updated.emit(request_id, status)
	social_state_changed.emit()
	return {"ok": true, "status": status, "mutation": {"kind": "friend_response", "payload": {"request_id": request_id, "accept": accept}, "idempotency_key": "response:%s:%s" % [request_id, status]}}

func begin_visit(friend_id: String) -> Dictionary:
	_rotate_daily_counters()
	if not friends.has(friend_id):
		return {"ok": false, "reason": "not_friends"}
	if blocked_player_ids.has(friend_id):
		return {"ok": false, "reason": "player_blocked"}
	var reward_visits := int(daily_counters.get("reward_visits", 0))
	var reward_eligible := reward_visits < DAILY_VISIT_REWARDS
	if reward_eligible:
		daily_counters["reward_visits"] = reward_visits + 1
	var entry := {"friend_id": friend_id, "visited_at": int(Time.get_unix_time_from_system()), "reward_eligible": reward_eligible}
	visit_log.append(entry)
	while visit_log.size() > 200:
		visit_log.pop_front()
	var friend: Dictionary = friends[friend_id]
	friend["last_visited_at"] = entry["visited_at"]
	friends[friend_id] = friend
	visit_started.emit(friend_id)
	social_state_changed.emit()
	return {"ok": true, "friend": friend.duplicate(true), "reward_eligible": reward_eligible, "remaining_reward_visits": maxi(0, DAILY_VISIT_REWARDS - int(daily_counters["reward_visits"]))}

func send_reaction(friend_id: String, reaction_id: String, allowed_reactions: Array[String]) -> Dictionary:
	_rotate_daily_counters()
	if not friends.has(friend_id):
		return {"ok": false, "reason": "not_friends"}
	if reaction_id not in allowed_reactions:
		return {"ok": false, "reason": "reaction_not_allowed"}
	var reaction_counts: Dictionary = daily_counters.get("reactions_by_friend", {})
	var current := int(reaction_counts.get(friend_id, 0))
	if current >= DAILY_REACTIONS_PER_FRIEND:
		return {"ok": false, "reason": "daily_reaction_limit"}
	reaction_counts[friend_id] = current + 1
	daily_counters["reactions_by_friend"] = reaction_counts
	var entry := {"friend_id": friend_id, "reaction_id": reaction_id, "sent_at": int(Time.get_unix_time_from_system())}
	reaction_log.append(entry)
	while reaction_log.size() > 200:
		reaction_log.pop_front()
	reaction_sent.emit(friend_id, reaction_id)
	social_state_changed.emit()
	return {"ok": true, "entry": entry, "remaining": DAILY_REACTIONS_PER_FRIEND - current - 1, "mutation": {"kind": "reaction", "payload": entry, "idempotency_key": "reaction:%s:%s:%d" % [own_player_id, friend_id, entry["sent_at"]]}}

func block_player(player_id: String) -> Dictionary:
	if player_id.is_empty() or player_id == own_player_id:
		return {"ok": false, "reason": "invalid_player"}
	blocked_player_ids[player_id] = int(Time.get_unix_time_from_system())
	if friends.has(player_id):
		friends.erase(player_id)
	for request_id: String in incoming_requests.keys():
		if String(incoming_requests[request_id].get("sender", {}).get("player_id", "")) == player_id:
			incoming_requests.erase(request_id)
	social_state_changed.emit()
	return {"ok": true, "mutation": {"kind": "block_player", "payload": {"target_player_id": player_id}, "idempotency_key": "block:%s:%s" % [own_player_id, player_id]}}

func unblock_player(player_id: String) -> Dictionary:
	if not blocked_player_ids.has(player_id):
		return {"ok": false, "reason": "not_blocked"}
	blocked_player_ids.erase(player_id)
	social_state_changed.emit()
	return {"ok": true}

func set_favorite(friend_id: String, value: bool) -> bool:
	if not friends.has(friend_id):
		return false
	var friend: Dictionary = friends[friend_id]
	friend["favorite"] = value
	friends[friend_id] = friend
	social_state_changed.emit()
	return true

func set_muted(friend_id: String, value: bool) -> bool:
	if not friends.has(friend_id):
		return false
	var friend: Dictionary = friends[friend_id]
	friend["muted"] = value
	friends[friend_id] = friend
	social_state_changed.emit()
	return true

func get_sorted_friends() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for friend: Dictionary in friends.values():
		result.append(friend.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.get("favorite", false)) != bool(b.get("favorite", false)):
			return bool(a.get("favorite", false))
		var a_online := String(a.get("presence", "offline")) == "online"
		var b_online := String(b.get("presence", "offline")) == "online"
		if a_online != b_online:
			return a_online
		return String(a.get("display_name", "")).naturalnocasecmp_to(String(b.get("display_name", ""))) < 0
	)
	return result

func sanitize_public_profile(profile: Dictionary) -> Dictionary:
	var allowed_keys := ["player_id", "display_name", "city_name", "level", "avatar_id", "city_rating", "presence", "last_active_bucket", "snapshot_revision"]
	var safe: Dictionary = {}
	for key: String in allowed_keys:
		if profile.has(key):
			safe[key] = profile[key]
	safe["display_name"] = String(safe.get("display_name", "Walker")).strip_edges().left(24)
	safe["city_name"] = String(safe.get("city_name", "StepCity")).strip_edges().left(32)
	safe["level"] = maxi(1, int(safe.get("level", 1)))
	safe["city_rating"] = clampf(float(safe.get("city_rating", 0.0)), 0.0, 5.0)
	return safe

func validate_public_profile(profile: Dictionary) -> Dictionary:
	if String(profile.get("player_id", "")).is_empty(): return {"ok": false, "reason": "player_id_required"}
	if String(profile.get("display_name", "")).strip_edges().is_empty(): return {"ok": false, "reason": "display_name_required"}
	for private_key: String in ["steps", "step_count", "email", "health_data", "access_token", "location"]:
		if profile.has(private_key): return {"ok": false, "reason": "private_field_present", "field": private_key}
	return {"ok": true}

func normalize_friend_code(value: String) -> String:
	return value.strip_edges().to_upper().replace("-", "").replace(" ", "")

func is_valid_friend_code(value: String) -> bool:
	var normalized := normalize_friend_code(value)
	if normalized.length() != FRIEND_CODE_LENGTH: return false
	for character: String in normalized:
		if character not in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789": return false
	return true

func _rotate_daily_counters() -> void:
	var today := Time.get_date_string_from_system()
	if String(daily_counters.get("day_key", "")) == today:
		return
	daily_counters = {"day_key": today, "reward_visits": 0, "reactions_by_friend": {}}

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "own_player_id": own_player_id, "own_friend_code": own_friend_code, "friends": friends.duplicate(true), "incoming_requests": incoming_requests.duplicate(true), "outgoing_requests": outgoing_requests.duplicate(true), "blocked_player_ids": blocked_player_ids.duplicate(true), "visit_log": visit_log.duplicate(true), "reaction_log": reaction_log.duplicate(true), "daily_counters": daily_counters.duplicate(true)}

func restore(data: Dictionary) -> Dictionary:
	if int(data.get("schema_version", 1)) > SCHEMA_VERSION: return {"ok": false, "reason": "unsupported_schema"}
	own_player_id = String(data.get("own_player_id", ""))
	own_friend_code = String(data.get("own_friend_code", ""))
	friends = data.get("friends", {}).duplicate(true) if data.get("friends", {}) is Dictionary else {}
	incoming_requests = data.get("incoming_requests", {}).duplicate(true) if data.get("incoming_requests", {}) is Dictionary else {}
	outgoing_requests = data.get("outgoing_requests", {}).duplicate(true) if data.get("outgoing_requests", {}) is Dictionary else {}
	blocked_player_ids = data.get("blocked_player_ids", {}).duplicate(true) if data.get("blocked_player_ids", {}) is Dictionary else {}
	visit_log = data.get("visit_log", []).duplicate(true) if data.get("visit_log", []) is Array else []
	reaction_log = data.get("reaction_log", []).duplicate(true) if data.get("reaction_log", []) is Array else []
	daily_counters = data.get("daily_counters", {}).duplicate(true) if data.get("daily_counters", {}) is Dictionary else {}
	_rotate_daily_counters()
	social_state_changed.emit()
	return {"ok": true}
