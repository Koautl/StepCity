class_name CityBoard
extends Control

signal tile_pressed(cell: Vector2i)
signal building_pressed(building_id: String)

const GRID_SIZE := Vector2i(8, 8)
const GRASS_A := Color("#91CF7F")
const GRASS_B := Color("#86C675")
const GRID_LINE := Color(1, 1, 1, 0.20)

var game_state: StepCityState
var preview_catalog_id := ""
var preview_rotation := 0
var move_building_id := ""
var selected_building_id := ""
var hovered_cell := Vector2i(-1, -1)
var is_friend_city := false
var friend_buildings: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)

func set_state(value: StepCityState) -> void:
	game_state = value
	queue_redraw()

func set_build_preview(catalog_id: String, rotation: int = 0) -> void:
	preview_catalog_id = catalog_id
	preview_rotation = rotation
	move_building_id = ""
	selected_building_id = ""
	queue_redraw()

func set_move_preview(building_id: String) -> void:
	move_building_id = building_id
	preview_catalog_id = ""
	selected_building_id = building_id
	queue_redraw()

func clear_modes() -> void:
	preview_catalog_id = ""
	move_building_id = ""
	hovered_cell = Vector2i(-1, -1)
	queue_redraw()

func select_building(building_id: String) -> void:
	selected_building_id = building_id
	queue_redraw()

func show_friend_city(value: bool) -> void:
	is_friend_city = value
	if value and friend_buildings.is_empty():
		friend_buildings = [
			{"id":"f1", "catalog_id":"city_hall", "x":3, "y":2, "rotation":0, "level":2},
			{"id":"f2", "catalog_id":"townhouse", "x":1, "y":1, "rotation":0, "level":2},
			{"id":"f3", "catalog_id":"bakery", "x":5, "y":1, "rotation":0, "level":1},
			{"id":"f4", "catalog_id":"pocket_park", "x":1, "y":5, "rotation":0, "level":1},
			{"id":"f5", "catalog_id":"bookshop", "x":5, "y":5, "rotation":0, "level":2},
			{"id":"f6", "catalog_id":"tree", "x":6, "y":5, "rotation":0, "level":1},
			{"id":"f7", "catalog_id":"fountain", "x":6, "y":6, "rotation":0, "level":1},
			{"id":"f8", "catalog_id":"flower_bed", "x":0, "y":4, "rotation":0, "level":1}
		]
	queue_redraw()

func _draw() -> void:
	var geometry := _board_geometry()
	var origin: Vector2 = geometry["origin"]
	var cell_size: float = geometry["cell_size"]
	var board_size := Vector2(cell_size * GRID_SIZE.x, cell_size * GRID_SIZE.y)
	draw_style_box(_rounded_box(Color("#6BAA61"), 18.0), Rect2(origin - Vector2(8, 8), board_size + Vector2(16, 16)))
	for y in GRID_SIZE.y:
		for x in GRID_SIZE.x:
			var rect := Rect2(origin + Vector2(x, y) * cell_size, Vector2.ONE * cell_size)
			draw_rect(rect, GRASS_A if (x + y) % 2 == 0 else GRASS_B)
			draw_rect(rect, GRID_LINE, false, 1.0)
	var source_buildings := friend_buildings if is_friend_city else (game_state.buildings if game_state != null else [])
	var sorted_buildings := source_buildings.duplicate()
	sorted_buildings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("y", 0)) < int(b.get("y", 0))
	)
	for building: Dictionary in sorted_buildings:
		_draw_building(building, origin, cell_size)
	_draw_preview(origin, cell_size)

