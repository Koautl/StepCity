class_name BuildingCatalog
extends RefCounted

const ITEMS: Dictionary = {
	"city_hall": {
		"name": "City Hall", "category": "Civic", "size": [2, 2],
		"coins": 0, "strides": 0, "income": 2, "xp": 0,
		"color": "#FFD166", "roof": "#FF8A5B", "label": "CH",
		"description": "The warm heart of your growing city."
	},
	"cottage": {
		"name": "Sunny Cottage", "category": "Homes", "size": [1, 1],
		"coins": 80, "strides": 12, "income": 1, "xp": 18,
		"color": "#FFF0B8", "roof": "#F07167", "label": "H",
		"description": "A cheerful home with room for a tiny garden."
	},
	"townhouse": {
		"name": "Townhouse", "category": "Homes", "size": [1, 2],
		"coins": 180, "strides": 22, "income": 3, "xp": 32,
		"color": "#E9C7FF", "roof": "#8C6BB1", "label": "TH",
		"description": "A colorful home for a bustling street."
	},
	"bakery": {
		"name": "Corner Bakery", "category": "Shops", "size": [2, 1],
		"coins": 220, "strides": 25, "income": 5, "xp": 42,
		"color": "#FFD6A5", "roof": "#C97B63", "label": "B",
		"description": "Fresh bread, warm windows, and steady coin income."
	},
	"bookshop": {
		"name": "Little Bookshop", "category": "Shops", "size": [1, 1],
		"coins": 160, "strides": 20, "income": 3, "xp": 30,
		"color": "#CDE8D5", "roof": "#4D908E", "label": "BK",
		"description": "A quiet shop for stories and rainy afternoons."
	},
	"community_center": {
		"name": "Community Center", "category": "Civic", "size": [2, 2],
		"coins": 500, "strides": 55, "income": 7, "xp": 80,
		"color": "#D8E2FF", "roof": "#4FB3D8", "label": "CC",
		"description": "A welcoming place for city events and neighbors."
	},
	"pocket_park": {
		"name": "Pocket Park", "category": "Nature", "size": [2, 2],
		"coins": 260, "strides": 32, "income": 1, "xp": 48,
		"color": "#9ED98D", "roof": "#5EAF69", "label": "P",
		"description": "A calm patch of green in the middle of town."
	},
	"tree": {
		"name": "Maple Tree", "category": "Nature", "size": [1, 1],
		"coins": 25, "strides": 3, "income": 0, "xp": 5,
		"color": "#8BCB78", "roof": "#4C9A5F", "label": "T",
		"description": "Shade, color, and a favorite spot for birds."
	},
	"flower_bed": {
		"name": "Flower Bed", "category": "Nature", "size": [1, 1],
		"coins": 35, "strides": 4, "income": 0, "xp": 6,
		"color": "#A8DADC", "roof": "#FF8FAB", "label": "F",
		"description": "A bright mix of seasonal flowers."
	},
	"fountain": {
		"name": "Town Fountain", "category": "Decorations", "size": [1, 1],
		"coins": 140, "strides": 18, "income": 0, "xp": 22,
		"color": "#BDE0FE", "roof": "#4FB3D8", "label": "W",
		"description": "A sparkling centerpiece for a favorite plaza."
	},
	"bench": {
		"name": "Park Bench", "category": "Decorations", "size": [1, 1],
		"coins": 20, "strides": 2, "income": 0, "xp": 4,
		"color": "#DDB892", "roof": "#9C6644", "label": "=",
		"description": "A small place to pause and enjoy the city."
	},
	"farm_plot": {
		"name": "Crop Field", "category": "Farming", "size": [1, 1],
		"coins": 40, "strides": 4, "income": 0, "xp": 8,
		"color": "#A97743", "roof": "#78A94E", "label": "FLD",
		"description": "Plant, water, and harvest crops for the town's rural economy."
	},
	"feed_mill": {
		"name": "Feed Mill", "category": "Production", "size": [2, 1],
		"coins": 180, "strides": 14, "income": 1, "xp": 28,
		"color": "#E8C27C", "roof": "#B76A45", "label": "FM",
		"description": "Turns fresh grain into feed for every farm animal."
	},
	"chicken_coop": {
		"name": "Sunny Chicken Coop", "category": "Animals", "size": [2, 1],
		"coins": 240, "strides": 18, "income": 1, "xp": 34,
		"color": "#F2D188", "roof": "#D95D43", "label": "COOP",
		"description": "A cheerful fenced coop for hens and fresh eggs."
	},
	"windmill": {
		"name": "Meadow Windmill", "category": "Production", "size": [2, 2],
		"coins": 420, "strides": 28, "income": 3, "xp": 55,
		"color": "#E8D7AF", "roof": "#8B5A43", "label": "WM",
		"description": "Grinds wheat into flour for the village bakery."
	},
	"cow_pasture": {
		"name": "Cow Pasture", "category": "Animals", "size": [2, 2],
		"coins": 540, "strides": 34, "income": 2, "xp": 68,
		"color": "#9BCB6D", "roof": "#9A6242", "label": "COW",
		"description": "A clover pasture where friendly cows produce fresh milk."
	},
	"dairy": {
		"name": "Valley Dairy", "category": "Production", "size": [2, 1],
		"coins": 620, "strides": 38, "income": 4, "xp": 76,
		"color": "#E9F0E5", "roof": "#5C97A8", "label": "DAIRY",
		"description": "Churns fresh milk into cream, butter, and farmhouse cheese."
	},
	"sugar_mill": {
		"name": "Sugar Mill", "category": "Production", "size": [2, 1],
		"coins": 700, "strides": 40, "income": 4, "xp": 82,
		"color": "#DDE8B7", "roof": "#7B9855", "label": "SUGAR",
		"description": "Processes tall sugarcane into rich brown sugar."
	},
	"preserves_kitchen": {
		"name": "Preserves Kitchen", "category": "Production", "size": [2, 2],
		"coins": 960, "strides": 52, "income": 6, "xp": 105,
		"color": "#F1D6A9", "roof": "#A84F48", "label": "JAM",
		"description": "A cozy kitchen for jam, sauce, and pantry favorites."
	},
	"sheep_pen": {
		"name": "Cloud Sheep Pen", "category": "Animals", "size": [2, 2],
		"coins": 1100, "strides": 58, "income": 4, "xp": 122,
		"color": "#A6CF77", "roof": "#82634D", "label": "SHEEP",
		"description": "A soft green paddock for sheep and bundles of warm wool."
	},
	"loom": {
		"name": "Weaver's Loom", "category": "Production", "size": [2, 1],
		"coins": 1280, "strides": 64, "income": 7, "xp": 138,
		"color": "#D8C4E7", "roof": "#735D96", "label": "LOOM",
		"description": "Weaves wool and cotton into beautiful valley textiles."
	},
	"farm_kitchen": {
		"name": "Farm Kitchen", "category": "Production", "size": [2, 2],
		"coins": 1500, "strides": 72, "income": 8, "xp": 155,
		"color": "#F4D9B4", "roof": "#C3674E", "label": "SOUP",
		"description": "A bustling kitchen for hearty seasonal dishes."
	},
	"goat_yard": {
		"name": "Hill Goat Yard", "category": "Animals", "size": [2, 2],
		"coins": 1750, "strides": 78, "income": 7, "xp": 180,
		"color": "#B7C984", "roof": "#78604A", "label": "GOAT",
		"description": "A rocky hillside enclosure for playful dairy goats."
	},
	"oil_press": {
		"name": "Sunflower Press", "category": "Production", "size": [2, 2],
		"coins": 2100, "strides": 88, "income": 9, "xp": 205,
		"color": "#E6C36B", "roof": "#785A3E", "label": "OIL",
		"description": "Presses sunflower seeds into golden cooking oil."
	},
	"bee_garden": {
		"name": "Honeybee Garden", "category": "Animals", "size": [2, 2],
		"coins": 2300, "strides": 92, "income": 9, "xp": 220,
		"color": "#9CCB70", "roof": "#E5AF3E", "label": "BEE",
		"description": "A flower-filled apiary for gentle bees and valley honey."
	}
}

