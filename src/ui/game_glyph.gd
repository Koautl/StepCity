class_name StepCityGameGlyph
extends Control

## Resolution-independent icon renderer used by the mobile HUD.
##
## The game intentionally avoids relying on emoji or platform icon fonts. Every
## symbol is drawn from simple geometry so it remains crisp, recolorable, and
## consistent on Android, iOS, desktop, and screenshots.

@export var icon_id := "home":
	set(value):
		icon_id = value
		queue_redraw()
@export var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()
@export var secondary_color := Color(1, 1, 1, 0.55):
	set(value):
		secondary_color = value
		queue_redraw()
@export var line_width := 2.4:
	set(value):
		line_width = value
		queue_redraw()
@export var filled := true:
	set(value):
		filled = value
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(24, 24)
	resized.connect(queue_redraw)

func configure(new_icon_id: String, new_color: Color = Color.WHITE, new_secondary: Color = Color(1, 1, 1, 0.55)) -> StepCityGameGlyph:
	icon_id = new_icon_id
	color = new_color
	secondary_color = new_secondary
	return self

func _draw() -> void:
	var center := size * 0.5
	var radius := maxf(2.0, minf(size.x, size.y) * 0.42)
	match icon_id:
		"home", "city":
			_draw_home(center, radius)
		"hammer", "build":
			_draw_hammer(center, radius)
		"goals", "quest", "clipboard":
			_draw_clipboard(center, radius)
		"friends", "social":
			_draw_friends(center, radius)
		"map", "expand", "deed":
			_draw_map(center, radius)
		"shoe", "steps", "walk":
			_draw_shoe(center, radius)
		"coin", "coins":
			_draw_coin(center, radius)
		"star", "rating":
			_draw_star_icon(center, radius)
		"settings", "gear":
			_draw_gear(center, radius)
		"close", "x":
			_draw_close(center, radius)
		"back", "arrow_left":
			_draw_back(center, radius)
		"next", "arrow_right":
			_draw_next(center, radius)
		"plus", "add":
			_draw_plus(center, radius)
		"check", "done":
			_draw_check(center, radius)
		"lock":
			_draw_lock(center, radius)
		"unlock":
			_draw_unlock(center, radius)
		"crate", "supplies":
			_draw_crate(center, radius)
		"marker", "stake":
			_draw_stake(center, radius)
		"mallet":
			_draw_mallet(center, radius)
		"saw":
			_draw_saw(center, radius)
		"shovel":
			_draw_shovel(center, radius)
		"fragment", "ticket":
			_draw_ticket(center, radius)
		"compass", "survey":
			_draw_compass(center, radius)
		"clock", "timer":
			_draw_clock(center, radius)
		"tree", "pine":
			_draw_tree(center, radius)
		"flower", "garden":
			_draw_flower(center, radius)
		"sun", "sunflower":
			_draw_sun(center, radius)
		"water", "drop":
			_draw_water(center, radius)
		"wheat", "flour":
			_draw_wheat(center, radius)
		"corn":
			_draw_corn(center, radius)
		"carrot":
			_draw_carrot(center, radius)
		"tomato", "apple", "strawberry", "blueberry", "cocoa":
			_draw_fruit(center, radius, icon_id)
		"pumpkin":
			_draw_pumpkin(center, radius)
		"cotton", "wool":
			_draw_cotton(center, radius)
		"egg":
			_draw_egg(center, radius)
		"milk", "cream":
			_draw_milk(center, radius)
		"feed", "soybean", "sugarcane":
			_draw_feed(center, radius)
		"bread", "muffin", "pie", "tart", "cake":
			_draw_baked_good(center, radius, icon_id)
		"cheese", "butter":
			_draw_cheese(center, radius)
		"honey":
			_draw_honey(center, radius)
		"yarn", "fabric", "scarf":
			_draw_yarn(center, radius)
		"jam", "preserves":
			_draw_jar(center, radius)
		"soup":
			_draw_bowl(center, radius)
		"tea":
			_draw_cup(center, radius)
		"oil":
			_draw_bottle(center, radius)
		"wind":
			_draw_wind(center, radius)
		"rain":
			_draw_rain(center, radius)
		"cloud":
			_draw_cloud(center, radius)
		"chicken", "cow", "sheep", "goat", "bee":
			_draw_animal_face(center, radius, icon_id)
		"truck":
			_draw_truck(center, radius)
		"basket", "bag", "box":
			_draw_basket(center, radius)
		"crown":
			_draw_crown(center, radius)
		"candle":
			_draw_candle(center, radius)
		"bridge", "gate":
			_draw_bridge(center, radius)
		"stall", "market":
			_draw_stall(center, radius)
		"boat":
			_draw_boat(center, radius)
		"beacon", "lighthouse":
			_draw_beacon(center, radius)
		"wall", "stone":
			_draw_wall(center, radius)
		"station":
			_draw_station(center, radius)
		"gift", "reward":
			_draw_gift(center, radius)
		"info":
			_draw_info(center, radius)
		"heart":
			_draw_heart(center, radius)
		"sparkle":
			_draw_sparkle(center, radius)
		_:
			_draw_dot_grid(center, radius)

func _draw_home(center: Vector2, radius: float) -> void:
	var roof := PackedVector2Array([
		center + Vector2(-radius, -radius * 0.05),
		center + Vector2(0, -radius * 0.86),
		center + Vector2(radius, -radius * 0.05),
		center + Vector2(radius * 0.78, radius * 0.12),
		center + Vector2(0, -radius * 0.48),
		center + Vector2(-radius * 0.78, radius * 0.12)
	])
	if filled:
		draw_colored_polygon(roof, color)
	else:
		draw_polyline(roof, color, line_width, true)
	var body := Rect2(center + Vector2(-radius * 0.68, radius * 0.02), Vector2(radius * 1.36, radius * 0.82))
	if filled:
		draw_rect(body, color)
	else:
		draw_rect(body, color, false, line_width)
	draw_rect(Rect2(center + Vector2(-radius * 0.15, radius * 0.40), Vector2(radius * 0.30, radius * 0.44)), secondary_color)

