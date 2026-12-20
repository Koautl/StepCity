class_name StepCityFarmContracts
extends RefCounted

## Multi-stage farm stories that turn the open economy into guided goals. Each
## accepted contract snapshots lifetime metrics, so progress remains monotonic
## and cannot be lost when a daily board refreshes.

signal contracts_refreshed(day_key: String)
signal contract_accepted(contract_id: String)
signal stage_completed(contract_id: String, stage: int)
signal stage_claimed(contract_id: String, stage: int, reward: Dictionary)
signal contract_completed(contract_id: String, reward: Dictionary)
signal contract_replaced(contract_id: String)
signal contracts_changed

const SCHEMA_VERSION := 1
const CONTRACT_SLOTS := 3
const MAX_HISTORY := 220
const REPLACE_COOLDOWN_SECONDS := 20 * 60

const TEMPLATES: Array[Dictionary] = [
	{
		"id": "bakery_morning", "name": "The Baker's Busy Morning", "character": "Mara", "icon": "bread", "min_level": 1, "weight": 18,
		"description": "Help Mara prepare breakfast for the whole valley.",
		"stages": [
			{"name": "Fresh grain", "metric": "crops_collected", "targets": [8, 14, 22], "reward": {"coins": 35, "farm_xp": 8}},
			{"name": "Turn the mill", "metric": "crafted", "targets": [2, 4, 6], "reward": {"coins": 55, "farm_xp": 12}},
			{"name": "Breakfast delivery", "metric": "deliveries", "targets": [1, 2, 3], "reward": {"coins": 90, "strides": 2, "farm_xp": 18}}
		],
		"final_reward": {"coins": 140, "strides": 4, "mallet": 1, "farm_xp": 30}
	},
	{
		"id": "coop_welcome", "name": "Welcome to the Henhouse", "character": "June", "icon": "chicken", "min_level": 2, "weight": 16,
		"description": "Settle new hens and stock June's market stall.",
		"stages": [
			{"name": "A cozy flock", "metric": "animals_purchased", "targets": [1, 2, 3], "reward": {"coins": 45, "farm_xp": 10}},
			{"name": "Breakfast time", "metric": "animals_fed", "targets": [1, 2, 4], "reward": {"coins": 60, "farm_xp": 14}},
			{"name": "Gather the eggs", "metric": "animal_goods", "targets": [2, 4, 8], "reward": {"coins": 85, "strides": 2, "farm_xp": 18}}
		],
		"final_reward": {"coins": 180, "strides": 5, "marker_stake": 1, "farm_xp": 35}
	},
	{
		"id": "school_picnic", "name": "Schoolyard Picnic", "character": "Rowan", "icon": "basket", "min_level": 2, "weight": 15,
		"description": "Coach Rowan needs food and flowers for a sunny picnic.",
		"stages": [
			{"name": "Colorful harvest", "metric": "harvests", "targets": [4, 7, 10], "reward": {"coins": 45, "farm_xp": 10}},
			{"name": "Pack the baskets", "metric": "crafted", "targets": [2, 4, 7], "reward": {"coins": 75, "farm_xp": 16}},
			{"name": "Send the truck", "metric": "deliveries", "targets": [1, 2, 4], "reward": {"coins": 110, "strides": 3, "farm_xp": 22}}
		],
		"final_reward": {"coins": 220, "strides": 6, "permit_fragment": 1, "farm_xp": 40}
	},
	{
		"id": "rainy_fields", "name": "After the Rain", "character": "Clover", "icon": "rain", "min_level": 3, "weight": 13,
		"description": "Ms. Clover is comparing careful field tending techniques.",
		"stages": [
			{"name": "Sow the rows", "metric": "planted", "targets": [6, 10, 16], "reward": {"coins": 55, "farm_xp": 12}},
			{"name": "Watering round", "metric": "watered", "targets": [4, 7, 12], "reward": {"coins": 70, "farm_xp": 16}},
			{"name": "Gather results", "metric": "crops_collected", "targets": [12, 22, 36], "reward": {"coins": 110, "strides": 3, "farm_xp": 24}}
		],
		"final_reward": {"coins": 260, "strides": 7, "shovel": 1, "farm_xp": 45}
	},
	{
		"id": "dairy_tasting", "name": "Meadow Dairy Tasting", "character": "Amara", "icon": "milk", "min_level": 4, "weight": 12,
		"description": "Chef Amara wants the freshest dairy products in town.",
		"stages": [
			{"name": "Feed the herd", "metric": "animals_fed", "targets": [2, 4, 7], "reward": {"coins": 75, "farm_xp": 15}},
			{"name": "Collect fresh milk", "metric": "animal_goods", "targets": [4, 8, 14], "reward": {"coins": 100, "farm_xp": 20}},
			{"name": "Churn and age", "metric": "crafted", "targets": [3, 6, 10], "reward": {"coins": 150, "strides": 4, "farm_xp": 30}}
		],
		"final_reward": {"coins": 360, "strides": 9, "land_deed": 1, "farm_xp": 60}
	},
	{
		"id": "riverboat_pantry", "name": "Riverboat Pantry", "character": "Niko", "icon": "boat", "min_level": 5, "weight": 11,
		"description": "Captain Niko is provisioning a long trip downriver.",
		"stages": [
			{"name": "Fill the barn", "metric": "crops_collected", "targets": [18, 30, 48], "reward": {"coins": 90, "farm_xp": 18}},
			{"name": "Preserve supplies", "metric": "crafted", "targets": [4, 8, 13], "reward": {"coins": 140, "farm_xp": 26}},
			{"name": "Load the dock", "metric": "deliveries", "targets": [2, 3, 5], "reward": {"coins": 190, "strides": 5, "farm_xp": 34}}
		],
		"final_reward": {"coins": 450, "strides": 11, "survey_ticket": 1, "farm_xp": 75}
	},
	{
		"id": "loom_showcase", "name": "The Weaver's Showcase", "character": "Tessa", "icon": "yarn", "min_level": 8, "weight": 9,
		"description": "Tessa needs soft fabric and finished pieces for a showcase.",
		"stages": [
			{"name": "Care for the flock", "metric": "animal_collections", "targets": [3, 6, 10], "reward": {"coins": 120, "farm_xp": 24}},
			{"name": "Spin the fibers", "metric": "crafted", "targets": [5, 9, 15], "reward": {"coins": 180, "farm_xp": 34}},
			{"name": "Market display", "metric": "goods_sold", "targets": [5, 10, 18], "reward": {"coins": 240, "strides": 6, "farm_xp": 42}}
		],
		"final_reward": {"coins": 650, "strides": 15, "mallet": 1, "saw": 1, "farm_xp": 100}
	},
	{
		"id": "harvest_festival", "name": "Harvest Festival Table", "character": "Hazel", "icon": "pumpkin", "min_level": 9, "weight": 8,
		"description": "Mayor Hazel is preparing the valley's biggest celebration.",
		"stages": [
			{"name": "Festival harvest", "metric": "harvests", "targets": [10, 18, 30], "reward": {"coins": 150, "farm_xp": 28}},
			{"name": "Kitchen rush", "metric": "crafted", "targets": [7, 13, 22], "reward": {"coins": 230, "farm_xp": 42}},
			{"name": "Invite the valley", "metric": "deliveries", "targets": [3, 5, 8], "reward": {"coins": 320, "strides": 8, "farm_xp": 55}}
		],
		"final_reward": {"coins": 850, "strides": 20, "land_deed": 1, "farm_xp": 130}
	},
	{
		"id": "walking_market", "name": "Walk-to-Market Week", "character": "Bea", "icon": "shoe", "min_level": 6, "weight": 10,
		"description": "Bea is rewarding deliveries powered by an active week.",
		"stages": [
			{"name": "Prepare stock", "metric": "crafted", "targets": [4, 7, 12], "reward": {"coins": 100, "farm_xp": 20}},
			{"name": "Active deliveries", "metric": "movement_deliveries", "targets": [2, 4, 7], "reward": {"coins": 170, "strides": 5, "farm_xp": 32}},
			{"name": "Market sales", "metric": "market_sales", "targets": [2, 5, 9], "reward": {"coins": 220, "farm_xp": 40}}
		],
		"final_reward": {"coins": 520, "strides": 16, "permit_fragment": 2, "farm_xp": 85}
	},
	{
		"id": "fair_champion", "name": "Road to the Blue Ribbon", "character": "June", "icon": "star", "min_level": 10, "weight": 7,
		"description": "June thinks your farm can take first place at the fair.",
		"stages": [
			{"name": "Choose the best", "metric": "fair_submissions", "targets": [3, 6, 10], "reward": {"coins": 180, "farm_xp": 34}},
			{"name": "Restock the barn", "metric": "crops_collected", "targets": [25, 45, 70], "reward": {"coins": 260, "farm_xp": 48}},
			{"name": "Final entries", "metric": "fair_submissions", "targets": [5, 9, 15], "reward": {"coins": 360, "strides": 9, "farm_xp": 60}}
		],
		"final_reward": {"coins": 950, "strides": 24, "survey_ticket": 1, "land_deed": 1, "farm_xp": 150}
	}
]

