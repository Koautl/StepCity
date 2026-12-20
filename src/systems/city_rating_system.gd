class_name StepCityRatingSystem
extends RefCounted

## Calculates a transparent five-star city score from building composition,
## upgrades, layout, decoration, civic services, activity, and congestion.
## Every category includes actionable recommendations for the player.

signal rating_changed(previous: float, current: float, breakdown: Dictionary)
signal star_threshold_reached(stars: int)
signal state_changed()

const SCHEMA_VERSION := 1
const MAX_RATING := 5.0
const CATEGORY_WEIGHTS: Dictionary = {
	"population": 0.20,
	"prosperity": 0.18,
	"beauty": 0.18,
	"community": 0.16,
	"variety": 0.12,
	"activity": 0.10,
	"planning": 0.06
}

var current_rating := 0.0
var best_rating := 0.0
var highest_star_threshold := 0
var last_breakdown: Dictionary = {}
var last_calculated_at := 0
var calculation_history: Array[Dictionary] = []

func calculate(buildings: Array[Dictionary], context: Dictionary = {}) -> Dictionary:
	var previous := current_rating
	var stats := _collect_building_stats(buildings)
	var category_scores := {
		"population": _population_score(stats, context),
		"prosperity": _prosperity_score(stats, context),
		"beauty": _beauty_score(stats, context),
		"community": _community_score(stats, context),
		"variety": _variety_score(stats, context),
		"activity": _activity_score(stats, context),
		"planning": _planning_score(buildings, stats, context)
	}
	var weighted_total := 0.0
	for category: String in CATEGORY_WEIGHTS:
		weighted_total += float(category_scores.get(category, 0.0)) * float(CATEGORY_WEIGHTS[category])
	current_rating = snappedf(clampf(weighted_total * MAX_RATING, 0.0, MAX_RATING), 0.1)
	best_rating = maxf(best_rating, current_rating)
	last_calculated_at = int(Time.get_unix_time_from_system())
	last_breakdown = {
		"rating": current_rating,
		"best_rating": best_rating,
		"categories": category_scores,
		"weights": CATEGORY_WEIGHTS.duplicate(true),
		"stats": stats,
		"recommendations": _make_recommendations(category_scores, stats),
		"calculated_at": last_calculated_at
	}
	calculation_history.append({"rating": current_rating, "calculated_at": last_calculated_at})
	while calculation_history.size() > 30:
		calculation_history.pop_front()
	var current_stars := int(floor(current_rating))
	if current_stars > highest_star_threshold:
		for stars: int in range(highest_star_threshold + 1, current_stars + 1):
			star_threshold_reached.emit(stars)
		highest_star_threshold = current_stars
	if not is_equal_approx(previous, current_rating):
		rating_changed.emit(previous, current_rating, last_breakdown.duplicate(true))
	state_changed.emit()
	return last_breakdown.duplicate(true)

func _collect_building_stats(buildings: Array[Dictionary]) -> Dictionary:
	var stats := {
		"total": 0, "levels": 0, "population": 0, "income_per_hour": 0,
		"beauty": 0, "community": 0, "production": 0, "nature": 0,
		"decorations": 0, "homes": 0, "shops": 0, "civic": 0,
		"categories": {}, "catalog_ids": {}, "occupied_tiles": 0,
		"maxed_buildings": 0, "collectible_buildings": 0
	}
	for building: Dictionary in buildings:
		if bool(building.get("temporary", false)):
			continue
		var catalog_id := String(building.get("catalog_id", building.get("type", "")))
		var content_id := _resolve_catalog_id(catalog_id)
		var definition := StepCityContentCatalog.get_building(content_id)
		var level := maxi(1, int(building.get("level", 1)))
		var category := String(definition.get("category", _legacy_category(catalog_id)))
		var size_data: Array = definition.get("size", [1, 1])
		stats["total"] = int(stats["total"]) + 1
		stats["levels"] = int(stats["levels"]) + level
		stats["occupied_tiles"] = int(stats["occupied_tiles"]) + int(size_data[0]) * int(size_data[1])
		stats["categories"][category] = int(stats["categories"].get(category, 0)) + 1
		stats["catalog_ids"][content_id] = int(stats["catalog_ids"].get(content_id, 0)) + 1
		match category:
			"Homes":
				stats["homes"] = int(stats["homes"]) + 1
				stats["population"] = int(stats["population"]) + 4 + level * 2
			"Shops":
				stats["shops"] = int(stats["shops"]) + 1
				stats["income_per_hour"] = int(stats["income_per_hour"]) + _definition_income(definition, level)
			"Civic":
				stats["civic"] = int(stats["civic"]) + 1
				stats["community"] = int(stats["community"]) + 8 + level * 3
			"Nature":
				stats["nature"] = int(stats["nature"]) + 1
				stats["beauty"] = int(stats["beauty"]) + 5 + level * 2
			"Decorations":
				stats["decorations"] = int(stats["decorations"]) + 1
				stats["beauty"] = int(stats["beauty"]) + 3 + level
			"Production":
				stats["production"] = int(stats["production"]) + 1
				stats["income_per_hour"] = int(stats["income_per_hour"]) + 12 * level
			"Landmarks":
				stats["beauty"] = int(stats["beauty"]) + 16 + level * 4
				stats["community"] = int(stats["community"]) + 12 + level * 3
		if level >= int(definition.get("max_level", 5)):
			stats["maxed_buildings"] = int(stats["maxed_buildings"]) + 1
		if _definition_income(definition, level) > 0:
			stats["collectible_buildings"] = int(stats["collectible_buildings"]) + 1
	return stats