func _draw_hammer(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(-radius * 0.62, radius * 0.72), center + Vector2(radius * 0.38, -radius * 0.32), color, maxf(line_width, radius * 0.28), true)
	var head_center := center + Vector2(radius * 0.33, -radius * 0.38)
	var angle := -PI * 0.25
	var direction := Vector2(cos(angle), sin(angle))
	var normal := Vector2(-direction.y, direction.x)
	var head := PackedVector2Array([
		head_center - direction * radius * 0.55 - normal * radius * 0.25,
		head_center + direction * radius * 0.55 - normal * radius * 0.25,
		head_center + direction * radius * 0.55 + normal * radius * 0.25,
		head_center - direction * radius * 0.55 + normal * radius * 0.25
	])
	draw_colored_polygon(head, color)

func _draw_clipboard(center: Vector2, radius: float) -> void:
	var paper := Rect2(center + Vector2(-radius * 0.70, -radius * 0.72), Vector2(radius * 1.40, radius * 1.55))
	if filled:
		draw_style_box(_rounded_box(color, radius * 0.18), paper)
	else:
		draw_style_box(_outlined_box(color, radius * 0.18, line_width), paper)
	draw_style_box(_rounded_box(secondary_color, radius * 0.10), Rect2(center + Vector2(-radius * 0.34, -radius * 0.92), Vector2(radius * 0.68, radius * 0.34)))
	for row in 3:
		var y := center.y - radius * 0.28 + float(row) * radius * 0.40
		draw_circle(Vector2(center.x - radius * 0.34, y), radius * 0.09, secondary_color)
		draw_line(Vector2(center.x - radius * 0.13, y), Vector2(center.x + radius * 0.40, y), secondary_color, maxf(1.0, line_width * 0.75), true)

func _draw_friends(center: Vector2, radius: float) -> void:
	draw_circle(center + Vector2(-radius * 0.34, -radius * 0.38), radius * 0.30, color)
	draw_circle(center + Vector2(radius * 0.40, -radius * 0.27), radius * 0.25, secondary_color)
	_draw_half_body(center + Vector2(-radius * 0.34, radius * 0.42), radius * 0.53, color)
	_draw_half_body(center + Vector2(radius * 0.42, radius * 0.46), radius * 0.44, secondary_color)

func _draw_half_body(center: Vector2, radius: float, body_color: Color) -> void:
	var points := PackedVector2Array()
	for index in 17:
		var angle := PI + PI * float(index) / 16.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	points.append(center + Vector2(radius, radius * 0.25))
	points.append(center + Vector2(-radius, radius * 0.25))
	draw_colored_polygon(points, body_color)

func _draw_map(center: Vector2, radius: float) -> void:
	var left := PackedVector2Array([
		center + Vector2(-radius, -radius * 0.70),
		center + Vector2(-radius * 0.32, -radius * 0.92),
		center + Vector2(-radius * 0.32, radius * 0.70),
		center + Vector2(-radius, radius * 0.92)
	])
	var middle := PackedVector2Array([
		center + Vector2(-radius * 0.32, -radius * 0.92),
		center + Vector2(radius * 0.34, -radius * 0.67),
		center + Vector2(radius * 0.34, radius * 0.94),
		center + Vector2(-radius * 0.32, radius * 0.70)
	])
	var right := PackedVector2Array([
		center + Vector2(radius * 0.34, -radius * 0.67),
		center + Vector2(radius, -radius * 0.91),
		center + Vector2(radius, radius * 0.68),
		center + Vector2(radius * 0.34, radius * 0.94)
	])
	draw_colored_polygon(left, color)
	draw_colored_polygon(middle, secondary_color)
	draw_colored_polygon(right, color)

func _draw_shoe(center: Vector2, radius: float) -> void:
	var shoe := PackedVector2Array([
		center + Vector2(-radius * 0.82, -radius * 0.72),
		center + Vector2(-radius * 0.22, -radius * 0.50),
		center + Vector2(radius * 0.02, radius * 0.02),
		center + Vector2(radius * 0.82, radius * 0.25),
		center + Vector2(radius * 0.98, radius * 0.62),
		center + Vector2(radius * 0.72, radius * 0.82),
		center + Vector2(-radius * 0.30, radius * 0.62),
		center + Vector2(-radius * 0.72, radius * 0.18)
	])
	draw_colored_polygon(shoe, color)
	for lace in 3:
		var offset := float(lace) * radius * 0.25
		draw_line(center + Vector2(-radius * 0.34 + offset, -radius * 0.28 + offset * 0.30), center + Vector2(-radius * 0.10 + offset, -radius * 0.34 + offset * 0.30), secondary_color, maxf(1.0, line_width * 0.65), true)

