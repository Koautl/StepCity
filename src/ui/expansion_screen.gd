class_name StepCityExpansionScreen
extends Control

## Full-screen, touch-first parcel map and expansion workflow.

signal closed
signal toast_requested(message: String)
signal plot_unlocked(plot_id: String)

const ART_PATH := "res://assets/art/stepcity_expansion_map_v2.png"
const MARKET_SCREEN = preload("res://src/ui/expansion_market_screen.gd")

var game_state: StepCityState
var selected_plot_id := ""
var _content_host: Control
var _timer: Timer
var _selected_plot_title: Label
var _selected_plot_state: Label
var _selected_plot_body: VBoxContainer
var _map_buttons: Dictionary = {}
var _material_labels: Dictionary = {}
var _last_timer_second := -1

func configure(state: StepCityState, initial_plot_id: String = "") -> StepCityExpansionScreen:
	game_state = state
	selected_plot_id = initial_plot_id
	return self

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 80
	_build_background()
	_build_top_bar()
	_build_content()
	_start_timer()
	_select_initial_plot()
	_refresh()

func _exit_tree() -> void:
	if _timer != null and is_instance_valid(_timer):
		_timer.stop()

func _build_background() -> void:
	var color_background := ColorRect.new()
	color_background.color = Color("#CBEDE5")
	color_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(color_background)
	var art := TextureRect.new()
	art.texture = load(ART_PATH)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.modulate = Color(1, 1, 1, 0.76)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	var wash := TextureRect.new()
	wash.texture = StepCityDesign.create_vertical_gradient(Color(0.05, 0.18, 0.20, 0.10), Color(0.04, 0.10, 0.12, 0.50), 256)
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)

