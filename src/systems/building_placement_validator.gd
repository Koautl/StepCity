class_name StepCityPlacementValidator
extends RefCounted

## Pure placement validation shared by touch previews, construction commands, and
## backend verification. It handles rotated footprints, expansion bounds, reserved
## construction tiles, roads, and building-specific adjacency requirements.

const CARDINALS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

func validate(catalog_id: String, origin: Vector2i, rotation: int, buildings: Array[Dictionary], city: Dictionary, options: Dictionary = {}) -> Dictionary:
	var definition := StepCityContentCatalog.get_building(catalog_id)
	if definition.is_empty(): return {"ok": false, "reason": "unknown_building", "cells": []}
	var cells := footprint(catalog_id, origin, rotation)
	if cells.is_empty(): return {"ok": false, "reason": "invalid_footprint", "cells": []}
	var grid_width := int(city.get("grid_width", 10)); var grid_height := int(city.get("grid_height", 10))
	var unlocked_cells: Dictionary = options.get("unlocked_cells", {})
	var occupied := occupied_cells(buildings, String(options.get("ignore_building_id", "")))
	var reserved_cells: Dictionary = options.get("reserved_cells", {})
	for cell: Vector2i in cells:
		if cell.x < 0 or cell.y < 0 or cell.x >= grid_width or cell.y >= grid_height: return _result(false, "out_of_bounds", cells, cell)
		if not unlocked_cells.is_empty() and not unlocked_cells.has(cell_key(cell)): return _result(false, "district_locked", cells, cell)
		if occupied.has(cell_key(cell)): return _result(false, "occupied", cells, cell)
		if reserved_cells.has(cell_key(cell)): return _result(false, "reserved", cells, cell)
	var rules: Dictionary = definition.get("placement", {})
	if bool(rules.get("requires_road", false)) and not _touches_tag(cells, buildings, "road"): return _result(false, "road_required", cells)
	if bool(rules.get("requires_water", false)) and not _touches_terrain(cells, options.get("terrain", {}), "water"): return _result(false, "water_required", cells)
	if bool(rules.get("land_only", true)) and _overlaps_terrain(cells, options.get("terrain", {}), "water"): return _result(false, "land_required", cells)
	var forbidden_neighbors: Array = rules.get("forbidden_neighbor_tags", [])
	for tag: Variant in forbidden_neighbors:
		if _touches_tag(cells, buildings, String(tag)): return _result(false, "forbidden_neighbor:%s" % tag, cells)
	return {"ok": true, "reason": "valid", "cells": cells, "origin": origin, "rotation": posmod(rotation, 4), "catalog_id": catalog_id, "center": footprint_center(cells)}

func footprint(catalog_id: String, origin: Vector2i, rotation: int) -> Array[Vector2i]:
	var definition := StepCityContentCatalog.get_building(catalog_id)
	if definition.is_empty(): return []
	var size_data: Array = definition.get("size", [1, 1]); var width := int(size_data[0]); var height := int(size_data[1])
	if posmod(rotation, 4) % 2 == 1: var swap := width; width = height; height = swap
	var cells: Array[Vector2i] = []
	for x: int in width:
		for y: int in height: cells.append(origin + Vector2i(x, y))
	return cells

func occupied_cells(buildings: Array[Dictionary], ignore_building_id: String = "") -> Dictionary:
	var occupied: Dictionary = {}
	for building: Dictionary in buildings:
		if String(building.get("id", "")) == ignore_building_id: continue
		var catalog_id := String(building.get("catalog_id", "")); var origin := Vector2i(int(building.get("x", 0)), int(building.get("y", 0))); var rotation := int(building.get("rotation", 0))
		for cell: Vector2i in footprint(catalog_id, origin, rotation): occupied[cell_key(cell)] = String(building.get("id", ""))
	return occupied