func _draw_coin(center: Vector2, radius: float) -> void:
	draw_circle(center, radius, color)
	draw_arc(center, radius * 0.72, 0, TAU, 30, secondary_color, maxf(1.0, line_width), true)
	var font := get_theme_default_font()
	var font_size := maxi(8, int(radius * 1.10))
	var text_size := font.get_string_size("C", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(font, center + Vector2(-text_size.x * 0.5, text_size.y * 0.34), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, secondary_color)

func _draw_star_icon(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for index in 10:
		var current_radius := radius if index % 2 == 0 else radius * 0.43
		var angle := -PI * 0.5 + float(index) * PI / 5.0
		points.append(center + Vector2(cos(angle), sin(angle)) * current_radius)
	draw_colored_polygon(points, color)

func _draw_gear(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for index in 24:
		var current_radius := radius if index % 3 != 1 else radius * 0.73
		var angle := float(index) * TAU / 24.0
		points.append(center + Vector2(cos(angle), sin(angle)) * current_radius)
	draw_colored_polygon(points, color)
	draw_circle(center, radius * 0.34, secondary_color)

func _draw_close(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(-radius * 0.64, -radius * 0.64), center + Vector2(radius * 0.64, radius * 0.64), color, maxf(line_width, radius * 0.18), true)
	draw_line(center + Vector2(radius * 0.64, -radius * 0.64), center + Vector2(-radius * 0.64, radius * 0.64), color, maxf(line_width, radius * 0.18), true)

func _draw_back(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(radius * 0.70, 0), center + Vector2(-radius * 0.62, 0), color, maxf(line_width, radius * 0.17), true)
	draw_line(center + Vector2(-radius * 0.62, 0), center + Vector2(-radius * 0.08, -radius * 0.58), color, maxf(line_width, radius * 0.17), true)
	draw_line(center + Vector2(-radius * 0.62, 0), center + Vector2(-radius * 0.08, radius * 0.58), color, maxf(line_width, radius * 0.17), true)

func _draw_next(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(-radius * 0.70, 0), center + Vector2(radius * 0.62, 0), color, maxf(line_width, radius * 0.17), true)
	draw_line(center + Vector2(radius * 0.62, 0), center + Vector2(radius * 0.08, -radius * 0.58), color, maxf(line_width, radius * 0.17), true)
	draw_line(center + Vector2(radius * 0.62, 0), center + Vector2(radius * 0.08, radius * 0.58), color, maxf(line_width, radius * 0.17), true)

func _draw_plus(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(-radius * 0.68, 0), center + Vector2(radius * 0.68, 0), color, maxf(line_width, radius * 0.22), true)
	draw_line(center + Vector2(0, -radius * 0.68), center + Vector2(0, radius * 0.68), color, maxf(line_width, radius * 0.22), true)

func _draw_check(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(-radius * 0.76, -radius * 0.02), center + Vector2(-radius * 0.20, radius * 0.54), color, maxf(line_width, radius * 0.21), true)
	draw_line(center + Vector2(-radius * 0.20, radius * 0.54), center + Vector2(radius * 0.82, -radius * 0.58), color, maxf(line_width, radius * 0.21), true)

func _draw_lock(center: Vector2, radius: float) -> void:
	var body := Rect2(center + Vector2(-radius * 0.72, -radius * 0.05), Vector2(radius * 1.44, radius * 0.94))
	draw_style_box(_rounded_box(color, radius * 0.17), body)
	draw_arc(center + Vector2(0, -radius * 0.04), radius * 0.48, PI, TAU, 20, color, maxf(line_width, radius * 0.20), true)
	draw_circle(center + Vector2(0, radius * 0.32), radius * 0.12, secondary_color)

func _draw_unlock(center: Vector2, radius: float) -> void:
	var body := Rect2(center + Vector2(-radius * 0.72, -radius * 0.05), Vector2(radius * 1.44, radius * 0.94))
	draw_style_box(_rounded_box(color, radius * 0.17), body)
	draw_arc(center + Vector2(radius * 0.30, -radius * 0.04), radius * 0.48, PI * 0.88, TAU * 0.92, 20, color, maxf(line_width, radius * 0.20), true)

func _draw_crate(center: Vector2, radius: float) -> void:
	var rect := Rect2(center - Vector2.ONE * radius * 0.76, Vector2.ONE * radius * 1.52)
	draw_rect(rect, color, filled, line_width if not filled else -1.0)
	draw_line(rect.position, rect.end, secondary_color, maxf(1.0, line_width * 0.8), true)
	draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), secondary_color, maxf(1.0, line_width * 0.8), true)
	draw_rect(rect.grow(-radius * 0.18), secondary_color, false, maxf(1.0, line_width * 0.7))

func _draw_stake(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(0, radius * 0.86), center + Vector2(0, -radius * 0.74), color, maxf(line_width, radius * 0.24), true)
	var tip := PackedVector2Array([
		center + Vector2(-radius * 0.18, radius * 0.62),
		center + Vector2(radius * 0.18, radius * 0.62),
		center + Vector2(0, radius)
	])
	draw_colored_polygon(tip, color)
	draw_line(center + Vector2(-radius * 0.58, -radius * 0.34), center + Vector2(radius * 0.58, -radius * 0.34), secondary_color, maxf(line_width, radius * 0.18), true)

func _draw_mallet(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(-radius * 0.60, radius * 0.80), center + Vector2(radius * 0.25, -radius * 0.22), color, maxf(line_width, radius * 0.22), true)
	var head := Rect2(center + Vector2(-radius * 0.04, -radius * 0.72), Vector2(radius * 0.93, radius * 0.53))
	draw_style_box(_rounded_box(color, radius * 0.10), head)

func _draw_saw(center: Vector2, radius: float) -> void:
	var blade_start := center + Vector2(-radius * 0.64, radius * 0.58)
	var blade_end := center + Vector2(radius * 0.72, -radius * 0.48)
	draw_line(blade_start, blade_end, color, maxf(line_width, radius * 0.25), true)
	var direction := (blade_end - blade_start).normalized()
	var normal := Vector2(-direction.y, direction.x)
	for tooth in 7:
		var point := blade_start.lerp(blade_end, float(tooth + 1) / 8.0)
		draw_line(point, point + normal * radius * 0.22, color, maxf(1.0, line_width * 0.55), true)
	draw_circle(blade_start + Vector2(-radius * 0.10, radius * 0.08), radius * 0.28, secondary_color)

func _draw_shovel(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(-radius * 0.44, -radius * 0.68), center + Vector2(radius * 0.38, radius * 0.33), color, maxf(line_width, radius * 0.18), true)
	draw_arc(center + Vector2(-radius * 0.55, -radius * 0.80), radius * 0.30, -PI * 0.2, PI * 0.8, 16, color, maxf(line_width, radius * 0.16), true)
	var blade := PackedVector2Array([
		center + Vector2(radius * 0.20, radius * 0.20),
		center + Vector2(radius * 0.82, radius * 0.46),
		center + Vector2(radius * 0.62, radius * 0.92),
		center + Vector2(radius * 0.22, radius * 0.70)
	])
	draw_colored_polygon(blade, color)

func _draw_ticket(center: Vector2, radius: float) -> void:
	var rect := Rect2(center + Vector2(-radius * 0.88, -radius * 0.58), Vector2(radius * 1.76, radius * 1.16))
	draw_style_box(_rounded_box(color, radius * 0.14), rect)
	for dot in 4:
		var y := center.y - radius * 0.36 + float(dot) * radius * 0.24
		draw_circle(Vector2(center.x, y), radius * 0.06, secondary_color)
	draw_circle(center + Vector2(-radius * 0.92, 0), radius * 0.20, Color.TRANSPARENT)

func _draw_compass(center: Vector2, radius: float) -> void:
	draw_circle(center, radius, color)
	draw_circle(center, radius * 0.73, secondary_color)
	var needle := PackedVector2Array([
		center + Vector2(0, -radius * 0.66),
		center + Vector2(radius * 0.22, radius * 0.20),
		center + Vector2(0, radius * 0.08),
		center + Vector2(-radius * 0.22, radius * 0.20)
	])
	draw_colored_polygon(needle, color)

func _draw_clock(center: Vector2, radius: float) -> void:
	draw_arc(center, radius * 0.83, 0, TAU, 30, color, maxf(line_width, radius * 0.15), true)
	draw_line(center, center + Vector2(0, -radius * 0.50), color, maxf(line_width, radius * 0.14), true)
	draw_line(center, center + Vector2(radius * 0.40, radius * 0.18), color, maxf(line_width, radius * 0.14), true)
	draw_circle(center, radius * 0.10, color)

func _draw_tree(center: Vector2, radius: float) -> void:
	draw_rect(Rect2(center + Vector2(-radius * 0.14, radius * 0.10), Vector2(radius * 0.28, radius * 0.78)), color)
	draw_circle(center + Vector2(-radius * 0.35, -radius * 0.10), radius * 0.48, color)
	draw_circle(center + Vector2(radius * 0.35, -radius * 0.08), radius * 0.50, secondary_color)
	draw_circle(center + Vector2(0, -radius * 0.48), radius * 0.57, color)

func _draw_flower(center: Vector2, radius: float) -> void:
	for petal in 6:
		var angle := float(petal) * TAU / 6.0
		draw_circle(center + Vector2(cos(angle), sin(angle)) * radius * 0.48, radius * 0.34, color)
	draw_circle(center, radius * 0.30, secondary_color)
	draw_line(center + Vector2(0, radius * 0.22), center + Vector2(0, radius), color, maxf(line_width, radius * 0.13), true)

func _draw_sun(center: Vector2, radius: float) -> void:
	draw_circle(center, radius * 0.48, color)
	for ray in 8:
		var direction := Vector2(cos(float(ray) * TAU / 8.0), sin(float(ray) * TAU / 8.0))
		draw_line(center + direction * radius * 0.62, center + direction * radius, color, maxf(line_width, radius * 0.12), true)

func _draw_water(center: Vector2, radius: float) -> void:
	var drop := PackedVector2Array([
		center + Vector2(0, -radius),
		center + Vector2(radius * 0.72, radius * 0.18),
		center + Vector2(radius * 0.54, radius * 0.72),
		center + Vector2(0, radius),
		center + Vector2(-radius * 0.54, radius * 0.72),
		center + Vector2(-radius * 0.72, radius * 0.18)
	])
	draw_colored_polygon(drop, color)
	draw_arc(center + Vector2(-radius * 0.10, radius * 0.26), radius * 0.40, 0.2, 1.6, 12, secondary_color, maxf(1.0, line_width * 0.7), true)

func _draw_bridge(center: Vector2, radius: float) -> void:
	draw_arc(center + Vector2(0, radius * 0.36), radius * 0.82, PI, TAU, 24, color, maxf(line_width, radius * 0.18), true)
	draw_line(center + Vector2(-radius * 0.84, radius * 0.38), center + Vector2(radius * 0.84, radius * 0.38), color, maxf(line_width, radius * 0.18), true)
	for post in [-0.62, 0.0, 0.62]:
		draw_line(center + Vector2(radius * post, radius * 0.26), center + Vector2(radius * post, radius * 0.75), secondary_color, maxf(1.0, line_width * 0.7), true)

func _draw_stall(center: Vector2, radius: float) -> void:
	draw_rect(Rect2(center + Vector2(-radius * 0.70, -radius * 0.06), Vector2(radius * 1.40, radius * 0.80)), color)
	var canopy := PackedVector2Array([
		center + Vector2(-radius, -radius * 0.58),
		center + Vector2(radius, -radius * 0.58),
		center + Vector2(radius * 0.76, 0),
		center + Vector2(-radius * 0.76, 0)
	])
	draw_colored_polygon(canopy, secondary_color)
	for post in [-0.63, 0.63]:
		draw_line(center + Vector2(radius * post, -radius * 0.08), center + Vector2(radius * post, radius * 0.84), color.darkened(0.15), maxf(line_width, radius * 0.14), true)

func _draw_boat(center: Vector2, radius: float) -> void:
	var hull := PackedVector2Array([
		center + Vector2(-radius, radius * 0.18),
		center + Vector2(radius, radius * 0.18),
		center + Vector2(radius * 0.55, radius * 0.76),
		center + Vector2(-radius * 0.58, radius * 0.76)
	])
	draw_colored_polygon(hull, color)
	draw_line(center + Vector2(0, radius * 0.15), center + Vector2(0, -radius * 0.92), color, maxf(line_width, radius * 0.14), true)
	var sail := PackedVector2Array([
		center + Vector2(radius * 0.04, -radius * 0.82),
		center + Vector2(radius * 0.68, -radius * 0.05),
		center + Vector2(radius * 0.04, -radius * 0.05)
	])
	draw_colored_polygon(sail, secondary_color)

func _draw_beacon(center: Vector2, radius: float) -> void:
	var tower := PackedVector2Array([
		center + Vector2(-radius * 0.34, radius * 0.82),
		center + Vector2(-radius * 0.22, -radius * 0.35),
		center + Vector2(radius * 0.22, -radius * 0.35),
		center + Vector2(radius * 0.34, radius * 0.82)
	])
	draw_colored_polygon(tower, color)
	draw_rect(Rect2(center + Vector2(-radius * 0.42, -radius * 0.58), Vector2(radius * 0.84, radius * 0.30)), secondary_color)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-radius * 0.50, -radius * 0.58),
		center + Vector2(0, -radius),
		center + Vector2(radius * 0.50, -radius * 0.58)
	]), color)

