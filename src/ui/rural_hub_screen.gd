class_name StepCityRuralHubScreen
extends Control

## A complete mobile farm dashboard for the rural economy. The screen keeps
## presentation logic separate from the authoritative systems in StepCityState,
## which makes every action persistent, testable, and safe to call repeatedly.

signal build_requested(catalog_id: String)
signal toast_requested(message: String)

const TAB_DEFINITIONS: Array[Dictionary] = [
	{"id": "home", "label": "Farm", "icon": "home", "color": "#66B95C"},
	{"id": "fields", "label": "Fields", "icon": "wheat", "color": "#E8AC3E"},
	{"id": "makers", "label": "Makers", "icon": "gear", "color": "#9277D9"},
	{"id": "animals", "label": "Animals", "icon": "heart", "color": "#EE7A83"},
	{"id": "orders", "label": "Orders", "icon": "clipboard", "color": "#5EBCE1"},
	{"id": "market", "label": "Market", "icon": "stall", "color": "#D08B4F"},
	{"id": "contracts", "label": "Stories", "icon": "gift", "color": "#6E9CC8"},
	{"id": "book", "label": "Book", "icon": "star", "color": "#C879AE"},
	{"id": "barn", "label": "Barn", "icon": "crate", "color": "#D08B4F"},
	{"id": "fair", "label": "Fair", "icon": "star", "color": "#ED7397"},
	{"id": "goals", "label": "Goals", "icon": "goals", "color": "#67C7A4"}
]

const FARM_BUILD_SHORTCUTS: Array[Dictionary] = [
	{"id": "farm_plot", "label": "Crop Field", "icon": "wheat", "color": "#E5AC42"},
	{"id": "feed_mill", "label": "Feed Mill", "icon": "gear", "color": "#D39D4A"},
	{"id": "chicken_coop", "label": "Chicken Coop", "icon": "heart", "color": "#EB8B71"},
	{"id": "windmill", "label": "Windmill", "icon": "wind", "color": "#71B9D0"},
	{"id": "cow_pasture", "label": "Cow Pasture", "icon": "flower", "color": "#75B865"},
	{"id": "dairy", "label": "Dairy", "icon": "water", "color": "#67AFCB"}
]

var game_state: StepCityState
var active_tab := "home"
var root_layout: VBoxContainer
var tab_row: HBoxContainer
var content_scroll: ScrollContainer
var content: VBoxContainer
var farm_level_label: Label
var farm_xp_bar: ProgressBar
var barn_label: Label
var weather_label: Label
var refresh_timer: Timer
var _last_render_second := -1

func configure(state: StepCityState) -> void:
	game_state = state
	if game_state != null and not game_state.changed.is_connected(_on_game_state_changed):
		game_state.changed.connect(_on_game_state_changed)
	if is_inside_tree():
		_rebuild_shell()

func _ready() -> void:
	set_process(true)
	_rebuild_shell()

func _exit_tree() -> void:
	if game_state != null and game_state.changed.is_connected(_on_game_state_changed):
		game_state.changed.disconnect(_on_game_state_changed)

func _process(_delta: float) -> void:
	if game_state == null or content == null:
		return
	var current_second := int(Time.get_unix_time_from_system())
	if current_second == _last_render_second or current_second % 5 != 0:
		return
	_last_render_second = current_second
	game_state.collect_ready_rural_timers(current_second)
	_render_active_tab()

func _rebuild_shell() -> void:
	_clear_children(self)
	if game_state == null:
		add_child(StepCityMobileUI.empty_state("Farm unavailable", "The saved game is still loading.", "clock", StepCityMobileUI.SKY))
		return
	root_layout = VBoxContainer.new()
	root_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_layout.add_theme_constant_override("separation", 7)
	add_child(root_layout)
	root_layout.add_child(_build_farm_header())
	root_layout.add_child(_build_tab_strip())
	content_scroll = ScrollContainer.new()
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_layout.add_child(content_scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	var content_margin := StepCityMobileUI.margin_container(8, 3, 8, 12)
	content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.add_child(content)
	content_scroll.add_child(content_margin)
	_render_active_tab()

func _build_farm_header() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 78
	panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#F7F5D8"), 22, Color("#E6CF74"), 1, 5, Vector2(0, 3)))
	var margin := StepCityMobileUI.margin_container(10, 8, 10, 8)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	margin.add_child(row)
	row.add_child(StepCityMobileUI.icon_badge("wheat", Color("#E4A83A"), 48))
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", 1)
	farm_level_label = Label.new()
	farm_level_label.add_theme_font_size_override("font_size", 18)
	farm_level_label.add_theme_color_override("font_color", StepCityMobileUI.INK)
	identity.add_child(farm_level_label)
	farm_xp_bar = StepCityMobileUI.progress_bar(0.0, StepCityMobileUI.GREEN, 10)
	identity.add_child(farm_xp_bar)
	weather_label = Label.new()
	weather_label.add_theme_font_size_override("font_size", 10)
	weather_label.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	weather_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identity.add_child(weather_label)
	row.add_child(identity)
	var barn_chip := VBoxContainer.new()
	barn_chip.alignment = BoxContainer.ALIGNMENT_CENTER
	var barn_icon := StepCityMobileUI.icon_badge("crate", Color("#C8864E"), 34)
	barn_chip.add_child(barn_icon)
	barn_label = Label.new()
	barn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	barn_label.add_theme_font_size_override("font_size", 10)
	barn_label.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	barn_chip.add_child(barn_label)
	row.add_child(barn_chip)
	_refresh_header()
	return panel

func _build_tab_strip() -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 58
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 5)
	tab_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(tab_row)
	for definition: Dictionary in TAB_DEFINITIONS:
		var tab_id := String(definition["id"])
		var button := Button.new()
		button.text = String(definition["label"])
		button.custom_minimum_size = Vector2(74, 48)
		button.tooltip_text = "Open %s" % String(definition["label"])
		var accent := Color(String(definition["color"]))
		if tab_id == active_tab:
			StepCityMobileUI.apply_button_styles(button, accent, 17, accent.lightened(0.14))
		else:
			StepCityMobileUI.apply_secondary_button(button, accent)
		button.pressed.connect(_select_tab.bind(tab_id))
		tab_row.add_child(button)
	return scroll

func _select_tab(tab_id: String) -> void:
	if active_tab == tab_id:
		return
	active_tab = tab_id
	_rebuild_shell()

func _render_active_tab() -> void:
	if content == null or game_state == null:
		return
	_clear_children(content)
	_refresh_header()
	match active_tab:
		"fields": _render_fields()
		"makers": _render_makers()
		"animals": _render_animals()
		"orders": _render_orders()
		"market": _render_market()
		"contracts": _render_contracts()
		"book": _render_collection_book()
		"barn": _render_barn()
		"fair": _render_fair()
		"goals": _render_goals()
		_: _render_home()

