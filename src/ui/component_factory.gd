class_name StepCityComponents
extends RefCounted

## Programmatic UI component kit used by production screens. Components use the
## StepCity design tokens, maintain 48px touch targets, and expose their important
## labels and controls through metadata for screen presenters to update.

static func screen_title(title_text: String, subtitle_text: String = "") -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", StepCityDesign.SPACE_XS)
	var title := Label.new()
	title.text = title_text
	StepCityDesign.apply_title(title, StepCityDesign.FONT_HERO)
	column.add_child(title)
	if not subtitle_text.is_empty():
		var subtitle := Label.new()
		subtitle.text = subtitle_text
		subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		StepCityDesign.apply_caption(subtitle)
		column.add_child(subtitle)
	column.set_meta("title_label", title)
	return column

static func section_header(title_text: String, action_text: String = "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", StepCityDesign.SPACE_SM)
	var title := Label.new()
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StepCityDesign.apply_title(title, StepCityDesign.FONT_BODY_LARGE)
	row.add_child(title)
	if not action_text.is_empty():
		var action := Button.new()
		action.text = action_text
		action.flat = true
		action.custom_minimum_size = Vector2(64, StepCityDesign.TOUCH_TARGET_MIN)
		action.add_theme_color_override("font_color", StepCityDesign.COLOR_BLUE_DARK)
		row.add_child(action)
		row.set_meta("action_button", action)
	row.set_meta("title_label", title)
	return row

static func surface(content: Control, color: Color = StepCityDesign.COLOR_CREAM, padding: int = StepCityDesign.SPACE_MD) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StepCityDesign.panel_style(color))
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, padding)
	panel.add_child(margin)
	margin.add_child(content)
	panel.set_meta("content", content)
	return panel

static func resource_pill(resource: String, amount: int, compact: bool = false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StepCityDesign.resource_pill_style(resource))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", StepCityDesign.SPACE_XS)
	var icon := Label.new()
	icon.text = resource_symbol(resource)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.custom_minimum_size.x = 18
	icon.add_theme_color_override("font_color", StepCityDesign.resource_dark_color(resource))
	row.add_child(icon)
	var value := Label.new()
	value.text = compact_number(amount) if compact else format_number(amount)
	StepCityDesign.apply_resource_label(value, resource)
	row.add_child(value)
	panel.add_child(row)
	panel.set_meta("value_label", value)
	panel.set_meta("resource", resource)
	return panel

static func resource_cost_row(costs: Dictionary, affordable: Dictionary = {}) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", StepCityDesign.SPACE_SM)
	for resource: String in costs:
		var cost := int(costs[resource])
		var pill := resource_pill(resource, cost, true)
		if affordable.has(resource) and not bool(affordable[resource]):
			pill.modulate = Color(1.0, 0.55, 0.55, 1.0)
		row.add_child(pill)
	return row

static func progress_card(title_text: String, description_text: String, current: int, target: int, accent: Color = StepCityDesign.COLOR_CORAL) -> PanelContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", StepCityDesign.SPACE_SM)
	var title_row := HBoxContainer.new()
	var title := Label.new()
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StepCityDesign.apply_title(title, StepCityDesign.FONT_BODY_LARGE)
	title_row.add_child(title)
	var count := Label.new()
	count.text = "%s / %s" % [compact_number(current), compact_number(target)]
	count.add_theme_color_override("font_color", accent.darkened(0.28))
	title_row.add_child(count)
	column.add_child(title_row)
	var description := Label.new()
	description.text = description_text
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	StepCityDesign.apply_caption(description)
	column.add_child(description)
	var progress := ProgressBar.new()
	progress.show_percentage = false
	progress.max_value = maxi(1, target)
	progress.value = clampi(current, 0, target)
	progress.custom_minimum_size.y = 12
	progress.add_theme_stylebox_override("fill", StepCityDesign.flat_style(accent, StepCityDesign.RADIUS_PILL))
	column.add_child(progress)
	var panel := surface(column, Color.WHITE)
	panel.set_meta("progress_bar", progress)
	panel.set_meta("count_label", count)
	return panel

