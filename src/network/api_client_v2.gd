class_name StepCityApiClient
extends Node

## Small production HTTP client for the StepCity API. It serializes mutations,
## applies authentication and request IDs, enforces response limits, refreshes
## expiring access tokens, and exposes typed convenience methods without coupling
## gameplay systems to HTTPRequest.

signal request_started(request_id: String, method: String, path: String)
signal request_succeeded(request_id: String, status_code: int, data: Variant)
signal request_failed(request_id: String, status_code: int, error: Dictionary)
signal authentication_expired()
signal connectivity_changed(online: bool)
signal server_time_received(unix_time: int)

const DEFAULT_TIMEOUT_SECONDS := 15.0
const MAX_RESPONSE_BYTES := 2 * 1024 * 1024
const MAX_QUEUE_SIZE := 100
const TOKEN_REFRESH_LEEWAY_SECONDS := 60
const USER_AGENT := "StepCity-Godot/1"

var base_url := "http://127.0.0.1:8787"
var access_token := ""
var refresh_token := ""
var access_token_expires_at := 0
var player_id := ""
var device_id := ""
var app_version := "development"
var locale := "en-US"
var is_online := true
var request_queue: Array[Dictionary] = []
var active_request: Dictionary = {}
var response_cache: Dictionary = {}
var server_time_offset_seconds := 0
var _sequence := 0
var _http: HTTPRequest

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = DEFAULT_TIMEOUT_SECONDS
	_http.use_threads = true
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)

func configure(options: Dictionary) -> void:
	base_url = String(options.get("base_url", base_url)).trim_suffix("/")
	player_id = String(options.get("player_id", player_id))
	device_id = String(options.get("device_id", device_id))
	app_version = String(options.get("app_version", app_version))
	locale = String(options.get("locale", locale))
	if options.has("timeout_seconds") and _http != null:
		_http.timeout = clampf(float(options["timeout_seconds"]), 3.0, 60.0)

func set_credentials(token: String, token_expires_at: int, new_refresh_token: String = "") -> void:
	access_token = token
	access_token_expires_at = maxi(0, token_expires_at)
	if not new_refresh_token.is_empty():
		refresh_token = new_refresh_token

func clear_credentials() -> void:
	access_token = ""
	refresh_token = ""
	access_token_expires_at = 0

func queue_request(method: int, path: String, body: Variant = null, options: Dictionary = {}) -> Dictionary:
	if request_queue.size() >= MAX_QUEUE_SIZE:
		return {"ok": false, "reason": "request_queue_full"}
	if not path.begins_with("/") or ".." in path:
		return {"ok": false, "reason": "invalid_path"}
	_sequence += 1
	var now := int(Time.get_unix_time_from_system())
	var request_id := String(options.get("request_id", "req-%d-%06d" % [now, _sequence]))
	var request_data := {
		"id": request_id,
		"method": method,
		"path": path,
		"body": body,
		"headers": options.get("headers", {}).duplicate(true),
		"requires_auth": bool(options.get("requires_auth", true)),
		"idempotency_key": String(options.get("idempotency_key", request_id)),
		"cache_key": String(options.get("cache_key", "")),
		"cache_ttl": maxi(0, int(options.get("cache_ttl", 0))),
		"created_at": now,
		"metadata": options.get("metadata", {}).duplicate(true)
	}
	var cache_key := String(request_data["cache_key"])
	if method == HTTPClient.METHOD_GET and not cache_key.is_empty():
		var cached := get_cached(cache_key)
		if not cached.is_empty():
			call_deferred("_emit_cached_success", request_id, cached)
			return {"ok": true, "request_id": request_id, "cached": true}
	request_queue.append(request_data)
	_pump_queue()
	return {"ok": true, "request_id": request_id, "cached": false}

func cancel_request(request_id: String) -> bool:
	for index: int in request_queue.size():
		if String(request_queue[index].get("id", "")) == request_id:
			request_queue.remove_at(index)
			return true
	if not active_request.is_empty() and String(active_request.get("id", "")) == request_id:
		_http.cancel_request()
		active_request = {}
		_pump_queue()
		return true
	return false

