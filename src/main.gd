extends Control

const NATIVE_STEP_PROVIDER = preload("res://src/health/native_step_provider.gd")
const SKY := Color("#BFE8F5")
const CREAM := Color("#FFF9EE")
const INK := Color("#263238")
const CORAL := Color("#FF8A5B")
const GOLD := Color("#FFD166")
const BLUE := Color("#4FB3D8")
const GREEN := Color("#5EAF69")
const MUTED := Color("#66777D")

var game_state := StepCityState.new()
var step_provider: StepProvider

var screen_host: PanelContainer
var header_level_label: Label
var header_coin_label: Label
var header_stride_label: Label
var level_progress: ProgressBar
var goal_label: Label
var goal_progress: Label
var toast_layer: Control
var city_board: StepCityIsometricBoard
var celebration_effects: StepCityCelebrationEffects
var city_mode_label: Label
var inspector_panel: PanelContainer
var inspector_title: Label
var inspector_description: Label
var upgrade_button: Button
var farm_action_button: Button
var current_screen := "city"
var selected_catalog_id := ""
var selected_rotation := 0
var moving_building_id := ""
var selected_building_id := ""
var active_overlay: Control
var income_timer: Timer
var navigation_host: Control
var navigation_root: Control

func _ready() -> void:
	if NATIVE_STEP_PROVIDER.bridge_is_registered():
		step_provider = NATIVE_STEP_PROVIDER.new()
	else:
		step_provider = SimulatedStepProvider.new()
	_build_theme()
	_build_shell()
	game_state.load_game()
	celebration_effects.set_reduced_motion(game_state.reduced_motion)
	game_state.changed.connect(_on_state_changed)
	_show_city_screen()
	_refresh_ui()
	_start_income_timer()
	var offline_income := game_state.collect_passive_income()
	if offline_income > 0:
		_show_toast("Your city earned %d Coins while you were away." % offline_income)
	if not game_state.onboarding_complete:
		call_deferred("_show_onboarding")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		game_state.save_game()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()

func _build_theme() -> void:
	theme = StepCityDesign.create_app_theme()

func _build_shell() -> void:
	var background := TextureRect.new()
	background.texture = StepCityDesign.create_vertical_gradient(
		StepCityDesign.COLOR_SKY_TOP,
		StepCityDesign.COLOR_SKY_BOTTOM
	)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var cloud_one := Polygon2D.new()
	cloud_one.polygon = PackedVector2Array([Vector2(20, 65), Vector2(55, 42), Vector2(92, 61), Vector2(112, 92), Vector2(10, 92)])
	cloud_one.color = Color(1, 1, 1, 0.27)
	background.add_child(cloud_one)
	var cloud_two := Polygon2D.new()
	cloud_two.polygon = PackedVector2Array([Vector2(395, 120), Vector2(430, 92), Vector2(474, 108), Vector2(512, 147), Vector2(376, 147)])
	cloud_two.color = Color(1, 1, 1, 0.22)
	background.add_child(cloud_two)

	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 7)
	outer.add_theme_constant_override("margin_right", 7)
	outer.add_theme_constant_override("margin_top", 8)
	outer.add_theme_constant_override("margin_bottom", 6)
	add_child(outer)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	outer.add_child(layout)
	layout.add_child(_build_header())
	layout.add_child(_build_goal_card())

	screen_host = PanelContainer.new()
	screen_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_host.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color(1, 1, 1, 0.08), 24, Color(1, 1, 1, 0.16), 1, 0))
	layout.add_child(screen_host)
	layout.add_child(_build_navigation())

	toast_layer = Control.new()
	toast_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_layer)

	celebration_effects = StepCityCelebrationEffects.new()
	add_child(celebration_effects)
	move_child(celebration_effects, toast_layer.get_index())

func _build_header() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 68
	panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color(1, 1, 1, 0.94), 23, Color.WHITE, 1, 8, Vector2(0, 4)))
	var margin := _margin(9, 7, 9, 7)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)

	var city_mark := StepCityMobileUI.round_icon_button("settings", StepCityMobileUI.CORAL, _show_settings_screen, 46, "Settings and privacy")
	row.add_child(city_mark)

	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", 1)
	header_level_label = Label.new()
	header_level_label.add_theme_font_size_override("font_size", 17)
	header_level_label.add_theme_color_override("font_color", StepCityMobileUI.INK)
	header_level_label.text = "StepCity · Level 1"
	identity.add_child(header_level_label)
	level_progress = ProgressBar.new()
	level_progress.custom_minimum_size = Vector2(120, 8)
	level_progress.show_percentage = false
	level_progress.add_theme_stylebox_override("background", StepCityMobileUI.panel(Color("#DDE9E2"), 4, Color.TRANSPARENT, 0, 0))
	level_progress.add_theme_stylebox_override("fill", StepCityMobileUI.panel(StepCityMobileUI.GREEN, 4, Color.TRANSPARENT, 0, 0))
	identity.add_child(level_progress)
	row.add_child(identity)

	var wallet := HBoxContainer.new()
	wallet.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet.add_theme_constant_override("separation", 5)
	var coin_chip := StepCityMobileUI.resource_chip("coins", game_state.coins, true)
	header_coin_label = coin_chip["label"]
	wallet.add_child(coin_chip["root"])
	var stride_chip := StepCityMobileUI.resource_chip("strides", game_state.strides, true)
	header_stride_label = stride_chip["label"]
	wallet.add_child(stride_chip["root"])
	row.add_child(wallet)
	return panel

func _build_goal_card() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 48
	panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#FFF4CE"), 17, Color("#F1C756"), 1, 4, Vector2(0, 2)))
	var margin := _margin(8, 5, 9, 5)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)
	row.add_child(StepCityMobileUI.icon_badge("goals", StepCityMobileUI.GOLD, 34, Color.WHITE))
	goal_label = Label.new()
	goal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	goal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal_label.add_theme_font_size_override("font_size", 13)
	goal_label.add_theme_color_override("font_color", StepCityMobileUI.INK)
	row.add_child(goal_label)
	goal_progress = Label.new()
	goal_progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal_progress.add_theme_font_size_override("font_size", 12)
	goal_progress.add_theme_color_override("font_color", StepCityMobileUI.GOLD_DARK)
	row.add_child(goal_progress)
	return panel

