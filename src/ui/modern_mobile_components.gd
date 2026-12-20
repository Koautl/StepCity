class_name StepCityMobileUI
extends RefCounted

## Factory for the tactile, rounded mobile interface used throughout StepCity.
## Components are assembled from native Godot Controls and procedural glyphs so
## they scale cleanly, support accessibility themes, and remain easy to test.

const INK := Color("#24313A")
const INK_SOFT := Color("#55656D")
const CREAM := Color("#FFF9EA")
const PAPER := Color("#FFFDF5")
const CORAL := Color("#FF7255")
const CORAL_DARK := Color("#C64A36")
const GOLD := Color("#F6BC45")
const GOLD_DARK := Color("#A86C13")
const GREEN := Color("#66B95C")
const GREEN_DARK := Color("#347B42")
const SKY := Color("#5EBCE1")
const SKY_DARK := Color("#287BA1")
const VIOLET := Color("#9277D9")
const VIOLET_DARK := Color("#584396")
const MINT := Color("#67C7A4")
const DANGER := Color("#DF5A55")
const SHADOW := Color(0.08, 0.16, 0.18, 0.22)
const WHITE_GLASS := Color(1, 1, 1, 0.90)

static func panel(
	background: Color = PAPER,
	radius: int = 20,
	border: Color = Color.TRANSPARENT,
	border_width: int = 0,
	shadow_size: int = 7,
	shadow_offset: Vector2 = Vector2(0, 4)
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.content_margin_left = 0
	box.content_margin_top = 0
	box.content_margin_right = 0
	box.content_margin_bottom = 0
	if border_width > 0:
		box.border_width_left = border_width
		box.border_width_top = border_width
		box.border_width_right = border_width
		box.border_width_bottom = border_width
		box.border_color = border
	if shadow_size > 0:
		box.shadow_color = SHADOW
		box.shadow_size = shadow_size
		box.shadow_offset = shadow_offset
	return box

static func pressable_panel(background: Color, radius: int = 18, border: Color = Color.TRANSPARENT) -> Dictionary:
	return {
		"normal": panel(background, radius, border, 1 if border.a > 0.0 else 0, 5, Vector2(0, 3)),
		"hover": panel(background.lightened(0.035), radius, border.lightened(0.06), 1 if border.a > 0.0 else 0, 7, Vector2(0, 4)),
		"pressed": panel(background.darkened(0.055), radius, border.darkened(0.05), 1 if border.a > 0.0 else 0, 2, Vector2(0, 1)),
		"disabled": panel(background.lerp(Color("#AAB3B5"), 0.48), radius, Color.TRANSPARENT, 0, 1, Vector2(0, 1))
	}

static func apply_button_styles(button: Button, background: Color, radius: int = 18, border: Color = Color.TRANSPARENT) -> void:
	var styles := pressable_panel(background, radius, border)
	button.add_theme_stylebox_override("normal", styles["normal"])
	button.add_theme_stylebox_override("hover", styles["hover"])
	button.add_theme_stylebox_override("pressed", styles["pressed"])
	button.add_theme_stylebox_override("focus", styles["hover"])
	button.add_theme_stylebox_override("disabled", styles["disabled"])
	button.add_theme_color_override("font_color", Color.WHITE if background.get_luminance() < 0.62 else INK)
	button.add_theme_color_override("font_hover_color", Color.WHITE if background.get_luminance() < 0.62 else INK)
	button.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 0.92) if background.get_luminance() < 0.62 else INK.darkened(0.05))
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.66) if background.get_luminance() < 0.62 else Color(INK, 0.55))
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_constant_override("outline_size", 0)

static func apply_secondary_button(button: Button, accent: Color = SKY) -> void:
	var normal := panel(PAPER, 16, Color(accent, 0.36), 1, 4, Vector2(0, 2))
	var hover := panel(PAPER.lerp(accent, 0.06), 16, Color(accent, 0.55), 1, 6, Vector2(0, 3))
	var pressed := panel(PAPER.lerp(accent, 0.13), 16, Color(accent, 0.65), 1, 2, Vector2(0, 1))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("disabled", panel(Color("#EDF0EC"), 16, Color("#D9DEDA"), 1, 0))
	button.add_theme_color_override("font_color", accent.darkened(0.34))
	button.add_theme_color_override("font_hover_color", accent.darkened(0.40))
	button.add_theme_color_override("font_pressed_color", accent.darkened(0.48))
	button.add_theme_color_override("font_disabled_color", Color("#9FA8A5"))
	button.add_theme_font_size_override("font_size", 14)

