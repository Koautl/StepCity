class_name StepCityRuralCatalog
extends RefCounted

## Authoritative content for the playable rural economy. IDs are stable save
## keys. Presentation and balance may change without migrating player data.

const VERSION := 1

const CROPS: Dictionary = {
	"wheat": {
		"name": "Golden Wheat",
		"short_name": "Wheat",
		"icon": "wheat",
		"color": "#F2C84B",
		"leaf_color": "#84B84E",
		"seed_cost": 2,
		"grow_seconds": 30,
		"base_yield": 2,
		"xp": 2,
		"required_level": 1,
		"season": "all",
		"traits": ["grain", "starter", "feed"]
	},
	"corn": {
		"name": "Sweet Corn",
		"short_name": "Corn",
		"icon": "corn",
		"color": "#FFD84D",
		"leaf_color": "#5CA55B",
		"seed_cost": 4,
		"grow_seconds": 75,
		"base_yield": 2,
		"xp": 4,
		"required_level": 1,
		"season": "summer_market",
		"traits": ["grain", "feed", "vegetable"]
	},
	"carrot": {
		"name": "Crunchy Carrot",
		"short_name": "Carrot",
		"icon": "carrot",
		"color": "#F58A3B",
		"leaf_color": "#5FAB55",
		"seed_cost": 5,
		"grow_seconds": 120,
		"base_yield": 2,
		"xp": 5,
		"required_level": 2,
		"season": "spring_bloom",
		"traits": ["vegetable", "feed", "root"]
	},
	"soybean": {
		"name": "Green Soybean",
		"short_name": "Soybean",
		"icon": "soybean",
		"color": "#91C85C",
		"leaf_color": "#4F954B",
		"seed_cost": 7,
		"grow_seconds": 180,
		"base_yield": 2,
		"xp": 7,
		"required_level": 3,
		"season": "all",
		"traits": ["legume", "feed", "protein"]
	},
	"sugarcane": {
		"name": "Sugarcane",
		"short_name": "Cane",
		"icon": "sugarcane",
		"color": "#B6D96C",
		"leaf_color": "#5AA75C",
		"seed_cost": 9,
		"grow_seconds": 300,
		"base_yield": 2,
		"xp": 9,
		"required_level": 4,
		"season": "summer_market",
		"traits": ["sweet", "tall", "ingredient"]
	},
	"strawberry": {
		"name": "Ruby Strawberry",
		"short_name": "Berry",
		"icon": "strawberry",
		"color": "#EF5C64",
		"leaf_color": "#55A252",
		"seed_cost": 12,
		"grow_seconds": 420,
		"base_yield": 2,
		"xp": 12,
		"required_level": 5,
		"season": "spring_bloom",
		"traits": ["fruit", "sweet", "bakery"]
	},
	"tomato": {
		"name": "Vine Tomato",
		"short_name": "Tomato",
		"icon": "tomato",
		"color": "#E85B4F",
		"leaf_color": "#4B9952",
		"seed_cost": 14,
		"grow_seconds": 540,
		"base_yield": 3,
		"xp": 14,
		"required_level": 6,
		"season": "summer_market",
		"traits": ["vegetable", "sauce", "vine"]
	},
	"lavender": {
		"name": "Valley Lavender",
		"short_name": "Lavender",
		"icon": "lavender",
		"color": "#9275CF",
		"leaf_color": "#698A66",
		"seed_cost": 18,
		"grow_seconds": 720,
		"base_yield": 2,
		"xp": 18,
		"required_level": 7,
		"season": "spring_bloom",
		"traits": ["flower", "fragrant", "craft"]
	},
	"apple": {
		"name": "Crisp Apple",
		"short_name": "Apple",
		"icon": "apple",
		"color": "#D9534F",
		"leaf_color": "#4D8E4C",
		"seed_cost": 24,
		"grow_seconds": 900,
		"base_yield": 3,
		"xp": 22,
		"required_level": 8,
		"season": "autumn_lanterns",
		"traits": ["fruit", "orchard", "bakery"]
	},
	"pumpkin": {
		"name": "Harvest Pumpkin",
		"short_name": "Pumpkin",
		"icon": "pumpkin",
		"color": "#E98532",
		"leaf_color": "#4D9851",
		"seed_cost": 28,
		"grow_seconds": 1200,
		"base_yield": 2,
		"xp": 28,
		"required_level": 9,
		"season": "autumn_lanterns",
		"traits": ["vegetable", "festival", "large"]
	},
	"cotton": {
		"name": "Cloud Cotton",
		"short_name": "Cotton",
		"icon": "cotton",
		"color": "#F7F2E7",
		"leaf_color": "#669C68",
		"seed_cost": 32,
		"grow_seconds": 1500,
		"base_yield": 3,
		"xp": 32,
		"required_level": 10,
		"season": "all",
		"traits": ["fiber", "textile", "craft"]
	},
	"sunflower": {
		"name": "Giant Sunflower",
		"short_name": "Sunflower",
		"icon": "sunflower",
		"color": "#F6C63D",
		"leaf_color": "#559955",
		"seed_cost": 38,
		"grow_seconds": 1800,
		"base_yield": 2,
		"xp": 38,
		"required_level": 11,
		"season": "summer_market",
		"traits": ["flower", "oil", "festival"]
	},
	"blueberry": {
		"name": "Hill Blueberry",
		"short_name": "Blueberry",
		"icon": "blueberry",
		"color": "#5568B8",
		"leaf_color": "#477D54",
		"seed_cost": 46,
		"grow_seconds": 2400,
		"base_yield": 3,
		"xp": 45,
		"required_level": 12,
		"season": "summer_market",
		"traits": ["fruit", "preserves", "rare"]
	},
	"tea_leaf": {
		"name": "Garden Tea Leaf",
		"short_name": "Tea",
		"icon": "tea",
		"color": "#6FA45F",
		"leaf_color": "#3C7748",
		"seed_cost": 55,
		"grow_seconds": 3000,
		"base_yield": 3,
		"xp": 52,
		"required_level": 13,
		"season": "spring_bloom",
		"traits": ["leaf", "tea", "rare"]
	},
	"cocoa": {
		"name": "Cocoa Pod",
		"short_name": "Cocoa",
		"icon": "cocoa",
		"color": "#8B5E3C",
		"leaf_color": "#3F7F4A",
		"seed_cost": 68,
		"grow_seconds": 4200,
		"base_yield": 2,
		"xp": 65,
		"required_level": 15,
		"season": "all",
		"traits": ["sweet", "bakery", "rare"]
	}
}

