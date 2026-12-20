class_name StepCityRuntime
extends Node

## Composition root for the modular game domain. The current vertical-slice UI can
## migrate screen-by-screen while this runtime owns authoritative v2 state.

signal initialized(new_game: bool)
signal save_requested(reason: String)
signal save_completed(reason: String)
signal state_dirty(section: String)
signal fatal_error(code: String, details: Dictionary)

var events := StepCityEventBus.new()
var wallet := StepCityWallet.new()
var progression := StepCityProgression.new()
var construction := StepCityConstructionManager.new()
var production := StepCityProductionManager.new()
var quests := StepCityQuestSystem.new()
var achievements := StepCityAchievementSystem.new()
var daily_rewards := StepCityDailyRewardSystem.new()
var city_rating := StepCityRatingSystem.new()
var season_pass := StepCitySeasonPass.new()
var step_reconciliation := StepCityStepReconciliation.new()
var friends := StepCityFriendService.new()
var snapshots := StepCitySnapshotService.new()
var safety := StepCitySocialSafety.new()
var sync_queue := StepCityOfflineSyncQueue.new()
var remote_config := StepCityRemoteConfig.new()
var telemetry := StepCityTelemetry.new()
var accessibility := StepCityAccessibility.new()
var saves := StepCitySaveRepository.new()

var player_id := "local-player"
var city_state: Dictionary = {"name": "StepCity", "grid_width": 10, "grid_height": 10, "season": "spring_bloom", "buildings": []}
var settings: Dictionary = {}
var initialized_at := 0
var last_tick_unix := 0
var dirty_sections: Dictionary = {}
var autosave_interval_seconds := 30
var _autosave_elapsed := 0.0
var _is_initialized := false

func _ready() -> void:
	set_process(false)

func initialize(options: Dictionary = {}) -> Dictionary:
	player_id = String(options.get("player_id", player_id))
	remote_config.initialize(player_id)
	accessibility.initialize_from_system()
	var loaded := saves.load_slot(String(options.get("save_slot", "primary")), true)
	var is_new := not bool(loaded.get("ok", false))
	if is_new:
		_create_new_game(options)
	else:
		var restore_result := restore_sections(loaded.get("payload", {}).get("sections", {}))
		if not bool(restore_result.get("ok", false)):
			fatal_error.emit("restore_failed", restore_result)
			return restore_result
	_wire_signals()
	initialized_at = int(Time.get_unix_time_from_system())
	last_tick_unix = initialized_at
	_is_initialized = true
	set_process(true)
	initialized.emit(is_new)
	return {"ok": true, "new_game": is_new, "recovery_source": loaded.get("source", "new")}

func _create_new_game(options: Dictionary) -> void:
	wallet.initialize({"coins": 750, "strides": 100, "gems": 5, "wood": 10, "stone": 8, "food": 0, "happiness": 50})
	progression.initialize(1, 0)
	construction.initialize(wallet)
	production.initialize(wallet)
	quests.initialize(1)
	achievements.initialize()
	season_pass.initialize()
	friends.initialize(player_id, String(options.get("friend_code", "")))
	step_reconciliation.configure({"steps_per_stride": remote_config.get_balance("steps_per_stride", 100), "daily_reward_cap": remote_config.get_balance("daily_step_reward_cap", 200)})
	city_state = {"name": String(options.get("city_name", "StepCity")), "grid_width": 10, "grid_height": 10, "season": "spring_bloom", "buildings": [_starter_town_hall()]}
	settings = accessibility.get_profile()
	mark_dirty("all")

func _process(delta: float) -> void:
	if not _is_initialized: return
	var now := int(Time.get_unix_time_from_system())
	construction.tick(now)
	production.tick(now)
	last_tick_unix = now
	_autosave_elapsed += delta
	if _autosave_elapsed >= autosave_interval_seconds and not dirty_sections.is_empty():
		_autosave_elapsed = 0.0
		save_now("autosave")

func deliver_steps(day_key: String, total_steps: int, source: String, sample_hash: String) -> Dictionary:
	var result := step_reconciliation.reconcile(day_key, total_steps, source, sample_hash)
	if not bool(result.get("ok", false)): return result
	var reward := int(result.get("reward", 0))
	if reward > 0:
		var grant := wallet.grant({"strides": reward}, "step_delivery", "step_reward:%s:%s" % [day_key, sample_hash])
		if not bool(grant.get("ok", false)): return {"ok": false, "reason": "wallet_rejected", "details": grant}
	quests.set_metric("steps_today", total_steps, "quest_steps:%s:%s" % [day_key, sample_hash])
	achievements.set_absolute("lifetime_steps", _lifetime_steps(), "achievement_steps:%s:%s" % [day_key, sample_hash])
	mark_dirty("health")
	mark_dirty("wallet")
	return result

func place_building(catalog_id: String, position: Vector2i, rotation: int = 0) -> Dictionary:
	var definition := StepCityContentCatalog.get_building(catalog_id)
	if definition.is_empty(): return {"ok": false, "reason": "unknown_building"}
	if int(definition.get("unlock_level", 1)) > progression.level: return {"ok": false, "reason": "level_locked"}
	var occupied := _occupied_cells()
	var size_data: Array = definition.get("size", [1, 1])
	var width := int(size_data[0]); var height := int(size_data[1])
	if rotation % 2 == 1: var swap := width; width = height; height = swap
	for x: int in width:
		for y: int in height:
			var cell := position + Vector2i(x, y)
			if cell.x < 0 or cell.y < 0 or cell.x >= int(city_state["grid_width"]) or cell.y >= int(city_state["grid_height"]): return {"ok": false, "reason": "out_of_bounds"}
			if occupied.has("%d:%d" % [cell.x, cell.y]): return {"ok": false, "reason": "occupied"}
	var operation := construction.start_construction(catalog_id, position, rotation)
	if not bool(operation.get("ok", false)): return operation
	mark_dirty("construction")
	return operation