static func icon_badge(icon_id: String, accent: Color, diameter: float = 42.0, icon_color: Color = Color.WHITE) -> Control:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(diameter, diameter)
	badge.add_theme_stylebox_override("panel", panel(accent, int(diameter * 0.34), accent.lightened(0.22), 1, 3, Vector2(0, 2)))
	var margin := margin_container(int(diameter * 0.23), int(diameter * 0.23), int(diameter * 0.23), int(diameter * 0.23))
	badge.add_child(margin)
	var glyph := StepCityGameGlyph.new()
	glyph.icon_id = icon_id
	glyph.color = icon_color
	glyph.secondary_color = Color(icon_color, 0.64)
	margin.add_child(glyph)
	return badge

static func icon_button(
	caption: String,
	icon_id: String,
	accent: Color,
	callback: Callable = Callable(),
	minimum_size: Vector2 = Vector2(96, 54)
) -> Button:
	var button := Button.new()
	button.text = "   %s" % caption
	button.custom_minimum_size = minimum_size
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 15)
	apply_button_styles(button, accent, 18, accent.lightened(0.12))
	var glyph := StepCityGameGlyph.new()
	glyph.icon_id = icon_id
	glyph.color = Color.WHITE if accent.get_luminance() < 0.62 else INK
	glyph.secondary_color = Color(glyph.color, 0.58)
	glyph.custom_minimum_size = Vector2(24, 24)
	glyph.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	glyph.position = Vector2(14, -12)
	glyph.size = Vector2(24, 24)
	button.add_child(glyph)
	if callback.is_valid():
		button.pressed.connect(callback)
	return button

static func round_icon_button(
	icon_id: String,
	accent: Color,
	callback: Callable = Callable(),
	diameter: float = 48.0,
	tooltip: String = ""
) -> Button:
	var button := Button.new()
	button.text = ""
	button.custom_minimum_size = Vector2(diameter, diameter)
	button.tooltip_text = tooltip
	apply_button_styles(button, accent, int(diameter * 0.42), accent.lightened(0.15))
	var glyph := StepCityGameGlyph.new()
	glyph.icon_id = icon_id
	glyph.color = Color.WHITE if accent.get_luminance() < 0.64 else INK
	glyph.secondary_color = Color(glyph.color, 0.62)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(diameter * 0.25))
	button.add_child(glyph)
	if callback.is_valid():
		button.pressed.connect(callback)
	return button

static func resource_chip(resource_id: String, amount: int, compact: bool = false) -> Dictionary:
	var resource := StepCityPlotCatalog.get_resource(resource_id)
	if resource.is_empty():
		resource = {
			"name": resource_id.capitalize(),
			"short_name": resource_id.capitalize(),
			"icon": resource_id,
			"color": "#91A7AF",
			"dark_color": "#52646B"
		}
	var accent := Color(String(resource.get("color", "#91A7AF")))
	var dark := Color(String(resource.get("dark_color", "#52646B")))
	var root := PanelContainer.new()
	root.add_theme_stylebox_override("panel", panel(WHITE_GLASS, 18, Color(accent, 0.52), 1, 4, Vector2(0, 2)))
	root.custom_minimum_size = Vector2(84 if compact else 104, 34 if compact else 40)
	var margin := margin_container(6, 4, 10, 4)
	root.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	margin.add_child(row)
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(26 if compact else 30, 26 if compact else 30)
	badge.add_theme_stylebox_override("panel", panel(accent, 14, accent.lightened(0.18), 1, 0))
	var glyph := StepCityGameGlyph.new()
	glyph.icon_id = String(resource.get("icon", resource_id))
	glyph.color = Color.WHITE
	glyph.secondary_color = Color(1, 1, 1, 0.62)
	glyph.custom_minimum_size = Vector2(16, 16)
	var glyph_margin := margin_container(6, 6, 6, 6)
	glyph_margin.add_child(glyph)
	badge.add_child(glyph_margin)
	row.add_child(badge)
	var label := Label.new()
	label.text = compact_number(amount)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14 if compact else 16)
	label.add_theme_color_override("font_color", dark)
	label.add_theme_color_override("font_shadow_color", Color.WHITE)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 1)
	row.add_child(label)
	return {"root": root, "label": label, "badge": badge, "glyph": glyph}