var contracts: Dictionary = {}
var slot_contract_ids: Array[String] = []
var history: Array[Dictionary] = []
var day_key := ""
var seed := 33791
var sequence := 0
var replacements_today := 0
var completed_contract_ids: Array[String] = []
var lifetime_completed := 0
var lifetime_stages_completed := 0
var lifetime_rewards_claimed := 0

func initialize(player_level: int = 1, day: String = "", seed_value: int = 33791, metrics: Dictionary = {}) -> void:
	contracts.clear()
	slot_contract_ids.clear()
	history.clear()
	day_key = ""
	seed = seed_value
	sequence = 0
	replacements_today = 0
	completed_contract_ids.clear()
	lifetime_completed = 0
	lifetime_stages_completed = 0
	lifetime_rewards_claimed = 0
	refresh_day(player_level, day, metrics, true)

func refresh_day(player_level: int, day: String = "", metrics: Dictionary = {}, force: bool = false) -> Dictionary:
	var safe_day := day if not day.is_empty() else Time.get_date_string_from_system()
	if safe_day == day_key and not force and slot_contract_ids.size() == CONTRACT_SLOTS:
		sync_metrics(metrics)
		return {"ok": true, "duplicate": true, "contracts": get_contracts(metrics)}
	day_key = safe_day
	replacements_today = 0
	var carried: Array[Dictionary] = []
	for contract_id: String in slot_contract_ids:
		if contracts.has(contract_id) and String(contracts[contract_id].get("status", "")) == "active":
			carried.append(contracts[contract_id].duplicate(true))
	contracts.clear()
	slot_contract_ids.clear()
	for contract: Dictionary in carried:
		contracts[String(contract["id"])] = contract
		slot_contract_ids.append(String(contract["id"]))
	while slot_contract_ids.size() < CONTRACT_SLOTS:
		var contract := _generate_contract(player_level, slot_contract_ids.size(), safe_day, metrics)
		contracts[String(contract["id"])] = contract
		slot_contract_ids.append(String(contract["id"]))
	_record("contracts_refreshed", {"day_key": safe_day, "carried": carried.size(), "level": player_level})
	contracts_refreshed.emit(safe_day)
	contracts_changed.emit()
	return {"ok": true, "contracts": get_contracts(metrics), "carried": carried.size()}

