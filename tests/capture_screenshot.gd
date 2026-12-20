extends SceneTree

## Optional visual-regression helper. Run with a real display driver, not --headless.
func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var instance := packed.instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame
	if not await _capture("/tmp/stepcity_onboarding_screen.png"):
		quit(1)
		return
	instance.call("_close_overlay")
	await process_frame
	if not await _capture("/tmp/stepcity_city_screen.png"):
		quit(1)
		return
	instance.call("_show_expansion_map", "sunrise_acres")
	await process_frame
	await process_frame
	if not await _capture("/tmp/stepcity_expansion_screen.png"):
		quit(1)
		return
	instance.call("_close_overlay")
	await process_frame
	var capture_state: StepCityState = instance.get("game_state")
	if not capture_state.expansion.is_plot_unlocked("sunrise_acres"):
		capture_state.begin_plot_route("sunrise_acres", "supplies")
	var obstacle_views := capture_state.obstacles.get_plot_obstacles("sunrise_acres")
	var capture_board: StepCityIsometricBoard = instance.get("city_board")
	if capture_board != null:
		capture_board.queue_redraw()
	await process_frame
	await process_frame
	if not await _capture("/tmp/stepcity_expanded_city_screen.png"):
		quit(1)
		return
	if not obstacle_views.is_empty():
		instance.call("_show_obstacle_overlay", String(obstacle_views[0].get("id", "")))
		await process_frame
		if not await _capture("/tmp/stepcity_obstacle_screen.png"):
			quit(1)
			return
		instance.call("_close_overlay")
	instance.call("_show_activity_overlay")
	await process_frame
	if not await _capture("/tmp/stepcity_activity_screen.png"):
		quit(1)
		return
	instance.call("_close_overlay")
	instance.call("_open_build_catalog")
	await process_frame
	if not await _capture("/tmp/stepcity_build_screen.png"):
		quit(1)
		return
	instance.call("_close_overlay")
	# Seed a representative rural layout so visual captures exercise the real
	# field, maker, habitat, and Farm-hub components rather than empty states.
	capture_state.coins = 100000
	capture_state.strides = 10000
	if capture_state.farm_fields.fields.is_empty():
		capture_state.place_building("farm_plot", Vector2i(4, 4))
		capture_state.place_building("farm_plot", Vector2i(5, 4))
		capture_state.place_building("feed_mill", Vector2i(4, 5))
		capture_state.place_building("chicken_coop", Vector2i(6, 5))
	instance.call("_show_farm_screen")
	await process_frame
	await process_frame
	if not await _capture("/tmp/stepcity_farm_home_screen.png"):
		quit(1)
		return
	var screen_host: PanelContainer = instance.get("screen_host")
	var farm_hub: StepCityRuralHubScreen
	if screen_host != null and screen_host.get_child_count() > 0:
		var farm_margin := screen_host.get_child(0)
		if farm_margin.get_child_count() > 0:
			farm_hub = farm_margin.get_child(0) as StepCityRuralHubScreen
	if farm_hub != null:
		farm_hub.call("_select_tab", "fields")
		await process_frame
		if not await _capture("/tmp/stepcity_farm_fields_screen.png"):
			quit(1)
			return
		farm_hub.call("_select_tab", "market")
		await process_frame
		if not await _capture("/tmp/stepcity_farm_market_screen.png"):
			quit(1)
			return
		farm_hub.call("_select_tab", "book")
		await process_frame
		if not await _capture("/tmp/stepcity_farm_book_screen.png"):
			quit(1)
			return
	instance.call("_show_quests_screen")
	await process_frame
	if not await _capture("/tmp/stepcity_quests_screen.png"):
		quit(1)
		return
	instance.call("_show_friends_screen")
	await process_frame
	if not await _capture("/tmp/stepcity_friends_screen.png"):
		quit(1)
		return
	instance.call("_show_friend_city")
	await process_frame
	if not await _capture("/tmp/stepcity_friend_city_screen.png"):
		quit(1)
		return
	quit(0)

func _capture(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("The active display driver did not produce a viewport image.")
		return false
	var error := image.save_png(path)
	if error != OK:
		push_error("Unable to save screenshot: %s" % error_string(error))
		return false
	print("Saved %s (%dx%d)" % [path, image.get_width(), image.get_height()])
	return true
