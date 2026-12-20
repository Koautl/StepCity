class_name StepCityPlotCatalog
extends RefCounted

## Authoritative launch catalog for the parcel-based city expansion layer.
##
## The playable world is divided into sixteen 4x4 parcels. Four central parcels
## form the starting village and the surrounding twelve parcels can be unlocked
## through several play styles: traditional land supplies, walking milestones,
## restoration jobs, neighborhood help, or a timed survey. The catalog contains
## no mutable player state; systems and UI can safely duplicate its records.

const WORLD_GRID_SIZE := Vector2i(16, 16)
const PLOT_SIZE := Vector2i(4, 4)
const STARTER_PLOTS: Array[String] = [
	"village_northwest",
	"village_northeast",
	"village_southwest",
	"village_southeast"
]

const RESOURCE_PRESENTATION: Dictionary = {
	"coins": {
		"name": "Coins",
		"short_name": "Coins",
		"icon": "coin",
		"color": "#F4B942",
		"dark_color": "#A96812",
		"description": "Earned by shops, homes, goals, and deliveries."
	},
	"strides": {
		"name": "Strides",
		"short_name": "Strides",
		"icon": "shoe",
		"color": "#FF7657",
		"dark_color": "#A93F2E",
		"description": "Movement energy earned from verified daily steps."
	},
	"land_deed": {
		"name": "Land Deed",
		"short_name": "Deed",
		"icon": "deed",
		"color": "#F2D188",
		"dark_color": "#8C6322",
		"description": "A town document used to claim a new parcel."
	},
	"marker_stake": {
		"name": "Marker Stake",
		"short_name": "Stake",
		"icon": "stake",
		"color": "#E39B58",
		"dark_color": "#744025",
		"description": "A sturdy boundary marker for surveying land."
	},
	"mallet": {
		"name": "Survey Mallet",
		"short_name": "Mallet",
		"icon": "mallet",
		"color": "#D58B55",
		"dark_color": "#69402C",
		"description": "Used to set parcel markers and repair old fences."
	},
	"saw": {
		"name": "Forester Saw",
		"short_name": "Saw",
		"icon": "saw",
		"color": "#8EC6D8",
		"dark_color": "#426C78",
		"description": "Clears fallen branches while preserving healthy trees."
	},
	"shovel": {
		"name": "Garden Shovel",
		"short_name": "Shovel",
		"icon": "shovel",
		"color": "#A6B8BF",
		"dark_color": "#53646B",
		"description": "Restores paths, creek beds, and overgrown garden plots."
	},
	"permit_fragment": {
		"name": "Permit Piece",
		"short_name": "Piece",
		"icon": "fragment",
		"color": "#B79BE7",
		"dark_color": "#634B8B",
		"description": "Combine three pieces to create one Land Deed."
	},
	"neighbor_token": {
		"name": "Neighbor Token",
		"short_name": "Neighbor",
		"icon": "friends",
		"color": "#72C5A2",
		"dark_color": "#39785E",
		"description": "A thank-you earned by visiting and helping friends."
	},
	"survey_ticket": {
		"name": "Survey Ticket",
		"short_name": "Ticket",
		"icon": "compass",
		"color": "#79BDE8",
		"dark_color": "#356F98",
		"description": "Starts a timed land survey with reduced material costs."
	}
}

const ROUTE_PRESENTATION: Dictionary = {
	"supplies": {
		"name": "Claim with supplies",
		"short_name": "Supplies",
		"icon": "crate",
		"color": "#E6A94F",
		"description": "Use expansion tools found through normal town play.",
		"button": "Claim parcel"
	},
	"movement": {
		"name": "Walking survey",
		"short_name": "Walk",
		"icon": "shoe",
		"color": "#FF7859",
		"description": "Reach a weekly walking milestone and pay a smaller fee.",
		"button": "Use walking goal"
	},
	"restoration": {
		"name": "Restore the land",
		"short_name": "Restore",
		"icon": "shovel",
		"color": "#78B85D",
		"description": "Complete staged clearing jobs to reclaim the parcel.",
		"button": "View jobs"
	},
	"neighbors": {
		"name": "Neighborhood permit",
		"short_name": "Neighbors",
		"icon": "friends",
		"color": "#5FBDA0",
		"description": "Trade tokens earned from friendly city visits.",
		"button": "Use neighbor help"
	},
	"survey": {
		"name": "Commission a survey",
		"short_name": "Survey",
		"icon": "compass",
		"color": "#62AEE4",
		"description": "Start a timer now and claim the plot when it finishes.",
		"button": "Start survey"
	}
}

