class_name StepCityPlotExpansion
extends RefCounted

## Mutable player state and rules for parcel expansion.
##
## This service deliberately separates primary currency (Coins and Strides),
## which remains owned by StepCityState, from expansion materials. Callers pass a
## read-only context snapshot into route evaluation. Successful operations return
## the exact primary charge or reward so the composition root can commit both
## sides atomically before saving.

signal expansion_changed
signal inventory_changed(resource_id: String, balance: int, delta: int)
signal plot_available(plot_id: String)
signal plot_unlocked(plot_id: String, route_id: String)
signal survey_started(plot_id: String, ends_at: int)
signal survey_ready(plot_id: String)
signal restoration_started(plot_id: String, job_set_id: String)
signal restoration_stage_started(plot_id: String, stage_id: String, ends_at: int)
signal restoration_stage_completed(plot_id: String, stage_id: String)
signal milestone_reached(milestone_id: String, reward: Dictionary)

const SCHEMA_VERSION := 2
const PRIMARY_RESOURCES: Array[String] = ["coins", "strides"]
const MATERIAL_IDS: Array[String] = [
	"land_deed",
	"marker_stake",
	"mallet",
	"saw",
	"shovel",
	"permit_fragment",
	"neighbor_token",
	"survey_ticket"
]
const INVENTORY_LIMITS: Dictionary = {
	"land_deed": 99,
	"marker_stake": 199,
	"mallet": 199,
	"saw": 199,
	"shovel": 199,
	"permit_fragment": 99,
	"neighbor_token": 999,
	"survey_ticket": 50
}
const STARTER_INVENTORY: Dictionary = {
	"land_deed": 1,
	"marker_stake": 2,
	"mallet": 1,
	"saw": 1,
	"shovel": 1,
	"permit_fragment": 0,
	"neighbor_token": 0,
	"survey_ticket": 0
}
const WEEKLY_WALK_MILESTONES: Array[Dictionary] = [
	{"id": "walk_01000", "steps": 1000, "reward": {"marker_stake": 1}},
	{"id": "walk_03000", "steps": 3000, "reward": {"permit_fragment": 1}},
	{"id": "walk_05000", "steps": 5000, "reward": {"mallet": 1}},
	{"id": "walk_08000", "steps": 8000, "reward": {"land_deed": 1}},
	{"id": "walk_12000", "steps": 12000, "reward": {"saw": 1}},
	{"id": "walk_16000", "steps": 16000, "reward": {"marker_stake": 2}},
	{"id": "walk_22000", "steps": 22000, "reward": {"shovel": 1}},
	{"id": "walk_30000", "steps": 30000, "reward": {"land_deed": 1, "permit_fragment": 1}},
	{"id": "walk_40000", "steps": 40000, "reward": {"mallet": 2, "marker_stake": 1}},
	{"id": "walk_52000", "steps": 52000, "reward": {"survey_ticket": 1}},
	{"id": "walk_65000", "steps": 65000, "reward": {"land_deed": 1, "saw": 1, "shovel": 1}},
	{"id": "walk_80000", "steps": 80000, "reward": {"land_deed": 2, "marker_stake": 2}},
	{"id": "walk_100000", "steps": 100000, "reward": {"survey_ticket": 2, "permit_fragment": 3}}
]
const TOWN_ACTION_REWARDS: Dictionary = {
	"building_placed": {
		"cycle": 4,
		"rewards": [
			{"permit_fragment": 1},
			{"marker_stake": 1},
			{"mallet": 1},
			{"saw": 1}
		]
	},
	"building_upgraded": {
		"cycle": 3,
		"rewards": [
			{"mallet": 1},
			{"permit_fragment": 1},
			{"marker_stake": 1}
		]
	},
	"quest_claimed": {
		"cycle": 3,
		"rewards": [
			{"permit_fragment": 1},
			{"land_deed": 1},
			{"survey_ticket": 1}
		]
	},
	"friend_visited": {
		"cycle": 2,
		"rewards": [
			{"neighbor_token": 1},
			{"neighbor_token": 2, "marker_stake": 1}
		]
	},
	"reaction_sent": {
		"cycle": 5,
		"rewards": [
			{"neighbor_token": 1},
			{"neighbor_token": 1},
			{"neighbor_token": 1},
			{"neighbor_token": 1},
			{"neighbor_token": 2, "permit_fragment": 1}
		]
	}
}

var unlocked_plots: Array[String] = []
var unlocked_at: Dictionary = {}
var unlock_routes: Dictionary = {}
var inventory: Dictionary = {}
var active_surveys: Dictionary = {}
var restoration_jobs: Dictionary = {}
var available_announcements: Array[String] = []
var ready_survey_announcements: Array[String] = []
var history: Array[Dictionary] = []
var weekly_steps := 0
var week_key := ""
var claimed_walk_milestones: Array[String] = []
var action_counters: Dictionary = {}
var lifetime_plots_unlocked := 0
var lifetime_materials_earned := 0
var lifetime_materials_spent := 0
var _event_counter := 0

func _init() -> void:
	initialize_default()

func initialize_default(now: int = -1) -> void:
	var current_time := _now(now)
	unlocked_plots.assign(StepCityPlotCatalog.STARTER_PLOTS)
	unlocked_at.clear()
	unlock_routes.clear()
	for plot_id: String in unlocked_plots:
		unlocked_at[plot_id] = current_time
		unlock_routes[plot_id] = "starter"
	inventory = STARTER_INVENTORY.duplicate(true)
	active_surveys.clear()
	restoration_jobs.clear()
	available_announcements.clear()
	ready_survey_announcements.clear()
	history.clear()
	week_key = _week_key_from_unix(current_time)
	weekly_steps = 0
	claimed_walk_milestones.clear()
	action_counters.clear()
	lifetime_plots_unlocked = 0
	lifetime_materials_earned = _sum_values(inventory)
	lifetime_materials_spent = 0
	_event_counter = 0
	_record_history("expansion_initialized", {"starter_plots": unlocked_plots.duplicate()}, current_time)
	expansion_changed.emit()

func get_world_grid_size() -> Vector2i:
	return StepCityPlotCatalog.WORLD_GRID_SIZE

func get_plot_size() -> Vector2i:
	return StepCityPlotCatalog.PLOT_SIZE

func is_plot_unlocked(plot_id: String) -> bool:
	return plot_id in unlocked_plots

func is_cell_unlocked(cell: Vector2i) -> bool:
	var plot_id := StepCityPlotCatalog.plot_at_cell(cell)
	return not plot_id.is_empty() and plot_id in unlocked_plots

