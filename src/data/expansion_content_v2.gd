class_name StepCityExpansionContent
extends RefCounted

## Secondary content catalog for life after a parcel is unlocked.

const OBSTACLES: Dictionary = {
	"grass_clump": {
		"name": "Tall Grass",
		"family": "brush",
		"icon": "flower",
		"weight": 18,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 20,
		"clear_cost": {},
		"reward": {"coins": 8},
		"colors": ["#6E9E50", "#8BBE62", "#A7D476"],
		"min_mastery": 0
	},
	"wildflower_patch": {
		"name": "Wildflower Patch",
		"family": "brush",
		"icon": "flower",
		"weight": 13,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 30,
		"clear_cost": {},
		"reward": {"coins": 10, "city_xp": 3},
		"colors": ["#F48EB2", "#FFE16A", "#9A85DF"],
		"min_mastery": 0
	},
	"thorny_bush": {
		"name": "Thorny Bush",
		"family": "brush",
		"icon": "saw",
		"weight": 12,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 90,
		"clear_cost": {"saw": 1},
		"reward": {"coins": 18, "permit_fragment": 1},
		"colors": ["#3F7448", "#548C55", "#6AA365"],
		"min_mastery": 0
	},
	"berry_bramble": {
		"name": "Berry Bramble",
		"family": "brush",
		"icon": "saw",
		"weight": 10,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 120,
		"clear_cost": {"saw": 1},
		"reward": {"coins": 22, "food": 3},
		"colors": ["#476F45", "#7755A1", "#A879C6"],
		"min_mastery": 1
	},
	"fallen_branch": {
		"name": "Fallen Branch",
		"family": "wood",
		"icon": "saw",
		"weight": 13,
		"footprint": Vector2i(2, 1),
		"clear_seconds": 180,
		"clear_cost": {"saw": 1},
		"reward": {"coins": 25, "marker_stake": 1},
		"colors": ["#7B5336", "#9B6A43", "#C18A59"],
		"min_mastery": 0
	},
	"old_stump": {
		"name": "Old Stump",
		"family": "wood",
		"icon": "saw",
		"weight": 9,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 300,
		"clear_cost": {"saw": 2, "shovel": 1},
		"reward": {"coins": 42, "land_deed": 1},
		"colors": ["#6F4B33", "#8D6242", "#B07D53"],
		"min_mastery": 1
	},
	"windfallen_tree": {
		"name": "Windfallen Tree",
		"family": "wood",
		"icon": "saw",
		"weight": 6,
		"footprint": Vector2i(3, 1),
		"clear_seconds": 600,
		"clear_cost": {"saw": 3, "marker_stake": 1},
		"reward": {"coins": 75, "mallet": 1, "city_xp": 15},
		"colors": ["#64462F", "#815A3A", "#A8794F"],
		"min_mastery": 2
	},
	"mossy_log": {
		"name": "Mossy Log",
		"family": "wood",
		"icon": "saw",
		"weight": 8,
		"footprint": Vector2i(2, 1),
		"clear_seconds": 240,
		"clear_cost": {"saw": 1},
		"reward": {"coins": 30, "permit_fragment": 1},
		"colors": ["#567249", "#778A55", "#9CAA6A"],
		"min_mastery": 1
	},
	"loose_stones": {
		"name": "Loose Stones",
		"family": "stone",
		"icon": "shovel",
		"weight": 14,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 75,
		"clear_cost": {"shovel": 1},
		"reward": {"coins": 16, "city_xp": 4},
		"colors": ["#80908A", "#A2AEA7", "#C0C7BF"],
		"min_mastery": 0
	},
	"boulder": {
		"name": "Field Boulder",
		"family": "stone",
		"icon": "mallet",
		"weight": 8,
		"footprint": Vector2i(2, 2),
		"clear_seconds": 480,
		"clear_cost": {"mallet": 2, "shovel": 1},
		"reward": {"coins": 65, "marker_stake": 1, "city_xp": 12},
		"colors": ["#74817E", "#95A19C", "#BCC4BE"],
		"min_mastery": 1
	},
	"granite_outcrop": {
		"name": "Granite Outcrop",
		"family": "stone",
		"icon": "mallet",
		"weight": 4,
		"footprint": Vector2i(2, 2),
		"clear_seconds": 900,
		"clear_cost": {"mallet": 3, "shovel": 2},
		"reward": {"coins": 120, "land_deed": 1, "city_xp": 25},
		"colors": ["#626E70", "#899396", "#ADB5B5"],
		"min_mastery": 3
	},
	"broken_wall": {
		"name": "Broken Garden Wall",
		"family": "ruin",
		"icon": "wall",
		"weight": 6,
		"footprint": Vector2i(2, 1),
		"clear_seconds": 420,
		"clear_cost": {"mallet": 2},
		"reward": {"coins": 54, "permit_fragment": 2},
		"colors": ["#A3977F", "#C1B69F", "#D9CFB9"],
		"min_mastery": 2
	},
	"abandoned_crates": {
		"name": "Abandoned Crates",
		"family": "ruin",
		"icon": "crate",
		"weight": 8,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 120,
		"clear_cost": {"mallet": 1},
		"reward": {"coins": 28, "marker_stake": 1},
		"colors": ["#8D623D", "#B27B4C", "#D4A36E"],
		"min_mastery": 0
	},
	"old_cart": {
		"name": "Old Handcart",
		"family": "ruin",
		"icon": "mallet",
		"weight": 5,
		"footprint": Vector2i(2, 1),
		"clear_seconds": 360,
		"clear_cost": {"mallet": 2, "saw": 1},
		"reward": {"coins": 70, "survey_ticket": 1},
		"colors": ["#795338", "#996C45", "#BE8D5B"],
		"min_mastery": 2
	},
	"silted_ditch": {
		"name": "Silted Ditch",
		"family": "water",
		"icon": "shovel",
		"weight": 9,
		"footprint": Vector2i(2, 1),
		"clear_seconds": 240,
		"clear_cost": {"shovel": 2},
		"reward": {"coins": 38, "permit_fragment": 1},
		"colors": ["#5B8D78", "#79A98F", "#9CC5A9"],
		"min_mastery": 1
	},
	"reed_cluster": {
		"name": "Reed Cluster",
		"family": "water",
		"icon": "shovel",
		"weight": 13,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 90,
		"clear_cost": {"shovel": 1},
		"reward": {"coins": 20, "food": 2},
		"colors": ["#718B4E", "#91A95F", "#B2C776"],
		"min_mastery": 0
	},
	"driftwood_pile": {
		"name": "Driftwood Pile",
		"family": "water",
		"icon": "saw",
		"weight": 7,
		"footprint": Vector2i(2, 1),
		"clear_seconds": 300,
		"clear_cost": {"saw": 2, "shovel": 1},
		"reward": {"coins": 58, "mallet": 1},
		"colors": ["#7D644B", "#A08363", "#C1A47E"],
		"min_mastery": 2
	},
	"muddy_pool": {
		"name": "Muddy Pool",
		"family": "water",
		"icon": "shovel",
		"weight": 6,
		"footprint": Vector2i(2, 2),
		"clear_seconds": 540,
		"clear_cost": {"shovel": 3, "marker_stake": 1},
		"reward": {"coins": 90, "land_deed": 1},
		"colors": ["#6D8063", "#899A76", "#A7B78C"],
		"min_mastery": 3
	},
	"fox_den": {
		"name": "Empty Fox Den",
		"family": "wildlife",
		"icon": "heart",
		"weight": 4,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 720,
		"clear_cost": {"marker_stake": 2},
		"reward": {"coins": 80, "survey_ticket": 1, "city_xp": 20},
		"colors": ["#9A6841", "#C18553", "#E3AE72"],
		"min_mastery": 3
	},
	"beehive_stump": {
		"name": "Old Beehive Stump",
		"family": "wildlife",
		"icon": "sun",
		"weight": 5,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 600,
		"clear_cost": {"saw": 1, "marker_stake": 2},
		"reward": {"coins": 70, "food": 6, "permit_fragment": 1},
		"colors": ["#8C603E", "#D5A63F", "#F1CA54"],
		"min_mastery": 2
	},
	"rare_fossil": {
		"name": "Rare Fossil Stone",
		"family": "treasure",
		"icon": "star",
		"weight": 1,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 1800,
		"clear_cost": {"shovel": 3, "mallet": 2},
		"reward": {"coins": 250, "land_deed": 2, "city_xp": 60},
		"colors": ["#B59C70", "#D8C18D", "#F0DDAA"],
		"min_mastery": 4
	},
	"buried_supply_box": {
		"name": "Buried Supply Box",
		"family": "treasure",
		"icon": "gift",
		"weight": 2,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 1200,
		"clear_cost": {"shovel": 2},
		"reward": {"land_deed": 1, "marker_stake": 2, "mallet": 1, "saw": 1},
		"colors": ["#7D5B3B", "#B18450", "#E0B875"],
		"min_mastery": 3
	},
	"survey_monument": {
		"name": "Forgotten Survey Marker",
		"family": "treasure",
		"icon": "compass",
		"weight": 2,
		"footprint": Vector2i(1, 1),
		"clear_seconds": 900,
		"clear_cost": {"shovel": 1, "mallet": 1},
		"reward": {"survey_ticket": 2, "permit_fragment": 2},
		"colors": ["#788887", "#A5B2AE", "#D2D8D2"],
		"min_mastery": 2
	}
}