const BIOME_PRESENTATION: Dictionary = {
	"village": {
		"name": "Village Green",
		"ground": "#82CF68",
		"ground_alt": "#91D974",
		"edge": "#3A9B55",
		"accent": "#FFF1A6",
		"locked": "#628964",
		"icon": "home"
	},
	"sunflower": {
		"name": "Sunflower Field",
		"ground": "#A7D35E",
		"ground_alt": "#B7DD6A",
		"edge": "#648F3D",
		"accent": "#FFD94F",
		"locked": "#7E8B56",
		"icon": "sun"
	},
	"orchard": {
		"name": "Apple Orchard",
		"ground": "#70BE5E",
		"ground_alt": "#80C96A",
		"edge": "#39844A",
		"accent": "#EF6A50",
		"locked": "#557A55",
		"icon": "tree"
	},
	"creek": {
		"name": "Willow Creek",
		"ground": "#6BC59F",
		"ground_alt": "#75CFAB",
		"edge": "#347E6C",
		"accent": "#67CEE9",
		"locked": "#557E73",
		"icon": "water"
	},
	"pine": {
		"name": "Pine Ridge",
		"ground": "#66AE64",
		"ground_alt": "#73B971",
		"edge": "#357344",
		"accent": "#C8E69B",
		"locked": "#4D7056",
		"icon": "pine"
	},
	"market": {
		"name": "Market Cove",
		"ground": "#7DC8A3",
		"ground_alt": "#8BD2AE",
		"edge": "#3F8F74",
		"accent": "#FFB85C",
		"locked": "#5C7B6F",
		"icon": "stall"
	},
	"garden": {
		"name": "Hilltop Garden",
		"ground": "#8ACB72",
		"ground_alt": "#9BD681",
		"edge": "#4B9358",
		"accent": "#F58CB2",
		"locked": "#637D62",
		"icon": "flower"
	},
	"meadow": {
		"name": "Buttercup Meadow",
		"ground": "#92D36E",
		"ground_alt": "#A3DE7B",
		"edge": "#4E9954",
		"accent": "#FFE878",
		"locked": "#6B8662",
		"icon": "flower"
	},
	"lakeside": {
		"name": "Lakeside Bluff",
		"ground": "#72C59B",
		"ground_alt": "#82D0A8",
		"edge": "#3D886F",
		"accent": "#72D6F3",
		"locked": "#587D71",
		"icon": "water"
	}
}