func find_nearest_valid(catalog_id: String, preferred: Vector2i, rotation: int, buildings: Array[Dictionary], city: Dictionary, options: Dictionary = {}, max_radius: int = 12) -> Dictionary:
	var direct := validate(catalog_id, preferred, rotation, buildings, city, options)
	if bool(direct.get("ok", false)): return direct
	for radius: int in range(1, max_radius + 1):
		for x: int in range(-radius, radius + 1):
			for y: int in [-radius, radius]:
				var candidate := validate(catalog_id, preferred + Vector2i(x, y), rotation, buildings, city, options)
				if bool(candidate.get("ok", false)): return candidate
		for y: int in range(-radius + 1, radius):
			for x: int in [-radius, radius]:
				var candidate := validate(catalog_id, preferred + Vector2i(x, y), rotation, buildings, city, options)
				if bool(candidate.get("ok", false)): return candidate
	return {"ok": false, "reason": "no_valid_location", "searched_radius": max_radius}

func validate_move(building_id: String, new_origin: Vector2i, new_rotation: int, buildings: Array[Dictionary], city: Dictionary, options: Dictionary = {}) -> Dictionary:
	var target: Dictionary = {}
	for building: Dictionary in buildings:
		if String(building.get("id", "")) == building_id: target = building; break
	if target.is_empty(): return {"ok": false, "reason": "building_not_found"}
	var move_options := options.duplicate(true); move_options["ignore_building_id"] = building_id
	return validate(String(target.get("catalog_id", "")), new_origin, new_rotation, buildings, city, move_options)

func placement_score(cells: Array[Vector2i], buildings: Array[Dictionary], options: Dictionary = {}) -> Dictionary:
	var adjacency := 0; var nature_neighbors := 0; var shop_neighbors := 0; var open_edges := 0
	var index := _building_cell_index(buildings)
	for cell: Vector2i in cells:
		for direction: Vector2i in CARDINALS:
			var key := cell_key(cell + direction)
			if index.has(key):
				adjacency += 1; var category := String(index[key].get("category", "")); nature_neighbors += 1 if category == "Nature" else 0; shop_neighbors += 1 if category == "Shops" else 0
			else: open_edges += 1
	var road_bonus := 1 if _touches_terrain(cells, options.get("terrain", {}), "road") else 0
	return {"score": adjacency * 2 + nature_neighbors * 3 + shop_neighbors + road_bonus * 4 + mini(open_edges, 4), "adjacent_buildings": adjacency, "nature_neighbors": nature_neighbors, "shop_neighbors": shop_neighbors, "road_bonus": road_bonus, "open_edges": open_edges}

func footprint_center(cells: Array[Vector2i]) -> Vector2:
	if cells.is_empty():
		return Vector2.ZERO
	var total := Vector2.ZERO
	for cell: Vector2i in cells:
		total += Vector2(cell)
	return total / float(cells.size())

func cell_key(cell: Vector2i) -> String: return "%d:%d" % [cell.x, cell.y]

func _touches_tag(cells: Array[Vector2i], buildings: Array[Dictionary], tag: String) -> bool:
	var index := _building_cell_index(buildings)
	for cell: Vector2i in cells:
		for direction: Vector2i in CARDINALS:
			var neighbor: Dictionary = index.get(cell_key(cell + direction), {})
			if tag in neighbor.get("tags", []): return true
	return false

func _building_cell_index(buildings: Array[Dictionary]) -> Dictionary:
	var index: Dictionary = {}
	for building: Dictionary in buildings:
		var definition := StepCityContentCatalog.get_building(String(building.get("catalog_id", "")))
		var record := {"id": building.get("id", ""), "category": definition.get("category", ""), "tags": definition.get("tags", [])}
		for cell: Vector2i in footprint(String(building.get("catalog_id", "")), Vector2i(int(building.get("x", 0)), int(building.get("y", 0))), int(building.get("rotation", 0))): index[cell_key(cell)] = record
	return index

func _touches_terrain(cells: Array[Vector2i], terrain: Dictionary, kind: String) -> bool:
	for cell: Vector2i in cells:
		for direction: Vector2i in CARDINALS:
			if String(terrain.get(cell_key(cell + direction), "land")) == kind: return true
	return false

func _overlaps_terrain(cells: Array[Vector2i], terrain: Dictionary, kind: String) -> bool:
	for cell: Vector2i in cells:
		if String(terrain.get(cell_key(cell), "land")) == kind: return true
	return false

func _result(ok: bool, reason: String, cells: Array[Vector2i], conflict: Vector2i = Vector2i(-1, -1)) -> Dictionary: return {"ok": ok, "reason": reason, "cells": cells, "conflict_cell": conflict}