func _render_home() -> void:
	var summary := game_state.get_rural_summary()
	var weather: Dictionary = Dictionary(summary.get("weather", {})).get("weather", {})
	var weather_color := Color(String(weather.get("color", "#79BFCF")))
	content.add_child(_section_header("Good morning, farmer!", String(weather.get("description", "Your valley is ready for another productive day.")), String(weather.get("icon", "sun")), weather_color))

	var readiness := HFlowContainer.new()
	readiness.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	readiness.add_theme_constant_override("h_separation", 6)
	readiness.add_theme_constant_override("v_separation", 6)
	var fields: Dictionary = summary.get("fields", {})
	var workshops: Dictionary = summary.get("workshops", {})
	var animals: Dictionary = summary.get("animals", {})
	var orders: Dictionary = summary.get("deliveries", {})
	readiness.add_child(_stat_tile("Ready crops", str(int(fields.get("ready", 0))), "wheat", StepCityMobileUI.GOLD, _select_tab.bind("fields")))
	readiness.add_child(_stat_tile("Maker goods", str(int(workshops.get("ready", 0))), "gear", StepCityMobileUI.VIOLET, _select_tab.bind("makers")))
	readiness.add_child(_stat_tile("Animal goods", str(int(animals.get("ready", 0))), "heart", Color("#E87980"), _select_tab.bind("animals")))
	readiness.add_child(_stat_tile("Orders ready", str(int(orders.get("fulfillable", 0))), "clipboard", StepCityMobileUI.SKY, _select_tab.bind("orders")))
	content.add_child(readiness)

	if int(fields.get("ready", 0)) > 0 or int(workshops.get("ready", 0)) > 0:
		var quick_card := _card(Color("#FFF8D8"), Color("#EAC75D"))
		var quick_layout := _card_layout(quick_card)
		quick_layout.add_child(_section_header("Ready to collect", "Gather finished crops and products before starting the next batch.", "sparkle", StepCityMobileUI.GOLD))
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		if int(fields.get("ready", 0)) > 0:
			actions.add_child(_action_button("Harvest all", StepCityMobileUI.GREEN, _harvest_all, true))
		if int(workshops.get("ready", 0)) > 0:
			actions.add_child(_action_button("Open makers", StepCityMobileUI.VIOLET, _select_tab.bind("makers"), true))
		quick_layout.add_child(actions)
		content.add_child(quick_card)

	content.add_child(_section_header("Grow your farm", "Buildings placed in the city become playable fields, machines, and habitats here.", "hammer", StepCityMobileUI.GREEN))
	var build_flow := HFlowContainer.new()
	build_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_flow.add_theme_constant_override("h_separation", 7)
	build_flow.add_theme_constant_override("v_separation", 7)
	for shortcut: Dictionary in FARM_BUILD_SHORTCUTS:
		var building_id := String(shortcut["id"])
		var building_definition := StepCityRuralCatalog.get_farm_building(building_id)
		var required_level := int(building_definition.get("required_level", 1))
		var locked := game_state.get_rural_level() < required_level
		build_flow.add_child(_build_shortcut(shortcut, locked, required_level))
	content.add_child(build_flow)

	_render_layout_compact(summary.get("layout", {}))
	_render_weather_compact(summary.get("weather", {}))
	_render_daily_chores(2)

func _render_fields() -> void:
	var fields := game_state.farm_fields.get_fields()
	content.add_child(_section_header("Crop fields", "Plant, water, fertilize, and harvest. Each physical field runs independently.", "wheat", StepCityMobileUI.GOLD))
	var crop_ids := StepCityRuralCatalog.crop_ids_for_level(game_state.get_rural_level())
	if fields.is_empty():
		var empty := _card(Color("#FFF9E4"), Color("#E7C86F"))
		var empty_layout := _card_layout(empty)
		empty_layout.add_child(StepCityMobileUI.empty_state("Your first field is waiting", "Place a Crop Field on an unlocked city parcel, then return here to sow wheat.", "wheat", StepCityMobileUI.GOLD))
		empty_layout.add_child(_action_button("Place a Crop Field", StepCityMobileUI.GREEN, _request_build.bind("farm_plot"), false))
		content.add_child(empty)
		return
	var batch := HBoxContainer.new()
	batch.add_theme_constant_override("separation", 6)
	batch.add_child(_action_button("Plant all wheat", StepCityMobileUI.GOLD, _plant_all.bind("wheat"), true))
	batch.add_child(_action_button("Harvest all ready", StepCityMobileUI.GREEN, _harvest_all, true))
	content.add_child(batch)
	for field: Dictionary in fields:
		content.add_child(_field_card(field, crop_ids))
	content.add_child(_action_button("Add another Crop Field", StepCityMobileUI.GREEN, _request_build.bind("farm_plot"), false))

func _field_card(field: Dictionary, crop_ids: Array[String]) -> Control:
	var state := String(field.get("state", "empty"))
	var accent := StepCityMobileUI.GOLD
	if state == "ready": accent = StepCityMobileUI.GREEN
	elif state == "growing": accent = StepCityMobileUI.SKY
	var card := _card(Color("#FFFDF2"), Color(accent, 0.55))
	var layout := _card_layout(card)
	var crop: Dictionary = field.get("crop", {})
	var title := "Open Crop Field" if crop.is_empty() else String(crop.get("name", "Growing crop"))
	var status := "Ready to plant"
	if state == "growing": status = "%s remaining" % _format_duration(int(field.get("remaining_seconds", 0)))
	elif state == "ready": status = "%d ready to harvest" % int(field.get("projected_yield", 0))
	layout.add_child(_section_header(title, "Level %d · %s" % [int(field.get("level", 1)), status], String(crop.get("icon", "wheat")), accent))
	if state == "growing":
		layout.add_child(StepCityMobileUI.progress_bar(float(field.get("progress", 0.0)), accent, 12))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	var field_id := String(field.get("id", ""))
	match state:
		"empty":
			var first_crop := crop_ids[0] if not crop_ids.is_empty() else "wheat"
			actions.add_child(_action_button("Plant %s" % String(StepCityRuralCatalog.get_crop(first_crop).get("short_name", first_crop.capitalize())), StepCityMobileUI.GOLD, _plant.bind(field_id, first_crop), true))
			actions.add_child(_action_button("Upgrade", StepCityMobileUI.SKY, _upgrade_field.bind(field_id), true))
		"growing":
			var watered := bool(field.get("watered", false))
			var water := _action_button("Watered" if watered else "Water", StepCityMobileUI.SKY, _water.bind(field_id), true)
			water.disabled = watered
			actions.add_child(water)
			actions.add_child(_action_button("Rush %d" % int(field.get("rush_stride_cost", 0)), StepCityMobileUI.CORAL, _rush_field.bind(field_id), true))
		"ready":
			actions.add_child(_action_button("Harvest", StepCityMobileUI.GREEN, _harvest.bind(field_id), true))
	layout.add_child(actions)
	if state == "empty" and crop_ids.size() > 1:
		var crops := HFlowContainer.new()
		crops.add_theme_constant_override("h_separation", 5)
		crops.add_theme_constant_override("v_separation", 5)
		for index in mini(crop_ids.size(), 7):
			var crop_id := crop_ids[index]
			var definition := StepCityRuralCatalog.get_crop(crop_id)
			var crop_button := Button.new()
			crop_button.text = "%s · %d" % [String(definition.get("short_name", crop_id.capitalize())), int(definition.get("seed_cost", 0))]
			crop_button.tooltip_text = "%s · %s · base yield %d" % [String(definition.get("name", crop_id)), _format_duration(int(definition.get("grow_seconds", 0))), int(definition.get("base_yield", 1))]
			crop_button.custom_minimum_size = Vector2(105, 38)
			StepCityMobileUI.apply_secondary_button(crop_button, Color(String(definition.get("color", "#E5B84A"))))
			crop_button.pressed.connect(_plant.bind(field_id, crop_id))
			crops.add_child(crop_button)
		layout.add_child(crops)
	return card

func _render_makers() -> void:
	var machines := game_state.rural_workshops.get_machines()
	content.add_child(_section_header("Production makers", "Turn field and animal goods into higher-value recipes. Ingredients are reserved when queued.", "gear", StepCityMobileUI.VIOLET))
	if machines.is_empty():
		var empty := _card(Color("#F6F1FF"), Color("#B7A6E2"))
		var layout := _card_layout(empty)
		layout.add_child(StepCityMobileUI.empty_state("Build a production chain", "Start with the Feed Mill, then add the Windmill and Bakery as the farm grows.", "gear", StepCityMobileUI.VIOLET))
		layout.add_child(_action_button("Place Feed Mill", StepCityMobileUI.VIOLET, _request_build.bind("feed_mill"), false))
		content.add_child(empty)
		return
	for machine: Dictionary in machines:
		content.add_child(_machine_card(machine))
	content.add_child(_action_button("Place another maker", StepCityMobileUI.VIOLET, _request_build.bind("feed_mill"), false))