const GOODS: Dictionary = {
	"wheat": {"name": "Wheat", "icon": "wheat", "color": "#F2C84B", "category": "crop", "stack": 30, "sell_price": 3},
	"corn": {"name": "Corn", "icon": "corn", "color": "#FFD84D", "category": "crop", "stack": 30, "sell_price": 5},
	"carrot": {"name": "Carrot", "icon": "carrot", "color": "#F58A3B", "category": "crop", "stack": 30, "sell_price": 7},
	"soybean": {"name": "Soybean", "icon": "soybean", "color": "#91C85C", "category": "crop", "stack": 30, "sell_price": 9},
	"sugarcane": {"name": "Sugarcane", "icon": "sugarcane", "color": "#B6D96C", "category": "crop", "stack": 30, "sell_price": 12},
	"strawberry": {"name": "Strawberry", "icon": "strawberry", "color": "#EF5C64", "category": "crop", "stack": 25, "sell_price": 16},
	"tomato": {"name": "Tomato", "icon": "tomato", "color": "#E85B4F", "category": "crop", "stack": 25, "sell_price": 18},
	"lavender": {"name": "Lavender", "icon": "lavender", "color": "#9275CF", "category": "crop", "stack": 25, "sell_price": 22},
	"apple": {"name": "Apple", "icon": "apple", "color": "#D9534F", "category": "crop", "stack": 25, "sell_price": 25},
	"pumpkin": {"name": "Pumpkin", "icon": "pumpkin", "color": "#E98532", "category": "crop", "stack": 20, "sell_price": 31},
	"cotton": {"name": "Cotton", "icon": "cotton", "color": "#F7F2E7", "category": "crop", "stack": 25, "sell_price": 34},
	"sunflower": {"name": "Sunflower", "icon": "sunflower", "color": "#F6C63D", "category": "crop", "stack": 25, "sell_price": 39},
	"blueberry": {"name": "Blueberry", "icon": "blueberry", "color": "#5568B8", "category": "crop", "stack": 20, "sell_price": 46},
	"tea_leaf": {"name": "Tea Leaf", "icon": "tea", "color": "#6FA45F", "category": "crop", "stack": 20, "sell_price": 54},
	"cocoa": {"name": "Cocoa Pod", "icon": "cocoa", "color": "#8B5E3C", "category": "crop", "stack": 20, "sell_price": 68},
	"egg": {"name": "Farm Egg", "icon": "egg", "color": "#FFF2C4", "category": "animal", "stack": 25, "sell_price": 12},
	"milk": {"name": "Fresh Milk", "icon": "milk", "color": "#EAF4F5", "category": "animal", "stack": 20, "sell_price": 18},
	"wool": {"name": "Soft Wool", "icon": "wool", "color": "#F0EAE0", "category": "animal", "stack": 20, "sell_price": 28},
	"honey": {"name": "Valley Honey", "icon": "honey", "color": "#F1B83E", "category": "animal", "stack": 20, "sell_price": 34},
	"goat_milk": {"name": "Goat Milk", "icon": "milk", "color": "#F5F0DE", "category": "animal", "stack": 20, "sell_price": 38},
	"chicken_feed": {"name": "Chicken Feed", "icon": "feed", "color": "#D6B758", "category": "feed", "stack": 30, "sell_price": 8},
	"cow_feed": {"name": "Cow Feed", "icon": "feed", "color": "#8DB75C", "category": "feed", "stack": 30, "sell_price": 14},
	"sheep_feed": {"name": "Sheep Feed", "icon": "feed", "color": "#A7C76B", "category": "feed", "stack": 30, "sell_price": 18},
	"goat_feed": {"name": "Goat Feed", "icon": "feed", "color": "#9CB76C", "category": "feed", "stack": 30, "sell_price": 22},
	"flour": {"name": "Flour Sack", "icon": "flour", "color": "#EEE4C7", "category": "ingredient", "stack": 25, "sell_price": 15},
	"brown_sugar": {"name": "Brown Sugar", "icon": "sugar", "color": "#C89462", "category": "ingredient", "stack": 25, "sell_price": 23},
	"cream": {"name": "Cream", "icon": "cream", "color": "#FFF4D8", "category": "ingredient", "stack": 20, "sell_price": 31},
	"butter": {"name": "Butter", "icon": "butter", "color": "#F7D85B", "category": "ingredient", "stack": 20, "sell_price": 38},
	"cheese": {"name": "Farmhouse Cheese", "icon": "cheese", "color": "#F1C84B", "category": "ingredient", "stack": 20, "sell_price": 48},
	"yarn": {"name": "Wool Yarn", "icon": "yarn", "color": "#D9C3E8", "category": "ingredient", "stack": 20, "sell_price": 52},
	"cotton_fabric": {"name": "Cotton Fabric", "icon": "fabric", "color": "#E8F1EE", "category": "ingredient", "stack": 20, "sell_price": 58},
	"sunflower_oil": {"name": "Sunflower Oil", "icon": "oil", "color": "#F0C342", "category": "ingredient", "stack": 20, "sell_price": 64},
	"bread": {"name": "Country Bread", "icon": "bread", "color": "#CE8D4A", "category": "product", "stack": 20, "sell_price": 32},
	"cornbread": {"name": "Honey Cornbread", "icon": "bread", "color": "#E6B94B", "category": "product", "stack": 20, "sell_price": 52},
	"carrot_muffin": {"name": "Carrot Muffin", "icon": "muffin", "color": "#D9904B", "category": "product", "stack": 20, "sell_price": 64},
	"strawberry_jam": {"name": "Strawberry Jam", "icon": "jam", "color": "#CF4560", "category": "product", "stack": 15, "sell_price": 82},
	"apple_pie": {"name": "Apple Pie", "icon": "pie", "color": "#C87842", "category": "product", "stack": 15, "sell_price": 104},
	"pumpkin_soup": {"name": "Pumpkin Soup", "icon": "soup", "color": "#DF7D32", "category": "product", "stack": 15, "sell_price": 118},
	"berry_tart": {"name": "Berry Tart", "icon": "tart", "color": "#A84D79", "category": "product", "stack": 15, "sell_price": 132},
	"tomato_sauce": {"name": "Tomato Sauce", "icon": "sauce", "color": "#C64A42", "category": "product", "stack": 15, "sell_price": 92},
	"lavender_candle": {"name": "Lavender Candle", "icon": "candle", "color": "#9D82D1", "category": "product", "stack": 15, "sell_price": 144},
	"wool_scarf": {"name": "Wool Scarf", "icon": "scarf", "color": "#C97FA0", "category": "product", "stack": 12, "sell_price": 176},
	"market_tote": {"name": "Market Tote", "icon": "bag", "color": "#E3D8BD", "category": "product", "stack": 12, "sell_price": 192},
	"blueberry_tea": {"name": "Blueberry Tea", "icon": "tea", "color": "#7564AA", "category": "product", "stack": 15, "sell_price": 164},
	"hot_chocolate": {"name": "Hot Chocolate", "icon": "cocoa", "color": "#704832", "category": "product", "stack": 12, "sell_price": 228},
	"festival_cake": {"name": "Festival Cake", "icon": "cake", "color": "#EC7695", "category": "product", "stack": 10, "sell_price": 286}
}