static func stat_chip(label_text: String, value_text: String, icon_id: String, accent: Color) -> Control:
	var root := PanelContainer.new()
	root.add_theme_stylebox_override("panel", panel(Color(1, 1, 1, 0.88), 17, Color(accent, 0.36), 1, 3, Vector2(0, 2)))
	var margin := margin_container(8, 6, 10, 6)
	root.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	margin.add_child(row)
	row.add_child(icon_badge(icon_id, accent, 30))
	var labels := VBoxContainer.new()
	labels.add_theme_constant_override("separation", -2)
	var value := Label.new()
	value.text = value_text
	value.add_theme_font_size_override("font_size", 15)
	value.add_theme_color_override("font_color", INK)
	labels.add_child(value)
	var caption := Label.new()
	caption.text = label_text.to_upper()
	caption.add_theme_font_size_override("font_size", 9)
	caption.add_theme_color_override("font_color", INK_SOFT)
	labels.add_child(caption)
	row.add_child(labels)
	return root

static func section_header(title_text: String, subtitle_text: String = "", icon_id: String = "", accent: Color = GREEN) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if not icon_id.is_empty():
		row.add_child(icon_badge(icon_id, accent, 42))
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 0)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", INK)
	labels.add_child(title)
	if not subtitle_text.is_empty():
		var subtitle := Label.new()
		subtitle.text = subtitle_text
		subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		subtitle.add_theme_font_size_override("font_size", 12)
		subtitle.add_theme_color_override("font_color", INK_SOFT)
		labels.add_child(subtitle)
	row.add_child(labels)
	return row

static func progress_bar(value: float, accent: Color, height: float = 12.0, background: Color = Color("#DDE6DF")) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 1
	bar.value = clampf(value, 0.0, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.add_theme_stylebox_override("background", panel(background, int(height * 0.5), Color(0, 0, 0, 0.05), 1, 0))
	bar.add_theme_stylebox_override("fill", panel(accent, int(height * 0.5), accent.lightened(0.12), 1, 0))
	return bar

static func divider(color: Color = Color(0.18, 0.26, 0.25, 0.10), height: float = 1.0) -> Control:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size.y = height
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line

static func pill(text: String, accent: Color, icon_id: String = "", filled_pill: bool = true) -> Control:
	var root := PanelContainer.new()
	var background := accent if filled_pill else Color(accent, 0.12)
	var border := accent.lightened(0.14) if filled_pill else Color(accent, 0.44)
	root.add_theme_stylebox_override("panel", panel(background, 14, border, 1, 0))
	var margin := margin_container(9, 4, 9, 4)
	root.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	margin.add_child(row)
	if not icon_id.is_empty():
		var glyph := StepCityGameGlyph.new()
		glyph.icon_id = icon_id
		glyph.color = Color.WHITE if filled_pill else accent.darkened(0.25)
		glyph.secondary_color = Color(glyph.color, 0.62)
		glyph.custom_minimum_size = Vector2(15, 15)
		row.add_child(glyph)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color.WHITE if filled_pill else accent.darkened(0.28))
	row.add_child(label)
	return root

static func floating_action(
	caption: String,
	icon_id: String,
	accent: Color,
	callback: Callable,
	notification_count: int = 0
) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(104, 74)
	var button := Button.new()
	button.text = ""
	button.set_anchors_preset(Control.PRESET_CENTER_TOP)
	button.position = Vector2(-26, 0)
	button.size = Vector2(52, 52)
	apply_button_styles(button, accent, 24, accent.lightened(0.16))
	if callback.is_valid():
		button.pressed.connect(callback)
	root.add_child(button)
	var glyph := StepCityGameGlyph.new()
	glyph.icon_id = icon_id
	glyph.color = Color.WHITE
	glyph.secondary_color = Color(1, 1, 1, 0.58)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 13)
	button.add_child(glyph)
	if notification_count > 0:
		var badge := Label.new()
		badge.text = str(mini(notification_count, 99))
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", 10)
		badge.add_theme_color_override("font_color", Color.WHITE)
		badge.add_theme_stylebox_override("normal", panel(CORAL, 10, Color.WHITE, 2, 2, Vector2(0, 1)))
		badge.custom_minimum_size = Vector2(22, 22)
		badge.position = Vector2(58, -3)
		root.add_child(badge)
	var label := Label.new()
	label.text = caption.to_upper()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", INK)
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -19
	root.add_child(label)
	return root