func _machine_card(machine: Dictionary) -> Control:
	var catalog_id := String(machine.get("catalog_id", ""))
	var building := BuildingCatalog.get_item(catalog_id)
	var card := _card(Color("#FBF8FF"), Color("#BBAEE0"))
	var layout := _card_layout(card)
	layout.add_child(_section_header(String(building.get("name", catalog_id.capitalize())), "%d/%d queue · %d active · %d ready" % [int(machine.get("queue_count", 0)), int(machine.get("queue_limit", 0)), int(machine.get("active_count", 0)), int(machine.get("ready_count", 0))], "gear", StepCityMobileUI.VIOLET))
	var machine_id := String(machine.get("id", ""))
	for job: Dictionary in machine.get("jobs", []):
		layout.add_child(_job_row(job))
	var recipe_ids: Array[String] = []
	for value: Variant in machine.get("recipes", []): recipe_ids.append(String(value))
	if not recipe_ids.is_empty():
		var label := _small_label("QUEUE A RECIPE", StepCityMobileUI.INK_SOFT)
		layout.add_child(label)
		var recipes := HFlowContainer.new()
		recipes.add_theme_constant_override("h_separation", 5)
		recipes.add_theme_constant_override("v_separation", 5)
		for recipe_id: String in recipe_ids:
			var recipe := StepCityRuralCatalog.get_recipe(recipe_id)
			var evaluation := game_state.rural_workshops.evaluate_queue(machine_id, recipe_id, game_state.get_rural_level(), game_state.rural_inventory)
			var recipe_button := Button.new()
			recipe_button.text = String(recipe.get("name", recipe_id.capitalize()))
			recipe_button.custom_minimum_size = Vector2(130, 40)
			recipe_button.tooltip_text = "%s · needs %s" % [_format_duration(int(recipe.get("duration", 0))), _items_text(recipe.get("inputs", {}))]
			recipe_button.disabled = not bool(evaluation.get("ok", false))
			StepCityMobileUI.apply_secondary_button(recipe_button, StepCityMobileUI.VIOLET)
			recipe_button.pressed.connect(_queue_recipe.bind(machine_id, recipe_id))
			recipes.add_child(recipe_button)
		layout.add_child(recipes)
	return card

func _job_row(job: Dictionary) -> Control:
	var row_panel := PanelContainer.new()
	row_panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#F0EBF8"), 13, Color("#D8CBEA"), 1, 0))
	var margin := StepCityMobileUI.margin_container(8, 6, 8, 6)
	row_panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	margin.add_child(row)
	var recipe: Dictionary = job.get("recipe", {})
	row.add_child(StepCityMobileUI.icon_badge(String(recipe.get("icon", "gear")), StepCityMobileUI.VIOLET, 34))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := Label.new()
	name.text = String(recipe.get("name", "Farm good"))
	name.add_theme_font_size_override("font_size", 13)
	text.add_child(name)
	var status := String(job.get("status", "waiting"))
	var detail := status.capitalize()
	if status == "active": detail = "%s remaining" % _format_duration(int(job.get("remaining_seconds", 0)))
	text.add_child(_small_label(detail, StepCityMobileUI.INK_SOFT))
	if status == "active": text.add_child(StepCityMobileUI.progress_bar(float(job.get("progress", 0.0)), StepCityMobileUI.VIOLET, 7))
	row.add_child(text)
	var job_id := String(job.get("id", ""))
	if status == "ready":
		row.add_child(_action_button("Collect", StepCityMobileUI.GREEN, _collect_job.bind(job_id), false))
	elif status == "active":
		row.add_child(_action_button("Rush %d" % int(job.get("rush_stride_cost", 0)), StepCityMobileUI.CORAL, _rush_job.bind(job_id), false))
	return row_panel

func _render_animals() -> void:
	var habitats := game_state.rural_animals.get_habitats()
	content.add_child(_section_header("Happy animals", "Purchase animals, make feed, and collect products. A daily pet raises affection.", "heart", Color("#E87980")))
	if habitats.is_empty():
		var empty := _card(Color("#FFF3F0"), Color("#EAB0A1"))
		var layout := _card_layout(empty)
		layout.add_child(StepCityMobileUI.empty_state("Make room for chickens", "Place a Chicken Coop, add hens, and produce chicken feed in the Feed Mill.", "heart", Color("#E87980")))
		layout.add_child(_action_button("Place Chicken Coop", Color("#E87980"), _request_build.bind("chicken_coop"), false))
		content.add_child(empty)
		return
	for habitat: Dictionary in habitats:
		content.add_child(_habitat_card(habitat))

func _habitat_card(habitat: Dictionary) -> Control:
	var animal: Dictionary = habitat.get("animal", {})
	var accent := Color(String(animal.get("color", "#E58B77")))
	var card := _card(Color("#FFF8F2"), Color(accent, 0.5))
	var layout := _card_layout(card)
	var count := int(habitat.get("animal_count", 0))
	var capacity := int(habitat.get("capacity", 0))
	var state := String(habitat.get("state", "hungry"))
	var subtitle := "%d/%d %s · %s" % [count, capacity, String(animal.get("plural", "animals")), state.capitalize()]
	if state == "producing": subtitle += " · %s" % _format_duration(int(habitat.get("remaining_seconds", 0)))
	layout.add_child(_section_header(String(animal.get("name", "Farm animal")), subtitle, String(animal.get("icon", "heart")), accent))
	if state == "producing": layout.add_child(StepCityMobileUI.progress_bar(float(habitat.get("progress", 0.0)), accent, 11))
	if count > 0:
		layout.add_child(_small_label("Next collection: %s · Feed: %s" % [_items_text(habitat.get("products", {})), _items_text(habitat.get("feed", {}))], StepCityMobileUI.INK_SOFT))
	var habitat_id := String(habitat.get("id", ""))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	if int(habitat.get("available_slots", 0)) > 0:
		actions.add_child(_action_button("Add animal", accent, _purchase_animal.bind(habitat_id), true))
	if count > 0 and state == "hungry": actions.add_child(_action_button("Feed", StepCityMobileUI.GREEN, _feed_animals.bind(habitat_id), true))
	if count > 0 and state == "ready": actions.add_child(_action_button("Collect", StepCityMobileUI.GREEN, _collect_animals.bind(habitat_id), true))
	if count > 0 and state == "producing": actions.add_child(_action_button("Rush %d" % int(habitat.get("rush_stride_cost", 0)), StepCityMobileUI.CORAL, _rush_animals.bind(habitat_id), true))
	if count > 0: actions.add_child(_action_button("Pet", Color("#E87980"), _pet_animals.bind(habitat_id), true))
	layout.add_child(actions)
	return card

func _render_orders() -> void:
	var summary := game_state.deliveries.get_summary(game_state.rural_inventory)
	content.add_child(_section_header("Town delivery board", "%d ready now · %d-day streak · movement bonus %d%%" % [int(summary.get("fulfillable", 0)), int(summary.get("delivery_streak", 0)), int(round((game_state.deliveries.movement_reward_multiplier(game_state.expansion.weekly_steps) - 1.0) * 100.0))], "clipboard", StepCityMobileUI.SKY))
	var bonus: Dictionary = summary.get("daily_bonus", {})
	var bonus_card := _card(Color("#EEF9FC"), Color("#A2D8E8"))
	var bonus_layout := _card_layout(bonus_card)
	bonus_layout.add_child(_section_header("Daily truck bonus", "%d/%d deliveries · earn Coins, Strides, and a Permit Fragment" % [int(bonus.get("current", 0)), int(bonus.get("target", 4))], "gift", StepCityMobileUI.SKY))
	bonus_layout.add_child(StepCityMobileUI.progress_bar(float(int(bonus.get("current", 0))) / float(maxi(1, int(bonus.get("target", 4)))), StepCityMobileUI.SKY, 10))
	if bool(bonus.get("ready", false)): bonus_layout.add_child(_action_button("Claim daily bonus", StepCityMobileUI.SKY, _claim_delivery_bonus, false))
	content.add_child(bonus_card)
	for order: Dictionary in game_state.deliveries.get_orders(game_state.rural_inventory):
		content.add_child(_order_card(order))