const ANIMALS: Dictionary = {
	"chicken": {
		"name": "Golden Hen",
		"plural": "Golden Hens",
		"icon": "chicken",
		"color": "#F2C45F",
		"habitat": "chicken_coop",
		"feed": {"chicken_feed": 1},
		"product": {"egg": 1},
		"cycle_seconds": 90,
		"purchase_coins": 80,
		"required_level": 2,
		"max_per_habitat": 4,
		"xp": 6
	},
	"cow": {
		"name": "Meadow Cow",
		"plural": "Meadow Cows",
		"icon": "cow",
		"color": "#C8A57A",
		"habitat": "cow_pasture",
		"feed": {"cow_feed": 1},
		"product": {"milk": 1},
		"cycle_seconds": 240,
		"purchase_coins": 220,
		"required_level": 4,
		"max_per_habitat": 3,
		"xp": 12
	},
	"sheep": {
		"name": "Cloud Sheep",
		"plural": "Cloud Sheep",
		"icon": "sheep",
		"color": "#F0E9DE",
		"habitat": "sheep_pen",
		"feed": {"sheep_feed": 1},
		"product": {"wool": 1},
		"cycle_seconds": 480,
		"purchase_coins": 360,
		"required_level": 7,
		"max_per_habitat": 3,
		"xp": 18
	},
	"goat": {
		"name": "Hill Goat",
		"plural": "Hill Goats",
		"icon": "goat",
		"color": "#D1C3A8",
		"habitat": "goat_yard",
		"feed": {"goat_feed": 1},
		"product": {"goat_milk": 1},
		"cycle_seconds": 720,
		"purchase_coins": 520,
		"required_level": 10,
		"max_per_habitat": 3,
		"xp": 25
	},
	"bee": {
		"name": "Garden Bee",
		"plural": "Garden Bees",
		"icon": "bee",
		"color": "#F2BB37",
		"habitat": "bee_garden",
		"feed": {"sunflower": 1},
		"product": {"honey": 2},
		"cycle_seconds": 900,
		"purchase_coins": 680,
		"required_level": 11,
		"max_per_habitat": 2,
		"xp": 32
	}
}