func _build_navigation() -> Control:
	navigation_host = Control.new()
	navigation_host.custom_minimum_size.y = 72
	_refresh_navigation()
	return navigation_host

func _refresh_navigation() -> void:
	if navigation_host == null:
		return
	_clear_children(navigation_host)
	navigation_root = StepCityMobileUI.bottom_navigation(current_screen, {
		"city": _on_navigation.bind("city"),
		"farm": _on_navigation.bind("farm"),
		"build": _on_navigation.bind("build"),
		"quests": _on_navigation.bind("quests"),
		"friends": _on_navigation.bind("friends")
	})
	navigation_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	navigation_host.add_child(navigation_root)

func _show_city_screen() -> void:
	current_screen = "city"
	_clear_children(screen_host)
	_refresh_navigation()
	var margin := _margin(4, 4, 4, 4)
	screen_host.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 5)
	margin.add_child(layout)

	var status_panel := PanelContainer.new()
	status_panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color(1, 1, 1, 0.91), 18, Color.WHITE, 1, 4, Vector2(0, 2)))
	var status_margin := _margin(8, 5, 8, 5)
	status_panel.add_child(status_margin)
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 6)
	status_margin.add_child(status_row)
	status_row.add_child(StepCityMobileUI.icon_badge("sparkle", StepCityMobileUI.GREEN, 32))
	city_mode_label = Label.new()
	city_mode_label.text = "Tap a building to inspect it"
	city_mode_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	city_mode_label.add_theme_font_size_override("font_size", 12)
	city_mode_label.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	city_mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_row.add_child(city_mode_label)
	var available_count := game_state.get_available_expansion_plots().size()
	var expansion_button := StepCityMobileUI.round_icon_button("map", StepCityMobileUI.GREEN, _show_expansion_map, 38, "Open the Valley Map")
	expansion_button.tooltip_text = "%d parcels can be explored" % available_count
	status_row.add_child(expansion_button)
	var activity_button := StepCityMobileUI.round_icon_button("shoe", StepCityMobileUI.CORAL, _show_activity_overlay, 38, "Daily activity")
	status_row.add_child(activity_button)
	layout.add_child(status_panel)

	city_board = StepCityIsometricBoard.new()
	city_board.custom_minimum_size = Vector2(300, 520)
	city_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	city_board.set_state(game_state)
	city_board.set_reduced_motion(game_state.reduced_motion)
	city_board.tile_pressed.connect(_on_city_tile_pressed)
	city_board.building_pressed.connect(_on_building_pressed)
	city_board.locked_plot_pressed.connect(_show_expansion_map)
	city_board.obstacle_pressed.connect(_show_obstacle_overlay)
	layout.add_child(city_board)

	inspector_panel = PanelContainer.new()
	inspector_panel.visible = false
	inspector_panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#F7FCEB"), 19, Color("#BDD49C"), 1, 5, Vector2(0, 3)))
	var inspector_margin := _margin(10, 8, 10, 8)
	inspector_panel.add_child(inspector_margin)
	var inspector_layout := VBoxContainer.new()
	inspector_layout.add_theme_constant_override("separation", 5)
	inspector_margin.add_child(inspector_layout)
	var title_row := HBoxContainer.new()
	inspector_title = Label.new()
	inspector_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_title.add_theme_font_size_override("font_size", 17)
	inspector_title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	title_row.add_child(inspector_title)
	var close_button := StepCityMobileUI.round_icon_button("close", StepCityMobileUI.INK_SOFT, _close_inspector, 34, "Close")
	title_row.add_child(close_button)
	inspector_layout.add_child(title_row)
	inspector_description = Label.new()
	inspector_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector_description.add_theme_font_size_override("font_size", 12)
	inspector_description.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	inspector_layout.add_child(inspector_description)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	upgrade_button = Button.new()
	upgrade_button.text = "Upgrade"
	upgrade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StepCityMobileUI.apply_button_styles(upgrade_button, StepCityMobileUI.GOLD, 15, StepCityMobileUI.GOLD.lightened(0.15))
	upgrade_button.pressed.connect(_upgrade_selected_building)
	action_row.add_child(upgrade_button)
	var move_button := Button.new()
	move_button.text = "Move"
	move_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StepCityMobileUI.apply_secondary_button(move_button, StepCityMobileUI.SKY)
	move_button.pressed.connect(_move_selected_building)
	action_row.add_child(move_button)
	var rotate_button := Button.new()
	rotate_button.text = "Rotate"
	rotate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StepCityMobileUI.apply_secondary_button(rotate_button, StepCityMobileUI.VIOLET)
	rotate_button.pressed.connect(_rotate_selected_building)
	action_row.add_child(rotate_button)
	farm_action_button = Button.new()
	farm_action_button.text = "Farm"
	farm_action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	farm_action_button.visible = false
	StepCityMobileUI.apply_secondary_button(farm_action_button, StepCityMobileUI.GREEN)
	farm_action_button.pressed.connect(_show_farm_screen)
	action_row.add_child(farm_action_button)
	inspector_layout.add_child(action_row)
	layout.add_child(inspector_panel)

func _show_farm_screen() -> void:
	current_screen = "farm"
	_close_overlay()
	_cancel_build_mode()
	_clear_children(screen_host)
	_refresh_navigation()
	var margin := _margin(4, 4, 4, 4)
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_host.add_child(margin)
	var hub := StepCityRuralHubScreen.new()
	hub.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub.configure(game_state)
	hub.toast_requested.connect(_show_toast)
	hub.build_requested.connect(_begin_farm_build)
	margin.add_child(hub)

func _begin_farm_build(catalog_id: String) -> void:
	_show_city_screen()
	_select_building_to_place(catalog_id)

func _show_quests_screen() -> void:
	current_screen = "quests"
	_refresh_navigation()
	_clear_children(screen_host)
	var margin := _margin(12, 12, 12, 12)
	screen_host.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	margin.add_child(layout)
	var title := Label.new()
	title.text = "Town goals"
	title.add_theme_font_size_override("font_size", 26)
	layout.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Small goals make a lively city. Completed rewards wait until you claim them."
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_color_override("font_color", MUTED)
	layout.add_child(subtitle)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for quest_id: String in BuildingCatalog.QUESTS:
		list.add_child(_build_quest_card(quest_id))

