class_name StepCityIsometricBoard
extends Control

## Animated isometric presentation for the city. It intentionally renders from
## deterministic save data rather than owning gameplay state. The board supports
## touch/mouse selection, panning, zooming, placement previews, friend snapshots,
## procedural building silhouettes, ambient citizens, water, shadows, and weather.

signal tile_pressed(cell: Vector2i)
signal building_pressed(building_id: String)
signal camera_changed(offset: Vector2, zoom: float)
signal empty_space_pressed(cell: Vector2i)
signal locked_plot_pressed(plot_id: String)
signal obstacle_pressed(obstacle_id: String)

const GRID_SIZE := Vector2i(16, 16)
const FRIEND_GRID_SIZE := Vector2i(8, 8)
const MIN_ZOOM := 0.72
const MAX_ZOOM := 1.35
const DEFAULT_ZOOM := 1.0
const DRAG_THRESHOLD := 9.0
const CAMERA_BOUNDS := Rect2(-520, -430, 1040, 860)

const LEGACY_ALIASES: Dictionary = {
	"cottage": "sunny_cottage",
	"townhouse": "canal_house",
	"bakery": "corner_bakery",
	"bookshop": "little_bookshop",
	"community_center": "community_center",
	"pocket_park": "pocket_park",
	"tree": "maple_tree",
	"flower_bed": "flower_bed",
	"fountain": "town_fountain",
	"bench": "park_bench"
}

var game_state: StepCityState
var preview_catalog_id := ""
var preview_rotation := 0
var move_building_id := ""
var selected_building_id := ""
var hovered_cell := Vector2i(-1, -1)
var is_friend_city := false
var friend_buildings: Array[Dictionary] = []

var camera_offset := Vector2.ZERO
var camera_zoom := DEFAULT_ZOOM
var target_camera_offset := Vector2.ZERO
var target_camera_zoom := DEFAULT_ZOOM
var season_id := "spring_bloom"
var reduced_motion := false
var show_grid := true
var show_ambient_citizens := true
var show_resource_bubbles := true
var show_plot_boundaries := true
var show_locked_plot_labels := true

var _visual_time := 0.0
var _last_redraw_time := 0.0
var _pointer_down := false
var _pointer_start := Vector2.ZERO
var _pointer_last := Vector2.ZERO
var _dragging := false
var _active_touch_count := 0
var _pinch_start_distance := 0.0
var _pinch_start_zoom := 1.0
var _touch_positions: Dictionary = {}
var _ambient_people: Array[Dictionary] = []
var _sparkles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _cached_sorted_buildings: Array[Dictionary] = []
var _cache_signature := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_rng.seed = 771903
	_create_ambient_people()
	_create_sparkles()
	call_deferred("_apply_initial_camera")
	resized.connect(_on_resized)
	set_process(true)

func _process(delta: float) -> void:
	_visual_time += delta
	var easing := minf(1.0, delta * 10.0)
	camera_offset = camera_offset.lerp(target_camera_offset, easing)
	camera_zoom = lerpf(camera_zoom, target_camera_zoom, easing)
	_update_ambient_people(delta)
	if reduced_motion:
		if _visual_time - _last_redraw_time >= 0.20:
			_last_redraw_time = _visual_time
			queue_redraw()
	else:
		if _visual_time - _last_redraw_time >= 1.0 / 30.0:
			_last_redraw_time = _visual_time
			queue_redraw()

func set_state(value: StepCityState) -> void:
	game_state = value
	_cache_signature = ""
	queue_redraw()

func set_build_preview(catalog_id: String, rotation: int = 0) -> void:
	preview_catalog_id = catalog_id
	preview_rotation = rotation % 4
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
	if not building_id.is_empty():
		_focus_building(building_id)
	queue_redraw()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value

func set_grid_visible(value: bool) -> void:
	show_grid = value
	queue_redraw()

func set_season(value: String) -> void:
	season_id = value if StepCityContentCatalog.SEASON_THEMES.has(value) else "spring_bloom"
	queue_redraw()

func set_camera(offset: Vector2, zoom: float, immediate: bool = false) -> void:
	target_camera_offset = _clamp_camera_offset(offset)
	target_camera_zoom = clampf(zoom, MIN_ZOOM, MAX_ZOOM)
	if immediate:
		camera_offset = target_camera_offset
		camera_zoom = target_camera_zoom
	camera_changed.emit(target_camera_offset, target_camera_zoom)
	queue_redraw()

func reset_camera(immediate: bool = false) -> void:
	set_camera(_default_camera_offset(), DEFAULT_ZOOM, immediate)

func show_friend_city(value: bool) -> void:
	is_friend_city = value
	if value and friend_buildings.is_empty():
		friend_buildings = _default_friend_city()
	_cache_signature = ""
	reset_camera(true)
	queue_redraw()

func set_friend_snapshot(buildings: Array[Dictionary]) -> void:
	friend_buildings = buildings.duplicate(true)
	is_friend_city = true
	_cache_signature = ""
	queue_redraw()

func world_to_screen(cell: Vector2) -> Vector2:
	var metrics := _metrics()
	var origin: Vector2 = metrics["origin"]
	var half_width: float = metrics["half_width"]
	var half_height: float = metrics["half_height"]
	var unscaled := Vector2(
		(cell.x - cell.y) * half_width,
		(cell.x + cell.y) * half_height
	)
	return origin + (unscaled + camera_offset) * camera_zoom

func screen_to_world(screen_position: Vector2) -> Vector2:
	var metrics := _metrics()
	var origin: Vector2 = metrics["origin"]
	var half_width: float = metrics["half_width"]
	var half_height: float = metrics["half_height"]
	var local := (screen_position - origin) / camera_zoom - camera_offset
	var grid_x := (local.x / half_width + local.y / half_height) * 0.5
	var grid_y := (local.y / half_height - local.x / half_width) * 0.5
	return Vector2(grid_x, grid_y)

func screen_to_cell(screen_position: Vector2) -> Vector2i:
	var world := screen_to_world(screen_position)
	var candidate := Vector2i(roundi(world.x), roundi(world.y))
	var grid_size := _grid_size()
	if candidate.x < 0 or candidate.y < 0 or candidate.x >= grid_size.x or candidate.y >= grid_size.y:
		return Vector2i(-1, -1)
	return candidate

func get_building_screen_position(building_id: String) -> Vector2:
	var building := _get_building(building_id)
	if building.is_empty():
		return Vector2.ZERO
	var catalog_id := String(building.get("catalog_id", ""))
	var footprint := _get_size(catalog_id, int(building.get("rotation", 0)))
	var center := Vector2(
		float(building.get("x", 0)) + float(footprint.x - 1) * 0.5,
		float(building.get("y", 0)) + float(footprint.y - 1) * 0.5
	)
	return world_to_screen(center)

func _draw() -> void:
	_draw_sky_reflection()
	_draw_island_shadow()
	_draw_cliff_base()
	_draw_water_rim()
	_draw_ground_tiles()
	_draw_plot_boundaries_and_locks()
	_draw_decorative_ground_details()
	_draw_parcel_obstacles()
	var source := _source_buildings()
	var sorted := _sorted_buildings(source)
	for building: Dictionary in sorted:
		_draw_building(building)
	_draw_ambient_people()
	_draw_placement_preview()
	_draw_sparkles()
	_draw_edge_vignette()

func _draw_sky_reflection() -> void:
	var theme := _season_theme()
	var sky_color := Color(String(theme.get("sky", "#66C8ED")))
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, sky_color.lerp(Color.WHITE, 0.62))
	var glow_center := Vector2(size.x * 0.22, size.y * 0.12)
	for ring in range(8, 0, -1):
		var radius := float(ring) * minf(size.x, size.y) * 0.11
		var opacity := 0.012 * float(9 - ring)
		draw_circle(glow_center, radius, Color(1.0, 0.95, 0.70, opacity))
	for cloud_index in 5:
		var x := fposmod(float(cloud_index) * 137.0 + _visual_time * (2.0 + cloud_index), size.x + 180.0) - 90.0
		var y := 32.0 + float((cloud_index * 47) % 86)
		var scale_value := 0.7 + float(cloud_index % 3) * 0.18
		_draw_cloud(Vector2(x, y), scale_value, 0.13)

func _draw_cloud(center: Vector2, scale_value: float, opacity: float) -> void:
	var color := Color(1, 1, 1, opacity)
	draw_circle(center + Vector2(-20, 3) * scale_value, 17 * scale_value, color)
	draw_circle(center + Vector2(0, -8) * scale_value, 24 * scale_value, color)
	draw_circle(center + Vector2(24, 2) * scale_value, 19 * scale_value, color)
	draw_circle(center + Vector2(2, 9) * scale_value, 25 * scale_value, color)

func _draw_island_shadow() -> void:
	var hull := _island_hull(10.0)
	var shadow := PackedVector2Array()
	for point: Vector2 in hull:
		shadow.append(point + Vector2(0, 24) * camera_zoom)
	draw_colored_polygon(shadow, Color(0.05, 0.20, 0.25, 0.20))

func _draw_cliff_base() -> void:
	var top_hull := _island_hull(4.0)
	var lower_hull := PackedVector2Array()
	var cliff_depth := 28.0 * camera_zoom
	for point: Vector2 in top_hull:
		lower_hull.append(point + Vector2(0, cliff_depth))
	# Connect only the visible lower half of the diamond island.
	if top_hull.size() >= 4:
		var left_face := PackedVector2Array([
			top_hull[3], top_hull[2], lower_hull[2], lower_hull[3]
		])
		var right_face := PackedVector2Array([
			top_hull[2], top_hull[1], lower_hull[1], lower_hull[2]
		])
		draw_colored_polygon(left_face, StepCityDesign.COLOR_SOIL_DARK)
		draw_colored_polygon(right_face, StepCityDesign.COLOR_SOIL_LIGHT.darkened(0.12))
		for stripe_index in 7:
			var t := (float(stripe_index) + 0.5) / 7.0
			var start := top_hull[3].lerp(top_hull[2], t)
			var end := start + Vector2(0, cliff_depth * (0.45 + 0.35 * sin(t * PI)))
			draw_line(start, end, Color(0.30, 0.16, 0.09, 0.22), maxf(1.0, 1.5 * camera_zoom))

func _draw_water_rim() -> void:
	var hull := _island_hull(18.0)
	for pass_index in range(4, 0, -1):
		var offset := float(pass_index) * 2.0
		var expanded := PackedVector2Array()
		var center := _polygon_center(hull)
		for point: Vector2 in hull:
			expanded.append(point + (point - center).normalized() * offset)
		var alpha_value := 0.05 + float(4 - pass_index) * 0.025
		draw_polyline(expanded, StepCityDesign.alpha(StepCityDesign.COLOR_WATER_LIGHT, alpha_value), maxf(1.0, 2.0 * camera_zoom), true)

func _draw_ground_tiles() -> void:
	var theme := _season_theme()
	var grass := Color(String(theme.get("grass", "#8ED26A")))
	var grid_size := _grid_size()
	for sum_value in range(grid_size.x + grid_size.y - 1):
		for x_value in grid_size.x:
			var y_value := sum_value - x_value
			if y_value < 0 or y_value >= grid_size.y:
				continue
			var cell := Vector2i(x_value, y_value)
			var plot_id := _plot_at_cell(cell)
			var plot := StepCityPlotCatalog.get_plot(plot_id)
			var biome := StepCityPlotCatalog.get_biome(String(plot.get("biome", "village")))
			var unlocked := _is_cell_unlocked(cell)
			var variation := float((x_value * 31 + y_value * 17) % 7) / 100.0
			var base_color := grass
			if not is_friend_city and not biome.is_empty():
				base_color = Color(String(biome.get("ground", grass.to_html()))) if unlocked else Color(String(biome.get("locked", "#607B61")))
			var tile_color := base_color.lightened(variation) if (x_value + y_value) % 2 == 0 else base_color.darkened(variation * 0.55)
			var polygon := _tile_polygon(Vector2(cell))
			draw_colored_polygon(polygon, tile_color)
			if show_grid and unlocked:
				draw_polyline(polygon, Color(1, 1, 1, 0.16), maxf(0.8, camera_zoom), true)
	var hull := _island_hull(2.0)
	draw_polyline(hull, StepCityDesign.COLOR_GRASS_EDGE, maxf(2.0, 4.0 * camera_zoom), true)
	draw_polyline(_island_hull(-1.5), StepCityDesign.alpha(Color.WHITE, 0.28), maxf(1.0, 1.5 * camera_zoom), true)

