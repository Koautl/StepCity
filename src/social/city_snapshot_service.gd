class_name StepCitySnapshotService
extends RefCounted

## Builds privacy-safe, bounded city snapshots for friend visits. Snapshots contain
## presentation state only—never wallet balances, health records, exact activity,
## email, device identifiers, construction reservations, or authentication data.

signal snapshot_created(revision: int, content_hash: String)
signal snapshot_applied(owner_id: String, revision: int)
signal snapshot_rejected(reason: String)
signal cache_changed(entry_count: int)

const SCHEMA_VERSION := 2
const MAX_BUILDINGS := 500
const MAX_GRID_SIZE := 64
const MAX_CITY_NAME_LENGTH := 32
const MAX_OWNER_NAME_LENGTH := 24
const MAX_CACHE_ENTRIES := 30
const CACHE_TTL_SECONDS := 300
const ALLOWED_SEASONS := ["spring_bloom", "summer_festival", "autumn_glow", "winter_lights"]
const ALLOWED_BUILDING_KEYS := ["id", "catalog_id", "x", "y", "rotation", "level", "skin_id", "custom_color", "production_state"]

var local_revision := 0
var last_content_hash := ""
var snapshot_cache: Dictionary = {}

func create_snapshot(source: Dictionary, force_revision: bool = false) -> Dictionary:
	var city: Dictionary = source.get("city", {})
	var owner: Dictionary = source.get("owner", {})
	var sanitized_buildings := _sanitize_buildings(city.get("buildings", []))
	var payload := {
		"schema_version": SCHEMA_VERSION,
		"owner": {
			"player_id": String(owner.get("player_id", "")),
			"display_name": String(owner.get("display_name", "Walker")).strip_edges().left(MAX_OWNER_NAME_LENGTH),
			"avatar_id": String(owner.get("avatar_id", "default")),
			"level": maxi(1, int(owner.get("level", 1))),
			"city_rating": clampf(float(owner.get("city_rating", 0.0)), 0.0, 5.0)
		},
		"city": {
			"name": String(city.get("name", "StepCity")).strip_edges().left(MAX_CITY_NAME_LENGTH),
			"grid_width": clampi(int(city.get("grid_width", 10)), 4, MAX_GRID_SIZE),
			"grid_height": clampi(int(city.get("grid_height", 10)), 4, MAX_GRID_SIZE),
			"season": String(city.get("season", "spring_bloom")) if String(city.get("season", "spring_bloom")) in ALLOWED_SEASONS else "spring_bloom",
			"theme_id": String(city.get("theme_id", "default")).left(32),
			"buildings": sanitized_buildings,
			"showcase_achievements": _sanitize_string_array(city.get("showcase_achievements", []), 3, 48),
			"ambient_seed": int(city.get("ambient_seed", 1)) & 0x7fffffff
		},
		"created_at": int(Time.get_unix_time_from_system())
	}
	var validation := validate_snapshot(payload)
	if not bool(validation.get("ok", false)):
		snapshot_rejected.emit(String(validation.get("reason", "invalid_snapshot")))
		return validation
	var hash_payload := payload.duplicate(true)
	hash_payload.erase("created_at")
	var content_hash := _sha256(JSON.stringify(hash_payload))
	var content_changed := content_hash != last_content_hash
	if content_changed or force_revision:
		local_revision += 1
		last_content_hash = content_hash
	payload["revision"] = local_revision
	payload["content_hash"] = content_hash
	snapshot_created.emit(local_revision, content_hash)
	return {"ok": true, "snapshot": payload, "changed": content_changed}