func _build_quest_card(quest_id: String) -> Control:
	var quest: Dictionary = BuildingCatalog.QUESTS[quest_id]
	var claimed := bool(game_state.claimed_quests.get(quest_id, false))
	var progress := mini(game_state.get_quest_progress(quest_id), int(quest["target"]))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style_box(Color("#FFFFFF") if not claimed else Color("#E8F0ED"), 14, Color(0, 0, 0, 0.08), 1))
	var margin := _margin(12, 10, 12, 10)
	card.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)
	var text_column := VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = String(quest["title"])
	title.add_theme_font_size_override("font_size", 19)
	text_column.add_child(title)
	var description := Label.new()
	description.text = "%s  ·  %d / %d" % [quest["description"], progress, int(quest["target"])]
	description.add_theme_color_override("font_color", MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_column.add_child(description)
	var reward := Label.new()
	reward.text = "+%d Coins  +%d Strides" % [int(quest["reward_coins"]), int(quest["reward_strides"])]
	reward.add_theme_color_override("font_color", Color("#A85A2C"))
	text_column.add_child(reward)
	row.add_child(text_column)
	var claim := Button.new()
	claim.custom_minimum_size.x = 108
	claim.add_theme_font_size_override("font_size", 14)
	claim.text = "Claimed" if claimed else ("Claim" if game_state.can_claim_quest(quest_id) else "In progress")
	claim.disabled = claimed or not game_state.can_claim_quest(quest_id)
	claim.pressed.connect(_claim_quest.bind(quest_id))
	row.add_child(claim)
	return card

func _show_friends_screen() -> void:
	current_screen = "friends"
	_refresh_navigation()
	_clear_children(screen_host)
	var margin := _margin(12, 12, 12, 12)
	screen_host.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)
	var title := Label.new()
	title.text = "Neighbors"
	title.add_theme_font_size_override("font_size", 26)
	layout.add_child(title)
	var code_card := PanelContainer.new()
	code_card.add_theme_stylebox_override("panel", _style_box(Color("#EAF6FA"), 14, Color("#A8D8E8"), 1))
	var code_margin := _margin(12, 10, 12, 10)
	code_card.add_child(code_margin)
	var code_row := HBoxContainer.new()
	code_margin.add_child(code_row)
	var code_text := VBoxContainer.new()
	code_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var code_title := Label.new()
	code_title.text = "Your friend code"
	code_title.add_theme_color_override("font_color", MUTED)
	code_text.add_child(code_title)
	var code := Label.new()
	code.text = "STEP-7H2K"
	code.add_theme_font_size_override("font_size", 23)
	code_text.add_child(code)
	code_row.add_child(code_text)
	var add_button := Button.new()
	add_button.text = "Add friend"
	add_button.custom_minimum_size.x = 96
	add_button.add_theme_font_size_override("font_size", 14)
	add_button.pressed.connect(func() -> void: _show_toast("Friend requests will connect to the backend in the online milestone."))
	code_row.add_child(add_button)
	layout.add_child(code_card)

	var section := Label.new()
	section.text = "Friends · 1"
	section.add_theme_font_size_override("font_size", 19)
	layout.add_child(section)
	var friend_card := PanelContainer.new()
	friend_card.add_theme_stylebox_override("panel", _style_box(Color.WHITE, 16, Color(0, 0, 0, 0.08), 1))
	var friend_margin := _margin(12, 12, 12, 12)
	friend_card.add_child(friend_margin)
	var friend_row := HBoxContainer.new()
	friend_row.add_theme_constant_override("separation", 10)
	friend_margin.add_child(friend_row)
	var avatar := Label.new()
	avatar.text = "M"
	avatar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar.custom_minimum_size = Vector2(52, 52)
	avatar.add_theme_font_size_override("font_size", 24)
	avatar.add_theme_color_override("font_color", Color.WHITE)
	avatar.add_theme_stylebox_override("normal", _style_box(BLUE, 16))
	friend_row.add_child(avatar)
	var friend_text := VBoxContainer.new()
	friend_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := Label.new()
	name.text = "Maya"
	name.add_theme_font_size_override("font_size", 20)
	friend_text.add_child(name)
	var city := Label.new()
	city.text = "Sunbeam Bay · Level 8"
	city.add_theme_color_override("font_color", MUTED)
	friend_text.add_child(city)
	friend_row.add_child(friend_text)
	var visit := Button.new()
	visit.text = "Visit"
	visit.custom_minimum_size.x = 66
	visit.add_theme_font_size_override("font_size", 15)
	visit.pressed.connect(_show_friend_city)
	friend_row.add_child(visit)
	layout.add_child(friend_card)

	var safety := Label.new()
	safety.text = "Visits are read-only. Exact step counts are never shared with friends."
	safety.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	safety.add_theme_color_override("font_color", MUTED)
	layout.add_child(safety)

