class_name StepCityFarmCollectionBook
extends RefCounted

## Tracks every rural good the player discovers and rewards both broad catalog
## completion and deep item mastery. Counts are lifetime-only and never decrease
## when goods are sold, delivered, or submitted to the fair.

signal good_discovered(good_id: String)
signal mastery_tier_unlocked(good_id: String, tier: int)
signal collection_completed(collection_id: String)
signal collection_claimed(collection_id: String, reward: Dictionary)
signal mastery_claimed(good_id: String, tier: int, reward: Dictionary)
signal book_changed

const SCHEMA_VERSION := 1
const MAX_HISTORY := 240

const MASTERY_TARGETS: Array[int] = [10, 40, 150, 500]
const MASTERY_REWARDS: Array[Dictionary] = [
	{"coins": 30},
	{"strides": 3},
	{"coins": 220, "farm_xp": 25},
	{"coins": 900, "strides": 12, "farm_xp": 80}
]

const COLLECTIONS: Dictionary = {
	"starter_harvest": {
		"name": "Starter Harvest", "description": "The crops that begin every valley farm.", "icon": "wheat", "color": "#E3AE3E",
		"goods": ["wheat", "corn", "carrot", "soybean"], "reward": {"coins": 120, "strides": 3, "farm_xp": 25}
	},
	"sweet_fields": {
		"name": "Sweet Fields", "description": "Colorful fruit and sugar crops.", "icon": "strawberry", "color": "#E76772",
		"goods": ["sugarcane", "strawberry", "apple", "blueberry", "cocoa"], "reward": {"coins": 300, "strides": 7, "farm_xp": 55}
	},
	"market_garden": {
		"name": "Market Garden", "description": "Vegetables and flowers for the town market.", "icon": "flower", "color": "#72A85E",
		"goods": ["tomato", "lavender", "pumpkin", "sunflower", "tea_leaf"], "reward": {"coins": 340, "strides": 8, "farm_xp": 60}
	},
	"farmyard_friends": {
		"name": "Farmyard Friends", "description": "Fresh goods gathered from happy animals.", "icon": "heart", "color": "#DA837A",
		"goods": ["egg", "milk", "wool", "honey", "goat_milk"], "reward": {"coins": 380, "strides": 9, "farm_xp": 70}
	},
	"feed_room": {
		"name": "Feed Room", "description": "Every carefully mixed animal feed.", "icon": "feed", "color": "#9BB85D",
		"goods": ["chicken_feed", "cow_feed", "sheep_feed", "goat_feed"], "reward": {"coins": 240, "strides": 6, "farm_xp": 45}
	},
	"pantry_staples": {
		"name": "Pantry Staples", "description": "Useful ingredients from the valley's makers.", "icon": "crate", "color": "#C99865",
		"goods": ["flour", "brown_sugar", "cream", "butter", "cheese", "sunflower_oil"], "reward": {"coins": 480, "strides": 11, "farm_xp": 85}
	},
	"weavers_shelf": {
		"name": "Weaver's Shelf", "description": "Soft fibers and handmade textiles.", "icon": "yarn", "color": "#9C7CC4",
		"goods": ["cotton", "yarn", "cotton_fabric", "wool_scarf", "market_tote"], "reward": {"coins": 560, "strides": 13, "farm_xp": 95}
	},
	"bakery_window": {
		"name": "Bakery Window", "description": "Baked treats for every valley celebration.", "icon": "bread", "color": "#C98249",
		"goods": ["bread", "cornbread", "carrot_muffin", "apple_pie", "berry_tart", "festival_cake"], "reward": {"coins": 750, "strides": 16, "farm_xp": 125}
	},
	"country_kitchen": {
		"name": "Country Kitchen", "description": "Preserves, warm dishes, and special drinks.", "icon": "soup", "color": "#D66F4F",
		"goods": ["strawberry_jam", "tomato_sauce", "pumpkin_soup", "blueberry_tea", "hot_chocolate"], "reward": {"coins": 680, "strides": 15, "farm_xp": 115}
	},
	"artisan_gifts": {
		"name": "Artisan Gifts", "description": "Rare handmade goods worthy of a festival stall.", "icon": "gift", "color": "#CB719B",
		"goods": ["lavender_candle", "wool_scarf", "market_tote", "festival_cake"], "reward": {"coins": 900, "strides": 20, "land_deed": 1, "farm_xp": 150}
	}
}

