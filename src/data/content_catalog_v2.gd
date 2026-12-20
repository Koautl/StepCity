class_name StepCityContentCatalog
extends RefCounted

## Versioned production catalog for the modern StepCity client. Catalog IDs are
## immutable save/API keys. Display names, balance, colors, and timers may evolve
## through catalog versions without corrupting existing cities.

const VERSION := 2

const BUILDINGS: Dictionary = {
	"city_hall": {
		"name": "City Hall",
		"category": "Civic",
		"archetype": "hall",
		"size": [2, 2],
		"required_level": 1,
		"max_level": 10,
		"cost": {"coins": 0, "strides": 0},
		"build_seconds": 0,
		"xp": 0,
		"income": {"coins": 2},
		"capacity": {"coins": 5000, "strides": 200},
		"body_color": "#FFD36B",
		"roof_color": "#FF764C",
		"accent_color": "#FFF3C1",
		"description": "The beating heart of StepCity and home of every daily delivery.",
		"tags": ["starter", "essential", "civic"]
	},
	"sunny_cottage": {
		"name": "Sunny Cottage",
		"category": "Homes",
		"archetype": "cottage",
		"size": [1, 1],
		"required_level": 1,
		"max_level": 5,
		"cost": {"coins": 80, "strides": 12, "wood": 0},
		"build_seconds": 20,
		"xp": 18,
		"income": {"coins": 1, "happiness": 1},
		"population": 3,
		"body_color": "#FFF0B6",
		"roof_color": "#F36F56",
		"accent_color": "#62B7D7",
		"description": "A cheerful first home with flower boxes and a tiny blue door.",
		"tags": ["starter", "home", "cozy"]
	},
	"garden_cottage": {
		"name": "Garden Cottage",
		"category": "Homes",
		"archetype": "cottage",
		"size": [1, 1],
		"required_level": 2,
		"max_level": 5,
		"cost": {"coins": 150, "strides": 16, "wood": 8},
		"build_seconds": 45,
		"xp": 26,
		"income": {"coins": 2, "happiness": 1},
		"population": 4,
		"body_color": "#F9E7BF",
		"roof_color": "#7EBB74",
		"accent_color": "#FF86A2",
		"description": "A storybook home wrapped in climbing roses and soft green shingles.",
		"tags": ["home", "garden", "cozy"]
	},
	"canal_house": {
		"name": "Canal House",
		"category": "Homes",
		"archetype": "townhouse",
		"size": [1, 2],
		"required_level": 4,
		"max_level": 6,
		"cost": {"coins": 380, "strides": 30, "wood": 14, "stone": 8},
		"build_seconds": 120,
		"xp": 55,
		"income": {"coins": 5, "happiness": 2},
		"population": 7,
		"body_color": "#D6E9FF",
		"roof_color": "#596FC2",
		"accent_color": "#FFE477",
		"description": "A tall waterside home with balconies overlooking the neighborhood.",
		"tags": ["home", "waterfront", "urban"]
	},
	"courtyard_homes": {
		"name": "Courtyard Homes",
		"category": "Homes",
		"archetype": "courtyard",
		"size": [2, 2],
		"required_level": 7,
		"max_level": 6,
		"cost": {"coins": 1050, "strides": 62, "wood": 30, "stone": 24},
		"build_seconds": 360,
		"xp": 120,
		"income": {"coins": 12, "happiness": 4},
		"population": 18,
		"body_color": "#F8D6B4",
		"roof_color": "#C65A46",
		"accent_color": "#81C9A3",
		"description": "Connected family homes surrounding a sunny shared courtyard.",
		"tags": ["home", "community", "large"]
	},
	"corner_bakery": {
		"name": "Corner Bakery",
		"category": "Shops",
		"archetype": "bakery",
		"size": [2, 1],
		"required_level": 2,
		"max_level": 6,
		"cost": {"coins": 220, "strides": 25, "wood": 10},
		"build_seconds": 75,
		"xp": 42,
		"income": {"coins": 5},
		"production_slots": 2,
		"recipe_group": "bakery",
		"body_color": "#FFD19A",
		"roof_color": "#C7654B",
		"accent_color": "#FFF2CA",
		"description": "Warm bread, striped awnings, and the best morning smell in town.",
		"tags": ["shop", "food", "production"]
	},
	"little_bookshop": {
		"name": "Little Bookshop",
		"category": "Shops",
		"archetype": "shop",
		"size": [1, 1],
		"required_level": 3,
		"max_level": 5,
		"cost": {"coins": 260, "strides": 24, "wood": 12},
		"build_seconds": 90,
		"xp": 40,
		"income": {"coins": 4, "happiness": 2},
		"body_color": "#CDE9D7",
		"roof_color": "#388D87",
		"accent_color": "#F8D979",
		"description": "A quiet shop with a reading nook and shelves full of discoveries.",
		"tags": ["shop", "culture", "cozy"]
	},
	"market_stall": {
		"name": "Market Stall",
		"category": "Shops",
		"archetype": "stall",
		"size": [1, 1],
		"required_level": 2,
		"max_level": 4,
		"cost": {"coins": 140, "strides": 12, "wood": 8},
		"build_seconds": 35,
		"xp": 24,
		"income": {"coins": 3, "food": 1},
		"body_color": "#F7D29D",
		"roof_color": "#EF5968",
		"accent_color": "#FFFFFF",
		"description": "A bright striped stall for flowers, fruit, and neighborly gossip.",
		"tags": ["shop", "market", "small"]
	},
	"tea_house": {
		"name": "Riverside Tea House",
		"category": "Shops",
		"archetype": "tea_house",
		"size": [2, 2],
		"required_level": 6,
		"max_level": 6,
		"cost": {"coins": 880, "strides": 48, "wood": 28, "stone": 14},
		"build_seconds": 300,
		"xp": 98,
		"income": {"coins": 10, "happiness": 5},
		"production_slots": 2,
		"recipe_group": "tea_house",
		"body_color": "#E4D6B4",
		"roof_color": "#4C8A75",
		"accent_color": "#E97A72",
		"description": "A peaceful gathering place for tea, pastries, and soft conversation.",
		"tags": ["shop", "social", "waterfront", "production"]
	},
	"craft_workshop": {
		"name": "Craft Workshop",
		"category": "Production",
		"archetype": "workshop",
		"size": [2, 1],
		"required_level": 5,
		"max_level": 7,
		"cost": {"coins": 640, "strides": 38, "wood": 24, "stone": 12},
		"build_seconds": 240,
		"xp": 78,
		"income": {"coins": 6},
		"production_slots": 3,
		"recipe_group": "workshop",
		"body_color": "#D6C49E",
		"roof_color": "#765A46",
		"accent_color": "#53B9C3",
		"description": "A busy studio where local makers turn supplies into treasured goods.",
		"tags": ["production", "craft", "economy"]
	},
	"orchard_press": {
		"name": "Orchard Press",
		"category": "Production",
		"archetype": "workshop",
		"size": [2, 2],
		"required_level": 8,
		"max_level": 6,
		"cost": {"coins": 1280, "strides": 68, "wood": 36, "stone": 18},
		"build_seconds": 480,
		"xp": 142,
		"income": {"coins": 9, "food": 2},
		"production_slots": 3,
		"recipe_group": "orchard_press",
		"body_color": "#E5C99F",
		"roof_color": "#A94F3A",
		"accent_color": "#8FC65B",
		"description": "Presses local fruit into sparkling juices and seasonal preserves.",
		"tags": ["production", "food", "large"]
	},
	"community_center": {
		"name": "Community Center",
		"category": "Civic",
		"archetype": "hall",
		"size": [2, 2],
		"required_level": 4,
		"max_level": 6,
		"cost": {"coins": 520, "strides": 55, "wood": 18, "stone": 16},
		"build_seconds": 210,
		"xp": 88,
		"income": {"coins": 6, "happiness": 4},
		"body_color": "#D9E1FF",
		"roof_color": "#488FB9",
		"accent_color": "#FFD766",
		"description": "A welcoming hall for classes, celebrations, and weekly town events.",
		"tags": ["civic", "social", "event"]
	},
	"town_library": {
		"name": "Town Library",
		"category": "Civic",
		"archetype": "library",
		"size": [2, 2],
		"required_level": 6,
		"max_level": 6,
		"cost": {"coins": 950, "strides": 58, "wood": 20, "stone": 30},
		"build_seconds": 360,
		"xp": 115,
		"income": {"coins": 8, "happiness": 6},
		"body_color": "#E9D7B6",
		"roof_color": "#6271A9",
		"accent_color": "#72B89C",
		"description": "A grand but cozy library crowned by a little copper observatory.",
		"tags": ["civic", "culture", "landmark"]
	},
	"transit_stop": {
		"name": "Garden Transit Stop",
		"category": "Civic",
		"archetype": "station",
		"size": [2, 1],
		"required_level": 9,
		"max_level": 5,
		"cost": {"coins": 1800, "strides": 82, "wood": 34, "stone": 38},
		"build_seconds": 600,
		"xp": 180,
		"income": {"coins": 14, "happiness": 5},
		"body_color": "#D7E5E9",
		"roof_color": "#3E7A8D",
		"accent_color": "#FFCA4B",
		"description": "A flower-lined station that helps neighbors explore every district.",
		"tags": ["civic", "transport", "large"]
	},
	"pocket_park": {
		"name": "Pocket Park",
		"category": "Nature",
		"archetype": "park",
		"size": [2, 2],
		"required_level": 2,
		"max_level": 4,
		"cost": {"coins": 260, "strides": 32, "wood": 6},
		"build_seconds": 60,
		"xp": 48,
		"income": {"happiness": 5},
		"body_color": "#9DDD79",
		"roof_color": "#50A95E",
		"accent_color": "#FFD36B",
		"description": "A lush neighborhood green with benches beneath flowering trees.",
		"tags": ["nature", "park", "social"]
	},
	"maple_tree": {
		"name": "Maple Tree",
		"category": "Nature",
		"archetype": "tree",
		"size": [1, 1],
		"required_level": 1,
		"max_level": 1,
		"cost": {"coins": 25, "strides": 3},
		"build_seconds": 0,
		"xp": 5,
		"income": {"happiness": 1},
		"body_color": "#8DCB69",
		"roof_color": "#4D9A57",
		"accent_color": "#B7EA7C",
		"description": "A generous shade tree that changes color with the seasons.",
		"tags": ["nature", "tree", "instant"]
	},
	"fruit_tree": {
		"name": "Fruit Tree",
		"category": "Nature",
		"archetype": "tree",
		"size": [1, 1],
		"required_level": 3,
		"max_level": 3,
		"cost": {"coins": 70, "strides": 5},
		"build_seconds": 20,
		"xp": 10,
		"income": {"food": 1, "happiness": 1},
		"body_color": "#85C45C",
		"roof_color": "#3F8D4E",
		"accent_color": "#FF7D62",
		"description": "A small orchard tree with fruit for kitchens and market stalls.",
		"tags": ["nature", "tree", "food"]
	},
	"flower_bed": {
		"name": "Festival Flowers",
		"category": "Nature",
		"archetype": "flowers",
		"size": [1, 1],
		"required_level": 1,
		"max_level": 1,
		"cost": {"coins": 35, "strides": 4},
		"build_seconds": 0,
		"xp": 6,
		"income": {"happiness": 1},
		"body_color": "#89D481",
		"roof_color": "#EF7599",
		"accent_color": "#FFE66D",
		"description": "A bright seasonal mix selected by the town gardeners.",
		"tags": ["nature", "flowers", "instant"]
	},
	"pond_garden": {
		"name": "Pond Garden",
		"category": "Nature",
		"archetype": "water_garden",
		"size": [2, 2],
		"required_level": 5,
		"max_level": 4,
		"cost": {"coins": 680, "strides": 42, "stone": 14},
		"build_seconds": 180,
		"xp": 74,
		"income": {"happiness": 8},
		"body_color": "#78D0BC",
		"roof_color": "#36A3C7",
		"accent_color": "#F6C85F",
		"description": "A reflective pond with reeds, stepping stones, and tiny lanterns.",
		"tags": ["nature", "water", "park"]
	},
	"hilltop_grove": {
		"name": "Hilltop Grove",
		"category": "Nature",
		"archetype": "grove",
		"size": [3, 2],
		"required_level": 10,
		"max_level": 5,
		"cost": {"coins": 2400, "strides": 95, "wood": 30, "stone": 24},
		"build_seconds": 900,
		"xp": 240,
		"income": {"happiness": 18, "food": 2},
		"body_color": "#74BD63",
		"roof_color": "#327F47",
		"accent_color": "#D2F47C",
		"description": "A dramatic overlook of old trees, picnic paths, and quiet viewpoints.",
		"tags": ["nature", "landmark", "large"]
	},
	"park_bench": {
		"name": "Park Bench",
		"category": "Decorations",
		"archetype": "bench",
		"size": [1, 1],
		"required_level": 1,
		"max_level": 1,
		"cost": {"coins": 20, "strides": 2},
		"build_seconds": 0,
		"xp": 4,
		"income": {"happiness": 1},
		"body_color": "#D39B67",
		"roof_color": "#8B5733",
		"accent_color": "#F2D6AC",
		"description": "A comfortable seat with room for two neighbors and a newspaper.",
		"tags": ["decoration", "instant", "small"]
	},
	"town_fountain": {
		"name": "Town Fountain",
		"category": "Decorations",
		"archetype": "fountain",
		"size": [1, 1],
		"required_level": 3,
		"max_level": 3,
		"cost": {"coins": 170, "strides": 18, "stone": 8},
		"build_seconds": 45,
		"xp": 28,
		"income": {"happiness": 3},
		"body_color": "#B9DCE8",
		"roof_color": "#45AED2",
		"accent_color": "#F7FDFF",
		"description": "A sparkling fountain that turns any little square into a destination.",
		"tags": ["decoration", "water", "animated"]
	},
	"clock_arch": {
		"name": "Clock Arch",
		"category": "Decorations",
		"archetype": "arch",
		"size": [1, 1],
		"required_level": 5,
		"max_level": 3,
		"cost": {"coins": 420, "strides": 28, "stone": 12},
		"build_seconds": 90,
		"xp": 44,
		"income": {"happiness": 4},
		"body_color": "#E9C98D",
		"roof_color": "#466A7B",
		"accent_color": "#FFD859",
		"description": "A friendly old clock welcoming walkers into the town center.",
		"tags": ["decoration", "clock", "plaza"]
	},
	"lantern_row": {
		"name": "Lantern Row",
		"category": "Decorations",
		"archetype": "lanterns",
		"size": [1, 1],
		"required_level": 4,
		"max_level": 1,
		"cost": {"coins": 120, "strides": 10, "wood": 4},
		"build_seconds": 0,
		"xp": 16,
		"income": {"happiness": 2},
		"body_color": "#6D7B83",
		"roof_color": "#3D4950",
		"accent_color": "#FFE274",
		"description": "A pair of warm lanterns for evening paths and tiny celebrations.",
		"tags": ["decoration", "light", "instant"]
	},
	"picnic_square": {
		"name": "Picnic Square",
		"category": "Decorations",
		"archetype": "plaza",
		"size": [2, 2],
		"required_level": 6,
		"max_level": 3,
		"cost": {"coins": 760, "strides": 44, "wood": 14, "stone": 12},
		"build_seconds": 210,
		"xp": 86,
		"income": {"happiness": 9},
		"body_color": "#D7B988",
		"roof_color": "#E56B67",
		"accent_color": "#FFF5C5",
		"description": "Tables, bunting, and shady umbrellas for slow weekend lunches.",
		"tags": ["decoration", "social", "large"]
	},
	"walking_monument": {
		"name": "Pathfinder Monument",
		"category": "Landmarks",
		"archetype": "monument",
		"size": [2, 2],
		"required_level": 8,
		"max_level": 5,
		"cost": {"coins": 1600, "strides": 120, "stone": 36},
		"build_seconds": 720,
		"xp": 210,
		"income": {"happiness": 12, "coins": 8},
		"body_color": "#D9E4EA",
		"roof_color": "#4F6F83",
		"accent_color": "#FFCF45",
		"description": "A golden path sculpture honoring every journey that built the city.",
		"tags": ["landmark", "movement", "prestige"]
	},
	"glass_conservatory": {
		"name": "Glass Conservatory",
		"category": "Landmarks",
		"archetype": "conservatory",
		"size": [3, 2],
		"required_level": 11,
		"max_level": 5,
		"cost": {"coins": 3200, "strides": 145, "wood": 30, "stone": 48},
		"build_seconds": 1200,
		"xp": 320,
		"income": {"happiness": 22, "food": 4},
		"body_color": "#BDEAE6",
		"roof_color": "#4A9B91",
		"accent_color": "#FFF0A1",
		"description": "A luminous botanical landmark filled with rare flowers and quiet paths.",
		"tags": ["landmark", "nature", "prestige", "large"]
	},
	"skyline_tower": {
		"name": "Skyline Tower",
		"category": "Landmarks",
		"archetype": "tower",
		"size": [2, 2],
		"required_level": 14,
		"max_level": 7,
		"cost": {"coins": 6800, "strides": 220, "wood": 50, "stone": 90},
		"build_seconds": 2400,
		"xp": 560,
		"income": {"coins": 28, "happiness": 26},
		"body_color": "#C6DBE7",
		"roof_color": "#496D88",
		"accent_color": "#FFD65E",
		"description": "A graceful observation tower with a glowing crown above the city lights.",
		"tags": ["landmark", "prestige", "tower"]
	},
	"harbor_pavilion": {
		"name": "Harbor Pavilion",
		"category": "Landmarks",
		"archetype": "pavilion",
		"size": [3, 2],
		"required_level": 12,
		"max_level": 6,
		"cost": {"coins": 4300, "strides": 175, "wood": 66, "stone": 44},
		"build_seconds": 1800,
		"xp": 410,
		"income": {"coins": 20, "happiness": 24},
		"body_color": "#F2D4A5",
		"roof_color": "#3F92A0",
		"accent_color": "#FF8B66",
		"description": "An airy waterfront hall for concerts, markets, and summer evenings.",
		"tags": ["landmark", "waterfront", "event", "large"]
	},
	"windmill": {
		"name": "Meadow Windmill",
		"category": "Production",
		"archetype": "windmill",
		"size": [2, 2],
		"required_level": 7,
		"max_level": 6,
		"cost": {"coins": 1120, "strides": 64, "wood": 32, "stone": 20},
		"build_seconds": 420,
		"xp": 130,
		"income": {"coins": 8, "food": 3},
		"production_slots": 3,
		"recipe_group": "windmill",
		"body_color": "#E8D7AF",
		"roof_color": "#8B5A43",
		"accent_color": "#F8F0D2",
		"description": "A turning hilltop windmill producing flour for bakeries across town.",
		"tags": ["production", "food", "animated"]
	},
	"stone_yard": {
		"name": "Stone Yard",
		"category": "Production",
		"archetype": "yard",
		"size": [2, 1],
		"required_level": 4,
		"max_level": 6,
		"cost": {"coins": 470, "strides": 32, "wood": 16},
		"build_seconds": 150,
		"xp": 62,
		"income": {"stone": 2},
		"production_slots": 2,
		"recipe_group": "stone_yard",
		"body_color": "#AEBCC4",
		"roof_color": "#6C7D85",
		"accent_color": "#F0C65A",
		"description": "A tidy mason's yard preparing stone for civic projects and landmarks.",
		"tags": ["production", "stone", "materials"]
	},
	"carpenter_yard": {
		"name": "Carpenter Yard",
		"category": "Production",
		"archetype": "yard",
		"size": [2, 1],
		"required_level": 3,
		"max_level": 6,
		"cost": {"coins": 360, "strides": 28, "stone": 8},
		"build_seconds": 120,
		"xp": 52,
		"income": {"wood": 2},
		"production_slots": 2,
		"recipe_group": "carpenter_yard",
		"body_color": "#D2AE7A",
		"roof_color": "#79513B",
		"accent_color": "#57A8B5",
		"description": "A sunny woodworking yard supplying lumber and handmade city details.",
		"tags": ["production", "wood", "materials"]
	}
}