func _show_settings_screen() -> void:
	current_screen = "settings"
	_refresh_navigation()
	_clear_children(screen_host)
	var margin := _margin(12, 12, 12, 12)
	screen_host.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 11)
	margin.add_child(layout)
	var top := HBoxContainer.new()
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.x = 66
	back.add_theme_font_size_override("font_size", 14)
	back.pressed.connect(_show_city_screen)
	top.add_child(back)
	var title := Label.new()
	title.text = "Settings & privacy"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	top.add_child(title)
	var top_spacer := Control.new()
	top_spacer.custom_minimum_size.x = 66
	top.add_child(top_spacer)
	layout.add_child(top)

	var health_card := PanelContainer.new()
	health_card.add_theme_stylebox_override("panel", _style_box(Color("#EAF6FA"), 16, Color("#A8D8E8"), 1))
	var health_margin := _margin(14, 12, 14, 12)
	health_card.add_child(health_margin)
	var health_layout := VBoxContainer.new()
	health_layout.add_theme_constant_override("separation", 7)
	health_margin.add_child(health_layout)
	var health_title := Label.new()
	health_title.text = "Activity connection"
	health_title.add_theme_font_size_override("font_size", 20)
	health_layout.add_child(health_title)
	var health_status := Label.new()
	health_status.text = "%s · %s" % [step_provider.get_provider_name(), "Available" if step_provider.is_available() else "Unavailable"]
	health_status.add_theme_color_override("font_color", BLUE)
	health_layout.add_child(health_status)
	var health_copy := Label.new()
	health_copy.text = "StepCity uses only an aggregate daily step total for Stride deliveries. Friends never receive your exact count."
	health_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	health_copy.add_theme_color_override("font_color", MUTED)
	health_layout.add_child(health_copy)
	var review := Button.new()
	review.text = "Review daily activity"
	review.pressed.connect(_show_activity_overlay)
	health_layout.add_child(review)
	layout.add_child(health_card)

	var accessibility_card := PanelContainer.new()
	accessibility_card.add_theme_stylebox_override("panel", _style_box(Color.WHITE, 16, Color(0, 0, 0, 0.08), 1))
	var accessibility_margin := _margin(14, 12, 14, 12)
	accessibility_card.add_child(accessibility_margin)
	var accessibility_layout := VBoxContainer.new()
	accessibility_layout.add_theme_constant_override("separation", 7)
	accessibility_margin.add_child(accessibility_layout)
	var accessibility_title := Label.new()
	accessibility_title.text = "Accessibility"
	accessibility_title.add_theme_font_size_override("font_size", 20)
	accessibility_layout.add_child(accessibility_title)
	var reduced_motion_toggle := CheckButton.new()
	reduced_motion_toggle.text = "Reduce interface motion"
	reduced_motion_toggle.button_pressed = game_state.reduced_motion
	reduced_motion_toggle.toggled.connect(func(value: bool) -> void:
		game_state.set_reduced_motion(value)
		celebration_effects.set_reduced_motion(value)
		if city_board != null and is_instance_valid(city_board):
			city_board.set_reduced_motion(value)
		_show_toast("Reduced motion %s." % ("enabled" if value else "disabled"))
	)
	accessibility_layout.add_child(reduced_motion_toggle)
	var accessibility_copy := Label.new()
	accessibility_copy.text = "The city also uses labels and shapes so important states do not rely on color alone."
	accessibility_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	accessibility_copy.add_theme_color_override("font_color", MUTED)
	accessibility_layout.add_child(accessibility_copy)
	layout.add_child(accessibility_card)

	var prototype_card := PanelContainer.new()
	prototype_card.add_theme_stylebox_override("panel", _style_box(Color("#FFF1CD"), 16, Color("#E8B94D"), 1))
	var prototype_margin := _margin(14, 12, 14, 12)
	prototype_card.add_child(prototype_margin)
	var prototype_copy := Label.new()
	prototype_copy.text = "Prototype build\nSave data is local. The health source is simulated unless a native StepCityHealth plugin is registered."
	prototype_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prototype_copy.add_theme_color_override("font_color", Color("#6D5410"))
	prototype_margin.add_child(prototype_copy)
	layout.add_child(prototype_card)

func _show_friend_city() -> void:
	current_screen = "friend_city"
	_refresh_navigation()
	game_state.record_friend_visit()
	_clear_children(screen_host)
	var margin := _margin(9, 9, 9, 9)
	screen_host.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	margin.add_child(layout)
	var top := HBoxContainer.new()
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.x = 62
	back.add_theme_font_size_override("font_size", 14)
	back.pressed.connect(_show_friends_screen)
	top.add_child(back)
	var title := Label.new()
	title.text = "Maya's Sunbeam Bay"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	top.add_child(title)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 62
	top.add_child(spacer)
	layout.add_child(top)
	var board := StepCityIsometricBoard.new()
	board.custom_minimum_size = Vector2(300, 470)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.set_state(game_state)
	board.set_reduced_motion(game_state.reduced_motion)
	board.show_friend_city(true)
	layout.add_child(board)
	var reaction_title := Label.new()
	reaction_title.text = "Leave a friendly reaction"
	reaction_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reaction_title.add_theme_color_override("font_color", MUTED)
	layout.add_child(reaction_title)
	var reactions := HBoxContainer.new()
	reactions.add_theme_constant_override("separation", 6)
	for reaction: String in ["Cozy", "Creative", "Lovely park"]:
		var button := Button.new()
		button.text = reaction
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_send_reaction.bind(reaction))
		reactions.add_child(button)
	layout.add_child(reactions)

func _show_expansion_map(plot_id: String = "") -> void:
	_close_overlay()
	var expansion_screen := StepCityExpansionScreen.new()
	expansion_screen.configure(game_state, plot_id)
	expansion_screen.closed.connect(func() -> void:
		if active_overlay == expansion_screen:
			active_overlay = null
		_refresh_ui()
		if city_board != null and is_instance_valid(city_board):
			city_board.queue_redraw()
	)
	expansion_screen.toast_requested.connect(_show_toast)
	expansion_screen.plot_unlocked.connect(func(_unlocked_plot_id: String) -> void:
		celebration_effects.celebrate_level_up(_city_effect_origin(), game_state.expansion.unlocked_plots.size())
		if city_board != null and is_instance_valid(city_board):
			city_board.queue_redraw()
	)
	add_child(expansion_screen)
	active_overlay = expansion_screen