func accept(contract_id: String, metrics: Dictionary = {}, now: int = -1) -> Dictionary:
	if not contracts.has(contract_id):
		return _failure("contract_not_found", "That farm contract is unavailable.")
	var contract: Dictionary = contracts[contract_id]
	if String(contract.get("status", "")) != "offered":
		return _failure("contract_not_offered", "This contract is already underway.")
	contract["status"] = "active"
	contract["accepted_at"] = _now(now)
	contract["stage_index"] = 0
	contract["stage_claimed"] = false
	contract["stage_baselines"] = _capture_baselines(contract.get("stages", []), metrics)
	contracts[contract_id] = contract
	_record("contract_accepted", {"contract_id": contract_id})
	contract_accepted.emit(contract_id)
	sync_metrics(metrics)
	contracts_changed.emit()
	return {"ok": true, "contract": get_contract_view(contract_id, metrics)}

func sync_metrics(metrics: Dictionary) -> Array[String]:
	var newly_complete: Array[String] = []
	for contract_id: String in contracts:
		var contract: Dictionary = contracts[contract_id]
		if String(contract.get("status", "")) != "active" or bool(contract.get("stage_claimed", false)):
			continue
		var stage_index := int(contract.get("stage_index", 0))
		var stages: Array = contract.get("stages", [])
		if stage_index < 0 or stage_index >= stages.size():
			continue
		var stage: Dictionary = stages[stage_index]
		var metric := String(stage.get("metric", ""))
		var baselines: Array = contract.get("stage_baselines", [])
		var baseline := int(baselines[stage_index]) if stage_index < baselines.size() else 0
		var progress := maxi(0, int(metrics.get(metric, 0)) - baseline)
		if progress >= int(stage.get("target", 1)):
			contract["stage_claimed"] = true
			contract["stage_completed_at"] = int(Time.get_unix_time_from_system())
			contracts[contract_id] = contract
			newly_complete.append(contract_id)
			lifetime_stages_completed += 1
			_record("contract_stage_completed", {"contract_id": contract_id, "stage": stage_index + 1})
			stage_completed.emit(contract_id, stage_index + 1)
	if not newly_complete.is_empty():
		contracts_changed.emit()
	return newly_complete