func _draw_plot_boundaries_and_locks() -> void:
	if is_friend_city:
		return
	var context := game_state.get_expansion_context() if game_state != null else {}
	for plot_id: String in StepCityPlotCatalog.get_plot_ids():
		var plot := StepCityPlotCatalog.get_plot(plot_id)
		var bounds: Rect2i = plot.get("bounds", Rect2i())
		var state := game_state.expansion.get_plot_state(plot_id, context) if game_state != null else "unlocked"
		var polygon := _plot_polygon(bounds)
		var biome := StepCityPlotCatalog.get_biome(String(plot.get("biome", "village")))
		if state == "unlocked":
			if show_plot_boundaries:
				draw_polyline(polygon, StepCityDesign.alpha(Color(String(biome.get("edge", "#3A9254"))), 0.42), maxf(1.0, 2.0 * camera_zoom), true)
			continue
		_draw_locked_plot(plot_id, plot, state, polygon, biome)

func _draw_locked_plot(plot_id: String, plot: Dictionary, state: String, polygon: PackedVector2Array, biome: Dictionary) -> void:
	var center := _polygon_center(polygon)
	var state_color := Color(String(biome.get("accent", "#FFE078")))
	if state in ["map_locked", "level_locked"]:
		state_color = Color("#B8C2A7")
	elif state in ["surveying", "restoring"]:
		state_color = Color("#68B7E4")
	elif state in ["survey_ready", "restoration_ready"]:
		state_color = Color("#FFD75E")
	draw_colored_polygon(polygon, Color(0.08, 0.16, 0.13, 0.15))
	draw_polyline(polygon, StepCityDesign.alpha(state_color, 0.88), maxf(1.8, 3.2 * camera_zoom), true)
	_draw_plot_fence(polygon, state_color)
	_draw_locked_land_details(plot_id, plot, state)
	if state == "map_locked":
		return
	var badge_radius := maxf(11.0, 16.0 * camera_zoom)
	if state == "level_locked":
		badge_radius *= 0.70
	draw_circle(center + Vector2(2, 4) * camera_zoom, badge_radius + 2.0 * camera_zoom, Color(0.07, 0.14, 0.13, 0.25))
	draw_circle(center, badge_radius + 1.0 * camera_zoom, Color("#FFF8E8"))
	draw_circle(center, badge_radius, state_color)
	if state in ["surveying", "restoring"]:
		_draw_compass_symbol(center, badge_radius * 0.58, Color.WHITE)
	elif state in ["survey_ready", "restoration_ready", "available"]:
		_draw_plus_symbol(center, badge_radius * 0.56, Color.WHITE)
	else:
		_draw_lock_symbol(center, badge_radius * 0.54, Color.WHITE)
	if show_locked_plot_labels and camera_zoom >= 0.78 and state != "level_locked":
		var label_position := center + Vector2(0, badge_radius + 18.0 * camera_zoom)
		_draw_plot_label(String(plot.get("name", plot_id)), state, label_position, state_color)

func _draw_plot_fence(polygon: PackedVector2Array, color: Color) -> void:
	if polygon.size() < 4:
		return
	for side_index in 4:
		var start: Vector2 = polygon[side_index]
		var end: Vector2 = polygon[(side_index + 1) % 4]
		var side_length := start.distance_to(end)
		var segments := maxi(2, int(side_length / maxf(20.0, 30.0 * camera_zoom)))
		for segment_index in segments + 1:
			var t := float(segment_index) / float(segments)
			var position := start.lerp(end, t)
			var post_height := 8.0 * camera_zoom
			draw_line(position + Vector2(1, 2) * camera_zoom, position + Vector2(1, -post_height + 2) * camera_zoom, Color(0.12, 0.12, 0.08, 0.20), maxf(2.0, 3.4 * camera_zoom))
			draw_line(position, position + Vector2(0, -post_height), color.darkened(0.35), maxf(1.6, 2.8 * camera_zoom))
			if segment_index < segments:
				var next_position := start.lerp(end, float(segment_index + 1) / float(segments))
				draw_line(position + Vector2(0, -post_height * 0.65), next_position + Vector2(0, -post_height * 0.65), color.darkened(0.24), maxf(1.0, 2.0 * camera_zoom))

func _draw_locked_land_details(plot_id: String, plot: Dictionary, state: String) -> void:
	var bounds: Rect2i = plot.get("bounds", Rect2i())
	var biome_id := String(plot.get("biome", "village"))
	var seed_base := absi(plot_id.hash())
	for detail_index in 7:
		var x_offset := (seed_base + detail_index * 7) % bounds.size.x
		var y_offset := (seed_base / 7 + detail_index * 5) % bounds.size.y
		var cell := Vector2(bounds.position + Vector2i(x_offset, y_offset))
		var position := world_to_screen(cell) + Vector2(0, 2) * camera_zoom
		match biome_id:
			"pine":
				_draw_locked_pine(position, 0.54 + float(detail_index % 3) * 0.08)
			"orchard":
				_draw_locked_orchard_tree(position, detail_index)
			"sunflower":
				_draw_locked_sunflowers(position, detail_index)
			"creek", "lakeside", "market":
				if detail_index % 2 == 0:
					_draw_locked_reeds(position, detail_index)
				else:
					_draw_locked_rock(position, detail_index)
			"garden", "meadow":
				_draw_locked_bush(position, detail_index)
			_:
				_draw_locked_bush(position, detail_index)
	if state in ["surveying", "restoring"] and not reduced_motion:
		var worker_center := world_to_screen(Vector2(bounds.position) + Vector2(1.5, 1.5))
		_draw_survey_worker(worker_center, state)

func _draw_locked_pine(position: Vector2, scale_value: float) -> void:
	var final_scale := scale_value * camera_zoom
	draw_rect(Rect2(position + Vector2(-2, -7) * final_scale, Vector2(4, 12) * final_scale), Color("#76523A"))
	for tier in 3:
		var y := -12.0 - float(tier) * 8.0
		var width := 15.0 - float(tier) * 3.0
		draw_colored_polygon(PackedVector2Array([
			position + Vector2(-width, y + 8) * final_scale,
			position + Vector2(0, y - 10) * final_scale,
			position + Vector2(width, y + 8) * final_scale
		]), Color("#3F7251").lightened(float(tier) * 0.04))

func _draw_locked_orchard_tree(position: Vector2, seed_value: int) -> void:
	var scale_value := camera_zoom * (0.50 + float(seed_value % 3) * 0.05)
	draw_rect(Rect2(position + Vector2(-2, -15) * scale_value, Vector2(4, 18) * scale_value), Color("#79543B"))
	draw_circle(position + Vector2(-6, -17) * scale_value, 10 * scale_value, Color("#4C8350"))
	draw_circle(position + Vector2(6, -18) * scale_value, 11 * scale_value, Color("#568F56"))
	draw_circle(position + Vector2(0, -25) * scale_value, 12 * scale_value, Color("#619A5E"))
	for fruit_index in 3:
		draw_circle(position + Vector2(-6 + fruit_index * 6, -22 + (fruit_index % 2) * 7) * scale_value, 2.0 * scale_value, Color("#D96754"))

func _draw_locked_sunflowers(position: Vector2, seed_value: int) -> void:
	var scale_value := camera_zoom * 0.62
	for flower_index in 3:
		var offset := Vector2((flower_index - 1) * 7, (flower_index % 2) * 3) * scale_value
		var top := position + offset + Vector2(0, -15 - float(seed_value % 3)) * scale_value
		draw_line(position + offset, top, Color("#4E8245"), maxf(1.0, 1.6 * scale_value))
		draw_circle(top, 5.0 * scale_value, Color("#F6C74A"))
		draw_circle(top, 2.3 * scale_value, Color("#79512D"))

func _draw_locked_reeds(position: Vector2, seed_value: int) -> void:
	var color := Color("#5D8B55").lightened(float(seed_value % 3) * 0.04)
	for reed_index in 5:
		var start := position + Vector2((reed_index - 2) * 3, 0) * camera_zoom
		var height := (8.0 + float((seed_value + reed_index) % 5)) * camera_zoom
		draw_line(start, start + Vector2(1.0, -height), color, maxf(0.8, 1.2 * camera_zoom))

func _draw_locked_rock(position: Vector2, seed_value: int) -> void:
	var scale_value := camera_zoom * (0.7 + float(seed_value % 2) * 0.12)
	var rock := PackedVector2Array([
		position + Vector2(-10, 3) * scale_value,
		position + Vector2(-6, -7) * scale_value,
		position + Vector2(3, -11) * scale_value,
		position + Vector2(11, -2) * scale_value,
		position + Vector2(8, 5) * scale_value
	])
	draw_colored_polygon(rock, Color("#72837B"))
	draw_polyline(rock, Color(1, 1, 1, 0.16), maxf(0.8, camera_zoom), true)

func _draw_locked_bush(position: Vector2, seed_value: int) -> void:
	var scale_value := camera_zoom * (0.55 + float(seed_value % 3) * 0.05)
	var base := Color("#4D7F4E").lightened(float(seed_value % 4) * 0.025)
	draw_circle(position + Vector2(-7, -6) * scale_value, 9 * scale_value, base.darkened(0.08))
	draw_circle(position + Vector2(7, -6) * scale_value, 10 * scale_value, base)
	draw_circle(position + Vector2(0, -13) * scale_value, 12 * scale_value, base.lightened(0.05))

func _draw_survey_worker(position: Vector2, state: String) -> void:
	var bob := sin(_visual_time * 3.0) * 1.5 * camera_zoom
	var center := position + Vector2(0, bob)
	draw_circle(center + Vector2(2, 5) * camera_zoom, 6.0 * camera_zoom, Color(0, 0, 0, 0.16))
	draw_line(center, center + Vector2(0, -14) * camera_zoom, Color("#334C5A"), maxf(2.0, 4.0 * camera_zoom))
	draw_circle(center + Vector2(0, -19) * camera_zoom, 5.0 * camera_zoom, Color("#F2C49A"))
	draw_line(center + Vector2(-7, -13) * camera_zoom, center + Vector2(7, -13) * camera_zoom, Color("#F4B844"), maxf(2.0, 4.0 * camera_zoom))
	if state == "surveying":
		draw_line(center + Vector2(7, -11) * camera_zoom, center + Vector2(13, 6) * camera_zoom, Color("#6D543B"), maxf(1.0, 2.0 * camera_zoom))
		draw_circle(center + Vector2(13, 6) * camera_zoom, 2.0 * camera_zoom, Color("#D65C4A"))
	else:
		draw_line(center + Vector2(7, -11) * camera_zoom, center + Vector2(14, -2) * camera_zoom, Color("#71513A"), maxf(1.5, 2.5 * camera_zoom))