func get_profile() -> Dictionary:
	return queue_request(HTTPClient.METHOD_GET, "/v1/me", null, {"cache_key": "profile", "cache_ttl": 60})

func update_profile(changes: Dictionary) -> Dictionary:
	return queue_request(HTTPClient.METHOD_PATCH, "/v1/me", changes, {"idempotency_key": _operation_key("profile")})

func upload_health_day(day_key: String, steps: int, source: String, sample_hash: String) -> Dictionary:
	var body := {"day_key": day_key, "steps": maxi(0, steps), "source": source, "sample_hash": sample_hash}
	return queue_request(HTTPClient.METHOD_POST, "/v1/health/days", body, {"idempotency_key": "health:%s:%s" % [player_id, day_key]})

func fetch_wallet() -> Dictionary:
	return queue_request(HTTPClient.METHOD_GET, "/v1/wallet", null, {"cache_key": "wallet", "cache_ttl": 15})

func post_city_snapshot(snapshot: Dictionary, revision: int) -> Dictionary:
	return queue_request(HTTPClient.METHOD_PUT, "/v1/city/snapshot", {"revision": revision, "snapshot": snapshot}, {"idempotency_key": "city:%s:%d" % [player_id, revision]})

func fetch_city_snapshot(friend_id: String) -> Dictionary:
	return queue_request(HTTPClient.METHOD_GET, "/v1/players/%s/city" % _url_segment(friend_id), null, {"cache_key": "friend_city:%s" % friend_id, "cache_ttl": 120})

func fetch_friends(cursor: String = "") -> Dictionary:
	var path := "/v1/friends?limit=50"
	if not cursor.is_empty():
		path += "&cursor=%s" % cursor.uri_encode()
	return queue_request(HTTPClient.METHOD_GET, path, null, {"cache_key": "friends:%s" % cursor, "cache_ttl": 30})

func send_friend_request(friend_code: String) -> Dictionary:
	return queue_request(HTTPClient.METHOD_POST, "/v1/friends/requests", {"friend_code": friend_code.strip_edges().to_upper()}, {"idempotency_key": _operation_key("friend_request")})

func respond_to_friend_request(request_id: String, accept: bool) -> Dictionary:
	var action := "accept" if accept else "decline"
	return queue_request(HTTPClient.METHOD_POST, "/v1/friends/requests/%s/%s" % [_url_segment(request_id), action], {}, {"idempotency_key": "friend_response:%s:%s" % [request_id, action]})

func remove_friend(friend_id: String) -> Dictionary:
	return queue_request(HTTPClient.METHOD_DELETE, "/v1/friends/%s" % _url_segment(friend_id), null, {"idempotency_key": _operation_key("remove_friend")})

func send_reaction(friend_id: String, reaction_id: String, snapshot_revision: int) -> Dictionary:
	var body := {"reaction_id": reaction_id, "snapshot_revision": snapshot_revision}
	return queue_request(HTTPClient.METHOD_POST, "/v1/players/%s/reactions" % _url_segment(friend_id), body, {"idempotency_key": _operation_key("reaction")})

func report_player(target_player_id: String, category: String, details: String = "") -> Dictionary:
	var body := {"target_player_id": target_player_id, "category": category, "details": details.left(500)}
	return queue_request(HTTPClient.METHOD_POST, "/v1/safety/reports", body, {"idempotency_key": _operation_key("report")})

func block_player(target_player_id: String) -> Dictionary:
	return queue_request(HTTPClient.METHOD_POST, "/v1/safety/blocks", {"target_player_id": target_player_id}, {"idempotency_key": "block:%s:%s" % [player_id, target_player_id]})

func fetch_remote_config() -> Dictionary:
	return queue_request(HTTPClient.METHOD_GET, "/v1/config?platform=%s&version=%s" % [OS.get_name().uri_encode(), app_version.uri_encode()], null, {"requires_auth": false, "cache_key": "remote_config", "cache_ttl": 300})

