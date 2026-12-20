class_name StepCityTutorialDirector
extends RefCounted

## Event-driven contextual tutorial. Tutorial steps wait for real game events,
## survive restarts, can be deferred without losing place, and never block access
## to privacy or accessibility settings.

signal chapter_started(chapter_id: String)
signal step_presented(step: Dictionary)
signal step_completed(step_id: String)
signal chapter_completed(chapter_id: String)
signal tutorial_completed()
signal tutorial_state_changed()

const SCHEMA_VERSION := 1

const CHAPTERS: Dictionary = {
	"welcome": {
		"order": 0,
		"title": "Welcome to StepCity",
		"required_level": 1,
		"steps": [
			{"id": "welcome_story", "kind": "modal", "title": "Your movement builds a world", "body": "Daily activity delivers Strides to your city.", "action": "Continue", "completion_event": "tutorial_continue", "target": "onboarding_card", "blocking": true},
			{"id": "open_activity", "kind": "spotlight", "title": "Deliver today's activity", "body": "Review the step total before adding rewards.", "action": "Open activity", "completion_event": "activity_overlay_opened", "target": "daily_activity_button", "blocking": false},
			{"id": "deliver_first_steps", "kind": "coachmark", "title": "Private by design", "body": "Friends never see this exact number.", "action": "Deliver Strides", "completion_event": "steps_credited", "target": "deliver_steps_button", "blocking": false}
		]
	},
	"first_build": {
		"order": 1,
		"title": "Build a Neighborhood",
		"required_level": 1,
		"requires_chapter": "welcome",
		"steps": [
			{"id": "open_catalog", "kind": "spotlight", "title": "Choose a new building", "body": "Homes welcome residents and grow your town.", "action": "Open Build", "completion_event": "build_catalog_opened", "target": "nav_build", "blocking": false},
			{"id": "select_cottage", "kind": "coachmark", "title": "Start with a cottage", "body": "It fits on one tile and earns a little income.", "action": "Choose Cottage", "completion_event": "building_selected", "event_filter": {"catalog_id": "cottage"}, "target": "catalog_cottage", "blocking": false},
			{"id": "place_cottage", "kind": "world_hint", "title": "Pick the perfect spot", "body": "Green tiles are available. You can move buildings later.", "action": "Place building", "completion_event": "building_placed", "event_filter": {"catalog_id": "cottage"}, "target": "city_board", "blocking": false},
			{"id": "inspect_cottage", "kind": "world_hint", "title": "Every building has details", "body": "Tap your cottage to inspect, move, or upgrade it.", "action": "Inspect", "completion_event": "building_inspected", "event_filter": {"catalog_id": "cottage"}, "target": "placed_cottage", "blocking": false}
		]
	},
	"town_goals": {
		"order": 2,
		"title": "Town Goals",
		"required_level": 2,
		"requires_chapter": "first_build",
		"steps": [
			{"id": "open_goals", "kind": "spotlight", "title": "Goals guide your growth", "body": "Daily and weekly goals award useful resources.", "action": "Open Goals", "completion_event": "quests_screen_opened", "target": "nav_goals", "blocking": false},
			{"id": "claim_goal", "kind": "coachmark", "title": "Claim completed rewards", "body": "Rewards wait safely until you claim them.", "action": "Claim", "completion_event": "quest_claimed", "target": "claimable_quest", "blocking": false}
		]
	},
	"production": {
		"order": 3,
		"title": "Local Production",
		"required_level": 3,
		"requires_chapter": "town_goals",
		"steps": [
			{"id": "inspect_production", "kind": "world_hint", "title": "Workshops craft useful goods", "body": "Recipes consume materials and finish even while you are away.", "action": "Inspect workshop", "completion_event": "production_building_inspected", "target": "production_building", "blocking": false},
			{"id": "start_recipe", "kind": "coachmark", "title": "Queue a recipe", "body": "Choose a recipe and it will start automatically.", "action": "Start recipe", "completion_event": "production_started", "target": "recipe_list", "blocking": false},
			{"id": "collect_recipe", "kind": "world_hint", "title": "Collect when ready", "body": "A bubble appears above buildings with finished goods.", "action": "Collect goods", "completion_event": "production_collected", "target": "production_ready_bubble", "blocking": false}
		]
	},
	"neighbors": {
		"order": 4,
		"title": "Meet the Neighbors",
		"required_level": 3,
		"requires_chapter": "first_build",
		"steps": [
			{"id": "open_friends", "kind": "spotlight", "title": "Visit friends safely", "body": "Visits are read-only and exact activity remains private.", "action": "Open Friends", "completion_event": "friends_screen_opened", "target": "nav_friends", "blocking": false},
			{"id": "visit_friend", "kind": "coachmark", "title": "Explore a friend's city", "body": "You cannot move or spend anything in another city.", "action": "Visit", "completion_event": "friend_city_opened", "target": "friend_visit_button", "blocking": false},
			{"id": "send_reaction", "kind": "coachmark", "title": "Leave some encouragement", "body": "Curated reactions keep StepCity friendly.", "action": "Send reaction", "completion_event": "reaction_sent", "target": "reaction_row", "blocking": false}
		]
	},
	"city_design": {
		"order": 5,
		"title": "Design Your City",
		"required_level": 5,
		"requires_chapter": "first_build",
		"steps": [
			{"id": "zoom_city", "kind": "gesture", "title": "Take a closer look", "body": "Pinch or use the mouse wheel to zoom the isometric city.", "action": "Zoom", "completion_event": "city_zoomed", "target": "city_board", "blocking": false},
			{"id": "pan_city", "kind": "gesture", "title": "Explore every corner", "body": "Drag empty ground to pan around your city.", "action": "Pan", "completion_event": "city_panned", "target": "city_board", "blocking": false},
			{"id": "city_rating", "kind": "coachmark", "title": "Build a balanced city", "body": "Homes, shops, parks, and civic buildings all improve your rating.", "action": "View rating", "completion_event": "city_rating_opened", "target": "city_rating_badge", "blocking": false}
		]
	}
}