func validate_snapshot(snapshot: Dictionary) -> Dictionary:
	if int(snapshot.get("schema_version", 0)) > SCHEMA_VERSION:
		return {"ok": false, "reason": "snapshot_from_newer_version"}
	var owner: Variant = snapshot.get("owner", {})
	var city: Variant = snapshot.get("city", {})
	if not owner is Dictionary or not city is Dictionary:
		return {"ok": false, "reason": "missing_sections"}
	if String(owner.get("player_id", "")).is_empty():
		return {"ok": false, "reason": "owner_id_required"}
	if String(city.get("name", "")).strip_edges().is_empty():
		return {"ok": false, "reason": "city_name_required"}
	var buildings: Variant = city.get("buildings", [])
	if not buildings is Array:
		return {"ok": false, "reason": "buildings_must_be_array"}
	if buildings.size() > MAX_BUILDINGS:
		return {"ok": false, "reason": "too_many_buildings"}
	var ids: Dictionary = {}
	for building: Variant in buildings:
		if not building is Dictionary:
			return {"ok": false, "reason": "invalid_building"}
		var building_id := String(building.get("id", ""))
		if building_id.is_empty() or ids.has(building_id):
			return {"ok": false, "reason": "invalid_building_id"}
		ids[building_id] = true
		if String(building.get("catalog_id", "")).is_empty():
			return {"ok": false, "reason": "catalog_id_required"}
		if abs(int(building.get("x", 0))) > MAX_GRID_SIZE or abs(int(building.get("y", 0))) > MAX_GRID_SIZE:
			return {"ok": false, "reason": "building_out_of_bounds"}
	for forbidden: String in ["steps", "step_count", "wallet", "email", "health", "token", "device_id", "location"]:
		if _contains_key_recursive(snapshot, forbidden):
			return {"ok": false, "reason": "private_data_present", "field": forbidden}
	return {"ok": true}

func cache_snapshot(snapshot: Dictionary) -> Dictionary:
	var validation := validate_snapshot(snapshot)
	if not bool(validation.get("ok", false)):
		return validation
	var owner_id := String(snapshot.get("owner", {}).get("player_id", ""))
	var existing: Dictionary = snapshot_cache.get(owner_id, {})
	if not existing.is_empty() and int(existing.get("snapshot", {}).get("revision", 0)) > int(snapshot.get("revision", 0)):
		return {"ok": false, "reason": "stale_revision"}
	snapshot_cache[owner_id] = {"snapshot": snapshot.duplicate(true), "cached_at": int(Time.get_unix_time_from_system()), "last_accessed_at": int(Time.get_unix_time_from_system())}
	_prune_cache()
	cache_changed.emit(snapshot_cache.size())
	return {"ok": true}

func get_cached(owner_id: String, allow_stale: bool = false) -> Dictionary:
	if not snapshot_cache.has(owner_id):
		return {}
	var entry: Dictionary = snapshot_cache[owner_id]
	var age := int(Time.get_unix_time_from_system()) - int(entry.get("cached_at", 0))
	if age > CACHE_TTL_SECONDS and not allow_stale:
		return {}
	entry["last_accessed_at"] = int(Time.get_unix_time_from_system())
	snapshot_cache[owner_id] = entry
	return {"snapshot": entry.get("snapshot", {}).duplicate(true), "stale": age > CACHE_TTL_SECONDS, "age_seconds": age}

func apply_snapshot(snapshot: Dictionary) -> Dictionary:
	var validation := validate_snapshot(snapshot)
	if not bool(validation.get("ok", false)):
		snapshot_rejected.emit(String(validation.get("reason", "invalid_snapshot")))
		return validation
	var migrated := _migrate_snapshot(snapshot)
	var owner_id := String(migrated.get("owner", {}).get("player_id", ""))
	cache_snapshot(migrated)
	snapshot_applied.emit(owner_id, int(migrated.get("revision", 0)))
	return {"ok": true, "snapshot": migrated}

func diff(previous: Dictionary, current: Dictionary) -> Dictionary:
	var old_buildings := _index_buildings(previous.get("city", {}).get("buildings", []))
	var new_buildings := _index_buildings(current.get("city", {}).get("buildings", []))
	var added: Array[Dictionary] = []
	var removed: Array[String] = []
	var changed: Array[Dictionary] = []
	for building_id: String in new_buildings:
		if not old_buildings.has(building_id):
			added.append(new_buildings[building_id].duplicate(true))
		elif JSON.stringify(old_buildings[building_id]) != JSON.stringify(new_buildings[building_id]):
			changed.append({"id": building_id, "before": old_buildings[building_id].duplicate(true), "after": new_buildings[building_id].duplicate(true)})
	for building_id: String in old_buildings:
		if not new_buildings.has(building_id):
			removed.append(building_id)
	return {"from_revision": int(previous.get("revision", 0)), "to_revision": int(current.get("revision", 0)), "added": added, "removed": removed, "changed": changed, "city_metadata_changed": JSON.stringify(previous.get("city", {}).duplicate(true).merged({"buildings": []}, true)) != JSON.stringify(current.get("city", {}).duplicate(true).merged({"buildings": []}, true))}