func _order_card(order: Dictionary) -> Control:
	var fulfillable := bool(order.get("fulfillable", false))
	var accent := StepCityMobileUI.GREEN if fulfillable else StepCityMobileUI.SKY
	var card := _card(Color("#F8FCFD"), Color(accent, 0.48))
	var layout := _card_layout(card)
	var reward: Dictionary = order.get("reward", {})
	layout.add_child(_section_header(String(order.get("name", "Town order")), "%s · %d Coins · %d farm XP" % [String(order.get("character", "Valley resident")), int(reward.get("coins", 0)), int(reward.get("farm_xp", 0))], String(order.get("icon", "clipboard")), accent))
	var goods := HFlowContainer.new()
	goods.add_theme_constant_override("h_separation", 5)
	goods.add_theme_constant_override("v_separation", 5)
	for item: Dictionary in order.get("item_views", []):
		var enough := bool(item.get("enough", false))
		goods.add_child(StepCityMobileUI.pill("%s %d/%d" % [String(item.get("name", "Good")), int(item.get("owned", 0)), int(item.get("player_required", item.get("required", 0)))], StepCityMobileUI.GREEN if enough else StepCityMobileUI.CORAL, String(item.get("icon", "crate")), enough))
	layout.add_child(goods)
	var order_id := String(order.get("id", ""))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	var send := _action_button("Send truck", StepCityMobileUI.GREEN, _complete_order.bind(order_id), true)
	send.disabled = not fulfillable
	actions.add_child(send)
	actions.add_child(_action_button("Pinned" if bool(order.get("pinned", false)) else "Pin", StepCityMobileUI.GOLD, _pin_order.bind(order_id), true))
	if not bool(order.get("help_requested", false)):
		actions.add_child(_action_button("Ask help", StepCityMobileUI.SKY, _request_order_help.bind(order_id), true))
	else:
		actions.add_child(_action_button("Help asked", StepCityMobileUI.SKY, Callable(), true))
	var replace := _action_button("Replace", StepCityMobileUI.CORAL, _replace_order.bind(order_id), true)
	replace.tooltip_text = "%d Coins until free refresh" % int(order.get("replace_coin_cost", 0))
	actions.add_child(replace)
	layout.add_child(actions)
	return card

func _render_market() -> void:
	var summary := game_state.roadside_shop.get_summary()
	content.add_child(_section_header("Roadside market", "%d open crates · %d reputation · %d lifetime sales" % [int(summary.get("open_slots", 0)), int(summary.get("reputation", 0)), int(summary.get("lifetime_sold", 0))], "stall", Color("#C8864E")))
	var collectible := int(summary.get("collectible_coins", 0))
	if collectible > 0:
		var proceeds := _card(Color("#FFF4CE"), Color("#E7C45C"))
		var proceeds_layout := _card_layout(proceeds)
		proceeds_layout.add_child(_section_header("Market proceeds are ready", "%d Coins are waiting in sold crates." % collectible, "coins", StepCityMobileUI.GOLD))
		proceeds_layout.add_child(_action_button("Collect all %d Coins" % collectible, StepCityMobileUI.GOLD, _collect_all_market, false))
		content.add_child(proceeds)
	var slots := game_state.roadside_shop.get_slots()
	for slot: Dictionary in slots:
		if bool(slot.get("empty", false)):
			content.add_child(_empty_market_slot(int(slot.get("slot", 0))))
		else:
			content.add_child(_market_listing_card(slot))
	var upgrade := game_state.roadside_shop.evaluate_upgrade(game_state.coins, game_state.strides)
	var upgrade_button := _action_button("Upgrade market crates", Color("#C8864E"), _upgrade_market, false)
	upgrade_button.disabled = String(upgrade.get("reason", "")) == "max_level"
	upgrade_button.tooltip_text = String(upgrade.get("message", "Add two more roadside crates."))
	content.add_child(upgrade_button)

func _empty_market_slot(slot: int) -> Control:
	var card := _card(Color("#FFF9F0"), Color("#DDB88F"), 16, 1)
	var layout := _card_layout(card, 8)
	layout.add_child(_section_header("Open market crate %d" % (slot + 1), "Choose stocked goods. Visitors pay the suggested roadside price.", "plus", Color("#C8864E")))
	var goods := HFlowContainer.new()
	goods.add_theme_constant_override("h_separation", 5)
	goods.add_theme_constant_override("v_separation", 5)
	var displayed := 0
	for item: Dictionary in game_state.rural_inventory.get_items():
		var available := int(item.get("available", 0))
		if available <= 0 or displayed >= 6:
			continue
		var quantity := mini(3, available)
		var unit_price := game_state.roadside_shop.suggested_unit_price(String(item.get("id", "")))
		var button := Button.new()
		button.text = "%d %s · %d C" % [quantity, String(item.get("name", "Good")), quantity * unit_price]
		button.custom_minimum_size = Vector2(140, 40)
		StepCityMobileUI.apply_secondary_button(button, Color(String(item.get("color", "#C8864E"))))
		button.pressed.connect(_list_market.bind(slot, String(item.get("id", "")), quantity))
		goods.add_child(button)
		displayed += 1
	if displayed == 0:
		layout.add_child(_small_label("Harvest or collect goods before stocking this crate.", StepCityMobileUI.INK_SOFT))
	else:
		layout.add_child(goods)
	return card

func _market_listing_card(listing: Dictionary) -> Control:
	var good: Dictionary = listing.get("good", {})
	var accent := Color(String(good.get("color", "#C8864E")))
	var status := String(listing.get("status", "listed"))
	if status == "sold": accent = StepCityMobileUI.GREEN
	elif status == "expired": accent = StepCityMobileUI.CORAL
	var card := _card(Color("#FFFCF5"), Color(accent, 0.5), 16, 1)
	var layout := _card_layout(card, 8)
	var subtitle := "%d × %s · %d Coins" % [int(listing.get("quantity", 0)), String(good.get("name", "Farm good")), int(listing.get("total_price", 0))]
	match status:
		"listed": subtitle += " · visitor in %s" % _format_duration(int(listing.get("remaining_seconds", 0)))
		"sold": subtitle += " · sold to %s" % String(listing.get("buyer_name", "a visitor"))
		"expired": subtitle += " · return goods to barn"
	layout.add_child(_section_header("Market crate %d" % (int(listing.get("slot", 0)) + 1), subtitle, String(good.get("icon", "crate")), accent))
	if status == "listed":
		var demand := float(listing.get("demand", 1.0))
		layout.add_child(StepCityMobileUI.progress_bar(clampf(demand / 1.35, 0.0, 1.0), accent, 8))
		layout.add_child(_small_label("%s demand · expected buyer: %s, %s" % ["High" if demand >= 0.95 else ("Fair" if demand >= 0.65 else "Low"), String(listing.get("buyer_name", "Visitor")), String(listing.get("buyer_title", "Valley resident"))], StepCityMobileUI.INK_SOFT))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	var listing_id := String(listing.get("id", ""))
	match status:
		"listed":
			actions.add_child(_action_button("Advertise %d S" % int(listing.get("advertise_stride_cost", 2)), StepCityMobileUI.SKY, _advertise_market.bind(listing_id), true))
			actions.add_child(_action_button("Cancel", StepCityMobileUI.CORAL, _cancel_market.bind(listing_id), true))
		"sold": actions.add_child(_action_button("Collect %d Coins" % int(listing.get("total_price", 0)), StepCityMobileUI.GREEN, _collect_market.bind(listing_id), true))
		"expired": actions.add_child(_action_button("Return to barn", StepCityMobileUI.CORAL, _recover_market.bind(listing_id), true))
	layout.add_child(actions)
	return card