var current_chapter_id := ""
var current_step_index := 0
var completed_chapters: Array[String] = []
var completed_steps: Array[String] = []
var skipped_steps: Array[String] = []
var deferred_until: Dictionary = {}
var enabled := true
var player_level := 1
var event_history: Array[Dictionary] = []

func initialize(level: int, tutorial_enabled: bool = true) -> void:
	player_level = maxi(1, level)
	enabled = tutorial_enabled
	if enabled:
		_select_next_chapter()
	_emit_current_step()

func set_player_level(level: int) -> void:
	player_level = maxi(1, level)
	if current_chapter_id.is_empty():
		_select_next_chapter()
	_emit_current_step()

func record_event(event_name: String, payload: Dictionary = {}) -> Dictionary:
	if not enabled or current_chapter_id.is_empty():
		return {"accepted": false, "reason": "no_active_tutorial"}
	var step := get_current_step()
	if step.is_empty() or String(step.get("completion_event", "")) != event_name:
		_remember_event(event_name, payload)
		return {"accepted": false, "reason": "event_not_expected"}
	if not _event_filter_matches(step.get("event_filter", {}), payload):
		return {"accepted": false, "reason": "event_filter_mismatch"}
	_remember_event(event_name, payload)
	var step_id := String(step["id"])
	if step_id not in completed_steps:
		completed_steps.append(step_id)
	step_completed.emit(step_id)
	current_step_index += 1
	var chapter_steps: Array = CHAPTERS[current_chapter_id].get("steps", [])
	if current_step_index >= chapter_steps.size():
		_complete_current_chapter()
	else:
		_emit_current_step()
	tutorial_state_changed.emit()
	return {"accepted": true, "step_id": step_id, "chapter_id": current_chapter_id}

func skip_current_step() -> Dictionary:
	var step := get_current_step()
	if step.is_empty():
		return {"ok": false, "reason": "no_step"}
	if bool(step.get("blocking", false)):
		return {"ok": false, "reason": "step_not_skippable"}
	var step_id := String(step["id"])
	if step_id not in skipped_steps:
		skipped_steps.append(step_id)
	current_step_index += 1
	if current_step_index >= CHAPTERS[current_chapter_id].get("steps", []).size():
		_complete_current_chapter()
	else:
		_emit_current_step()
	tutorial_state_changed.emit()
	return {"ok": true, "step_id": step_id}

func defer_current_chapter(seconds: int = 3600) -> Dictionary:
	if current_chapter_id.is_empty():
		return {"ok": false, "reason": "no_chapter"}
	deferred_until[current_chapter_id] = int(Time.get_unix_time_from_system()) + clampi(seconds, 60, 7 * 86400)
	var deferred_chapter := current_chapter_id
	current_chapter_id = ""
	current_step_index = 0
	_select_next_chapter()
	_emit_current_step()
	tutorial_state_changed.emit()
	return {"ok": true, "chapter_id": deferred_chapter, "until": deferred_until[deferred_chapter]}

func disable() -> void:
	enabled = false
	current_chapter_id = ""
	current_step_index = 0
	tutorial_state_changed.emit()

func resume() -> void:
	enabled = true
	if current_chapter_id.is_empty():
		_select_next_chapter()
	_emit_current_step()