func _show_obstacle_overlay(obstacle_id: String) -> void:
	var obstacle := game_state.obstacles.get_obstacle_view(obstacle_id)
	if obstacle.is_empty():
		_show_toast("That clearing space is already available.")
		return
	var definition := StepCityExpansionContent.get_obstacle(String(obstacle.get("catalog_id", "")))
	var state := String(obstacle.get("state", "idle"))
	_close_overlay()
	var overlay := _create_overlay()
	var sheet := StepCityMobileUI.bottom_sheet(0.45, StepCityMobileUI.CREAM)
	overlay.add_child(sheet)
	var margin := _margin(16, 8, 16, 18)
	sheet.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)
	layout.add_child(StepCityMobileUI.sheet_handle())
	var title_row := HBoxContainer.new()
	var subtitle := "Tap clear to prepare this tile for building."
	if state == "clearing":
		subtitle = "Your clearing crew is already at work."
	elif state == "ready":
		subtitle = "The work is finished—collect your find."
	var header := StepCityMobileUI.section_header(
		String(definition.get("name", "Parcel obstacle")),
		subtitle,
		String(definition.get("icon", "shovel")),
		_obstacle_accent(String(definition.get("family", "brush")))
	)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(header)
	title_row.add_child(StepCityMobileUI.round_icon_button("close", StepCityMobileUI.INK_SOFT, _close_overlay, 38, "Close"))
	layout.add_child(title_row)

	var plot := StepCityPlotCatalog.get_plot(String(obstacle.get("plot_id", "")))
	var details := HBoxContainer.new()
	details.add_theme_constant_override("separation", 7)
	details.add_child(StepCityMobileUI.pill(String(plot.get("name", "Expanded parcel")), StepCityMobileUI.GREEN, "map", false))
	var clearing_seconds := int(definition.get("clear_seconds", 0))
	details.add_child(StepCityMobileUI.pill(StepCityMobileUI.format_duration(clearing_seconds), StepCityMobileUI.SKY, "timer", false))
	layout.add_child(details)

	var cost: Dictionary = definition.get("clear_cost", {})
	var reward: Dictionary = definition.get("reward", {})
	var inventory := _combined_expansion_inventory()
	var economy_panel := PanelContainer.new()
	economy_panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color(1, 1, 1, 0.82), 17, Color("#DDE8D3"), 1, 2, Vector2(0, 1)))
	var economy_margin := _margin(10, 8, 10, 8)
	economy_panel.add_child(economy_margin)
	var economy := VBoxContainer.new()
	economy.add_theme_constant_override("separation", 6)
	economy_margin.add_child(economy)
	var cost_label := Label.new()
	cost_label.text = "FREE CLEARING" if cost.is_empty() else "TOOLS NEEDED"
	cost_label.add_theme_font_size_override("font_size", 10)
	cost_label.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	economy.add_child(cost_label)
	if cost.is_empty():
		economy.add_child(StepCityMobileUI.pill("No tools needed", StepCityMobileUI.GREEN, "sparkle", false))
	else:
		economy.add_child(StepCityMobileUI.cost_row(cost, inventory))
	if not reward.is_empty():
		var reward_label := Label.new()
		reward_label.text = "POSSIBLE FINDS"
		reward_label.add_theme_font_size_override("font_size", 10)
		reward_label.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
		economy.add_child(reward_label)
		economy.add_child(StepCityMobileUI.cost_row(reward, reward))
	layout.add_child(economy_panel)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	if state == "idle":
		var close_button := Button.new()
		close_button.text = "Later"
		close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		close_button.custom_minimum_size.y = 50
		close_button.pressed.connect(_close_overlay)
		actions.add_child(close_button)
		var clear_button := Button.new()
		clear_button.text = "Start clearing"
		clear_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clear_button.custom_minimum_size.y = 50
		StepCityMobileUI.apply_button_styles(clear_button, StepCityMobileUI.GREEN, 17, StepCityMobileUI.GREEN.lightened(0.14))
		clear_button.add_theme_color_override("font_color", Color.WHITE)
		clear_button.disabled = not bool(game_state.obstacles.evaluate_clear(obstacle_id, game_state.expansion.inventory, game_state.get_expansion_context()).get("ok", false))
		clear_button.pressed.connect(_begin_obstacle_clear.bind(obstacle_id))
		actions.add_child(clear_button)
	elif state == "ready":
		var claim_button := Button.new()
		claim_button.text = "Collect rewards"
		claim_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		claim_button.custom_minimum_size.y = 52
		StepCityMobileUI.apply_button_styles(claim_button, StepCityMobileUI.GOLD, 17, StepCityMobileUI.GOLD.lightened(0.12))
		claim_button.add_theme_color_override("font_color", StepCityMobileUI.INK)
		claim_button.pressed.connect(_claim_obstacle_clear.bind(obstacle_id))
		actions.add_child(claim_button)
	else:
		var clearing := game_state.obstacles.get_clearing_view(obstacle_id)
		var remaining := int(clearing.get("remaining_seconds", 0))
		var wait_button := Button.new()
		wait_button.text = "%s remaining" % StepCityMobileUI.format_duration(remaining)
		wait_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wait_button.custom_minimum_size.y = 50
		wait_button.disabled = true
		actions.add_child(wait_button)
		var rush_cost := int(clearing.get("rush_stride_cost", 0))
		var rush_button := Button.new()
		rush_button.text = "Rush · %d Strides" % rush_cost
		rush_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rush_button.custom_minimum_size.y = 50
		rush_button.disabled = game_state.strides < rush_cost
		StepCityMobileUI.apply_button_styles(rush_button, StepCityMobileUI.CORAL, 17, StepCityMobileUI.CORAL.lightened(0.12))
		rush_button.add_theme_color_override("font_color", Color.WHITE)
		rush_button.pressed.connect(_rush_obstacle_clear.bind(obstacle_id))
		actions.add_child(rush_button)
	layout.add_child(actions)

func _combined_expansion_inventory() -> Dictionary:
	var inventory := game_state.expansion.inventory.duplicate(true)
	inventory["coins"] = game_state.coins
	inventory["strides"] = game_state.strides
	return inventory

func _obstacle_accent(family: String) -> Color:
	match family:
		"wood": return Color("#A56B43")
		"stone": return Color("#748C8C")
		"ruin": return Color("#B07C63")
		"water": return StepCityMobileUI.SKY
		"special": return StepCityMobileUI.VIOLET
		_: return StepCityMobileUI.GREEN

func _begin_obstacle_clear(obstacle_id: String) -> void:
	var result := game_state.begin_obstacle_clear(obstacle_id)
	if not bool(result.get("ok", false)):
		_show_toast(String(result.get("message", "More tools are needed before clearing.")))
		return
	_close_overlay()
	_show_toast("Clearing crew started!")
	if city_board != null:
		city_board.queue_redraw()

func _claim_obstacle_clear(obstacle_id: String) -> void:
	var result := game_state.claim_obstacle_clear(obstacle_id)
	if not bool(result.get("ok", false)):
		_show_toast(String(result.get("message", "The clearing crew is not finished yet.")))
		return
	_close_overlay()
	_show_toast("Parcel cleared—rewards collected!")
	celebration_effects.celebrate_build(_city_effect_origin())
	if city_board != null:
		city_board.queue_redraw()