func _render_contracts() -> void:
	var metrics := game_state.rural_progression.lifetime_metrics
	var summary := game_state.farm_contracts.get_summary(metrics)
	content.add_child(_section_header("Valley stories", "%d active · %d stage rewards ready · %d stories completed" % [int(summary.get("active", 0)), int(summary.get("ready", 0)), int(summary.get("lifetime_completed", 0))], "gift", Color("#6E9CC8")))
	var intro := _card(Color("#EDF6FC"), Color("#AFCEE5"), 16, 1)
	var intro_layout := _card_layout(intro, 8)
	intro_layout.add_child(_small_label("Stories are multi-stage contracts from valley residents. Accept one, complete the current activity, and claim each stage before moving on.", StepCityMobileUI.INK_SOFT))
	content.add_child(intro)
	for contract: Dictionary in game_state.farm_contracts.get_contracts(metrics):
		content.add_child(_contract_card(contract))

func _contract_card(contract: Dictionary) -> Control:
	var status := String(contract.get("status", "offered"))
	var accent := Color("#6E9CC8")
	if status == "active": accent = StepCityMobileUI.VIOLET
	elif status == "completed": accent = StepCityMobileUI.GREEN
	var card := _card(Color("#F7FAFD"), Color(accent, 0.48), 18, 1)
	var layout := _card_layout(card)
	var subtitle := "%s · %s" % [String(contract.get("character", "Valley resident")), status.capitalize()]
	layout.add_child(_section_header(String(contract.get("name", "Farm story")), subtitle, String(contract.get("icon", "gift")), accent))
	layout.add_child(_small_label(String(contract.get("description", "Help with a valley project.")), StepCityMobileUI.INK_SOFT))
	var contract_id := String(contract.get("id", ""))
	match status:
		"offered":
			var first_stage: Dictionary = Array(contract.get("stages", []))[0] if not Array(contract.get("stages", [])).is_empty() else {}
			layout.add_child(_small_label("First: %s · target %d %s" % [String(first_stage.get("name", "Farm task")), int(first_stage.get("target", 1)), String(first_stage.get("metric", "actions")).replace("_", " ")], StepCityMobileUI.INK_SOFT))
			layout.add_child(_small_label("Story finale: %s" % _items_text(contract.get("final_reward", {})), StepCityMobileUI.GOLD_DARK))
			var offer_actions := HBoxContainer.new()
			offer_actions.add_theme_constant_override("separation", 5)
			offer_actions.add_child(_action_button("Accept story", accent, _accept_contract.bind(contract_id), true))
			offer_actions.add_child(_action_button("Replace", StepCityMobileUI.CORAL, _replace_contract.bind(contract_id), true))
			layout.add_child(offer_actions)
		"active":
			var stage: Dictionary = contract.get("current_stage", {})
			layout.add_child(_small_label("Stage %d/%d · %s" % [int(contract.get("stage_number", 1)), int(contract.get("stage_count", 1)), String(stage.get("name", "Farm task"))], accent))
			layout.add_child(_small_label("%d/%d %s · reward %s" % [int(stage.get("progress", 0)), int(stage.get("target", 1)), String(stage.get("metric", "actions")).replace("_", " "), _items_text(stage.get("reward", {}))], StepCityMobileUI.INK_SOFT))
			layout.add_child(StepCityMobileUI.progress_bar(float(contract.get("progress", 0.0)), accent, 10))
			if bool(stage.get("ready", false)):
				layout.add_child(_action_button("Claim stage reward", accent, _claim_contract.bind(contract_id), false))
		"completed":
			layout.add_child(_small_label("Story completed. Replace this card whenever you want another valley project.", StepCityMobileUI.GREEN))
			layout.add_child(_action_button("New story", StepCityMobileUI.GREEN, _replace_contract.bind(contract_id), false))
	return card

func _render_collection_book() -> void:
	var summary := game_state.farm_collection_book.get_summary()
	content.add_child(_section_header("Farm collection book", "%d/%d goods discovered · %d complete sets" % [int(summary.get("discovered", 0)), int(summary.get("total_goods", 0)), int(summary.get("collections_complete", 0))], "star", Color("#C879AE")))
	content.add_child(StepCityMobileUI.progress_bar(float(summary.get("discovery_progress", 0.0)), Color("#C879AE"), 13))
	var claimable_total := int(summary.get("claimable_collections", 0)) + int(summary.get("claimable_mastery", 0))
	if claimable_total > 0:
		content.add_child(StepCityMobileUI.pill("%d book rewards ready" % claimable_total, StepCityMobileUI.GOLD, "gift", true))
	_render_layout_full()
	content.add_child(_section_header("Themed collections", "Discover every item in a set to claim its one-time prize.", "gift", Color("#C879AE")))
	for collection: Dictionary in game_state.farm_collection_book.get_collections():
		content.add_child(_collection_card(collection))
	content.add_child(_section_header("Item mastery", "Lifetime collection counts never decrease when goods are sold or delivered.", "star", StepCityMobileUI.GOLD))
	var mastery_shown := 0
	for good: Dictionary in game_state.farm_collection_book.get_goods("", true):
		if mastery_shown >= 18:
			break
		content.add_child(_mastery_row(good))
		mastery_shown += 1

func _collection_card(collection: Dictionary) -> Control:
	var accent := Color(String(collection.get("color", "#C879AE")))
	var card := _card(Color("#FFF8FC"), Color(accent, 0.45), 16, 1)
	var layout := _card_layout(card, 8)
	layout.add_child(_section_header(String(collection.get("name", "Farm collection")), "%d/%d discovered · reward %s" % [int(collection.get("discovered", 0)), int(collection.get("target", 1)), _items_text(collection.get("reward", {}))], String(collection.get("icon", "star")), accent))
	layout.add_child(StepCityMobileUI.progress_bar(float(collection.get("progress", 0.0)), accent, 8))
	var goods := HFlowContainer.new()
	goods.add_theme_constant_override("h_separation", 4)
	goods.add_theme_constant_override("v_separation", 4)
	for good: Dictionary in collection.get("item_views", []):
		var discovered := bool(good.get("discovered", false))
		goods.add_child(StepCityMobileUI.pill(String(good.get("name", "Mystery")) if discovered else "?", accent if discovered else Color("#9DA8A5"), String(good.get("icon", "lock")) if discovered else "lock", discovered))
	layout.add_child(goods)
	if bool(collection.get("claimable", false)):
		layout.add_child(_action_button("Claim collection", accent, _claim_collection.bind(String(collection.get("id", ""))), false))
	elif bool(collection.get("claimed", false)):
		layout.add_child(_small_label("Collection prize claimed", StepCityMobileUI.GREEN))
	return card

func _mastery_row(good: Dictionary) -> Control:
	var accent := Color(String(good.get("color", "#D0A85E")))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#FFFCF7"), 14, Color(accent, 0.34), 1, 1, Vector2(0, 1)))
	var margin := StepCityMobileUI.margin_container(8, 6, 8, 6)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	margin.add_child(row)
	row.add_child(StepCityMobileUI.icon_badge(String(good.get("icon", "star")), accent, 34))
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = "%s · tier %d" % [String(good.get("name", "Farm good")), int(good.get("mastery_tier", 0))]
	title.add_theme_font_size_override("font_size", 13)
	labels.add_child(title)
	labels.add_child(_small_label("%d/%d collected" % [int(good.get("lifetime_quantity", 0)), int(good.get("next_target", 0))], StepCityMobileUI.INK_SOFT))
	labels.add_child(StepCityMobileUI.progress_bar(float(good.get("mastery_progress", 0.0)), accent, 6))
	row.add_child(labels)
	var claimable: Array = good.get("claimable_tiers", [])
	if not claimable.is_empty():
		var tier := int(claimable[0])
		row.add_child(_action_button("Claim T%d" % tier, accent, _claim_mastery.bind(String(good.get("id", "")), tier), false))
	return panel