func get_plot_at_cell(cell: Vector2i) -> String:
	return StepCityPlotCatalog.plot_at_cell(cell)

func get_unlocked_cell_keys() -> Dictionary:
	var result: Dictionary = {}
	for plot_id: String in unlocked_plots:
		var plot := StepCityPlotCatalog.get_plot(plot_id)
		var bounds: Rect2i = plot.get("bounds", Rect2i())
		for x_value in range(bounds.position.x, bounds.end.x):
			for y_value in range(bounds.position.y, bounds.end.y):
				result[_cell_key(Vector2i(x_value, y_value))] = true
	return result

func get_inventory_balance(resource_id: String) -> int:
	return int(inventory.get(resource_id, 0))

func get_inventory_view() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for resource_id: String in MATERIAL_IDS:
		var presentation := StepCityPlotCatalog.get_resource(resource_id)
		presentation["id"] = resource_id
		presentation["balance"] = get_inventory_balance(resource_id)
		presentation["limit"] = int(INVENTORY_LIMITS.get(resource_id, 999))
		result.append(presentation)
	return result

func grant_materials(reward: Dictionary, reason: String, idempotency_key: String = "", now: int = -1) -> Dictionary:
	if reward.is_empty():
		return {"ok": true, "granted": {}}
	if not idempotency_key.is_empty() and _history_has_idempotency_key(idempotency_key):
		return {"ok": true, "duplicate": true, "granted": {}}
	var granted: Dictionary = {}
	for resource_id: String in reward:
		if resource_id not in MATERIAL_IDS:
			continue
		var amount := maxi(0, int(reward[resource_id]))
		if amount <= 0:
			continue
		var previous := get_inventory_balance(resource_id)
		var limit := int(INVENTORY_LIMITS.get(resource_id, 999))
		var next := mini(limit, previous + amount)
		var accepted := next - previous
		if accepted <= 0:
			continue
		inventory[resource_id] = next
		granted[resource_id] = accepted
		lifetime_materials_earned += accepted
		inventory_changed.emit(resource_id, next, accepted)
	if not granted.is_empty():
		_record_history("materials_granted", {
			"reason": reason,
			"reward": granted.duplicate(true),
			"idempotency_key": idempotency_key
		}, _now(now))
		expansion_changed.emit()
	return {"ok": true, "granted": granted}

func consume_materials(cost: Dictionary, reason: String, now: int = -1) -> Dictionary:
	var material_cost := _material_part(cost)
	var missing := missing_materials(material_cost)
	if not missing.is_empty():
		return {"ok": false, "reason": "missing_materials", "missing": missing}
	for resource_id: String in material_cost:
		var amount := maxi(0, int(material_cost[resource_id]))
		if amount <= 0:
			continue
		var next := get_inventory_balance(resource_id) - amount
		inventory[resource_id] = next
		lifetime_materials_spent += amount
		inventory_changed.emit(resource_id, next, -amount)
	_record_history("materials_spent", {
		"reason": reason,
		"cost": material_cost.duplicate(true)
	}, _now(now))
	expansion_changed.emit()
	return {"ok": true, "spent": material_cost}

func missing_materials(cost: Dictionary) -> Dictionary:
	var missing: Dictionary = {}
	for resource_id: String in cost:
		if resource_id not in MATERIAL_IDS:
			continue
		var required := maxi(0, int(cost[resource_id]))
		var current := get_inventory_balance(resource_id)
		if current < required:
			missing[resource_id] = {
				"required": required,
				"current": current,
				"missing": required - current
			}
	return missing

func available_plot_ids(context: Dictionary = {}, announce: bool = true) -> Array[String]:
	var result: Array[String] = []
	for plot_id: String in StepCityPlotCatalog.get_plot_ids():
		if is_plot_available(plot_id, context):
			result.append(plot_id)
			if announce and plot_id not in available_announcements:
				available_announcements.append(plot_id)
				plot_available.emit(plot_id)
	return result

func is_plot_available(plot_id: String, context: Dictionary = {}) -> bool:
	if not StepCityPlotCatalog.PLOTS.has(plot_id):
		return false
	if plot_id in unlocked_plots:
		return false
	if active_surveys.has(plot_id):
		return false
	var plot := StepCityPlotCatalog.get_plot(plot_id)
	if int(context.get("level", 1)) < int(plot.get("required_level", 1)):
		return false
	return has_unlocked_neighbor(plot_id)

func has_unlocked_neighbor(plot_id: String) -> bool:
	for adjacent_id: String in StepCityPlotCatalog.adjacent_plot_ids(plot_id):
		if adjacent_id in unlocked_plots:
			return true
	return false

func get_plot_state(plot_id: String, context: Dictionary = {}, now: int = -1) -> String:
	if not StepCityPlotCatalog.PLOTS.has(plot_id):
		return "unknown"
	if plot_id in unlocked_plots:
		return "unlocked"
	if active_surveys.has(plot_id):
		var survey: Dictionary = active_surveys[plot_id]
		return "survey_ready" if _now(now) >= int(survey.get("ends_at", 0)) else "surveying"
	if restoration_jobs.has(plot_id):
		var restoration: Dictionary = restoration_jobs[plot_id]
		if bool(restoration.get("complete", false)):
			return "restoration_ready"
		return "restoring"
	if is_plot_available(plot_id, context):
		return "available"
	if has_unlocked_neighbor(plot_id):
		return "level_locked"
	return "map_locked"

func get_plot_view(plot_id: String, context: Dictionary = {}, now: int = -1) -> Dictionary:
	var plot := StepCityPlotCatalog.get_plot(plot_id)
	if plot.is_empty():
		return {}
	plot["id"] = plot_id
	plot["state"] = get_plot_state(plot_id, context, now)
	plot["unlocked"] = plot_id in unlocked_plots
	plot["unlocked_at"] = int(unlocked_at.get(plot_id, 0))
	plot["unlock_route"] = String(unlock_routes.get(plot_id, ""))
	plot["has_unlocked_neighbor"] = has_unlocked_neighbor(plot_id)
	plot["level_current"] = int(context.get("level", 1))
	plot["level_met"] = int(context.get("level", 1)) >= int(plot.get("required_level", 1))
	plot["biome_view"] = StepCityPlotCatalog.get_biome(String(plot.get("biome", "village")))
	plot["routes_view"] = get_route_views(plot_id, context, now)
	if active_surveys.has(plot_id):
		plot["survey"] = get_survey_view(plot_id, now)
	if restoration_jobs.has(plot_id):
		plot["restoration"] = get_restoration_view(plot_id, now)
	return plot