const BIOME_OBSTACLE_WEIGHTS: Dictionary = {
	"village": {"grass_clump": 20, "wildflower_patch": 18, "abandoned_crates": 8, "loose_stones": 8, "thorny_bush": 6},
	"sunflower": {"grass_clump": 16, "wildflower_patch": 20, "thorny_bush": 8, "fallen_branch": 6, "abandoned_crates": 5, "beehive_stump": 2},
	"orchard": {"fallen_branch": 18, "old_stump": 10, "mossy_log": 12, "berry_bramble": 14, "thorny_bush": 9, "beehive_stump": 4},
	"creek": {"reed_cluster": 18, "silted_ditch": 14, "driftwood_pile": 11, "muddy_pool": 6, "loose_stones": 10, "fallen_branch": 6},
	"pine": {"fallen_branch": 15, "windfallen_tree": 8, "old_stump": 10, "mossy_log": 14, "boulder": 9, "granite_outcrop": 4, "fox_den": 2},
	"market": {"abandoned_crates": 16, "old_cart": 8, "driftwood_pile": 10, "reed_cluster": 12, "broken_wall": 6, "loose_stones": 8},
	"garden": {"wildflower_patch": 16, "thorny_bush": 14, "broken_wall": 10, "loose_stones": 8, "old_stump": 5, "rare_fossil": 1},
	"meadow": {"grass_clump": 20, "wildflower_patch": 20, "berry_bramble": 9, "thorny_bush": 8, "beehive_stump": 4, "fox_den": 2},
	"lakeside": {"reed_cluster": 14, "driftwood_pile": 13, "boulder": 10, "granite_outcrop": 5, "muddy_pool": 8, "survey_monument": 2, "buried_supply_box": 1}
}