const RECIPES: Dictionary = {
	"bread": {
		"name": "Warm Bread", "group": "bakery", "duration": 60,
		"cost": {"food": 2}, "reward": {"coins": 18, "happiness": 1}, "required_level": 2
	},
	"berry_tart": {
		"name": "Berry Tart", "group": "bakery", "duration": 180,
		"cost": {"food": 5}, "reward": {"coins": 52, "happiness": 2}, "required_level": 4
	},
	"festival_cake": {
		"name": "Festival Cake", "group": "bakery", "duration": 600,
		"cost": {"food": 12}, "reward": {"coins": 170, "happiness": 5}, "required_level": 8
	},
	"herbal_tea": {
		"name": "Herbal Tea", "group": "tea_house", "duration": 120,
		"cost": {"food": 3}, "reward": {"coins": 34, "happiness": 2}, "required_level": 6
	},
	"tea_service": {
		"name": "Garden Tea Service", "group": "tea_house", "duration": 420,
		"cost": {"food": 8, "wood": 1}, "reward": {"coins": 115, "happiness": 5}, "required_level": 8
	},
	"wooden_planter": {
		"name": "Wooden Planter", "group": "workshop", "duration": 150,
		"cost": {"wood": 4}, "reward": {"coins": 45, "happiness": 1}, "required_level": 5
	},
	"park_sign": {
		"name": "Painted Park Sign", "group": "workshop", "duration": 300,
		"cost": {"wood": 6, "stone": 1}, "reward": {"coins": 92, "happiness": 3}, "required_level": 6
	},
	"festival_bunting": {
		"name": "Festival Bunting", "group": "workshop", "duration": 720,
		"cost": {"wood": 8, "food": 2}, "reward": {"coins": 210, "happiness": 8}, "required_level": 9
	},
	"apple_juice": {
		"name": "Apple Juice", "group": "orchard_press", "duration": 180,
		"cost": {"food": 6}, "reward": {"coins": 60, "happiness": 2}, "required_level": 8
	},
	"berry_preserves": {
		"name": "Berry Preserves", "group": "orchard_press", "duration": 540,
		"cost": {"food": 11}, "reward": {"coins": 158, "happiness": 4}, "required_level": 10
	},
	"flour": {
		"name": "Stone-Ground Flour", "group": "windmill", "duration": 150,
		"cost": {"food": 3}, "reward": {"food": 5, "coins": 16}, "required_level": 7
	},
	"fine_flour": {
		"name": "Fine Flour", "group": "windmill", "duration": 420,
		"cost": {"food": 7}, "reward": {"food": 12, "coins": 46}, "required_level": 9
	},
	"cut_stone": {
		"name": "Cut Stone", "group": "stone_yard", "duration": 180,
		"cost": {"coins": 12}, "reward": {"stone": 4}, "required_level": 4
	},
	"carved_arch": {
		"name": "Carved Arch", "group": "stone_yard", "duration": 720,
		"cost": {"stone": 8, "coins": 30}, "reward": {"coins": 145, "happiness": 3}, "required_level": 8
	},
	"lumber": {
		"name": "Prepared Lumber", "group": "carpenter_yard", "duration": 150,
		"cost": {"coins": 10}, "reward": {"wood": 4}, "required_level": 3
	},
	"garden_furniture": {
		"name": "Garden Furniture", "group": "carpenter_yard", "duration": 600,
		"cost": {"wood": 7, "coins": 24}, "reward": {"coins": 124, "happiness": 3}, "required_level": 7
	}
}

