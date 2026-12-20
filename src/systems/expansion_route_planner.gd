class_name StepCityExpansionPlanner
extends RefCounted

## Read-only strategy service for expansion recommendations and forecasts.

const ACQUISITION_HINTS: Dictionary = {
	"coins": ["Collect passive income", "Complete a town goal", "Build a shop"],
	"strides": ["Sync today's steps", "Reach the next walking milestone", "Complete an activity delivery"],
	"land_deed": ["Combine three Permit Pieces", "Reach a weekly walking milestone", "Check the supply market"],
	"marker_stake": ["Visit a friend city", "Clear a fallen branch", "Check the supply market"],
	"mallet": ["Upgrade a building", "Clear an abandoned crate", "Check the supply market"],
	"saw": ["Reach a walking milestone", "Clear brush with a free job", "Trade tools at the market"],
	"shovel": ["Restore creek land", "Reach a walking milestone", "Trade tools at the market"],
	"permit_fragment": ["Complete town goals", "Clear thorny bushes", "Visit the supply market"],
	"neighbor_token": ["Visit friends", "Send curated reactions", "Help a neighbor's town"],
	"survey_ticket": ["Reach 52k weekly steps", "Repair a landmark", "Check the supply market"]
}

const ROUTE_WEIGHTS: Dictionary = {
	"balanced": {"currency": 1.0, "materials": 1.0, "time": 1.0, "steps": 1.0, "social": 1.0},
	"fast": {"currency": 0.8, "materials": 0.8, "time": 2.2, "steps": 0.7, "social": 0.7},
	"active": {"currency": 1.2, "materials": 1.0, "time": 0.8, "steps": 2.3, "social": 0.6},
	"social": {"currency": 1.1, "materials": 0.8, "time": 0.9, "steps": 0.6, "social": 2.3},
	"economical": {"currency": 2.2, "materials": 1.7, "time": 0.5, "steps": 1.0, "social": 1.0},
	"restorer": {"currency": 1.0, "materials": 1.4, "time": 0.7, "steps": 0.7, "social": 0.7}
}

func recommend_next_plot(expansion: StepCityPlotExpansion, context: Dictionary, preference: String = "balanced") -> Dictionary:
	if expansion == null:
		return {}
	var candidates: Array[Dictionary] = []
	for plot_id: String in expansion.available_plot_ids(context, false):
		var plan := plan_plot(plot_id, expansion, context, preference)
		if not plan.is_empty():
			candidates.append(plan)
	if candidates.is_empty():
		return _next_locked_plot(expansion, context)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("score", -9999.0)) > float(b.get("score", -9999.0))
	)
	var best: Dictionary = candidates[0].duplicate(true)
	best["alternatives"] = candidates.slice(1, mini(4, candidates.size()))
	return best

func plan_plot(plot_id: String, expansion: StepCityPlotExpansion, context: Dictionary, preference: String = "balanced") -> Dictionary:
	var plot := expansion.get_plot_view(plot_id, context)
	if plot.is_empty():
		return {}
	var routes: Array[Dictionary] = []
	for route: Dictionary in plot.get("routes_view", []):
		routes.append(score_route(plot_id, route, expansion, context, preference))
	routes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("score", -9999.0)) > float(b.get("score", -9999.0))
	)
	var best_route: Dictionary = routes[0] if not routes.is_empty() else {}
	var plot_score := _plot_value_score(plot, context) + float(best_route.get("score", -100.0)) * 0.35
	return {
		"plot_id": plot_id,
		"plot": plot,
		"score": plot_score,
		"recommended_route": best_route,
		"route_rankings": routes,
		"reason": _plot_reason(plot, best_route),
		"preference": preference
	}

