class_name StepCitySaveRepository
extends RefCounted

## Versioned, atomic local persistence with checksums, backup recovery, section
## migrations, and export/import validation. Health authorization tokens are
## intentionally excluded; platform keychains own those secrets.

signal save_started(slot: String)
signal save_completed(slot: String, byte_count: int, duration_ms: int)
signal save_failed(slot: String, reason: String)
signal load_completed(slot: String, source: String)
signal migration_applied(from_version: int, to_version: int)
signal recovery_performed(slot: String, source: String)

const CURRENT_SCHEMA_VERSION := 4
const SAVE_DIRECTORY := "user://saves"
const EXPORT_DIRECTORY := "user://exports"
const FILE_PREFIX := "stepcity_"
const FILE_EXTENSION := ".save.json"
const MAX_BACKUPS := 3
const MAX_SAVE_BYTES := 8 * 1024 * 1024
const MAX_IMPORT_BUILDINGS := 5000

var last_error := ""
var last_save_duration_ms := 0
var last_save_bytes := 0
var migrations_run: Array[Dictionary] = []

func save(slot: String, sections: Dictionary, metadata: Dictionary = {}) -> Dictionary:
	var safe_slot := _sanitize_slot(slot)
	if safe_slot.is_empty():
		return _failure(slot, "invalid_slot")
	if not _ensure_directories():
		return _failure(safe_slot, "directory_unavailable")
	var start_ticks := Time.get_ticks_msec()
	save_started.emit(safe_slot)
	var validation := validate_sections(sections)
	if not bool(validation.get("ok", false)):
		return _failure(safe_slot, "invalid_sections:%s" % ",".join(validation.get("errors", [])))
	var now := int(Time.get_unix_time_from_system())
	var payload := {
		"format": "stepcity-save",
		"schema_version": CURRENT_SCHEMA_VERSION,
		"saved_at": now,
		"slot": safe_slot,
		"app_version": String(metadata.get("app_version", ProjectSettings.get_setting("application/config/version", "development"))),
		"platform": OS.get_name(),
		"device_id_hash": String(metadata.get("device_id_hash", "local")),
		"sections": sections.duplicate(true)
	}
	var content_without_checksum := JSON.stringify(payload)
	payload["checksum"] = _checksum(content_without_checksum)
	var content := JSON.stringify(payload, "\t")
	var bytes := content.to_utf8_buffer().size()
	if bytes > MAX_SAVE_BYTES:
		return _failure(safe_slot, "save_too_large")
	var final_path := _slot_path(safe_slot)
	var temporary_path := final_path + ".tmp"
	var write_result := _write_text(temporary_path, content)
	if not bool(write_result.get("ok", false)):
		return _failure(safe_slot, String(write_result.get("reason", "write_failed")))
	if FileAccess.file_exists(final_path):
		_rotate_backups(safe_slot)
		var backup_error := DirAccess.copy_absolute(final_path, _backup_path(safe_slot, 1))
		if backup_error != OK:
			DirAccess.remove_absolute(temporary_path)
			return _failure(safe_slot, "backup_failed:%d" % backup_error)
	var rename_error := DirAccess.rename_absolute(temporary_path, final_path)
	if rename_error != OK:
		DirAccess.remove_absolute(temporary_path)
		return _failure(safe_slot, "atomic_replace_failed:%d" % rename_error)
	last_save_duration_ms = Time.get_ticks_msec() - start_ticks
	last_save_bytes = bytes
	last_error = ""
	save_completed.emit(safe_slot, bytes, last_save_duration_ms)
	return {"ok": true, "slot": safe_slot, "path": final_path, "bytes": bytes, "duration_ms": last_save_duration_ms, "saved_at": now}

func load_slot(slot: String, allow_recovery: bool = true) -> Dictionary:
	var safe_slot := _sanitize_slot(slot)
	if safe_slot.is_empty():
		return _failure(slot, "invalid_slot")
	var candidates: Array[Dictionary] = [{"path": _slot_path(safe_slot), "source": "primary"}]
	if allow_recovery:
		for index: int in range(1, MAX_BACKUPS + 1):
			candidates.append({"path": _backup_path(safe_slot, index), "source": "backup_%d" % index})
	var attempted: Array[Dictionary] = []
	for candidate: Dictionary in candidates:
		var path := String(candidate["path"])
		if not FileAccess.file_exists(path):
			continue
		var result := _read_and_validate(path)
		attempted.append({"source": candidate["source"], "reason": result.get("reason", "")})
		if not bool(result.get("ok", false)):
			continue
		var payload: Dictionary = result["payload"]
		var migration := _migrate_payload(payload)
		if not bool(migration.get("ok", false)):
			continue
		payload = migration["payload"]
		var source := String(candidate["source"])
		if source != "primary":
			recovery_performed.emit(safe_slot, source)
		load_completed.emit(safe_slot, source)
		last_error = ""
		return {"ok": true, "slot": safe_slot, "source": source, "payload": payload, "migrations": migration.get("migrations", [])}
	return _failure(safe_slot, "no_valid_save:%s" % JSON.stringify(attempted))