static func nav_item(
	caption: String,
	icon_id: String,
	selected: bool,
	callback: Callable,
	accent: Color = CORAL
) -> Button:
	var button := Button.new()
	button.text = "\n%s" % caption.to_upper()
	button.custom_minimum_size = Vector2(80, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_color_override("font_color", accent.darkened(0.28) if selected else INK_SOFT)
	button.add_theme_color_override("font_hover_color", accent.darkened(0.34))
	button.add_theme_color_override("font_pressed_color", accent.darkened(0.40))
	button.add_theme_stylebox_override("normal", panel(Color(accent, 0.12) if selected else Color.TRANSPARENT, 17, Color(accent, 0.24) if selected else Color.TRANSPARENT, 1 if selected else 0, 0))
	button.add_theme_stylebox_override("hover", panel(Color(accent, 0.10), 17, Color(accent, 0.22), 1, 0))
	button.add_theme_stylebox_override("pressed", panel(Color(accent, 0.18), 17, Color(accent, 0.32), 1, 0))
	button.add_theme_stylebox_override("focus", panel(Color(accent, 0.12), 17, Color(accent, 0.26), 1, 0))
	var glyph := StepCityGameGlyph.new()
	glyph.icon_id = icon_id
	glyph.color = accent if selected else INK_SOFT
	glyph.secondary_color = Color(glyph.color, 0.58)
	glyph.position = Vector2(0, 5)
	glyph.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glyph.custom_minimum_size = Vector2(22, 22)
	glyph.offset_left = 27
	glyph.offset_right = -27
	glyph.offset_bottom = 27
	button.add_child(glyph)
	if callback.is_valid():
		button.pressed.connect(callback)
	return button

static func bottom_navigation(current: String, callbacks: Dictionary) -> Control:
	var root := PanelContainer.new()
	root.custom_minimum_size.y = 72
	root.add_theme_stylebox_override("panel", panel(Color("#FFFDF6"), 24, Color("#E6DCC5"), 1, 9, Vector2(0, -2)))
	var margin := margin_container(7, 7, 7, 7)
	root.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	margin.add_child(row)
	var definitions := [
		{"id": "city", "caption": "City", "icon": "home", "accent": GREEN},
		{"id": "farm", "caption": "Farm", "icon": "wheat", "accent": MINT},
		{"id": "build", "caption": "Build", "icon": "hammer", "accent": GOLD},
		{"id": "quests", "caption": "Goals", "icon": "goals", "accent": VIOLET},
		{"id": "friends", "caption": "Friends", "icon": "friends", "accent": SKY}
	]
	for definition: Dictionary in definitions:
		var id := String(definition["id"])
		var callback: Callable = callbacks.get(id, Callable())
		row.add_child(nav_item(
			String(definition["caption"]),
			String(definition["icon"]),
			id == current,
			callback,
			Color(definition["accent"])
		))
	return root

static func hero_card(texture: Texture2D, title_text: String, subtitle_text: String, height: float = 210.0) -> Control:
	var root := PanelContainer.new()
	root.custom_minimum_size.y = height
	root.clip_contents = true
	root.add_theme_stylebox_override("panel", panel(Color("#D9F0E2"), 22, Color.WHITE, 2, 7, Vector2(0, 4)))
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(layer)
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(art)
	var shade := TextureRect.new()
	shade.texture = StepCityDesign.create_vertical_gradient(Color(0, 0, 0, 0.02), Color(0.04, 0.12, 0.12, 0.72), 256)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	var labels_margin := margin_container(18, 16, 18, 15)
	labels_margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	labels_margin.offset_top = -84
	layer.add_child(labels_margin)
	var labels := VBoxContainer.new()
	labels.alignment = BoxContainer.ALIGNMENT_END
	labels.add_theme_constant_override("separation", 0)
	labels_margin.add_child(labels)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.32))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 2)
	labels.add_child(title)
	var subtitle := Label.new()
	subtitle.text = subtitle_text
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(1, 1, 1, 0.88))
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	labels.add_child(subtitle)
	return root