func health_check() -> Dictionary:
	return queue_request(HTTPClient.METHOD_GET, "/health", null, {"requires_auth": false})

func _pump_queue() -> void:
	if _http == null or not active_request.is_empty() or request_queue.is_empty() or not is_online:
		return
	var next: Dictionary = request_queue.pop_front()
	if bool(next.get("requires_auth", true)) and access_token.is_empty():
		request_failed.emit(String(next["id"]), 401, {"code": "authentication_required", "message": "Sign in is required."})
		authentication_expired.emit()
		call_deferred("_pump_queue")
		return
	if bool(next.get("requires_auth", true)) and _token_needs_refresh() and not refresh_token.is_empty() and String(next.get("path", "")) != "/v1/auth/refresh":
		request_queue.push_front(next)
		_queue_token_refresh()
		return
	active_request = next
	var headers := _build_headers(next)
	var body_text := ""
	if next.get("body") != null:
		body_text = JSON.stringify(next.get("body"))
	var url := base_url + String(next["path"])
	request_started.emit(String(next["id"]), _method_name(int(next["method"])), String(next["path"]))
	var error := _http.request(url, headers, int(next["method"]), body_text)
	if error != OK:
		var failed := active_request
		active_request = {}
		_set_connectivity(false)
		request_failed.emit(String(failed["id"]), 0, {"code": "transport_start_failed", "error": error})
		call_deferred("_pump_queue")

func _queue_token_refresh() -> void:
	var refresh_request := {
		"id": "refresh-%d" % Time.get_ticks_msec(), "method": HTTPClient.METHOD_POST,
		"path": "/v1/auth/refresh", "body": {"refresh_token": refresh_token},
		"headers": {}, "requires_auth": false, "idempotency_key": "", "cache_key": "",
		"cache_ttl": 0, "created_at": int(Time.get_unix_time_from_system()), "metadata": {"token_refresh": true}
	}
	request_queue.push_front(refresh_request)
	call_deferred("_pump_queue")

func _on_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if active_request.is_empty():
		return
	var completed := active_request
	active_request = {}
	var request_id := String(completed["id"])
	if result != HTTPRequest.RESULT_SUCCESS:
		_set_connectivity(false)
		request_failed.emit(request_id, response_code, {"code": "transport_error", "result": result, "retryable": true})
		call_deferred("_pump_queue")
		return
	_set_connectivity(true)
	if body.size() > MAX_RESPONSE_BYTES:
		request_failed.emit(request_id, response_code, {"code": "response_too_large", "retryable": false})
		call_deferred("_pump_queue")
		return
	_update_server_time(headers)
	var parsed: Variant = null
	if not body.is_empty():
		var body_text := body.get_string_from_utf8()
		parsed = JSON.parse_string(body_text)
		if parsed == null and not body_text.strip_edges().is_empty():
			request_failed.emit(request_id, response_code, {"code": "invalid_json", "body_preview": body_text.left(200), "retryable": false})
			call_deferred("_pump_queue")
			return
	if response_code >= 200 and response_code < 300:
		_handle_success_side_effects(completed, parsed)
		var cache_key := String(completed.get("cache_key", ""))
		if not cache_key.is_empty() and int(completed.get("cache_ttl", 0)) > 0:
			response_cache[cache_key] = {"data": parsed, "expires_at": int(Time.get_unix_time_from_system()) + int(completed["cache_ttl"])}
		request_succeeded.emit(request_id, response_code, parsed)
	else:
		var error := _normalize_error(response_code, parsed)
		if response_code == 401 and bool(completed.get("requires_auth", true)):
			clear_credentials()
			authentication_expired.emit()
		request_failed.emit(request_id, response_code, error)
	call_deferred("_pump_queue")