const LANDMARKS: Dictionary = {
	"pinewatch_corner": {"id": "lookout_pine", "name": "Pinewatch Lookout", "icon": "pine", "repair_cost": {"saw": 2, "mallet": 2, "coins": 600}, "repair_seconds": 3600, "reward": {"city_xp": 80, "survey_ticket": 1}, "bonus": {"survey_time_multiplier": 0.92}},
	"sunrise_acres": {"id": "sunwheel", "name": "Sunwheel Mill", "icon": "sun", "repair_cost": {"mallet": 1, "coins": 180}, "repair_seconds": 180, "reward": {"city_xp": 30, "permit_fragment": 1}, "bonus": {"coin_income_multiplier": 1.02}},
	"appleblossom_row": {"id": "heritage_tree", "name": "Heritage Apple Tree", "icon": "tree", "repair_cost": {"saw": 1, "shovel": 1, "coins": 300}, "repair_seconds": 900, "reward": {"food": 10, "city_xp": 45}, "bonus": {"food_reward_multiplier": 1.05}},
	"cloudberry_rise": {"id": "cloud_arbor", "name": "Cloudberry Arbor", "icon": "flower", "repair_cost": {"mallet": 3, "shovel": 2, "coins": 1400}, "repair_seconds": 10800, "reward": {"city_xp": 150, "survey_ticket": 2}, "bonus": {"expansion_material_bonus": 0.08}},
	"willowbend": {"id": "willow_bridge", "name": "Willow Footbridge", "icon": "bridge", "repair_cost": {"mallet": 1, "coins": 150}, "repair_seconds": 240, "reward": {"city_xp": 28, "marker_stake": 1}, "bonus": {"citizen_speed_multiplier": 1.03}},
	"village_northwest": {"id": "town_lawn", "name": "Old Town Lawn", "icon": "home", "repair_cost": {}, "repair_seconds": 0, "reward": {}, "bonus": {"happiness": 2}},
	"village_northeast": {"id": "builder_shed", "name": "Builder Shed", "icon": "hammer", "repair_cost": {}, "repair_seconds": 0, "reward": {}, "bonus": {"build_time_multiplier": 0.98}},
	"cedar_gate": {"id": "cedar_arch", "name": "Cedar Trail Gate", "icon": "gate", "repair_cost": {"saw": 2, "mallet": 2, "coins": 450}, "repair_seconds": 1800, "reward": {"city_xp": 65, "land_deed": 1}, "bonus": {"walking_material_bonus": 0.04}},
	"honeybee_lane": {"id": "clover_hive", "name": "Clover Honey House", "icon": "sun", "repair_cost": {"saw": 1, "mallet": 1, "coins": 260}, "repair_seconds": 720, "reward": {"food": 8, "city_xp": 40}, "bonus": {"food_reward_multiplier": 1.03}},
	"village_southwest": {"id": "flower_circle", "name": "Village Flower Circle", "icon": "flower", "repair_cost": {}, "repair_seconds": 0, "reward": {}, "bonus": {"happiness": 2}},
	"village_southeast": {"id": "station_sign", "name": "Old Station Sign", "icon": "station", "repair_cost": {}, "repair_seconds": 0, "reward": {}, "bonus": {"delivery_reward_multiplier": 1.02}},
	"bluewater_cove": {"id": "cove_dock", "name": "Bluewater Dock", "icon": "boat", "repair_cost": {"mallet": 3, "saw": 2, "coins": 900}, "repair_seconds": 5400, "reward": {"city_xp": 100, "survey_ticket": 1}, "bonus": {"market_refresh_multiplier": 0.94}},
	"mossy_stone": {"id": "terrace_wall", "name": "Mossy Terrace Wall", "icon": "wall", "repair_cost": {"mallet": 4, "shovel": 3, "coins": 1800}, "repair_seconds": 14400, "reward": {"city_xp": 180, "land_deed": 1}, "bonus": {"obstacle_reward_multiplier": 1.08}},
	"rosehill_gardens": {"id": "rose_arbor", "name": "Rosehill Arbor", "icon": "flower", "repair_cost": {"mallet": 2, "shovel": 1, "coins": 520}, "repair_seconds": 2700, "reward": {"city_xp": 75, "permit_fragment": 2}, "bonus": {"happiness": 4}},
	"silverstream_bank": {"id": "stone_ford", "name": "Silverstream Ford", "icon": "water", "repair_cost": {"mallet": 3, "shovel": 3, "coins": 1050}, "repair_seconds": 7200, "reward": {"city_xp": 120, "marker_stake": 2}, "bonus": {"survey_time_multiplier": 0.95}},
	"harborlight_bluff": {"id": "harbor_beacon", "name": "Harborlight Beacon", "icon": "beacon", "repair_cost": {"mallet": 5, "saw": 3, "shovel": 3, "coins": 4000}, "repair_seconds": 28800, "reward": {"city_xp": 350, "land_deed": 2, "survey_ticket": 2}, "bonus": {"expansion_material_bonus": 0.12, "happiness": 8}}
}