const PLOTS: Dictionary = {
	"pinewatch_corner": {
		"name": "Pinewatch Corner",
		"subtitle": "A cool ridge for workshops and trail lodges",
		"grid": Vector2i(0, 0),
		"bounds": Rect2i(0, 0, 4, 4),
		"biome": "pine",
		"difficulty": 4,
		"required_level": 10,
		"star_value": 4,
		"feature": "Lookout pine",
		"feature_icon": "pine",
		"unlock_reward": {"city_xp": 180, "coins": 400, "saw": 1},
		"routes": {
			"supplies": {"cost": {"coins": 2300, "strides": 150, "land_deed": 2, "marker_stake": 3, "mallet": 2, "saw": 2}},
			"movement": {"cost": {"coins": 1200, "strides": 100, "land_deed": 1, "saw": 2}, "weekly_steps": 38000},
			"restoration": {"job_set": "pinewatch_cleanup", "cost": {"coins": 600, "strides": 60}},
			"survey": {"cost": {"coins": 900, "strides": 90, "survey_ticket": 1}, "duration_seconds": 21600}
		}
	},
	"sunrise_acres": {
		"name": "Sunrise Acres",
		"subtitle": "Golden rows with room for mills and bakeries",
		"grid": Vector2i(1, 0),
		"bounds": Rect2i(4, 0, 4, 4),
		"biome": "sunflower",
		"difficulty": 2,
		"required_level": 1,
		"star_value": 2,
		"feature": "Sunflower patch",
		"feature_icon": "sun",
		"unlock_reward": {"city_xp": 90, "coins": 180, "permit_fragment": 1},
		"routes": {
			"supplies": {"cost": {"coins": 420, "strides": 28, "land_deed": 1, "marker_stake": 1}},
			"movement": {"cost": {"coins": 220, "strides": 16, "marker_stake": 1}, "weekly_steps": 9000},
			"restoration": {"job_set": "sunrise_cleanup", "cost": {"coins": 120}},
			"survey": {"cost": {"coins": 180, "strides": 15}, "duration_seconds": 180}
		}
	},
	"appleblossom_row": {
		"name": "Appleblossom Row",
		"subtitle": "An orchard terrace scented with spring blooms",
		"grid": Vector2i(2, 0),
		"bounds": Rect2i(8, 0, 4, 4),
		"biome": "orchard",
		"difficulty": 3,
		"required_level": 6,
		"star_value": 3,
		"feature": "Heritage apple tree",
		"feature_icon": "tree",
		"unlock_reward": {"city_xp": 120, "coins": 240, "food": 10},
		"routes": {
			"supplies": {"cost": {"coins": 850, "strides": 55, "land_deed": 1, "marker_stake": 2, "mallet": 1}},
			"movement": {"cost": {"coins": 460, "strides": 32, "mallet": 1}, "weekly_steps": 18000},
			"neighbors": {"cost": {"coins": 300, "neighbor_token": 3, "marker_stake": 1}, "friend_visits": 3},
			"restoration": {"job_set": "orchard_cleanup", "cost": {"coins": 240, "strides": 20}}
		}
	},
	"cloudberry_rise": {
		"name": "Cloudberry Rise",
		"subtitle": "A breezy corner overlooking the whole valley",
		"grid": Vector2i(3, 0),
		"bounds": Rect2i(12, 0, 4, 4),
		"biome": "garden",
		"difficulty": 5,
		"required_level": 16,
		"star_value": 5,
		"feature": "Cloudberry arbor",
		"feature_icon": "flower",
		"unlock_reward": {"city_xp": 300, "coins": 700, "gems": 3},
		"routes": {
			"supplies": {"cost": {"coins": 6200, "strides": 390, "land_deed": 3, "marker_stake": 4, "mallet": 3, "shovel": 2}},
			"movement": {"cost": {"coins": 3500, "strides": 250, "land_deed": 2, "shovel": 2}, "weekly_steps": 65000},
			"neighbors": {"cost": {"coins": 2600, "neighbor_token": 10, "land_deed": 1}, "friend_visits": 12},
			"survey": {"cost": {"coins": 2900, "strides": 210, "survey_ticket": 2}, "duration_seconds": 43200}
		}
	},
	"willowbend": {
		"name": "Willowbend",
		"subtitle": "A quiet creek bend with a little stone crossing",
		"grid": Vector2i(0, 1),
		"bounds": Rect2i(0, 4, 4, 4),
		"biome": "creek",
		"difficulty": 2,
		"required_level": 3,
		"star_value": 2,
		"feature": "Willow bridge",
		"feature_icon": "bridge",
		"unlock_reward": {"city_xp": 80, "coins": 160, "shovel": 1},
		"routes": {
			"supplies": {"cost": {"coins": 360, "strides": 24, "land_deed": 1, "marker_stake": 1}},
			"movement": {"cost": {"coins": 180, "strides": 14, "marker_stake": 1}, "weekly_steps": 7500},
			"restoration": {"job_set": "willow_cleanup", "cost": {"coins": 90}},
			"neighbors": {"cost": {"coins": 120, "neighbor_token": 2}, "friend_visits": 2}
		}
	},
	"village_northwest": {
		"name": "Old Town Green",
		"subtitle": "The welcoming heart of your new town",
		"grid": Vector2i(1, 1),
		"bounds": Rect2i(4, 4, 4, 4),
		"biome": "village",
		"difficulty": 0,
		"required_level": 1,
		"star_value": 0,
		"feature": "Town lawn",
		"feature_icon": "home",
		"starter": true,
		"unlock_reward": {},
		"routes": {}
	},
	"village_northeast": {
		"name": "Workshop Green",
		"subtitle": "Starter land for homes and production buildings",
		"grid": Vector2i(2, 1),
		"bounds": Rect2i(8, 4, 4, 4),
		"biome": "village",
		"difficulty": 0,
		"required_level": 1,
		"star_value": 0,
		"feature": "Builder shed",
		"feature_icon": "hammer",
		"starter": true,
		"unlock_reward": {},
		"routes": {}
	},
	"cedar_gate": {
		"name": "Cedar Gate",
		"subtitle": "A wooded entrance to the eastern trails",
		"grid": Vector2i(3, 1),
		"bounds": Rect2i(12, 4, 4, 4),
		"biome": "pine",
		"difficulty": 3,
		"required_level": 7,
		"star_value": 3,
		"feature": "Carved cedar gate",
		"feature_icon": "gate",
		"unlock_reward": {"city_xp": 135, "coins": 280, "saw": 1},
		"routes": {
			"supplies": {"cost": {"coins": 980, "strides": 65, "land_deed": 1, "marker_stake": 2, "saw": 1}},
			"movement": {"cost": {"coins": 520, "strides": 40, "saw": 1}, "weekly_steps": 22000},
			"restoration": {"job_set": "cedar_cleanup", "cost": {"coins": 260, "strides": 18}},
			"survey": {"cost": {"coins": 440, "strides": 35, "survey_ticket": 1}, "duration_seconds": 3600}
		}
	},
	"honeybee_lane": {
		"name": "Honeybee Lane",
		"subtitle": "A sunny verge alive with clover and bees",
		"grid": Vector2i(0, 2),
		"bounds": Rect2i(0, 8, 4, 4),
		"biome": "meadow",
		"difficulty": 3,
		"required_level": 5,
		"star_value": 3,
		"feature": "Wildflower hive",
		"feature_icon": "flower",
		"unlock_reward": {"city_xp": 105, "coins": 220, "food": 8},
		"routes": {
			"supplies": {"cost": {"coins": 650, "strides": 42, "land_deed": 1, "marker_stake": 1, "mallet": 1}},
			"movement": {"cost": {"coins": 340, "strides": 25, "marker_stake": 1}, "weekly_steps": 14000},
			"neighbors": {"cost": {"coins": 220, "neighbor_token": 3}, "friend_visits": 3},
			"survey": {"cost": {"coins": 300, "strides": 24}, "duration_seconds": 900}
		}
	},
	"village_southwest": {
		"name": "Garden Green",
		"subtitle": "Starter land for parks and decorations",
		"grid": Vector2i(1, 2),
		"bounds": Rect2i(4, 8, 4, 4),
		"biome": "village",
		"difficulty": 0,
		"required_level": 1,
		"star_value": 0,
		"feature": "Flower circle",
		"feature_icon": "flower",
		"starter": true,
		"unlock_reward": {},
		"routes": {}
	},
	"village_southeast": {
		"name": "Station Green",
		"subtitle": "Starter land reserved for future civic growth",
		"grid": Vector2i(2, 2),
		"bounds": Rect2i(8, 8, 4, 4),
		"biome": "village",
		"difficulty": 0,
		"required_level": 1,
		"star_value": 0,
		"feature": "Old station sign",
		"feature_icon": "station",
		"starter": true,
		"unlock_reward": {},
		"routes": {}
	},
	"bluewater_cove": {
		"name": "Bluewater Cove",
		"subtitle": "A sparkling inlet made for markets and tea houses",
		"grid": Vector2i(3, 2),
		"bounds": Rect2i(12, 8, 4, 4),
		"biome": "market",
		"difficulty": 4,
		"required_level": 11,
		"star_value": 4,
		"feature": "Lakeside dock",
		"feature_icon": "boat",
		"unlock_reward": {"city_xp": 190, "coins": 420, "food": 12},
		"routes": {
			"supplies": {"cost": {"coins": 2600, "strides": 170, "land_deed": 2, "marker_stake": 3, "mallet": 2, "shovel": 1}},
			"movement": {"cost": {"coins": 1400, "strides": 115, "land_deed": 1, "shovel": 1}, "weekly_steps": 42000},
			"neighbors": {"cost": {"coins": 1000, "neighbor_token": 7, "marker_stake": 1}, "friend_visits": 8},
			"survey": {"cost": {"coins": 1200, "strides": 95, "survey_ticket": 1}, "duration_seconds": 28800}
		}
	},
	"mossy_stone": {
		"name": "Mossy Stone Terrace",
		"subtitle": "Old garden walls waiting to be brought back to life",
		"grid": Vector2i(0, 3),
		"bounds": Rect2i(0, 12, 4, 4),
		"biome": "garden",
		"difficulty": 5,
		"required_level": 14,
		"star_value": 5,
		"feature": "Ancient garden wall",
		"feature_icon": "wall",
		"unlock_reward": {"city_xp": 250, "coins": 580, "gems": 2},
		"routes": {
			"supplies": {"cost": {"coins": 4400, "strides": 290, "land_deed": 3, "marker_stake": 3, "mallet": 3, "shovel": 2}},
			"movement": {"cost": {"coins": 2400, "strides": 185, "land_deed": 2, "shovel": 2}, "weekly_steps": 56000},
			"restoration": {"job_set": "mossy_cleanup", "cost": {"coins": 1100, "strides": 90}},
			"survey": {"cost": {"coins": 1900, "strides": 150, "survey_ticket": 2}, "duration_seconds": 36000}
		}
	},
	"rosehill_gardens": {
		"name": "Rosehill Gardens",
		"subtitle": "A terraced slope for fountains and flower walks",
		"grid": Vector2i(1, 3),
		"bounds": Rect2i(4, 12, 4, 4),
		"biome": "garden",
		"difficulty": 3,
		"required_level": 8,
		"star_value": 3,
		"feature": "Rose arbor",
		"feature_icon": "flower",
		"unlock_reward": {"city_xp": 145, "coins": 320, "permit_fragment": 1},
		"routes": {
			"supplies": {"cost": {"coins": 1200, "strides": 78, "land_deed": 1, "marker_stake": 2, "mallet": 1, "shovel": 1}},
			"movement": {"cost": {"coins": 650, "strides": 48, "shovel": 1}, "weekly_steps": 26000},
			"neighbors": {"cost": {"coins": 440, "neighbor_token": 5}, "friend_visits": 5},
			"restoration": {"job_set": "rosehill_cleanup", "cost": {"coins": 340, "strides": 28}}
		}
	},
	"silverstream_bank": {
		"name": "Silverstream Bank",
		"subtitle": "A bright riverside bend with stepping stones",
		"grid": Vector2i(2, 3),
		"bounds": Rect2i(8, 12, 4, 4),
		"biome": "creek",
		"difficulty": 4,
		"required_level": 12,
		"star_value": 4,
		"feature": "Stepping-stone ford",
		"feature_icon": "water",
		"unlock_reward": {"city_xp": 205, "coins": 460, "shovel": 1},
		"routes": {
			"supplies": {"cost": {"coins": 3000, "strides": 195, "land_deed": 2, "marker_stake": 3, "mallet": 2, "shovel": 2}},
			"movement": {"cost": {"coins": 1650, "strides": 125, "land_deed": 1, "shovel": 2}, "weekly_steps": 46000},
			"restoration": {"job_set": "silverstream_cleanup", "cost": {"coins": 740, "strides": 55}},
			"survey": {"cost": {"coins": 1300, "strides": 105, "survey_ticket": 1}, "duration_seconds": 28800}
		}
	},
	"harborlight_bluff": {
		"name": "Harborlight Bluff",
		"subtitle": "The grand final overlook above the turquoise lake",
		"grid": Vector2i(3, 3),
		"bounds": Rect2i(12, 12, 4, 4),
		"biome": "lakeside",
		"difficulty": 6,
		"required_level": 20,
		"star_value": 6,
		"feature": "Harbor beacon",
		"feature_icon": "beacon",
		"unlock_reward": {"city_xp": 500, "coins": 1200, "gems": 5},
		"routes": {
			"supplies": {"cost": {"coins": 10000, "strides": 650, "land_deed": 4, "marker_stake": 5, "mallet": 4, "saw": 2, "shovel": 3}},
			"movement": {"cost": {"coins": 5600, "strides": 420, "land_deed": 3, "shovel": 2}, "weekly_steps": 85000},
			"neighbors": {"cost": {"coins": 4300, "neighbor_token": 16, "land_deed": 2}, "friend_visits": 20},
			"restoration": {"job_set": "harborlight_cleanup", "cost": {"coins": 2600, "strides": 210}}
		}
	}
}