const RECIPES: Dictionary = {
	"chicken_feed": {"name": "Chicken Feed", "icon": "feed", "group": "feed_mill", "duration": 30, "inputs": {"wheat": 2, "corn": 1}, "outputs": {"chicken_feed": 3}, "xp": 3, "required_level": 1},
	"cow_feed": {"name": "Cow Feed", "icon": "feed", "group": "feed_mill", "duration": 75, "inputs": {"corn": 2, "soybean": 1}, "outputs": {"cow_feed": 3}, "xp": 5, "required_level": 3},
	"sheep_feed": {"name": "Sheep Feed", "icon": "feed", "group": "feed_mill", "duration": 120, "inputs": {"wheat": 2, "soybean": 2}, "outputs": {"sheep_feed": 3}, "xp": 7, "required_level": 6},
	"goat_feed": {"name": "Goat Feed", "icon": "feed", "group": "feed_mill", "duration": 180, "inputs": {"carrot": 2, "soybean": 2}, "outputs": {"goat_feed": 3}, "xp": 9, "required_level": 9},
	"flour": {"name": "Stone-Ground Flour", "icon": "flour", "group": "windmill", "duration": 60, "inputs": {"wheat": 3}, "outputs": {"flour": 2}, "xp": 4, "required_level": 2},
	"brown_sugar": {"name": "Brown Sugar", "icon": "sugar", "group": "sugar_mill", "duration": 150, "inputs": {"sugarcane": 3}, "outputs": {"brown_sugar": 2}, "xp": 7, "required_level": 4},
	"cream": {"name": "Fresh Cream", "icon": "cream", "group": "dairy", "duration": 90, "inputs": {"milk": 1}, "outputs": {"cream": 1}, "xp": 6, "required_level": 4},
	"butter": {"name": "Golden Butter", "icon": "butter", "group": "dairy", "duration": 180, "inputs": {"milk": 2}, "outputs": {"butter": 1}, "xp": 9, "required_level": 5},
	"cheese": {"name": "Farmhouse Cheese", "icon": "cheese", "group": "dairy", "duration": 360, "inputs": {"milk": 3}, "outputs": {"cheese": 1}, "xp": 14, "required_level": 6},
	"bread": {"name": "Country Bread", "icon": "bread", "group": "bakery", "duration": 75, "inputs": {"flour": 2, "egg": 1}, "outputs": {"bread": 1}, "xp": 8, "required_level": 2},
	"cornbread": {"name": "Honey Cornbread", "icon": "bread", "group": "bakery", "duration": 180, "inputs": {"corn": 3, "egg": 1}, "outputs": {"cornbread": 1}, "xp": 12, "required_level": 4},
	"carrot_muffin": {"name": "Carrot Muffin", "icon": "muffin", "group": "bakery", "duration": 240, "inputs": {"flour": 1, "carrot": 2, "egg": 1}, "outputs": {"carrot_muffin": 1}, "xp": 15, "required_level": 5},
	"strawberry_jam": {"name": "Strawberry Jam", "icon": "jam", "group": "preserves", "duration": 360, "inputs": {"strawberry": 3, "brown_sugar": 1}, "outputs": {"strawberry_jam": 1}, "xp": 18, "required_level": 6},
	"tomato_sauce": {"name": "Tomato Sauce", "icon": "sauce", "group": "preserves", "duration": 420, "inputs": {"tomato": 4}, "outputs": {"tomato_sauce": 2}, "xp": 20, "required_level": 7},
	"apple_pie": {"name": "Apple Pie", "icon": "pie", "group": "bakery", "duration": 600, "inputs": {"apple": 3, "flour": 2, "butter": 1}, "outputs": {"apple_pie": 1}, "xp": 26, "required_level": 8},
	"pumpkin_soup": {"name": "Pumpkin Soup", "icon": "soup", "group": "kitchen", "duration": 720, "inputs": {"pumpkin": 2, "cream": 1}, "outputs": {"pumpkin_soup": 1}, "xp": 30, "required_level": 9},
	"sunflower_oil": {"name": "Sunflower Oil", "icon": "oil", "group": "press", "duration": 540, "inputs": {"sunflower": 3}, "outputs": {"sunflower_oil": 1}, "xp": 25, "required_level": 11},
	"yarn": {"name": "Wool Yarn", "icon": "yarn", "group": "loom", "duration": 480, "inputs": {"wool": 2}, "outputs": {"yarn": 1}, "xp": 23, "required_level": 8},
	"cotton_fabric": {"name": "Cotton Fabric", "icon": "fabric", "group": "loom", "duration": 660, "inputs": {"cotton": 3}, "outputs": {"cotton_fabric": 1}, "xp": 28, "required_level": 10},
	"lavender_candle": {"name": "Lavender Candle", "icon": "candle", "group": "craft_shop", "duration": 900, "inputs": {"lavender": 3, "honey": 1}, "outputs": {"lavender_candle": 1}, "xp": 34, "required_level": 9},
	"wool_scarf": {"name": "Wool Scarf", "icon": "scarf", "group": "loom", "duration": 1200, "inputs": {"yarn": 2}, "outputs": {"wool_scarf": 1}, "xp": 42, "required_level": 11},
	"market_tote": {"name": "Market Tote", "icon": "bag", "group": "loom", "duration": 1500, "inputs": {"cotton_fabric": 2}, "outputs": {"market_tote": 1}, "xp": 48, "required_level": 12},
	"berry_tart": {"name": "Berry Tart", "icon": "tart", "group": "bakery", "duration": 960, "inputs": {"blueberry": 2, "flour": 2, "cream": 1}, "outputs": {"berry_tart": 1}, "xp": 45, "required_level": 12},
	"blueberry_tea": {"name": "Blueberry Tea", "icon": "tea", "group": "tea_house", "duration": 1080, "inputs": {"tea_leaf": 2, "blueberry": 2, "honey": 1}, "outputs": {"blueberry_tea": 1}, "xp": 52, "required_level": 13},
	"hot_chocolate": {"name": "Hot Chocolate", "icon": "cocoa", "group": "tea_house", "duration": 1800, "inputs": {"cocoa": 2, "milk": 2, "brown_sugar": 1}, "outputs": {"hot_chocolate": 1}, "xp": 65, "required_level": 15},
	"festival_cake": {"name": "Festival Cake", "icon": "cake", "group": "bakery", "duration": 2400, "inputs": {"flour": 3, "egg": 3, "cream": 2, "strawberry": 3}, "outputs": {"festival_cake": 1}, "xp": 85, "required_level": 14}
}