func claim_stage(contract_id: String, metrics: Dictionary = {}, now: int = -1) -> Dictionary:
	sync_metrics(metrics)
	if not contracts.has(contract_id):
		return _failure("contract_not_found", "That farm contract is unavailable.")
	var contract: Dictionary = contracts[contract_id]
	if String(contract.get("status", "")) != "active" or not bool(contract.get("stage_claimed", false)):
		return _failure("stage_not_ready", "Complete the current contract stage first.")
	var stage_index := int(contract.get("stage_index", 0))
	var stages: Array = contract.get("stages", [])
	if stage_index < 0 or stage_index >= stages.size():
		return _failure("stage_invalid", "This contract needs to refresh.")
	var stage: Dictionary = stages[stage_index]
	var reward: Dictionary = Dictionary(stage.get("reward", {})).duplicate(true)
	var final_reward: Dictionary = {}
	var finished := stage_index >= stages.size() - 1
	if finished:
		final_reward = Dictionary(contract.get("final_reward", {})).duplicate(true)
		_merge_rewards(reward, final_reward)
		contract["status"] = "completed"
		contract["completed_at"] = _now(now)
		contract["stage_claimed"] = false
		completed_contract_ids.append(contract_id)
		while completed_contract_ids.size() > 200: completed_contract_ids.pop_front()
		lifetime_completed += 1
		contract_completed.emit(contract_id, reward.duplicate(true))
	else:
		contract["stage_index"] = stage_index + 1
		contract["stage_claimed"] = false
		contract["stage_completed_at"] = 0
		var baselines: Array = contract.get("stage_baselines", [])
		var next_stage: Dictionary = stages[stage_index + 1]
		if stage_index + 1 < baselines.size():
			baselines[stage_index + 1] = int(metrics.get(String(next_stage.get("metric", "")), 0))
		contract["stage_baselines"] = baselines
	contracts[contract_id] = contract
	lifetime_rewards_claimed += 1
	_record("contract_stage_claimed", {"contract_id": contract_id, "stage": stage_index + 1, "finished": finished, "reward": reward})
	stage_claimed.emit(contract_id, stage_index + 1, reward.duplicate(true))
	contracts_changed.emit()
	return {
		"ok": true,
		"contract_id": contract_id,
		"stage": stage_index + 1,
		"finished": finished,
		"reward": reward,
		"primary_reward": _primary_part(reward),
		"material_reward": _material_part(reward),
		"farm_xp": int(reward.get("farm_xp", 0)),
		"contract": get_contract_view(contract_id, metrics)
	}

func replace(contract_id: String, player_level: int, available_coins: int, metrics: Dictionary = {}, now: int = -1) -> Dictionary:
	if not contracts.has(contract_id):
		return _failure("contract_not_found", "That contract is unavailable.")
	if String(contracts[contract_id].get("status", "")) == "active":
		return _failure("contract_active", "Finish the active contract before replacing it.")
	var slot := slot_contract_ids.find(contract_id)
	if slot < 0:
		return _failure("contract_slot_missing", "The contract board needs to refresh.")
	var cost := replacements_today * 75
	if available_coins < cost:
		return _failure("not_enough_coins", "Replacing this contract costs %d Coins." % cost, {"primary_cost": {"coins": cost}})
	contracts.erase(contract_id)
	sequence += 1
	var replacement := _generate_contract(player_level, slot, "%s-r%d" % [day_key, sequence], metrics)
	var replacement_id := String(replacement["id"])
	contracts[replacement_id] = replacement
	slot_contract_ids[slot] = replacement_id
	replacements_today += 1
	_record("contract_replaced", {"old_contract_id": contract_id, "new_contract_id": replacement_id, "cost": cost})
	contract_replaced.emit(replacement_id)
	contracts_changed.emit()
	return {"ok": true, "old_contract_id": contract_id, "contract": get_contract_view(replacement_id, metrics), "primary_cost": {"coins": cost} if cost > 0 else {}}

func get_contract(contract_id: String) -> Dictionary:
	return Dictionary(contracts.get(contract_id, {})).duplicate(true)