func _rush_obstacle_clear(obstacle_id: String) -> void:
	var result := game_state.rush_obstacle_clear(obstacle_id)
	if not bool(result.get("ok", false)):
		_show_toast(String(result.get("message", "Not enough Strides to rush this job.")))
		return
	_close_overlay()
	_show_toast("Clearing finished and rewards collected!")
	celebration_effects.celebrate_build(_city_effect_origin())
	if city_board != null:
		city_board.queue_redraw()

func _open_build_catalog() -> void:
	if current_screen != "city":
		_show_city_screen()
	_close_overlay()
	var overlay := _create_overlay()
	var sheet := StepCityMobileUI.bottom_sheet(0.26, StepCityMobileUI.CREAM)
	overlay.add_child(sheet)
	var margin := _margin(13, 7, 13, 12)
	sheet.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	layout.add_child(StepCityMobileUI.sheet_handle())
	var top := HBoxContainer.new()
	top.add_child(StepCityMobileUI.section_header("Build shop", "Choose a building, then tap an open parcel.", "hammer", StepCityMobileUI.GOLD))
	top.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := StepCityMobileUI.round_icon_button("close", StepCityMobileUI.INK_SOFT, _close_overlay, 38, "Close")
	top.add_child(close)
	layout.add_child(top)
	var balances := HBoxContainer.new()
	balances.add_theme_constant_override("separation", 6)
	balances.add_child(StepCityMobileUI.resource_chip("coins", game_state.coins, false)["root"])
	balances.add_child(StepCityMobileUI.resource_chip("strides", game_state.strides, false)["root"])
	var expansion_progress := game_state.expansion.get_expansion_progress()
	balances.add_child(StepCityMobileUI.pill("%d plots" % int(expansion_progress.get("unlocked", 4)), StepCityMobileUI.GREEN, "map", false))
	layout.add_child(balances)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for catalog_id: String in BuildingCatalog.get_ids():
		grid.add_child(_build_catalog_card(catalog_id))

func _build_catalog_card(catalog_id: String) -> Control:
	var item := BuildingCatalog.get_item(catalog_id)
	var card := Button.new()
	card.custom_minimum_size = Vector2(220, 124)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.text = "\n%s\n%s · %dx%d\n%d Coins  ·  %d Strides" % [
		item["name"], item["category"], int(item["size"][0]), int(item["size"][1]),
		int(item["coins"]), int(item["strides"])
	]
	card.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var item_color := Color(String(item["color"]))
	StepCityMobileUI.apply_button_styles(card, item_color.lerp(Color.WHITE, 0.14), 18, item_color.lightened(0.20))
	card.add_theme_color_override("font_color", StepCityMobileUI.INK)
	card.add_theme_color_override("font_hover_color", StepCityMobileUI.INK)
	card.add_theme_color_override("font_pressed_color", StepCityMobileUI.INK)
	card.add_theme_font_size_override("font_size", 12)
	var icon_id := "home"
	match String(item.get("category", "")):
		"Nature": icon_id = "tree"
		"Shops": icon_id = "stall"
		"Community": icon_id = "friends"
		"Decorations": icon_id = "flower"
		"Homes": icon_id = "home"
		"Farming": icon_id = "wheat"
		"Animals": icon_id = "heart"
		"Production": icon_id = "gear"
	var glyph := StepCityGameGlyph.new()
	glyph.icon_id = icon_id
	glyph.color = item_color.darkened(0.30)
	glyph.secondary_color = Color(glyph.color, 0.50)
	glyph.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glyph.offset_left = 89
	glyph.offset_right = -89
	glyph.offset_top = 7
	glyph.offset_bottom = 34
	card.add_child(glyph)
	card.disabled = game_state.coins < int(item["coins"]) or game_state.strides < int(item["strides"])
	card.pressed.connect(_select_building_to_place.bind(catalog_id))
	return card

func _show_activity_overlay() -> void:
	_close_overlay()
	var overlay := _create_overlay()
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(480, 550)
	card.position = Vector2(-240, -275)
	card.add_theme_stylebox_override("panel", _style_box(CREAM, 24, Color(0, 0, 0, 0.22), 1))
	overlay.add_child(card)
	var margin := _margin(20, 18, 20, 18)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 13)
	margin.add_child(layout)
	var title := Label.new()
	title.text = "City Hall delivery"
	title.add_theme_font_size_override("font_size", 27)
	layout.add_child(title)
	var is_simulated := step_provider is SimulatedStepProvider
	var explainer := Label.new()
	explainer.text = (
		"This prototype uses a step simulator. The production adapters will read the same daily total from Apple HealthKit or Android Health Connect."
		if is_simulated else
		"StepCity reads only your aggregate daily step count from the connected system health store. Exact steps stay private from friends."
	)
	explainer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explainer.add_theme_color_override("font_color", MUTED)
	layout.add_child(explainer)
	var provider := Label.new()
	provider.text = "Source: %s" % step_provider.get_provider_name()
	provider.add_theme_color_override("font_color", BLUE)
	layout.add_child(provider)
	var steps_label := Label.new()
	steps_label.add_theme_font_size_override("font_size", 29)
	steps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(steps_label)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 20000
	slider.step = 100
	slider.value = step_provider.get_today_steps()
	slider.editable = is_simulated
	slider.custom_minimum_size.y = 48
	layout.add_child(slider)
	var quick_row := HBoxContainer.new()
	for amount: int in [1000, 2500, 5000]:
		var quick := Button.new()
		quick.text = "+%s" % _compact_number(amount)
		quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick.disabled = not is_simulated
		quick.pressed.connect(func() -> void: slider.value = minf(slider.max_value, slider.value + amount))
		quick_row.add_child(quick)
	layout.add_child(quick_row)
	var reward_label := Label.new()
	reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward_label.add_theme_color_override("font_color", Color("#A85A2C"))
	layout.add_child(reward_label)
	var update_preview := func(value: float) -> void:
		var steps := int(value)
		var day_key := Time.get_date_string_from_system()
		var previous: Dictionary = game_state.step_days.get(day_key, {})
		var previous_total := int(previous.get("credited_steps", 0))
		var new_reward := maxi(0, StepCityState.reward_for_steps(steps) - StepCityState.reward_for_steps(previous_total))
		steps_label.text = "%s steps today" % _format_number(steps)
		reward_label.text = "%d total Strides at this step count · %d new on this delivery" % [StepCityState.reward_for_steps(steps), new_reward]
	slider.value_changed.connect(update_preview)
	update_preview.call(slider.value)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	var cancel := Button.new()
	cancel.text = "Not now"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_close_overlay)
	action_row.add_child(cancel)
	var deliver := Button.new()
	deliver.text = "Deliver Strides"
	deliver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deliver.add_theme_stylebox_override("normal", _style_box(CORAL, 13))
	deliver.add_theme_color_override("font_color", Color.WHITE)
	deliver.pressed.connect(func() -> void:
		if is_simulated:
			step_provider.set_today_steps(int(slider.value))
		var credited := game_state.credit_steps(Time.get_date_string_from_system(), step_provider.get_today_steps())
		_close_overlay()
		if credited > 0:
			_show_toast("City Hall delivered %d new Strides!" % credited)
		else:
			_show_toast("Today's eligible steps are already credited.")
	)
	action_row.add_child(deliver)
	layout.add_child(action_row)