const JOB_SETS: Dictionary = {
	"sunrise_cleanup": {
		"name": "Wake the sunflower field",
		"description": "Clear the old rows without disturbing the new shoots.",
		"stages": [
			{"id": "remove_brush", "name": "Trim roadside brush", "icon": "saw", "duration_seconds": 30, "cost": {"saw": 1}, "reward": {"coins": 30}},
			{"id": "repair_fence", "name": "Reset the sunny fence", "icon": "mallet", "duration_seconds": 45, "cost": {"mallet": 1}, "reward": {"city_xp": 15}},
			{"id": "mark_rows", "name": "Mark the new field rows", "icon": "stake", "duration_seconds": 60, "cost": {"marker_stake": 1}, "reward": {"permit_fragment": 1}}
		]
	},
	"willow_cleanup": {
		"name": "Restore Willowbend",
		"description": "Open the creek path and rebuild the little crossing.",
		"stages": [
			{"id": "clear_reeds", "name": "Clear the creek reeds", "icon": "shovel", "duration_seconds": 30, "cost": {"shovel": 1}, "reward": {"coins": 35}},
			{"id": "set_stones", "name": "Set the bridge stones", "icon": "mallet", "duration_seconds": 45, "cost": {"mallet": 1}, "reward": {"city_xp": 18}},
			{"id": "survey_bank", "name": "Survey the safe bank", "icon": "compass", "duration_seconds": 60, "cost": {"marker_stake": 1}, "reward": {"permit_fragment": 1}}
		]
	},
	"orchard_cleanup": {
		"name": "Reopen Appleblossom Row",
		"description": "Carefully restore the heritage orchard terrace.",
		"stages": [
			{"id": "prune_branches", "name": "Prune fallen branches", "icon": "saw", "duration_seconds": 90, "cost": {"saw": 1}, "reward": {"food": 4}},
			{"id": "mend_crates", "name": "Mend orchard crates", "icon": "mallet", "duration_seconds": 120, "cost": {"mallet": 1}, "reward": {"coins": 80}},
			{"id": "stake_trees", "name": "Stake the young trees", "icon": "stake", "duration_seconds": 150, "cost": {"marker_stake": 2}, "reward": {"city_xp": 35}}
		]
	},
	"cedar_cleanup": {
		"name": "Open Cedar Gate",
		"description": "Clear the old trail and repair its carved entrance.",
		"stages": [
			{"id": "cut_deadfall", "name": "Cut trail deadfall", "icon": "saw", "duration_seconds": 180, "cost": {"saw": 2}, "reward": {"coins": 100}},
			{"id": "repair_gate", "name": "Repair the cedar gate", "icon": "mallet", "duration_seconds": 240, "cost": {"mallet": 2}, "reward": {"city_xp": 45}},
			{"id": "post_signs", "name": "Post trail markers", "icon": "stake", "duration_seconds": 300, "cost": {"marker_stake": 2}, "reward": {"permit_fragment": 1}}
		]
	},
	"rosehill_cleanup": {
		"name": "Revive Rosehill",
		"description": "Return water and color to the terrace gardens.",
		"stages": [
			{"id": "dig_channels", "name": "Open irrigation channels", "icon": "shovel", "duration_seconds": 240, "cost": {"shovel": 2}, "reward": {"coins": 120}},
			{"id": "repair_arbor", "name": "Repair the rose arbor", "icon": "mallet", "duration_seconds": 360, "cost": {"mallet": 2}, "reward": {"city_xp": 55}},
			{"id": "mark_beds", "name": "Mark the flower beds", "icon": "stake", "duration_seconds": 420, "cost": {"marker_stake": 2}, "reward": {"permit_fragment": 1}}
		]
	},
	"pinewatch_cleanup": {
		"name": "Make Pinewatch safe",
		"description": "Restore the high ridge using careful forestry work.",
		"stages": [
			{"id": "clear_trunks", "name": "Clear storm-fallen trunks", "icon": "saw", "duration_seconds": 600, "cost": {"saw": 3}, "reward": {"coins": 180}},
			{"id": "shore_path", "name": "Shore up the ridge path", "icon": "shovel", "duration_seconds": 720, "cost": {"shovel": 2}, "reward": {"city_xp": 70}},
			{"id": "build_rail", "name": "Build the lookout rail", "icon": "mallet", "duration_seconds": 900, "cost": {"mallet": 3, "marker_stake": 2}, "reward": {"permit_fragment": 2}}
		]
	},
	"silverstream_cleanup": {
		"name": "Guide Silverstream",
		"description": "Clean the riverbank and reopen its old ford.",
		"stages": [
			{"id": "dredge_bank", "name": "Clear the silty bank", "icon": "shovel", "duration_seconds": 720, "cost": {"shovel": 3}, "reward": {"coins": 220}},
			{"id": "place_ford", "name": "Replace the ford stones", "icon": "mallet", "duration_seconds": 900, "cost": {"mallet": 3}, "reward": {"city_xp": 85}},
			{"id": "mark_floodline", "name": "Mark the safe floodline", "icon": "stake", "duration_seconds": 1080, "cost": {"marker_stake": 3}, "reward": {"permit_fragment": 2}}
		]
	},
	"mossy_cleanup": {
		"name": "Restore Mossy Stone",
		"description": "Reveal and rebuild the oldest garden terrace.",
		"stages": [
			{"id": "lift_roots", "name": "Lift roots from the walls", "icon": "saw", "duration_seconds": 900, "cost": {"saw": 3}, "reward": {"coins": 260}},
			{"id": "reset_walls", "name": "Reset the garden walls", "icon": "mallet", "duration_seconds": 1200, "cost": {"mallet": 4}, "reward": {"city_xp": 100}},
			{"id": "restore_beds", "name": "Restore the old planting beds", "icon": "shovel", "duration_seconds": 1500, "cost": {"shovel": 4, "marker_stake": 2}, "reward": {"permit_fragment": 2}}
		]
	},
	"harborlight_cleanup": {
		"name": "Relight Harborlight Bluff",
		"description": "Complete a landmark restoration for the final parcel.",
		"stages": [
			{"id": "open_cliff_path", "name": "Open the cliff path", "icon": "saw", "duration_seconds": 1800, "cost": {"saw": 4, "shovel": 3}, "reward": {"coins": 400}},
			{"id": "rebuild_beacon", "name": "Rebuild the harbor beacon", "icon": "mallet", "duration_seconds": 2400, "cost": {"mallet": 5, "marker_stake": 3}, "reward": {"city_xp": 160}},
			{"id": "survey_overlook", "name": "Survey the grand overlook", "icon": "compass", "duration_seconds": 3000, "cost": {"survey_ticket": 2, "land_deed": 1}, "reward": {"gems": 2, "permit_fragment": 3}}
		]
	}
}