func get_contract_view(contract_id: String, metrics: Dictionary = {}) -> Dictionary:
	if not contracts.has(contract_id):
		return {}
	var contract: Dictionary = contracts[contract_id].duplicate(true)
	var stage_index := int(contract.get("stage_index", 0))
	var stages: Array = contract.get("stages", [])
	var current_stage: Dictionary = stages[stage_index].duplicate(true) if stage_index >= 0 and stage_index < stages.size() else {}
	var progress := 0
	if String(contract.get("status", "")) == "active" and not current_stage.is_empty():
		var baselines: Array = contract.get("stage_baselines", [])
		var baseline := int(baselines[stage_index]) if stage_index < baselines.size() else 0
		progress = mini(int(current_stage.get("target", 1)), maxi(0, int(metrics.get(String(current_stage.get("metric", "")), 0)) - baseline))
	current_stage["progress"] = progress
	current_stage["ready"] = bool(contract.get("stage_claimed", false))
	contract["current_stage"] = current_stage
	contract["stage_number"] = stage_index + 1
	contract["stage_count"] = stages.size()
	contract["progress"] = float(progress) / float(maxi(1, int(current_stage.get("target", 1)))) if not current_stage.is_empty() else 1.0
	return contract

func get_contracts(metrics: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for contract_id: String in slot_contract_ids:
		if contracts.has(contract_id): result.append(get_contract_view(contract_id, metrics))
	return result

func get_summary(metrics: Dictionary = {}) -> Dictionary:
	sync_metrics(metrics)
	var offered := 0
	var active := 0
	var ready := 0
	var completed := 0
	for contract: Dictionary in contracts.values():
		match String(contract.get("status", "")):
			"offered": offered += 1
			"active":
				active += 1
				if bool(contract.get("stage_claimed", false)): ready += 1
			"completed": completed += 1
	return {"offered": offered, "active": active, "ready": ready, "completed": completed, "replacements_today": replacements_today, "lifetime_completed": lifetime_completed, "lifetime_stages_completed": lifetime_stages_completed, "lifetime_rewards_claimed": lifetime_rewards_claimed}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	if slot_contract_ids.size() > CONTRACT_SLOTS:
		errors.append("farm contract board exceeds slot count")
	for contract_id: String in slot_contract_ids:
		if not contracts.has(contract_id): errors.append("contract slot references missing contract %s" % contract_id)
	for contract_id: String in contracts:
		var contract: Dictionary = contracts[contract_id]
		if String(contract.get("id", "")) != contract_id: errors.append("contract key mismatch %s" % contract_id)
		if String(contract.get("status", "")) not in ["offered", "active", "completed"]: errors.append("contract %s has invalid status" % contract_id)
		var stages: Array = contract.get("stages", [])
		if stages.is_empty(): errors.append("contract %s has no stages" % contract_id)
		elif int(contract.get("stage_index", 0)) < 0 or int(contract.get("stage_index", 0)) >= stages.size(): errors.append("contract %s has invalid stage" % contract_id)
		for stage: Dictionary in stages:
			if String(stage.get("metric", "")).is_empty() or int(stage.get("target", 0)) <= 0: errors.append("contract %s has invalid stage data" % contract_id)
	return errors

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "contracts": contracts.duplicate(true), "slot_contract_ids": slot_contract_ids.duplicate(), "history": history.duplicate(true), "day_key": day_key, "seed": seed, "sequence": sequence, "replacements_today": replacements_today, "completed_contract_ids": completed_contract_ids.duplicate(), "lifetime_completed": lifetime_completed, "lifetime_stages_completed": lifetime_stages_completed, "lifetime_rewards_claimed": lifetime_rewards_claimed}

func restore(data: Dictionary, player_level: int = 1, metrics: Dictionary = {}) -> Dictionary:
	contracts = Dictionary(data.get("contracts", {})).duplicate(true) if data.get("contracts", {}) is Dictionary else {}
	slot_contract_ids.clear()
	for value: Variant in data.get("slot_contract_ids", []): slot_contract_ids.append(String(value))
	history.clear()
	for entry: Variant in data.get("history", []):
		if entry is Dictionary: history.append(Dictionary(entry).duplicate(true))
	day_key = String(data.get("day_key", ""))
	seed = int(data.get("seed", 33791))
	sequence = maxi(0, int(data.get("sequence", contracts.size())))
	replacements_today = maxi(0, int(data.get("replacements_today", 0)))
	completed_contract_ids.clear()
	for value: Variant in data.get("completed_contract_ids", []): completed_contract_ids.append(String(value))
	lifetime_completed = maxi(0, int(data.get("lifetime_completed", 0)))
	lifetime_stages_completed = maxi(0, int(data.get("lifetime_stages_completed", 0)))
	lifetime_rewards_claimed = maxi(0, int(data.get("lifetime_rewards_claimed", 0)))
	_trim_history()
	if contracts.is_empty() or slot_contract_ids.is_empty(): refresh_day(player_level, "", metrics, true)
	sync_metrics(metrics)
	var errors := validate_state()
	if not errors.is_empty(): return {"ok": false, "reason": "invalid_farm_contracts", "errors": errors}
	contracts_changed.emit()
	return {"ok": true}