const FARM_BUILDINGS: Dictionary = {
	"farm_plot": {"kind": "field", "group": "field", "slots": 1, "required_level": 1},
	"feed_mill": {"kind": "machine", "group": "feed_mill", "slots": 2, "required_level": 1},
	"chicken_coop": {"kind": "habitat", "group": "chicken_coop", "animal": "chicken", "slots": 4, "required_level": 2},
	"windmill": {"kind": "machine", "group": "windmill", "slots": 2, "required_level": 2},
	"bakery": {"kind": "machine", "group": "bakery", "slots": 2, "required_level": 2},
	"cow_pasture": {"kind": "habitat", "group": "cow_pasture", "animal": "cow", "slots": 3, "required_level": 4},
	"dairy": {"kind": "machine", "group": "dairy", "slots": 2, "required_level": 4},
	"sugar_mill": {"kind": "machine", "group": "sugar_mill", "slots": 2, "required_level": 4},
	"preserves_kitchen": {"kind": "machine", "group": "preserves", "slots": 2, "required_level": 6},
	"sheep_pen": {"kind": "habitat", "group": "sheep_pen", "animal": "sheep", "slots": 3, "required_level": 7},
	"loom": {"kind": "machine", "group": "loom", "slots": 2, "required_level": 8},
	"farm_kitchen": {"kind": "machine", "group": "kitchen", "slots": 2, "required_level": 9},
	"goat_yard": {"kind": "habitat", "group": "goat_yard", "animal": "goat", "slots": 3, "required_level": 10},
	"oil_press": {"kind": "machine", "group": "press", "slots": 2, "required_level": 11},
	"bee_garden": {"kind": "habitat", "group": "bee_garden", "animal": "bee", "slots": 2, "required_level": 11},
	"craft_workshop": {"kind": "machine", "group": "craft_shop", "slots": 3, "required_level": 9},
	"tea_house": {"kind": "machine", "group": "tea_house", "slots": 2, "required_level": 13}
}