func _draw_wall(center: Vector2, radius: float) -> void:
	var brick_width := radius * 0.58
	var brick_height := radius * 0.35
	for row in 4:
		for column in 3:
			var offset_x := (float(column) - 1.0) * brick_width + (brick_width * 0.5 if row % 2 else 0.0)
			var offset_y := (float(row) - 1.5) * brick_height
			var rect := Rect2(center + Vector2(offset_x - brick_width * 0.46, offset_y - brick_height * 0.42), Vector2(brick_width * 0.92, brick_height * 0.84))
			draw_style_box(_rounded_box(color if (row + column) % 2 == 0 else secondary_color, radius * 0.05), rect)

func _draw_station(center: Vector2, radius: float) -> void:
	draw_rect(Rect2(center + Vector2(-radius * 0.72, -radius * 0.10), Vector2(radius * 1.44, radius * 0.82)), color)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-radius, -radius * 0.08),
		center + Vector2(0, -radius * 0.84),
		center + Vector2(radius, -radius * 0.08)
	]), secondary_color)
	draw_circle(center + Vector2(0, -radius * 0.12), radius * 0.22, color)
	draw_line(center + Vector2(0, -radius * 0.12), center + Vector2(0, -radius * 0.27), secondary_color, maxf(1.0, line_width * 0.7), true)

