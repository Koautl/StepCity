class_name StepCitySocialSafety
extends RefCounted

## Safety and privacy policy enforcement for user-created names and lightweight
## social interactions. Launch social design is deliberately constrained to
## friend codes, visits, and curated positive reactions—there is no free-form chat.

signal content_rejected(field: String, reason: String)
signal player_blocked(player_id: String)
signal player_unblocked(player_id: String)
signal report_created(report: Dictionary)
signal rate_limit_reached(action: String, resets_at: int)

const SCHEMA_VERSION := 1
const MAX_DISPLAY_NAME := 24
const MAX_CITY_NAME := 32
const MAX_REPORT_DETAILS := 500
const REPORT_RETENTION_DAYS := 90
const REACTION_COOLDOWN_SECONDS := 5

const CURATED_REACTIONS: Dictionary = {
	"cozy": {"label": "So cozy!", "tone": "warm", "icon": "heart_home"},
	"creative": {"label": "So creative!", "tone": "inspired", "icon": "sparkle"},
	"lovely_park": {"label": "Lovely park!", "tone": "nature", "icon": "flower"},
	"great_layout": {"label": "Great layout!", "tone": "design", "icon": "map"},
	"amazing_city": {"label": "Amazing city!", "tone": "celebrate", "icon": "star"},
	"bright_day": {"label": "You made my day!", "tone": "friendly", "icon": "sun"}
}

const REPORT_CATEGORIES: Dictionary = {
	"inappropriate_name": "Inappropriate name",
	"impersonation": "Impersonation",
	"harassment": "Harassment through repeated requests",
	"cheating": "Suspected cheating",
	"privacy": "Privacy concern",
	"other": "Something else"
}

const BLOCKED_FRAGMENTS := [
	"http://", "https://", "www.", ".com", ".net", ".gg", "discord", "telegram",
	"whatsapp", "snapchat", "instagram", "tiktok", "onlyfans", "@gmail", "@yahoo"
]

const RATE_LIMITS: Dictionary = {
	"friend_request": {"limit": 10, "window": 3600},
	"reaction": {"limit": 30, "window": 3600},
	"report": {"limit": 5, "window": 86400},
	"profile_change": {"limit": 5, "window": 86400},
	"city_visit": {"limit": 120, "window": 3600}
}

var blocked_players: Dictionary = {}
var muted_players: Dictionary = {}
var local_reports: Array[Dictionary] = []
var action_timestamps: Dictionary = {}
var last_reaction_by_player: Dictionary = {}

func validate_display_name(value: String) -> Dictionary:
	return _validate_name(value, "display_name", MAX_DISPLAY_NAME)

func validate_city_name(value: String) -> Dictionary:
	return _validate_name(value, "city_name", MAX_CITY_NAME)

func _validate_name(value: String, field: String, max_length: int) -> Dictionary:
	var normalized := _normalize_whitespace(value)
	if normalized.length() < 2:
		return _reject(field, "too_short")
	if normalized.length() > max_length:
		return _reject(field, "too_long")
	if normalized != value.strip_edges():
		return _reject(field, "invalid_spacing")
	var lower := normalized.to_lower()
	for fragment: String in BLOCKED_FRAGMENTS:
		if fragment in lower:
			return _reject(field, "contact_or_link_not_allowed")
	if _looks_like_contact_info(normalized):
		return _reject(field, "contact_information_not_allowed")
	if _excessive_repetition(normalized):
		return _reject(field, "excessive_repetition")
	if _contains_control_characters(normalized):
		return _reject(field, "unsupported_characters")
	return {"ok": true, "value": normalized, "requires_server_review": _needs_server_review(normalized)}