func _show_onboarding() -> void:
	_close_overlay()
	var overlay := _create_overlay(false)
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(490, 730)
	card.position = Vector2(-245, -365)
	card.add_theme_stylebox_override("panel", StepCityDesign.modal_style())
	overlay.add_child(card)
	var margin := _margin(24, 23, 24, 23)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 11)
	margin.add_child(layout)
	var mark := Label.new()
	mark.text = "STEP CITY"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_theme_font_size_override("font_size", 18)
	mark.add_theme_color_override("font_color", CORAL)
	layout.add_child(mark)
	var title := Label.new()
	title.text = "Your movement builds a world."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 31)
	layout.add_child(title)
	var art := TextureRect.new()
	art.texture = load("res://assets/art/stepcity_key_art_v1.png")
	art.custom_minimum_size = Vector2(420, 285)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	layout.add_child(art)
	var body := Label.new()
	body.text = "Walk during the day, receive Strides, and spend them on a cozy city that is uniquely yours. This build uses a safe step simulator while the native health bridges are developed."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", MUTED)
	layout.add_child(body)
	var privacy := Label.new()
	privacy.text = "Privacy promise: step totals stay private from friends and are never used for advertising."
	privacy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	privacy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	privacy.add_theme_color_override("font_color", BLUE)
	layout.add_child(privacy)
	var start := Button.new()
	start.text = "Start building"
	start.custom_minimum_size.y = 54
	StepCityDesign.apply_primary_button(start)
	start.pressed.connect(func() -> void:
		game_state.finish_onboarding()
		_close_overlay()
		_show_toast("Welcome! Open Build to place your first home.")
	)
	layout.add_child(start)

func _on_navigation(destination: String) -> void:
	match destination:
		"city":
			_show_city_screen()
		"farm":
			_show_farm_screen()
		"build":
			_open_build_catalog()
		"quests":
			_show_quests_screen()
		"friends":
			_show_friends_screen()

func _select_building_to_place(catalog_id: String) -> void:
	selected_catalog_id = catalog_id
	selected_rotation = 0
	moving_building_id = ""
	_close_overlay()
	if city_board != null:
		city_board.set_build_preview(catalog_id, selected_rotation)
	var item := BuildingCatalog.get_item(catalog_id)
	city_mode_label.text = "Place %s · tap a free tile" % String(item.get("name", "building"))
	_show_build_mode_controls()

func _show_build_mode_controls() -> void:
	if city_mode_label == null:
		return
	var parent := city_mode_label.get_parent()
	for child: Node in parent.get_children():
		if child.has_meta("build_mode_action"):
			child.queue_free()
	if not selected_catalog_id.is_empty():
		var rotate := Button.new()
		rotate.text = "Rotate"
		rotate.set_meta("build_mode_action", true)
		rotate.pressed.connect(func() -> void:
			selected_rotation = (selected_rotation + 1) % 4
			city_board.set_build_preview(selected_catalog_id, selected_rotation)
		)
		parent.add_child(rotate)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.set_meta("build_mode_action", true)
	cancel.pressed.connect(_cancel_build_mode)
	parent.add_child(cancel)

func _on_city_tile_pressed(cell: Vector2i) -> void:
	if not selected_catalog_id.is_empty():
		var result := game_state.place_building(selected_catalog_id, cell, selected_rotation)
		if bool(result.get("ok", false)):
			var item := BuildingCatalog.get_item(selected_catalog_id)
			celebration_effects.celebrate_build(_city_effect_origin())
			_show_toast("%s added to your city!" % String(item.get("name", "Building")))
			_cancel_build_mode()
		else:
			_show_toast(String(result.get("message", "Could not place building.")))
	elif not moving_building_id.is_empty():
		var result := game_state.move_building(moving_building_id, cell)
		if bool(result.get("ok", false)):
			_show_toast("Building moved.")
			_cancel_build_mode()
		else:
			_show_toast(String(result.get("message", "Could not move building.")))

func _on_building_pressed(building_id: String) -> void:
	selected_building_id = building_id
	var building := game_state.get_building(building_id)
	var item := BuildingCatalog.get_item(String(building.get("catalog_id", "")))
	inspector_title.text = "%s · Level %d" % [String(item.get("name", "Building")), int(building.get("level", 1))]
	inspector_description.text = "%s  Produces %d Coins/min." % [String(item.get("description", "")), int(item.get("income", 0)) * int(building.get("level", 1))]
	var level := int(building.get("level", 1))
	var rural_definition := StepCityRuralCatalog.get_farm_building(String(building.get("catalog_id", "")))
	if farm_action_button != null:
		farm_action_button.visible = not rural_definition.is_empty()
	if not rural_definition.is_empty():
		var kind := String(rural_definition.get("kind", "farm feature")).capitalize()
		inspector_description.text = "%s  This %s is managed from the Farm hub." % [String(item.get("description", "")), kind]
	if level >= 3:
		upgrade_button.text = "Max level"
		upgrade_button.disabled = true
	else:
		var cost := game_state.get_upgrade_cost(building_id)
		upgrade_button.text = "Upgrade · %d C / %d S" % [cost.x, cost.y]
		upgrade_button.disabled = false
	inspector_panel.visible = true
	city_board.select_building(building_id)