func _draw_gift(center: Vector2, radius: float) -> void:
	draw_rect(Rect2(center + Vector2(-radius * 0.78, -radius * 0.14), Vector2(radius * 1.56, radius * 0.92)), color)
	draw_rect(Rect2(center + Vector2(-radius * 0.94, -radius * 0.36), Vector2(radius * 1.88, radius * 0.34)), secondary_color)
	draw_rect(Rect2(center + Vector2(-radius * 0.13, -radius * 0.36), Vector2(radius * 0.26, radius * 1.14)), secondary_color)
	draw_arc(center + Vector2(-radius * 0.22, -radius * 0.52), radius * 0.32, PI * 0.8, TAU * 0.95, 14, color, maxf(line_width, radius * 0.15), true)
	draw_arc(center + Vector2(radius * 0.22, -radius * 0.52), radius * 0.32, PI * 0.05, PI * 1.2, 14, color, maxf(line_width, radius * 0.15), true)

func _draw_info(center: Vector2, radius: float) -> void:
	draw_arc(center, radius * 0.88, 0, TAU, 30, color, maxf(line_width, radius * 0.14), true)
	draw_circle(center + Vector2(0, -radius * 0.48), radius * 0.11, color)
	draw_line(center + Vector2(0, -radius * 0.16), center + Vector2(0, radius * 0.52), color, maxf(line_width, radius * 0.18), true)

func _draw_heart(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for index in 48:
		var t := TAU * float(index) / 48.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		points.append(center + Vector2(x, y) * radius / 18.0)
	draw_colored_polygon(points, color)

func _draw_sparkle(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array([
		center + Vector2(0, -radius),
		center + Vector2(radius * 0.20, -radius * 0.20),
		center + Vector2(radius, 0),
		center + Vector2(radius * 0.20, radius * 0.20),
		center + Vector2(0, radius),
		center + Vector2(-radius * 0.20, radius * 0.20),
		center + Vector2(-radius, 0),
		center + Vector2(-radius * 0.20, -radius * 0.20)
	])
	draw_colored_polygon(points, color)

func _draw_dot_grid(center: Vector2, radius: float) -> void:
	for x_value in 3:
		for y_value in 3:
			var position := center + Vector2(float(x_value - 1), float(y_value - 1)) * radius * 0.58
			draw_circle(position, radius * 0.13, color)

func _draw_wheat(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(-radius * 0.34, radius), center + Vector2(radius * 0.10, -radius), color, maxf(line_width, radius * 0.12), true)
	draw_line(center + Vector2(radius * 0.05, radius), center + Vector2(radius * 0.40, -radius * 0.78), secondary_color, maxf(line_width, radius * 0.11), true)
	for index in 5:
		var t := float(index) / 5.0
		var stalk := center + Vector2(-radius * 0.25, radius * 0.62).lerp(Vector2(radius * 0.08, -radius * 0.78), t)
		var leaf_size := radius * (0.25 - t * 0.04)
		draw_colored_polygon(PackedVector2Array([stalk, stalk + Vector2(-leaf_size, -leaf_size * 0.45), stalk + Vector2(-leaf_size * 0.10, leaf_size * 0.34)]), color)
		draw_colored_polygon(PackedVector2Array([stalk, stalk + Vector2(leaf_size, -leaf_size * 0.25), stalk + Vector2(leaf_size * 0.08, leaf_size * 0.38)]), secondary_color)

func _draw_corn(center: Vector2, radius: float) -> void:
	var cob := Rect2(center + Vector2(-radius * 0.35, -radius * 0.75), Vector2(radius * 0.70, radius * 1.48))
	draw_style_box(_rounded_box(color, radius * 0.32), cob)
	for row in 5:
		for column in 2:
			var offset := Vector2((float(column) - 0.5) * radius * 0.28, (float(row) - 2.0) * radius * 0.27)
			draw_circle(center + offset, radius * 0.09, secondary_color)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-radius * 0.28, radius * 0.60), center + Vector2(-radius * 0.88, -radius * 0.08), center + Vector2(-radius * 0.15, radius)]), secondary_color)
	draw_colored_polygon(PackedVector2Array([center + Vector2(radius * 0.28, radius * 0.60), center + Vector2(radius * 0.86, -radius * 0.14), center + Vector2(radius * 0.12, radius)]), secondary_color)

