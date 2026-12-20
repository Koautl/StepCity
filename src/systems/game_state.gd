class_name StepCityState
extends RefCounted

signal changed
signal saved

const SAVE_PATH := "user://stepcity_save.json"
const SAVE_VERSION := 5
const GRID_SIZE := Vector2i(16, 16)
const MAX_OFFLINE_INCOME_SECONDS := 8 * 60 * 60

var coins: int = 620
var strides: int = 85
var city_xp: int = 0
var buildings: Array[Dictionary] = []
var step_days: Dictionary = {}
var claimed_quests: Dictionary = {}
var lifetime_strides_earned: int = 0
var friend_visits: int = 0
var reactions_sent: int = 0
var onboarding_complete: bool = false
var reduced_motion: bool = false
var last_income_time: int = 0
var income_remainder_seconds: int = 0
var expansion := StepCityPlotExpansion.new()
var obstacles := StepCityParcelObstacles.new()
var parcel_mastery := StepCityParcelMastery.new()
var landmarks := StepCityLandmarks.new()
var expansion_market := StepCityExpansionMarket.new()
var rural_inventory := StepCityRuralInventory.new()
var farm_fields := StepCityFarmFields.new()
var rural_workshops := StepCityRuralWorkshops.new()
var rural_animals := StepCityRuralAnimals.new()
var deliveries := StepCityDeliveryBoard.new()
var rural_progression := StepCityRuralProgression.new()
var rural_weather := StepCityRuralWeather.new()
var country_fair := StepCityCountryFair.new()
var roadside_shop := StepCityRoadsideShop.new()
var farm_contracts := StepCityFarmContracts.new()
var farm_collection_book := StepCityFarmCollectionBook.new()
var farm_layout_bonuses := StepCityFarmLayoutBonuses.new()
var _id_counter: int = 0

func _init() -> void:
	last_income_time = int(Time.get_unix_time_from_system())
	obstacles.initialize(925771)
	parcel_mastery.initialize()
	landmarks.initialize()
	expansion_market.initialize(7319, 1)
	rural_inventory.initialize()
	farm_fields.initialize()
	rural_workshops.initialize()
	rural_animals.initialize()
	rural_progression.initialize()
	rural_weather.initialize()
	deliveries.initialize(1)
	country_fair.initialize()
	roadside_shop.initialize()
	farm_contracts.initialize(rural_progression.farm_level, "", 33791, rural_progression.lifetime_metrics)
	farm_collection_book.initialize(rural_inventory.quantities)
	farm_layout_bonuses.initialize()
	farm_layout_bonuses.analyze(buildings)
	buildings = [{
		"id": "starter_city_hall",
		"catalog_id": "city_hall",
		"x": 7,
		"y": 7,
		"rotation": 0,
		"level": 1
	}]

static func reward_for_steps(total_steps: int) -> int:
	var eligible := clampi(total_steps, 0, 20000)
	var reward := 0
	var first_band := mini(eligible, 5000)
	reward += first_band / 100
	if eligible > 5000:
		var second_band := mini(eligible - 5000, 5000)
		reward += second_band / 200
	if eligible > 10000:
		var third_band := mini(eligible - 10000, 10000)
		reward += third_band / 500
	return reward

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		save_game()
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return false
	var data: Dictionary = parsed
	var loaded_version := int(data.get("save_version", 1))
	coins = int(data.get("coins", coins))
	strides = int(data.get("strides", strides))
	city_xp = int(data.get("city_xp", city_xp))
	lifetime_strides_earned = int(data.get("lifetime_strides_earned", 0))
	friend_visits = int(data.get("friend_visits", 0))
	reactions_sent = int(data.get("reactions_sent", 0))
	onboarding_complete = bool(data.get("onboarding_complete", false))
	reduced_motion = bool(data.get("reduced_motion", false))
	last_income_time = int(data.get("last_income_time", last_income_time))
	income_remainder_seconds = int(data.get("income_remainder_seconds", 0))
	_id_counter = int(data.get("id_counter", 0))
	step_days = data.get("step_days", {})
	claimed_quests = data.get("claimed_quests", {})
	var loaded_buildings: Variant = data.get("buildings", [])
	if loaded_buildings is Array and not loaded_buildings.is_empty():
		buildings.assign(loaded_buildings)
	if loaded_version < 2:
		_migrate_v1_city_coordinates()
		expansion.initialize_default()
	else:
		var expansion_data: Variant = data.get("expansion", {})
		if expansion_data is Dictionary:
			expansion.restore(expansion_data)
		else:
			expansion.initialize_default()
		var obstacles_data: Variant = data.get("parcel_obstacles", {})
		obstacles.restore(obstacles_data if obstacles_data is Dictionary else {})
		var mastery_data: Variant = data.get("parcel_mastery", {})
		parcel_mastery.restore(mastery_data if mastery_data is Dictionary else {})
		var landmarks_data: Variant = data.get("landmarks", {})
		landmarks.restore(landmarks_data if landmarks_data is Dictionary else {})
		var market_data: Variant = data.get("expansion_market", {})
		expansion_market.restore(market_data if market_data is Dictionary else {}, get_level())
	if loaded_version >= 3:
		var rural_inventory_data: Variant = data.get("rural_inventory", {})
		rural_inventory.restore(rural_inventory_data if rural_inventory_data is Dictionary else {})
		var farm_fields_data: Variant = data.get("farm_fields", {})
		farm_fields.restore(farm_fields_data if farm_fields_data is Dictionary else {})
		var rural_workshops_data: Variant = data.get("rural_workshops", {})
		rural_workshops.restore(rural_workshops_data if rural_workshops_data is Dictionary else {})
		var rural_animals_data: Variant = data.get("rural_animals", {})
		rural_animals.restore(rural_animals_data if rural_animals_data is Dictionary else {})
		var rural_progression_data: Variant = data.get("rural_progression", {})
		rural_progression.restore(rural_progression_data if rural_progression_data is Dictionary else {})
		var rural_weather_data: Variant = data.get("rural_weather", {})
		rural_weather.restore(rural_weather_data if rural_weather_data is Dictionary else {})
		var deliveries_data: Variant = data.get("deliveries", {})
		deliveries.restore(deliveries_data if deliveries_data is Dictionary else {}, rural_progression.farm_level)
		var country_fair_data: Variant = data.get("country_fair", {})
		country_fair.restore(country_fair_data if country_fair_data is Dictionary else {})
		if loaded_version >= 4:
			var roadside_shop_data: Variant = data.get("roadside_shop", {})
			roadside_shop.restore(roadside_shop_data if roadside_shop_data is Dictionary else {})
			var farm_contracts_data: Variant = data.get("farm_contracts", {})
			farm_contracts.restore(farm_contracts_data if farm_contracts_data is Dictionary else {}, rural_progression.farm_level, rural_progression.lifetime_metrics)
		else:
			roadside_shop.initialize()
			farm_contracts.initialize(rural_progression.farm_level, "", 33791, rural_progression.lifetime_metrics)
		if loaded_version >= 5:
			var farm_collection_data: Variant = data.get("farm_collection_book", {})
			farm_collection_book.restore(farm_collection_data if farm_collection_data is Dictionary else {})
			var farm_layout_data: Variant = data.get("farm_layout_bonuses", {})
			farm_layout_bonuses.restore(farm_layout_data if farm_layout_data is Dictionary else {}, buildings)
		else:
			farm_collection_book.initialize(rural_inventory.quantities)
			farm_layout_bonuses.initialize()
			farm_layout_bonuses.analyze(buildings)
	else:
		_initialize_rural_defaults()
	_sync_rural_buildings()
	return true