func _build_top_bar() -> void:
	var margin := StepCityMobileUI.margin_container(12, 12, 12, 0)
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.offset_bottom = 68
	add_child(margin)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color(1, 1, 1, 0.94), 22, Color.WHITE, 1, 8, Vector2(0, 4)))
	margin.add_child(bar)
	var inner := StepCityMobileUI.margin_container(9, 7, 10, 7)
	bar.add_child(inner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	inner.add_child(row)
	var close_button := StepCityMobileUI.round_icon_button("back", StepCityMobileUI.GREEN, _close, 44, "Back to city")
	row.add_child(close_button)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", -2)
	var title := Label.new()
	title.text = "Valley Map"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	labels.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Choose how your town grows"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	labels.add_child(subtitle)
	row.add_child(labels)
	var coin_chip := StepCityMobileUI.resource_chip("coins", game_state.coins if game_state != null else 0, true)
	coin_chip["label"].set_meta("expansion_header_resource", "coins")
	row.add_child(coin_chip["root"])
	var stride_chip := StepCityMobileUI.resource_chip("strides", game_state.strides if game_state != null else 0, true)
	stride_chip["label"].set_meta("expansion_header_resource", "strides")
	row.add_child(stride_chip["root"])

func _build_content() -> void:
	var sheet := StepCityMobileUI.bottom_sheet(0.10, Color("#FFF9EA"))
	sheet.offset_top = 76
	add_child(sheet)
	var outer := StepCityMobileUI.margin_container(12, 5, 12, 10)
	sheet.add_child(outer)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	outer.add_child(layout)
	layout.add_child(StepCityMobileUI.sheet_handle())
	_content_host = ScrollContainer.new()
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_host.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(_content_host)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	_content_host.add_child(content)
	content.add_child(_build_hero())
	content.add_child(_build_progress_summary())
	content.add_child(_build_material_strip())
	content.add_child(_build_map_section())
	content.add_child(_build_selected_plot_section())
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 24
	content.add_child(spacer)

func _build_hero() -> Control:
	var progress := game_state.expansion.get_expansion_progress() if game_state != null else {}
	var unlocked := int(progress.get("expansions_unlocked", 0))
	var total := int(progress.get("expansions_total", 12))
	var hero := StepCityMobileUI.hero_card(
		load(ART_PATH),
		"Grow beyond the village green",
		"%d of %d outer parcels restored" % [unlocked, total],
		188
	)
	var tip := StepCityMobileUI.pill("5 ways to expand", StepCityMobileUI.CORAL, "map", true)
	tip.position = Vector2(14, 14)
	var hero_layer := hero.get_child(0) if hero.get_child_count() > 0 else hero
	hero_layer.add_child(tip)
	return hero

func _build_progress_summary() -> Control:
	var root := PanelContainer.new()
	root.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#F2F8E9"), 19, Color("#C9DDAF"), 1, 4, Vector2(0, 2)))
	var margin := StepCityMobileUI.margin_container(12, 9, 12, 9)
	root.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	margin.add_child(content)
	var progress := game_state.expansion.get_expansion_progress() if game_state != null else {}
	var top := HBoxContainer.new()
	var title := Label.new()
	title.text = "Valley progress"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	top.add_child(title)
	var count := Label.new()
	count.text = "%d / %d" % [int(progress.get("expansions_unlocked", 0)), int(progress.get("expansions_total", 12))]
	count.add_theme_font_size_override("font_size", 14)
	count.add_theme_color_override("font_color", StepCityMobileUI.GREEN_DARK)
	top.add_child(count)
	content.add_child(top)
	content.add_child(StepCityMobileUI.progress_bar(float(progress.get("ratio", 0.0)), StepCityMobileUI.GREEN, 13))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	var stars := int(progress.get("stars", 0))
	stats.add_child(StepCityMobileUI.pill("%d land stars" % stars, StepCityMobileUI.GOLD, "star", false))
	stats.add_child(StepCityMobileUI.pill("%s steps this week" % StepCityMobileUI.compact_number(int(progress.get("weekly_steps", 0))), StepCityMobileUI.CORAL, "shoe", false))
	if int(progress.get("active_surveys", 0)) > 0:
		stats.add_child(StepCityMobileUI.pill("Survey active", StepCityMobileUI.SKY, "clock", false))
	content.add_child(stats)
	return root

func _build_material_strip() -> Control:
	var root := PanelContainer.new()
	root.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color(1, 1, 1, 0.84), 19, Color("#E7DDC8"), 1, 3, Vector2(0, 2)))
	var margin := StepCityMobileUI.margin_container(10, 9, 10, 9)
	root.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	margin.add_child(layout)
	var title_row := HBoxContainer.new()
	var title := Label.new()
	title.text = "Land supplies"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	title_row.add_child(title)
	var market := Button.new()
	market.text = "Market"
	market.custom_minimum_size = Vector2(78, 32)
	StepCityMobileUI.apply_secondary_button(market, StepCityMobileUI.GOLD)
	market.pressed.connect(_open_supply_market)
	title_row.add_child(market)
	var combine := Button.new()
	combine.text = "Make deed"
	combine.custom_minimum_size = Vector2(90, 32)
	StepCityMobileUI.apply_secondary_button(combine, StepCityMobileUI.VIOLET)
	combine.disabled = game_state == null or game_state.expansion.get_inventory_balance("permit_fragment") < 3
	combine.pressed.connect(_combine_deed)
	title_row.add_child(combine)
	layout.add_child(title_row)
	var scroller := ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.custom_minimum_size.y = 46
	layout.add_child(scroller)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	scroller.add_child(row)
	_material_labels.clear()
	for resource_id: String in StepCityPlotExpansion.MATERIAL_IDS:
		var amount := game_state.expansion.get_inventory_balance(resource_id) if game_state != null else 0
		var chip := StepCityMobileUI.resource_chip(resource_id, amount, true)
		_material_labels[resource_id] = chip["label"]
		row.add_child(chip["root"])
	return root

func _build_map_section() -> Control:
	var root := PanelContainer.new()
	root.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#EEF6DE"), 21, Color("#BFD39C"), 1, 4, Vector2(0, 2)))
	var margin := StepCityMobileUI.margin_container(10, 10, 10, 11)
	root.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	layout.add_child(StepCityMobileUI.section_header("Choose a parcel", "Tap a tile to compare every unlock route.", "map", StepCityMobileUI.GREEN))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	layout.add_child(grid)
	_map_buttons.clear()
	var context := game_state.get_expansion_context() if game_state != null else {}
	for plot_id: String in StepCityPlotCatalog.get_plot_ids():
		var view := game_state.expansion.get_plot_view(plot_id, context) if game_state != null else StepCityPlotCatalog.get_plot(plot_id)
		var button := _build_plot_tile(plot_id, view)
		_map_buttons[plot_id] = button
		grid.add_child(button)
	return root