func _handle_success_side_effects(request_data: Dictionary, data: Variant) -> void:
	if bool(request_data.get("metadata", {}).get("token_refresh", false)) and data is Dictionary:
		set_credentials(String(data.get("access_token", "")), int(data.get("expires_at", 0)), String(data.get("refresh_token", refresh_token)))
	for prefix: String in ["wallet", "profile"]:
		if int(request_data.get("method", 0)) != HTTPClient.METHOD_GET:
			invalidate_cache(prefix)

func _build_headers(request_data: Dictionary) -> PackedStringArray:
	var headers := PackedStringArray([
		"Accept: application/json",
		"Content-Type: application/json",
		"User-Agent: %s" % USER_AGENT,
		"X-Request-ID: %s" % String(request_data["id"]),
		"X-App-Version: %s" % app_version,
		"X-Platform: %s" % OS.get_name(),
		"Accept-Language: %s" % locale
	])
	if not device_id.is_empty():
		headers.append("X-Device-ID: %s" % device_id)
	if bool(request_data.get("requires_auth", true)) and not access_token.is_empty():
		headers.append("Authorization: Bearer %s" % access_token)
	var idempotency_key := String(request_data.get("idempotency_key", ""))
	if not idempotency_key.is_empty() and int(request_data.get("method", 0)) != HTTPClient.METHOD_GET:
		headers.append("Idempotency-Key: %s" % idempotency_key)
	for key: String in request_data.get("headers", {}):
		headers.append("%s: %s" % [key, String(request_data["headers"][key])])
	return headers

func _update_server_time(headers: PackedStringArray) -> void:
	for header: String in headers:
		if header.to_lower().begins_with("x-server-unix:"):
			var server_unix := int(header.get_slice(":", 1).strip_edges())
			if server_unix > 0:
				server_time_offset_seconds = server_unix - int(Time.get_unix_time_from_system())
				server_time_received.emit(server_unix)

func get_server_unix_time() -> int:
	return int(Time.get_unix_time_from_system()) + server_time_offset_seconds

func get_cached(key: String) -> Dictionary:
	if not response_cache.has(key):
		return {}
	var entry: Dictionary = response_cache[key]
	if int(entry.get("expires_at", 0)) <= int(Time.get_unix_time_from_system()):
		response_cache.erase(key)
		return {}
	return {"data": entry.get("data"), "expires_at": entry.get("expires_at", 0)}

func invalidate_cache(prefix: String = "") -> void:
	if prefix.is_empty():
		response_cache.clear()
		return
	for key: String in response_cache.keys():
		if key.begins_with(prefix):
			response_cache.erase(key)

func _emit_cached_success(request_id: String, cached: Dictionary) -> void:
	request_succeeded.emit(request_id, 200, cached.get("data"))

func _normalize_error(status_code: int, data: Variant) -> Dictionary:
	var code := "http_%d" % status_code
	var message := "The server could not complete the request."
	var details: Variant = data
	if data is Dictionary:
		code = String(data.get("code", code))
		message = String(data.get("message", message))
	return {"code": code, "message": message.left(500), "details": details, "retryable": status_code in [408, 425, 429, 500, 502, 503, 504]}

func _token_needs_refresh() -> bool:
	return access_token_expires_at > 0 and access_token_expires_at <= int(Time.get_unix_time_from_system()) + TOKEN_REFRESH_LEEWAY_SECONDS

func _set_connectivity(value: bool) -> void:
	if is_online == value:
		return
	is_online = value
	connectivity_changed.emit(value)

func _operation_key(prefix: String) -> String:
	_sequence += 1
	return "%s:%s:%d:%d" % [prefix, player_id, int(Time.get_unix_time_from_system()), _sequence]

func _url_segment(value: String) -> String:
	return value.uri_encode().replace("/", "%2F")

func _method_name(method: int) -> String:
	match method:
		HTTPClient.METHOD_GET: return "GET"
		HTTPClient.METHOD_POST: return "POST"
		HTTPClient.METHOD_PUT: return "PUT"
		HTTPClient.METHOD_PATCH: return "PATCH"
		HTTPClient.METHOD_DELETE: return "DELETE"
		_: return str(method)