const DISTRICTS: Dictionary = {
	"founders_green": {
		"name": "Founder's Green", "required_level": 1, "grid_size": [8, 8],
		"unlock_cost": {}, "environment": "meadow", "description": "The original hilltop neighborhood."
	},
	"riverside_walk": {
		"name": "Riverside Walk", "required_level": 5, "grid_size": [10, 10],
		"unlock_cost": {"coins": 2200, "strides": 120}, "environment": "river",
		"description": "A blue-water district for markets, gardens, and tea houses."
	},
	"sunrise_heights": {
		"name": "Sunrise Heights", "required_level": 9, "grid_size": [12, 12],
		"unlock_cost": {"coins": 5800, "strides": 240, "wood": 60, "stone": 60},
		"environment": "highlands", "description": "A dramatic overlook for civic buildings and landmarks."
	},
	"harbor_lights": {
		"name": "Harbor Lights", "required_level": 13, "grid_size": [14, 14],
		"unlock_cost": {"coins": 14000, "strides": 420, "wood": 130, "stone": 150},
		"environment": "coast", "description": "A lively waterfront made for festivals and evening lights."
	}
}

const REACTIONS: Dictionary = {
	"cozy": {"label": "So cozy", "icon": "heart", "color": "#FF78A5"},
	"creative": {"label": "Creative", "icon": "spark", "color": "#8B73E6"},
	"garden": {"label": "Lovely garden", "icon": "leaf", "color": "#61BD65"},
	"wow": {"label": "Wow!", "icon": "star", "color": "#F3B82F"},
	"inspired": {"label": "Inspired", "icon": "bulb", "color": "#41A9D4"}
}