func _upgrade_selected_building() -> void:
	var result := game_state.upgrade_building(selected_building_id)
	if bool(result.get("ok", false)):
		celebration_effects.celebrate_level_up(_city_effect_origin(), int(result.get("level", 1)))
		_show_toast("Building upgraded to level %d!" % int(result.get("level", 1)))
		_on_building_pressed(selected_building_id)
	else:
		_show_toast(String(result.get("message", "Could not upgrade.")))

func _move_selected_building() -> void:
	moving_building_id = selected_building_id
	selected_catalog_id = ""
	inspector_panel.visible = false
	city_board.set_move_preview(moving_building_id)
	city_mode_label.text = "Move building · tap a free tile"
	_show_build_mode_controls()

func _rotate_selected_building() -> void:
	var result := game_state.rotate_building(selected_building_id)
	if bool(result.get("ok", false)):
		_show_toast("Building rotated.")
		city_board.queue_redraw()
	else:
		_show_toast(String(result.get("message", "Could not rotate.")))

func _close_inspector() -> void:
	selected_building_id = ""
	inspector_panel.visible = false
	city_board.select_building("")

func _cancel_build_mode() -> void:
	selected_catalog_id = ""
	selected_rotation = 0
	moving_building_id = ""
	if city_board != null and is_instance_valid(city_board):
		city_board.clear_modes()
	if city_mode_label != null and is_instance_valid(city_mode_label):
		city_mode_label.text = "Tap a building to inspect it"
		var parent := city_mode_label.get_parent()
		for child: Node in parent.get_children():
			if child.has_meta("build_mode_action"):
				child.queue_free()

func _claim_quest(quest_id: String) -> void:
	var result := game_state.claim_quest(quest_id)
	if bool(result.get("ok", false)):
		celebration_effects.celebrate_quest(_city_effect_origin(), "+%d Coins" % int(result["coins"]))
		_show_toast("Goal complete! +%d Coins and +%d Strides" % [int(result["coins"]), int(result["strides"])])
		_show_quests_screen()

func _send_reaction(reaction: String) -> void:
	game_state.record_reaction()
	_show_toast("You sent Maya: %s" % reaction)

func _on_state_changed() -> void:
	_refresh_ui()
	if city_board != null and is_instance_valid(city_board):
		city_board.queue_redraw()

func _refresh_ui() -> void:
	if header_level_label == null:
		return
	header_level_label.text = "StepCity  ·  Level %d" % game_state.get_level()
	header_coin_label.text = _compact_number(game_state.coins)
	header_stride_label.text = _compact_number(game_state.strides)
	level_progress.value = game_state.get_level_progress() * 100.0
	_refresh_goal_card()

func _refresh_goal_card() -> void:
	for quest_id: String in BuildingCatalog.QUESTS:
		if bool(game_state.claimed_quests.get(quest_id, false)):
			continue
		var quest: Dictionary = BuildingCatalog.QUESTS[quest_id]
		var progress := mini(game_state.get_quest_progress(quest_id), int(quest["target"]))
		goal_label.text = String(quest["description"])
		goal_progress.text = "READY" if game_state.can_claim_quest(quest_id) else "%d / %d" % [progress, int(quest["target"])]
		return
	goal_label.text = "All prototype goals complete"
	goal_progress.text = "DONE"

func _start_income_timer() -> void:
	income_timer = Timer.new()
	income_timer.wait_time = 15.0
	income_timer.autostart = true
	income_timer.timeout.connect(func() -> void:
		var income := game_state.collect_passive_income()
		if income > 0 and current_screen == "city":
			_show_toast("Your buildings produced %d Coins." % income)
	)
	add_child(income_timer)

func _create_overlay(dismiss_on_background: bool = true) -> Control:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 50
	add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.10, 0.12, 0.58)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	if dismiss_on_background:
		shade.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				_close_overlay()
			elif event is InputEventScreenTouch and event.pressed:
				_close_overlay()
		)
	overlay.add_child(shade)
	active_overlay = overlay
	return overlay

func _close_overlay() -> void:
	if active_overlay != null and is_instance_valid(active_overlay):
		active_overlay.queue_free()
	active_overlay = null

func _show_toast(message: String) -> void:
	if toast_layer == null:
		return
	var toast := PanelContainer.new()
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast.offset_left = 34
	toast.offset_right = -34
	toast.offset_top = 100
	toast.offset_bottom = 160
	toast.add_theme_stylebox_override("panel", _style_box(Color("#263238"), 16, Color(1, 1, 1, 0.15), 1))
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color.WHITE)
	toast.add_child(label)
	toast_layer.add_child(toast)
	if game_state.reduced_motion:
		var timer := get_tree().create_timer(2.4)
		timer.timeout.connect(toast.queue_free)
	else:
		var tween := create_tween()
		toast.modulate = Color(1, 1, 1, 0)
		tween.tween_property(toast, "modulate", Color.WHITE, 0.18)
		tween.tween_interval(2.4)
		tween.tween_property(toast, "modulate", Color(1, 1, 1, 0), 0.24)
		tween.tween_callback(toast.queue_free)

func _clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	return margin

func _resource_pill_label(resource: String) -> Label:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StepCityDesign.resource_pill_style(resource))
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(94, 22)
	StepCityDesign.apply_resource_label(label, resource)
	panel.add_child(label)
	return label

func _city_effect_origin() -> Vector2:
	if city_board != null and is_instance_valid(city_board):
		return city_board.get_global_rect().get_center()
	return size * 0.5

func _style_box(color: Color, radius: int, border_color: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	if border_width > 0:
		box.border_width_left = border_width
		box.border_width_top = border_width
		box.border_width_right = border_width
		box.border_width_bottom = border_width
		box.border_color = border_color
	return box

func _format_number(value: int) -> String:
	var text := str(absi(value))
	var output := ""
	while text.length() > 3:
		output = "," + text.right(3) + output
		text = text.left(text.length() - 3)
	output = text + output
	return ("-" if value < 0 else "") + output

func _compact_number(value: int) -> String:
	if value >= 1000 and value % 1000 == 0:
		return "%dk" % (value / 1000)
	if value >= 1000:
		return "%.1fk" % (float(value) / 1000.0)
	return str(value)