func can_perform(action: String, now_unix: int = 0) -> Dictionary:
	if not RATE_LIMITS.has(action):
		return {"ok": false, "reason": "unknown_action"}
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	var rule: Dictionary = RATE_LIMITS[action]
	var window := int(rule["window"])
	var limit := int(rule["limit"])
	var timestamps: Array = action_timestamps.get(action, [])
	var recent: Array[int] = []
	for timestamp: Variant in timestamps:
		if int(timestamp) > now - window:
			recent.append(int(timestamp))
	action_timestamps[action] = recent
	if recent.size() >= limit:
		var resets_at := int(recent.front()) + window
		rate_limit_reached.emit(action, resets_at)
		return {"ok": false, "reason": "rate_limited", "resets_at": resets_at, "remaining": 0}
	return {"ok": true, "remaining": limit - recent.size(), "window_seconds": window}

func record_action(action: String, now_unix: int = 0) -> Dictionary:
	var allowed := can_perform(action, now_unix)
	if not bool(allowed.get("ok", false)):
		return allowed
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	var timestamps: Array = action_timestamps.get(action, [])
	timestamps.append(now)
	action_timestamps[action] = timestamps
	allowed["remaining"] = maxi(0, int(allowed.get("remaining", 1)) - 1)
	return allowed

func validate_reaction(target_player_id: String, reaction_id: String, now_unix: int = 0) -> Dictionary:
	if target_player_id.is_empty():
		return {"ok": false, "reason": "target_required"}
	if blocked_players.has(target_player_id):
		return {"ok": false, "reason": "player_blocked"}
	if not CURATED_REACTIONS.has(reaction_id):
		return {"ok": false, "reason": "reaction_not_allowed"}
	var now := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	var last_sent := int(last_reaction_by_player.get(target_player_id, 0))
	if now - last_sent < REACTION_COOLDOWN_SECONDS:
		return {"ok": false, "reason": "reaction_cooldown", "retry_at": last_sent + REACTION_COOLDOWN_SECONDS}
	var limit := record_action("reaction", now)
	if not bool(limit.get("ok", false)):
		return limit
	last_reaction_by_player[target_player_id] = now
	return {"ok": true, "reaction": CURATED_REACTIONS[reaction_id].duplicate(true)}

func block(player_id: String, reason: String = "user_choice") -> Dictionary:
	if player_id.is_empty():
		return {"ok": false, "reason": "player_id_required"}
	blocked_players[player_id] = {"blocked_at": int(Time.get_unix_time_from_system()), "reason": reason.left(64)}
	muted_players.erase(player_id)
	player_blocked.emit(player_id)
	return {"ok": true}

func unblock(player_id: String) -> Dictionary:
	if not blocked_players.has(player_id):
		return {"ok": false, "reason": "not_blocked"}
	blocked_players.erase(player_id)
	player_unblocked.emit(player_id)
	return {"ok": true}

func mute(player_id: String, duration_seconds: int = 0) -> Dictionary:
	if player_id.is_empty() or blocked_players.has(player_id):
		return {"ok": false, "reason": "invalid_player"}
	var expires_at := 0 if duration_seconds <= 0 else int(Time.get_unix_time_from_system()) + duration_seconds
	muted_players[player_id] = {"muted_at": int(Time.get_unix_time_from_system()), "expires_at": expires_at}
	return {"ok": true}

func is_muted(player_id: String) -> bool:
	if not muted_players.has(player_id):
		return false
	var expires_at := int(muted_players[player_id].get("expires_at", 0))
	if expires_at > 0 and expires_at <= int(Time.get_unix_time_from_system()):
		muted_players.erase(player_id)
		return false
	return true

