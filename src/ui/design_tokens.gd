class_name StepCityDesign
extends RefCounted

## Central design system for StepCity's premium mobile presentation.
## All colors, radii, spacing, motion timings, and component builders live here
## so product screens stay visually coherent and theme changes remain cheap.

const COLOR_SKY_TOP := Color("#55C8F5")
const COLOR_SKY_BOTTOM := Color("#DDF7FF")
const COLOR_SKY_HAZE := Color("#F6FDFF")
const COLOR_CLOUD := Color("#FFFFFF")
const COLOR_GRASS_LIGHT := Color("#A9E06D")
const COLOR_GRASS_MID := Color("#79C957")
const COLOR_GRASS_DARK := Color("#3E9B4E")
const COLOR_GRASS_EDGE := Color("#2D793C")
const COLOR_SOIL_LIGHT := Color("#B87942")
const COLOR_SOIL_DARK := Color("#77482B")
const COLOR_WATER_LIGHT := Color("#55DDF2")
const COLOR_WATER_MID := Color("#2FAED8")
const COLOR_WATER_DARK := Color("#1978AE")
const COLOR_CREAM := Color("#FFF9E9")
const COLOR_PARCHMENT := Color("#F8EBCB")
const COLOR_WHITE := Color("#FFFFFF")
const COLOR_INK := Color("#263642")
const COLOR_INK_SOFT := Color("#516672")
const COLOR_MUTED := Color("#7A8B91")
const COLOR_CORAL := Color("#FF7B4D")
const COLOR_CORAL_DARK := Color("#D95736")
const COLOR_CORAL_LIGHT := Color("#FFB187")
const COLOR_GOLD := Color("#FFD34F")
const COLOR_GOLD_DARK := Color("#C98A18")
const COLOR_BLUE := Color("#35B6E8")
const COLOR_BLUE_DARK := Color("#177EA9")
const COLOR_VIOLET := Color("#7667D8")
const COLOR_VIOLET_DARK := Color("#4D409E")
const COLOR_GREEN := Color("#5DCB69")
const COLOR_GREEN_DARK := Color("#2C8D44")
const COLOR_RED := Color("#EE5353")
const COLOR_RED_DARK := Color("#A92F3D")
const COLOR_PANEL_BORDER := Color("#D6C8A5")
const COLOR_PANEL_SHADOW := Color(0.11, 0.20, 0.24, 0.25)
const COLOR_SCRIM := Color(0.05, 0.10, 0.13, 0.62)
const COLOR_DISABLED := Color("#CED8D9")
const COLOR_DISABLED_TEXT := Color("#87979A")
const COLOR_SUCCESS := Color("#42B95C")
const COLOR_WARNING := Color("#F1A62E")
const COLOR_DANGER := Color("#DE4D5D")
const COLOR_INFO := Color("#359BC9")

const RADIUS_TINY := 6
const RADIUS_SMALL := 10
const RADIUS_MEDIUM := 16
const RADIUS_LARGE := 22
const RADIUS_XLARGE := 28
const RADIUS_PILL := 999

const SPACE_XXS := 2
const SPACE_XS := 4
const SPACE_SM := 8
const SPACE_MD := 12
const SPACE_LG := 16
const SPACE_XL := 24
const SPACE_XXL := 32

const FONT_CAPTION := 12
const FONT_SMALL := 14
const FONT_BODY := 17
const FONT_BODY_LARGE := 19
const FONT_TITLE := 24
const FONT_HERO := 32
const FONT_DISPLAY := 40

const MOTION_INSTANT := 0.08
const MOTION_FAST := 0.16
const MOTION_STANDARD := 0.26
const MOTION_EMPHASIS := 0.42
const MOTION_CELEBRATION := 0.72

const TOUCH_TARGET_MIN := 48
const HEADER_HEIGHT := 82
const NAV_HEIGHT := 74
const SHEET_HANDLE_WIDTH := 46

const RESOURCE_COLORS: Dictionary = {
	"coins": COLOR_GOLD,
	"strides": COLOR_CORAL,
	"gems": COLOR_VIOLET,
	"wood": Color("#B97A45"),
	"stone": Color("#9BAAB4"),
	"food": Color("#71C954"),
	"happiness": Color("#FF76A5")
}