func delete_slot(slot: String) -> Dictionary:
	var safe_slot := _sanitize_slot(slot)
	if safe_slot.is_empty():
		return {"ok": false, "reason": "invalid_slot"}
	var removed := 0
	for path: String in _all_slot_paths(safe_slot):
		if FileAccess.file_exists(path):
			var error := DirAccess.remove_absolute(path)
			if error != OK:
				return {"ok": false, "reason": "remove_failed", "path": path, "error": error}
			removed += 1
	return {"ok": true, "removed_files": removed}

func list_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var directory := DirAccess.open(SAVE_DIRECTORY)
	if directory == null:
		return result
	directory.list_dir_begin()
	var filename := directory.get_next()
	while not filename.is_empty():
		if not directory.current_is_dir() and filename.begins_with(FILE_PREFIX) and filename.ends_with(FILE_EXTENSION) and not ".backup." in filename:
			var slot := filename.trim_prefix(FILE_PREFIX).trim_suffix(FILE_EXTENSION)
			var path := SAVE_DIRECTORY.path_join(filename)
			var result_header := _read_header(path)
			result.append({
				"slot": slot,
				"path": path,
				"bytes": FileAccess.get_file_as_bytes(path).size(),
				"saved_at": int(result_header.get("saved_at", 0)),
				"schema_version": int(result_header.get("schema_version", 0)),
				"valid": bool(result_header.get("valid", false))
			})
		filename = directory.get_next()
	directory.list_dir_end()
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["saved_at"]) > int(b["saved_at"]))
	return result

func export_slot(slot: String, include_diagnostics: bool = false) -> Dictionary:
	var loaded := load_slot(slot, true)
	if not bool(loaded.get("ok", false)):
		return loaded
	if not _ensure_directories():
		return {"ok": false, "reason": "directory_unavailable"}
	var payload: Dictionary = loaded["payload"].duplicate(true)
	payload.erase("device_id_hash")
	if include_diagnostics:
		payload["export_diagnostics"] = {"platform": OS.get_name(), "locale": OS.get_locale(), "exported_at": int(Time.get_unix_time_from_system())}
	var timestamp := Time.get_datetime_string_from_system(false, true).replace(":", "-")
	var path := EXPORT_DIRECTORY.path_join("stepcity-export-%s.json" % timestamp)
	var content := JSON.stringify(payload, "\t")
	var result := _write_text(path, content)
	if not bool(result.get("ok", false)):
		return result
	return {"ok": true, "path": path, "bytes": content.to_utf8_buffer().size()}

func inspect_import(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"ok": false, "reason": "file_not_found"}
	var result := _read_and_validate(path)
	if not bool(result.get("ok", false)):
		return result
	var payload: Dictionary = result["payload"]
	var migration := _migrate_payload(payload)
	if not bool(migration.get("ok", false)):
		return migration
	payload = migration["payload"]
	var sections: Dictionary = payload.get("sections", {})
	var validation := validate_sections(sections)
	if not bool(validation.get("ok", false)):
		return validation
	return {
		"ok": true,
		"schema_version": int(payload.get("schema_version", 0)),
		"saved_at": int(payload.get("saved_at", 0)),
		"app_version": String(payload.get("app_version", "unknown")),
		"section_names": sections.keys(),
		"migrations": migration.get("migrations", []),
		"payload": payload
	}

func import_to_slot(path: String, destination_slot: String) -> Dictionary:
	var inspection := inspect_import(path)
	if not bool(inspection.get("ok", false)):
		return inspection
	var payload: Dictionary = inspection["payload"]
	return save(destination_slot, payload.get("sections", {}), {"app_version": payload.get("app_version", "imported")})