func score_route(plot_id: String, route: Dictionary, expansion: StepCityPlotExpansion, context: Dictionary, preference: String) -> Dictionary:
	var route_id := String(route.get("id", ""))
	var cost: Dictionary = route.get("cost", {})
	var evaluation: Dictionary = route.get("evaluation", {})
	var weights: Dictionary = ROUTE_WEIGHTS.get(preference, ROUTE_WEIGHTS["balanced"])
	var score := 100.0
	var primary_cost_score := 0.0
	var material_cost_score := 0.0
	var missing_score := 0.0
	for resource_id: String in cost:
		var amount := float(cost[resource_id])
		if resource_id == "coins":
			primary_cost_score += amount / maxf(100.0, float(context.get("coins", 0)) + 100.0) * 30.0
		elif resource_id == "strides":
			primary_cost_score += amount / maxf(20.0, float(context.get("strides", 0)) + 20.0) * 25.0
		else:
			var balance := expansion.get_inventory_balance(resource_id)
			material_cost_score += amount / maxf(1.0, float(balance + 1)) * 12.0
	var missing := _combined_missing(evaluation)
	for resource_id: String in missing:
		var entry: Dictionary = missing[resource_id]
		missing_score += float(entry.get("missing", 0)) * (16.0 if resource_id not in ["coins", "strides"] else 0.08)
	score -= primary_cost_score * float(weights.get("currency", 1.0))
	score -= material_cost_score * float(weights.get("materials", 1.0))
	score -= missing_score
	var duration := int(route.get("duration_seconds", 0))
	if duration > 0:
		score -= log(1.0 + float(duration) / 60.0) * 4.0 * float(weights.get("time", 1.0))
	match route_id:
		"movement":
			var required_steps := int(route.get("weekly_steps", 0))
			var current_steps := int(context.get("weekly_steps", expansion.weekly_steps))
			var completion := clampf(float(current_steps) / float(maxi(1, required_steps)), 0.0, 1.0)
			score += 25.0 * completion * float(weights.get("steps", 1.0))
		"neighbors":
			var required_visits := int(route.get("friend_visits", 0))
			var visits := int(context.get("friend_visits", 0))
			var completion := clampf(float(visits) / float(maxi(1, required_visits)), 0.0, 1.0)
			score += 25.0 * completion * float(weights.get("social", 1.0))
		"restoration":
			score += 12.0 if preference == "restorer" else 3.0
		"survey":
			score += 18.0 if preference == "fast" and duration <= 900 else 2.0
		"supplies":
			score += 8.0 if bool(evaluation.get("ok", false)) else 0.0
	if bool(evaluation.get("ok", false)):
		score += 30.0
	return {
		"plot_id": plot_id,
		"route_id": route_id,
		"name": route.get("name", route_id.capitalize()),
		"icon": route.get("icon", route_id),
		"score": score,
		"ready": bool(evaluation.get("ok", false)),
		"evaluation": evaluation.duplicate(true),
		"cost": cost.duplicate(true),
		"missing": missing,
		"acquisition_plan": build_acquisition_plan(missing),
		"estimated_wait_seconds": estimate_wait_seconds(route, expansion, context),
		"summary": _route_summary(route_id, evaluation, missing)
	}

func build_acquisition_plan(missing: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for resource_id: String in missing:
		var entry: Dictionary = missing[resource_id]
		var resource := StepCityPlotCatalog.get_resource(resource_id)
		result.append({
			"resource_id": resource_id,
			"name": resource.get("name", resource_id.capitalize()),
			"icon": resource.get("icon", resource_id),
			"missing": int(entry.get("missing", 0)),
			"required": int(entry.get("required", 0)),
			"current": int(entry.get("current", 0)),
			"hints": Array(ACQUISITION_HINTS.get(resource_id, ["Complete town activities"])).duplicate()
		})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("missing", 0)) > int(b.get("missing", 0))
	)
	return result

func estimate_wait_seconds(route: Dictionary, expansion: StepCityPlotExpansion, context: Dictionary) -> int:
	var route_id := String(route.get("id", ""))
	var base_duration := int(route.get("duration_seconds", 0))
	if route_id == "movement":
		var missing_steps := maxi(0, int(route.get("weekly_steps", 0)) - int(context.get("weekly_steps", expansion.weekly_steps)))
		var daily_pace := maxi(1000, int(context.get("average_daily_steps", 6500)))
		return int(ceil(float(missing_steps) / float(daily_pace)) * 86400.0)
	if route_id == "neighbors":
		var missing_visits := maxi(0, int(route.get("friend_visits", 0)) - int(context.get("friend_visits", 0)))
		return missing_visits * 300
	if route_id == "restoration":
		var job_set := StepCityPlotCatalog.get_job_set(String(route.get("job_set", "")))
		var total := 0
		for stage: Dictionary in job_set.get("stages", []):
			total += int(stage.get("duration_seconds", 0))
		return total
	return base_duration

func expansion_path_to(target_plot_id: String, unlocked_plot_ids: Array[String]) -> Array[String]:
	if not StepCityPlotCatalog.PLOTS.has(target_plot_id):
		return []
	if target_plot_id in unlocked_plot_ids:
		return [target_plot_id]
	var queue: Array[Dictionary] = []
	var visited: Dictionary = {}
	for plot_id: String in unlocked_plot_ids:
		queue.append({"plot_id": plot_id, "path": []})
		visited[plot_id] = true
	while not queue.is_empty():
		var current: Dictionary = queue.pop_front()
		var current_id := String(current.get("plot_id", ""))
		var path: Array = current.get("path", [])
		for neighbor_id: String in StepCityPlotCatalog.adjacent_plot_ids(current_id):
			if visited.has(neighbor_id):
				continue
			visited[neighbor_id] = true
			var next_path: Array[String] = []
			for value: Variant in path:
				next_path.append(String(value))
			next_path.append(neighbor_id)
			if neighbor_id == target_plot_id:
				return next_path
			queue.append({"plot_id": neighbor_id, "path": next_path})
	return []