func _population_score(stats: Dictionary, context: Dictionary) -> float:
	var level := maxi(1, int(context.get("player_level", 1)))
	var target := 12 + level * 8
	return _soft_cap(float(stats["population"]), float(target))

func _prosperity_score(stats: Dictionary, context: Dictionary) -> float:
	var level := maxi(1, int(context.get("player_level", 1)))
	var income_target := 60.0 + level * 28.0
	var income_score := _soft_cap(float(stats["income_per_hour"]), income_target)
	var production_target := maxi(1, level / 4)
	var production_score := _soft_cap(float(stats["production"]), float(production_target))
	return income_score * 0.72 + production_score * 0.28

func _beauty_score(stats: Dictionary, context: Dictionary) -> float:
	var total := maxi(1, int(stats["total"]))
	var beauty_density := float(stats["beauty"]) / float(total)
	var base := _soft_cap(beauty_density, 4.5)
	var nature_ratio := float(stats["nature"] + stats["decorations"]) / float(total)
	var mix_bonus := clampf(nature_ratio / 0.28, 0.0, 1.0)
	return base * 0.65 + mix_bonus * 0.35

func _community_score(stats: Dictionary, context: Dictionary) -> float:
	var population := maxi(1, int(stats["population"]))
	var service_ratio := float(stats["community"]) / float(population)
	var civic_variety := mini(1.0, float(stats["civic"]) / 3.0)
	var happiness := clampf(float(context.get("happiness", 50)) / 100.0, 0.0, 1.0)
	return clampf(service_ratio / 0.45, 0.0, 1.0) * 0.45 + civic_variety * 0.25 + happiness * 0.30

func _variety_score(stats: Dictionary, context: Dictionary) -> float:
	var category_count := int(stats["categories"].size())
	var unique_buildings := int(stats["catalog_ids"].size())
	var category_score := minf(1.0, float(category_count) / 6.0)
	var unique_target := maxi(5, int(context.get("player_level", 1)) + 4)
	var unique_score := minf(1.0, float(unique_buildings) / float(unique_target))
	return category_score * 0.55 + unique_score * 0.45

func _activity_score(stats: Dictionary, context: Dictionary) -> float:
	var active_days := clampf(float(context.get("active_days_week", 0)) / 5.0, 0.0, 1.0)
	var recent_steps := clampf(float(context.get("steps_week", 0)) / 35000.0, 0.0, 1.0)
	var collection := clampf(float(context.get("collections_week", 0)) / 12.0, 0.0, 1.0)
	return active_days * 0.45 + recent_steps * 0.35 + collection * 0.20

func _planning_score(buildings: Array[Dictionary], stats: Dictionary, context: Dictionary) -> float:
	if buildings.is_empty():
		return 0.0
	var positions: Dictionary = {}
	var overlaps := 0
	var connected := 0
	for building: Dictionary in buildings:
		var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
		var key := "%d:%d" % [position.x, position.y]
		if positions.has(key):
			overlaps += 1
		positions[key] = true
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var neighbor := position + direction
			if positions.has("%d:%d" % [neighbor.x, neighbor.y]):
				connected += 1
	var no_overlap_score := 1.0 - minf(1.0, float(overlaps) / 3.0)
	var connection_score := minf(1.0, float(connected) / float(maxi(1, buildings.size() / 2)))
	var empty_space_ratio := clampf(float(context.get("empty_tile_ratio", 0.25)), 0.0, 1.0)
	var breathing_room := 1.0 - absf(empty_space_ratio - 0.25) / 0.25
	return no_overlap_score * 0.55 + connection_score * 0.25 + clampf(breathing_room, 0.0, 1.0) * 0.20