func save_game() -> void:
	var data := {
		"save_version": SAVE_VERSION,
		"coins": coins,
		"strides": strides,
		"city_xp": city_xp,
		"buildings": buildings,
		"step_days": step_days,
		"claimed_quests": claimed_quests,
		"lifetime_strides_earned": lifetime_strides_earned,
		"friend_visits": friend_visits,
		"reactions_sent": reactions_sent,
		"onboarding_complete": onboarding_complete,
		"reduced_motion": reduced_motion,
		"last_income_time": last_income_time,
		"income_remainder_seconds": income_remainder_seconds,
		"expansion": expansion.serialize(),
		"parcel_obstacles": obstacles.serialize(),
		"parcel_mastery": parcel_mastery.serialize(),
		"landmarks": landmarks.serialize(),
		"expansion_market": expansion_market.serialize(),
		"rural_inventory": rural_inventory.serialize(),
		"farm_fields": farm_fields.serialize(),
		"rural_workshops": rural_workshops.serialize(),
		"rural_animals": rural_animals.serialize(),
		"deliveries": deliveries.serialize(),
		"rural_progression": rural_progression.serialize(),
		"rural_weather": rural_weather.serialize(),
		"country_fair": country_fair.serialize(),
		"roadside_shop": roadside_shop.serialize(),
		"farm_contracts": farm_contracts.serialize(),
		"farm_collection_book": farm_collection_book.serialize(),
		"farm_layout_bonuses": farm_layout_bonuses.serialize(),
		"id_counter": _id_counter
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Unable to write StepCity save data.")
		return
	file.store_string(JSON.stringify(data, "\t"))
	saved.emit()

func finish_onboarding() -> void:
	onboarding_complete = true
	_commit()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	_commit()

func get_level() -> int:
	return 1 + int(floor(sqrt(float(city_xp) / 80.0)))

func get_level_progress() -> float:
	var level := get_level()
	var previous_xp := (level - 1) * (level - 1) * 80
	var next_xp := level * level * 80
	return clampf(float(city_xp - previous_xp) / float(next_xp - previous_xp), 0.0, 1.0)

func get_income_per_minute() -> int:
	var total := 0
	for building: Dictionary in buildings:
		var item := BuildingCatalog.get_item(String(building.get("catalog_id", "")))
		var level := int(building.get("level", 1))
		total += int(item.get("income", 0)) * level
	return total

func collect_passive_income(now: int = -1) -> int:
	var current_time := now if now >= 0 else int(Time.get_unix_time_from_system())
	if current_time <= last_income_time:
		return 0
	var elapsed := mini(current_time - last_income_time, MAX_OFFLINE_INCOME_SECONDS)
	var available_seconds := elapsed + income_remainder_seconds
	var complete_minutes := available_seconds / 60
	income_remainder_seconds = available_seconds % 60
	last_income_time = current_time
	if complete_minutes <= 0:
		return 0
	var earned := complete_minutes * get_income_per_minute()
	coins += earned
	_commit()
	return earned

func credit_steps(day_key: String, reported_steps: int) -> int:
	var safe_total := clampi(reported_steps, 0, 20000)
	var existing: Dictionary = step_days.get(day_key, {})
	var previous_total := int(existing.get("credited_steps", 0))
	var accepted_total := maxi(previous_total, safe_total)
	var reward_before := reward_for_steps(previous_total)
	var reward_after := reward_for_steps(accepted_total)
	var new_credit := maxi(0, reward_after - reward_before)
	step_days[day_key] = {
		"reported_steps": maxi(reported_steps, int(existing.get("reported_steps", 0))),
		"credited_steps": accepted_total,
		"strides_credited": int(existing.get("strides_credited", 0)) + new_credit,
		"last_sync": int(Time.get_unix_time_from_system())
	}
	if new_credit > 0:
		strides += new_credit
		lifetime_strides_earned += new_credit
	var accepted_step_delta := maxi(0, accepted_total - previous_total)
	if accepted_step_delta > 0:
		expansion.record_weekly_steps(expansion.weekly_steps + accepted_step_delta)
	_commit()
	return new_credit

func can_place(catalog_id: String, position: Vector2i, rotation: int = 0, ignored_building_id: String = "") -> bool:
	return bool(validate_placement(catalog_id, position, rotation, ignored_building_id).get("ok", false))

func place_building(catalog_id: String, position: Vector2i, rotation: int = 0) -> Dictionary:
	var item := BuildingCatalog.get_item(catalog_id)
	if item.is_empty():
		return {"ok": false, "message": "That building is unavailable."}
	var placement := validate_placement(catalog_id, position, rotation)
	if not bool(placement.get("ok", false)):
		return placement
	var coin_cost := int(item.get("coins", 0))
	var stride_cost := int(item.get("strides", 0))
	if coins < coin_cost or strides < stride_cost:
		return {"ok": false, "message": "You need more Coins or Strides."}
	coins -= coin_cost
	strides -= stride_cost
	_id_counter += 1
	var building := {
		"id": "building_%d_%d" % [int(Time.get_unix_time_from_system()), _id_counter],
		"catalog_id": catalog_id,
		"x": position.x,
		"y": position.y,
		"rotation": rotation % 4,
		"level": 1
	}
	buildings.append(building)
	_register_rural_building(building)
	city_xp += int(item.get("xp", 0))
	expansion.record_town_action("building_placed")
	var placed_plot_id := expansion.get_plot_at_cell(position)
	parcel_mastery.record_event(placed_plot_id, "building_placed", 1, "building:%s" % building["id"])
	_commit()
	return {"ok": true, "building": building}

func validate_placement(catalog_id: String, position: Vector2i, rotation: int = 0, ignored_building_id: String = "") -> Dictionary:
	var item := BuildingCatalog.get_item(catalog_id)
	if item.is_empty():
		return {"ok": false, "reason": "unknown_building", "message": "That building is unavailable."}
	var footprint := BuildingCatalog.get_size(catalog_id, rotation)
	if position.x < 0 or position.y < 0 or position.x + footprint.x > GRID_SIZE.x or position.y + footprint.y > GRID_SIZE.y:
		return {"ok": false, "reason": "out_of_bounds", "message": "That is beyond the mapped valley."}
	for x_offset in footprint.x:
		for y_offset in footprint.y:
			var cell := position + Vector2i(x_offset, y_offset)
			if not expansion.is_cell_unlocked(cell):
				var plot_id := expansion.get_plot_at_cell(cell)
				var plot := StepCityPlotCatalog.get_plot(plot_id)
				return {
					"ok": false,
					"reason": "plot_locked",
					"plot_id": plot_id,
					"message": "%s is still locked. Open the Map to expand." % String(plot.get("name", "That parcel"))
				}
			var obstacle_id := obstacles.obstacle_at_cell(cell)
			if not obstacle_id.is_empty():
				var obstacle := obstacles.get_obstacle_view(obstacle_id)
				return {
					"ok": false,
					"reason": "obstacle_blocked",
					"obstacle_id": obstacle_id,
					"message": "Clear %s before building here." % String(obstacle.get("name", "this obstacle"))
				}
	for building: Dictionary in buildings:
		if String(building.get("id", "")) == ignored_building_id:
			continue
		var other_position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
		var other_size := BuildingCatalog.get_size(
			String(building.get("catalog_id", "")), int(building.get("rotation", 0))
		)
		if Rect2i(position, footprint).intersects(Rect2i(other_position, other_size)):
			return {"ok": false, "reason": "occupied", "message": "Another building already uses that space."}
	return {"ok": true, "position": position, "footprint": footprint}

func get_building(building_id: String) -> Dictionary:
	for building: Dictionary in buildings:
		if String(building.get("id", "")) == building_id:
			return building
	return {}

func move_building(building_id: String, position: Vector2i) -> Dictionary:
	var building := get_building(building_id)
	if building.is_empty():
		return {"ok": false, "message": "Building not found."}
	var catalog_id := String(building.get("catalog_id", ""))
	var rotation := int(building.get("rotation", 0))
	if not can_place(catalog_id, position, rotation, building_id):
		return {"ok": false, "message": "That space is already occupied."}
	building["x"] = position.x
	building["y"] = position.y
	_update_rural_building(building)
	_commit()
	return {"ok": true}

func rotate_building(building_id: String) -> Dictionary:
	var building := get_building(building_id)
	if building.is_empty():
		return {"ok": false, "message": "Building not found."}
	var next_rotation := (int(building.get("rotation", 0)) + 1) % 4
	var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
	if not can_place(String(building.get("catalog_id", "")), position, next_rotation, building_id):
		return {"ok": false, "message": "There is not enough room to rotate here."}
	building["rotation"] = next_rotation
	_commit()
	return {"ok": true}

func upgrade_building(building_id: String) -> Dictionary:
	var building := get_building(building_id)
	if building.is_empty():
		return {"ok": false, "message": "Building not found."}
	var current_level := int(building.get("level", 1))
	if current_level >= 3:
		return {"ok": false, "message": "This building is fully upgraded in the prototype."}
	var item := BuildingCatalog.get_item(String(building.get("catalog_id", "")))
	var coin_cost := maxi(40, int(item.get("coins", 0)) / 2) * current_level
	var stride_cost := maxi(4, int(item.get("strides", 0)) / 2) * current_level
	if coins < coin_cost or strides < stride_cost:
		return {"ok": false, "message": "Upgrade needs %d Coins and %d Strides." % [coin_cost, stride_cost]}
	coins -= coin_cost
	strides -= stride_cost
	building["level"] = current_level + 1
	_update_rural_building(building)
	city_xp += 20 * current_level
	expansion.record_town_action("building_upgraded")
	var upgrade_position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
	var upgrade_plot_id := expansion.get_plot_at_cell(upgrade_position)
	parcel_mastery.record_event(upgrade_plot_id, "building_upgraded", 1, "upgrade:%s:%d" % [building_id, current_level + 1])
	_commit()
	return {"ok": true, "level": current_level + 1}

func get_upgrade_cost(building_id: String) -> Vector2i:
	var building := get_building(building_id)
	if building.is_empty():
		return Vector2i.ZERO
	var current_level := int(building.get("level", 1))
	var item := BuildingCatalog.get_item(String(building.get("catalog_id", "")))
	return Vector2i(
		maxi(40, int(item.get("coins", 0)) / 2) * current_level,
		maxi(4, int(item.get("strides", 0)) / 2) * current_level
	)

func get_quest_progress(quest_id: String) -> int:
	match quest_id:
		"first_home":
			return _count_category("Homes")
		"green_city":
			return _count_category("Nature")
		"first_delivery":
			return 1 if lifetime_strides_earned > 0 else 0
		"growing_up":
			for building: Dictionary in buildings:
				if int(building.get("level", 1)) > 1:
					return 1
			return 0
		"good_neighbor":
			return friend_visits
	return 0

func can_claim_quest(quest_id: String) -> bool:
	if bool(claimed_quests.get(quest_id, false)):
		return false
	var quest: Dictionary = BuildingCatalog.QUESTS.get(quest_id, {})
	return get_quest_progress(quest_id) >= int(quest.get("target", 1))

func claim_quest(quest_id: String) -> Dictionary:
	if not can_claim_quest(quest_id):
		return {"ok": false, "message": "This quest is not ready yet."}
	var quest: Dictionary = BuildingCatalog.QUESTS.get(quest_id, {})
	var reward_coins := int(quest.get("reward_coins", 0))
	var reward_strides := int(quest.get("reward_strides", 0))
	coins += reward_coins
	strides += reward_strides
	claimed_quests[quest_id] = true
	var expansion_reward := expansion.record_town_action("quest_claimed")
	_commit()
	return {"ok": true, "coins": reward_coins, "strides": reward_strides, "expansion_reward": expansion_reward.get("reward", {})}

func record_friend_visit() -> void:
	friend_visits += 1
	expansion.record_town_action("friend_visited")
	_commit()

func record_reaction() -> void:
	reactions_sent += 1
	expansion.record_town_action("reaction_sent")
	_commit()

func get_expansion_context() -> Dictionary:
	return {
		"coins": coins,
		"strides": strides,
		"level": get_level(),
		"weekly_steps": expansion.weekly_steps,
		"friend_visits": friend_visits,
		"reactions_sent": reactions_sent,
		"city_xp": city_xp,
		"building_count": buildings.size()
	}

func get_available_expansion_plots() -> Array[String]:
	return expansion.available_plot_ids(get_expansion_context())

func begin_plot_route(plot_id: String, route_id: String, now: int = -1) -> Dictionary:
	var result := expansion.begin_route(plot_id, route_id, get_expansion_context(), now)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_cost(result.get("primary_cost", {}))
	_apply_expansion_reward(result)
	_seed_newly_unlocked_plot(result)
	_commit()
	return result

func claim_plot_survey(plot_id: String, now: int = -1) -> Dictionary:
	var result := expansion.claim_survey(plot_id, now)
	if not bool(result.get("ok", false)):
		return result
	_apply_expansion_reward(result)
	_seed_newly_unlocked_plot(result)
	_commit()
	return result

func rush_plot_survey(plot_id: String, now: int = -1) -> Dictionary:
	var result := expansion.rush_survey(plot_id, strides, now)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_cost(result.get("primary_cost", {}))
	_apply_expansion_reward(result)
	_seed_newly_unlocked_plot(result)
	_commit()
	return result

func start_restoration_job(plot_id: String, now: int = -1) -> Dictionary:
	var result := expansion.start_restoration_stage(plot_id, get_expansion_context(), now)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_cost(result.get("primary_cost", {}))
	_commit()
	return result

func claim_restoration_job(plot_id: String, now: int = -1) -> Dictionary:
	var result := expansion.claim_restoration_stage(plot_id, now)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_reward(result.get("primary_reward", {}))
	_commit()
	return result

func rush_restoration_job(plot_id: String, now: int = -1) -> Dictionary:
	var result := expansion.rush_restoration_stage(plot_id, strides, now)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_cost(result.get("primary_cost", {}))
	_apply_primary_reward(result.get("primary_reward", {}))
	_commit()
	return result

func claim_restored_plot(plot_id: String, now: int = -1) -> Dictionary:
	var result := expansion.claim_restored_plot(plot_id, now)
	if not bool(result.get("ok", false)):
		return result
	_apply_expansion_reward(result)
	_seed_newly_unlocked_plot(result)
	_commit()
	return result

func combine_permit_fragments(quantity: int = 1) -> Dictionary:
	var result := expansion.combine_permit_fragments(quantity)
	if bool(result.get("ok", false)):
		_commit()
	return result

func collect_ready_expansion_timers(now: int = -1) -> Array[Dictionary]:
	var events := expansion.poll_timers(now)
	obstacles.poll(now)
	landmarks.poll(now)
	collect_ready_rural_timers(now)
	return events

func begin_obstacle_clear(obstacle_id: String, now: int = -1) -> Dictionary:
	var result := obstacles.begin_clear(obstacle_id, expansion, get_expansion_context(), now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func claim_obstacle_clear(obstacle_id: String, now: int = -1) -> Dictionary:
	var result := obstacles.claim_clear(obstacle_id, expansion, now)
	if bool(result.get("ok", false)):
		_apply_primary_reward(result.get("primary_reward", {}))
		parcel_mastery.add_points(String(result.get("plot_id", "")), int(result.get("mastery_points", 0)), "obstacle_cleared", "clear:%s" % obstacle_id)
		_commit()
	return result

func rush_obstacle_clear(obstacle_id: String, now: int = -1) -> Dictionary:
	var result := obstacles.rush_clear(obstacle_id, strides, expansion, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_apply_primary_reward(result.get("primary_reward", {}))
		parcel_mastery.add_points(String(result.get("plot_id", "")), int(result.get("mastery_points", 0)), "obstacle_cleared", "clear:%s" % obstacle_id)
		_commit()
	return result

func purchase_expansion_market_offer(offer_id: String) -> Dictionary:
	var result := expansion_market.purchase(offer_id, get_expansion_context(), expansion)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_apply_primary_reward(result.get("primary_reward", {}))
		_commit()
	return result

func refresh_expansion_market() -> Dictionary:
	var result := expansion_market.refresh(get_level(), get_expansion_context())
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func start_landmark_repair(plot_id: String, now: int = -1) -> Dictionary:
	var result := landmarks.start(plot_id, expansion.unlocked_plots, get_expansion_context(), expansion, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func claim_landmark_repair(plot_id: String, now: int = -1) -> Dictionary:
	var result := landmarks.claim(plot_id, expansion, now)
	if bool(result.get("ok", false)):
		_apply_primary_reward(result.get("primary_reward", {}))
		parcel_mastery.record_event(plot_id, "landmark_repaired", 1, "landmark:%s" % plot_id)
		_commit()
	return result

func get_rural_level() -> int:
	return maxi(1, rural_progression.farm_level)

func get_rural_summary(now: int = -1) -> Dictionary:
	collect_ready_rural_timers(now)
	return {
		"inventory": rural_inventory.get_summary(),
		"fields": farm_fields.get_summary(now),
		"workshops": rural_workshops.get_summary(now),
		"animals": rural_animals.get_summary(now),
		"deliveries": deliveries.get_summary(rural_inventory, now),
		"progression": rural_progression.get_summary(),
		"weather": rural_weather.get_summary("", now),
		"fair": country_fair.get_fair_view(now),
		"shop": roadside_shop.get_summary(now),
		"contracts": farm_contracts.get_summary(rural_progression.lifetime_metrics),
		"collection_book": farm_collection_book.get_summary(),
		"layout": farm_layout_bonuses.get_summary()
	}

func collect_ready_rural_timers(now: int = -1) -> Dictionary:
	var fields_ready := farm_fields.poll(now)
	var jobs_ready := rural_workshops.poll(now)
	var animals_ready := rural_animals.poll(now)
	var expired_boosts := rural_weather.poll(now)
	var fair_state := country_fair.poll(now)
	var shop_sales := roadside_shop.poll(now)
	var contract_stages := farm_contracts.sync_metrics(rural_progression.lifetime_metrics)
	return {
		"fields": fields_ready,
		"workshops": jobs_ready,
		"animals": animals_ready,
		"expired_boosts": expired_boosts,
		"fair": fair_state,
		"shop_sales": shop_sales,
		"contract_stages": contract_stages
	}

func plant_crop(field_id: String, crop_id: String, now: int = -1) -> Dictionary:
	var modifiers := rural_weather.combined_modifiers("", now)
	var perks := rural_progression.get_perks()
	var layout := farm_layout_bonuses.get_modifiers()
	var environment_multiplier := float(modifiers.get("crop_time", 1.0)) * float(perks.get("crop_time_multiplier", 1.0)) * float(layout.get("crop_time", 1.0))
	var result := farm_fields.plant(field_id, crop_id, get_rural_level(), coins, now, environment_multiplier)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_cost(result.get("primary_cost", {}))
	rural_progression.record_metric("planted", 1, "field:%s" % field_id)
	if bool(modifiers.get("auto_water", false)):
		farm_fields.water(field_id, now)
	_commit()
	return result

func plant_all_fields(crop_id: String, now: int = -1) -> Dictionary:
	var modifiers := rural_weather.combined_modifiers("", now)
	var perks := rural_progression.get_perks()
	var layout := farm_layout_bonuses.get_modifiers()
	var environment_multiplier := float(modifiers.get("crop_time", 1.0)) * float(perks.get("crop_time_multiplier", 1.0)) * float(layout.get("crop_time", 1.0))
	var result := farm_fields.plant_all(crop_id, get_rural_level(), coins, now, environment_multiplier)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_cost(result.get("primary_cost", {}))
	var count := int(result.get("count", 0))
	rural_progression.record_metric("planted", count, "plant_all:%s" % crop_id)
	if bool(modifiers.get("auto_water", false)):
		for field: Dictionary in result.get("planted", []):
			farm_fields.water(String(field.get("field_id", "")), now)
	_commit()
	return result

func water_crop(field_id: String, now: int = -1) -> Dictionary:
	var result := farm_fields.water(field_id, now)
	if bool(result.get("ok", false)):
		rural_progression.record_metric("watered", 1, "field:%s" % field_id)
		rural_progression.add_xp(1, "crop_watered", field_id)
		_commit()
	return result

func fertilize_crop(field_id: String, now: int = -1) -> Dictionary:
	var result := farm_fields.fertilize(field_id, strides, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		rural_progression.record_metric("fertilized", 1, "field:%s" % field_id)
		_commit()
	return result

func rush_crop(field_id: String, now: int = -1) -> Dictionary:
	var result := farm_fields.rush(field_id, strides, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func harvest_crop(field_id: String, now: int = -1) -> Dictionary:
	var yield_multiplier := float(rural_weather.combined_modifiers("", now).get("crop_yield", 1.0)) * float(farm_layout_bonuses.get_modifiers().get("crop_yield", 1.0))
	var result := farm_fields.harvest(field_id, rural_inventory, now, yield_multiplier)
	if not bool(result.get("ok", false)):
		return result
	var farm_xp := int(result.get("farm_xp", 0))
	rural_progression.add_xp(farm_xp, "crop_harvest", field_id)
	rural_progression.record_metric("harvests", 1, "field:%s" % field_id)
	rural_progression.record_metric("crops_collected", int(result.get("quantity", 0)), "field:%s" % field_id)
	farm_collection_book.record_good(String(result.get("crop_id", "")), int(result.get("quantity", 0)), "crop_harvest")
	city_xp += maxi(0, farm_xp / 4)
	var building := get_building(field_id)
	if not building.is_empty():
		var plot_id := expansion.get_plot_at_cell(Vector2i(int(building.get("x", 0)), int(building.get("y", 0))))
		parcel_mastery.record_event(plot_id, "crop_harvested", 1, "harvest:%s:%d" % [field_id, farm_fields.lifetime_harvests])
	_commit()
	return result

func harvest_all_crops(now: int = -1) -> Dictionary:
	var yield_multiplier := float(rural_weather.combined_modifiers("", now).get("crop_yield", 1.0)) * float(farm_layout_bonuses.get_modifiers().get("crop_yield", 1.0))
	var result := farm_fields.harvest_all(rural_inventory, now, yield_multiplier)
	if not bool(result.get("ok", false)) and Array(result.get("harvested", [])).is_empty():
		return result
	var count := Array(result.get("harvested", [])).size()
	var farm_xp := int(result.get("farm_xp", 0))
	if count > 0:
		rural_progression.add_xp(farm_xp, "harvest_all")
		rural_progression.record_metric("harvests", count, "harvest_all")
		rural_progression.record_metric("crops_collected", _sum_resources(result.get("goods", {})), "harvest_all")
		farm_collection_book.record_items(result.get("goods", {}), "crop_harvest")
		city_xp += maxi(0, farm_xp / 4)
		_commit()
	return result

func cancel_crop(field_id: String, now: int = -1) -> Dictionary:
	var result := farm_fields.cancel_crop(field_id, now)
	if bool(result.get("ok", false)):
		_apply_primary_reward(result.get("primary_reward", {}))
		_commit()
	return result

func upgrade_crop_field(field_id: String) -> Dictionary:
	var result := farm_fields.upgrade(field_id, coins, strides)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		rural_progression.record_metric("field_upgrades", 1, "field:%s" % field_id)
		_commit()
	return result

func queue_rural_recipe(machine_id: String, recipe_id: String, quantity: int = 1, now: int = -1) -> Dictionary:
	var weather_speed := float(rural_weather.combined_modifiers("", now).get("workshop_time", 1.0))
	var perk_speed := float(rural_progression.get_perks().get("workshop_time_multiplier", 1.0))
	var layout_speed := float(farm_layout_bonuses.get_modifiers().get("workshop_time", 1.0))
	var result := rural_workshops.queue_multiple(machine_id, recipe_id, quantity, get_rural_level(), rural_inventory, now, weather_speed * perk_speed * layout_speed)
	if bool(result.get("ok", false)):
		rural_progression.record_metric("recipes_queued", int(result.get("count", 0)), "machine:%s" % machine_id)
		_commit()
	return result

func collect_rural_job(job_id: String, now: int = -1) -> Dictionary:
	var result := rural_workshops.collect(job_id, rural_inventory, now)
	if not bool(result.get("ok", false)):
		return result
	var farm_xp := int(result.get("farm_xp", 0))
	rural_progression.add_xp(farm_xp, "production_collection", job_id)
	rural_progression.record_metric("crafted", 1, "job:%s" % job_id)
	farm_collection_book.record_items(result.get("outputs", {}), "workshop")
	city_xp += maxi(0, farm_xp / 3)
	_commit()
	return result

func collect_all_rural_jobs(machine_id: String, now: int = -1) -> Dictionary:
	var result := rural_workshops.collect_all(machine_id, rural_inventory, now)
	var count := Array(result.get("collected", [])).size()
	if count > 0:
		var farm_xp := int(result.get("farm_xp", 0))
		rural_progression.add_xp(farm_xp, "production_collect_all", machine_id)
		rural_progression.record_metric("crafted", count, "machine:%s" % machine_id)
		farm_collection_book.record_items(result.get("outputs", {}), "workshop")
		city_xp += maxi(0, farm_xp / 3)
		_commit()
	return result

func rush_rural_job(job_id: String, now: int = -1) -> Dictionary:
	var result := rural_workshops.rush(job_id, strides, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func cancel_rural_job(job_id: String) -> Dictionary:
	var result := rural_workshops.cancel(job_id, rural_inventory)
	if bool(result.get("ok", false)):
		_commit()
	return result

func purchase_rural_animal(habitat_id: String, quantity: int = 1) -> Dictionary:
	var result := rural_animals.purchase(habitat_id, quantity, get_rural_level(), coins)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		rural_progression.record_metric("animals_purchased", int(result.get("quantity", 1)), "habitat:%s" % habitat_id)
		_commit()
	return result

func feed_rural_animals(habitat_id: String, now: int = -1) -> Dictionary:
	var weather_speed := float(rural_weather.combined_modifiers("", now).get("animal_time", 1.0))
	var perk_speed := float(rural_progression.get_perks().get("animal_time_multiplier", 1.0))
	var layout_speed := float(farm_layout_bonuses.get_modifiers().get("animal_time", 1.0))
	var result := rural_animals.feed(habitat_id, rural_inventory, now, weather_speed * perk_speed * layout_speed)
	if bool(result.get("ok", false)):
		rural_progression.record_metric("animals_fed", 1, "habitat:%s" % habitat_id)
		_commit()
	return result

func collect_rural_animals(habitat_id: String, now: int = -1) -> Dictionary:
	var result := rural_animals.collect(habitat_id, rural_inventory, now)
	if not bool(result.get("ok", false)):
		return result
	var farm_xp := int(result.get("farm_xp", 0))
	rural_progression.add_xp(farm_xp, "animal_collection", habitat_id)
	rural_progression.record_metric("animal_collections", 1, "habitat:%s" % habitat_id)
	rural_progression.record_metric("animal_goods", _sum_resources(result.get("products", {})), "habitat:%s" % habitat_id)
	farm_collection_book.record_items(result.get("products", {}), "animal_collection")
	city_xp += maxi(0, farm_xp / 3)
	_commit()
	return result

func pet_rural_animals(habitat_id: String) -> Dictionary:
	var result := rural_animals.pet(habitat_id)
	if bool(result.get("ok", false)):
		rural_progression.add_xp(int(result.get("farm_xp", 0)), "animal_petted", habitat_id)
		rural_progression.record_metric("animals_petted", 1, "habitat:%s" % habitat_id)
		_commit()
	return result

func rush_rural_animals(habitat_id: String, now: int = -1) -> Dictionary:
	var result := rural_animals.rush(habitat_id, strides, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func complete_delivery(order_id: String, now: int = -1) -> Dictionary:
	var weather_multiplier := float(rural_weather.combined_modifiers("", now).get("delivery_coins", 1.0)) * float(farm_layout_bonuses.get_modifiers().get("delivery_coins", 1.0))
	var farm_multiplier := float(rural_progression.get_perks().get("delivery_coin_multiplier", 1.0))
	var result := deliveries.complete(order_id, rural_inventory, get_rural_level(), expansion.weekly_steps, "", now, weather_multiplier * farm_multiplier)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_reward(result.get("primary_reward", {}))
	var reward: Dictionary = result.get("reward", {})
	var farm_xp := int(reward.get("farm_xp", 0))
	rural_progression.add_xp(farm_xp, "delivery_completed", order_id)
	rural_progression.record_metric("deliveries", 1, "delivery:%s" % order_id)
	if expansion.weekly_steps >= 7000:
		rural_progression.record_metric("movement_deliveries", 1, "delivery:%s" % order_id)
	expansion.record_town_action("delivery_completed")
	_commit()
	return result

func replace_delivery(order_id: String, now: int = -1) -> Dictionary:
	var result := deliveries.replace(order_id, get_rural_level(), coins, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func toggle_delivery_pin(order_id: String) -> Dictionary:
	var result := deliveries.toggle_pin(order_id)
	if bool(result.get("ok", false)):
		_commit()
	return result

func request_delivery_help(order_id: String) -> Dictionary:
	var result := deliveries.request_help(order_id)
	if bool(result.get("ok", false)):
		_commit()
	return result

func claim_delivery_daily_bonus() -> Dictionary:
	var result := deliveries.claim_daily_bonus()
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_reward(result.get("primary_reward", {}))
	expansion.grant_materials(result.get("material_reward", {}), "delivery_daily_bonus")
	_commit()
	return result

func sell_rural_goods(items: Dictionary) -> Dictionary:
	var result := rural_inventory.sell(items)
	if not bool(result.get("ok", false)):
		return result
	coins += int(result.get("coins", 0))
	rural_progression.record_metric("goods_sold", int(result.get("quantity", 0)), "barn_sale")
	_commit()
	return result

func upgrade_rural_barn() -> Dictionary:
	var evaluation := rural_inventory.evaluate_upgrade(get_expansion_context(), expansion.inventory)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	var material_cost: Dictionary = evaluation.get("material_cost", {})
	if not material_cost.is_empty():
		var consume := expansion.consume_materials(material_cost, "barn_upgrade")
		if not bool(consume.get("ok", false)):
			return consume
	_apply_primary_cost(evaluation.get("primary_cost", {}))
	var result := rural_inventory.apply_upgrade()
	if not bool(result.get("ok", false)):
		return result
	result["cost"] = evaluation.get("cost", {})
	rural_progression.set_metric("barn_level", rural_inventory.barn_level)
	_commit()
	return result

func activate_rural_weather_boost(boost_id: String, now: int = -1) -> Dictionary:
	var result := rural_weather.activate_boost(boost_id, strides, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func reroll_rural_forecast() -> Dictionary:
	var result := rural_weather.reroll_tomorrow(strides)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func submit_country_fair(good_id: String, quantity: int, now: int = -1) -> Dictionary:
	var point_multiplier := float(rural_progression.get_perks().get("fair_point_multiplier", 1.0))
	var result := country_fair.submit(good_id, quantity, rural_inventory, now, point_multiplier)
	if not bool(result.get("ok", false)):
		return result
	rural_progression.add_xp(int(result.get("farm_xp", 0)), "country_fair", good_id)
	rural_progression.record_metric("fair_submissions", 1, "fair:%s" % good_id)
	_commit()
	return result

func claim_country_fair_milestone(number: int) -> Dictionary:
	var result := country_fair.claim_milestone(number)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_reward(result.get("primary_reward", {}))
	expansion.grant_materials(result.get("material_reward", {}), "country_fair_milestone")
	rural_progression.add_xp(int(result.get("farm_xp", 0)), "country_fair_milestone", str(number))
	_commit()
	return result

func claim_rural_chore(chore_id: String) -> Dictionary:
	var result := rural_progression.claim_chore(chore_id)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_reward(result.get("primary_reward", {}))
	rural_progression.add_xp(int(result.get("farm_xp", 0)), "chore_reward", chore_id)
	_commit()
	return result

func claim_rural_ribbon(ribbon_id: String, tier: int) -> Dictionary:
	var result := rural_progression.claim_ribbon(ribbon_id, tier)
	if bool(result.get("ok", false)):
		_apply_primary_reward(result.get("primary_reward", {}))
		_commit()
	return result

func list_roadside_good(slot: int, good_id: String, quantity: int = 3, unit_price: int = -1, now: int = -1) -> Dictionary:
	var price := roadside_shop.suggested_unit_price(good_id) if unit_price < 0 else unit_price
	var result := roadside_shop.create_listing(slot, good_id, quantity, price, rural_inventory, now)
	if bool(result.get("ok", false)):
		rural_progression.record_metric("market_listings", 1, "roadside:%s" % good_id)
		_commit()
	return result

func cancel_roadside_listing(listing_id: String, now: int = -1) -> Dictionary:
	var result := roadside_shop.cancel_listing(listing_id, rural_inventory, now)
	if bool(result.get("ok", false)):
		_commit()
	return result

func recover_roadside_listing(listing_id: String, now: int = -1) -> Dictionary:
	var result := roadside_shop.recover_expired(listing_id, rural_inventory, now)
	if bool(result.get("ok", false)):
		_commit()
	return result

func advertise_roadside_listing(listing_id: String, now: int = -1) -> Dictionary:
	var result := roadside_shop.advertise_listing(listing_id, strides, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func collect_roadside_listing(listing_id: String, now: int = -1) -> Dictionary:
	var result := roadside_shop.collect_listing(listing_id, now)
	if bool(result.get("ok", false)):
		_apply_primary_reward(result.get("primary_reward", {}))
		rural_progression.record_metric("market_sales", 1, "roadside:%s" % listing_id)
		rural_progression.record_metric("goods_sold", int(Dictionary(result.get("listing", {})).get("quantity", 1)), "roadside:%s" % listing_id)
		_commit()
	return result

func collect_all_roadside_sales(now: int = -1) -> Dictionary:
	var result := roadside_shop.collect_all(now)
	var count := int(result.get("count", 0))
	if count > 0:
		_apply_primary_reward(result.get("primary_reward", {}))
		rural_progression.record_metric("market_sales", count, "roadside_collect_all")
		_commit()
	return result

func upgrade_roadside_shop() -> Dictionary:
	var evaluation := roadside_shop.evaluate_upgrade(coins, strides)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	_apply_primary_cost(evaluation.get("primary_cost", {}))
	var result := roadside_shop.apply_upgrade()
	if bool(result.get("ok", false)):
		_commit()
	return result

func accept_farm_contract(contract_id: String, now: int = -1) -> Dictionary:
	var result := farm_contracts.accept(contract_id, rural_progression.lifetime_metrics, now)
	if bool(result.get("ok", false)):
		_commit()
	return result

func claim_farm_contract_stage(contract_id: String, now: int = -1) -> Dictionary:
	var result := farm_contracts.claim_stage(contract_id, rural_progression.lifetime_metrics, now)
	if not bool(result.get("ok", false)):
		return result
	_apply_primary_reward(result.get("primary_reward", {}))
	expansion.grant_materials(result.get("material_reward", {}), "farm_contract")
	var farm_xp := int(result.get("farm_xp", 0))
	if farm_xp > 0:
		rural_progression.add_xp(farm_xp, "farm_contract", contract_id)
		city_xp += maxi(0, farm_xp / 4)
	if bool(result.get("finished", false)):
		rural_progression.record_metric("contracts_completed", 1, "contract:%s" % contract_id)
	_commit()
	return result

func replace_farm_contract(contract_id: String, now: int = -1) -> Dictionary:
	var result := farm_contracts.replace(contract_id, get_rural_level(), coins, rural_progression.lifetime_metrics, now)
	if bool(result.get("ok", false)):
		_apply_primary_cost(result.get("primary_cost", {}))
		_commit()
	return result

func claim_farm_collection(collection_id: String) -> Dictionary:
	var result := farm_collection_book.claim_collection(collection_id)
	if bool(result.get("ok", false)):
		_apply_collection_reward(result, "farm_collection")
	return result

func claim_good_mastery(good_id: String, tier: int) -> Dictionary:
	var result := farm_collection_book.claim_mastery(good_id, tier)
	if bool(result.get("ok", false)):
		_apply_collection_reward(result, "good_mastery")
	return result

func claim_farm_layout_milestone(number: int) -> Dictionary:
	var result := farm_layout_bonuses.claim_milestone(number)
	if bool(result.get("ok", false)):
		_apply_collection_reward(result, "farm_layout")
	return result

func _apply_collection_reward(result: Dictionary, source: String) -> void:
	_apply_primary_reward(result.get("primary_reward", {}))
	expansion.grant_materials(result.get("material_reward", {}), source)
	var farm_xp := int(result.get("farm_xp", 0))
	if farm_xp > 0:
		rural_progression.add_xp(farm_xp, source)
		city_xp += maxi(0, farm_xp / 4)
	_commit()

func _apply_primary_cost(cost: Dictionary) -> void:
	coins = maxi(0, coins - maxi(0, int(cost.get("coins", 0))))
	strides = maxi(0, strides - maxi(0, int(cost.get("strides", 0))))

func _apply_primary_reward(reward: Dictionary) -> void:
	coins += maxi(0, int(reward.get("coins", 0)))
	strides += maxi(0, int(reward.get("strides", 0)))
	city_xp += maxi(0, int(reward.get("city_xp", 0)))

func _apply_expansion_reward(result: Dictionary) -> void:
	_apply_primary_reward(result.get("primary_reward", {}))
	var reward: Dictionary = result.get("reward", {})
	city_xp += maxi(0, int(reward.get("city_xp", 0)))

func _seed_newly_unlocked_plot(result: Dictionary) -> void:
	if String(result.get("action", "")) != "plot_unlocked":
		return
	var plot_id := String(result.get("plot_id", ""))
	parcel_mastery.ensure_plot(plot_id)
	obstacles.seed_plot(plot_id, _building_cell_keys(), parcel_mastery.get_tier(plot_id))

func _building_cell_keys() -> Dictionary:
	var result: Dictionary = {}
	for building: Dictionary in buildings:
		var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
		var footprint := BuildingCatalog.get_size(String(building.get("catalog_id", "")), int(building.get("rotation", 0)))
		for x_offset in footprint.x:
			for y_offset in footprint.y:
				var cell := position + Vector2i(x_offset, y_offset)
				result["%d:%d" % [cell.x, cell.y]] = true
	return result

func _initialize_rural_defaults() -> void:
	rural_inventory.initialize()
	farm_fields.initialize()
	rural_workshops.initialize()
	rural_animals.initialize()
	rural_progression.initialize()
	rural_weather.initialize()
	deliveries.initialize(rural_progression.farm_level)
	country_fair.initialize()
	roadside_shop.initialize()
	farm_contracts.initialize(rural_progression.farm_level, "", 33791, rural_progression.lifetime_metrics)
	farm_collection_book.initialize(rural_inventory.quantities)
	farm_layout_bonuses.initialize()
	farm_layout_bonuses.analyze(buildings)

func _sync_rural_buildings() -> void:
	for building: Dictionary in buildings:
		_register_rural_building(building)

func _register_rural_building(building: Dictionary) -> void:
	var building_id := String(building.get("id", ""))
	var catalog_id := String(building.get("catalog_id", ""))
	var rural_definition := StepCityRuralCatalog.get_farm_building(catalog_id)
	if rural_definition.is_empty() or building_id.is_empty():
		return
	var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
	var level := int(building.get("level", 1))
	match String(rural_definition.get("kind", "")):
		"field":
			farm_fields.register_field(building_id, position, expansion.get_plot_at_cell(position))
		"machine":
			rural_workshops.register_machine(building_id, catalog_id, level, position)
		"habitat":
			rural_animals.register_habitat(building_id, catalog_id, level, position)

func _update_rural_building(building: Dictionary) -> void:
	var building_id := String(building.get("id", ""))
	var catalog_id := String(building.get("catalog_id", ""))
	var rural_definition := StepCityRuralCatalog.get_farm_building(catalog_id)
	if rural_definition.is_empty() or building_id.is_empty():
		return
	var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
	var level := int(building.get("level", 1))
	match String(rural_definition.get("kind", "")):
		"field":
			farm_fields.update_field_location(building_id, position, expansion.get_plot_at_cell(position))
		"machine":
			rural_workshops.update_machine(building_id, level, position)
		"habitat":
			rural_animals.update_habitat(building_id, level, position)

func _sum_resources(resources: Dictionary) -> int:
	var total := 0
	for resource_id: String in resources:
		total += maxi(0, int(resources[resource_id]))
	return total

func _migrate_v1_city_coordinates() -> void:
	for building: Dictionary in buildings:
		building["x"] = int(building.get("x", 0)) + 4
		building["y"] = int(building.get("y", 0)) + 4

func _count_category(category: String) -> int:
	var count := 0
	for building: Dictionary in buildings:
		var item := BuildingCatalog.get_item(String(building.get("catalog_id", "")))
		if String(item.get("category", "")) == category:
			count += 1
	return count

func _commit() -> void:
	farm_contracts.sync_metrics(rural_progression.lifetime_metrics)
	farm_layout_bonuses.analyze(buildings)
	save_game()
	changed.emit()