var lifetime_quantities: Dictionary = {}
var discovered_goods: Array[String] = []
var unlocked_mastery_tiers: Dictionary = {}
var claimed_mastery_tiers: Dictionary = {}
var completed_collections: Array[String] = []
var claimed_collections: Array[String] = []
var source_totals: Dictionary = {}
var history: Array[Dictionary] = []
var lifetime_entries_recorded := 0

func initialize(starter_goods: Dictionary = {}) -> void:
	lifetime_quantities.clear()
	discovered_goods.clear()
	unlocked_mastery_tiers.clear()
	claimed_mastery_tiers.clear()
	completed_collections.clear()
	claimed_collections.clear()
	source_totals.clear()
	history.clear()
	lifetime_entries_recorded = 0
	if not starter_goods.is_empty():
		record_items(starter_goods, "starter_barn")

func record_good(good_id: String, quantity: int, source: String = "farm") -> Dictionary:
	return record_items({good_id: quantity}, source)

func record_items(items: Dictionary, source: String = "farm") -> Dictionary:
	var accepted: Dictionary = {}
	var discoveries: Array[String] = []
	var mastery_unlocks: Array[Dictionary] = []
	var collection_unlocks: Array[String] = []
	for good_id: String in items:
		var quantity := maxi(0, int(items[good_id]))
		if quantity <= 0 or not StepCityRuralCatalog.GOODS.has(good_id):
			continue
		accepted[good_id] = quantity
		var previous := int(lifetime_quantities.get(good_id, 0))
		lifetime_quantities[good_id] = previous + quantity
		lifetime_entries_recorded += quantity
		if good_id not in discovered_goods:
			discovered_goods.append(good_id)
			discoveries.append(good_id)
			good_discovered.emit(good_id)
		var old_tier := _tier_for_quantity(previous)
		var new_tier := _tier_for_quantity(previous + quantity)
		if new_tier > old_tier:
			unlocked_mastery_tiers[good_id] = new_tier
			for tier in range(old_tier + 1, new_tier + 1):
				mastery_unlocks.append({"good_id": good_id, "tier": tier})
				mastery_tier_unlocked.emit(good_id, tier)
	if accepted.is_empty():
		return {"ok": false, "reason": "no_valid_goods", "message": "No collection-book goods were recorded."}
	source_totals[source] = int(source_totals.get(source, 0)) + _sum(accepted)
	for collection_id: String in COLLECTIONS:
		if collection_id in completed_collections:
			continue
		if _collection_is_complete(collection_id):
			completed_collections.append(collection_id)
			collection_unlocks.append(collection_id)
			collection_completed.emit(collection_id)
	_record("items_recorded", {"items": accepted, "source": source, "discoveries": discoveries, "mastery_unlocks": mastery_unlocks, "collection_unlocks": collection_unlocks})
	book_changed.emit()
	return {"ok": true, "items": accepted, "discoveries": discoveries, "mastery_unlocks": mastery_unlocks, "collection_unlocks": collection_unlocks}

func get_quantity(good_id: String) -> int:
	return maxi(0, int(lifetime_quantities.get(good_id, 0)))

func is_discovered(good_id: String) -> bool:
	return good_id in discovered_goods

func get_good_view(good_id: String) -> Dictionary:
	var good := StepCityRuralCatalog.get_good(good_id)
	if good.is_empty():
		return {}
	var quantity := get_quantity(good_id)
	var tier := _tier_for_quantity(quantity)
	var next_target := MASTERY_TARGETS[tier] if tier < MASTERY_TARGETS.size() else quantity
	var claimed := _claimed_tiers(good_id)
	var claimable: Array[int] = []
	for unlocked_tier in range(1, tier + 1):
		if unlocked_tier not in claimed:
			claimable.append(unlocked_tier)
	good["id"] = good_id
	good["discovered"] = good_id in discovered_goods
	good["lifetime_quantity"] = quantity
	good["mastery_tier"] = tier
	good["next_target"] = next_target
	good["mastery_progress"] = clampf(float(quantity) / float(maxi(1, next_target)), 0.0, 1.0) if tier < MASTERY_TARGETS.size() else 1.0
	good["claimed_tiers"] = claimed
	good["claimable_tiers"] = claimable
	return good