func _build_plot_tile(plot_id: String, view: Dictionary) -> Button:
	var state := String(view.get("state", "locked"))
	var biome: Dictionary = view.get("biome_view", StepCityPlotCatalog.get_biome(String(view.get("biome", "village"))))
	var biome_color := Color(String(biome.get("ground", "#80C76A")))
	var accent := Color(String(biome.get("accent", "#FFE17A")))
	var background := biome_color
	var border := accent
	var icon_id := String(view.get("feature_icon", biome.get("icon", "map")))
	var state_marker := ""
	match state:
		"unlocked":
			background = biome_color
			border = Color("#F6F1D8")
			state_marker = "OWNED"
		"available":
			background = biome_color.lightened(0.10)
			border = StepCityMobileUI.GOLD
			state_marker = "READY"
		"surveying", "restoring":
			background = StepCityMobileUI.SKY.lightened(0.18)
			border = StepCityMobileUI.SKY_DARK
			icon_id = "clock"
			state_marker = "ACTIVE"
		"survey_ready", "restoration_ready":
			background = StepCityMobileUI.GOLD.lightened(0.18)
			border = StepCityMobileUI.GOLD_DARK
			icon_id = "gift"
			state_marker = "CLAIM"
		_:
			background = Color(String(biome.get("locked", "#748375"))).lerp(Color("#8A9388"), 0.28)
			border = Color("#CBD0C6")
			icon_id = "lock"
			state_marker = "LOCKED"
	var button := Button.new()
	button.text = "\n%s\n%s" % [_short_plot_name(String(view.get("name", plot_id))), state_marker]
	button.custom_minimum_size = Vector2(108, 84)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	StepCityMobileUI.apply_button_styles(button, background, 16, border)
	var glyph := StepCityGameGlyph.new()
	glyph.icon_id = icon_id
	glyph.color = Color.WHITE
	glyph.secondary_color = Color(1, 1, 1, 0.58)
	glyph.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glyph.offset_left = 38
	glyph.offset_right = -38
	glyph.offset_top = 7
	glyph.offset_bottom = 31
	button.add_child(glyph)
	button.pressed.connect(_select_plot.bind(plot_id))
	button.set_meta("plot_id", plot_id)
	return button

func _build_selected_plot_section() -> Control:
	var root := PanelContainer.new()
	root.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#FFFDF6"), 22, Color("#E4D8BE"), 1, 5, Vector2(0, 3)))
	var margin := StepCityMobileUI.margin_container(12, 12, 12, 12)
	root.add_child(margin)
	_selected_plot_body = VBoxContainer.new()
	_selected_plot_body.add_theme_constant_override("separation", 9)
	margin.add_child(_selected_plot_body)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	_selected_plot_body.add_child(heading)
	var badge := StepCityMobileUI.icon_badge("map", StepCityMobileUI.GREEN, 48)
	badge.set_meta("selected_plot_badge", true)
	heading.add_child(badge)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", -1)
	_selected_plot_title = Label.new()
	_selected_plot_title.text = "Select a parcel"
	_selected_plot_title.add_theme_font_size_override("font_size", 21)
	_selected_plot_title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	labels.add_child(_selected_plot_title)
	_selected_plot_state = Label.new()
	_selected_plot_state.text = "Compare expansion choices"
	_selected_plot_state.add_theme_font_size_override("font_size", 12)
	_selected_plot_state.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	labels.add_child(_selected_plot_state)
	heading.add_child(labels)
	var dynamic := VBoxContainer.new()
	dynamic.set_meta("selected_plot_dynamic", true)
	dynamic.add_theme_constant_override("separation", 9)
	_selected_plot_body.add_child(dynamic)
	return root

func _refresh() -> void:
	if game_state == null:
		return
	game_state.collect_ready_expansion_timers()
	_refresh_header_resources()
	_refresh_material_labels()
	_refresh_map_buttons()
	_refresh_selected_plot()

func _refresh_header_resources() -> void:
	for node: Node in _find_nodes_with_meta(self, "expansion_header_resource"):
		var resource_id := String(node.get_meta("expansion_header_resource"))
		if node is Label:
			node.text = StepCityMobileUI.compact_number(game_state.coins if resource_id == "coins" else game_state.strides)