const RESOURCE_DARK_COLORS: Dictionary = {
	"coins": COLOR_GOLD_DARK,
	"strides": COLOR_CORAL_DARK,
	"gems": COLOR_VIOLET_DARK,
	"wood": Color("#784523"),
	"stone": Color("#5C6970"),
	"food": Color("#3E8C35"),
	"happiness": Color("#B53868")
}

const CATEGORY_COLORS: Dictionary = {
	"Homes": Color("#FFE2A8"),
	"Shops": Color("#FFCB91"),
	"Civic": Color("#C9D8FF"),
	"Nature": Color("#A7DE83"),
	"Decorations": Color("#B9E6F4"),
	"Production": Color("#D6C2F4"),
	"Landmarks": Color("#FFD67A")
}

static func create_app_theme() -> Theme:
	var app_theme := Theme.new()
	app_theme.default_font_size = FONT_BODY
	app_theme.set_color("font_color", "Label", COLOR_INK)
	app_theme.set_color("font_color", "Button", COLOR_INK)
	app_theme.set_color("font_hover_color", "Button", COLOR_INK)
	app_theme.set_color("font_pressed_color", "Button", COLOR_INK)
	app_theme.set_color("font_focus_color", "Button", COLOR_INK)
	app_theme.set_color("font_disabled_color", "Button", COLOR_DISABLED_TEXT)
	app_theme.set_color("icon_normal_color", "Button", COLOR_WHITE)
	app_theme.set_color("icon_hover_color", "Button", COLOR_WHITE)
	app_theme.set_color("icon_pressed_color", "Button", COLOR_WHITE)
	app_theme.set_stylebox("panel", "PanelContainer", panel_style())
	app_theme.set_stylebox("normal", "Button", button_style(COLOR_WHITE, COLOR_PANEL_BORDER))
	app_theme.set_stylebox("hover", "Button", button_style(Color("#FFF4D8"), COLOR_GOLD_DARK, 2))
	app_theme.set_stylebox("pressed", "Button", button_style(Color("#FFE7B0"), COLOR_GOLD_DARK, 2, 2))
	app_theme.set_stylebox("focus", "Button", button_style(Color.TRANSPARENT, COLOR_BLUE, 2))
	app_theme.set_stylebox("disabled", "Button", button_style(COLOR_DISABLED, Color.TRANSPARENT))
	app_theme.set_stylebox("background", "ProgressBar", flat_style(Color("#D9E4E4"), RADIUS_PILL))
	app_theme.set_stylebox("fill", "ProgressBar", flat_style(COLOR_CORAL, RADIUS_PILL))
	app_theme.set_color("font_color", "ProgressBar", Color.TRANSPARENT)
	app_theme.set_color("font_outline_color", "ProgressBar", Color.TRANSPARENT)
	app_theme.set_stylebox("normal", "LineEdit", inset_style())
	app_theme.set_stylebox("focus", "LineEdit", inset_style(COLOR_BLUE, 2))
	app_theme.set_color("font_color", "LineEdit", COLOR_INK)
	app_theme.set_color("font_placeholder_color", "LineEdit", COLOR_MUTED)
	app_theme.set_stylebox("normal", "TextEdit", inset_style())
	app_theme.set_stylebox("focus", "TextEdit", inset_style(COLOR_BLUE, 2))
	app_theme.set_color("font_color", "TextEdit", COLOR_INK)
	app_theme.set_stylebox("scroll", "VScrollBar", flat_style(Color(0, 0, 0, 0.06), RADIUS_SMALL))
	app_theme.set_stylebox("grabber", "VScrollBar", flat_style(Color(0.20, 0.31, 0.34, 0.26), RADIUS_SMALL))
	app_theme.set_stylebox("grabber_highlight", "VScrollBar", flat_style(Color(0.20, 0.31, 0.34, 0.42), RADIUS_SMALL))
	app_theme.set_constant("separation", "VBoxContainer", SPACE_SM)
	app_theme.set_constant("separation", "HBoxContainer", SPACE_SM)
	return app_theme