func create_report(reporter_id: String, target_player_id: String, category: String, details: String = "", evidence: Dictionary = {}) -> Dictionary:
	if reporter_id.is_empty() or target_player_id.is_empty() or reporter_id == target_player_id:
		return {"ok": false, "reason": "invalid_participants"}
	if not REPORT_CATEGORIES.has(category):
		return {"ok": false, "reason": "invalid_category"}
	var limit := record_action("report")
	if not bool(limit.get("ok", false)):
		return limit
	var report := {
		"id": "report-%d-%04d" % [int(Time.get_unix_time_from_system()), randi_range(0, 9999)],
		"reporter_id": reporter_id,
		"target_player_id": target_player_id,
		"category": category,
		"details": details.strip_edges().left(MAX_REPORT_DETAILS),
		"evidence": _sanitize_evidence(evidence),
		"created_at": int(Time.get_unix_time_from_system()),
		"status": "pending_upload"
	}
	local_reports.append(report)
	_prune_reports()
	report_created.emit(report.duplicate(true))
	return {"ok": true, "report": report, "mutation": {"kind": "safety_report", "payload": report.duplicate(true), "idempotency_key": String(report["id"])}}

func mark_report_uploaded(report_id: String) -> bool:
	for index: int in local_reports.size():
		if String(local_reports[index].get("id", "")) == report_id:
			local_reports[index]["status"] = "submitted"
			local_reports[index]["submitted_at"] = int(Time.get_unix_time_from_system())
			return true
	return false

func get_reactions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for reaction_id: String in CURATED_REACTIONS:
		var reaction: Dictionary = CURATED_REACTIONS[reaction_id].duplicate(true)
		reaction["id"] = reaction_id
		result.append(reaction)
	return result

func _looks_like_contact_info(value: String) -> bool:
	var digits := 0
	for character: String in value:
		if character >= "0" and character <= "9": digits += 1
	return digits >= 7 or ("@" in value and "." in value)

func _excessive_repetition(value: String) -> bool:
	var run := 1
	var previous := ""
	for character: String in value.to_lower():
		if character == previous:
			run += 1
			if run >= 5: return true
		else: run = 1
		previous = character
	return false

func _contains_control_characters(value: String) -> bool:
	for index: int in value.length():
		var code := value.unicode_at(index)
		if code < 32 or code == 127: return true
	return false

func _needs_server_review(value: String) -> bool:
	var words := value.to_lower().split(" ", false)
	return words.size() > 4 or value.contains("_")

func _normalize_whitespace(value: String) -> String:
	return " ".join(value.strip_edges().split(" ", false))

func _sanitize_evidence(evidence: Dictionary) -> Dictionary:
	var safe: Dictionary = {}
	for key: String in ["friend_request_id", "reaction_id", "city_snapshot_revision", "observed_name"]:
		if evidence.has(key): safe[key] = String(evidence[key]).left(128)
	return safe

func _prune_reports() -> void:
	var cutoff := int(Time.get_unix_time_from_system()) - REPORT_RETENTION_DAYS * 86400
	local_reports = local_reports.filter(func(report: Dictionary) -> bool: return int(report.get("created_at", 0)) >= cutoff)

func _reject(field: String, reason: String) -> Dictionary:
	content_rejected.emit(field, reason)
	return {"ok": false, "field": field, "reason": reason}

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "blocked_players": blocked_players.duplicate(true), "muted_players": muted_players.duplicate(true), "local_reports": local_reports.duplicate(true), "action_timestamps": action_timestamps.duplicate(true), "last_reaction_by_player": last_reaction_by_player.duplicate(true)}

func restore(data: Dictionary) -> Dictionary:
	blocked_players = data.get("blocked_players", {}).duplicate(true) if data.get("blocked_players", {}) is Dictionary else {}
	muted_players = data.get("muted_players", {}).duplicate(true) if data.get("muted_players", {}) is Dictionary else {}
	local_reports = data.get("local_reports", []).duplicate(true) if data.get("local_reports", []) is Array else []
	action_timestamps = data.get("action_timestamps", {}).duplicate(true) if data.get("action_timestamps", {}) is Dictionary else {}
	last_reaction_by_player = data.get("last_reaction_by_player", {}).duplicate(true) if data.get("last_reaction_by_player", {}) is Dictionary else {}
	_prune_reports()
	return {"ok": true}