func _draw_plot_label(text: String, state: String, position: Vector2, accent: Color) -> void:
	var font := get_theme_default_font()
	var font_size := clampi(int(10.5 * camera_zoom), 9, 14)
	var state_text := "LOCKED"
	match state:
		"available": state_text = "READY TO EXPAND"
		"level_locked": state_text = "LEVEL LOCKED"
		"surveying": state_text = "SURVEYING"
		"survey_ready": state_text = "SURVEY READY"
		"restoring": state_text = "RESTORING"
		"restoration_ready": state_text = "READY TO CLAIM"
	var title_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var state_width := font.get_string_size(state_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 2).x
	var panel_width := maxf(title_width, state_width) + 22.0 * camera_zoom
	var panel_height := 32.0 * camera_zoom
	var rect := Rect2(position - Vector2(panel_width * 0.5, panel_height * 0.5), Vector2(panel_width, panel_height))
	draw_style_box(StepCityDesign.panel_style(Color(0.11, 0.17, 0.16, 0.88), int(8 * camera_zoom), StepCityDesign.alpha(accent, 0.85), 1), rect)
	draw_string(font, position + Vector2(-title_width * 0.5, -2) * camera_zoom, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
	draw_string(font, position + Vector2(-state_width * 0.5, 10) * camera_zoom, state_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 2, accent.lightened(0.12))

func _draw_lock_symbol(center: Vector2, radius: float, color: Color) -> void:
	var body := Rect2(center + Vector2(-radius * 0.62, -radius * 0.02), Vector2(radius * 1.24, radius * 0.88))
	draw_rect(body, color)
	draw_arc(center + Vector2(0, -radius * 0.05), radius * 0.45, PI, TAU, 16, color, maxf(1.5, radius * 0.22), true)
	draw_circle(center + Vector2(0, radius * 0.28), maxf(1.0, radius * 0.12), Color(0.15, 0.22, 0.20, 0.75))

func _draw_plus_symbol(center: Vector2, radius: float, color: Color) -> void:
	draw_line(center + Vector2(-radius, 0), center + Vector2(radius, 0), color, maxf(2.0, radius * 0.35), true)
	draw_line(center + Vector2(0, -radius), center + Vector2(0, radius), color, maxf(2.0, radius * 0.35), true)

func _draw_compass_symbol(center: Vector2, radius: float, color: Color) -> void:
	draw_arc(center, radius, 0, TAU, 24, color, maxf(1.2, radius * 0.16), true)
	var needle := PackedVector2Array([
		center + Vector2(0, -radius * 0.82),
		center + Vector2(radius * 0.26, radius * 0.28),
		center + Vector2(0, radius * 0.10),
		center + Vector2(-radius * 0.26, radius * 0.28)
	])
	draw_colored_polygon(needle, color)

func _draw_decorative_ground_details() -> void:
	var occupied := _occupied_cells()
	var grid_size := _grid_size()
	for x_value in grid_size.x:
		for y_value in grid_size.y:
			var cell := Vector2i(x_value, y_value)
			if not _is_cell_unlocked(cell):
				continue
			if occupied.has(_cell_key(cell)):
				continue
			var seed_value := x_value * 193 + y_value * 97
			if seed_value % 5 == 0:
				_draw_grass_tuft(world_to_screen(Vector2(cell)) + Vector2(0, 3) * camera_zoom, seed_value)
			if seed_value % 11 == 0:
				_draw_tiny_flowers(world_to_screen(Vector2(cell)) + Vector2(3, 1) * camera_zoom, seed_value)
	# A winding visual path through unoccupied central tiles.
	var path_cells := [Vector2(7.0, 11.0), Vector2(7.0, 10.0), Vector2(7.0, 9.0), Vector2(7.0, 8.0), Vector2(6.5, 7.5)] if not is_friend_city else [Vector2(3.0, 7.0), Vector2(3.0, 6.0), Vector2(3.0, 5.0), Vector2(3.0, 4.0), Vector2(2.5, 3.5)]
	for cell: Vector2 in path_cells:
		var center := world_to_screen(cell)
		var polygon := _tile_polygon(cell)
		var inset := PackedVector2Array()
		for point: Vector2 in polygon:
			inset.append(center + (point - center) * 0.33)
		draw_colored_polygon(inset, Color("#E8C983"))
		draw_polyline(inset, Color("#C7A45E"), maxf(0.8, camera_zoom), true)

func _draw_grass_tuft(position: Vector2, seed_value: int) -> void:
	var height := (4.0 + float(seed_value % 4)) * camera_zoom
	var color := StepCityDesign.COLOR_GRASS_DARK.lightened(float(seed_value % 3) * 0.05)
	draw_line(position, position + Vector2(-2, -height), color, maxf(0.8, camera_zoom))
	draw_line(position, position + Vector2(1, -height * 1.2), color, maxf(0.8, camera_zoom))
	draw_line(position, position + Vector2(3, -height * 0.7), color, maxf(0.8, camera_zoom))

func _draw_tiny_flowers(position: Vector2, seed_value: int) -> void:
	var colors := [Color("#FFE46A"), Color("#FF87AB"), Color("#FFFFFF"), Color("#9C83F4")]
	var color: Color = colors[seed_value % colors.size()]
	for index in 3:
		var offset := Vector2(index * 4 - 4, sin(float(index * 3 + seed_value)) * 2.0) * camera_zoom
		draw_circle(position + offset, maxf(1.0, 1.6 * camera_zoom), color)

func _draw_parcel_obstacles() -> void:
	if is_friend_city or game_state == null or game_state.obstacles == null:
		return
	var obstacle_views := game_state.obstacles.get_all_active_obstacles()
	obstacle_views.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("x", 0)) + int(a.get("y", 0)) < int(b.get("x", 0)) + int(b.get("y", 0))
	)
	for obstacle: Dictionary in obstacle_views:
		_draw_parcel_obstacle(obstacle)

func _draw_parcel_obstacle(obstacle: Dictionary) -> void:
	var definition := StepCityExpansionContent.get_obstacle(String(obstacle.get("catalog_id", "")))
	if definition.is_empty():
		return
	var position := Vector2i(int(obstacle.get("x", 0)), int(obstacle.get("y", 0)))
	var footprint: Vector2i = definition.get("footprint", Vector2i.ONE)
	var base := _footprint_polygon(position, footprint)
	var center := _polygon_center(base) + Vector2(0, 3) * camera_zoom
	var colors: Array = definition.get("colors", ["#5C8C53", "#79A961", "#A5CF7A"])
	var primary := Color(String(colors[0])) if not colors.is_empty() else Color("#5C8C53")
	var secondary := Color(String(colors[mini(1, colors.size() - 1)])) if not colors.is_empty() else primary.lightened(0.16)
	var highlight := Color(String(colors[mini(2, colors.size() - 1)])) if not colors.is_empty() else secondary.lightened(0.16)
	var state := String(obstacle.get("state", "idle"))
	_draw_ellipse_shape(center + Vector2(4, 7) * camera_zoom, Vector2(15 + footprint.x * 4, 6 + footprint.y * 2) * camera_zoom, Color(0.04, 0.11, 0.08, 0.22))
	match String(definition.get("family", "brush")):
		"wood":
			_draw_obstacle_wood(center, footprint, primary, secondary, highlight)
		"stone":
			_draw_obstacle_stone(center, footprint, primary, secondary, highlight)
		"ruin":
			_draw_obstacle_ruin(center, footprint, primary, secondary, highlight)
		"water":
			_draw_obstacle_water(center, footprint, primary, secondary, highlight)
		"special":
			_draw_obstacle_special(center, footprint, primary, secondary, highlight)
		_:
			_draw_obstacle_brush(center, footprint, primary, secondary, highlight)
	if state in ["clearing", "ready"]:
		_draw_obstacle_timer_badge(center + Vector2(13, -25) * camera_zoom, state)

func _draw_obstacle_brush(center: Vector2, footprint: Vector2i, primary: Color, secondary: Color, highlight: Color) -> void:
	var spread := (10.0 + float(footprint.x - 1) * 7.0) * camera_zoom
	for index in 5 + footprint.x:
		var angle := float(index) * 2.399
		var offset := Vector2(cos(angle) * spread * 0.56, sin(angle) * spread * 0.30 - 9.0 * camera_zoom)
		var radius := (8.0 + float(index % 3) * 2.0) * camera_zoom
		draw_circle(center + offset, radius, primary if index % 2 == 0 else secondary)
		draw_circle(center + offset + Vector2(-2, -3) * camera_zoom, radius * 0.38, highlight)
	for flower in 4:
		var flower_offset := Vector2((flower - 2) * 7, -8 - (flower % 2) * 7) * camera_zoom
		draw_circle(center + flower_offset, 2.2 * camera_zoom, highlight.lightened(0.08))

func _draw_obstacle_wood(center: Vector2, footprint: Vector2i, primary: Color, secondary: Color, highlight: Color) -> void:
	var half_length := (14.0 + float(footprint.x - 1) * 9.0) * camera_zoom
	var start := center + Vector2(-half_length, -8 * camera_zoom)
	var finish := center + Vector2(half_length, 3 * camera_zoom)
	draw_line(start + Vector2(2, 5) * camera_zoom, finish + Vector2(2, 5) * camera_zoom, Color(0, 0, 0, 0.18), 12.0 * camera_zoom, true)
	draw_line(start, finish, primary, 11.0 * camera_zoom, true)
	draw_line(start + Vector2(0, -2) * camera_zoom, finish + Vector2(0, -2) * camera_zoom, secondary, 4.0 * camera_zoom, true)
	draw_circle(start, 6.0 * camera_zoom, highlight)
	draw_circle(start, 3.3 * camera_zoom, primary.darkened(0.26))
	for branch in [-0.42, 0.22]:
		var root := start.lerp(finish, branch + 0.5)
		draw_line(root, root + Vector2(6, -10) * camera_zoom, secondary.darkened(0.16), 3.0 * camera_zoom, true)

func _draw_obstacle_stone(center: Vector2, footprint: Vector2i, primary: Color, secondary: Color, highlight: Color) -> void:
	var scale_value := camera_zoom * (0.82 + float(maxi(footprint.x, footprint.y) - 1) * 0.30)
	var rock := PackedVector2Array([
		center + Vector2(-15, 4) * scale_value,
		center + Vector2(-12, -9) * scale_value,
		center + Vector2(-3, -18) * scale_value,
		center + Vector2(11, -14) * scale_value,
		center + Vector2(17, -2) * scale_value,
		center + Vector2(10, 8) * scale_value
	])
	draw_colored_polygon(rock, primary)
	draw_colored_polygon(PackedVector2Array([rock[1], rock[2], rock[3], center + Vector2(3, -7) * scale_value]), highlight)
	draw_colored_polygon(PackedVector2Array([rock[3], rock[4], rock[5], center + Vector2(3, -7) * scale_value]), secondary.darkened(0.08))
	draw_polyline(rock, primary.darkened(0.25), maxf(1.0, 1.4 * camera_zoom), true)

func _draw_obstacle_ruin(center: Vector2, footprint: Vector2i, primary: Color, secondary: Color, highlight: Color) -> void:
	var width := (18.0 + float(footprint.x - 1) * 10.0) * camera_zoom
	for block in 4 + footprint.x:
		var t := float(block) / float(3 + footprint.x)
		var block_center := center + Vector2(lerpf(-width, width, t), -4 - float(block % 2) * 7) * camera_zoom
		var block_size := Vector2(11, 9) * camera_zoom
		draw_rect(Rect2(block_center - block_size * 0.5 + Vector2(2, 3) * camera_zoom, block_size), Color(0, 0, 0, 0.15))
		draw_rect(Rect2(block_center - block_size * 0.5, block_size), primary if block % 2 == 0 else secondary)
		draw_line(block_center + Vector2(-4, -3) * camera_zoom, block_center + Vector2(3, -3) * camera_zoom, highlight, maxf(1.0, camera_zoom))

func _draw_obstacle_water(center: Vector2, footprint: Vector2i, primary: Color, secondary: Color, highlight: Color) -> void:
	var radii := Vector2(15 + footprint.x * 7, 7 + footprint.y * 3) * camera_zoom
	_draw_ellipse_shape(center, radii, primary)
	_draw_ellipse_shape(center + Vector2(-2, -1) * camera_zoom, radii * 0.72, secondary)
	for reed in 5:
		var root := center + Vector2((reed - 2) * 7, 2 + (reed % 2) * 2) * camera_zoom
		draw_line(root, root + Vector2(2, -13 - reed % 3 * 3) * camera_zoom, highlight.darkened(0.14), maxf(1.0, 1.7 * camera_zoom))

func _draw_obstacle_special(center: Vector2, footprint: Vector2i, primary: Color, secondary: Color, highlight: Color) -> void:
	_draw_obstacle_stone(center, footprint, primary, secondary, highlight)
	var sparkle := center + Vector2(2, -26) * camera_zoom
	_draw_star(sparkle, 7.0 * camera_zoom, 3.0 * camera_zoom, highlight.lightened(0.20), 4)

func _draw_obstacle_timer_badge(position: Vector2, state: String) -> void:
	var accent := StepCityMobileUI.GOLD if state == "ready" else StepCityMobileUI.SKY
	draw_circle(position + Vector2(1, 2) * camera_zoom, 10.0 * camera_zoom, Color(0, 0, 0, 0.22))
	draw_circle(position, 10.0 * camera_zoom, accent)
	if state == "ready":
		_draw_plus_symbol(position, 4.0 * camera_zoom, Color.WHITE)
	else:
		draw_arc(position, 5.0 * camera_zoom, -PI * 0.5, PI * 0.75, 12, Color.WHITE, maxf(1.2, 1.8 * camera_zoom), true)
		draw_line(position, position + Vector2(0, -4) * camera_zoom, Color.WHITE, maxf(1.0, 1.5 * camera_zoom), true)