func _draw_carrot(center: Vector2, radius: float) -> void:
	var root := PackedVector2Array([center + Vector2(-radius * 0.45, -radius * 0.42), center + Vector2(radius * 0.45, -radius * 0.42), center + Vector2(0, radius)])
	draw_colored_polygon(root, color)
	for angle in [-0.55, 0.0, 0.55]:
		var direction := Vector2(sin(angle), -cos(angle))
		draw_line(center + Vector2(0, -radius * 0.42), center + Vector2(0, -radius * 0.42) + direction * radius * 0.66, secondary_color, maxf(line_width, radius * 0.19), true)

func _draw_fruit(center: Vector2, radius: float, fruit: String) -> void:
	if fruit == "strawberry":
		var berry := PackedVector2Array([center + Vector2(-radius * 0.74, -radius * 0.48), center + Vector2(radius * 0.74, -radius * 0.48), center + Vector2(0, radius)])
		draw_colored_polygon(berry, color)
	else:
		draw_circle(center + Vector2(-radius * 0.26, radius * 0.04), radius * 0.66, color)
		draw_circle(center + Vector2(radius * 0.30, radius * 0.04), radius * 0.68, color)
	draw_line(center + Vector2(0, -radius * 0.44), center + Vector2(radius * 0.12, -radius), secondary_color, maxf(line_width, radius * 0.16), true)
	draw_colored_polygon(PackedVector2Array([center + Vector2(radius * 0.05, -radius * 0.72), center + Vector2(radius * 0.72, -radius * 0.80), center + Vector2(radius * 0.30, -radius * 0.43)]), secondary_color)
	if fruit == "blueberry":
		for angle_index in 5:
			var direction := Vector2(cos(float(angle_index) * TAU / 5.0), sin(float(angle_index) * TAU / 5.0))
			draw_circle(center + direction * radius * 0.28, radius * 0.27, color if angle_index % 2 == 0 else secondary_color)

func _draw_pumpkin(center: Vector2, radius: float) -> void:
	draw_circle(center + Vector2(-radius * 0.38, radius * 0.12), radius * 0.62, color)
	draw_circle(center + Vector2(radius * 0.38, radius * 0.12), radius * 0.62, color)
	draw_circle(center + Vector2(0, radius * 0.10), radius * 0.72, secondary_color)
	draw_line(center + Vector2(0, -radius * 0.48), center + Vector2(radius * 0.12, -radius), color, maxf(line_width, radius * 0.17), true)

func _draw_cotton(center: Vector2, radius: float) -> void:
	draw_line(center + Vector2(0, radius), center + Vector2(0, -radius * 0.20), secondary_color, maxf(line_width, radius * 0.14), true)
	draw_circle(center + Vector2(-radius * 0.40, -radius * 0.22), radius * 0.48, color)
	draw_circle(center + Vector2(radius * 0.40, -radius * 0.20), radius * 0.48, color)
	draw_circle(center + Vector2(0, -radius * 0.58), radius * 0.53, color)

func _draw_egg(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for index in 32:
		var angle := float(index) * TAU / 32.0
		var width := radius * (0.72 if sin(angle) > 0.0 else 0.54)
		points.append(center + Vector2(cos(angle) * width, sin(angle) * radius))
	draw_colored_polygon(points, color)
	draw_circle(center + Vector2(-radius * 0.18, -radius * 0.22), radius * 0.16, secondary_color)

func _draw_milk(center: Vector2, radius: float) -> void:
	var carton := PackedVector2Array([center + Vector2(-radius * 0.58, -radius * 0.44), center + Vector2(-radius * 0.20, -radius), center + Vector2(radius * 0.45, -radius * 0.62), center + Vector2(radius * 0.58, radius), center + Vector2(-radius * 0.58, radius)])
	draw_colored_polygon(carton, color)
	draw_rect(Rect2(center + Vector2(-radius * 0.58, radius * 0.12), Vector2(radius * 1.16, radius * 0.25)), secondary_color)

func _draw_feed(center: Vector2, radius: float) -> void:
	var sack := Rect2(center + Vector2(-radius * 0.68, -radius * 0.54), Vector2(radius * 1.36, radius * 1.46))
	draw_style_box(_rounded_box(color, radius * 0.25), sack)
	draw_line(center + Vector2(-radius * 0.58, -radius * 0.46), center + Vector2(radius * 0.58, -radius * 0.46), secondary_color, maxf(line_width, radius * 0.13), true)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius * 0.12), center + Vector2(radius * 0.24, radius * 0.28), center + Vector2(0, radius * 0.16), center + Vector2(-radius * 0.24, radius * 0.28)]), secondary_color)

func _draw_baked_good(center: Vector2, radius: float, good: String) -> void:
	if good == "cake" or good == "muffin":
		draw_style_box(_rounded_box(color, radius * 0.16), Rect2(center + Vector2(-radius * 0.72, -radius * 0.25), Vector2(radius * 1.44, radius * 1.10)))
		draw_circle(center + Vector2(0, -radius * 0.28), radius * 0.67, secondary_color)
	else:
		draw_style_box(_rounded_box(color, radius * 0.62), Rect2(center + Vector2(-radius * 0.88, -radius * 0.62), Vector2(radius * 1.76, radius * 1.36)))
		for slash in [-0.40, 0.0, 0.40]:
			draw_line(center + Vector2(radius * slash - radius * 0.20, -radius * 0.28), center + Vector2(radius * slash + radius * 0.20, radius * 0.10), secondary_color, maxf(line_width, radius * 0.10), true)