func _refresh_material_labels() -> void:
	for resource_id: String in _material_labels:
		var label: Label = _material_labels[resource_id]
		if is_instance_valid(label):
			label.text = StepCityMobileUI.compact_number(game_state.expansion.get_inventory_balance(resource_id))

func _refresh_map_buttons() -> void:
	var context := game_state.get_expansion_context()
	for plot_id: String in _map_buttons:
		var old_button: Button = _map_buttons[plot_id]
		if not is_instance_valid(old_button):
			continue
		var parent := old_button.get_parent()
		var index := old_button.get_index()
		var replacement := _build_plot_tile(plot_id, game_state.expansion.get_plot_view(plot_id, context))
		parent.remove_child(old_button)
		old_button.queue_free()
		parent.add_child(replacement)
		parent.move_child(replacement, index)
		_map_buttons[plot_id] = replacement

func _refresh_selected_plot() -> void:
	var dynamic := _selected_dynamic_container()
	if dynamic == null:
		return
	_clear(dynamic)
	if selected_plot_id.is_empty():
		_selected_plot_title.text = "Select a parcel"
		_selected_plot_state.text = "Compare expansion choices"
		dynamic.add_child(StepCityMobileUI.empty_state("The valley is waiting", "Pick one of the sixteen map tiles above to see its story and unlock routes.", "map", StepCityMobileUI.GREEN))
		return
	var view := game_state.expansion.get_plot_view(selected_plot_id, game_state.get_expansion_context())
	if view.is_empty():
		selected_plot_id = ""
		_refresh_selected_plot()
		return
	_selected_plot_title.text = String(view.get("name", "Parcel"))
	_selected_plot_state.text = _state_description(view)
	_update_selected_badge(view)
	var description := Label.new()
	description.text = String(view.get("subtitle", "A new place for your growing town."))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 13)
	description.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	dynamic.add_child(description)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stats.add_child(StepCityMobileUI.pill("Level %d" % int(view.get("required_level", 1)), StepCityMobileUI.VIOLET, "star", false))
	stats.add_child(StepCityMobileUI.pill(String(view.get("feature", "Special landmark")), StepCityMobileUI.GREEN, String(view.get("feature_icon", "map")), false))
	dynamic.add_child(stats)
	match String(view.get("state", "unknown")):
		"unlocked":
			_build_unlocked_content(dynamic, view)
		"surveying", "survey_ready":
			_build_survey_content(dynamic, view)
		"restoring", "restoration_ready":
			_build_restoration_content(dynamic, view)
		"available":
			_build_routes_content(dynamic, view)
		"level_locked":
			_build_level_locked_content(dynamic, view)
		_:
			_build_map_locked_content(dynamic, view)

func _build_unlocked_content(parent: VBoxContainer, view: Dictionary) -> void:
	var route_id := String(view.get("unlock_route", "starter"))
	var message := "This parcel belongs to your town. Place buildings here from the Build menu."
	if route_id != "starter":
		message = "Restored through %s. The parcel is ready for roads, homes, parks, and production buildings." % String(StepCityPlotCatalog.get_route(route_id).get("short_name", route_id.capitalize()))
	parent.add_child(StepCityMobileUI.empty_state("Land restored!", message, "check", StepCityMobileUI.GREEN))
	var city_button := StepCityMobileUI.icon_button("Return to city", "home", StepCityMobileUI.GREEN, _close, Vector2(180, 48))
	parent.add_child(city_button)

func _build_routes_content(parent: VBoxContainer, view: Dictionary) -> void:
	var label := Label.new()
	label.text = "Choose your path"
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", StepCityMobileUI.INK)
	parent.add_child(label)
	for route: Dictionary in view.get("routes_view", []):
		parent.add_child(_build_route_card(String(view.get("id", selected_plot_id)), route))