const MARKET_OFFERS: Dictionary = {
	"coins_for_stake": {"name": "Boundary Bundle", "give": {"coins": 180}, "receive": {"marker_stake": 1}, "weight": 16, "level": 1, "daily_limit": 2},
	"coins_for_mallet": {"name": "Builder's Mallet", "give": {"coins": 240}, "receive": {"mallet": 1}, "weight": 14, "level": 1, "daily_limit": 2},
	"coins_for_saw": {"name": "Forester Kit", "give": {"coins": 260}, "receive": {"saw": 1}, "weight": 14, "level": 2, "daily_limit": 2},
	"coins_for_shovel": {"name": "Groundwork Kit", "give": {"coins": 280}, "receive": {"shovel": 1}, "weight": 14, "level": 2, "daily_limit": 2},
	"strides_for_fragment": {"name": "Walking Permit Piece", "give": {"strides": 18}, "receive": {"permit_fragment": 1}, "weight": 16, "level": 1, "daily_limit": 3},
	"strides_for_ticket": {"name": "Trail Survey Ticket", "give": {"strides": 45}, "receive": {"survey_ticket": 1}, "weight": 8, "level": 3, "daily_limit": 1},
	"fragments_for_deed": {"name": "Filed Land Deed", "give": {"permit_fragment": 3}, "receive": {"land_deed": 1}, "weight": 18, "level": 1, "daily_limit": 5},
	"neighbors_for_deed": {"name": "Neighborhood Land Deed", "give": {"neighbor_token": 5}, "receive": {"land_deed": 1}, "weight": 8, "level": 3, "daily_limit": 1},
	"neighbors_for_stakes": {"name": "Shared Survey Stakes", "give": {"neighbor_token": 2}, "receive": {"marker_stake": 2}, "weight": 12, "level": 2, "daily_limit": 2},
	"saw_for_mallet": {"name": "Tool Swap: Mallet", "give": {"saw": 2}, "receive": {"mallet": 2}, "weight": 10, "level": 4, "daily_limit": 1},
	"mallet_for_shovel": {"name": "Tool Swap: Shovel", "give": {"mallet": 2}, "receive": {"shovel": 2}, "weight": 10, "level": 4, "daily_limit": 1},
	"shovel_for_saw": {"name": "Tool Swap: Saw", "give": {"shovel": 2}, "receive": {"saw": 2}, "weight": 10, "level": 4, "daily_limit": 1},
	"coins_for_deed": {"name": "Town Clerk's Deed", "give": {"coins": 1200}, "receive": {"land_deed": 1}, "weight": 5, "level": 6, "daily_limit": 1},
	"strides_for_stakes": {"name": "Trail Marker Pack", "give": {"strides": 30}, "receive": {"marker_stake": 2}, "weight": 12, "level": 2, "daily_limit": 2},
	"strides_for_tools": {"name": "Active Builder Pack", "give": {"strides": 75}, "receive": {"mallet": 1, "saw": 1, "shovel": 1}, "weight": 6, "level": 5, "daily_limit": 1},
	"coins_for_survey": {"name": "Survey Office Special", "give": {"coins": 850}, "receive": {"survey_ticket": 1, "marker_stake": 1}, "weight": 6, "level": 5, "daily_limit": 1},
	"neighbor_toolbox": {"name": "Neighbor Toolbox", "give": {"neighbor_token": 4}, "receive": {"mallet": 1, "saw": 1}, "weight": 7, "level": 4, "daily_limit": 1},
	"garden_toolbox": {"name": "Garden Toolbox", "give": {"coins": 700, "strides": 25}, "receive": {"shovel": 2, "mallet": 1}, "weight": 7, "level": 5, "daily_limit": 1},
	"forester_toolbox": {"name": "Forester Toolbox", "give": {"coins": 720, "strides": 25}, "receive": {"saw": 2, "marker_stake": 1}, "weight": 7, "level": 5, "daily_limit": 1},
	"permit_folio": {"name": "Permit Folio", "give": {"coins": 1600, "strides": 80}, "receive": {"land_deed": 1, "permit_fragment": 2}, "weight": 4, "level": 8, "daily_limit": 1}
}