static func quest_card(quest: Dictionary) -> PanelContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", StepCityDesign.SPACE_SM)
	var scope := String(quest.get("scope", "daily")).to_upper()
	column.add_child(badge(scope, StepCityDesign.COLOR_BLUE if scope == "DAILY" else StepCityDesign.COLOR_VIOLET))
	var progress := progress_card(
		String(quest.get("title", "Town Goal")),
		String(quest.get("description", "")),
		int(quest.get("progress", 0)),
		int(quest.get("target", 1)),
		StepCityDesign.COLOR_CORAL
	)
	var inner: Control = progress.get_meta("content")
	progress.remove_child(progress.get_child(0))
	column.add_child(inner)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", StepCityDesign.SPACE_SM)
	var rewards: Dictionary = quest.get("rewards", {})
	var reward_row := resource_cost_row(rewards)
	reward_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(reward_row)
	var claim := Button.new()
	claim.text = "Claim" if bool(quest.get("completed", false)) else "In progress"
	claim.disabled = not bool(quest.get("completed", false)) or bool(quest.get("claimed", false))
	if bool(quest.get("claimed", false)): claim.text = "Claimed"
	StepCityDesign.apply_primary_button(claim, StepCityDesign.COLOR_GREEN, StepCityDesign.COLOR_GREEN_DARK)
	bottom.add_child(claim)
	column.add_child(bottom)
	var panel := surface(column, Color.WHITE)
	panel.set_meta("claim_button", claim)
	panel.set_meta("quest_id", String(quest.get("id", "")))
	return panel

static func build_catalog_card(item: Dictionary, owned_count: int = 0, locked: bool = false) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(216, 132)
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var name := String(item.get("name", "Building"))
	var category := String(item.get("category", "City"))
	var size_data: Array = item.get("size", [1, 1])
	var costs: Dictionary = item.get("build_cost", item.get("cost", {}))
	var cost_parts: Array[String] = []
	for resource: String in costs:
		cost_parts.append("%s %s" % [compact_number(int(costs[resource])), resource_symbol(resource)])
	var ownership := " · Owned %d" % owned_count if owned_count > 0 else ""
	card.text = "%s\n%s · %dx%d%s\n%s" % [name, category, int(size_data[0]), int(size_data[1]), ownership, "   ".join(cost_parts)]
	card.tooltip_text = String(item.get("description", name))
	card.disabled = locked
	var tint := StepCityDesign.category_color(category).lerp(Color.WHITE, 0.45)
	card.add_theme_stylebox_override("normal", StepCityDesign.panel_style(tint, StepCityDesign.RADIUS_LARGE, tint.darkened(0.22), 1, 5, Vector2(0, 3)))
	card.add_theme_stylebox_override("hover", StepCityDesign.panel_style(tint.lightened(0.08), StepCityDesign.RADIUS_LARGE, StepCityDesign.COLOR_GOLD_DARK, 2, 7, Vector2(0, 4)))
	card.add_theme_stylebox_override("pressed", StepCityDesign.panel_style(tint.darkened(0.04), StepCityDesign.RADIUS_LARGE, StepCityDesign.COLOR_GOLD_DARK, 2, 2, Vector2(0, 1)))
	card.set_meta("catalog_id", String(item.get("id", "")))
	return card

static func friend_card(friend: Dictionary) -> PanelContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", StepCityDesign.SPACE_MD)
	var avatar := avatar_badge(String(friend.get("display_name", "W")), String(friend.get("avatar_id", "default")))
	row.add_child(avatar)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := Label.new()
	name.text = String(friend.get("display_name", "Walker"))
	StepCityDesign.apply_title(name, StepCityDesign.FONT_BODY_LARGE)
	copy.add_child(name)
	var city := Label.new()
	city.text = "%s · Level %d · %.1f stars" % [String(friend.get("city_name", "StepCity")), int(friend.get("level", 1)), float(friend.get("city_rating", 0.0))]
	StepCityDesign.apply_caption(city)
	copy.add_child(city)
	row.add_child(copy)
	var visit := Button.new()
	visit.text = "Visit"
	StepCityDesign.apply_primary_button(visit, StepCityDesign.COLOR_BLUE, StepCityDesign.COLOR_BLUE_DARK)
	row.add_child(visit)
	var panel := surface(row, Color.WHITE)
	panel.set_meta("visit_button", visit)
	panel.set_meta("friend_id", String(friend.get("player_id", "")))
	return panel