func _build_route_card(plot_id: String, route: Dictionary) -> Control:
	var route_id := String(route.get("id", "supplies"))
	var accent := Color(String(route.get("color", "#78B85D")))
	var evaluation: Dictionary = route.get("evaluation", {})
	var ready := bool(evaluation.get("ok", false))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color(accent, 0.075), 18, Color(accent, 0.32), 1, 2, Vector2(0, 1)))
	var margin := StepCityMobileUI.margin_container(10, 9, 10, 9)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	margin.add_child(layout)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.add_child(StepCityMobileUI.icon_badge(String(route.get("icon", route_id)), accent, 40))
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", -1)
	var title := Label.new()
	title.text = String(route.get("name", route_id.capitalize()))
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	labels.add_child(title)
	var description := Label.new()
	description.text = String(route.get("description", ""))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 11)
	description.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	labels.add_child(description)
	top.add_child(labels)
	layout.add_child(top)
	var balances := game_state.expansion.inventory.duplicate(true)
	balances["coins"] = game_state.coins
	balances["strides"] = game_state.strides
	layout.add_child(StepCityMobileUI.cost_row(route.get("cost", {}), balances))
	if route_id == "movement":
		var required_steps := int(route.get("weekly_steps", 0))
		var progress := clampf(float(game_state.expansion.weekly_steps) / float(maxi(1, required_steps)), 0.0, 1.0)
		layout.add_child(StepCityMobileUI.progress_bar(progress, StepCityMobileUI.CORAL, 9))
		var walking := Label.new()
		walking.text = "%s / %s steps this week" % [StepCityMobileUI.format_number(game_state.expansion.weekly_steps), StepCityMobileUI.format_number(required_steps)]
		walking.add_theme_font_size_override("font_size", 10)
		walking.add_theme_color_override("font_color", StepCityMobileUI.CORAL_DARK)
		layout.add_child(walking)
	elif route_id == "neighbors":
		var visits := Label.new()
		visits.text = "%d / %d friend visits" % [game_state.friend_visits, int(route.get("friend_visits", 0))]
		visits.add_theme_font_size_override("font_size", 10)
		visits.add_theme_color_override("font_color", StepCityMobileUI.GREEN_DARK)
		layout.add_child(visits)
	elif route_id == "survey":
		var duration := Label.new()
		duration.text = "Survey time: %s" % StepCityMobileUI.format_duration(int(route.get("duration_seconds", 0)))
		duration.add_theme_font_size_override("font_size", 10)
		duration.add_theme_color_override("font_color", StepCityMobileUI.SKY_DARK)
		layout.add_child(duration)
	var action := StepCityMobileUI.icon_button(
		String(route.get("button", "Choose route")),
		String(route.get("icon", route_id)),
		accent,
		_begin_route.bind(plot_id, route_id),
		Vector2(170, 46)
	)
	action.disabled = not ready
	if not ready:
		action.tooltip_text = String(evaluation.get("message", "Requirements not met"))
	layout.add_child(action)
	if not ready and not String(evaluation.get("message", "")).is_empty():
		var missing := Label.new()
		missing.text = String(evaluation.get("message", ""))
		missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		missing.add_theme_font_size_override("font_size", 10)
		missing.add_theme_color_override("font_color", StepCityMobileUI.DANGER)
		layout.add_child(missing)
	return card

func _build_survey_content(parent: VBoxContainer, view: Dictionary) -> void:
	var survey: Dictionary = view.get("survey", {})
	var ready := bool(survey.get("ready", false))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#EAF6FC"), 18, Color("#A4D4EA"), 1, 3, Vector2(0, 2)))
	var margin := StepCityMobileUI.margin_container(11, 10, 11, 10)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	layout.add_child(StepCityMobileUI.section_header("%s" % ("Survey complete" if ready else "Survey team at work"), "The parcel unlocks when the boundary survey is accepted.", "compass", StepCityMobileUI.SKY))
	layout.add_child(StepCityMobileUI.progress_bar(float(survey.get("progress", 0.0)), StepCityMobileUI.SKY, 13))
	var remaining := Label.new()
	remaining.text = "Ready to claim" if ready else "%s remaining" % StepCityMobileUI.format_duration(int(survey.get("remaining_seconds", 0)))
	remaining.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	remaining.add_theme_font_size_override("font_size", 14)
	remaining.add_theme_color_override("font_color", StepCityMobileUI.SKY_DARK)
	layout.add_child(remaining)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 7)
	if ready:
		var claim := StepCityMobileUI.icon_button("Claim parcel", "gift", StepCityMobileUI.GOLD, _claim_survey.bind(selected_plot_id), Vector2(170, 48))
		claim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(claim)
	else:
		var rush_cost := int(survey.get("rush_stride_cost", 0))
		var rush := StepCityMobileUI.icon_button("Finish · %d" % rush_cost, "shoe", StepCityMobileUI.CORAL, _rush_survey.bind(selected_plot_id), Vector2(150, 48))
		rush.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rush.disabled = game_state.strides < rush_cost
		actions.add_child(rush)
		var cancel := Button.new()
		cancel.text = "Cancel"
		cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		StepCityMobileUI.apply_secondary_button(cancel, StepCityMobileUI.INK_SOFT)
		cancel.pressed.connect(_cancel_survey.bind(selected_plot_id))
		actions.add_child(cancel)
	layout.add_child(actions)
	parent.add_child(card)