func _render_layout_compact(layout_summary: Dictionary) -> void:
	var accent := Color(String(layout_summary.get("tier_color", "#77AF68")))
	var card := _card(Color("#F2FAF1"), Color(accent, 0.46), 16, 1)
	var card_layout := _card_layout(card, 8)
	card_layout.add_child(_section_header(String(layout_summary.get("tier_name", "Working Farm")), "%d layout points · %d active placement bonuses" % [int(layout_summary.get("score", 0)), int(layout_summary.get("active_synergies", 0))], "map", accent))
	card_layout.add_child(StepCityMobileUI.progress_bar(float(layout_summary.get("next_progress", 0.0)), accent, 8))
	var open_book := _action_button("View bonuses", accent, _select_tab.bind("book"), false)
	card_layout.add_child(open_book)
	content.add_child(card)

func _render_layout_full() -> void:
	var layout_summary := game_state.farm_layout_bonuses.get_summary()
	var accent := Color(String(layout_summary.get("tier_color", "#77AF68")))
	content.add_child(_section_header("Farm layout", "%s · %d current / %d best points" % [String(layout_summary.get("tier_name", "Working Farm")), int(layout_summary.get("score", 0)), int(layout_summary.get("best_score", 0))], "map", accent))
	content.add_child(StepCityMobileUI.progress_bar(float(layout_summary.get("next_progress", 0.0)), accent, 11))
	if game_state.farm_layout_bonuses.get_synergies().is_empty():
		content.add_child(_small_label("Place Crop Fields together and put related makers near their inputs to discover layout bonuses.", StepCityMobileUI.INK_SOFT))
	else:
		for synergy: Dictionary in game_state.farm_layout_bonuses.get_synergies():
			var synergy_card := _card(Color("#F3FAF2"), Color(accent, 0.35), 13, 1)
			var synergy_layout := _card_layout(synergy_card, 7)
			synergy_layout.add_child(_section_header(String(synergy.get("name", "Farm synergy")), "%s · +%d layout points" % [String(synergy.get("description", "Thoughtful placement bonus.")), int(synergy.get("points", 0))], "sparkle", accent))
			content.add_child(synergy_card)
	for milestone: Dictionary in game_state.farm_layout_bonuses.get_milestones():
		if bool(milestone.get("claimed", false)) and not bool(milestone.get("claimable", false)):
			continue
		var milestone_card := _card(Color("#FFF9E8"), Color("#E4C66D"), 13, 1)
		var milestone_layout := _card_layout(milestone_card, 7)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var label := Label.new()
		label.text = "%d points · %s" % [int(milestone.get("score", 0)), _items_text(milestone.get("reward", {}))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
		var claim := _action_button("Claim", StepCityMobileUI.GOLD, _claim_layout.bind(int(milestone.get("number", 0))), false)
		claim.disabled = not bool(milestone.get("claimable", false))
		row.add_child(claim)
		milestone_layout.add_child(row)
		content.add_child(milestone_card)

func _render_barn() -> void:
	var summary := game_state.rural_inventory.get_summary()
	content.add_child(_section_header("Farm barn", "%d/%d spaces used · level %d" % [int(summary.get("used", 0)), int(summary.get("capacity", 0)), int(summary.get("level", 1))], "crate", Color("#C8864E")))
	content.add_child(StepCityMobileUI.progress_bar(float(summary.get("ratio", 0.0)), StepCityMobileUI.CORAL if float(summary.get("ratio", 0.0)) > 0.85 else Color("#C8864E"), 14))
	var upgrade := StepCityRuralCatalog.next_barn_upgrade(int(summary.get("level", 1)))
	if not upgrade.is_empty():
		var upgrade_card := _card(Color("#FFF6E8"), Color("#DDB586"))
		var upgrade_layout := _card_layout(upgrade_card)
		upgrade_layout.add_child(_section_header("Expand to %d spaces" % int(upgrade.get("capacity", 0)), "Costs %s" % _items_text(upgrade.get("cost", {})), "hammer", Color("#C8864E")))
		upgrade_layout.add_child(_action_button("Upgrade barn", Color("#C8864E"), _upgrade_barn, false))
		content.add_child(upgrade_card)
	var items := game_state.rural_inventory.get_items()
	if items.is_empty():
		content.add_child(StepCityMobileUI.empty_state("The barn is tidy", "Harvest a crop or collect a product to fill these shelves.", "crate", Color("#C8864E")))
		return
	var category := ""
	for item: Dictionary in items:
		if String(item.get("category", "")) != category:
			category = String(item.get("category", ""))
			content.add_child(_small_label(category.to_upper(), StepCityMobileUI.INK_SOFT))
		content.add_child(_barn_item_row(item))

func _barn_item_row(item: Dictionary) -> Control:
	var accent := Color(String(item.get("color", "#C8955E")))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#FFFCF6"), 14, Color(accent, 0.36), 1, 2, Vector2(0, 1)))
	var margin := StepCityMobileUI.margin_container(8, 6, 8, 6)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)
	row.add_child(StepCityMobileUI.icon_badge(String(item.get("icon", "crate")), accent, 36))
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := Label.new()
	name.text = String(item.get("name", "Farm good"))
	name.add_theme_font_size_override("font_size", 14)
	labels.add_child(name)
	labels.add_child(_small_label("%d available · sells for %d each" % [int(item.get("available", 0)), int(item.get("sell_price", 0))], StepCityMobileUI.INK_SOFT))
	row.add_child(labels)
	var sell := _action_button("Sell 1", accent, _sell_one.bind(String(item.get("id", ""))), false)
	sell.disabled = int(item.get("available", 0)) <= 0
	row.add_child(sell)
	return panel

func _render_fair() -> void:
	var fair := game_state.country_fair.get_fair_view()
	if fair.is_empty():
		content.add_child(StepCityMobileUI.empty_state("The fairgrounds are preparing", "A new country fair will begin automatically.", "star", Color("#ED7397")))
		return
	content.add_child(_section_header(String(fair.get("name", "Country Fair")), "%s remaining · place #%d · %d points" % [_format_duration(int(fair.get("remaining_seconds", 0))), int(fair.get("placement", 1)), int(fair.get("points", 0))], String(fair.get("icon", "star")), Color(String(fair.get("color", "#ED7397")))))
	var next: Dictionary = fair.get("next_milestone", {})
	if not next.is_empty():
		var target := int(next.get("points", 1))
		content.add_child(StepCityMobileUI.progress_bar(float(int(fair.get("points", 0))) / float(maxi(1, target)), Color("#ED7397"), 13))
		content.add_child(_small_label("Next prize at %d points · %s" % [target, _items_text(next.get("reward", {}))], StepCityMobileUI.INK_SOFT))
	content.add_child(_section_header("Submit from your barn", "Featured goods score more points, but every stocked item can help.", "gift", Color("#ED7397")))
	var submitted_any := false
	for item: Dictionary in game_state.rural_inventory.get_items():
		if int(item.get("available", 0)) <= 0:
			continue
		submitted_any = true
		var row := _barn_item_row(item)
		var button: Button = row.get_child(0).get_child(0).get_child(row.get_child(0).get_child(0).get_child_count() - 1)
		button.text = "+%d pts" % game_state.country_fair.points_per_good(String(item.get("id", "")))
		for connection: Dictionary in button.pressed.get_connections():
			button.pressed.disconnect(connection["callable"])
		button.pressed.connect(_submit_fair.bind(String(item.get("id", ""))))
		var evaluation := game_state.country_fair.evaluate_submission(String(item.get("id", "")), 1, game_state.rural_inventory)
		button.disabled = not bool(evaluation.get("ok", false))
		if button.disabled:
			button.tooltip_text = String(evaluation.get("message", "This fair is judging a different category."))
		content.add_child(row)
	if not submitted_any:
		content.add_child(StepCityMobileUI.empty_state("Bring something to show", "Harvest crops and collect animal products, then return to submit an entry.", "star", Color("#ED7397")))
	content.add_child(_section_header("Prize milestones", "Claim every ribbon you reach before the fair ends.", "star", StepCityMobileUI.GOLD))
	for milestone: Dictionary in fair.get("milestones", []):
		content.add_child(_fair_milestone_row(milestone))