static func flat_style(
	color: Color,
	radius: int = RADIUS_MEDIUM,
	border_color: Color = Color.TRANSPARENT,
	border_width: int = 0
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	set_corner_radius(style, radius)
	if border_width > 0:
		set_border_width(style, border_width)
		style.border_color = border_color
	return style

static func panel_style(
	color: Color = COLOR_CREAM,
	radius: int = RADIUS_LARGE,
	border_color: Color = COLOR_PANEL_BORDER,
	border_width: int = 1,
	shadow_size: int = 7,
	shadow_offset: Vector2 = Vector2(0, 4)
) -> StyleBoxFlat:
	var style := flat_style(color, radius, border_color, border_width)
	style.shadow_color = COLOR_PANEL_SHADOW
	style.shadow_size = shadow_size
	style.shadow_offset = shadow_offset
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.25
	return style

static func button_style(
	color: Color,
	border_color: Color = COLOR_PANEL_BORDER,
	border_width: int = 1,
	pressed_offset: int = 0
) -> StyleBoxFlat:
	var style := panel_style(color, RADIUS_MEDIUM, border_color, border_width, 3, Vector2(0, 2 - pressed_offset))
	style.content_margin_left = SPACE_MD
	style.content_margin_right = SPACE_MD
	style.content_margin_top = SPACE_SM + pressed_offset
	style.content_margin_bottom = SPACE_SM - mini(pressed_offset, SPACE_SM)
	return style

static func primary_button_style(color: Color = COLOR_CORAL, dark_color: Color = COLOR_CORAL_DARK) -> Dictionary:
	return {
		"normal": panel_style(color, RADIUS_MEDIUM, dark_color, 2, 4, Vector2(0, 3)),
		"hover": panel_style(color.lightened(0.08), RADIUS_MEDIUM, dark_color, 2, 5, Vector2(0, 3)),
		"pressed": panel_style(color.darkened(0.08), RADIUS_MEDIUM, dark_color, 2, 1, Vector2(0, 1)),
		"disabled": panel_style(COLOR_DISABLED, RADIUS_MEDIUM, Color.TRANSPARENT, 0, 0, Vector2.ZERO)
	}

static func resource_pill_style(resource: String) -> StyleBoxFlat:
	var accent: Color = RESOURCE_COLORS.get(resource, COLOR_BLUE)
	var dark: Color = RESOURCE_DARK_COLORS.get(resource, COLOR_BLUE_DARK)
	var base := accent.lerp(COLOR_WHITE, 0.78)
	var style := panel_style(base, RADIUS_PILL, dark.lerp(COLOR_WHITE, 0.45), 2, 3, Vector2(0, 2))
	style.content_margin_left = SPACE_MD
	style.content_margin_right = SPACE_MD
	style.content_margin_top = SPACE_XS
	style.content_margin_bottom = SPACE_XS
	return style

static func inset_style(focus_color: Color = COLOR_PANEL_BORDER, border_width: int = 1) -> StyleBoxFlat:
	var style := flat_style(Color("#F4F0E4"), RADIUS_MEDIUM, focus_color, border_width)
	style.shadow_color = Color(0.12, 0.18, 0.20, 0.12)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, -1)
	style.content_margin_left = SPACE_MD
	style.content_margin_right = SPACE_MD
	style.content_margin_top = SPACE_SM
	style.content_margin_bottom = SPACE_SM
	return style

static func modal_style() -> StyleBoxFlat:
	var style := panel_style(COLOR_CREAM, RADIUS_XLARGE, Color("#E2C98F"), 2, 14, Vector2(0, 7))
	style.content_margin_left = SPACE_LG
	style.content_margin_right = SPACE_LG
	style.content_margin_top = SPACE_LG
	style.content_margin_bottom = SPACE_LG
	return style

static func notification_style(kind: String) -> StyleBoxFlat:
	var color := COLOR_INFO
	match kind:
		"success": color = COLOR_SUCCESS
		"warning": color = COLOR_WARNING
		"danger": color = COLOR_DANGER
		_: color = COLOR_INFO
	var style := panel_style(color.darkened(0.50), RADIUS_MEDIUM, color.lightened(0.15), 1, 8, Vector2(0, 4))
	style.content_margin_left = SPACE_LG
	style.content_margin_right = SPACE_LG
	style.content_margin_top = SPACE_MD
	style.content_margin_bottom = SPACE_MD
	return style

static func category_color(category: String) -> Color:
	return CATEGORY_COLORS.get(category, COLOR_PARCHMENT)