func get_current_step() -> Dictionary:
	if current_chapter_id.is_empty() or not CHAPTERS.has(current_chapter_id):
		return {}
	var steps: Array = CHAPTERS[current_chapter_id].get("steps", [])
	if current_step_index < 0 or current_step_index >= steps.size():
		return {}
	var step: Dictionary = steps[current_step_index].duplicate(true)
	step["chapter_id"] = current_chapter_id
	step["chapter_title"] = String(CHAPTERS[current_chapter_id].get("title", ""))
	step["step_number"] = current_step_index + 1
	step["step_count"] = steps.size()
	return step

func get_progress() -> Dictionary:
	var total_steps := 0
	for chapter: Dictionary in CHAPTERS.values():
		total_steps += chapter.get("steps", []).size()
	var handled := completed_steps.size() + skipped_steps.size()
	return {
		"enabled": enabled,
		"current_chapter": current_chapter_id,
		"current_step": get_current_step(),
		"completed_chapters": completed_chapters.size(),
		"total_chapters": CHAPTERS.size(),
		"handled_steps": handled,
		"total_steps": total_steps,
		"ratio": float(handled) / float(maxi(1, total_steps))
	}

func _select_next_chapter() -> void:
	var candidates: Array[String] = []
	var now := int(Time.get_unix_time_from_system())
	for chapter_id: String in CHAPTERS:
		if chapter_id in completed_chapters:
			continue
		var chapter: Dictionary = CHAPTERS[chapter_id]
		if int(chapter.get("required_level", 1)) > player_level:
			continue
		var required := String(chapter.get("requires_chapter", ""))
		if not required.is_empty() and required not in completed_chapters:
			continue
		if int(deferred_until.get(chapter_id, 0)) > now:
			continue
		candidates.append(chapter_id)
	if candidates.is_empty():
		if completed_chapters.size() >= CHAPTERS.size():
			tutorial_completed.emit()
		return
	candidates.sort_custom(func(a: String, b: String) -> bool:
		return int(CHAPTERS[a].get("order", 0)) < int(CHAPTERS[b].get("order", 0))
	)
	current_chapter_id = candidates.front()
	current_step_index = _first_unhandled_step(current_chapter_id)
	chapter_started.emit(current_chapter_id)

func _complete_current_chapter() -> void:
	var completed_id := current_chapter_id
	if completed_id not in completed_chapters:
		completed_chapters.append(completed_id)
	chapter_completed.emit(completed_id)
	current_chapter_id = ""
	current_step_index = 0
	_select_next_chapter()
	_emit_current_step()

func _first_unhandled_step(chapter_id: String) -> int:
	var steps: Array = CHAPTERS[chapter_id].get("steps", [])
	for index: int in steps.size():
		var step_id := String(steps[index].get("id", ""))
		if step_id not in completed_steps and step_id not in skipped_steps:
			return index
	return steps.size()

func _emit_current_step() -> void:
	var step := get_current_step()
	if enabled and not step.is_empty():
		step_presented.emit(step)

func _event_filter_matches(filter: Dictionary, payload: Dictionary) -> bool:
	for key: String in filter:
		if not payload.has(key) or payload[key] != filter[key]:
			return false
	return true

func _remember_event(event_name: String, payload: Dictionary) -> void:
	event_history.append({"event": event_name, "payload": payload.duplicate(true), "occurred_at": int(Time.get_unix_time_from_system())})
	while event_history.size() > 50:
		event_history.pop_front()

func serialize() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"current_chapter_id": current_chapter_id,
		"current_step_index": current_step_index,
		"completed_chapters": completed_chapters.duplicate(),
		"completed_steps": completed_steps.duplicate(),
		"skipped_steps": skipped_steps.duplicate(),
		"deferred_until": deferred_until.duplicate(true),
		"enabled": enabled,
		"player_level": player_level,
		"event_history": event_history.duplicate(true)
	}

func restore(data: Dictionary) -> Dictionary:
	current_chapter_id = String(data.get("current_chapter_id", ""))
	current_step_index = maxi(0, int(data.get("current_step_index", 0)))
	completed_chapters = _string_array(data.get("completed_chapters", []))
	completed_steps = _string_array(data.get("completed_steps", []))
	skipped_steps = _string_array(data.get("skipped_steps", []))
	deferred_until = data.get("deferred_until", {}).duplicate(true) if data.get("deferred_until", {}) is Dictionary else {}
	enabled = bool(data.get("enabled", true))
	player_level = maxi(1, int(data.get("player_level", 1)))
	event_history = data.get("event_history", []).duplicate(true) if data.get("event_history", []) is Array else []
	if not current_chapter_id.is_empty() and not CHAPTERS.has(current_chapter_id):
		current_chapter_id = ""
	if enabled and current_chapter_id.is_empty():
		_select_next_chapter()
	_emit_current_step()
	tutorial_state_changed.emit()
	return {"ok": true}

func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item: Variant in value:
			result.append(String(item))
	return result