static func empty_state(title_text: String, message: String, icon_id: String, accent: Color) -> Control:
	var root := VBoxContainer.new()
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 9)
	var center := CenterContainer.new()
	center.add_child(icon_badge(icon_id, Color(accent, 0.92), 64))
	root.add_child(center)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", INK)
	root.add_child(title)
	var body := Label.new()
	body.text = message
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", INK_SOFT)
	root.add_child(body)
	return root

static func cost_row(cost: Dictionary, inventory: Dictionary = {}) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	for resource_id: String in cost:
		var required := int(cost[resource_id])
		var current := int(inventory.get(resource_id, required))
		var resource := StepCityPlotCatalog.get_resource(resource_id)
		var accent := Color(String(resource.get("color", "#91A7AF")))
		var enough := current >= required
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", panel(Color(accent, 0.13) if enough else Color(DANGER, 0.12), 12, Color(accent, 0.30) if enough else Color(DANGER, 0.45), 1, 0))
		var margin := margin_container(6, 3, 7, 3)
		chip.add_child(margin)
		var contents := HBoxContainer.new()
		contents.add_theme_constant_override("separation", 3)
		margin.add_child(contents)
		var glyph := StepCityGameGlyph.new()
		glyph.icon_id = String(resource.get("icon", resource_id))
		glyph.color = accent.darkened(0.18) if enough else DANGER
		glyph.secondary_color = Color(glyph.color, 0.55)
		glyph.custom_minimum_size = Vector2(14, 14)
		contents.add_child(glyph)
		var label := Label.new()
		label.text = str(required)
		label.add_theme_font_size_override("font_size", 11)
		label.add_theme_color_override("font_color", accent.darkened(0.35) if enough else DANGER.darkened(0.20))
		contents.add_child(label)
		row.add_child(chip)
	return row

static func modal_shade() -> ColorRect:
	var shade := ColorRect.new()
	shade.color = Color(0.035, 0.085, 0.095, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	return shade

static func bottom_sheet(top_anchor: float = 0.20, background: Color = CREAM) -> PanelContainer:
	var sheet := PanelContainer.new()
	sheet.anchor_left = 0
	sheet.anchor_right = 1
	sheet.anchor_top = top_anchor
	sheet.anchor_bottom = 1
	sheet.offset_left = 5
	sheet.offset_right = -5
	sheet.offset_top = 0
	sheet.offset_bottom = -5
	sheet.add_theme_stylebox_override("panel", panel(background, 28, Color.WHITE, 2, 12, Vector2(0, -3)))
	return sheet

static func sheet_handle() -> Control:
	var center := CenterContainer.new()
	center.custom_minimum_size.y = 16
	var handle := ColorRect.new()
	handle.color = Color(INK_SOFT, 0.24)
	handle.custom_minimum_size = Vector2(48, 5)
	center.add_child(handle)
	return center

static func margin_container(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	return margin

static func format_duration(seconds: int) -> String:
	var safe_seconds := maxi(0, seconds)
	if safe_seconds <= 0:
		return "Ready"
	if safe_seconds < 60:
		return "%ds" % safe_seconds
	var minutes := safe_seconds / 60
	if minutes < 60:
		return "%dm %02ds" % [minutes, safe_seconds % 60]
	var hours := minutes / 60
	if hours < 24:
		return "%dh %02dm" % [hours, minutes % 60]
	var days := hours / 24
	return "%dd %02dh" % [days, hours % 24]

static func compact_number(value: int) -> String:
	var absolute := absi(value)
	if absolute >= 1000000:
		return "%.1fM" % (float(value) / 1000000.0)
	if absolute >= 10000:
		return "%.1fk" % (float(value) / 1000.0)
	if absolute >= 1000:
		return format_number(value)
	return str(value)

static func format_number(value: int) -> String:
	var text := str(absi(value))
	var output := ""
	while text.length() > 3:
		output = "," + text.right(3) + output
		text = text.left(text.length() - 3)
	output = text + output
	return ("-" if value < 0 else "") + output