func _fair_milestone_row(milestone: Dictionary) -> Control:
	var reached := bool(milestone.get("unlocked", false))
	var claimed := bool(milestone.get("claimed", false))
	var card := _card(Color("#FFF9E6"), Color("#E5C56B"), 13, 1)
	var layout := _card_layout(card, 7)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.add_child(StepCityMobileUI.icon_badge("star", StepCityMobileUI.GOLD, 34))
	var label := Label.new()
	label.text = "%d points · %s" % [int(milestone.get("points", 0)), _items_text(milestone.get("reward", {}))]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var claim := _action_button("Claimed" if claimed else "Claim", StepCityMobileUI.GOLD, _claim_fair.bind(int(milestone.get("number", 0))), false)
	claim.disabled = claimed or not bool(milestone.get("claimable", reached))
	row.add_child(claim)
	layout.add_child(row)
	return card

func _render_goals() -> void:
	content.add_child(_section_header("Farm goals", "Daily chores reset each day. Ribbons reward long-term farm mastery.", "goals", StepCityMobileUI.MINT))
	_render_daily_chores(99)
	content.add_child(_section_header("Farm ribbons", "Permanent milestones track everything you grow, craft, raise, and deliver.", "star", StepCityMobileUI.GOLD))
	for ribbon: Dictionary in game_state.rural_progression.get_ribbons():
		content.add_child(_ribbon_card(ribbon))

func _render_daily_chores(limit: int) -> void:
	content.add_child(_section_header("Today's farm chores", "Finish simple tasks for Coins, Strides, and farm XP.", "goals", StepCityMobileUI.MINT))
	var chores := game_state.rural_progression.get_chores()
	for index in mini(limit, chores.size()):
		content.add_child(_chore_card(chores[index]))

func _chore_card(chore: Dictionary) -> Control:
	var card := _card(Color("#F0FBF7"), Color("#A8DCC9"), 14, 1)
	var layout := _card_layout(card, 7)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(StepCityMobileUI.icon_badge(String(chore.get("icon", "goals")), StepCityMobileUI.MINT, 36))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = String(chore.get("name", "Farm chore"))
	title.add_theme_font_size_override("font_size", 14)
	text.add_child(title)
	text.add_child(_small_label("%d/%d · %s" % [int(chore.get("progress", 0)), int(chore.get("target", 1)), _items_text(chore.get("reward", {}))], StepCityMobileUI.INK_SOFT))
	text.add_child(StepCityMobileUI.progress_bar(float(int(chore.get("progress", 0))) / float(maxi(1, int(chore.get("target", 1)))), StepCityMobileUI.MINT, 7))
	row.add_child(text)
	var claim := _action_button("Claimed" if bool(chore.get("claimed", false)) else "Claim", StepCityMobileUI.MINT, _claim_chore.bind(String(chore.get("id", ""))), false)
	claim.disabled = bool(chore.get("claimed", false)) or not bool(chore.get("claimable", false))
	row.add_child(claim)
	layout.add_child(row)
	return card

func _ribbon_card(ribbon: Dictionary) -> Control:
	var card := _card(Color("#FFF9E9"), Color("#E4C87B"), 15, 1)
	var layout := _card_layout(card, 8)
	layout.add_child(_section_header(String(ribbon.get("name", "Farm ribbon")), String(ribbon.get("description", "Keep farming to progress.")), String(ribbon.get("icon", "star")), StepCityMobileUI.GOLD))
	var tiers: Array = ribbon.get("tiers", [])
	var rewards: Array = ribbon.get("rewards", [])
	var current_tier := int(ribbon.get("tier", 0))
	var claimable: Array = ribbon.get("claimable_tiers", [])
	if current_tier >= tiers.size():
		layout.add_child(_small_label("All ribbon tiers complete", StepCityMobileUI.GREEN))
	else:
		var next_reward: Dictionary = rewards[current_tier] if current_tier < rewards.size() else {}
		layout.add_child(_small_label("%d/%d · next reward %s" % [int(ribbon.get("value", 0)), int(ribbon.get("next_target", 1)), _items_text(next_reward)], StepCityMobileUI.INK_SOFT))
		layout.add_child(StepCityMobileUI.progress_bar(float(ribbon.get("progress", 0.0)), StepCityMobileUI.GOLD, 9))
	if not claimable.is_empty():
		var tier_to_claim := int(claimable[0])
		layout.add_child(_action_button("Claim tier %d" % tier_to_claim, StepCityMobileUI.GOLD, _claim_ribbon.bind(String(ribbon.get("id", "")), tier_to_claim), false))
	return card

func _render_weather_compact(weather_summary: Dictionary) -> void:
	var weather: Dictionary = weather_summary.get("weather", {})
	var color := Color(String(weather.get("color", "#72BBD2")))
	var card := _card(Color("#F1FAFC"), Color(color, 0.46))
	var layout := _card_layout(card)
	layout.add_child(_section_header("Seven-day farm forecast", "Today's conditions change crop, animal, maker, or delivery bonuses.", String(weather.get("icon", "sun")), color))
	var forecast := HBoxContainer.new()
	forecast.add_theme_constant_override("separation", 4)
	for day: Dictionary in weather_summary.get("forecast", []):
		var day_card := VBoxContainer.new()
		day_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var badge := StepCityMobileUI.icon_badge(String(day.get("icon", "sun")), Color(String(day.get("color", "#72BBD2"))), 30)
		day_card.add_child(badge)
		var label := _small_label(String(day.get("day_label", "Day")).substr(0, 3), StepCityMobileUI.INK_SOFT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		day_card.add_child(label)
		forecast.add_child(day_card)
	layout.add_child(forecast)
	content.add_child(card)

func _refresh_header() -> void:
	if game_state == null or farm_level_label == null:
		return
	var progress := game_state.rural_progression.get_summary()
	var inventory := game_state.rural_inventory.get_summary()
	var weather: Dictionary = game_state.rural_weather.get_summary().get("weather", {})
	farm_level_label.text = "Farm Level %d" % int(progress.get("farm_level", 1))
	farm_xp_bar.value = float(progress.get("progress", 0.0))
	barn_label.text = "%d/%d" % [int(inventory.get("used", 0)), int(inventory.get("capacity", 0))]
	weather_label.text = "%s · %d XP to next level" % [String(weather.get("name", "Farm weather")), int(progress.get("xp_to_next", 0))]

func _section_header(title: String, subtitle: String, icon: String, accent: Color) -> Control:
	return StepCityMobileUI.section_header(title, subtitle, icon, accent)

func _card(background: Color, border: Color, radius: int = 18, border_width: int = 1) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StepCityMobileUI.panel(background, radius, border, border_width, 4, Vector2(0, 2)))
	return card

func _card_layout(card: PanelContainer, padding: int = 9) -> VBoxContainer:
	var margin := StepCityMobileUI.margin_container(padding, padding, padding, padding)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	margin.add_child(layout)
	return layout