func _build_restoration_content(parent: VBoxContainer, view: Dictionary) -> void:
	var restoration: Dictionary = view.get("restoration", {})
	var all_complete := bool(restoration.get("complete", false))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#EFF7E8"), 18, Color("#BFD7A7"), 1, 3, Vector2(0, 2)))
	var margin := StepCityMobileUI.margin_container(11, 10, 11, 10)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	layout.add_child(StepCityMobileUI.section_header(String(restoration.get("name", "Land restoration")), String(restoration.get("description", "")), "shovel", StepCityMobileUI.GREEN))
	layout.add_child(StepCityMobileUI.progress_bar(float(restoration.get("progress", 0.0)), StepCityMobileUI.GREEN, 13))
	var progress_label := Label.new()
	progress_label.text = "%d of %d jobs complete" % [int(restoration.get("stage_index", 0)), int(restoration.get("stage_count", 0))]
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress_label.add_theme_font_size_override("font_size", 11)
	progress_label.add_theme_color_override("font_color", StepCityMobileUI.GREEN_DARK)
	layout.add_child(progress_label)
	if all_complete:
		var claim := StepCityMobileUI.icon_button("Claim restored parcel", "gift", StepCityMobileUI.GOLD, _claim_restored.bind(selected_plot_id), Vector2(190, 50))
		layout.add_child(claim)
		parent.add_child(card)
		return
	var current_stage: Dictionary = restoration.get("current_stage", {})
	var active: Dictionary = restoration.get("active_stage", {})
	var stage_card := PanelContainer.new()
	stage_card.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color.WHITE, 15, Color("#D7E5C9"), 1, 1, Vector2(0, 1)))
	var stage_margin := StepCityMobileUI.margin_container(9, 8, 9, 8)
	stage_card.add_child(stage_margin)
	var stage_layout := VBoxContainer.new()
	stage_layout.add_theme_constant_override("separation", 6)
	stage_margin.add_child(stage_layout)
	var stage_title := Label.new()
	stage_title.text = String(current_stage.get("name", "Next restoration job"))
	stage_title.add_theme_font_size_override("font_size", 14)
	stage_title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	stage_layout.add_child(stage_title)
	var balances := game_state.expansion.inventory.duplicate(true)
	balances["coins"] = game_state.coins
	balances["strides"] = game_state.strides
	stage_layout.add_child(StepCityMobileUI.cost_row(current_stage.get("cost", {}), balances))
	if active.is_empty():
		var start := StepCityMobileUI.icon_button("Start job", String(current_stage.get("icon", "shovel")), StepCityMobileUI.GREEN, _start_restoration_stage.bind(selected_plot_id), Vector2(150, 46))
		stage_layout.add_child(start)
	else:
		var ready := bool(active.get("ready", false))
		var timer_label := Label.new()
		timer_label.text = "Job complete" if ready else "%s remaining" % StepCityMobileUI.format_duration(int(active.get("remaining_seconds", 0)))
		timer_label.add_theme_font_size_override("font_size", 12)
		timer_label.add_theme_color_override("font_color", StepCityMobileUI.GREEN_DARK)
		stage_layout.add_child(timer_label)
		if ready:
			stage_layout.add_child(StepCityMobileUI.icon_button("Collect job", "check", StepCityMobileUI.GREEN, _claim_restoration_stage.bind(selected_plot_id), Vector2(150, 46)))
		else:
			var rush_cost := int(active.get("rush_stride_cost", 0))
			var rush := StepCityMobileUI.icon_button("Finish · %d" % rush_cost, "shoe", StepCityMobileUI.CORAL, _rush_restoration_stage.bind(selected_plot_id), Vector2(150, 46))
			rush.disabled = game_state.strides < rush_cost
			stage_layout.add_child(rush)
	layout.add_child(stage_card)
	parent.add_child(card)