static func resource_color(resource: String) -> Color:
	return RESOURCE_COLORS.get(resource, COLOR_BLUE)

static func resource_dark_color(resource: String) -> Color:
	return RESOURCE_DARK_COLORS.get(resource, COLOR_BLUE_DARK)

static func set_corner_radius(style: StyleBoxFlat, radius: int) -> void:
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius

static func set_border_width(style: StyleBoxFlat, width: int) -> void:
	style.border_width_left = width
	style.border_width_top = width
	style.border_width_right = width
	style.border_width_bottom = width

static func apply_primary_button(button: Button, color: Color = COLOR_CORAL, dark_color: Color = COLOR_CORAL_DARK) -> void:
	var styles := primary_button_style(color, dark_color)
	button.add_theme_stylebox_override("normal", styles["normal"])
	button.add_theme_stylebox_override("hover", styles["hover"])
	button.add_theme_stylebox_override("pressed", styles["pressed"])
	button.add_theme_stylebox_override("disabled", styles["disabled"])
	button.add_theme_color_override("font_color", COLOR_WHITE)
	button.add_theme_color_override("font_hover_color", COLOR_WHITE)
	button.add_theme_color_override("font_pressed_color", COLOR_WHITE)
	button.add_theme_color_override("font_disabled_color", COLOR_DISABLED_TEXT)
	button.add_theme_font_size_override("font_size", FONT_BODY_LARGE)
	button.custom_minimum_size.y = TOUCH_TARGET_MIN

static func apply_secondary_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", button_style(COLOR_WHITE, COLOR_PANEL_BORDER))
	button.add_theme_stylebox_override("hover", button_style(Color("#FFF5DE"), COLOR_GOLD_DARK, 2))
	button.add_theme_stylebox_override("pressed", button_style(Color("#FFEBC4"), COLOR_GOLD_DARK, 2, 2))
	button.add_theme_color_override("font_color", COLOR_INK)
	button.add_theme_color_override("font_hover_color", COLOR_INK)
	button.add_theme_color_override("font_pressed_color", COLOR_INK)
	button.custom_minimum_size.y = TOUCH_TARGET_MIN

static func apply_danger_button(button: Button) -> void:
	apply_primary_button(button, COLOR_DANGER, COLOR_RED_DARK)

static func apply_resource_label(label: Label, resource: String) -> void:
	label.add_theme_color_override("font_color", resource_dark_color(resource))
	label.add_theme_font_size_override("font_size", FONT_BODY_LARGE)

static func apply_title(label: Label, size_override: int = FONT_TITLE) -> void:
	label.add_theme_color_override("font_color", COLOR_INK)
	label.add_theme_font_size_override("font_size", size_override)
	label.add_theme_constant_override("outline_size", 1)
	label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.45))

static func apply_caption(label: Label) -> void:
	label.add_theme_color_override("font_color", COLOR_MUTED)
	label.add_theme_font_size_override("font_size", FONT_SMALL)

static func create_vertical_gradient(top: Color, bottom: Color, width: int = 8, height: int = 256) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([top, bottom])
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = width
	texture.height = height
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	return texture

static func create_horizontal_gradient(left: Color, right: Color, width: int = 256, height: int = 8) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([left, right])
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = width
	texture.height = height
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

static func smooth_step(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)

static func ease_out_back(value: float, overshoot: float = 1.70158) -> float:
	var shifted := clampf(value, 0.0, 1.0) - 1.0
	return 1.0 + shifted * shifted * ((overshoot + 1.0) * shifted + overshoot)

static func ease_out_elastic(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	if is_zero_approx(clamped) or is_equal_approx(clamped, 1.0):
		return clamped
	var c4 := (2.0 * PI) / 3.0
	return pow(2.0, -10.0 * clamped) * sin((clamped * 10.0 - 0.75) * c4) + 1.0

static func contrast_text(background: Color) -> Color:
	var luminance := 0.2126 * background.r + 0.7152 * background.g + 0.0722 * background.b
	return COLOR_INK if luminance > 0.62 else COLOR_WHITE

static func mix_surface(accent: Color, amount: float = 0.82) -> Color:
	return accent.lerp(COLOR_WHITE, clampf(amount, 0.0, 1.0))

static func alpha(color: Color, opacity: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(opacity, 0.0, 1.0))

