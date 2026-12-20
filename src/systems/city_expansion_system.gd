class_name StepCityExpansionSystem
extends RefCounted

## District expansion state, requirements, purchases, and grid bounds.

signal district_available(district_id: String)
signal district_unlocked(district_id: String, new_grid_size: Vector2i)
signal expansion_state_changed()

const SCHEMA_VERSION := 1
const DISTRICTS: Dictionary = {
	"meadow_center": {"name": "Meadow Center", "order": 0, "bounds": Rect2i(0, 0, 10, 10), "required_level": 1, "cost": {}},
	"sunrise_fields": {"name": "Sunrise Fields", "order": 1, "bounds": Rect2i(10, 0, 6, 10), "required_level": 5, "required_rating": 1.5, "cost": {"coins": 2200, "strides": 120, "wood": 12}},
	"willow_bank": {"name": "Willow Bank", "order": 2, "bounds": Rect2i(0, 10, 16, 6), "required_level": 8, "required_rating": 2.2, "cost": {"coins": 5200, "strides": 260, "stone": 18}},
	"amber_hills": {"name": "Amber Hills", "order": 3, "bounds": Rect2i(16, 0, 6, 16), "required_level": 12, "required_rating": 3.0, "cost": {"coins": 11000, "strides": 500, "wood": 30, "stone": 25}},
	"moonlight_cove": {"name": "Moonlight Cove", "order": 4, "bounds": Rect2i(0, 16, 22, 6), "required_level": 18, "required_rating": 3.8, "cost": {"coins": 24000, "strides": 900, "wood": 45, "stone": 45}},
	"cloudtop_gardens": {"name": "Cloudtop Gardens", "order": 5, "bounds": Rect2i(22, 0, 6, 22), "required_level": 25, "required_rating": 4.4, "cost": {"coins": 50000, "strides": 1500, "gems": 12, "stone": 70}}
}

var unlocked: Array[String] = ["meadow_center"]
var announced_available: Array[String] = []
var unlocked_at: Dictionary = {"meadow_center": 0}

func evaluate_available(player_level: int, city_rating: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for district_id: String in DISTRICTS:
		if district_id in unlocked: continue
		var district: Dictionary = DISTRICTS[district_id]
		if int(district.get("required_level", 1)) <= player_level and float(district.get("required_rating", 0.0)) <= city_rating and _previous_unlocked(int(district.get("order", 0))):
			var view := district.duplicate(true); view["id"] = district_id; result.append(view)
			if district_id not in announced_available: announced_available.append(district_id); district_available.emit(district_id)
	return result

func unlock(district_id: String, wallet: StepCityWallet, player_level: int, city_rating: float) -> Dictionary:
	if not DISTRICTS.has(district_id): return {"ok": false, "reason": "unknown_district"}
	if district_id in unlocked: return {"ok": false, "reason": "already_unlocked"}
	var available_ids: Array[String] = []
	for district: Dictionary in evaluate_available(player_level, city_rating): available_ids.append(String(district["id"]))
	if district_id not in available_ids: return {"ok": false, "reason": "requirements_not_met", "requirements": requirements(district_id, player_level, city_rating)}
	if wallet == null: return {"ok": false, "reason": "wallet_required"}
	var cost: Dictionary = DISTRICTS[district_id].get("cost", {})
	var spend := wallet.spend(cost, "district_expansion", "district:%s" % district_id)
	if not bool(spend.get("ok", false)): return spend
	unlocked.append(district_id); unlocked.sort_custom(func(a: String, b: String) -> bool: return int(DISTRICTS[a]["order"]) < int(DISTRICTS[b]["order"]))
	unlocked_at[district_id] = int(Time.get_unix_time_from_system())
	var size := get_grid_size(); district_unlocked.emit(district_id, size); expansion_state_changed.emit()
	return {"ok": true, "district_id": district_id, "grid_size": size, "cost": cost}

func requirements(district_id: String, player_level: int, city_rating: float) -> Dictionary:
	if not DISTRICTS.has(district_id): return {}
	var district: Dictionary = DISTRICTS[district_id]
	return {"level": {"required": int(district.get("required_level", 1)), "current": player_level, "met": player_level >= int(district.get("required_level", 1))}, "rating": {"required": float(district.get("required_rating", 0.0)), "current": city_rating, "met": city_rating >= float(district.get("required_rating", 0.0))}, "previous_district": {"met": _previous_unlocked(int(district.get("order", 0)))}, "cost": district.get("cost", {}).duplicate(true)}

func is_cell_unlocked(cell: Vector2i) -> bool:
	for district_id: String in unlocked:
		var bounds: Rect2i = DISTRICTS[district_id]["bounds"]
		if bounds.has_point(cell): return true
	return false

func get_grid_size() -> Vector2i:
	var max_x := 0; var max_y := 0
	for district_id: String in unlocked:
		var bounds: Rect2i = DISTRICTS[district_id]["bounds"]; max_x = maxi(max_x, bounds.end.x); max_y = maxi(max_y, bounds.end.y)
	return Vector2i(max_x, max_y)

func get_unlocked_view() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for district_id: String in unlocked:
		var view: Dictionary = DISTRICTS[district_id].duplicate(true); view["id"] = district_id; view["unlocked_at"] = int(unlocked_at.get(district_id, 0)); result.append(view)
	return result

func expansion_progress() -> Dictionary:
	return {"unlocked": unlocked.size(), "total": DISTRICTS.size(), "ratio": float(unlocked.size()) / float(DISTRICTS.size()), "grid_size": get_grid_size()}

func _previous_unlocked(order: int) -> bool:
	if order <= 0: return true
	for district_id: String in unlocked:
		if int(DISTRICTS[district_id].get("order", -1)) == order - 1: return true
	return false

func serialize() -> Dictionary: return {"schema_version": SCHEMA_VERSION, "unlocked": unlocked.duplicate(), "announced_available": announced_available.duplicate(), "unlocked_at": unlocked_at.duplicate(true)}
func restore(data: Dictionary) -> Dictionary:
	unlocked.clear(); for district_id: Variant in data.get("unlocked", ["meadow_center"]):
		if DISTRICTS.has(String(district_id)): unlocked.append(String(district_id))
	if "meadow_center" not in unlocked: unlocked.push_front("meadow_center")
	announced_available.clear(); for district_id: Variant in data.get("announced_available", []):
		if DISTRICTS.has(String(district_id)): announced_available.append(String(district_id))
	unlocked_at = data.get("unlocked_at", {}).duplicate(true) if data.get("unlocked_at", {}) is Dictionary else {"meadow_center": 0}; expansion_state_changed.emit(); return {"ok": true}