func _build_level_locked_content(parent: VBoxContainer, view: Dictionary) -> void:
	var required := int(view.get("required_level", 1))
	var current := int(view.get("level_current", 1))
	var state := StepCityMobileUI.empty_state(
		"Reach town level %d" % required,
		"Build, upgrade, and complete goals to earn City XP. You are currently level %d." % current,
		"lock",
		StepCityMobileUI.VIOLET
	)
	parent.add_child(state)
	parent.add_child(StepCityMobileUI.progress_bar(float(current) / float(maxi(required, 1)), StepCityMobileUI.VIOLET, 12))

func _build_map_locked_content(parent: VBoxContainer, _view: Dictionary) -> void:
	parent.add_child(StepCityMobileUI.empty_state(
		"Restore a neighboring parcel first",
		"Expansion spreads outward from the village. Choose a parcel that touches land you already own.",
		"map",
		StepCityMobileUI.INK_SOFT
	))

func _select_initial_plot() -> void:
	if not selected_plot_id.is_empty() and StepCityPlotCatalog.PLOTS.has(selected_plot_id):
		return
	if game_state == null:
		return
	var available := game_state.get_available_expansion_plots()
	if not available.is_empty():
		selected_plot_id = available[0]
		return
	for plot_id: String in StepCityPlotCatalog.get_plot_ids():
		if not game_state.expansion.is_plot_unlocked(plot_id):
			selected_plot_id = plot_id
			return
	selected_plot_id = StepCityPlotCatalog.STARTER_PLOTS[0]

func _select_plot(plot_id: String) -> void:
	selected_plot_id = plot_id
	_refresh_selected_plot()
	if _content_host is ScrollContainer:
		_content_host.scroll_vertical = maxi(0, int(_content_host.get_v_scroll_bar().max_value) - 390)

func _begin_route(plot_id: String, route_id: String) -> void:
	var result := game_state.begin_plot_route(plot_id, route_id)
	if not bool(result.get("ok", false)):
		toast_requested.emit(String(result.get("message", "That route is not ready yet.")))
		_refresh()
		return
	match String(result.get("action", "")):
		"plot_unlocked":
			var name := String(StepCityPlotCatalog.get_plot(plot_id).get("name", "Parcel"))
			toast_requested.emit("%s is now part of your town!" % name)
			plot_unlocked.emit(plot_id)
		"survey_started":
			toast_requested.emit("Survey started. You can wait or finish it with Strides.")
		"restoration_started":
			toast_requested.emit("Restoration plan started. Complete its three jobs.")
	_refresh()

func _claim_survey(plot_id: String) -> void:
	var result := game_state.claim_plot_survey(plot_id)
	_handle_unlock_result(plot_id, result, "The survey is still in progress.")

func _rush_survey(plot_id: String) -> void:
	var result := game_state.rush_plot_survey(plot_id)
	_handle_unlock_result(plot_id, result, "You need more Strides to finish now.")

func _cancel_survey(plot_id: String) -> void:
	var result := game_state.expansion.cancel_survey(plot_id)
	if bool(result.get("ok", false)):
		game_state.save_game()
		toast_requested.emit("Survey cancelled. Half of its land supplies were returned.")
	else:
		toast_requested.emit(String(result.get("message", "The survey could not be cancelled.")))
	_refresh()

func _start_restoration_stage(plot_id: String) -> void:
	var result := game_state.start_restoration_job(plot_id)
	if bool(result.get("ok", false)):
		toast_requested.emit("Restoration crew started the next job.")
	else:
		toast_requested.emit(String(result.get("message", "You are missing supplies for this job.")))
	_refresh()

func _claim_restoration_stage(plot_id: String) -> void:
	var result := game_state.claim_restoration_job(plot_id)
	if bool(result.get("ok", false)):
		toast_requested.emit("Restoration job complete!")
	else:
		toast_requested.emit(String(result.get("message", "The crew is still working.")))
	_refresh()

func _rush_restoration_stage(plot_id: String) -> void:
	var result := game_state.rush_restoration_job(plot_id)
	if bool(result.get("ok", false)):
		toast_requested.emit("Job finished with movement energy!")
	else:
		toast_requested.emit(String(result.get("message", "You need more Strides.")))
	_refresh()