static func get_plot(plot_id: String) -> Dictionary:
	return Dictionary(PLOTS.get(plot_id, {})).duplicate(true)

static func get_plot_ids() -> Array[String]:
	var result: Array[String] = []
	for plot_id: String in PLOTS:
		result.append(plot_id)
	result.sort_custom(func(a: String, b: String) -> bool:
		var a_plot: Dictionary = PLOTS[a]
		var b_plot: Dictionary = PLOTS[b]
		var a_grid: Vector2i = a_plot.get("grid", Vector2i.ZERO)
		var b_grid: Vector2i = b_plot.get("grid", Vector2i.ZERO)
		return a_grid.y * 4 + a_grid.x < b_grid.y * 4 + b_grid.x
	)
	return result

static func get_resource(resource_id: String) -> Dictionary:
	return Dictionary(RESOURCE_PRESENTATION.get(resource_id, {})).duplicate(true)

static func get_route(route_id: String) -> Dictionary:
	return Dictionary(ROUTE_PRESENTATION.get(route_id, {})).duplicate(true)

static func get_biome(biome_id: String) -> Dictionary:
	return Dictionary(BIOME_PRESENTATION.get(biome_id, BIOME_PRESENTATION["village"])).duplicate(true)

static func get_job_set(job_set_id: String) -> Dictionary:
	return Dictionary(JOB_SETS.get(job_set_id, {})).duplicate(true)