func validate_sections(sections: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	if sections.is_empty():
		errors.append("sections_empty")
	for forbidden: String in ["health_token", "oauth_token", "refresh_token", "password", "keychain"]:
		if _contains_key_recursive(sections, forbidden):
			errors.append("forbidden_secret:%s" % forbidden)
	var city: Variant = sections.get("city", {})
	if city is Dictionary:
		var buildings: Variant = city.get("buildings", [])
		if buildings is Array and buildings.size() > MAX_IMPORT_BUILDINGS:
			errors.append("too_many_buildings")
	var json_probe := JSON.stringify(sections)
	if json_probe.to_utf8_buffer().size() > MAX_SAVE_BYTES:
		errors.append("sections_too_large")
	return {"ok": errors.is_empty(), "errors": errors}

func _migrate_payload(original: Dictionary) -> Dictionary:
	var payload := original.duplicate(true)
	var version := int(payload.get("schema_version", 1))
	if version > CURRENT_SCHEMA_VERSION:
		return {"ok": false, "reason": "save_from_newer_version"}
	var applied: Array[Dictionary] = []
	while version < CURRENT_SCHEMA_VERSION:
		var before := version
		match version:
			1: payload = _migrate_v1_to_v2(payload)
			2: payload = _migrate_v2_to_v3(payload)
			3: payload = _migrate_v3_to_v4(payload)
			_: return {"ok": false, "reason": "missing_migration:%d" % version}
		version += 1
		payload["schema_version"] = version
		var entry := {"from": before, "to": version}
		applied.append(entry)
		migrations_run.append(entry)
		migration_applied.emit(before, version)
	return {"ok": true, "payload": payload, "migrations": applied}

func _migrate_v1_to_v2(payload: Dictionary) -> Dictionary:
	var sections: Dictionary = payload.get("sections", payload.get("game_state", {}))
	if not sections.has("legacy") and payload.has("game_state"):
		sections = {"legacy": payload.get("game_state", {})}
	payload["sections"] = sections
	payload.erase("game_state")
	return payload

func _migrate_v2_to_v3(payload: Dictionary) -> Dictionary:
	var sections: Dictionary = payload.get("sections", {})
	if sections.has("wallet") and sections["wallet"] is Dictionary:
		var wallet: Dictionary = sections["wallet"]
		if not wallet.has("resources"):
			wallet = {"resources": wallet.duplicate(true), "reservations": {}, "transactions": []}
		sections["wallet"] = wallet
	payload["sections"] = sections
	return payload

func _migrate_v3_to_v4(payload: Dictionary) -> Dictionary:
	var sections: Dictionary = payload.get("sections", {})
	if not sections.has("settings"):
		sections["settings"] = {"reduced_motion": false, "music_enabled": true, "effects_enabled": true}
	if not sections.has("privacy"):
		sections["privacy"] = {"analytics_consent": false, "personalized_ads": false}
	payload["sections"] = sections
	return payload

func _read_and_validate(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "reason": "open_failed:%d" % FileAccess.get_open_error()}
	var length := file.get_length()
	if length <= 0 or length > MAX_SAVE_BYTES:
		return {"ok": false, "reason": "invalid_file_size"}
	var content := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(content)
	if not parsed is Dictionary:
		return {"ok": false, "reason": "invalid_json"}
	var payload: Dictionary = parsed
	if String(payload.get("format", "")) != "stepcity-save":
		return {"ok": false, "reason": "wrong_format"}
	var stored_checksum := String(payload.get("checksum", ""))
	var checksum_payload := payload.duplicate(true)
	checksum_payload.erase("checksum")
	var actual_checksum := _checksum(JSON.stringify(checksum_payload))
	if stored_checksum.is_empty() or stored_checksum != actual_checksum:
		return {"ok": false, "reason": "checksum_mismatch"}
	return {"ok": true, "payload": payload}

func _read_header(path: String) -> Dictionary:
	var result := _read_and_validate(path)
	if not bool(result.get("ok", false)):
		return {"valid": false}
	var payload: Dictionary = result["payload"]
	return {"valid": true, "saved_at": payload.get("saved_at", 0), "schema_version": payload.get("schema_version", 0)}

func _write_text(path: String, content: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "reason": "open_failed:%d" % FileAccess.get_open_error()}
	file.store_string(content)
	file.flush()
	file.close()
	return {"ok": true}

func _rotate_backups(slot: String) -> void:
	for index: int in range(MAX_BACKUPS, 1, -1):
		var older := _backup_path(slot, index - 1)
		var newer := _backup_path(slot, index)
		if FileAccess.file_exists(newer):
			DirAccess.remove_absolute(newer)
		if FileAccess.file_exists(older):
			DirAccess.rename_absolute(older, newer)

func _ensure_directories() -> bool:
	for path: String in [SAVE_DIRECTORY, EXPORT_DIRECTORY]:
		if not DirAccess.dir_exists_absolute(path):
			if DirAccess.make_dir_recursive_absolute(path) != OK:
				return false
	return true

func _slot_path(slot: String) -> String:
	return SAVE_DIRECTORY.path_join(FILE_PREFIX + slot + FILE_EXTENSION)

func _backup_path(slot: String, index: int) -> String:
	return _slot_path(slot) + ".backup.%d" % index

func _all_slot_paths(slot: String) -> Array[String]:
	var paths: Array[String] = [_slot_path(slot), _slot_path(slot) + ".tmp"]
	for index: int in range(1, MAX_BACKUPS + 1):
		paths.append(_backup_path(slot, index))
	return paths

func _sanitize_slot(slot: String) -> String:
	var stripped := slot.strip_edges().to_lower()
	var output := ""
	for character: String in stripped:
		if character in "abcdefghijklmnopqrstuvwxyz0123456789_-":
			output += character
	return output.left(48)

func _checksum(content: String) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(content.to_utf8_buffer())
	return context.finish().hex_encode()

func _contains_key_recursive(value: Variant, target: String) -> bool:
	if value is Dictionary:
		for key: Variant in value:
			if String(key).to_lower() == target:
				return true
			if _contains_key_recursive(value[key], target):
				return true
	elif value is Array:
		for item: Variant in value:
			if _contains_key_recursive(item, target):
				return true
	return false

func _failure(slot: String, reason: String) -> Dictionary:
	last_error = reason
	save_failed.emit(slot, reason)
	return {"ok": false, "slot": slot, "reason": reason}