func _draw_building(building: Dictionary) -> void:
	var catalog_id := String(building.get("catalog_id", ""))
	var visual := _visual_data(catalog_id)
	if visual.is_empty():
		return
	var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
	var rotation := int(building.get("rotation", 0))
	var footprint := _get_size(catalog_id, rotation)
	var base := _footprint_polygon(position, footprint)
	var building_id := String(building.get("id", ""))
	var selected := building_id == selected_building_id
	var archetype := String(visual.get("archetype", "cottage"))
	var level := int(building.get("level", 1))
	if selected:
		_draw_selection_ring(base)
	match archetype:
		"tree":
			_draw_tree(base, visual, level)
		"flowers":
			_draw_flower_bed(base, visual)
		"bench":
			_draw_bench(base, visual)
		"fountain":
			_draw_fountain(base, visual, level)
		"park":
			_draw_park(base, visual, level)
		"water_garden":
			_draw_water_garden(base, visual, level)
		"grove":
			_draw_grove(base, visual, level)
		"stall":
			_draw_market_stall(base, visual, level)
		"monument":
			_draw_monument(base, visual, level)
		"windmill":
			_draw_windmill(base, visual, level)
		"plaza":
			_draw_plaza(base, visual, level)
		"lanterns":
			_draw_lanterns(base, visual)
		"farm_field":
			_draw_farm_field(base, visual, building)
		"animal_habitat":
			_draw_animal_habitat(base, visual, building)
		_:
			_draw_structure(base, visual, level, archetype)
	if show_resource_bubbles and not is_friend_city:
		_draw_resource_bubble(building, base, visual)

func _draw_selection_ring(base: PackedVector2Array) -> void:
	var center := _polygon_center(base)
	var pulse := 1.0 + sin(_visual_time * 5.0) * (0.04 if not reduced_motion else 0.0)
	var expanded := PackedVector2Array()
	for point: Vector2 in base:
		expanded.append(center + (point - center) * (1.08 * pulse))
	draw_colored_polygon(expanded, Color(1.0, 0.83, 0.22, 0.20))
	draw_polyline(expanded, Color("#FFE46B"), maxf(2.0, 3.0 * camera_zoom), true)

func _draw_structure(base: PackedVector2Array, visual: Dictionary, level: int, archetype: String) -> void:
	if base.size() < 4:
		return
	var center := _polygon_center(base)
	var body_color := Color(String(visual.get("body_color", "#FFF0B6")))
	var roof_color := Color(String(visual.get("roof_color", "#F36F56")))
	var accent_color := Color(String(visual.get("accent_color", "#FFE174")))
	var level_scale := 1.0 + float(maxi(0, level - 1)) * 0.05
	var height := (34.0 + _archetype_height_bonus(archetype)) * camera_zoom * level_scale
	var shadow_offset := Vector2(8, 12) * camera_zoom
	var shadow := PackedVector2Array()
	for point: Vector2 in base:
		shadow.append(center + (point - center) * 0.88 + shadow_offset)
	draw_colored_polygon(shadow, Color(0.05, 0.12, 0.14, 0.24))

	var inset_base := _scale_polygon(base, 0.78)
	var top := _offset_polygon(inset_base, Vector2(0, -height))
	var left_wall := PackedVector2Array([inset_base[3], inset_base[2], top[2], top[3]])
	var right_wall := PackedVector2Array([inset_base[2], inset_base[1], top[1], top[2]])
	draw_colored_polygon(left_wall, body_color.darkened(0.12))
	draw_colored_polygon(right_wall, body_color.darkened(0.23))
	var front_glow := PackedVector2Array([inset_base[3], inset_base[2], top[2], top[3]])
	draw_polyline(front_glow, StepCityDesign.alpha(Color.WHITE, 0.22), maxf(0.7, camera_zoom), true)

	var roof_overhang := _scale_polygon(top, 1.12)
	var roof_peak := center + Vector2(0, -height - 22.0 * camera_zoom)
	var roof_left := PackedVector2Array([roof_overhang[3], roof_overhang[2], roof_peak])
	var roof_right := PackedVector2Array([roof_overhang[2], roof_overhang[1], roof_peak])
	var roof_back_right := PackedVector2Array([roof_overhang[0], roof_overhang[1], roof_peak])
	var roof_back_left := PackedVector2Array([roof_overhang[3], roof_overhang[0], roof_peak])
	draw_colored_polygon(roof_back_right, roof_color.lightened(0.04))
	draw_colored_polygon(roof_back_left, roof_color.lightened(0.10))
	draw_colored_polygon(roof_left, roof_color)
	draw_colored_polygon(roof_right, roof_color.darkened(0.17))
	draw_line(roof_overhang[3], roof_peak, roof_color.lightened(0.24), maxf(1.0, 1.6 * camera_zoom))

	_draw_windows_and_door(inset_base, top, accent_color, level)
	_draw_roof_details(roof_peak, roof_overhang, accent_color, archetype, level)
	if level > 1:
		_draw_level_badge(base[1].lerp(base[2], 0.72), level)

func _draw_windows_and_door(base: PackedVector2Array, top: PackedVector2Array, accent: Color, level: int) -> void:
	var left_center := base[3].lerp(base[2], 0.48).lerp(top[3].lerp(top[2], 0.48), 0.30)
	var right_center := base[2].lerp(base[1], 0.46).lerp(top[2].lerp(top[1], 0.46), 0.34)
	var window_radius := maxf(2.2, 3.7 * camera_zoom)
	draw_circle(left_center, window_radius + camera_zoom, Color("#5B4635"))
	draw_circle(left_center, window_radius, accent.lightened(0.18))
	draw_line(left_center + Vector2(-window_radius, 0), left_center + Vector2(window_radius, 0), Color(1, 1, 1, 0.45), maxf(0.7, camera_zoom))
	draw_circle(right_center, window_radius + camera_zoom, Color("#4B3B31"))
	draw_circle(right_center, window_radius, accent.lightened(0.10))
	var door_center := base[3].lerp(base[2], 0.58).lerp(top[3].lerp(top[2], 0.58), 0.12)
	var door_size := Vector2(9, 15) * camera_zoom
	draw_rect(Rect2(door_center - door_size * 0.5, door_size), Color("#70513C"))
	draw_circle(door_center + Vector2(door_size.x * 0.22, 0), maxf(0.8, camera_zoom), accent)
	if level >= 3:
		var banner_start := top[3].lerp(top[2], 0.22)
		draw_line(banner_start, banner_start + Vector2(0, 13) * camera_zoom, Color("#6D523C"), maxf(1.0, camera_zoom))
		draw_colored_polygon(PackedVector2Array([
			banner_start + Vector2(0, 3) * camera_zoom,
			banner_start + Vector2(8, 6) * camera_zoom,
			banner_start + Vector2(0, 10) * camera_zoom
		]), accent.darkened(0.08))

func _draw_roof_details(peak: Vector2, roof: PackedVector2Array, accent: Color, archetype: String, level: int) -> void:
	if archetype in ["hall", "library", "tower", "station"]:
		var spire_top := peak + Vector2(0, -16) * camera_zoom
		draw_line(peak, spire_top, Color("#72553A"), maxf(1.0, 2.0 * camera_zoom))
		draw_colored_polygon(PackedVector2Array([
			spire_top,
			spire_top + Vector2(10, 4) * camera_zoom,
			spire_top + Vector2(0, 8) * camera_zoom
		]), accent)
	if archetype in ["bakery", "workshop", "tea_house"]:
		var chimney_base := roof[1].lerp(peak, 0.40)
		var chimney_size := Vector2(7, 17) * camera_zoom
		draw_rect(Rect2(chimney_base - chimney_size * Vector2(0.5, 1.0), chimney_size), Color("#8C654B"))
		if not reduced_motion:
			for puff in 3:
				var phase := fposmod(_visual_time * 0.22 + float(puff) * 0.31, 1.0)
				var puff_position := chimney_base + Vector2(sin(phase * 4.0 + puff) * 4.0, -17.0 - phase * 24.0) * camera_zoom
				draw_circle(puff_position, (3.0 + phase * 4.0) * camera_zoom, Color(1, 1, 1, 0.24 * (1.0 - phase)))
	if level >= 4:
		var star_center := peak + Vector2(0, 7) * camera_zoom
		_draw_star(star_center, 5.0 * camera_zoom, 2.5 * camera_zoom, accent, 5)