const DELIVERY_ARCHETYPES: Array[Dictionary] = [
	{"id": "bakery_breakfast", "name": "Breakfast Basket", "character": "Mara the Baker", "icon": "bread", "min_level": 1, "categories": ["crop", "product"], "item_count": [1, 2], "quantity": [2, 5], "coin_multiplier": 1.25, "xp_multiplier": 1.0, "weight": 18},
	{"id": "school_lunch", "name": "School Lunch Crates", "character": "Coach Rowan", "icon": "box", "min_level": 2, "categories": ["crop", "animal"], "item_count": [2, 3], "quantity": [2, 4], "coin_multiplier": 1.32, "xp_multiplier": 1.1, "weight": 16},
	{"id": "market_stall", "name": "Saturday Market", "character": "June the Merchant", "icon": "stall", "min_level": 2, "categories": ["crop", "ingredient"], "item_count": [2, 3], "quantity": [2, 5], "coin_multiplier": 1.40, "xp_multiplier": 1.0, "weight": 18},
	{"id": "picnic_party", "name": "Picnic on the Green", "character": "The Finch Family", "icon": "basket", "min_level": 3, "categories": ["product", "animal"], "item_count": [2, 3], "quantity": [1, 3], "coin_multiplier": 1.48, "xp_multiplier": 1.2, "weight": 14},
	{"id": "builder_break", "name": "Builder's Tea Break", "character": "Foreman Bea", "icon": "hammer", "min_level": 4, "categories": ["product", "crop"], "item_count": [2, 3], "quantity": [1, 4], "coin_multiplier": 1.38, "xp_multiplier": 1.3, "weight": 14},
	{"id": "riverboat", "name": "Riverboat Pantry", "character": "Captain Niko", "icon": "boat", "min_level": 5, "categories": ["ingredient", "product"], "item_count": [2, 4], "quantity": [1, 3], "coin_multiplier": 1.62, "xp_multiplier": 1.2, "weight": 11},
	{"id": "garden_club", "name": "Garden Club Social", "character": "Ms. Clover", "icon": "flower", "min_level": 6, "categories": ["crop", "product"], "item_count": [3, 4], "quantity": [1, 4], "coin_multiplier": 1.55, "xp_multiplier": 1.35, "weight": 12},
	{"id": "hotel_pantry", "name": "Hilltop Hotel Pantry", "character": "Concierge Emil", "icon": "home", "min_level": 7, "categories": ["animal", "ingredient", "product"], "item_count": [3, 4], "quantity": [1, 3], "coin_multiplier": 1.72, "xp_multiplier": 1.35, "weight": 10},
	{"id": "festival_booth", "name": "Festival Food Booth", "character": "Tessa the Planner", "icon": "star", "min_level": 8, "categories": ["product"], "item_count": [2, 4], "quantity": [1, 2], "coin_multiplier": 1.86, "xp_multiplier": 1.5, "weight": 9},
	{"id": "train_cargo", "name": "Morning Train Cargo", "character": "Conductor Sol", "icon": "station", "min_level": 9, "categories": ["crop", "ingredient", "product"], "item_count": [3, 5], "quantity": [1, 4], "coin_multiplier": 1.74, "xp_multiplier": 1.55, "weight": 9},
	{"id": "artist_retreat", "name": "Artist Retreat Supplies", "character": "Painter Lio", "icon": "sparkle", "min_level": 10, "categories": ["product", "ingredient"], "item_count": [2, 4], "quantity": [1, 3], "coin_multiplier": 1.92, "xp_multiplier": 1.6, "weight": 7},
	{"id": "harbor_cafe", "name": "Harbor Café Special", "character": "Chef Amara", "icon": "tea", "min_level": 12, "categories": ["product"], "item_count": [3, 4], "quantity": [1, 2], "coin_multiplier": 2.05, "xp_multiplier": 1.7, "weight": 6},
	{"id": "mayors_table", "name": "Mayor's Celebration Table", "character": "Mayor Hazel", "icon": "crown", "min_level": 14, "categories": ["product"], "item_count": [4, 5], "quantity": [1, 2], "coin_multiplier": 2.25, "xp_multiplier": 1.9, "weight": 4}
]