func get_goods(category: String = "", discovered_only: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for good_id: String in StepCityRuralCatalog.GOODS:
		var good: Dictionary = StepCityRuralCatalog.GOODS[good_id]
		if not category.is_empty() and String(good.get("category", "")) != category:
			continue
		if discovered_only and good_id not in discovered_goods:
			continue
		result.append(get_good_view(good_id))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.get("discovered", false)) != bool(b.get("discovered", false)):
			return bool(a.get("discovered", false))
		return String(a.get("name", "")) < String(b.get("name", ""))
	)
	return result

func claim_mastery(good_id: String, tier: int) -> Dictionary:
	if not StepCityRuralCatalog.GOODS.has(good_id) or tier < 1 or tier > MASTERY_TARGETS.size():
		return _failure("mastery_not_found", "That item mastery reward is unavailable.")
	if _tier_for_quantity(get_quantity(good_id)) < tier:
		return _failure("mastery_locked", "Collect more of this item to unlock that mastery tier.")
	var claimed := _claimed_tiers(good_id)
	if tier in claimed:
		return _failure("already_claimed", "That item mastery reward was already claimed.")
	claimed.append(tier)
	claimed_mastery_tiers[good_id] = claimed
	var reward: Dictionary = MASTERY_REWARDS[tier - 1].duplicate(true)
	_record("mastery_claimed", {"good_id": good_id, "tier": tier, "reward": reward})
	mastery_claimed.emit(good_id, tier, reward.duplicate(true))
	book_changed.emit()
	return _reward_result(reward, {"good_id": good_id, "tier": tier})

func get_collection_view(collection_id: String) -> Dictionary:
	if not COLLECTIONS.has(collection_id):
		return {}
	var collection: Dictionary = COLLECTIONS[collection_id].duplicate(true)
	var item_views: Array[Dictionary] = []
	var discovered_count := 0
	for good_id: String in collection.get("goods", []):
		var good := get_good_view(good_id)
		if bool(good.get("discovered", false)):
			discovered_count += 1
		item_views.append(good)
	collection["id"] = collection_id
	collection["item_views"] = item_views
	collection["discovered"] = discovered_count
	collection["target"] = item_views.size()
	collection["progress"] = float(discovered_count) / float(maxi(1, item_views.size()))
	collection["complete"] = collection_id in completed_collections
	collection["claimed"] = collection_id in claimed_collections
	collection["claimable"] = collection_id in completed_collections and collection_id not in claimed_collections
	return collection

func get_collections() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for collection_id: String in COLLECTIONS:
		result.append(get_collection_view(collection_id))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.get("claimable", false)) != bool(b.get("claimable", false)):
			return bool(a.get("claimable", false))
		if float(a.get("progress", 0.0)) != float(b.get("progress", 0.0)):
			return float(a.get("progress", 0.0)) > float(b.get("progress", 0.0))
		return String(a.get("name", "")) < String(b.get("name", ""))
	)
	return result

func claim_collection(collection_id: String) -> Dictionary:
	if not COLLECTIONS.has(collection_id):
		return _failure("collection_not_found", "That collection is unavailable.")
	if collection_id not in completed_collections:
		return _failure("collection_incomplete", "Discover every item in this collection first.")
	if collection_id in claimed_collections:
		return _failure("already_claimed", "That collection reward was already claimed.")
	claimed_collections.append(collection_id)
	var reward: Dictionary = COLLECTIONS[collection_id].get("reward", {}).duplicate(true)
	_record("collection_claimed", {"collection_id": collection_id, "reward": reward})
	collection_claimed.emit(collection_id, reward.duplicate(true))
	book_changed.emit()
	return _reward_result(reward, {"collection_id": collection_id})

func get_summary() -> Dictionary:
	var mastery_claims := 0
	for good_id: String in discovered_goods:
		mastery_claims += Array(get_good_view(good_id).get("claimable_tiers", [])).size()
	var collection_claims := 0
	for collection_id: String in completed_collections:
		if collection_id not in claimed_collections:
			collection_claims += 1
	return {
		"discovered": discovered_goods.size(),
		"total_goods": StepCityRuralCatalog.GOODS.size(),
		"discovery_progress": float(discovered_goods.size()) / float(maxi(1, StepCityRuralCatalog.GOODS.size())),
		"collections_complete": completed_collections.size(),
		"total_collections": COLLECTIONS.size(),
		"claimable_collections": collection_claims,
		"claimable_mastery": mastery_claims,
		"lifetime_entries_recorded": lifetime_entries_recorded,
		"source_totals": source_totals.duplicate(true)
	}