const QUESTS: Dictionary = {
	"first_home": {
		"title": "Room to grow", "description": "Place a home", "target": 1,
		"reward_coins": 100, "reward_strides": 5
	},
	"green_city": {
		"title": "A greener block", "description": "Place 3 nature items", "target": 3,
		"reward_coins": 140, "reward_strides": 8
	},
	"first_delivery": {
		"title": "Powered by movement", "description": "Receive a Stride delivery", "target": 1,
		"reward_coins": 80, "reward_strides": 5
	},
	"growing_up": {
		"title": "Growing up", "description": "Upgrade a building", "target": 1,
		"reward_coins": 180, "reward_strides": 10
	},
	"good_neighbor": {
		"title": "Good neighbor", "description": "Visit a friend's city", "target": 1,
		"reward_coins": 120, "reward_strides": 6
	}
}

static func get_item(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})

static func get_ids() -> Array[String]:
	var ids: Array[String] = []
	for item_id: String in ITEMS:
		if item_id != "city_hall":
			ids.append(item_id)
	return ids

static func get_size(item_id: String, rotation: int = 0) -> Vector2i:
	var item: Dictionary = get_item(item_id)
	var raw_size: Array = item.get("size", [1, 1])
	var size := Vector2i(int(raw_size[0]), int(raw_size[1]))
	if rotation % 2 != 0:
		return Vector2i(size.y, size.x)
	return size