func compare_plots(plot_ids: Array[String], expansion: StepCityPlotExpansion, context: Dictionary, preference: String = "balanced") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for plot_id: String in plot_ids:
		var plan := plan_plot(plot_id, expansion, context, preference)
		if not plan.is_empty():
			result.append(plan)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("score", 0.0)) > float(b.get("score", 0.0))
	)
	for index in result.size():
		result[index]["rank"] = index + 1
	return result

func forecast_valley(expansion: StepCityPlotExpansion, context: Dictionary, preference: String = "balanced") -> Dictionary:
	var remaining: Array[String] = []
	for plot_id: String in StepCityPlotCatalog.get_plot_ids():
		if not expansion.is_plot_unlocked(plot_id):
			remaining.append(plot_id)
	var total_coin_cost := 0
	var total_stride_cost := 0
	var total_wait := 0
	var recommendations: Array[Dictionary] = []
	for plot_id: String in remaining:
		var plan := plan_plot(plot_id, expansion, context, preference)
		var route: Dictionary = plan.get("recommended_route", {})
		var cost: Dictionary = route.get("cost", {})
		total_coin_cost += int(cost.get("coins", 0))
		total_stride_cost += int(cost.get("strides", 0))
		total_wait += int(route.get("estimated_wait_seconds", 0))
		recommendations.append({"plot_id": plot_id, "route_id": route.get("route_id", ""), "score": plan.get("score", 0.0)})
	return {
		"remaining_plots": remaining.size(),
		"estimated_coin_cost": total_coin_cost,
		"estimated_stride_cost": total_stride_cost,
		"estimated_wait_seconds": total_wait,
		"preference": preference,
		"recommendations": recommendations
	}

func _next_locked_plot(expansion: StepCityPlotExpansion, context: Dictionary) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for plot_id: String in StepCityPlotCatalog.get_plot_ids():
		if expansion.is_plot_unlocked(plot_id):
			continue
		var plot := expansion.get_plot_view(plot_id, context)
		var level_gap := maxi(0, int(plot.get("required_level", 1)) - int(context.get("level", 1)))
		var path := expansion_path_to(plot_id, expansion.unlocked_plots)
		candidates.append({"plot_id": plot_id, "plot": plot, "level_gap": level_gap, "path": path, "score": -float(level_gap * 20 + path.size() * 5)})
	if candidates.is_empty():
		return {"complete": true, "reason": "Every launch parcel is unlocked."}
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var result: Dictionary = candidates[0]
	result["reason"] = "Reach level %d or restore the next parcel on this path." % int(result.get("plot", {}).get("required_level", 1))
	return result

func _plot_value_score(plot: Dictionary, context: Dictionary) -> float:
	var difficulty := float(plot.get("difficulty", 1))
	var stars := float(plot.get("star_value", 0))
	var reward: Dictionary = plot.get("unlock_reward", {})
	var reward_score := float(reward.get("coins", 0)) * 0.02 + float(reward.get("city_xp", 0)) * 0.15 + float(reward.get("gems", 0)) * 8.0
	var feature_bonus := 8.0 if not String(plot.get("feature", "")).is_empty() else 0.0
	var level_fit := 12.0 if int(context.get("level", 1)) >= int(plot.get("required_level", 1)) else -25.0
	return stars * 7.0 + reward_score + feature_bonus + level_fit - difficulty * 2.0

func _combined_missing(evaluation: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: String in ["missing_primary", "missing_materials"]:
		var values: Variant = evaluation.get(key, {})
		if values is Dictionary:
			for resource_id: String in values:
				result[resource_id] = values[resource_id]
	return result

func _plot_reason(plot: Dictionary, route: Dictionary) -> String:
	if route.is_empty():
		return "Explore this parcel when its requirements are met."
	var feature := String(plot.get("feature", "new landmark"))
	var route_name := String(route.get("name", "recommended route"))
	return "%s adds %s, and %s best matches your current resources." % [String(plot.get("name", "This parcel")), feature, route_name]

func _route_summary(route_id: String, evaluation: Dictionary, missing: Dictionary) -> String:
	if bool(evaluation.get("ok", false)):
		return "Ready now"
	if not missing.is_empty():
		return "%d resource types still needed" % missing.size()
	match route_id:
		"movement": return "Keep walking toward the weekly goal"
		"neighbors": return "Visit more friends to earn the permit"
		"restoration": return "Complete the land restoration jobs"
		"survey": return "Commission a timed boundary survey"
	return String(evaluation.get("message", "Requirements not met"))