func _draw_building(building: Dictionary, origin: Vector2, cell_size: float) -> void:
	var catalog_id := String(building.get("catalog_id", ""))
	var item := BuildingCatalog.get_item(catalog_id)
	if item.is_empty():
		return
	var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
	var rotation := int(building.get("rotation", 0))
	var footprint := BuildingCatalog.get_size(catalog_id, rotation)
	var rect := Rect2(
		origin + Vector2(position) * cell_size + Vector2(4, 4),
		Vector2(footprint) * cell_size - Vector2(8, 8)
	)
	var selected := String(building.get("id", "")) == selected_building_id
	if selected:
		draw_style_box(_rounded_box(Color(1, 1, 1, 0.75), 12.0), rect.grow(5))
	draw_style_box(_rounded_box(Color(0, 0, 0, 0.16), 10.0), Rect2(rect.position + Vector2(3, 6), rect.size))
	var body_color := Color(String(item.get("color", "#FFF9EE")))
	var roof_color := Color(String(item.get("roof", "#FF8A5B")))
	draw_style_box(_rounded_box(body_color, 9.0), rect)
	var roof_height := maxf(12.0, rect.size.y * 0.32)
	var roof_points := PackedVector2Array([
		rect.position + Vector2(3, roof_height),
		rect.position + Vector2(rect.size.x * 0.5, 2),
		rect.position + Vector2(rect.size.x - 3, roof_height),
		rect.position + Vector2(rect.size.x - 3, roof_height + 5),
		rect.position + Vector2(3, roof_height + 5)
	])
	draw_colored_polygon(roof_points, roof_color)
	var font := get_theme_default_font()
	var label := String(item.get("label", "?"))
	var font_size := clampi(int(cell_size * 0.25), 12, 21)
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var text_position := rect.get_center() + Vector2(-text_size.x * 0.5, text_size.y * 0.35 + 4)
	draw_string(font, text_position, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#263238"))
	var level := int(building.get("level", 1))
	if level > 1:
		var badge_center := rect.position + Vector2(rect.size.x - 10, rect.size.y - 10)
		draw_circle(badge_center, 9, Color("#263238"))
		draw_string(font, badge_center + Vector2(-4, 5), str(level), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

func _draw_preview(origin: Vector2, cell_size: float) -> void:
	if hovered_cell.x < 0:
		return
	var catalog_id := preview_catalog_id
	var rotation := preview_rotation
	var ignored_id := ""
	if not move_building_id.is_empty() and game_state != null:
		var building := game_state.get_building(move_building_id)
		catalog_id = String(building.get("catalog_id", ""))
		rotation = int(building.get("rotation", 0))
		ignored_id = move_building_id
	if catalog_id.is_empty():
		return
	var footprint := BuildingCatalog.get_size(catalog_id, rotation)
	var is_valid := game_state != null and game_state.can_place(catalog_id, hovered_cell, rotation, ignored_id)
	var rect := Rect2(origin + Vector2(hovered_cell) * cell_size, Vector2(footprint) * cell_size)
	draw_rect(rect, Color(0.3, 0.8, 0.45, 0.42) if is_valid else Color(0.95, 0.25, 0.25, 0.42))
	draw_rect(rect, Color.WHITE if is_valid else Color("#A32D2D"), false, 3.0)

func _gui_input(event: InputEvent) -> void:
	if is_friend_city:
		return
	if event is InputEventMouseMotion:
		hovered_cell = _position_to_cell(event.position)
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_press(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_handle_press(event.position)

func _handle_press(position: Vector2) -> void:
	var cell := _position_to_cell(position)
	if cell.x < 0:
		return
	hovered_cell = cell
	if not preview_catalog_id.is_empty() or not move_building_id.is_empty():
		tile_pressed.emit(cell)
		return
	var building_id := _building_at_cell(cell)
	if not building_id.is_empty():
		selected_building_id = building_id
		building_pressed.emit(building_id)
	else:
		selected_building_id = ""
		queue_redraw()

func _building_at_cell(cell: Vector2i) -> String:
	if game_state == null:
		return ""
	for building: Dictionary in game_state.buildings:
		var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
		var size := BuildingCatalog.get_size(String(building.get("catalog_id", "")), int(building.get("rotation", 0)))
		if Rect2i(position, size).has_point(cell):
			return String(building.get("id", ""))
	return ""

func _position_to_cell(position: Vector2) -> Vector2i:
	var geometry := _board_geometry()
	var origin: Vector2 = geometry["origin"]
	var cell_size: float = geometry["cell_size"]
	var local := position - origin
	if local.x < 0 or local.y < 0:
		return Vector2i(-1, -1)
	var cell := Vector2i(int(local.x / cell_size), int(local.y / cell_size))
	if cell.x >= GRID_SIZE.x or cell.y >= GRID_SIZE.y:
		return Vector2i(-1, -1)
	return cell

func _board_geometry() -> Dictionary:
	var padding := 14.0
	var available := size - Vector2.ONE * padding * 2.0
	var cell_size: float = floorf(minf(available.x / GRID_SIZE.x, available.y / GRID_SIZE.y))
	var board_size := Vector2(cell_size * GRID_SIZE.x, cell_size * GRID_SIZE.y)
	return {
		"cell_size": cell_size,
		"origin": (size - board_size) * 0.5
	}

func _rounded_box(color: Color, radius: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = int(radius)
	box.corner_radius_top_right = int(radius)
	box.corner_radius_bottom_left = int(radius)
	box.corner_radius_bottom_right = int(radius)
	return box