func _stat_tile(caption: String, value: String, icon: String, accent: Color, callback: Callable) -> Button:
	var button := Button.new()
	button.text = "%s\n%s" % [value, caption]
	button.custom_minimum_size = Vector2(112, 67)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	StepCityMobileUI.apply_secondary_button(button, accent)
	button.tooltip_text = "Open %s" % caption.to_lower()
	button.pressed.connect(callback)
	return button

func _build_shortcut(shortcut: Dictionary, locked: bool, required_level: int) -> Button:
	var button := Button.new()
	button.text = "%s%s" % [String(shortcut["label"]), "\nLevel %d" % required_level if locked else ""]
	button.custom_minimum_size = Vector2(132, 58)
	button.disabled = locked
	var accent := Color(String(shortcut["color"]))
	StepCityMobileUI.apply_secondary_button(button, accent)
	button.pressed.connect(_request_build.bind(String(shortcut["id"])))
	return button

func _action_button(caption: String, accent: Color, callback: Callable, expand: bool) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(80, 39)
	if expand: button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StepCityMobileUI.apply_button_styles(button, accent, 14, accent.lightened(0.12))
	if callback.is_valid(): button.pressed.connect(callback)
	else: button.disabled = true
	return button

func _small_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", color)
	return label

func _items_text(items: Dictionary) -> String:
	if items.is_empty(): return "none"
	var parts: Array[String] = []
	for id: String in items:
		var definition := StepCityRuralCatalog.get_good(id)
		var name := String(definition.get("name", id.replace("_", " ").capitalize()))
		parts.append("%d %s" % [int(items[id]), name])
	return ", ".join(parts)

func _format_duration(seconds: int) -> String:
	var safe := maxi(0, seconds)
	if safe < 60: return "%ds" % safe
	if safe < 3600: return "%dm %02ds" % [safe / 60, safe % 60]
	return "%dh %02dm" % [safe / 3600, (safe % 3600) / 60]

func _request_build(catalog_id: String) -> void:
	build_requested.emit(catalog_id)

func _plant(field_id: String, crop_id: String) -> void: _handle_result(game_state.plant_crop(field_id, crop_id), "Crop planted.")
func _plant_all(crop_id: String) -> void: _handle_result(game_state.plant_all_fields(crop_id), "Open fields planted.")
func _water(field_id: String) -> void: _handle_result(game_state.water_crop(field_id), "Field watered. Growing time reduced.")
func _rush_field(field_id: String) -> void: _handle_result(game_state.rush_crop(field_id), "Crop is ready to harvest.")
func _harvest(field_id: String) -> void: _handle_result(game_state.harvest_crop(field_id), "Harvest moved to the barn.")
func _harvest_all() -> void: _handle_result(game_state.harvest_all_crops(), "Ready fields harvested.")
func _upgrade_field(field_id: String) -> void: _handle_result(game_state.upgrade_crop_field(field_id), "Crop Field upgraded.")
func _queue_recipe(machine_id: String, recipe_id: String) -> void: _handle_result(game_state.queue_rural_recipe(machine_id, recipe_id), "Recipe added to the maker queue.")
func _collect_job(job_id: String) -> void: _handle_result(game_state.collect_rural_job(job_id), "Finished goods moved to the barn.")
func _rush_job(job_id: String) -> void: _handle_result(game_state.rush_rural_job(job_id), "Maker job finished.")
func _purchase_animal(habitat_id: String) -> void: _handle_result(game_state.purchase_rural_animal(habitat_id), "A new animal joined your farm.")
func _feed_animals(habitat_id: String) -> void: _handle_result(game_state.feed_rural_animals(habitat_id), "Animals fed and producing.")
func _collect_animals(habitat_id: String) -> void: _handle_result(game_state.collect_rural_animals(habitat_id), "Animal products moved to the barn.")
func _pet_animals(habitat_id: String) -> void: _handle_result(game_state.pet_rural_animals(habitat_id), "Your animals feel appreciated.")
func _rush_animals(habitat_id: String) -> void: _handle_result(game_state.rush_rural_animals(habitat_id), "Animal products are ready.")
func _complete_order(order_id: String) -> void: _handle_result(game_state.complete_delivery(order_id), "Delivery sent! Rewards added.")
func _replace_order(order_id: String) -> void: _handle_result(game_state.replace_delivery(order_id), "A new order arrived.")
func _pin_order(order_id: String) -> void: _handle_result(game_state.toggle_delivery_pin(order_id), "Order pin updated.")
func _request_order_help(order_id: String) -> void: _handle_result(game_state.request_delivery_help(order_id), "Help request posted for neighbors.")
func _claim_delivery_bonus() -> void: _handle_result(game_state.claim_delivery_daily_bonus(), "Daily delivery bonus claimed!")
func _sell_one(good_id: String) -> void: _handle_result(game_state.sell_rural_goods({good_id: 1}), "Good sold for Coins.")
func _upgrade_barn() -> void: _handle_result(game_state.upgrade_rural_barn(), "Barn capacity expanded.")
func _submit_fair(good_id: String) -> void: _handle_result(game_state.submit_country_fair(good_id, 1), "Country fair entry submitted.")
func _claim_fair(number: int) -> void: _handle_result(game_state.claim_country_fair_milestone(number), "Country fair prize claimed.")
func _claim_chore(chore_id: String) -> void: _handle_result(game_state.claim_rural_chore(chore_id), "Farm chore reward claimed.")
func _claim_ribbon(ribbon_id: String, tier: int) -> void: _handle_result(game_state.claim_rural_ribbon(ribbon_id, tier), "Farm ribbon reward claimed.")
func _list_market(slot: int, good_id: String, quantity: int) -> void: _handle_result(game_state.list_roadside_good(slot, good_id, quantity), "Roadside crate stocked for valley visitors.")
func _cancel_market(listing_id: String) -> void: _handle_result(game_state.cancel_roadside_listing(listing_id), "Market goods returned to the barn.")
func _recover_market(listing_id: String) -> void: _handle_result(game_state.recover_roadside_listing(listing_id), "Expired goods recovered.")
func _advertise_market(listing_id: String) -> void: _handle_result(game_state.advertise_roadside_listing(listing_id), "Market listing advertised. A visitor will arrive sooner.")
func _collect_market(listing_id: String) -> void: _handle_result(game_state.collect_roadside_listing(listing_id), "Market Coins collected.")
func _collect_all_market() -> void: _handle_result(game_state.collect_all_roadside_sales(), "All roadside proceeds collected.")
func _upgrade_market() -> void: _handle_result(game_state.upgrade_roadside_shop(), "Roadside market expanded with more crates.")
func _accept_contract(contract_id: String) -> void: _handle_result(game_state.accept_farm_contract(contract_id), "Valley story accepted.")
func _claim_contract(contract_id: String) -> void: _handle_result(game_state.claim_farm_contract_stage(contract_id), "Contract stage reward claimed.")
func _replace_contract(contract_id: String) -> void: _handle_result(game_state.replace_farm_contract(contract_id), "A new valley story arrived.")
func _claim_collection(collection_id: String) -> void: _handle_result(game_state.claim_farm_collection(collection_id), "Collection-book prize claimed.")
func _claim_mastery(good_id: String, tier: int) -> void: _handle_result(game_state.claim_good_mastery(good_id, tier), "Item mastery prize claimed.")
func _claim_layout(number: int) -> void: _handle_result(game_state.claim_farm_layout_milestone(number), "Farm-layout prize claimed.")

func _handle_result(result: Dictionary, success_message: String) -> void:
	var ok := bool(result.get("ok", false))
	var message := success_message if ok else String(result.get("message", "That farm action could not be completed."))
	toast_requested.emit(message)
	_render_active_tab()

func _on_game_state_changed() -> void:
	call_deferred("_render_active_tab")

func _clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()