func _generate_contract(player_level: int, slot: int, day: String, metrics: Dictionary) -> Dictionary:
	sequence += 1
	var eligible: Array[Dictionary] = []
	for template: Dictionary in TEMPLATES:
		if int(template.get("min_level", 1)) <= player_level: eligible.append(template)
	if eligible.is_empty(): eligible.append(TEMPLATES[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + day.hash() * 19 + slot * 131 + sequence * 43 + player_level * 71
	var template := _weighted_template(eligible, rng)
	var difficulty := clampi((player_level - 1) / 5, 0, 2)
	var stages: Array[Dictionary] = []
	for raw_stage: Dictionary in template.get("stages", []):
		var targets: Array = raw_stage.get("targets", [1])
		var stage := raw_stage.duplicate(true)
		stage.erase("targets")
		stage["target"] = int(targets[mini(difficulty, targets.size() - 1)])
		stages.append(stage)
	var contract_id := "contract-%s-%02d-%05d" % [String(template.get("id", "farm")), slot, sequence]
	return {"id": contract_id, "template_id": template.get("id", ""), "name": template.get("name", "Farm Contract"), "character": template.get("character", "Valley resident"), "icon": template.get("icon", "clipboard"), "description": template.get("description", "Help the valley with a farm project."), "status": "offered", "offered_day": day_key, "offered_at": int(Time.get_unix_time_from_system()), "accepted_at": 0, "completed_at": 0, "stage_index": 0, "stage_claimed": false, "stage_completed_at": 0, "stage_baselines": _capture_baselines(stages, metrics), "stages": stages, "final_reward": _scaled_reward(template.get("final_reward", {}), player_level), "difficulty": difficulty + 1}

func _weighted_template(pool: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var total := 0
	for template: Dictionary in pool: total += maxi(1, int(template.get("weight", 1)))
	var roll := rng.randi_range(1, maxi(1, total))
	for template: Dictionary in pool:
		roll -= maxi(1, int(template.get("weight", 1)))
		if roll <= 0: return template.duplicate(true)
	return pool[0].duplicate(true)

func _capture_baselines(stages: Array, metrics: Dictionary) -> Array[int]:
	var baselines: Array[int] = []
	for stage: Dictionary in stages: baselines.append(int(metrics.get(String(stage.get("metric", "")), 0)))
	return baselines

func _scaled_reward(raw: Dictionary, player_level: int) -> Dictionary:
	var reward := raw.duplicate(true)
	var multiplier := 1.0 + float(maxi(0, player_level - 1)) * 0.04
	for resource_id: String in reward:
		if resource_id in ["coins", "farm_xp"]: reward[resource_id] = maxi(1, int(round(float(int(reward[resource_id])) * multiplier)))
	return reward

func _merge_rewards(target: Dictionary, addition: Dictionary) -> void:
	for resource_id: String in addition: target[resource_id] = int(target.get(resource_id, 0)) + int(addition[resource_id])

func _primary_part(reward: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in ["coins", "strides"]:
		if int(reward.get(resource_id, 0)) > 0: result[resource_id] = int(reward[resource_id])
	return result

func _material_part(reward: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in reward:
		if resource_id not in ["coins", "strides", "farm_xp"] and int(reward[resource_id]) > 0: result[resource_id] = int(reward[resource_id])
	return result

func _record(action: String, payload: Dictionary) -> void:
	history.append({"action": action, "payload": payload.duplicate(true), "occurred_at": int(Time.get_unix_time_from_system())})
	_trim_history()

func _trim_history() -> void:
	while history.size() > MAX_HISTORY: history.pop_front()

func _now(value: int) -> int:
	return value if value >= 0 else int(Time.get_unix_time_from_system())

func _failure(reason: String, message: String, details: Dictionary = {}) -> Dictionary:
	var result := {"ok": false, "reason": reason, "message": message}
	result.merge(details, true)
	return result