static func plot_at_cell(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= WORLD_GRID_SIZE.x or cell.y >= WORLD_GRID_SIZE.y:
		return ""
	var plot_grid := Vector2i(cell.x / PLOT_SIZE.x, cell.y / PLOT_SIZE.y)
	for plot_id: String in PLOTS:
		if Vector2i(PLOTS[plot_id].get("grid", Vector2i(-1, -1))) == plot_grid:
			return plot_id
	return ""

static func adjacent_plot_ids(plot_id: String) -> Array[String]:
	var result: Array[String] = []
	if not PLOTS.has(plot_id):
		return result
	var source: Vector2i = PLOTS[plot_id].get("grid", Vector2i.ZERO)
	for other_id: String in PLOTS:
		if other_id == plot_id:
			continue
		var target: Vector2i = PLOTS[other_id].get("grid", Vector2i.ZERO)
		if absi(source.x - target.x) + absi(source.y - target.y) == 1:
			result.append(other_id)
	return result

static func route_ids_for_plot(plot_id: String) -> Array[String]:
	var result: Array[String] = []
	var plot := get_plot(plot_id)
	var routes: Dictionary = plot.get("routes", {})
	for route_id: String in routes:
		result.append(route_id)
	result.sort_custom(func(a: String, b: String) -> bool:
		var order := ["supplies", "movement", "restoration", "neighbors", "survey"]
		return order.find(a) < order.find(b)
	)
	return result

static func validate_catalog() -> Array[String]:
	var errors: Array[String] = []
	var occupied_plot_slots: Dictionary = {}
	for plot_id: String in PLOTS:
		var plot: Dictionary = PLOTS[plot_id]
		var grid: Vector2i = plot.get("grid", Vector2i(-1, -1))
		var bounds: Rect2i = plot.get("bounds", Rect2i())
		var slot_key := "%d:%d" % [grid.x, grid.y]
		if grid.x < 0 or grid.y < 0 or grid.x >= 4 or grid.y >= 4:
			errors.append("%s has an invalid grid slot" % plot_id)
		if occupied_plot_slots.has(slot_key):
			errors.append("%s overlaps plot %s" % [plot_id, occupied_plot_slots[slot_key]])
		occupied_plot_slots[slot_key] = plot_id
		if bounds.position != grid * PLOT_SIZE or bounds.size != PLOT_SIZE:
			errors.append("%s bounds do not match its plot grid" % plot_id)
		if not BIOME_PRESENTATION.has(String(plot.get("biome", ""))):
			errors.append("%s references an unknown biome" % plot_id)
		if not bool(plot.get("starter", false)) and Dictionary(plot.get("routes", {})).is_empty():
			errors.append("%s has no expansion routes" % plot_id)
		for route_id: String in Dictionary(plot.get("routes", {})):
			if not ROUTE_PRESENTATION.has(route_id):
				errors.append("%s references unknown route %s" % [plot_id, route_id])
			var route: Dictionary = plot["routes"][route_id]
			for resource_id: String in Dictionary(route.get("cost", {})):
				if not RESOURCE_PRESENTATION.has(resource_id):
					errors.append("%s route %s has unknown resource %s" % [plot_id, route_id, resource_id])
			if route_id == "restoration" and not JOB_SETS.has(String(route.get("job_set", ""))):
				errors.append("%s has an unknown restoration job set" % plot_id)
	for starter_id: String in STARTER_PLOTS:
		if not PLOTS.has(starter_id) or not bool(PLOTS[starter_id].get("starter", false)):
			errors.append("starter plot %s is missing or not marked starter" % starter_id)
	if occupied_plot_slots.size() != 16:
		errors.append("the expansion map must fill all sixteen parcel slots")
	return errors