const SEASON_THEMES: Dictionary = {
	"spring_bloom": {
		"name": "Spring Bloom", "accent": "#F67FA4", "secondary": "#8BD06B",
		"sky": "#7BD5F5", "grass": "#8ED26A", "particle": "petal"
	},
	"summer_market": {
		"name": "Summer Market", "accent": "#FF9A45", "secondary": "#43B4C9",
		"sky": "#46C4F1", "grass": "#7CC85A", "particle": "confetti"
	},
	"autumn_lanterns": {
		"name": "Autumn Lanterns", "accent": "#E66A3E", "secondary": "#F0B83C",
		"sky": "#77BDE0", "grass": "#80B85A", "particle": "leaf"
	},
	"winter_lights": {
		"name": "Winter Lights", "accent": "#5DA8E5", "secondary": "#F2D65A",
		"sky": "#A8D9F0", "grass": "#A4C7B5", "particle": "snow"
	}
}

static func get_building(catalog_id: String) -> Dictionary:
	return BUILDINGS.get(catalog_id, {}).duplicate(true)

static func get_recipe(recipe_id: String) -> Dictionary:
	return RECIPES.get(recipe_id, {}).duplicate(true)

static func get_district(district_id: String) -> Dictionary:
	return DISTRICTS.get(district_id, {}).duplicate(true)