func _make_recommendations(scores: Dictionary, stats: Dictionary) -> Array[Dictionary]:
	var recommendations: Array[Dictionary] = []
	var sorted_categories: Array[String] = []
	for category: String in scores:
		sorted_categories.append(category)
	sorted_categories.sort_custom(func(a: String, b: String) -> bool: return float(scores[a]) < float(scores[b]))
	for category: String in sorted_categories.slice(0, 3):
		var item := {"category": category, "score": float(scores[category]), "title": "", "action": ""}
		match category:
			"population":
				item["title"] = "Welcome more residents"
				item["action"] = "Build or upgrade homes."
			"prosperity":
				item["title"] = "Grow the local economy"
				item["action"] = "Add shops or production buildings."
			"beauty":
				item["title"] = "Bring the city to life"
				item["action"] = "Place parks, trees, and decorations."
			"community":
				item["title"] = "Support your residents"
				item["action"] = "Build civic services and community spaces."
			"variety":
				item["title"] = "Try something new"
				item["action"] = "Add a building type you do not own yet."
			"activity":
				item["title"] = "Keep moving"
				item["action"] = "Record activity and check in through the week."
			"planning":
				item["title"] = "Refine the layout"
				item["action"] = "Group related buildings with room for paths."
		recommendations.append(item)
	return recommendations

func _soft_cap(value: float, target: float) -> float:
	if value <= 0.0 or target <= 0.0:
		return 0.0
	var ratio := value / target
	return clampf(1.0 - exp(-2.2 * ratio), 0.0, 1.0)

func _definition_income(definition: Dictionary, level: int) -> int:
	var income: Dictionary = definition.get("income", {})
	var base := int(income.get("amount", 0))
	return int(round(base * (1.0 + 0.28 * float(maxi(0, level - 1)))))

func _resolve_catalog_id(legacy_id: String) -> String:
	const ALIASES: Dictionary = {
		"city_hall": "city_hall", "cottage": "sunny_cottage", "townhouse": "canal_house",
		"bakery": "corner_bakery", "bookshop": "little_bookshop", "community_center": "community_center",
		"pocket_park": "pocket_park", "tree": "maple_tree", "flower_bed": "flower_bed",
		"fountain": "town_fountain", "bench": "park_bench"
	}
	return String(ALIASES.get(legacy_id, legacy_id))

func _legacy_category(catalog_id: String) -> String:
	if catalog_id in ["cottage", "townhouse"]: return "Homes"
	if catalog_id in ["bakery", "bookshop"]: return "Shops"
	if catalog_id in ["city_hall", "community_center"]: return "Civic"
	if catalog_id in ["pocket_park", "tree", "flower_bed"]: return "Nature"
	return "Decorations"

func get_rating_label() -> String:
	if current_rating < 1.0: return "A New Beginning"
	if current_rating < 2.0: return "Growing Village"
	if current_rating < 3.0: return "Cozy Township"
	if current_rating < 4.0: return "Thriving City"
	if current_rating < 5.0: return "Radiant Metropolis"
	return "Legendary StepCity"

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"current_rating": current_rating,
		"best_rating": best_rating,
		"highest_star_threshold": highest_star_threshold,
		"last_breakdown": last_breakdown.duplicate(true),
		"last_calculated_at": last_calculated_at,
		"calculation_history": calculation_history.duplicate(true)
	}

func restore(data: Dictionary) -> Dictionary:
	if int(data.get("schema_version", 1)) > SCHEMA_VERSION:
		return {"ok": false, "reason": "unsupported_schema"}
	current_rating = clampf(float(data.get("current_rating", 0.0)), 0.0, MAX_RATING)
	best_rating = clampf(maxf(current_rating, float(data.get("best_rating", current_rating))), 0.0, MAX_RATING)
	highest_star_threshold = clampi(int(data.get("highest_star_threshold", int(floor(best_rating)))), 0, 5)
	last_breakdown = data.get("last_breakdown", {}).duplicate(true) if data.get("last_breakdown", {}) is Dictionary else {}
	last_calculated_at = maxi(0, int(data.get("last_calculated_at", 0)))
	calculation_history = data.get("calculation_history", []).duplicate(true) if data.get("calculation_history", []) is Array else []
	state_changed.emit()
	return {"ok": true}