const BARN_UPGRADES: Array[Dictionary] = [
	{"level": 1, "capacity": 80, "cost": {}},
	{"level": 2, "capacity": 110, "cost": {"coins": 350, "mallet": 1}},
	{"level": 3, "capacity": 145, "cost": {"coins": 700, "mallet": 2, "marker_stake": 1}},
	{"level": 4, "capacity": 185, "cost": {"coins": 1400, "mallet": 2, "saw": 1}},
	{"level": 5, "capacity": 230, "cost": {"coins": 2600, "mallet": 3, "saw": 2}},
	{"level": 6, "capacity": 280, "cost": {"coins": 4800, "mallet": 4, "saw": 3, "shovel": 2}},
	{"level": 7, "capacity": 340, "cost": {"coins": 8200, "mallet": 5, "saw": 4, "shovel": 3}},
	{"level": 8, "capacity": 410, "cost": {"coins": 13500, "mallet": 6, "saw": 5, "shovel": 4}}
]

const CROP_MASTERY_TIERS: Array[Dictionary] = [
	{"tier": 1, "harvests": 10, "yield_bonus": 0, "time_multiplier": 0.98, "reward": {"coins": 40}},
	{"tier": 2, "harvests": 35, "yield_bonus": 1, "time_multiplier": 0.96, "reward": {"strides": 4}},
	{"tier": 3, "harvests": 90, "yield_bonus": 1, "time_multiplier": 0.92, "reward": {"coins": 180}},
	{"tier": 4, "harvests": 200, "yield_bonus": 2, "time_multiplier": 0.88, "reward": {"strides": 12}},
	{"tier": 5, "harvests": 450, "yield_bonus": 3, "time_multiplier": 0.82, "reward": {"coins": 800, "strides": 20}}
]

static func get_crop(crop_id: String) -> Dictionary:
	return Dictionary(CROPS.get(crop_id, {})).duplicate(true)

static func get_good(good_id: String) -> Dictionary:
	return Dictionary(GOODS.get(good_id, {})).duplicate(true)

static func get_animal(animal_id: String) -> Dictionary:
	return Dictionary(ANIMALS.get(animal_id, {})).duplicate(true)

static func get_recipe(recipe_id: String) -> Dictionary:
	return Dictionary(RECIPES.get(recipe_id, {})).duplicate(true)

static func get_farm_building(catalog_id: String) -> Dictionary:
	return Dictionary(FARM_BUILDINGS.get(catalog_id, {})).duplicate(true)

static func crop_ids_for_level(level: int) -> Array[String]:
	var result: Array[String] = []
	for crop_id: String in CROPS:
		if int(CROPS[crop_id].get("required_level", 1)) <= level:
			result.append(crop_id)
	result.sort_custom(func(a: String, b: String) -> bool:
		var a_level := int(CROPS[a].get("required_level", 1))
		var b_level := int(CROPS[b].get("required_level", 1))
		return String(CROPS[a].get("name", a)) < String(CROPS[b].get("name", b)) if a_level == b_level else a_level < b_level
	)
	return result