static func avatar_badge(display_name: String, avatar_id: String = "default") -> PanelContainer:
	var colors := [StepCityDesign.COLOR_BLUE, StepCityDesign.COLOR_CORAL, StepCityDesign.COLOR_VIOLET, StepCityDesign.COLOR_GREEN]
	var color: Color = colors[posmod(avatar_id.hash(), colors.size())]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(54, 54)
	panel.add_theme_stylebox_override("panel", StepCityDesign.panel_style(color, 18, color.darkened(0.25), 2, 3, Vector2(0, 2)))
	var label := Label.new()
	label.text = display_name.strip_edges().left(1).to_upper() if not display_name.strip_edges().is_empty() else "W"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", StepCityDesign.FONT_TITLE)
	label.add_theme_color_override("font_color", Color.WHITE)
	panel.add_child(label)
	return panel

static func badge(text_value: String, color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StepCityDesign.flat_style(color.lerp(Color.WHITE, 0.72), StepCityDesign.RADIUS_PILL, color.darkened(0.18), 1))
	var label := Label.new()
	label.text = "  %s  " % text_value
	label.add_theme_font_size_override("font_size", StepCityDesign.FONT_CAPTION)
	label.add_theme_color_override("font_color", color.darkened(0.38))
	panel.add_child(label)
	return panel

static func empty_state(title_text: String, description_text: String, action_text: String = "") -> PanelContainer:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", StepCityDesign.SPACE_MD)
	var symbol := Label.new()
	symbol.text = "✦"
	symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	symbol.add_theme_font_size_override("font_size", 44)
	symbol.add_theme_color_override("font_color", StepCityDesign.COLOR_GOLD_DARK)
	column.add_child(symbol)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	StepCityDesign.apply_title(title)
	column.add_child(title)
	var description := Label.new()
	description.text = description_text
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	StepCityDesign.apply_caption(description)
	column.add_child(description)
	if not action_text.is_empty():
		var action := Button.new()
		action.text = action_text
		StepCityDesign.apply_primary_button(action)
		column.add_child(action)
		column.set_meta("action_button", action)
	return surface(column, StepCityDesign.COLOR_CREAM)

static func modal_header(title_text: String, close_text: String = "Close") -> Control:
	var row := HBoxContainer.new()
	var title := Label.new()
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StepCityDesign.apply_title(title)
	row.add_child(title)
	var close := Button.new()
	close.text = close_text
	close.flat = true
	close.custom_minimum_size = Vector2(64, StepCityDesign.TOUCH_TARGET_MIN)
	row.add_child(close)
	row.set_meta("close_button", close)
	return row

static func resource_symbol(resource: String) -> String:
	match resource:
		"coins": return "C"
		"strides": return "S"
		"gems": return "G"
		"wood": return "W"
		"stone": return "R"
		"food": return "F"
		"happiness": return "H"
		"xp": return "XP"
		"season_points": return "SP"
		_: return resource.left(1).to_upper()

static func format_number(value: int) -> String:
	var source := str(absi(value))
	var result := ""
	while source.length() > 3:
		result = "," + source.right(3) + result
		source = source.left(source.length() - 3)
	return ("-" if value < 0 else "") + source + result

static func compact_number(value: int) -> String:
	var absolute := absi(value)
	if absolute >= 1000000000: return "%.1fB" % (float(value) / 1000000000.0)
	if absolute >= 1000000: return "%.1fM" % (float(value) / 1000000.0)
	if absolute >= 1000: return "%.1fK" % (float(value) / 1000.0)
	return str(value)