func validate_state() -> Array[String]:
	var errors: Array[String] = []
	for good_id: String in lifetime_quantities:
		if not StepCityRuralCatalog.GOODS.has(good_id): errors.append("collection book has unknown good %s" % good_id)
		if int(lifetime_quantities[good_id]) < 0: errors.append("collection book has negative quantity %s" % good_id)
	for good_id: String in discovered_goods:
		if not StepCityRuralCatalog.GOODS.has(good_id): errors.append("discovery has unknown good %s" % good_id)
	for collection_id: String in completed_collections:
		if not COLLECTIONS.has(collection_id): errors.append("unknown completed collection %s" % collection_id)
	for collection_id: String in claimed_collections:
		if collection_id not in completed_collections: errors.append("claimed collection %s is not complete" % collection_id)
	return errors

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "lifetime_quantities": lifetime_quantities.duplicate(true), "discovered_goods": discovered_goods.duplicate(), "unlocked_mastery_tiers": unlocked_mastery_tiers.duplicate(true), "claimed_mastery_tiers": claimed_mastery_tiers.duplicate(true), "completed_collections": completed_collections.duplicate(), "claimed_collections": claimed_collections.duplicate(), "source_totals": source_totals.duplicate(true), "history": history.duplicate(true), "lifetime_entries_recorded": lifetime_entries_recorded}

func restore(data: Dictionary) -> Dictionary:
	lifetime_quantities = Dictionary(data.get("lifetime_quantities", {})).duplicate(true) if data.get("lifetime_quantities", {}) is Dictionary else {}
	discovered_goods = _string_array(data.get("discovered_goods", []))
	unlocked_mastery_tiers = Dictionary(data.get("unlocked_mastery_tiers", {})).duplicate(true) if data.get("unlocked_mastery_tiers", {}) is Dictionary else {}
	claimed_mastery_tiers = Dictionary(data.get("claimed_mastery_tiers", {})).duplicate(true) if data.get("claimed_mastery_tiers", {}) is Dictionary else {}
	completed_collections = _string_array(data.get("completed_collections", []))
	claimed_collections = _string_array(data.get("claimed_collections", []))
	source_totals = Dictionary(data.get("source_totals", {})).duplicate(true) if data.get("source_totals", {}) is Dictionary else {}
	history.clear()
	for entry: Variant in data.get("history", []):
		if entry is Dictionary: history.append(Dictionary(entry).duplicate(true))
	lifetime_entries_recorded = maxi(0, int(data.get("lifetime_entries_recorded", _sum(lifetime_quantities))))
	_trim_history()
	var errors := validate_state()
	if not errors.is_empty(): return {"ok": false, "reason": "invalid_collection_book", "errors": errors}
	book_changed.emit()
	return {"ok": true}

func _collection_is_complete(collection_id: String) -> bool:
	for good_id: String in COLLECTIONS[collection_id].get("goods", []):
		if good_id not in discovered_goods: return false
	return true

func _tier_for_quantity(quantity: int) -> int:
	var tier := 0
	for target: int in MASTERY_TARGETS:
		if quantity >= target: tier += 1
	return tier

func _claimed_tiers(good_id: String) -> Array[int]:
	var result: Array[int] = []
	for value: Variant in claimed_mastery_tiers.get(good_id, []): result.append(int(value))
	return result

func _reward_result(reward: Dictionary, extra: Dictionary) -> Dictionary:
	var result := {"ok": true, "reward": reward.duplicate(true), "primary_reward": {}, "material_reward": {}, "farm_xp": int(reward.get("farm_xp", 0))}
	for resource_id: String in reward:
		if resource_id in ["coins", "strides"]: result["primary_reward"][resource_id] = int(reward[resource_id])
		elif resource_id != "farm_xp": result["material_reward"][resource_id] = int(reward[resource_id])
	result.merge(extra, true)
	return result

func _sum(items: Dictionary) -> int:
	var total := 0
	for key: String in items: total += maxi(0, int(items[key]))
	return total

func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	for item: Variant in value: result.append(String(item))
	return result

func _record(action: String, payload: Dictionary) -> void:
	history.append({"action": action, "payload": payload.duplicate(true), "occurred_at": int(Time.get_unix_time_from_system())})
	_trim_history()

func _trim_history() -> void:
	while history.size() > MAX_HISTORY: history.pop_front()

func _failure(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}