func _sanitize_buildings(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	for raw: Variant in value:
		if not raw is Dictionary or result.size() >= MAX_BUILDINGS:
			continue
		var safe: Dictionary = {}
		for key: String in ALLOWED_BUILDING_KEYS:
			if raw.has(key): safe[key] = raw[key]
		safe["id"] = String(safe.get("id", "building-%d" % result.size())).left(64)
		safe["catalog_id"] = String(safe.get("catalog_id", "")).left(64)
		safe["x"] = clampi(int(safe.get("x", 0)), -MAX_GRID_SIZE, MAX_GRID_SIZE)
		safe["y"] = clampi(int(safe.get("y", 0)), -MAX_GRID_SIZE, MAX_GRID_SIZE)
		safe["rotation"] = posmod(int(safe.get("rotation", 0)), 4)
		safe["level"] = clampi(int(safe.get("level", 1)), 1, 20)
		if safe.has("production_state"):
			var production: Dictionary = safe["production_state"] if safe["production_state"] is Dictionary else {}
			safe["production_state"] = {"ready": bool(production.get("ready", false))}
		result.append(safe)
	return result

func _migrate_snapshot(snapshot: Dictionary) -> Dictionary:
	var migrated := snapshot.duplicate(true)
	var version := int(migrated.get("schema_version", 1))
	if version == 1:
		var city: Dictionary = migrated.get("city", {})
		if not city.has("theme_id"): city["theme_id"] = "default"
		if not city.has("ambient_seed"): city["ambient_seed"] = String(migrated.get("owner", {}).get("player_id", "")).hash() & 0x7fffffff
		migrated["city"] = city
		migrated["schema_version"] = 2
	return migrated

func _index_buildings(buildings: Variant) -> Dictionary:
	var index: Dictionary = {}
	if buildings is Array:
		for building: Variant in buildings:
			if building is Dictionary: index[String(building.get("id", ""))] = building
	return index

func _sanitize_string_array(value: Variant, limit: int, length: int) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item: Variant in value:
			if result.size() >= limit: break
			result.append(String(item).left(length))
	return result

func _contains_key_recursive(value: Variant, target: String) -> bool:
	if value is Dictionary:
		for key: Variant in value:
			if String(key).to_lower() == target or _contains_key_recursive(value[key], target): return true
	elif value is Array:
		for item: Variant in value:
			if _contains_key_recursive(item, target): return true
	return false

func _prune_cache() -> void:
	while snapshot_cache.size() > MAX_CACHE_ENTRIES:
		var oldest_id := ""
		var oldest_access := 9223372036854775807
		for owner_id: String in snapshot_cache:
			var accessed := int(snapshot_cache[owner_id].get("last_accessed_at", 0))
			if accessed < oldest_access: oldest_access = accessed; oldest_id = owner_id
		if oldest_id.is_empty(): break
		snapshot_cache.erase(oldest_id)

func _sha256(content: String) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(content.to_utf8_buffer())
	return context.finish().hex_encode()

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "local_revision": local_revision, "last_content_hash": last_content_hash, "snapshot_cache": snapshot_cache.duplicate(true)}

func restore(data: Dictionary) -> Dictionary:
	local_revision = maxi(0, int(data.get("local_revision", 0)))
	last_content_hash = String(data.get("last_content_hash", ""))
	snapshot_cache = data.get("snapshot_cache", {}).duplicate(true) if data.get("snapshot_cache", {}) is Dictionary else {}
	_prune_cache()
	return {"ok": true}