func collect_construction(operation_id: String) -> Dictionary:
	var result := construction.collect(operation_id)
	if not bool(result.get("ok", false)): return result
	var building: Dictionary = result.get("building", {})
	city_state["buildings"].append(building)
	quests.record_metric("buildings_placed", 1, "build:%s" % operation_id)
	achievements.add_progress("buildings_placed_total", 1, "achievement:build:%s" % operation_id)
	progression.add_xp(25, "construction:%s" % operation_id)
	_recalculate_rating()
	mark_dirty("city")
	return result

func visit_friend(friend_id: String) -> Dictionary:
	var result := friends.begin_visit(friend_id)
	if not bool(result.get("ok", false)): return result
	quests.record_metric("friend_visits", 1, "visit:%s:%d" % [friend_id, Time.get_unix_time_from_system()])
	achievements.add_progress("friend_visits_total", 1)
	if bool(result.get("reward_eligible", false)):
		wallet.grant({"coins": remote_config.get_balance("friend_visit_reward_coins", 20)}, "friend_visit")
	mark_dirty("social")
	return result

func save_now(reason: String = "manual") -> Dictionary:
	if not _is_initialized and reason != "initial": return {"ok": false, "reason": "not_initialized"}
	save_requested.emit(reason)
	var result := saves.save("primary", serialize_sections(), {"app_version": ProjectSettings.get_setting("application/config/version", "development")})
	if bool(result.get("ok", false)):
		dirty_sections.clear(); save_completed.emit(reason)
	return result

func mark_dirty(section: String) -> void:
	dirty_sections[section] = int(Time.get_unix_time_from_system())
	state_dirty.emit(section)

func serialize_sections() -> Dictionary:
	return {"wallet": wallet.serialize(), "progression": progression.serialize(), "construction": construction.serialize(), "production": production.serialize(), "quests": quests.serialize(), "achievements": achievements.serialize(), "daily_rewards": daily_rewards.serialize(), "city_rating": city_rating.serialize(), "season_pass": season_pass.serialize(), "health": step_reconciliation.serialize(), "friends": friends.serialize(), "snapshots": snapshots.serialize(), "safety": safety.serialize(), "sync_queue": sync_queue.serialize(), "remote_config": remote_config.serialize(), "telemetry": telemetry.serialize(), "accessibility": accessibility.serialize(), "city": city_state.duplicate(true), "settings": settings.duplicate(true)}

func restore_sections(sections: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	remote_config.restore(sections.get("remote_config", {})); accessibility.restore(sections.get("accessibility", {}))
	wallet.restore(sections.get("wallet", {})); progression.restore(sections.get("progression", {}))
	construction.initialize(wallet); construction.restore(sections.get("construction", {}))
	production.initialize(wallet); production.restore(sections.get("production", {}))
	quests.restore(sections.get("quests", {})); achievements.restore(sections.get("achievements", {})); daily_rewards.restore(sections.get("daily_rewards", {})); city_rating.restore(sections.get("city_rating", {})); season_pass.restore(sections.get("season_pass", {})); step_reconciliation.restore(sections.get("health", {})); friends.restore(sections.get("friends", {})); snapshots.restore(sections.get("snapshots", {})); safety.restore(sections.get("safety", {})); sync_queue.restore(sections.get("sync_queue", {})); telemetry.restore(sections.get("telemetry", {}))
	city_state = sections.get("city", {}).duplicate(true) if sections.get("city", {}) is Dictionary else {}
	settings = sections.get("settings", {}).duplicate(true) if sections.get("settings", {}) is Dictionary else {}
	if city_state.is_empty(): errors.append("missing_city")
	return {"ok": errors.is_empty(), "errors": errors}

func _wire_signals() -> void:
	wallet.balance_changed.connect(func(_resource: String, _old: int, _new: int, _reason: String) -> void: mark_dirty("wallet"))
	progression.level_changed.connect(func(_old_level: int, _new_level: int, _rewards: Dictionary) -> void: quests.set_player_level(progression.level); mark_dirty("progression"))
	construction.queue_changed.connect(func(_active: int, _waiting: int) -> void: mark_dirty("construction"))
	production.queue_changed.connect(func(_instance_id: String, _queued: int, _completed: int) -> void: mark_dirty("production"))
	quests.state_changed.connect(func() -> void: mark_dirty("quests"))
	achievements.state_changed.connect(func() -> void: mark_dirty("achievements"))

func _recalculate_rating() -> void:
	city_rating.calculate(city_state.get("buildings", []), {"player_level": progression.level, "happiness": wallet.get_balance("happiness"), "steps_week": step_reconciliation.get_summary(7).get("observed_steps", 0), "active_days_week": step_reconciliation.get_summary(7).get("active_days", 0)})
	achievements.set_absolute("city_rating_tenths", int(round(city_rating.current_rating * 10.0)))

func _occupied_cells() -> Dictionary:
	var occupied: Dictionary = {}
	for building: Dictionary in city_state.get("buildings", []):
		occupied["%d:%d" % [int(building.get("x", 0)), int(building.get("y", 0))]] = true
	return occupied

func _lifetime_steps() -> int:
	var total := 0
	for day: Dictionary in step_reconciliation.day_ledger.values(): total += int(day.get("observed_steps", 0))
	return total

func _starter_town_hall() -> Dictionary:
	return {"id": "starter-town-hall", "catalog_id": "city_hall", "x": 4, "y": 4, "rotation": 0, "level": 1, "placed_at": int(Time.get_unix_time_from_system())}