const MASTERY_TIERS: Array[Dictionary] = [
	{"tier": 0, "name": "New Ground", "points": 0, "icon": "map", "reward": {}},
	{"tier": 1, "name": "Pathfinder", "points": 25, "icon": "shoe", "reward": {"marker_stake": 1}},
	{"tier": 2, "name": "Groundkeeper", "points": 75, "icon": "shovel", "reward": {"permit_fragment": 1, "coins": 100}},
	{"tier": 3, "name": "Steward", "points": 160, "icon": "tree", "reward": {"mallet": 1, "saw": 1}},
	{"tier": 4, "name": "Landmark Keeper", "points": 300, "icon": "star", "reward": {"land_deed": 1}},
	{"tier": 5, "name": "Valley Master", "points": 500, "icon": "beacon", "reward": {"survey_ticket": 2, "city_xp": 100}}
]

static func get_obstacle(obstacle_id: String) -> Dictionary:
	return Dictionary(OBSTACLES.get(obstacle_id, {})).duplicate(true)

static func get_landmark(plot_id: String) -> Dictionary:
	return Dictionary(LANDMARKS.get(plot_id, {})).duplicate(true)

static func get_market_offer(offer_id: String) -> Dictionary:
	return Dictionary(MARKET_OFFERS.get(offer_id, {})).duplicate(true)