func _draw_cheese(center: Vector2, radius: float) -> void:
	var wedge := PackedVector2Array([center + Vector2(-radius * 0.92, radius * 0.68), center + Vector2(-radius * 0.68, -radius * 0.50), center + Vector2(radius * 0.88, -radius * 0.05), center + Vector2(radius * 0.88, radius * 0.68)])
	draw_colored_polygon(wedge, color)
	for offset in [Vector2(-0.34, 0.16), Vector2(0.18, 0.28), Vector2(0.38, -0.12)]:
		draw_circle(center + offset * radius, radius * 0.13, secondary_color)

func _draw_honey(center: Vector2, radius: float) -> void:
	var jar := Rect2(center + Vector2(-radius * 0.62, -radius * 0.48), Vector2(radius * 1.24, radius * 1.36))
	draw_style_box(_rounded_box(color, radius * 0.20), jar)
	draw_rect(Rect2(center + Vector2(-radius * 0.72, -radius * 0.72), Vector2(radius * 1.44, radius * 0.28)), secondary_color)
	for column in 3:
		draw_circle(center + Vector2((float(column) - 1.0) * radius * 0.28, radius * 0.18), radius * 0.17, secondary_color)

func _draw_yarn(center: Vector2, radius: float) -> void:
	draw_circle(center, radius * 0.82, color)
	for angle in [-0.65, -0.20, 0.25, 0.70]:
		draw_arc(center, radius * 0.66, angle, angle + PI * 0.95, 12, secondary_color, maxf(line_width, radius * 0.09), true)
	draw_line(center + Vector2(radius * 0.48, radius * 0.55), center + Vector2(radius, radius * 0.86), color, maxf(line_width, radius * 0.13), true)

func _draw_jar(center: Vector2, radius: float) -> void:
	var body := Rect2(center + Vector2(-radius * 0.66, -radius * 0.48), Vector2(radius * 1.32, radius * 1.38))
	draw_style_box(_rounded_box(color, radius * 0.18), body)
	draw_rect(Rect2(center + Vector2(-radius * 0.76, -radius * 0.72), Vector2(radius * 1.52, radius * 0.30)), secondary_color)
	draw_circle(center + Vector2(0, radius * 0.20), radius * 0.25, secondary_color)

func _draw_bowl(center: Vector2, radius: float) -> void:
	draw_colored_polygon(PackedVector2Array([center + Vector2(-radius, -radius * 0.12), center + Vector2(radius, -radius * 0.12), center + Vector2(radius * 0.52, radius * 0.72), center + Vector2(-radius * 0.52, radius * 0.72)]), color)
	draw_line(center + Vector2(-radius, -radius * 0.12), center + Vector2(radius, -radius * 0.12), secondary_color, maxf(line_width, radius * 0.14), true)
	for steam in [-0.35, 0.15, 0.55]:
		draw_arc(center + Vector2(radius * steam, -radius * 0.62), radius * 0.28, PI * 0.5, PI * 1.5, 8, secondary_color, maxf(1.0, line_width * 0.7), true)

func _draw_cup(center: Vector2, radius: float) -> void:
	var cup := Rect2(center + Vector2(-radius * 0.70, -radius * 0.34), Vector2(radius * 1.22, radius * 1.08))
	draw_style_box(_rounded_box(color, radius * 0.16), cup)
	draw_arc(center + Vector2(radius * 0.56, radius * 0.08), radius * 0.42, -PI * 0.5, PI * 0.5, 12, color, maxf(line_width, radius * 0.16), true)
	for steam in [-0.25, 0.20]:
		draw_line(center + Vector2(radius * steam, -radius * 0.46), center + Vector2(radius * steam + radius * 0.10, -radius), secondary_color, maxf(1.0, line_width * 0.7), true)

func _draw_bottle(center: Vector2, radius: float) -> void:
	draw_style_box(_rounded_box(color, radius * 0.22), Rect2(center + Vector2(-radius * 0.58, -radius * 0.34), Vector2(radius * 1.16, radius * 1.30)))
	draw_rect(Rect2(center + Vector2(-radius * 0.28, -radius * 0.88), Vector2(radius * 0.56, radius * 0.58)), color)
	draw_rect(Rect2(center + Vector2(-radius * 0.35, radius * 0.18), Vector2(radius * 0.70, radius * 0.28)), secondary_color)

func _draw_wind(center: Vector2, radius: float) -> void:
	for row in 3:
		var y := center.y + (float(row) - 1.0) * radius * 0.55
		var start_x := center.x - radius * (0.92 if row != 1 else 0.65)
		var end_x := center.x + radius * (0.52 if row != 1 else 0.94)
		draw_line(Vector2(start_x, y), Vector2(end_x, y), color if row != 1 else secondary_color, maxf(line_width, radius * 0.13), true)
		draw_arc(Vector2(end_x, y - radius * 0.18), radius * 0.18, -PI * 0.5, PI * 0.7, 8, color, maxf(line_width, radius * 0.10), true)

func _draw_cloud(center: Vector2, radius: float) -> void:
	draw_circle(center + Vector2(-radius * 0.42, radius * 0.12), radius * 0.52, color)
	draw_circle(center + Vector2(radius * 0.35, radius * 0.08), radius * 0.60, color)
	draw_circle(center + Vector2(0, -radius * 0.35), radius * 0.62, secondary_color)
	draw_rect(Rect2(center + Vector2(-radius * 0.78, radius * 0.08), Vector2(radius * 1.56, radius * 0.48)), color)