static func get_building_ids(include_locked: bool = true, player_level: int = 1) -> Array[String]:
	var result: Array[String] = []
	for catalog_id: String in BUILDINGS:
		var building: Dictionary = BUILDINGS[catalog_id]
		if include_locked or int(building.get("required_level", 1)) <= player_level:
			result.append(catalog_id)
	result.sort_custom(func(a: String, b: String) -> bool:
		var a_data: Dictionary = BUILDINGS[a]
		var b_data: Dictionary = BUILDINGS[b]
		var a_level := int(a_data.get("required_level", 1))
		var b_level := int(b_data.get("required_level", 1))
		if a_level == b_level:
			return String(a_data.get("name", a)) < String(b_data.get("name", b))
		return a_level < b_level
	)
	return result

static func get_buildings_by_category(category: String, player_level: int = 999) -> Array[String]:
	var result: Array[String] = []
	for catalog_id: String in BUILDINGS:
		var building: Dictionary = BUILDINGS[catalog_id]
		if String(building.get("category", "")) == category and int(building.get("required_level", 1)) <= player_level:
			result.append(catalog_id)
	return result

static func get_recipes_for_group(group: String, player_level: int = 999) -> Array[String]:
	var result: Array[String] = []
	for recipe_id: String in RECIPES:
		var recipe: Dictionary = RECIPES[recipe_id]
		if String(recipe.get("group", "")) == group and int(recipe.get("required_level", 1)) <= player_level:
			result.append(recipe_id)
	return result