func _draw_tree(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	var center := _polygon_center(base)
	var canopy_color := Color(String(visual.get("roof_color", "#4D9A57")))
	var highlight := Color(String(visual.get("accent_color", "#B7EA7C")))
	var scale_value := camera_zoom * (1.0 + float(level - 1) * 0.08)
	_draw_ellipse_shape(center + Vector2(5, 9) * scale_value, Vector2(15, 7) * scale_value, Color(0.05, 0.12, 0.10, 0.22))
	draw_rect(Rect2(center + Vector2(-3, -26) * scale_value, Vector2(6, 30) * scale_value), Color("#8A5B39"))
	var sway := sin(_visual_time * 1.2 + center.x * 0.01) * (1.2 if not reduced_motion else 0.0) * scale_value
	var canopy_center := center + Vector2(sway, -31) * scale_value
	draw_circle(canopy_center + Vector2(-8, 3) * scale_value, 13 * scale_value, canopy_color.darkened(0.08))
	draw_circle(canopy_center + Vector2(9, 4) * scale_value, 14 * scale_value, canopy_color)
	draw_circle(canopy_center + Vector2(0, -8) * scale_value, 17 * scale_value, canopy_color.lightened(0.05))
	draw_circle(canopy_center + Vector2(-5, -11) * scale_value, 7 * scale_value, highlight.lightened(0.08))
	if String(visual.get("catalog_id", "")) == "fruit_tree" or String(visual.get("name", "")) == "Fruit Tree":
		for fruit in 5:
			var angle := float(fruit) * TAU / 5.0 + 0.3
			draw_circle(canopy_center + Vector2(cos(angle) * 10, sin(angle) * 8) * scale_value, 2.1 * scale_value, Color("#FF6B55"))

func _draw_farm_field(base: PackedVector2Array, visual: Dictionary, building: Dictionary) -> void:
	var center := _polygon_center(base)
	var soil := Color(String(visual.get("body_color", "#A97743")))
	var field_id := String(building.get("id", ""))
	var field_view: Dictionary = {}
	if game_state != null and game_state.farm_fields != null:
		field_view = game_state.farm_fields.get_field_view(field_id)
	var inset := _scale_polygon(base, 0.82)
	var shadow := _offset_polygon(inset, Vector2(3, 5) * camera_zoom)
	draw_colored_polygon(shadow, Color(0.06, 0.12, 0.07, 0.18))
	draw_colored_polygon(inset, soil.darkened(0.05))
	draw_polyline(inset, Color("#6E4B31"), maxf(1.0, 1.8 * camera_zoom), true)
	# Parallel raised rows make a one-tile field read clearly at every zoom.
	for row_index in 4:
		var t := (float(row_index) + 0.6) / 4.7
		var start := inset[3].lerp(inset[0], t)
		var finish := inset[2].lerp(inset[1], t)
		draw_line(start + Vector2(0, 1) * camera_zoom, finish + Vector2(0, 1) * camera_zoom, soil.darkened(0.20), maxf(1.2, 2.5 * camera_zoom), true)
		draw_line(start, finish, soil.lightened(0.10), maxf(0.8, 1.1 * camera_zoom), true)
	var state := String(field_view.get("state", "empty"))
	if state == "empty":
		_draw_seed_sign(center + Vector2(11, -4) * camera_zoom)
		return
	var crop: Dictionary = field_view.get("crop", {})
	var crop_id := String(field_view.get("crop_id", "wheat"))
	var progress := float(field_view.get("progress", 0.0))
	var crop_color := Color(String(crop.get("color", "#F2C84B")))
	var leaf_color := Color(String(crop.get("leaf_color", "#6CA353")))
	for plant_index in 9:
		var grid_x := plant_index % 3
		var grid_y := plant_index / 3
		var x_t := (float(grid_x) + 0.65) / 3.3
		var y_t := (float(grid_y) + 0.65) / 3.3
		var left := inset[0].lerp(inset[3], y_t)
		var right := inset[1].lerp(inset[2], y_t)
		var plant_position := left.lerp(right, x_t)
		_draw_crop_plant(plant_position, crop_id, crop_color, leaf_color, progress, plant_index)
	if bool(field_view.get("watered", false)):
		for drop_index in 3:
			var drop_center := center + Vector2(-12 + drop_index * 11, 3 + sin(float(drop_index)) * 2) * camera_zoom
			draw_circle(drop_center, maxf(1.0, 1.6 * camera_zoom), Color(0.45, 0.83, 0.96, 0.65))
	if state == "ready":
		_draw_rural_state_badge(center + Vector2(15, -25) * camera_zoom, "ready", crop_color)
	elif state == "growing":
		_draw_rural_state_badge(center + Vector2(15, -25) * camera_zoom, "growing", StepCityMobileUI.SKY)

func _draw_crop_plant(position: Vector2, crop_id: String, crop_color: Color, leaf_color: Color, progress: float, seed_value: int) -> void:
	var growth := clampf(0.28 + progress * 0.72, 0.25, 1.0)
	var scale_value := camera_zoom * growth
	var sway := sin(_visual_time * 1.4 + float(seed_value) * 0.8) * (1.2 if not reduced_motion else 0.0) * scale_value
	match crop_id:
		"carrot", "pumpkin":
			var root := position + Vector2(0, -2) * scale_value
			if progress > 0.70:
				draw_circle(root + Vector2(0, 3) * scale_value, (3.0 if crop_id == "carrot" else 5.0) * scale_value, crop_color)
			for leaf_index in 3:
				draw_line(root, root + Vector2((leaf_index - 1) * 3 + sway, -7 - leaf_index) * scale_value, leaf_color, maxf(0.8, 1.4 * scale_value), true)
		"strawberry", "tomato", "blueberry", "apple", "cocoa":
			var stem_top := position + Vector2(sway, -9) * scale_value
			draw_line(position, stem_top, leaf_color.darkened(0.12), maxf(0.8, 1.5 * scale_value), true)
			draw_circle(stem_top + Vector2(-3, 2) * scale_value, 4.0 * scale_value, leaf_color)
			draw_circle(stem_top + Vector2(3, 1) * scale_value, 4.2 * scale_value, leaf_color.lightened(0.05))
			if progress > 0.62:
				draw_circle(stem_top + Vector2(1, 3) * scale_value, 2.2 * scale_value, crop_color)
		"cotton":
			var cotton_top := position + Vector2(sway, -10) * scale_value
			draw_line(position, cotton_top, leaf_color, maxf(0.8, 1.4 * scale_value), true)
			if progress > 0.58:
				for ball_index in 3:
					draw_circle(cotton_top + Vector2((ball_index - 1) * 3, ball_index % 2 * 2) * scale_value, 2.6 * scale_value, crop_color)
		"lavender", "sunflower":
			var flower_top := position + Vector2(sway, -11) * scale_value
			draw_line(position, flower_top, leaf_color, maxf(0.8, 1.4 * scale_value), true)
			if progress > 0.45:
				draw_circle(flower_top, (2.6 if crop_id == "lavender" else 4.0) * scale_value, crop_color)
				if crop_id == "sunflower":
					draw_circle(flower_top, 1.7 * scale_value, Color("#79512D"))
		_:
			var stem_top := position + Vector2(sway, -10) * scale_value
			draw_line(position, stem_top, leaf_color.darkened(0.10), maxf(0.8, 1.4 * scale_value), true)
			draw_line(position + Vector2(0, -3) * scale_value, position + Vector2(-4, -7) * scale_value, leaf_color, maxf(0.8, 1.2 * scale_value), true)
			draw_line(position + Vector2(0, -4) * scale_value, position + Vector2(4, -8) * scale_value, leaf_color.lightened(0.04), maxf(0.8, 1.2 * scale_value), true)
			if progress > 0.62:
				draw_circle(stem_top, 2.3 * scale_value, crop_color)

func _draw_seed_sign(position: Vector2) -> void:
	draw_line(position, position + Vector2(0, -13) * camera_zoom, Color("#775036"), maxf(1.0, 1.8 * camera_zoom), true)
	var sign_rect := Rect2(position + Vector2(-6, -18) * camera_zoom, Vector2(12, 7) * camera_zoom)
	draw_rect(sign_rect, Color("#D9AF68"))
	draw_circle(sign_rect.get_center(), 1.5 * camera_zoom, Color("#6B9B4F"))

func _draw_animal_habitat(base: PackedVector2Array, visual: Dictionary, building: Dictionary) -> void:
	var center := _polygon_center(base)
	var grass := Color(String(visual.get("body_color", "#9BCB6D")))
	var roof := Color(String(visual.get("roof_color", "#9A6242")))
	var inset := _scale_polygon(base, 0.88)
	draw_colored_polygon(_offset_polygon(inset, Vector2(4, 6) * camera_zoom), Color(0.04, 0.12, 0.06, 0.18))
	draw_colored_polygon(inset, grass)
	draw_polyline(inset, grass.darkened(0.28), maxf(1.0, 1.5 * camera_zoom), true)
	_draw_plot_fence(inset, Color("#E0BE78"))
	var habitat_id := String(building.get("id", ""))
	var habitat: Dictionary = {}
	if game_state != null and game_state.rural_animals != null:
		habitat = game_state.rural_animals.get_habitat_view(habitat_id)
	var animal_id := String(habitat.get("animal_id", StepCityRuralCatalog.get_farm_building(String(building.get("catalog_id", ""))).get("animal", "chicken")))
	var animal_count := int(habitat.get("animal_count", 0))
	var hut_center := center + Vector2(-10, -10) * camera_zoom
	draw_rect(Rect2(hut_center + Vector2(-9, -13) * camera_zoom, Vector2(18, 18) * camera_zoom), grass.darkened(0.20))
	draw_colored_polygon(PackedVector2Array([
		hut_center + Vector2(-12, -12) * camera_zoom,
		hut_center + Vector2(0, -24) * camera_zoom,
		hut_center + Vector2(12, -12) * camera_zoom
	]), roof)
	draw_rect(Rect2(hut_center + Vector2(-3, -5) * camera_zoom, Vector2(6, 10) * camera_zoom), Color("#6C4934"))
	for animal_index in mini(animal_count, 5):
		var angle := float(animal_index) * 2.399 + 0.4
		var position := center + Vector2(7 + cos(angle) * 16, 3 + sin(angle) * 7) * camera_zoom
		_draw_mini_animal(position, animal_id, animal_index)
	if animal_count <= 0:
		_draw_rural_state_badge(center + Vector2(17, -22) * camera_zoom, "add", StepCityMobileUI.GOLD)
	else:
		match String(habitat.get("state", "hungry")):
			"ready": _draw_rural_state_badge(center + Vector2(17, -22) * camera_zoom, "ready", StepCityMobileUI.GOLD)
			"producing": _draw_rural_state_badge(center + Vector2(17, -22) * camera_zoom, "growing", StepCityMobileUI.SKY)
			_: _draw_rural_state_badge(center + Vector2(17, -22) * camera_zoom, "feed", StepCityMobileUI.CORAL)

func _draw_mini_animal(position: Vector2, animal_id: String, seed_value: int) -> void:
	var bob := sin(_visual_time * 2.0 + float(seed_value)) * (1.0 if not reduced_motion else 0.0) * camera_zoom
	var center := position + Vector2(0, bob)
	match animal_id:
		"chicken":
			draw_circle(center + Vector2(0, -4) * camera_zoom, 5.0 * camera_zoom, Color("#F5D17A"))
			draw_circle(center + Vector2(4, -8) * camera_zoom, 3.2 * camera_zoom, Color("#F7DE9A"))
			draw_colored_polygon(PackedVector2Array([center + Vector2(7, -8) * camera_zoom, center + Vector2(11, -6) * camera_zoom, center + Vector2(7, -4) * camera_zoom]), Color("#E88935"))
			draw_circle(center + Vector2(5, -9) * camera_zoom, maxf(0.7, camera_zoom), Color("#263238"))
		"bee":
			draw_circle(center + Vector2(-2, -5) * camera_zoom, 3.4 * camera_zoom, Color("#F1BD3F"))
			draw_line(center + Vector2(-3, -7) * camera_zoom, center + Vector2(0, -3) * camera_zoom, Color("#4D4635"), maxf(0.8, camera_zoom))
			draw_circle(center + Vector2(-5, -7) * camera_zoom, 2.3 * camera_zoom, Color(0.8, 0.95, 1.0, 0.62))
			draw_circle(center + Vector2(1, -8) * camera_zoom, 2.3 * camera_zoom, Color(0.8, 0.95, 1.0, 0.62))
		_:
			var body_color := Color("#C9AA82")
			if animal_id == "sheep": body_color = Color("#F0E9DE")
			elif animal_id == "goat": body_color = Color("#D1C3A8")
			draw_circle(center + Vector2(0, -5) * camera_zoom, 7.0 * camera_zoom, body_color)
			draw_circle(center + Vector2(6, -10) * camera_zoom, 4.0 * camera_zoom, body_color.darkened(0.08))
			draw_line(center + Vector2(-4, 0) * camera_zoom, center + Vector2(-4, 5) * camera_zoom, Color("#5D4938"), maxf(1.0, 1.5 * camera_zoom))
			draw_line(center + Vector2(3, 0) * camera_zoom, center + Vector2(3, 5) * camera_zoom, Color("#5D4938"), maxf(1.0, 1.5 * camera_zoom))
			draw_circle(center + Vector2(7, -11) * camera_zoom, maxf(0.7, camera_zoom), Color("#263238"))

func _draw_rural_state_badge(position: Vector2, state: String, accent: Color) -> void:
	var radius := 10.0 * camera_zoom
	draw_circle(position + Vector2(1, 2) * camera_zoom, radius, Color(0, 0, 0, 0.22))
	draw_circle(position, radius, accent)
	match state:
		"ready", "add": _draw_plus_symbol(position, 4.0 * camera_zoom, Color.WHITE)
		"feed":
			draw_circle(position + Vector2(-2, 0) * camera_zoom, 2.0 * camera_zoom, Color.WHITE)
			draw_circle(position + Vector2(3, -2) * camera_zoom, 1.5 * camera_zoom, Color.WHITE)
		"growing":
			draw_arc(position, 5.0 * camera_zoom, -PI * 0.5, PI * 0.75, 12, Color.WHITE, maxf(1.2, 1.8 * camera_zoom), true)
			draw_line(position, position + Vector2(0, -4) * camera_zoom, Color.WHITE, maxf(1.0, 1.5 * camera_zoom), true)

func _draw_flower_bed(base: PackedVector2Array, visual: Dictionary) -> void:
	var center := _polygon_center(base)
	var bed := _scale_polygon(base, 0.68)
	draw_colored_polygon(_offset_polygon(bed, Vector2(3, 5) * camera_zoom), Color(0.08, 0.14, 0.10, 0.18))
	draw_colored_polygon(bed, Color(String(visual.get("body_color", "#89D481"))).darkened(0.08))
	var flower_colors := [Color("#FF7DA4"), Color("#FFE26A"), Color("#FFFFFF"), Color("#9C7BEA")]
	for index in 10:
		var angle := float(index) * 2.399
		var radius := sqrt(float(index)) * 3.4 * camera_zoom
		var position := center + Vector2(cos(angle) * radius * 1.5, sin(angle) * radius * 0.65)
		draw_circle(position, maxf(1.2, 2.1 * camera_zoom), flower_colors[index % flower_colors.size()])

func _draw_bench(base: PackedVector2Array, visual: Dictionary) -> void:
	var center := _polygon_center(base)
	var wood := Color(String(visual.get("body_color", "#D39B67"))).darkened(0.12)
	var dark := Color(String(visual.get("roof_color", "#8B5733")))
	_draw_ellipse_shape(center + Vector2(3, 5) * camera_zoom, Vector2(15, 5) * camera_zoom, Color(0, 0, 0, 0.18))
	draw_line(center + Vector2(-13, 0) * camera_zoom, center + Vector2(13, 0) * camera_zoom, dark, maxf(4.0, 6.0 * camera_zoom))
	draw_line(center + Vector2(-12, -5) * camera_zoom, center + Vector2(12, -5) * camera_zoom, wood, maxf(3.0, 5.0 * camera_zoom))
	draw_line(center + Vector2(-10, 1) * camera_zoom, center + Vector2(-8, 8) * camera_zoom, dark, maxf(1.5, 2.0 * camera_zoom))
	draw_line(center + Vector2(10, 1) * camera_zoom, center + Vector2(8, 8) * camera_zoom, dark, maxf(1.5, 2.0 * camera_zoom))

func _draw_fountain(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	var center := _polygon_center(base)
	var stone := Color(String(visual.get("body_color", "#B9DCE8")))
	var water := Color(String(visual.get("roof_color", "#45AED2")))
	_draw_ellipse_shape(center + Vector2(3, 6) * camera_zoom, Vector2(19, 8) * camera_zoom, Color(0, 0, 0, 0.18))
	_draw_ellipse_shape(center, Vector2(19, 9) * camera_zoom, stone.darkened(0.18))
	_draw_ellipse_shape(center + Vector2(0, -2) * camera_zoom, Vector2(16, 7) * camera_zoom, water)
	draw_rect(Rect2(center + Vector2(-3, -24) * camera_zoom, Vector2(6, 22) * camera_zoom), stone.darkened(0.08))
	_draw_ellipse_shape(center + Vector2(0, -24) * camera_zoom, Vector2(9, 4) * camera_zoom, stone)
	if not reduced_motion:
		for stream in range(-1, 2):
			var phase := fposmod(_visual_time * 1.3 + float(stream) * 0.18, 1.0)
			var arc_center := center + Vector2(stream * 5, -27 + phase * 18) * camera_zoom
			draw_circle(arc_center, maxf(1.0, 1.6 * camera_zoom), Color(0.75, 0.96, 1.0, 0.72 * (1.0 - phase)))
	if level > 1:
		_draw_level_badge(center + Vector2(16, 8) * camera_zoom, level)

func _draw_park(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	var center := _polygon_center(base)
	var lawn := Color(String(visual.get("body_color", "#9DDD79")))
	var inset := _scale_polygon(base, 0.90)
	draw_colored_polygon(_offset_polygon(inset, Vector2(3, 6) * camera_zoom), Color(0, 0, 0, 0.14))
	draw_colored_polygon(inset, lawn.lightened(0.02))
	var path := PackedVector2Array([
		base[3].lerp(center, 0.30),
		center + Vector2(-4, 1) * camera_zoom,
		base[1].lerp(center, 0.30),
		center + Vector2(4, -1) * camera_zoom
	])
	draw_colored_polygon(path, Color("#E5C47F"))
	_draw_mini_tree(center + Vector2(-16, -10) * camera_zoom, 0.72)
	_draw_mini_tree(center + Vector2(18, -3) * camera_zoom, 0.62)
	_draw_bench_at(center + Vector2(0, 7) * camera_zoom, 0.60)
	if level >= 2:
		_draw_tiny_flowers(center + Vector2(-3, -1) * camera_zoom, level * 17)

func _draw_water_garden(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	var center := _polygon_center(base)
	var inset := _scale_polygon(base, 0.88)
	draw_colored_polygon(inset, Color(String(visual.get("body_color", "#78D0BC"))).darkened(0.08))
	var pond := _scale_polygon(base, 0.58)
	draw_colored_polygon(pond, StepCityDesign.COLOR_WATER_MID)
	draw_polyline(pond, StepCityDesign.COLOR_WATER_LIGHT, maxf(1.0, 2.0 * camera_zoom), true)
	for stone_index in 4:
		var t := (float(stone_index) + 0.5) / 4.0
		var point := pond[3].lerp(pond[1], t)
		_draw_ellipse_shape(point, Vector2(4.5, 2.2) * camera_zoom, Color("#D7D2B9"))
	_draw_mini_tree(center + Vector2(-21, -10) * camera_zoom, 0.65)
	if level > 1:
		_draw_lantern(center + Vector2(19, 0) * camera_zoom, 0.72)

func _draw_grove(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	var center := _polygon_center(base)
	draw_colored_polygon(_scale_polygon(base, 0.92), Color(String(visual.get("body_color", "#74BD63"))))
	var offsets := [Vector2(-28, -7), Vector2(0, -18), Vector2(27, -6), Vector2(-10, 6), Vector2(18, 8)]
	for index in offsets.size():
		var scale_value := 0.62 + float((index + level) % 3) * 0.10
		_draw_mini_tree(center + offsets[index] * camera_zoom, scale_value)
	var path := PackedVector2Array([
		base[3].lerp(center, 0.35), center + Vector2(-2, 3) * camera_zoom,
		base[1].lerp(center, 0.35), center + Vector2(4, -2) * camera_zoom
	])
	draw_colored_polygon(path, Color("#E6C988"))

func _draw_market_stall(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	var center := _polygon_center(base)
	var wood := Color(String(visual.get("body_color", "#F7D29D"))).darkened(0.18)
	var canopy := Color(String(visual.get("roof_color", "#EF5968")))
	_draw_ellipse_shape(center + Vector2(4, 7) * camera_zoom, Vector2(18, 7) * camera_zoom, Color(0, 0, 0, 0.18))
	var post_left := center + Vector2(-13, -2) * camera_zoom
	var post_right := center + Vector2(13, -2) * camera_zoom
	draw_line(post_left, post_left + Vector2(0, -24) * camera_zoom, wood, maxf(2.0, 3.0 * camera_zoom))
	draw_line(post_right, post_right + Vector2(0, -24) * camera_zoom, wood, maxf(2.0, 3.0 * camera_zoom))
	var canopy_rect := Rect2(center + Vector2(-18, -29) * camera_zoom, Vector2(36, 12) * camera_zoom)
	draw_rect(canopy_rect, canopy)
	for stripe in 4:
		if stripe % 2 == 0:
			draw_rect(Rect2(canopy_rect.position + Vector2(float(stripe) * canopy_rect.size.x / 4.0, 0), Vector2(canopy_rect.size.x / 4.0, canopy_rect.size.y)), Color.WHITE)
	var counter_rect := Rect2(center + Vector2(-15, -7) * camera_zoom, Vector2(30, 7) * camera_zoom)
	draw_rect(counter_rect, wood.lightened(0.14))
	for produce in 5:
		var color := Color("#FF6B55") if produce % 2 == 0 else Color("#F2C94C")
		draw_circle(center + Vector2(-10 + produce * 5, -9) * camera_zoom, maxf(1.2, 2.0 * camera_zoom), color)
	if level > 1:
		_draw_level_badge(center + Vector2(15, 5) * camera_zoom, level)

func _draw_monument(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	var center := _polygon_center(base)
	var stone := Color(String(visual.get("body_color", "#D9E4EA")))
	var gold := Color(String(visual.get("accent_color", "#FFCF45")))
	_draw_ellipse_shape(center + Vector2(4, 8) * camera_zoom, Vector2(25, 10) * camera_zoom, Color(0, 0, 0, 0.18))
	_draw_ellipse_shape(center, Vector2(23, 9) * camera_zoom, stone.darkened(0.15))
	draw_rect(Rect2(center + Vector2(-9, -35) * camera_zoom, Vector2(18, 36) * camera_zoom), stone)
	var path_points := PackedVector2Array()
	for index in 8:
		var t := float(index) / 7.0
		var point := center + Vector2(sin(t * PI * 1.3) * 9.0, -42.0 - t * 25.0) * camera_zoom
		path_points.append(point)
	draw_polyline(path_points, gold, maxf(3.0, 5.0 * camera_zoom), true)
	_draw_star(path_points[path_points.size() - 1], 7 * camera_zoom, 3.5 * camera_zoom, gold.lightened(0.15), 5)
	if level > 1:
		_draw_level_badge(center + Vector2(20, 7) * camera_zoom, level)

func _draw_windmill(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	_draw_structure(base, visual, level, "windmill")
	var center := _polygon_center(base) + Vector2(0, -56) * camera_zoom
	var angle_offset := _visual_time * 0.45 if not reduced_motion else 0.5
	for blade in 4:
		var angle := angle_offset + float(blade) * PI * 0.5
		var direction := Vector2(cos(angle), sin(angle))
		var perpendicular := Vector2(-direction.y, direction.x)
		var start := center + direction * 5.0 * camera_zoom
		var end := center + direction * 28.0 * camera_zoom
		var width := 4.0 * camera_zoom
		draw_colored_polygon(PackedVector2Array([
			start - perpendicular * width * 0.35,
			end - perpendicular * width,
			end + perpendicular * width,
			start + perpendicular * width * 0.35
		]), Color("#EEDDB7"))
	draw_circle(center, maxf(3.0, 5.0 * camera_zoom), Color("#8A5E43"))

func _draw_plaza(base: PackedVector2Array, visual: Dictionary, level: int) -> void:
	var center := _polygon_center(base)
	var stone := Color(String(visual.get("body_color", "#D7B988")))
	var inset := _scale_polygon(base, 0.92)
	draw_colored_polygon(inset, stone)
	for stripe in 5:
		var t := (float(stripe) + 1.0) / 6.0
		draw_line(inset[3].lerp(inset[0], t), inset[2].lerp(inset[1], t), stone.darkened(0.08), maxf(0.7, camera_zoom))
	_draw_market_umbrella(center + Vector2(-18, -7) * camera_zoom, Color("#EF6A67"), 0.70)
	_draw_market_umbrella(center + Vector2(17, 1) * camera_zoom, Color("#5DB9CE"), 0.65)
	if level >= 2:
		_draw_lantern(center + Vector2(0, -12) * camera_zoom, 0.75)

func _draw_lanterns(base: PackedVector2Array, visual: Dictionary) -> void:
	var center := _polygon_center(base)
	_draw_lantern(center + Vector2(-9, 0) * camera_zoom, 0.90)
	_draw_lantern(center + Vector2(9, 0) * camera_zoom, 0.90)
	var glow := Color(String(visual.get("accent_color", "#FFE274")))
	draw_circle(center + Vector2(-9, -12) * camera_zoom, 10 * camera_zoom, StepCityDesign.alpha(glow, 0.08))
	draw_circle(center + Vector2(9, -12) * camera_zoom, 10 * camera_zoom, StepCityDesign.alpha(glow, 0.08))

func _draw_resource_bubble(building: Dictionary, base: PackedVector2Array, visual: Dictionary) -> void:
	var catalog_id := _modern_id(String(building.get("catalog_id", "")))
	var income: Dictionary = visual.get("income", {})
	if income.is_empty() or catalog_id == "city_hall":
		return
	var building_id := String(building.get("id", ""))
	var hash_value := absi(building_id.hash())
	var ready_cycle := fposmod(_visual_time * 0.05 + float(hash_value % 100) / 100.0, 1.0)
	if ready_cycle < 0.45:
		return
	var resource := "coins"
	for key: String in income:
		if int(income[key]) > 0:
			resource = key
			break
	var center := _polygon_center(base) + Vector2(0, -62) * camera_zoom
	var bob := sin(_visual_time * 2.2 + float(hash_value % 31)) * (2.0 if not reduced_motion else 0.0) * camera_zoom
	center.y += bob
	var radius := 11.0 * camera_zoom
	draw_circle(center + Vector2(2, 4) * camera_zoom, radius, Color(0, 0, 0, 0.16))
	draw_circle(center, radius, Color.WHITE)
	draw_circle(center, radius - 2.0 * camera_zoom, StepCityDesign.mix_surface(StepCityDesign.resource_color(resource), 0.68))
	_draw_resource_symbol(center, resource, 5.5 * camera_zoom)

func _draw_resource_symbol(center: Vector2, resource: String, radius: float) -> void:
	var color := StepCityDesign.resource_dark_color(resource)
	match resource:
		"coins":
			draw_circle(center, radius, StepCityDesign.COLOR_GOLD)
			draw_circle(center, radius, color, false, maxf(1.0, camera_zoom))
			draw_line(center + Vector2(-radius * 0.35, 0), center + Vector2(radius * 0.35, 0), color, maxf(1.0, camera_zoom))
		"strides":
			_draw_ellipse_shape(center + Vector2(-2, 1) * camera_zoom, Vector2(radius * 0.55, radius), StepCityDesign.COLOR_CORAL)
			draw_circle(center + Vector2(radius * 0.45, -radius * 0.55), radius * 0.25, StepCityDesign.COLOR_CORAL)
		"food":
			draw_circle(center, radius * 0.75, Color("#78C952"))
			draw_line(center, center + Vector2(radius * 0.25, -radius), color, maxf(1.0, camera_zoom))
		"wood":
			draw_rect(Rect2(center - Vector2(radius * 0.75, radius * 0.35), Vector2(radius * 1.5, radius * 0.7)), Color("#B97942"))
			for line_index in 3:
				var y := center.y + float(line_index - 1) * radius * 0.25
				draw_line(Vector2(center.x - radius * 0.65, y), Vector2(center.x + radius * 0.65, y), color, maxf(0.7, camera_zoom))
		"stone":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-radius, radius * 0.5), center + Vector2(-radius * 0.4, -radius),
				center + Vector2(radius * 0.7, -radius * 0.7), center + Vector2(radius, radius * 0.55)
			]), Color("#9BAAB4"))
		_:
			draw_circle(center, radius * 0.72, StepCityDesign.resource_color(resource))

func _draw_ambient_people() -> void:
	if not show_ambient_citizens:
		return
	for person: Dictionary in _ambient_people:
		var position: Vector2 = world_to_screen(Vector2(person.get("position", Vector2.ZERO)))
		var scale_value := camera_zoom * float(person.get("scale", 1.0))
		var shirt := Color(String(person.get("shirt", "#FF7B4D")))
		var facing := float(person.get("facing", 1.0))
		_draw_ellipse_shape(position + Vector2(2, 4) * scale_value, Vector2(5, 2.5) * scale_value, Color(0, 0, 0, 0.16))
		draw_line(position + Vector2(-2, 1) * scale_value, position + Vector2(-2 - facing, 7) * scale_value, Color("#45515A"), maxf(1.0, 1.8 * scale_value))
		draw_line(position + Vector2(2, 1) * scale_value, position + Vector2(2 + facing, 7) * scale_value, Color("#45515A"), maxf(1.0, 1.8 * scale_value))
		draw_circle(position + Vector2(0, -3) * scale_value, 4.2 * scale_value, shirt)
		draw_circle(position + Vector2(0, -10) * scale_value, 3.7 * scale_value, Color("#F3C69D"))
		draw_arc(position + Vector2(0, -11) * scale_value, 3.8 * scale_value, PI, TAU, 12, Color(String(person.get("hair", "#6B4636"))), maxf(1.0, 2.0 * scale_value))

func _draw_placement_preview() -> void:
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
	var footprint := _get_size(catalog_id, rotation)
	var is_valid := game_state != null and game_state.can_place(catalog_id, hovered_cell, rotation, ignored_id)
	var polygon := _footprint_polygon(hovered_cell, footprint)
	var color := StepCityDesign.COLOR_SUCCESS if is_valid else StepCityDesign.COLOR_DANGER
	draw_colored_polygon(polygon, StepCityDesign.alpha(color, 0.32))
	draw_polyline(polygon, color.lightened(0.18), maxf(2.0, 3.0 * camera_zoom), true)
	var center := _polygon_center(polygon)
	var symbol_radius := 10.0 * camera_zoom
	draw_circle(center, symbol_radius, Color.WHITE)
	draw_circle(center, symbol_radius - camera_zoom, color)
	draw_line(center + Vector2(-4, 0) * camera_zoom, center + Vector2(4, 0) * camera_zoom, Color.WHITE, maxf(1.5, 2.0 * camera_zoom))
	if is_valid:
		draw_line(center + Vector2(0, -4) * camera_zoom, center + Vector2(0, 4) * camera_zoom, Color.WHITE, maxf(1.5, 2.0 * camera_zoom))
	else:
		draw_line(center + Vector2(-3, -3) * camera_zoom, center + Vector2(3, 3) * camera_zoom, Color.WHITE, maxf(1.5, 2.0 * camera_zoom))

func _draw_sparkles() -> void:
	if reduced_motion:
		return
	for sparkle: Dictionary in _sparkles:
		var phase := fposmod(_visual_time * float(sparkle.get("speed", 0.2)) + float(sparkle.get("phase", 0.0)), 1.0)
		if phase < 0.82:
			continue
		var cell: Vector2 = sparkle.get("cell", Vector2.ZERO)
		var position := world_to_screen(cell) + Vector2(0, -12 - phase * 18) * camera_zoom
		var opacity := sin((phase - 0.82) / 0.18 * PI)
		_draw_star(position, 3.5 * camera_zoom, 1.6 * camera_zoom, Color(1.0, 0.90, 0.45, opacity), 4)

func _draw_edge_vignette() -> void:
	var border_color := Color(0.08, 0.25, 0.30, 0.07)
	for index in 8:
		var inset := float(index)
		draw_rect(Rect2(Vector2(inset, inset), size - Vector2.ONE * inset * 2.0), border_color, false, 1.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)
	elif event is InputEventScreenTouch:
		_handle_screen_touch(event)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event)

func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		_zoom_about(event.position, target_camera_zoom + 0.08)
		accept_event()
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		_zoom_about(event.position, target_camera_zoom - 0.08)
		accept_event()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_pointer_down = true
		_pointer_start = event.position
		_pointer_last = event.position
		_dragging = false
		hovered_cell = screen_to_cell(event.position)
		queue_redraw()
	else:
		if _pointer_down and not _dragging:
			_handle_tap(event.position)
		_pointer_down = false
		_dragging = false

func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	hovered_cell = screen_to_cell(event.position)
	if _pointer_down:
		if not _dragging and event.position.distance_to(_pointer_start) >= DRAG_THRESHOLD:
			_dragging = true
		if _dragging:
			var delta_value := (event.position - _pointer_last) / camera_zoom
			target_camera_offset = _clamp_camera_offset(target_camera_offset + delta_value)
			camera_offset = target_camera_offset
			camera_changed.emit(target_camera_offset, target_camera_zoom)
		_pointer_last = event.position
	queue_redraw()

func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touch_positions[event.index] = event.position
		_active_touch_count = _touch_positions.size()
		if _active_touch_count == 1:
			_pointer_down = true
			_pointer_start = event.position
			_pointer_last = event.position
			_dragging = false
		elif _active_touch_count == 2:
			var positions := _touch_positions.values()
			_pinch_start_distance = Vector2(positions[0]).distance_to(Vector2(positions[1]))
			_pinch_start_zoom = target_camera_zoom
	else:
		var was_single := _active_touch_count == 1
		_touch_positions.erase(event.index)
		_active_touch_count = _touch_positions.size()
		if was_single and _pointer_down and not _dragging:
			_handle_tap(event.position)
		if _active_touch_count == 0:
			_pointer_down = false
			_dragging = false

func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	_touch_positions[event.index] = event.position
	_active_touch_count = _touch_positions.size()
	if _active_touch_count >= 2:
		var positions := _touch_positions.values()
		var distance := Vector2(positions[0]).distance_to(Vector2(positions[1]))
		if _pinch_start_distance > 0.0:
			set_camera(target_camera_offset, _pinch_start_zoom * distance / _pinch_start_distance, true)
		return
	if not _dragging and event.position.distance_to(_pointer_start) >= DRAG_THRESHOLD:
		_dragging = true
	if _dragging:
		var delta_value := event.relative / camera_zoom
		target_camera_offset = _clamp_camera_offset(target_camera_offset + delta_value)
		camera_offset = target_camera_offset
		camera_changed.emit(target_camera_offset, target_camera_zoom)
	_pointer_last = event.position
	queue_redraw()

func _handle_tap(position: Vector2) -> void:
	if is_friend_city:
		return
	var cell := screen_to_cell(position)
	if cell.x < 0:
		return
	hovered_cell = cell
	if not _is_cell_unlocked(cell):
		var locked_plot_id := _plot_at_cell(cell)
		if not locked_plot_id.is_empty():
			locked_plot_pressed.emit(locked_plot_id)
		return
	if not preview_catalog_id.is_empty() or not move_building_id.is_empty():
		tile_pressed.emit(cell)
		return
	var building_id := _building_at_cell(cell)
	if not building_id.is_empty():
		selected_building_id = building_id
		building_pressed.emit(building_id)
	else:
		if game_state != null and game_state.obstacles != null:
			var obstacle_id := game_state.obstacles.obstacle_at_cell(cell)
			if not obstacle_id.is_empty():
				obstacle_pressed.emit(obstacle_id)
				return
		var previous := selected_building_id
		selected_building_id = ""
		empty_space_pressed.emit(cell)
		if not previous.is_empty():
			queue_redraw()

func _zoom_about(screen_position: Vector2, requested_zoom: float) -> void:
	var before := screen_to_world(screen_position)
	target_camera_zoom = clampf(requested_zoom, MIN_ZOOM, MAX_ZOOM)
	camera_zoom = target_camera_zoom
	var after := screen_to_world(screen_position)
	var delta_world := after - before
	var metrics := _metrics()
	var half_width: float = metrics["half_width"]
	var half_height: float = metrics["half_height"]
	target_camera_offset += Vector2(
		(delta_world.x - delta_world.y) * half_width,
		(delta_world.x + delta_world.y) * half_height
	)
	target_camera_offset = _clamp_camera_offset(target_camera_offset)
	camera_offset = target_camera_offset
	camera_changed.emit(target_camera_offset, target_camera_zoom)
	queue_redraw()

func _focus_building(building_id: String) -> void:
	var screen_position := get_building_screen_position(building_id)
	if screen_position == Vector2.ZERO:
		return
	var desired := Vector2(size.x * 0.5, size.y * 0.52)
	var delta_value := (desired - screen_position) / camera_zoom
	target_camera_offset = _clamp_camera_offset(target_camera_offset + delta_value)
	camera_changed.emit(target_camera_offset, target_camera_zoom)

func _source_buildings() -> Array[Dictionary]:
	if is_friend_city:
		return friend_buildings
	if game_state != null:
		return game_state.buildings
	return []

func _sorted_buildings(source: Array[Dictionary]) -> Array[Dictionary]:
	var signature := "%d:" % source.size()
	for building: Dictionary in source:
		signature += "%s,%s,%s,%s;" % [
			building.get("id", ""), building.get("x", 0),
			building.get("y", 0), building.get("level", 1)
		]
	if signature == _cache_signature:
		return _cached_sorted_buildings
	_cached_sorted_buildings = source.duplicate(true)
	_cached_sorted_buildings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_depth := int(a.get("x", 0)) + int(a.get("y", 0))
		var b_depth := int(b.get("x", 0)) + int(b.get("y", 0))
		if a_depth == b_depth:
			return int(a.get("x", 0)) < int(b.get("x", 0))
		return a_depth < b_depth
	)
	_cache_signature = signature
	return _cached_sorted_buildings

func _get_building(building_id: String) -> Dictionary:
	for building: Dictionary in _source_buildings():
		if String(building.get("id", "")) == building_id:
			return building
	return {}

func _building_at_cell(cell: Vector2i) -> String:
	var source := _source_buildings()
	for index in range(source.size() - 1, -1, -1):
		var building: Dictionary = source[index]
		var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
		var footprint := _get_size(String(building.get("catalog_id", "")), int(building.get("rotation", 0)))
		if Rect2i(position, footprint).has_point(cell):
			return String(building.get("id", ""))
	return ""

func _occupied_cells() -> Dictionary:
	var result: Dictionary = {}
	for building: Dictionary in _source_buildings():
		var position := Vector2i(int(building.get("x", 0)), int(building.get("y", 0)))
		var footprint := _get_size(String(building.get("catalog_id", "")), int(building.get("rotation", 0)))
		for x_offset in footprint.x:
			for y_offset in footprint.y:
				result[_cell_key(position + Vector2i(x_offset, y_offset))] = true
	return result

func _visual_data(catalog_id: String) -> Dictionary:
	var modern_id := _modern_id(catalog_id)
	var result := StepCityContentCatalog.get_building(modern_id)
	if not result.is_empty():
		result["catalog_id"] = modern_id
		return result
	var legacy := BuildingCatalog.get_item(catalog_id)
	if legacy.is_empty():
		return {}
	return {
		"catalog_id": catalog_id,
		"name": legacy.get("name", catalog_id),
		"category": legacy.get("category", "Decorations"),
		"archetype": _legacy_archetype(catalog_id),
		"size": legacy.get("size", [1, 1]),
		"body_color": legacy.get("color", "#FFF0B6"),
		"roof_color": legacy.get("roof", "#F36F56"),
		"accent_color": "#FFE174",
		"income": {"coins": legacy.get("income", 0)}
	}

func _modern_id(catalog_id: String) -> String:
	return String(LEGACY_ALIASES.get(catalog_id, catalog_id))

func _legacy_archetype(catalog_id: String) -> String:
	match catalog_id:
		"city_hall": return "hall"
		"tree": return "tree"
		"flower_bed": return "flowers"
		"fountain": return "fountain"
		"bench": return "bench"
		"pocket_park": return "park"
		"bakery": return "bakery"
		"farm_plot": return "farm_field"
		"chicken_coop", "cow_pasture", "sheep_pen", "goat_yard", "bee_garden": return "animal_habitat"
		"feed_mill", "dairy", "sugar_mill", "preserves_kitchen", "loom", "farm_kitchen", "oil_press": return "workshop"
		_: return "cottage"

func _get_size(catalog_id: String, rotation: int = 0) -> Vector2i:
	var modern_id := _modern_id(catalog_id)
	if StepCityContentCatalog.BUILDINGS.has(modern_id):
		return StepCityContentCatalog.get_size(modern_id, rotation)
	return BuildingCatalog.get_size(catalog_id, rotation)

func _metrics() -> Dictionary:
	var usable_width := maxf(180.0, size.x - 26.0)
	var visible_span := 8.0
	var cell_width := minf(70.0, usable_width / visible_span)
	var cell_height := cell_width * 0.50
	return {
		"cell_width": cell_width,
		"cell_height": cell_height,
		"half_width": cell_width * 0.5,
		"half_height": cell_height * 0.5,
		"origin": Vector2(size.x * 0.5, maxf(72.0, size.y * 0.25))
	}

func _tile_polygon(cell: Vector2) -> PackedVector2Array:
	var metrics := _metrics()
	var center := world_to_screen(cell)
	var half_width: float = metrics["half_width"] * camera_zoom
	var half_height: float = metrics["half_height"] * camera_zoom
	return PackedVector2Array([
		center + Vector2(0, -half_height),
		center + Vector2(half_width, 0),
		center + Vector2(0, half_height),
		center + Vector2(-half_width, 0)
	])

func _footprint_polygon(position: Vector2i, footprint: Vector2i) -> PackedVector2Array:
	var top_tile := _tile_polygon(Vector2(position))
	var right_tile := _tile_polygon(Vector2(position + Vector2i(footprint.x - 1, 0)))
	var bottom_tile := _tile_polygon(Vector2(position + footprint - Vector2i.ONE))
	var left_tile := _tile_polygon(Vector2(position + Vector2i(0, footprint.y - 1)))
	return PackedVector2Array([top_tile[0], right_tile[1], bottom_tile[2], left_tile[3]])

func _island_hull(padding: float) -> PackedVector2Array:
	var grid_size := _grid_size()
	var top := _tile_polygon(Vector2(0, 0))[0]
	var right := _tile_polygon(Vector2(grid_size.x - 1, 0))[1]
	var bottom := _tile_polygon(Vector2(grid_size - Vector2i.ONE))[2]
	var left := _tile_polygon(Vector2(0, grid_size.y - 1))[3]
	var center := (top + right + bottom + left) * 0.25
	var result := PackedVector2Array()
	for point: Vector2 in [top, right, bottom, left]:
		var direction := (point - center).normalized()
		result.append(point + direction * padding * camera_zoom)
	return result

func _scale_polygon(polygon: PackedVector2Array, scale_value: float) -> PackedVector2Array:
	var center := _polygon_center(polygon)
	var result := PackedVector2Array()
	for point: Vector2 in polygon:
		result.append(center + (point - center) * scale_value)
	return result

func _offset_polygon(polygon: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point: Vector2 in polygon:
		result.append(point + offset)
	return result

func _polygon_center(polygon: PackedVector2Array) -> Vector2:
	if polygon.is_empty():
		return Vector2.ZERO
	var result := Vector2.ZERO
	for point: Vector2 in polygon:
		result += point
	return result / float(polygon.size())

func _draw_ellipse_shape(center: Vector2, radii: Vector2, color: Color, segments: int = 32) -> void:
	var points := PackedVector2Array()
	for index in segments:
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)

func _draw_star(center: Vector2, outer_radius: float, inner_radius: float, color: Color, points_count: int) -> void:
	var points := PackedVector2Array()
	for index in points_count * 2:
		var radius := outer_radius if index % 2 == 0 else inner_radius
		var angle := -PI * 0.5 + float(index) * PI / float(points_count)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, color)

func _draw_level_badge(position: Vector2, level: int) -> void:
	var radius := maxf(7.0, 9.0 * camera_zoom)
	draw_circle(position + Vector2(1, 2) * camera_zoom, radius, Color(0, 0, 0, 0.22))
	draw_circle(position, radius, StepCityDesign.COLOR_VIOLET_DARK)
	draw_circle(position, radius - maxf(1.0, camera_zoom), StepCityDesign.COLOR_VIOLET)
	var font := get_theme_default_font()
	var text := str(level)
	var font_size := clampi(int(11 * camera_zoom), 9, 15)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(font, position + Vector2(-text_size.x * 0.5, text_size.y * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

func _draw_mini_tree(position: Vector2, scale_value: float) -> void:
	var final_scale := scale_value * camera_zoom
	draw_rect(Rect2(position + Vector2(-2, -8) * final_scale, Vector2(4, 14) * final_scale), Color("#835739"))
	draw_circle(position + Vector2(-3, -11) * final_scale, 8 * final_scale, Color("#4F9F55"))
	draw_circle(position + Vector2(4, -11) * final_scale, 9 * final_scale, Color("#5CB35D"))
	draw_circle(position + Vector2(0, -17) * final_scale, 10 * final_scale, Color("#72C768"))
	draw_circle(position + Vector2(-3, -19) * final_scale, 4 * final_scale, Color("#9BDA76"))

func _draw_bench_at(position: Vector2, scale_value: float) -> void:
	var final_scale := scale_value * camera_zoom
	draw_line(position + Vector2(-9, -2) * final_scale, position + Vector2(9, -2) * final_scale, Color("#A76E42"), maxf(2.0, 4.0 * final_scale))
	draw_line(position + Vector2(-8, 1) * final_scale, position + Vector2(-7, 6) * final_scale, Color("#69442F"), maxf(1.0, 1.7 * final_scale))
	draw_line(position + Vector2(8, 1) * final_scale, position + Vector2(7, 6) * final_scale, Color("#69442F"), maxf(1.0, 1.7 * final_scale))

func _draw_lantern(position: Vector2, scale_value: float) -> void:
	var final_scale := scale_value * camera_zoom
	draw_line(position, position + Vector2(0, -20) * final_scale, Color("#44525A"), maxf(1.0, 2.0 * final_scale))
	draw_line(position + Vector2(0, -19) * final_scale, position + Vector2(7, -19) * final_scale, Color("#44525A"), maxf(1.0, 2.0 * final_scale))
	var lamp_center := position + Vector2(7, -15) * final_scale
	draw_circle(lamp_center, 7 * final_scale, Color(1.0, 0.83, 0.31, 0.12))
	draw_rect(Rect2(lamp_center - Vector2(3, 4) * final_scale, Vector2(6, 8) * final_scale), Color("#FFE074"))

func _draw_market_umbrella(position: Vector2, color: Color, scale_value: float) -> void:
	var final_scale := scale_value * camera_zoom
	draw_line(position, position + Vector2(0, -18) * final_scale, Color("#77553F"), maxf(1.0, 2.0 * final_scale))
	var canopy_center := position + Vector2(0, -19) * final_scale
	draw_colored_polygon(PackedVector2Array([
		canopy_center + Vector2(-12, 3) * final_scale,
		canopy_center + Vector2(0, -6) * final_scale,
		canopy_center + Vector2(12, 3) * final_scale
	]), color)
	_draw_ellipse_shape(position + Vector2(0, 2) * final_scale, Vector2(10, 3) * final_scale, Color("#E8C78A"))

func _archetype_height_bonus(archetype: String) -> float:
	match archetype:
		"hall": return 17.0
		"tower": return 42.0
		"library": return 15.0
		"station": return 9.0
		"courtyard": return 5.0
		"conservatory": return 8.0
		"pavilion": return 12.0
		_: return 0.0

func _season_theme() -> Dictionary:
	return Dictionary(StepCityContentCatalog.SEASON_THEMES.get(season_id, StepCityContentCatalog.SEASON_THEMES["spring_bloom"]))

func _cell_key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]

func _clamp_camera_offset(value: Vector2) -> Vector2:
	return Vector2(
		clampf(value.x, CAMERA_BOUNDS.position.x, CAMERA_BOUNDS.end.x),
		clampf(value.y, CAMERA_BOUNDS.position.y, CAMERA_BOUNDS.end.y)
	)

func _on_resized() -> void:
	queue_redraw()

func _grid_size() -> Vector2i:
	return FRIEND_GRID_SIZE if is_friend_city else GRID_SIZE

func _default_camera_offset() -> Vector2:
	if is_friend_city:
		return Vector2.ZERO
	var metrics := _metrics()
	var half_height := float(metrics.get("half_height", 15.0))
	var world_center := Vector2(float(GRID_SIZE.x - 1) * 0.5, float(GRID_SIZE.y - 1) * 0.5)
	var projected_y := (world_center.x + world_center.y) * half_height
	var desired_y := size.y * 0.50
	var origin_y := float(Vector2(metrics.get("origin", Vector2.ZERO)).y)
	return Vector2(0, desired_y - origin_y - projected_y)

func _apply_initial_camera() -> void:
	set_camera(_default_camera_offset(), DEFAULT_ZOOM, true)

func _plot_at_cell(cell: Vector2i) -> String:
	if is_friend_city:
		return "friend_city"
	if game_state != null:
		return game_state.expansion.get_plot_at_cell(cell)
	return StepCityPlotCatalog.plot_at_cell(cell)

func _is_cell_unlocked(cell: Vector2i) -> bool:
	if is_friend_city:
		return cell.x >= 0 and cell.y >= 0 and cell.x < FRIEND_GRID_SIZE.x and cell.y < FRIEND_GRID_SIZE.y
	if game_state != null:
		return game_state.expansion.is_cell_unlocked(cell)
	return true

func _plot_polygon(bounds: Rect2i) -> PackedVector2Array:
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return PackedVector2Array()
	var top_tile := _tile_polygon(Vector2(bounds.position))
	var right_tile := _tile_polygon(Vector2(bounds.position + Vector2i(bounds.size.x - 1, 0)))
	var bottom_tile := _tile_polygon(Vector2(bounds.end - Vector2i.ONE))
	var left_tile := _tile_polygon(Vector2(bounds.position + Vector2i(0, bounds.size.y - 1)))
	return PackedVector2Array([top_tile[0], right_tile[1], bottom_tile[2], left_tile[3]])

func _create_ambient_people() -> void:
	_ambient_people.clear()
	var colors := ["#F26B58", "#4EAAC6", "#8F6BD7", "#E7A93D", "#63B56B"]
	var hair_colors := ["#6A4431", "#3F312B", "#A9683D", "#D1A05E"]
	for index in 7:
		var world_shift := Vector2.ZERO if is_friend_city else Vector2(4, 4)
		_ambient_people.append({
			"position": world_shift + Vector2(2.2 + float(index % 3) * 1.25, 6.8 - float(index) * 0.62),
			"path_start": world_shift + Vector2(2.0 + float(index % 2) * 0.6, 7.2 - float(index % 3)),
			"path_end": world_shift + Vector2(5.8 - float(index % 3) * 0.4, 1.5 + float(index % 4)),
			"progress": fposmod(float(index) * 0.173, 1.0),
			"speed": 0.012 + float(index % 4) * 0.003,
			"direction": 1.0 if index % 2 == 0 else -1.0,
			"facing": 1.0,
			"scale": 0.78 + float(index % 3) * 0.06,
			"shirt": colors[index % colors.size()],
			"hair": hair_colors[index % hair_colors.size()]
		})

func _update_ambient_people(delta: float) -> void:
	if reduced_motion:
		return
	for index in _ambient_people.size():
		var person: Dictionary = _ambient_people[index]
		var progress := float(person.get("progress", 0.0))
		var direction := float(person.get("direction", 1.0))
		progress += delta * float(person.get("speed", 0.01)) * direction
		if progress >= 1.0:
			progress = 1.0
			direction = -1.0
		elif progress <= 0.0:
			progress = 0.0
			direction = 1.0
		person["progress"] = progress
		person["direction"] = direction
		person["facing"] = direction
		var eased := StepCityDesign.smooth_step(progress)
		var start: Vector2 = person.get("path_start", Vector2.ZERO)
		var end: Vector2 = person.get("path_end", Vector2.ONE)
		person["position"] = start.lerp(end, eased)
		_ambient_people[index] = person

func _create_sparkles() -> void:
	_sparkles.clear()
	for index in 18:
		var cell := Vector2(float((index * 5) % 8), float((index * 3 + 1) % 8))
		if not is_friend_city:
			cell += Vector2(4, 4)
		_sparkles.append({
			"cell": cell,
			"phase": float(index) / 18.0,
			"speed": 0.08 + float(index % 4) * 0.025
		})

func _default_friend_city() -> Array[Dictionary]:
	return [
		{"id":"friend_hall", "catalog_id":"city_hall", "x":3, "y":2, "rotation":0, "level":4},
		{"id":"friend_home_a", "catalog_id":"sunny_cottage", "x":1, "y":1, "rotation":0, "level":3},
		{"id":"friend_bakery", "catalog_id":"corner_bakery", "x":5, "y":1, "rotation":0, "level":2},
		{"id":"friend_park", "catalog_id":"pocket_park", "x":1, "y":5, "rotation":0, "level":2},
		{"id":"friend_shop", "catalog_id":"little_bookshop", "x":5, "y":5, "rotation":0, "level":3},
		{"id":"friend_tree", "catalog_id":"maple_tree", "x":6, "y":5, "rotation":0, "level":1},
		{"id":"friend_fountain", "catalog_id":"town_fountain", "x":6, "y":6, "rotation":0, "level":2},
		{"id":"friend_flowers", "catalog_id":"flower_bed", "x":0, "y":4, "rotation":0, "level":1},
		{"id":"friend_stall", "catalog_id":"market_stall", "x":0, "y":2, "rotation":0, "level":2},
		{"id":"friend_lanterns", "catalog_id":"lantern_row", "x":4, "y":6, "rotation":0, "level":1}
	]