func _claim_restored(plot_id: String) -> void:
	var result := game_state.claim_restored_plot(plot_id)
	_handle_unlock_result(plot_id, result, "Complete all restoration jobs first.")

func _handle_unlock_result(plot_id: String, result: Dictionary, fallback: String) -> void:
	if bool(result.get("ok", false)):
		var name := String(StepCityPlotCatalog.get_plot(plot_id).get("name", "Parcel"))
		toast_requested.emit("%s is now part of your town!" % name)
		plot_unlocked.emit(plot_id)
	else:
		toast_requested.emit(String(result.get("message", fallback)))
	_refresh()

func _combine_deed() -> void:
	var result := game_state.combine_permit_fragments(1)
	if bool(result.get("ok", false)):
		toast_requested.emit("Three Permit Pieces became one Land Deed!")
	else:
		toast_requested.emit(String(result.get("message", "Collect three Permit Pieces first.")))
	_refresh()

func _open_supply_market() -> void:
	var market := MARKET_SCREEN.new()
	market.configure(game_state)
	market.closed.connect(_refresh)
	market.toast_requested.connect(toast_requested.emit)
	market.purchase_completed.connect(func(_offer_id: String) -> void: _refresh())
	add_child(market)

func _start_timer() -> void:
	_timer = Timer.new()
	_timer.wait_time = 0.5
	_timer.autostart = true
	_timer.timeout.connect(_on_timer)
	add_child(_timer)

func _on_timer() -> void:
	var current_second := int(Time.get_unix_time_from_system())
	if current_second == _last_timer_second:
		return
	_last_timer_second = current_second
	if game_state == null:
		return
	var events := game_state.collect_ready_expansion_timers(current_second)
	if not events.is_empty():
		for event: Dictionary in events:
			if String(event.get("type", "")) == "survey_ready":
				toast_requested.emit("A land survey is ready to claim!")
	_refresh_selected_plot()
	_refresh_map_buttons()

func _update_selected_badge(view: Dictionary) -> void:
	for node: Node in _find_nodes_with_meta(_selected_plot_body, "selected_plot_badge"):
		var glyphs := _find_glyphs(node)
		for glyph: StepCityGameGlyph in glyphs:
			glyph.icon_id = String(view.get("feature_icon", "map"))
		var biome: Dictionary = view.get("biome_view", {})
		var accent := Color(String(biome.get("ground", "#68B65D")))
		if node is PanelContainer:
			node.add_theme_stylebox_override("panel", StepCityMobileUI.panel(accent, 18, accent.lightened(0.18), 1, 3, Vector2(0, 2)))

func _state_description(view: Dictionary) -> String:
	match String(view.get("state", "unknown")):
		"unlocked": return "Restored and ready to build"
		"available": return "Choose one of several unlock routes"
		"level_locked": return "Unlocks at town level %d" % int(view.get("required_level", 1))
		"map_locked": return "Restore adjacent land first"
		"surveying": return "Boundary survey in progress"
		"survey_ready": return "Survey complete — ready to claim"
		"restoring": return "Land restoration in progress"
		"restoration_ready": return "Restoration complete — ready to claim"
	return "Parcel details"

func _short_plot_name(value: String) -> String:
	var words := value.split(" ")
	if words.size() <= 1:
		return value
	if value.length() <= 13:
		return value
	return String(words[0])

func _selected_dynamic_container() -> VBoxContainer:
	if _selected_plot_body == null:
		return null
	for child: Node in _selected_plot_body.get_children():
		if child.has_meta("selected_plot_dynamic") and child is VBoxContainer:
			return child
	return null

func _find_nodes_with_meta(root: Node, meta_key: String) -> Array[Node]:
	var result: Array[Node] = []
	if root.has_meta(meta_key):
		result.append(root)
	for child: Node in root.get_children():
		result.append_array(_find_nodes_with_meta(child, meta_key))
	return result

func _find_glyphs(root: Node) -> Array[StepCityGameGlyph]:
	var result: Array[StepCityGameGlyph] = []
	if root is StepCityGameGlyph:
		result.append(root)
	for child: Node in root.get_children():
		result.append_array(_find_glyphs(child))
	return result

func _clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _close() -> void:
	closed.emit()
	queue_free()