static func get_size(catalog_id: String, rotation: int = 0) -> Vector2i:
	var building: Dictionary = BUILDINGS.get(catalog_id, {})
	var raw_size: Array = building.get("size", [1, 1])
	var result := Vector2i(int(raw_size[0]), int(raw_size[1]))
	return Vector2i(result.y, result.x) if rotation % 2 != 0 else result

static func get_build_cost(catalog_id: String, level: int = 1) -> Dictionary:
	var building: Dictionary = BUILDINGS.get(catalog_id, {})
	var base_cost: Dictionary = building.get("cost", {})
	var multiplier := 1.0 + maxf(0.0, float(level - 1)) * 0.18
	return _scale_resources(base_cost, multiplier)

static func get_upgrade_cost(catalog_id: String, current_level: int) -> Dictionary:
	var building: Dictionary = BUILDINGS.get(catalog_id, {})
	var base_cost: Dictionary = building.get("cost", {})
	var multiplier := 0.55 * pow(1.62, maxf(0.0, float(current_level - 1)))
	var result := _scale_resources(base_cost, multiplier)
	if result.is_empty():
		result = {"coins": 50 * current_level, "strides": 5 * current_level}
	return result

static func get_build_seconds(catalog_id: String, level: int = 1) -> int:
	var building: Dictionary = BUILDINGS.get(catalog_id, {})
	var base_seconds := int(building.get("build_seconds", 0))
	return int(round(float(base_seconds) * (1.0 + float(maxi(0, level - 1)) * 0.45)))