func _draw_rain(center: Vector2, radius: float) -> void:
	_draw_cloud(center + Vector2(0, -radius * 0.24), radius * 0.72)
	for x_value in [-0.50, 0.0, 0.50]:
		draw_line(center + Vector2(radius * x_value + radius * 0.12, radius * 0.36), center + Vector2(radius * x_value - radius * 0.12, radius), secondary_color, maxf(line_width, radius * 0.12), true)

func _draw_animal_face(center: Vector2, radius: float, animal: String) -> void:
	draw_circle(center + Vector2(0, radius * 0.10), radius * 0.72, color)
	if animal == "bee":
		_draw_bee(center, radius)
		return
	var ear_left := PackedVector2Array([center + Vector2(-radius * 0.44, -radius * 0.40), center + Vector2(-radius, -radius * 0.78), center + Vector2(-radius * 0.74, radius * 0.02)])
	var ear_right := PackedVector2Array([center + Vector2(radius * 0.44, -radius * 0.40), center + Vector2(radius, -radius * 0.78), center + Vector2(radius * 0.74, radius * 0.02)])
	draw_colored_polygon(ear_left, secondary_color)
	draw_colored_polygon(ear_right, secondary_color)
	draw_circle(center + Vector2(-radius * 0.27, 0), radius * 0.10, secondary_color)
	draw_circle(center + Vector2(radius * 0.27, 0), radius * 0.10, secondary_color)
	draw_style_box(_rounded_box(secondary_color, radius * 0.14), Rect2(center + Vector2(-radius * 0.33, radius * 0.28), Vector2(radius * 0.66, radius * 0.34)))

func _draw_bee(center: Vector2, radius: float) -> void:
	var body := PackedVector2Array()
	for index in 24:
		var angle := float(index) * TAU / 24.0
		body.append(center + Vector2(cos(angle) * radius * 0.75, sin(angle) * radius * 0.48))
	draw_colored_polygon(body, color)
	for stripe in [-0.28, 0.16]:
		draw_line(center + Vector2(radius * stripe, -radius * 0.40), center + Vector2(radius * stripe, radius * 0.40), secondary_color, maxf(line_width, radius * 0.16), true)
	draw_circle(center + Vector2(-radius * 0.48, -radius * 0.50), radius * 0.34, Color(secondary_color, 0.60))
	draw_circle(center + Vector2(radius * 0.48, -radius * 0.50), radius * 0.34, Color(secondary_color, 0.60))

func _draw_truck(center: Vector2, radius: float) -> void:
	draw_rect(Rect2(center + Vector2(-radius, -radius * 0.46), Vector2(radius * 1.18, radius * 1.02)), color)
	draw_colored_polygon(PackedVector2Array([center + Vector2(radius * 0.18, -radius * 0.18), center + Vector2(radius * 0.62, -radius * 0.18), center + Vector2(radius, radius * 0.24), center + Vector2(radius, radius * 0.56), center + Vector2(radius * 0.18, radius * 0.56)]), secondary_color)
	draw_circle(center + Vector2(-radius * 0.55, radius * 0.62), radius * 0.25, secondary_color)
	draw_circle(center + Vector2(radius * 0.62, radius * 0.62), radius * 0.25, color)

func _draw_basket(center: Vector2, radius: float) -> void:
	var basket := PackedVector2Array([center + Vector2(-radius * 0.92, -radius * 0.16), center + Vector2(radius * 0.92, -radius * 0.16), center + Vector2(radius * 0.66, radius * 0.82), center + Vector2(-radius * 0.66, radius * 0.82)])
	draw_colored_polygon(basket, color)
	draw_arc(center + Vector2(0, -radius * 0.10), radius * 0.60, PI, TAU, 18, secondary_color, maxf(line_width, radius * 0.15), true)
	for x_value in [-0.42, 0.0, 0.42]:
		draw_line(center + Vector2(radius * x_value, 0), center + Vector2(radius * x_value * 0.72, radius * 0.70), secondary_color, maxf(1.0, line_width * 0.65), true)

func _draw_crown(center: Vector2, radius: float) -> void:
	var crown := PackedVector2Array([center + Vector2(-radius, -radius * 0.58), center + Vector2(-radius * 0.48, -radius * 0.05), center + Vector2(0, -radius * 0.76), center + Vector2(radius * 0.48, -radius * 0.05), center + Vector2(radius, -radius * 0.58), center + Vector2(radius * 0.72, radius * 0.68), center + Vector2(-radius * 0.72, radius * 0.68)])
	draw_colored_polygon(crown, color)
	draw_rect(Rect2(center + Vector2(-radius * 0.76, radius * 0.40), Vector2(radius * 1.52, radius * 0.30)), secondary_color)

func _draw_candle(center: Vector2, radius: float) -> void:
	draw_style_box(_rounded_box(color, radius * 0.14), Rect2(center + Vector2(-radius * 0.36, -radius * 0.18), Vector2(radius * 0.72, radius * 1.05)))
	var flame := PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius * 0.34, -radius * 0.52), center + Vector2(0, -radius * 0.16), center + Vector2(-radius * 0.34, -radius * 0.52)])
	draw_colored_polygon(flame, secondary_color)

func _rounded_box(box_color: Color, radius: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = box_color
	var corner := maxi(0, int(radius))
	box.corner_radius_top_left = corner
	box.corner_radius_top_right = corner
	box.corner_radius_bottom_left = corner
	box.corner_radius_bottom_right = corner
	return box

func _outlined_box(box_color: Color, radius: float, width: float) -> StyleBoxFlat:
	var box := _rounded_box(Color.TRANSPARENT, radius)
	var border := maxi(1, int(width))
	box.border_width_left = border
	box.border_width_top = border
	box.border_width_right = border
	box.border_width_bottom = border
	box.border_color = box_color
	return box