static func obstacle_ids_for_biome(biome_id: String) -> Array[String]:
	var result: Array[String] = []
	var weights: Dictionary = BIOME_OBSTACLE_WEIGHTS.get(biome_id, BIOME_OBSTACLE_WEIGHTS["village"])
	for obstacle_id: String in weights:
		if OBSTACLES.has(obstacle_id):
			result.append(obstacle_id)
	return result

static func total_obstacle_weight(biome_id: String, mastery_tier: int = 0) -> int:
	var total := 0
	var weights: Dictionary = BIOME_OBSTACLE_WEIGHTS.get(biome_id, BIOME_OBSTACLE_WEIGHTS["village"])
	for obstacle_id: String in weights:
		if int(OBSTACLES.get(obstacle_id, {}).get("min_mastery", 0)) <= mastery_tier:
			total += maxi(0, int(weights[obstacle_id]))
	return total

static func pick_obstacle(biome_id: String, roll: int, mastery_tier: int = 0) -> String:
	var weights: Dictionary = BIOME_OBSTACLE_WEIGHTS.get(biome_id, BIOME_OBSTACLE_WEIGHTS["village"])
	var total := total_obstacle_weight(biome_id, mastery_tier)
	if total <= 0:
		return "grass_clump"
	var cursor := posmod(roll, total)
	for obstacle_id: String in weights:
		if int(OBSTACLES.get(obstacle_id, {}).get("min_mastery", 0)) > mastery_tier:
			continue
		cursor -= maxi(0, int(weights[obstacle_id]))
		if cursor < 0:
			return obstacle_id
	return "grass_clump"

static func mastery_tier_for_points(points: int) -> Dictionary:
	var selected: Dictionary = MASTERY_TIERS[0]
	for tier: Dictionary in MASTERY_TIERS:
		if points >= int(tier.get("points", 0)):
			selected = tier
	return selected.duplicate(true)

static func next_mastery_tier(points: int) -> Dictionary:
	for tier: Dictionary in MASTERY_TIERS:
		if points < int(tier.get("points", 0)):
			return tier.duplicate(true)
	return {}

static func eligible_market_offers(level: int) -> Array[String]:
	var result: Array[String] = []
	for offer_id: String in MARKET_OFFERS:
		if int(MARKET_OFFERS[offer_id].get("level", 1)) <= level:
			result.append(offer_id)
	return result

static func validate_catalog() -> Array[String]:
	var errors: Array[String] = []
	for obstacle_id: String in OBSTACLES:
		var obstacle: Dictionary = OBSTACLES[obstacle_id]
		if String(obstacle.get("name", "")).is_empty():
			errors.append("obstacle %s has no name" % obstacle_id)
		if Vector2i(obstacle.get("footprint", Vector2i.ZERO)).x <= 0:
			errors.append("obstacle %s has an invalid footprint" % obstacle_id)
		if int(obstacle.get("clear_seconds", 0)) < 0:
			errors.append("obstacle %s has a negative duration" % obstacle_id)
	for biome_id: String in BIOME_OBSTACLE_WEIGHTS:
		for obstacle_id: String in Dictionary(BIOME_OBSTACLE_WEIGHTS[biome_id]):
			if not OBSTACLES.has(obstacle_id):
				errors.append("biome %s references unknown obstacle %s" % [biome_id, obstacle_id])
	for plot_id: String in StepCityPlotCatalog.PLOTS:
		if not LANDMARKS.has(plot_id):
			errors.append("plot %s has no landmark definition" % plot_id)
	for offer_id: String in MARKET_OFFERS:
		var offer: Dictionary = MARKET_OFFERS[offer_id]
		if Dictionary(offer.get("give", {})).is_empty() or Dictionary(offer.get("receive", {})).is_empty():
			errors.append("market offer %s is incomplete" % offer_id)
	return errors