static func get_income(catalog_id: String, level: int = 1) -> Dictionary:
	var building: Dictionary = BUILDINGS.get(catalog_id, {})
	var base_income: Dictionary = building.get("income", {})
	var multiplier := 1.0 + float(maxi(0, level - 1)) * 0.65
	return _scale_resources(base_income, multiplier)

static func get_xp(catalog_id: String, level: int = 1) -> int:
	var building: Dictionary = BUILDINGS.get(catalog_id, {})
	var base_xp := int(building.get("xp", 0))
	return maxi(0, int(round(float(base_xp) * (1.0 + float(maxi(0, level - 1)) * 0.35))))

static func is_unlocked(catalog_id: String, player_level: int) -> bool:
	var building: Dictionary = BUILDINGS.get(catalog_id, {})
	return not building.is_empty() and player_level >= int(building.get("required_level", 1))

static func can_upgrade(catalog_id: String, current_level: int) -> bool:
	var building: Dictionary = BUILDINGS.get(catalog_id, {})
	return not building.is_empty() and current_level < int(building.get("max_level", 1))

static func validate_catalog() -> Array[String]:
	var errors: Array[String] = []
	var required_building_keys := [
		"name", "category", "archetype", "size", "required_level",
		"max_level", "cost", "build_seconds", "xp", "body_color",
		"roof_color", "accent_color", "description"
	]
	for catalog_id: String in BUILDINGS:
		var building: Dictionary = BUILDINGS[catalog_id]
		for key: String in required_building_keys:
			if not building.has(key):
				errors.append("%s is missing %s" % [catalog_id, key])
		var size_value: Variant = building.get("size", [])
		if not size_value is Array or size_value.size() != 2:
			errors.append("%s has an invalid size" % catalog_id)
		elif int(size_value[0]) <= 0 or int(size_value[1]) <= 0:
			errors.append("%s has a non-positive size" % catalog_id)
		if int(building.get("required_level", 0)) < 1:
			errors.append("%s requires an invalid player level" % catalog_id)
		if int(building.get("max_level", 0)) < 1:
			errors.append("%s has an invalid maximum level" % catalog_id)
		for color_key: String in ["body_color", "roof_color", "accent_color"]:
			var color_text := String(building.get(color_key, ""))
			if not color_text.is_valid_html_color():
				errors.append("%s has invalid %s" % [catalog_id, color_key])
	for recipe_id: String in RECIPES:
		var recipe: Dictionary = RECIPES[recipe_id]
		if int(recipe.get("duration", 0)) <= 0:
			errors.append("%s has an invalid recipe duration" % recipe_id)
		if not recipe.has("cost") or not recipe.has("reward"):
			errors.append("%s has incomplete recipe resources" % recipe_id)
	return errors

static func export_public_catalog(player_level: int = 999) -> Dictionary:
	var public_buildings: Dictionary = {}
	for catalog_id: String in BUILDINGS:
		if is_unlocked(catalog_id, player_level):
			public_buildings[catalog_id] = get_building(catalog_id)
	var public_recipes: Dictionary = {}
	for recipe_id: String in RECIPES:
		var recipe: Dictionary = RECIPES[recipe_id]
		if int(recipe.get("required_level", 1)) <= player_level:
			public_recipes[recipe_id] = recipe.duplicate(true)
	return {
		"version": VERSION,
		"buildings": public_buildings,
		"recipes": public_recipes,
		"districts": DISTRICTS.duplicate(true),
		"reactions": REACTIONS.duplicate(true),
		"season_themes": SEASON_THEMES.duplicate(true)
	}

static func _scale_resources(resources: Dictionary, multiplier: float) -> Dictionary:
	var result: Dictionary = {}
	for resource: String in resources:
		var value := int(resources[resource])
		var scaled := maxi(0, int(round(float(value) * multiplier)))
		if scaled > 0:
			result[resource] = scaled
	return result