static func recipes_for_group(group_id: String, level: int = 999) -> Array[String]:
	var result: Array[String] = []
	for recipe_id: String in RECIPES:
		var recipe: Dictionary = RECIPES[recipe_id]
		if String(recipe.get("group", "")) == group_id and int(recipe.get("required_level", 1)) <= level:
			result.append(recipe_id)
	result.sort_custom(func(a: String, b: String) -> bool:
		var a_level := int(RECIPES[a].get("required_level", 1))
		var b_level := int(RECIPES[b].get("required_level", 1))
		return int(RECIPES[a].get("duration", 0)) < int(RECIPES[b].get("duration", 0)) if a_level == b_level else a_level < b_level
	)
	return result

static func goods_in_category(category: String, level: int = 999) -> Array[String]:
	var result: Array[String] = []
	for good_id: String in GOODS:
		if String(GOODS[good_id].get("category", "")) != category:
			continue
		var required := 1
		if CROPS.has(good_id):
			required = int(CROPS[good_id].get("required_level", 1))
		else:
			for recipe_id: String in RECIPES:
				if Dictionary(RECIPES[recipe_id].get("outputs", {})).has(good_id):
					required = int(RECIPES[recipe_id].get("required_level", 1))
					break
		if required <= level:
			result.append(good_id)
	return result

static func barn_upgrade(level: int) -> Dictionary:
	if level < 1 or level > BARN_UPGRADES.size():
		return {}
	return BARN_UPGRADES[level - 1].duplicate(true)

static func next_barn_upgrade(current_level: int) -> Dictionary:
	return barn_upgrade(current_level + 1)

static func crop_mastery_for_harvests(harvests: int) -> Dictionary:
	var result: Dictionary = {"tier": 0, "yield_bonus": 0, "time_multiplier": 1.0, "reward": {}}
	for tier: Dictionary in CROP_MASTERY_TIERS:
		if harvests >= int(tier.get("harvests", 0)):
			result = tier.duplicate(true)
	return result

static func base_order_value(items: Dictionary) -> int:
	var total := 0
	for good_id: String in items:
		total += int(GOODS.get(good_id, {}).get("sell_price", 1)) * maxi(0, int(items[good_id]))
	return total

static func validate_catalog() -> Array[String]:
	var errors: Array[String] = []
	for crop_id: String in CROPS:
		var crop: Dictionary = CROPS[crop_id]
		for key: String in ["name", "icon", "color", "seed_cost", "grow_seconds", "base_yield", "required_level"]:
			if not crop.has(key):
				errors.append("crop %s missing %s" % [crop_id, key])
		if not GOODS.has(crop_id):
			errors.append("crop %s has no matching good" % crop_id)
		if int(crop.get("grow_seconds", 0)) <= 0 or int(crop.get("base_yield", 0)) <= 0:
			errors.append("crop %s has invalid growth balance" % crop_id)
		if not String(crop.get("color", "")).is_valid_html_color():
			errors.append("crop %s has invalid color" % crop_id)
	for good_id: String in GOODS:
		var good: Dictionary = GOODS[good_id]
		if int(good.get("stack", 0)) <= 0:
			errors.append("good %s has invalid stack" % good_id)
		if int(good.get("sell_price", -1)) < 0:
			errors.append("good %s has invalid price" % good_id)
	for animal_id: String in ANIMALS:
		var animal: Dictionary = ANIMALS[animal_id]
		if not FARM_BUILDINGS.has(String(animal.get("habitat", ""))):
			errors.append("animal %s has unknown habitat" % animal_id)
		for good_id: String in Dictionary(animal.get("feed", {})):
			if not GOODS.has(good_id):
				errors.append("animal %s consumes unknown good %s" % [animal_id, good_id])
		for good_id: String in Dictionary(animal.get("product", {})):
			if not GOODS.has(good_id):
				errors.append("animal %s creates unknown good %s" % [animal_id, good_id])
	for recipe_id: String in RECIPES:
		var recipe: Dictionary = RECIPES[recipe_id]
		if int(recipe.get("duration", 0)) <= 0:
			errors.append("recipe %s has invalid duration" % recipe_id)
		for side: String in ["inputs", "outputs"]:
			for good_id: String in Dictionary(recipe.get(side, {})):
				if not GOODS.has(good_id):
					errors.append("recipe %s references unknown good %s" % [recipe_id, good_id])
		var found_group := false
		for building_id: String in FARM_BUILDINGS:
			if String(FARM_BUILDINGS[building_id].get("group", "")) == String(recipe.get("group", "")):
				found_group = true
				break
		if not found_group:
			errors.append("recipe %s has no machine group" % recipe_id)
	return errors