func get_map_view(context: Dictionary = {}, now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for plot_id: String in StepCityPlotCatalog.get_plot_ids():
		result.append(get_plot_view(plot_id, context, now))
	return result

func get_route_views(plot_id: String, context: Dictionary = {}, now: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var plot := StepCityPlotCatalog.get_plot(plot_id)
	var routes: Dictionary = plot.get("routes", {})
	for route_id: String in StepCityPlotCatalog.route_ids_for_plot(plot_id):
		var route: Dictionary = routes[route_id].duplicate(true)
		var presentation := StepCityPlotCatalog.get_route(route_id)
		for key: String in presentation:
			route[key] = presentation[key]
		route["id"] = route_id
		route["cost"] = Dictionary(route.get("cost", {})).duplicate(true)
		var evaluation := evaluate_route(plot_id, route_id, context, now)
		route["evaluation"] = evaluation
		route["available"] = bool(evaluation.get("ok", false))
		result.append(route)
	return result

func evaluate_route(plot_id: String, route_id: String, context: Dictionary = {}, now: int = -1) -> Dictionary:
	if not StepCityPlotCatalog.PLOTS.has(plot_id):
		return _failure("unknown_plot", "That parcel is not on this map.")
	if plot_id in unlocked_plots:
		return _failure("already_unlocked", "This parcel is already part of your town.")
	if active_surveys.has(plot_id):
		return _failure("survey_active", "A survey is already underway here.")
	if restoration_jobs.has(plot_id) and route_id != "restoration":
		return _failure("restoration_active", "Finish or cancel the active restoration first.")
	var plot := StepCityPlotCatalog.get_plot(plot_id)
	var routes: Dictionary = plot.get("routes", {})
	if not routes.has(route_id):
		return _failure("route_unavailable", "That claim route is not offered for this parcel.")
	var required_level := int(plot.get("required_level", 1))
	var current_level := int(context.get("level", 1))
	if current_level < required_level:
		return {
			"ok": false,
			"reason": "level_required",
			"message": "Reach town level %d to work on this parcel." % required_level,
			"required": required_level,
			"current": current_level
		}
	if not has_unlocked_neighbor(plot_id):
		return _failure("adjacency_required", "Unlock a neighboring parcel first.")
	var route: Dictionary = routes[route_id]
	var cost: Dictionary = route.get("cost", {})
	var missing_primary := _missing_primary(cost, context)
	var missing_material := missing_materials(cost)
	if route_id == "movement":
		var required_steps := int(route.get("weekly_steps", 0))
		var context_steps := maxi(weekly_steps, int(context.get("weekly_steps", 0)))
		if context_steps < required_steps:
			return {
				"ok": false,
				"reason": "weekly_steps_required",
				"message": "Walk %s steps this week to use this route." % _format_number(required_steps),
				"required": required_steps,
				"current": context_steps,
				"progress": clampf(float(context_steps) / float(maxi(required_steps, 1)), 0.0, 1.0),
				"missing_primary": missing_primary,
				"missing_materials": missing_material
			}
	if route_id == "neighbors":
		var required_visits := int(route.get("friend_visits", 0))
		var visits := int(context.get("friend_visits", 0))
		if visits < required_visits:
			return {
				"ok": false,
				"reason": "friend_visits_required",
				"message": "Visit %d friend cities to request this permit." % required_visits,
				"required": required_visits,
				"current": visits,
				"progress": clampf(float(visits) / float(maxi(required_visits, 1)), 0.0, 1.0),
				"missing_primary": missing_primary,
				"missing_materials": missing_material
			}
	if route_id == "restoration" and restoration_jobs.has(plot_id):
		return {
			"ok": true,
			"reason": "restoration_in_progress",
			"message": "Continue the active restoration jobs.",
			"primary_cost": _primary_part(cost),
			"material_cost": _material_part(cost),
			"restoration": get_restoration_view(plot_id, now)
		}
	if not missing_primary.is_empty():
		return {
			"ok": false,
			"reason": "missing_primary_resources",
			"message": _missing_message(missing_primary),
			"missing_primary": missing_primary,
			"missing_materials": missing_material,
			"primary_cost": _primary_part(cost),
			"material_cost": _material_part(cost)
		}
	if not missing_material.is_empty():
		return {
			"ok": false,
			"reason": "missing_materials",
			"message": _missing_message(missing_material),
			"missing_primary": missing_primary,
			"missing_materials": missing_material,
			"primary_cost": _primary_part(cost),
			"material_cost": _material_part(cost)
		}
	return {
		"ok": true,
		"reason": "ready",
		"message": "Ready to claim.",
		"primary_cost": _primary_part(cost),
		"material_cost": _material_part(cost),
		"duration_seconds": int(route.get("duration_seconds", 0)),
		"job_set": String(route.get("job_set", ""))
	}

func begin_route(plot_id: String, route_id: String, context: Dictionary = {}, now: int = -1) -> Dictionary:
	var current_time := _now(now)
	var evaluation := evaluate_route(plot_id, route_id, context, current_time)
	if not bool(evaluation.get("ok", false)):
		return evaluation
	if String(evaluation.get("reason", "")) == "restoration_in_progress":
		return evaluation
	var material_cost: Dictionary = evaluation.get("material_cost", {})
	var spend := consume_materials(material_cost, "expansion_route:%s:%s" % [plot_id, route_id], current_time)
	if not bool(spend.get("ok", false)):
		return spend
	var primary_cost: Dictionary = evaluation.get("primary_cost", {})
	match route_id:
		"survey":
			var duration := maxi(1, int(evaluation.get("duration_seconds", 1)))
			active_surveys[plot_id] = {
				"plot_id": plot_id,
				"route_id": route_id,
				"started_at": current_time,
				"ends_at": current_time + duration,
				"duration_seconds": duration,
				"primary_cost": primary_cost.duplicate(true),
				"material_cost": material_cost.duplicate(true)
			}
			_record_history("survey_started", active_surveys[plot_id], current_time)
			survey_started.emit(plot_id, current_time + duration)
			expansion_changed.emit()
			return {
				"ok": true,
				"action": "survey_started",
				"plot_id": plot_id,
				"route_id": route_id,
				"ends_at": current_time + duration,
				"primary_cost": primary_cost
			}
		"restoration":
			var job_set_id := String(evaluation.get("job_set", ""))
			var job_set := StepCityPlotCatalog.get_job_set(job_set_id)
			if job_set.is_empty():
				_refund_materials(material_cost, "invalid_restoration_refund", current_time)
				return _failure("job_set_missing", "This restoration plan is unavailable.")
			restoration_jobs[plot_id] = {
				"plot_id": plot_id,
				"route_id": route_id,
				"job_set_id": job_set_id,
				"started_at": current_time,
				"stage_index": 0,
				"active_stage": {},
				"completed_stage_ids": [],
				"complete": false,
				"primary_cost": primary_cost.duplicate(true),
				"material_cost": material_cost.duplicate(true)
			}
			_record_history("restoration_started", restoration_jobs[plot_id], current_time)
			restoration_started.emit(plot_id, job_set_id)
			expansion_changed.emit()
			return {
				"ok": true,
				"action": "restoration_started",
				"plot_id": plot_id,
				"route_id": route_id,
				"job_set_id": job_set_id,
				"primary_cost": primary_cost,
				"restoration": get_restoration_view(plot_id, current_time)
			}
		_:
			var unlock_result := _unlock_plot(plot_id, route_id, current_time)
			unlock_result["primary_cost"] = primary_cost
			return unlock_result

func poll_timers(now: int = -1) -> Array[Dictionary]:
	var current_time := _now(now)
	var events: Array[Dictionary] = []
	for plot_id: String in active_surveys:
		var survey: Dictionary = active_surveys[plot_id]
		if current_time >= int(survey.get("ends_at", 0)) and plot_id not in ready_survey_announcements:
			ready_survey_announcements.append(plot_id)
			var event := {"type": "survey_ready", "plot_id": plot_id}
			events.append(event)
			_record_history("survey_ready", event, current_time)
			survey_ready.emit(plot_id)
	for plot_id: String in restoration_jobs:
		var job: Dictionary = restoration_jobs[plot_id]
		var active: Dictionary = job.get("active_stage", {})
		if not active.is_empty() and current_time >= int(active.get("ends_at", 0)):
			events.append({"type": "restoration_stage_ready", "plot_id": plot_id, "stage_id": active.get("stage_id", "")})
	if not events.is_empty():
		expansion_changed.emit()
	return events

func get_survey_view(plot_id: String, now: int = -1) -> Dictionary:
	if not active_surveys.has(plot_id):
		return {}
	var current_time := _now(now)
	var survey: Dictionary = active_surveys[plot_id].duplicate(true)
	var started_at := int(survey.get("started_at", current_time))
	var ends_at := int(survey.get("ends_at", current_time))
	var duration := maxi(1, ends_at - started_at)
	var remaining := maxi(0, ends_at - current_time)
	survey["remaining_seconds"] = remaining
	survey["ready"] = remaining <= 0
	survey["progress"] = clampf(1.0 - float(remaining) / float(duration), 0.0, 1.0)
	survey["rush_stride_cost"] = survey_rush_cost(plot_id, current_time)
	return survey

func claim_survey(plot_id: String, now: int = -1) -> Dictionary:
	if not active_surveys.has(plot_id):
		return _failure("survey_not_found", "No survey is active for that parcel.")
	var current_time := _now(now)
	var survey: Dictionary = active_surveys[plot_id]
	if current_time < int(survey.get("ends_at", 0)):
		return {
			"ok": false,
			"reason": "survey_not_ready",
			"message": "The survey team is still working.",
			"remaining_seconds": int(survey.get("ends_at", 0)) - current_time,
			"rush_stride_cost": survey_rush_cost(plot_id, current_time)
		}
	active_surveys.erase(plot_id)
	ready_survey_announcements.erase(plot_id)
	return _unlock_plot(plot_id, "survey", current_time)

func survey_rush_cost(plot_id: String, now: int = -1) -> int:
	if not active_surveys.has(plot_id):
		return 0
	var remaining := maxi(0, int(active_surveys[plot_id].get("ends_at", 0)) - _now(now))
	return clampi(int(ceil(float(remaining) / 60.0)), 1, 240) if remaining > 0 else 0

func rush_survey(plot_id: String, available_strides: int, now: int = -1) -> Dictionary:
	if not active_surveys.has(plot_id):
		return _failure("survey_not_found", "No survey is active for that parcel.")
	var current_time := _now(now)
	var cost := survey_rush_cost(plot_id, current_time)
	if available_strides < cost:
		return {
			"ok": false,
			"reason": "not_enough_strides",
			"message": "You need %d Strides to finish this survey now." % cost,
			"primary_cost": {"strides": cost}
		}
	active_surveys[plot_id]["ends_at"] = current_time
	_record_history("survey_rushed", {"plot_id": plot_id, "stride_cost": cost}, current_time)
	var result := claim_survey(plot_id, current_time)
	result["primary_cost"] = {"strides": cost}
	return result

func cancel_survey(plot_id: String, now: int = -1) -> Dictionary:
	if not active_surveys.has(plot_id):
		return _failure("survey_not_found", "No survey is active for that parcel.")
	var survey: Dictionary = active_surveys[plot_id]
	var refund: Dictionary = {}
	for resource_id: String in Dictionary(survey.get("material_cost", {})):
		var amount := int(survey["material_cost"][resource_id])
		refund[resource_id] = amount / 2
	_refund_materials(refund, "survey_cancelled", _now(now))
	active_surveys.erase(plot_id)
	ready_survey_announcements.erase(plot_id)
	_record_history("survey_cancelled", {"plot_id": plot_id, "refund": refund}, _now(now))
	expansion_changed.emit()
	return {"ok": true, "plot_id": plot_id, "material_refund": refund}

func get_restoration_view(plot_id: String, now: int = -1) -> Dictionary:
	if not restoration_jobs.has(plot_id):
		return {}
	var current_time := _now(now)
	var state: Dictionary = restoration_jobs[plot_id].duplicate(true)
	var job_set := StepCityPlotCatalog.get_job_set(String(state.get("job_set_id", "")))
	var stages: Array = job_set.get("stages", [])
	var stage_index := int(state.get("stage_index", 0))
	state["name"] = String(job_set.get("name", "Land restoration"))
	state["description"] = String(job_set.get("description", ""))
	state["stage_count"] = stages.size()
	state["progress"] = clampf(float(stage_index) / float(maxi(1, stages.size())), 0.0, 1.0)
	state["current_stage"] = {}
	if stage_index < stages.size():
		state["current_stage"] = Dictionary(stages[stage_index]).duplicate(true)
	var active: Dictionary = state.get("active_stage", {})
	if not active.is_empty():
		var remaining := maxi(0, int(active.get("ends_at", 0)) - current_time)
		state["active_stage"]["remaining_seconds"] = remaining
		state["active_stage"]["ready"] = remaining <= 0
		state["active_stage"]["rush_stride_cost"] = restoration_rush_cost(plot_id, current_time)
	return state

func start_restoration_stage(plot_id: String, context: Dictionary = {}, now: int = -1) -> Dictionary:
	if not restoration_jobs.has(plot_id):
		return _failure("restoration_not_found", "Start the restoration route first.")
	var current_time := _now(now)
	var state: Dictionary = restoration_jobs[plot_id]
	if bool(state.get("complete", false)):
		return _failure("restoration_complete", "All restoration jobs are complete.")
	var active: Dictionary = state.get("active_stage", {})
	if not active.is_empty():
		return _failure("stage_active", "A restoration job is already in progress.")
	var job_set := StepCityPlotCatalog.get_job_set(String(state.get("job_set_id", "")))
	var stages: Array = job_set.get("stages", [])
	var stage_index := int(state.get("stage_index", 0))
	if stage_index < 0 or stage_index >= stages.size():
		return _failure("stage_missing", "The next restoration job could not be found.")
	var stage: Dictionary = stages[stage_index]
	var cost: Dictionary = stage.get("cost", {})
	var missing_primary := _missing_primary(cost, context)
	var missing_material := missing_materials(cost)
	if not missing_primary.is_empty() or not missing_material.is_empty():
		return {
			"ok": false,
			"reason": "stage_cost_missing",
			"message": _missing_message(_merge_costs(missing_primary, missing_material)),
			"missing_primary": missing_primary,
			"missing_materials": missing_material
		}
	var spend := consume_materials(cost, "restoration_stage:%s:%s" % [plot_id, stage.get("id", "")], current_time)
	if not bool(spend.get("ok", false)):
		return spend
	var duration := maxi(1, int(stage.get("duration_seconds", 1)))
	state["active_stage"] = {
		"stage_id": String(stage.get("id", "stage")),
		"started_at": current_time,
		"ends_at": current_time + duration,
		"duration_seconds": duration,
		"primary_cost": _primary_part(cost),
		"material_cost": _material_part(cost)
	}
	restoration_jobs[plot_id] = state
	_record_history("restoration_stage_started", {
		"plot_id": plot_id,
		"stage_id": stage.get("id", ""),
		"ends_at": current_time + duration
	}, current_time)
	restoration_stage_started.emit(plot_id, String(stage.get("id", "")), current_time + duration)
	expansion_changed.emit()
	return {
		"ok": true,
		"action": "restoration_stage_started",
		"plot_id": plot_id,
		"stage_id": stage.get("id", ""),
		"ends_at": current_time + duration,
		"primary_cost": _primary_part(cost)
	}

func claim_restoration_stage(plot_id: String, now: int = -1) -> Dictionary:
	if not restoration_jobs.has(plot_id):
		return _failure("restoration_not_found", "No restoration is active here.")
	var current_time := _now(now)
	var state: Dictionary = restoration_jobs[plot_id]
	var active: Dictionary = state.get("active_stage", {})
	if active.is_empty():
		return _failure("stage_not_started", "Start the next restoration job first.")
	if current_time < int(active.get("ends_at", 0)):
		return {
			"ok": false,
			"reason": "stage_not_ready",
			"message": "The restoration crew is still working.",
			"remaining_seconds": int(active.get("ends_at", 0)) - current_time,
			"rush_stride_cost": restoration_rush_cost(plot_id, current_time)
		}
	var job_set := StepCityPlotCatalog.get_job_set(String(state.get("job_set_id", "")))
	var stages: Array = job_set.get("stages", [])
	var stage_index := int(state.get("stage_index", 0))
	if stage_index < 0 or stage_index >= stages.size():
		return _failure("stage_missing", "The completed restoration job could not be found.")
	var stage: Dictionary = stages[stage_index]
	var completed_ids: Array = state.get("completed_stage_ids", [])
	completed_ids.append(String(stage.get("id", "stage")))
	state["completed_stage_ids"] = completed_ids
	state["stage_index"] = stage_index + 1
	state["active_stage"] = {}
	var reward: Dictionary = stage.get("reward", {})
	var material_reward := _material_part(reward)
	grant_materials(material_reward, "restoration_stage_reward", "restoration:%s:%s" % [plot_id, stage.get("id", "")], current_time)
	var all_complete := stage_index + 1 >= stages.size()
	state["complete"] = all_complete
	restoration_jobs[plot_id] = state
	_record_history("restoration_stage_completed", {
		"plot_id": plot_id,
		"stage_id": stage.get("id", ""),
		"reward": reward,
		"restoration_complete": all_complete
	}, current_time)
	restoration_stage_completed.emit(plot_id, String(stage.get("id", "")))
	expansion_changed.emit()
	return {
		"ok": true,
		"action": "restoration_stage_completed",
		"plot_id": plot_id,
		"stage_id": stage.get("id", ""),
		"reward": reward.duplicate(true),
		"primary_reward": _primary_part(reward),
		"material_reward": material_reward,
		"restoration_complete": all_complete
	}

func claim_restored_plot(plot_id: String, now: int = -1) -> Dictionary:
	if not restoration_jobs.has(plot_id):
		return _failure("restoration_not_found", "No restoration is active here.")
	if not bool(restoration_jobs[plot_id].get("complete", false)):
		return _failure("restoration_incomplete", "Complete every restoration job first.")
	restoration_jobs.erase(plot_id)
	return _unlock_plot(plot_id, "restoration", _now(now))

func restoration_rush_cost(plot_id: String, now: int = -1) -> int:
	if not restoration_jobs.has(plot_id):
		return 0
	var active: Dictionary = restoration_jobs[plot_id].get("active_stage", {})
	if active.is_empty():
		return 0
	var remaining := maxi(0, int(active.get("ends_at", 0)) - _now(now))
	return clampi(int(ceil(float(remaining) / 90.0)), 1, 120) if remaining > 0 else 0

func rush_restoration_stage(plot_id: String, available_strides: int, now: int = -1) -> Dictionary:
	if not restoration_jobs.has(plot_id):
		return _failure("restoration_not_found", "No restoration is active here.")
	var current_time := _now(now)
	var active: Dictionary = restoration_jobs[plot_id].get("active_stage", {})
	if active.is_empty():
		return _failure("stage_not_started", "Start the next restoration job first.")
	var cost := restoration_rush_cost(plot_id, current_time)
	if available_strides < cost:
		return {
			"ok": false,
			"reason": "not_enough_strides",
			"message": "You need %d Strides to finish this job now." % cost,
			"primary_cost": {"strides": cost}
		}
	restoration_jobs[plot_id]["active_stage"]["ends_at"] = current_time
	_record_history("restoration_stage_rushed", {"plot_id": plot_id, "stride_cost": cost}, current_time)
	var result := claim_restoration_stage(plot_id, current_time)
	result["primary_cost"] = {"strides": cost}
	return result

func cancel_restoration(plot_id: String, now: int = -1) -> Dictionary:
	if not restoration_jobs.has(plot_id):
		return _failure("restoration_not_found", "No restoration is active here.")
	var state: Dictionary = restoration_jobs[plot_id]
	if int(state.get("stage_index", 0)) > 0:
		return _failure("restoration_progressed", "A restoration with completed jobs cannot be cancelled.")
	var refund: Dictionary = {}
	for resource_id: String in Dictionary(state.get("material_cost", {})):
		refund[resource_id] = int(state["material_cost"][resource_id]) / 2
	_refund_materials(refund, "restoration_cancelled", _now(now))
	restoration_jobs.erase(plot_id)
	_record_history("restoration_cancelled", {"plot_id": plot_id, "refund": refund}, _now(now))
	expansion_changed.emit()
	return {"ok": true, "plot_id": plot_id, "material_refund": refund}

func record_weekly_steps(total_steps: int, requested_week_key: String = "", now: int = -1) -> Dictionary:
	var current_time := _now(now)
	var target_week := requested_week_key if not requested_week_key.is_empty() else _week_key_from_unix(current_time)
	if target_week != week_key:
		week_key = target_week
		weekly_steps = 0
		claimed_walk_milestones.clear()
		_record_history("walking_week_rolled", {"week_key": week_key}, current_time)
	var previous := weekly_steps
	weekly_steps = maxi(weekly_steps, clampi(total_steps, 0, 250000))
	var rewards: Dictionary = {}
	var reached: Array[String] = []
	for milestone: Dictionary in WEEKLY_WALK_MILESTONES:
		var milestone_id := String(milestone.get("id", ""))
		if weekly_steps < int(milestone.get("steps", 0)) or milestone_id in claimed_walk_milestones:
			continue
		claimed_walk_milestones.append(milestone_id)
		reached.append(milestone_id)
		for resource_id: String in Dictionary(milestone.get("reward", {})):
			rewards[resource_id] = int(rewards.get(resource_id, 0)) + int(milestone["reward"][resource_id])
		milestone_reached.emit(milestone_id, Dictionary(milestone.get("reward", {})).duplicate(true))
	grant_materials(rewards, "weekly_walking_milestones", "walk:%s:%d" % [week_key, weekly_steps], current_time)
	if weekly_steps != previous:
		_record_history("weekly_steps_updated", {
			"week_key": week_key,
			"previous": previous,
			"total": weekly_steps,
			"milestones": reached
		}, current_time)
		expansion_changed.emit()
	return {
		"ok": true,
		"week_key": week_key,
		"previous": previous,
		"weekly_steps": weekly_steps,
		"new_milestones": reached,
		"material_reward": rewards
	}

func get_walk_milestone_view() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for milestone: Dictionary in WEEKLY_WALK_MILESTONES:
		var view := milestone.duplicate(true)
		var milestone_id := String(view.get("id", ""))
		var required := int(view.get("steps", 0))
		view["claimed"] = milestone_id in claimed_walk_milestones
		view["reached"] = weekly_steps >= required
		view["progress"] = clampf(float(weekly_steps) / float(maxi(1, required)), 0.0, 1.0)
		result.append(view)
	return result

func get_next_walk_milestone() -> Dictionary:
	for milestone: Dictionary in get_walk_milestone_view():
		if not bool(milestone.get("claimed", false)):
			return milestone
	return {}

func record_town_action(action_id: String, now: int = -1) -> Dictionary:
	if not TOWN_ACTION_REWARDS.has(action_id):
		return _failure("unknown_action", "That town action does not award expansion supplies.")
	var definition: Dictionary = TOWN_ACTION_REWARDS[action_id]
	var next_count := int(action_counters.get(action_id, 0)) + 1
	action_counters[action_id] = next_count
	var cycle := maxi(1, int(definition.get("cycle", 1)))
	var rewards: Array = definition.get("rewards", [])
	var reward: Dictionary = {}
	if next_count % cycle == 0 and not rewards.is_empty():
		var cycle_index := (next_count / cycle - 1) % rewards.size()
		reward = Dictionary(rewards[cycle_index]).duplicate(true)
	else:
		var reward_index := (next_count - 1) % maxi(1, rewards.size())
		if reward_index < rewards.size() and action_id in ["friend_visited", "reaction_sent"]:
			reward = Dictionary(rewards[reward_index]).duplicate(true)
	var grant := grant_materials(reward, "town_action:%s" % action_id, "action:%s:%d" % [action_id, next_count], now)
	_record_history("town_action_recorded", {
		"action_id": action_id,
		"count": next_count,
		"reward": grant.get("granted", {})
	}, _now(now))
	expansion_changed.emit()
	return {
		"ok": true,
		"action_id": action_id,
		"count": next_count,
		"reward": grant.get("granted", {})
	}

func combine_permit_fragments(quantity: int = 1, now: int = -1) -> Dictionary:
	var safe_quantity := clampi(quantity, 1, 20)
	var fragment_cost := safe_quantity * 3
	if get_inventory_balance("permit_fragment") < fragment_cost:
		return {
			"ok": false,
			"reason": "not_enough_fragments",
			"message": "Three Permit Pieces make one Land Deed.",
			"required": fragment_cost,
			"current": get_inventory_balance("permit_fragment")
		}
	var spend := consume_materials({"permit_fragment": fragment_cost}, "combine_land_deed", now)
	if not bool(spend.get("ok", false)):
		return spend
	var grant := grant_materials({"land_deed": safe_quantity}, "combined_permit_fragments", "", now)
	_record_history("permit_fragments_combined", {
		"quantity": safe_quantity,
		"fragment_cost": fragment_cost
	}, _now(now))
	return {"ok": true, "deeds_created": safe_quantity, "granted": grant.get("granted", {})}

func get_expansion_progress() -> Dictionary:
	var total := StepCityPlotCatalog.PLOTS.size()
	var unlocked_count := unlocked_plots.size()
	var expansion_count := maxi(0, unlocked_count - StepCityPlotCatalog.STARTER_PLOTS.size())
	var total_expansion_count := maxi(1, total - StepCityPlotCatalog.STARTER_PLOTS.size())
	var stars := 0
	var total_stars := 0
	for plot_id: String in StepCityPlotCatalog.PLOTS:
		var value := int(StepCityPlotCatalog.PLOTS[plot_id].get("star_value", 0))
		total_stars += value
		if plot_id in unlocked_plots:
			stars += value
	return {
		"unlocked": unlocked_count,
		"total": total,
		"expansions_unlocked": expansion_count,
		"expansions_total": total_expansion_count,
		"ratio": float(expansion_count) / float(total_expansion_count),
		"stars": stars,
		"total_stars": total_stars,
		"active_surveys": active_surveys.size(),
		"active_restorations": restoration_jobs.size(),
		"weekly_steps": weekly_steps,
		"next_walk_milestone": get_next_walk_milestone()
	}

func get_recent_history(limit: int = 20) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var safe_limit := clampi(limit, 0, 100)
	var start := maxi(0, history.size() - safe_limit)
	for index in range(start, history.size()):
		result.append(Dictionary(history[index]).duplicate(true))
	result.reverse()
	return result

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	for plot_id: String in unlocked_plots:
		if not StepCityPlotCatalog.PLOTS.has(plot_id):
			errors.append("unknown unlocked plot: %s" % plot_id)
	for starter_id: String in StepCityPlotCatalog.STARTER_PLOTS:
		if starter_id not in unlocked_plots:
			errors.append("starter plot missing: %s" % starter_id)
	for resource_id: String in inventory:
		if resource_id not in MATERIAL_IDS:
			errors.append("unknown expansion material: %s" % resource_id)
		if int(inventory[resource_id]) < 0:
			errors.append("negative expansion material: %s" % resource_id)
		if int(inventory[resource_id]) > int(INVENTORY_LIMITS.get(resource_id, 999)):
			errors.append("expansion material exceeds limit: %s" % resource_id)
	for plot_id: String in active_surveys:
		if not StepCityPlotCatalog.PLOTS.has(plot_id):
			errors.append("survey references unknown plot: %s" % plot_id)
		if plot_id in unlocked_plots:
			errors.append("unlocked plot still has active survey: %s" % plot_id)
	for plot_id: String in restoration_jobs:
		if not StepCityPlotCatalog.PLOTS.has(plot_id):
			errors.append("restoration references unknown plot: %s" % plot_id)
		if plot_id in unlocked_plots:
			errors.append("unlocked plot still has restoration state: %s" % plot_id)
	return errors

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"unlocked_plots": unlocked_plots.duplicate(),
		"unlocked_at": unlocked_at.duplicate(true),
		"unlock_routes": unlock_routes.duplicate(true),
		"inventory": inventory.duplicate(true),
		"active_surveys": active_surveys.duplicate(true),
		"restoration_jobs": restoration_jobs.duplicate(true),
		"available_announcements": available_announcements.duplicate(),
		"ready_survey_announcements": ready_survey_announcements.duplicate(),
		"history": history.duplicate(true),
		"weekly_steps": weekly_steps,
		"week_key": week_key,
		"claimed_walk_milestones": claimed_walk_milestones.duplicate(),
		"action_counters": action_counters.duplicate(true),
		"lifetime_plots_unlocked": lifetime_plots_unlocked,
		"lifetime_materials_earned": lifetime_materials_earned,
		"lifetime_materials_spent": lifetime_materials_spent,
		"event_counter": _event_counter
	}

func restore(data: Dictionary, now: int = -1) -> Dictionary:
	if data.is_empty():
		initialize_default(now)
		return {"ok": true, "initialized_default": true}
	var restored_unlocked: Array[String] = []
	for value: Variant in data.get("unlocked_plots", StepCityPlotCatalog.STARTER_PLOTS):
		var plot_id := String(value)
		if StepCityPlotCatalog.PLOTS.has(plot_id) and plot_id not in restored_unlocked:
			restored_unlocked.append(plot_id)
	for starter_id: String in StepCityPlotCatalog.STARTER_PLOTS:
		if starter_id not in restored_unlocked:
			restored_unlocked.append(starter_id)
	unlocked_plots = restored_unlocked
	unlocked_at = _safe_dictionary(data.get("unlocked_at", {}))
	unlock_routes = _safe_dictionary(data.get("unlock_routes", {}))
	var current_time := _now(now)
	for plot_id: String in unlocked_plots:
		if not unlocked_at.has(plot_id):
			unlocked_at[plot_id] = current_time
		if not unlock_routes.has(plot_id):
			unlock_routes[plot_id] = "starter" if plot_id in StepCityPlotCatalog.STARTER_PLOTS else "legacy"
	inventory = STARTER_INVENTORY.duplicate(true)
	var restored_inventory := _safe_dictionary(data.get("inventory", {}))
	for resource_id: String in MATERIAL_IDS:
		inventory[resource_id] = clampi(
			int(restored_inventory.get(resource_id, inventory.get(resource_id, 0))),
			0,
			int(INVENTORY_LIMITS.get(resource_id, 999))
		)
	active_surveys = _filter_plot_dictionary(data.get("active_surveys", {}), true)
	restoration_jobs = _filter_plot_dictionary(data.get("restoration_jobs", {}), true)
	available_announcements = _filter_plot_array(data.get("available_announcements", []))
	ready_survey_announcements = _filter_plot_array(data.get("ready_survey_announcements", []))
	history.clear()
	for value: Variant in data.get("history", []):
		if value is Dictionary:
			history.append(Dictionary(value).duplicate(true))
	if history.size() > 200:
		history = history.slice(history.size() - 200, history.size())
	week_key = String(data.get("week_key", _week_key_from_unix(current_time)))
	weekly_steps = clampi(int(data.get("weekly_steps", 0)), 0, 250000)
	claimed_walk_milestones.clear()
	for value: Variant in data.get("claimed_walk_milestones", []):
		var milestone_id := String(value)
		if _walk_milestone_exists(milestone_id):
			claimed_walk_milestones.append(milestone_id)
	action_counters = _safe_dictionary(data.get("action_counters", {}))
	lifetime_plots_unlocked = maxi(0, int(data.get("lifetime_plots_unlocked", maxi(0, unlocked_plots.size() - 4))))
	lifetime_materials_earned = maxi(0, int(data.get("lifetime_materials_earned", _sum_values(inventory))))
	lifetime_materials_spent = maxi(0, int(data.get("lifetime_materials_spent", 0)))
	_event_counter = maxi(history.size(), int(data.get("event_counter", history.size())))
	var errors := validate_state()
	if not errors.is_empty():
		return {"ok": false, "reason": "invalid_expansion_state", "errors": errors}
	poll_timers(current_time)
	expansion_changed.emit()
	return {"ok": true, "schema_version": SCHEMA_VERSION}

func _unlock_plot(plot_id: String, route_id: String, now: int) -> Dictionary:
	if plot_id in unlocked_plots:
		return _failure("already_unlocked", "This parcel is already part of your town.")
	if not StepCityPlotCatalog.PLOTS.has(plot_id):
		return _failure("unknown_plot", "That parcel is not on this map.")
	unlocked_plots.append(plot_id)
	unlocked_at[plot_id] = now
	unlock_routes[plot_id] = route_id
	lifetime_plots_unlocked += 1
	active_surveys.erase(plot_id)
	restoration_jobs.erase(plot_id)
	ready_survey_announcements.erase(plot_id)
	var plot := StepCityPlotCatalog.get_plot(plot_id)
	var reward: Dictionary = plot.get("unlock_reward", {})
	var material_reward := _material_part(reward)
	grant_materials(material_reward, "plot_unlock:%s" % plot_id, "plot_reward:%s" % plot_id, now)
	_record_history("plot_unlocked", {
		"plot_id": plot_id,
		"route_id": route_id,
		"reward": reward.duplicate(true)
	}, now)
	plot_unlocked.emit(plot_id, route_id)
	expansion_changed.emit()
	return {
		"ok": true,
		"action": "plot_unlocked",
		"plot_id": plot_id,
		"route_id": route_id,
		"reward": reward.duplicate(true),
		"primary_reward": _primary_part(reward),
		"material_reward": material_reward,
		"world_grid_size": get_world_grid_size(),
		"unlocked_count": unlocked_plots.size()
	}

func _refund_materials(refund: Dictionary, reason: String, now: int) -> void:
	if refund.is_empty():
		return
	grant_materials(refund, reason, "", now)

func _material_part(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in values:
		if resource_id in MATERIAL_IDS and int(values[resource_id]) > 0:
			result[resource_id] = int(values[resource_id])
	return result

func _primary_part(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for resource_id: String in PRIMARY_RESOURCES:
		if int(values.get(resource_id, 0)) > 0:
			result[resource_id] = int(values[resource_id])
	return result

func _missing_primary(cost: Dictionary, context: Dictionary) -> Dictionary:
	var missing: Dictionary = {}
	for resource_id: String in PRIMARY_RESOURCES:
		var required := maxi(0, int(cost.get(resource_id, 0)))
		var current := maxi(0, int(context.get(resource_id, 0)))
		if current < required:
			missing[resource_id] = {
				"required": required,
				"current": current,
				"missing": required - current
			}
	return missing

func _merge_costs(first: Dictionary, second: Dictionary) -> Dictionary:
	var result := first.duplicate(true)
	for key: String in second:
		result[key] = second[key]
	return result

func _missing_message(missing: Dictionary) -> String:
	if missing.is_empty():
		return "Ready."
	var parts: Array[String] = []
	for resource_id: String in missing:
		var entry: Variant = missing[resource_id]
		var amount := int(entry.get("missing", 0)) if entry is Dictionary else int(entry)
		var resource := StepCityPlotCatalog.get_resource(resource_id)
		parts.append("%d %s" % [amount, String(resource.get("short_name", resource_id.capitalize()))])
	return "Still needed: %s." % ", ".join(parts)

func _failure(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}

func _record_history(event_type: String, payload: Dictionary, now: int) -> void:
	_event_counter += 1
	var entry := {
		"id": "expansion-event-%08d" % _event_counter,
		"type": event_type,
		"at": now,
		"payload": payload.duplicate(true)
	}
	history.append(entry)
	if history.size() > 200:
		history.pop_front()

func _history_has_idempotency_key(idempotency_key: String) -> bool:
	if idempotency_key.is_empty():
		return false
	for entry: Dictionary in history:
		var payload: Dictionary = entry.get("payload", {})
		if String(payload.get("idempotency_key", "")) == idempotency_key:
			return true
	return false

func _filter_plot_dictionary(value: Variant, exclude_unlocked: bool) -> Dictionary:
	var result: Dictionary = {}
	if not value is Dictionary:
		return result
	for plot_id: String in value:
		if not StepCityPlotCatalog.PLOTS.has(plot_id):
			continue
		if exclude_unlocked and plot_id in unlocked_plots:
			continue
		if value[plot_id] is Dictionary:
			result[plot_id] = Dictionary(value[plot_id]).duplicate(true)
	return result

func _filter_plot_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if not value is Array:
		return result
	for item: Variant in value:
		var plot_id := String(item)
		if StepCityPlotCatalog.PLOTS.has(plot_id) and plot_id not in result:
			result.append(plot_id)
	return result

func _safe_dictionary(value: Variant) -> Dictionary:
	return Dictionary(value).duplicate(true) if value is Dictionary else {}

func _walk_milestone_exists(milestone_id: String) -> bool:
	for milestone: Dictionary in WEEKLY_WALK_MILESTONES:
		if String(milestone.get("id", "")) == milestone_id:
			return true
	return false

func _sum_values(values: Dictionary) -> int:
	var total := 0
	for value: Variant in values.values():
		total += maxi(0, int(value))
	return total

func _week_key_from_unix(unix_time: int) -> String:
	var date := Time.get_date_dict_from_unix_time(unix_time)
	var year := int(date.get("year", 1970))
	var day_of_year := int(Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": int(date.get("month", 1)),
		"day": int(date.get("day", 1)),
		"hour": 12,
		"minute": 0,
		"second": 0
	}) - Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": 1,
		"day": 1,
		"hour": 12,
		"minute": 0,
		"second": 0
	})) / 86400
	var week := day_of_year / 7 + 1
	return "%04d-W%02d" % [year, week]

func _cell_key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]

func _now(value: int) -> int:
	return value if value >= 0 else int(Time.get_unix_time_from_system())

func _format_number(value: int) -> String:
	var text := str(absi(value))
	var output := ""
	while text.length() > 3:
		output = "," + text.right(3) + output
		text = text.left(text.length() - 3)
	output = text + output
	return ("-" if value < 0 else "") + output
