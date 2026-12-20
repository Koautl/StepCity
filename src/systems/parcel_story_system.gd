class_name StepCityParcelStories
extends RefCounted

## Lightweight narrative chapters tied to expansion and restoration events.

signal chapter_started(plot_id: String)
signal beat_completed(plot_id: String, beat_id: String)
signal chapter_completed(plot_id: String, reward: Dictionary)
signal state_changed

const SCHEMA_VERSION := 1
const CHAPTERS: Dictionary = {
	"pinewatch_corner": {
		"title": "The View from Pinewatch",
		"summary": "Reopen the old ridge trail and learn why its lookout mattered to the valley.",
		"guide": "Rowan",
		"color": "#4F845C",
		"beats": [
			{"id": "clear_ridge", "title": "A path through the pines", "description": "Clear two wood obstacles in Pinewatch Corner.", "metric": "obstacles_cleared", "target": 2, "reward": {"coins": 80}},
			{"id": "build_lodge", "title": "A warm trail welcome", "description": "Place one home or community building on the ridge.", "metric": "buildings_placed", "target": 1, "reward": {"marker_stake": 1}},
			{"id": "restore_lookout", "title": "The valley below", "description": "Restore Pinewatch Lookout.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 50}}
		],
		"chapter_reward": {"land_deed": 1, "city_xp": 90}
	},
	"sunrise_acres": {
		"title": "Fields at First Light",
		"summary": "Bring the sleepy sunflower rows back to life for the town baker.",
		"guide": "Mina",
		"color": "#E7B93F",
		"beats": [
			{"id": "open_rows", "title": "Wake the field", "description": "Clear two obstacles in Sunrise Acres.", "metric": "obstacles_cleared", "target": 2, "reward": {"coins": 40}},
			{"id": "morning_walk", "title": "Walk the boundary", "description": "Record 2,000 steps after unlocking the field.", "metric": "steps", "target": 2000, "reward": {"permit_fragment": 1}},
			{"id": "turn_sunwheel", "title": "Turn the Sunwheel", "description": "Restore the Sunwheel Mill.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 25}}
		],
		"chapter_reward": {"mallet": 1, "marker_stake": 1}
	},
	"appleblossom_row": {
		"title": "The Heritage Orchard",
		"summary": "Help the orchard keeper protect a tree planted by the town's founders.",
		"guide": "Eli",
		"color": "#D96950",
		"beats": [
			{"id": "prune_orchard", "title": "Careful pruning", "description": "Clear three orchard obstacles.", "metric": "obstacles_cleared", "target": 3, "reward": {"food": 5}},
			{"id": "orchard_home", "title": "Keeper's cottage", "description": "Place one home in Appleblossom Row.", "metric": "buildings_placed", "target": 1, "reward": {"coins": 90}},
			{"id": "heritage_bloom", "title": "A remembered spring", "description": "Restore the Heritage Apple Tree.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 45}}
		],
		"chapter_reward": {"land_deed": 1, "food": 8}
	},
	"cloudberry_rise": {
		"title": "Garden Above the Clouds",
		"summary": "Rebuild an ambitious hill garden where rare berries once grew.",
		"guide": "Nora",
		"color": "#B57BC7",
		"beats": [
			{"id": "clear_cloudberry", "title": "Find the terraces", "description": "Clear four obstacles on Cloudberry Rise.", "metric": "obstacles_cleared", "target": 4, "reward": {"coins": 180}},
			{"id": "garden_star", "title": "A garden destination", "description": "Earn 100 parcel mastery points here.", "metric": "mastery_points", "target": 100, "reward": {"survey_ticket": 1}},
			{"id": "restore_arbor", "title": "Cloudberries return", "description": "Restore the Cloudberry Arbor.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 100}}
		],
		"chapter_reward": {"land_deed": 2, "city_xp": 120}
	},
	"willowbend": {
		"title": "A Bridge for Willowbend",
		"summary": "Reconnect a quiet creek community to the village green.",
		"guide": "Owen",
		"color": "#5AA98C",
		"beats": [
			{"id": "clear_bank", "title": "Open the creek bank", "description": "Clear two water obstacles.", "metric": "obstacles_cleared", "target": 2, "reward": {"coins": 45}},
			{"id": "visit_bridge", "title": "Neighbors at the crossing", "description": "Visit two friend cities.", "metric": "friend_visits", "target": 2, "reward": {"neighbor_token": 2}},
			{"id": "repair_bridge", "title": "Crossing day", "description": "Restore Willow Footbridge.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 30}}
		],
		"chapter_reward": {"shovel": 1, "marker_stake": 1}
	},
	"village_northwest": {
		"title": "The First Green",
		"summary": "Set the foundations for a town powered by everyday movement.",
		"guide": "Maya",
		"color": "#67B95E",
		"beats": [
			{"id": "welcome_home", "title": "A place to begin", "description": "Complete onboarding.", "metric": "onboarding", "target": 1, "reward": {"coins": 50}},
			{"id": "first_house", "title": "First new neighbor", "description": "Place a home.", "metric": "buildings_placed", "target": 1, "reward": {"marker_stake": 1}},
			{"id": "first_steps", "title": "Movement builds", "description": "Sync 1,000 steps.", "metric": "steps", "target": 1000, "reward": {"permit_fragment": 1}}
		],
		"chapter_reward": {"land_deed": 1}
	},
	"village_northeast": {
		"title": "The Builder's Promise",
		"summary": "Turn the empty workshop green into a productive town quarter.",
		"guide": "Bo",
		"color": "#E8A94C",
		"beats": [
			{"id": "first_shop", "title": "Open for business", "description": "Place a shop.", "metric": "shops_placed", "target": 1, "reward": {"coins": 70}},
			{"id": "first_upgrade", "title": "Built to last", "description": "Upgrade one building.", "metric": "buildings_upgraded", "target": 1, "reward": {"mallet": 1}},
			{"id": "workshop_goal", "title": "A productive corner", "description": "Earn 30 mastery points here.", "metric": "mastery_points", "target": 30, "reward": {"city_xp": 20}}
		],
		"chapter_reward": {"saw": 1, "shovel": 1}
	},
	"cedar_gate": {
		"title": "Beyond Cedar Gate",
		"summary": "Open the eastern trail and welcome walkers into the high woods.",
		"guide": "Rowan",
		"color": "#477A50",
		"beats": [
			{"id": "clear_cedar", "title": "Trail work", "description": "Clear three wood obstacles.", "metric": "obstacles_cleared", "target": 3, "reward": {"coins": 100}},
			{"id": "trail_steps", "title": "Test the trail", "description": "Record 5,000 steps.", "metric": "steps", "target": 5000, "reward": {"permit_fragment": 1}},
			{"id": "raise_gate", "title": "Raise the arch", "description": "Restore Cedar Trail Gate.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 60}}
		],
		"chapter_reward": {"land_deed": 1, "saw": 1}
	},
	"honeybee_lane": {
		"title": "The Honeybee Welcome",
		"summary": "Protect a lively meadow and build a gentle home for its pollinators.",
		"guide": "Lina",
		"color": "#DDB33D",
		"beats": [
			{"id": "meadow_care", "title": "Care for the meadow", "description": "Clear two brush obstacles.", "metric": "obstacles_cleared", "target": 2, "reward": {"food": 4}},
			{"id": "flower_place", "title": "More flowers, please", "description": "Place two Nature items.", "metric": "nature_placed", "target": 2, "reward": {"coins": 80}},
			{"id": "honey_house", "title": "A safe hive", "description": "Restore Clover Honey House.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 40}}
		],
		"chapter_reward": {"permit_fragment": 2, "food": 6}
	},
	"village_southwest": {
		"title": "Garden Green",
		"summary": "Make a cheerful public garden where every neighbor can pause.",
		"guide": "Lina",
		"color": "#89C867",
		"beats": [
			{"id": "first_nature", "title": "Plant something", "description": "Place a Nature item.", "metric": "nature_placed", "target": 1, "reward": {"coins": 35}},
			{"id": "garden_pair", "title": "A little gathering", "description": "Place two decorations.", "metric": "decorations_placed", "target": 2, "reward": {"permit_fragment": 1}},
			{"id": "garden_mastery", "title": "Beloved green", "description": "Earn 25 parcel mastery points.", "metric": "mastery_points", "target": 25, "reward": {"city_xp": 18}}
		],
		"chapter_reward": {"shovel": 1}
	},
	"village_southeast": {
		"title": "The Old Station Sign",
		"summary": "Prepare the station green for the valley's future connections.",
		"guide": "Mina",
		"color": "#62AFCB",
		"beats": [
			{"id": "first_delivery", "title": "A delivery arrives", "description": "Sync a step delivery.", "metric": "deliveries", "target": 1, "reward": {"coins": 40}},
			{"id": "station_build", "title": "Build near the sign", "description": "Place one community building.", "metric": "community_placed", "target": 1, "reward": {"marker_stake": 1}},
			{"id": "station_visits", "title": "Traveling neighbors", "description": "Visit a friend city.", "metric": "friend_visits", "target": 1, "reward": {"neighbor_token": 1}}
		],
		"chapter_reward": {"survey_ticket": 1}
	},
	"bluewater_cove": {
		"title": "Market by the Blue Water",
		"summary": "Rebuild the old dock and invite trade back to the cove.",
		"guide": "Eli",
		"color": "#52B7C9",
		"beats": [
			{"id": "clear_cove", "title": "Tidy the shoreline", "description": "Clear three water obstacles.", "metric": "obstacles_cleared", "target": 3, "reward": {"coins": 120}},
			{"id": "cove_shop", "title": "A market returns", "description": "Place two shops.", "metric": "shops_placed", "target": 2, "reward": {"food": 8}},
			{"id": "dock_repair", "title": "Boats at the dock", "description": "Restore Bluewater Dock.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 90}}
		],
		"chapter_reward": {"land_deed": 1, "survey_ticket": 1}
	},
	"mossy_stone": {
		"title": "Stones with a Story",
		"summary": "Reveal the oldest garden walls in the valley and preserve them.",
		"guide": "Nora",
		"color": "#81916C",
		"beats": [
			{"id": "clear_terrace", "title": "Uncover the stones", "description": "Clear four ruin or stone obstacles.", "metric": "obstacles_cleared", "target": 4, "reward": {"coins": 180}},
			{"id": "terrace_mastery", "title": "Patient stewardship", "description": "Earn 120 parcel mastery points.", "metric": "mastery_points", "target": 120, "reward": {"land_deed": 1}},
			{"id": "wall_restore", "title": "Walls standing again", "description": "Restore Mossy Terrace Wall.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 140}}
		],
		"chapter_reward": {"survey_ticket": 2, "city_xp": 120}
	},
	"rosehill_gardens": {
		"title": "Roses on the Hill",
		"summary": "Return color to a terrace once famous for its evening walks.",
		"guide": "Lina",
		"color": "#D67599",
		"beats": [
			{"id": "clear_roses", "title": "Find the old beds", "description": "Clear three brush or ruin obstacles.", "metric": "obstacles_cleared", "target": 3, "reward": {"coins": 110}},
			{"id": "rose_walk", "title": "Evening walk", "description": "Record 4,000 steps.", "metric": "steps", "target": 4000, "reward": {"permit_fragment": 2}},
			{"id": "arbor_restore", "title": "Under the rose arbor", "description": "Restore Rosehill Arbor.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 70}}
		],
		"chapter_reward": {"land_deed": 1, "shovel": 1}
	},
	"silverstream_bank": {
		"title": "The Silverstream Crossing",
		"summary": "Make the river crossing safe and reconnect the southern paths.",
		"guide": "Owen",
		"color": "#609DB1",
		"beats": [
			{"id": "clear_stream", "title": "Guide the water", "description": "Clear four water or stone obstacles.", "metric": "obstacles_cleared", "target": 4, "reward": {"coins": 150}},
			{"id": "stream_neighbors", "title": "Meet at the bank", "description": "Visit four friend cities.", "metric": "friend_visits", "target": 4, "reward": {"neighbor_token": 3}},
			{"id": "ford_restore", "title": "Crossing restored", "description": "Restore Silverstream Ford.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 110}}
		],
		"chapter_reward": {"land_deed": 1, "marker_stake": 2}
	},
	"harborlight_bluff": {
		"title": "Light over the Valley",
		"summary": "Restore the harbor beacon and celebrate a fully connected valley.",
		"guide": "Maya",
		"color": "#4CA6B8",
		"beats": [
			{"id": "clear_bluff", "title": "The final path", "description": "Clear five obstacles on Harborlight Bluff.", "metric": "obstacles_cleared", "target": 5, "reward": {"coins": 300}},
			{"id": "bluff_mastery", "title": "A worthy overlook", "description": "Earn 200 parcel mastery points.", "metric": "mastery_points", "target": 200, "reward": {"survey_ticket": 2}},
			{"id": "light_beacon", "title": "Harborlight shines", "description": "Restore Harborlight Beacon.", "metric": "landmarks_restored", "target": 1, "reward": {"city_xp": 250}}
		],
		"chapter_reward": {"land_deed": 2, "city_xp": 300}
	}
}

var active_chapters: Array[String] = []
var completed_chapters: Array[String] = []
var progress: Dictionary = {}
var claimed_rewards: Array[String] = []
var history: Array[Dictionary] = []

func initialize() -> void:
	active_chapters.clear()
	completed_chapters.clear()
	progress.clear()
	claimed_rewards.clear()
	history.clear()
	for plot_id: String in StepCityPlotCatalog.STARTER_PLOTS:
		start_chapter(plot_id)
	state_changed.emit()

func start_chapter(plot_id: String) -> Dictionary:
	if not CHAPTERS.has(plot_id):
		return {"ok": false, "reason": "unknown_chapter"}
	if plot_id in active_chapters or plot_id in completed_chapters:
		return {"ok": true, "duplicate": true}
	active_chapters.append(plot_id)
	progress[plot_id] = {}
	chapter_started.emit(plot_id)
	state_changed.emit()
	return {"ok": true, "plot_id": plot_id}

func record_metric(plot_id: String, metric: String, amount: int) -> Dictionary:
	if plot_id not in active_chapters or amount <= 0:
		return {"ok": false, "reason": "chapter_inactive"}
	var chapter: Dictionary = CHAPTERS[plot_id]
	var plot_progress: Dictionary = progress.get(plot_id, {})
	var newly_completed: Array[String] = []
	for beat: Dictionary in chapter.get("beats", []):
		if String(beat.get("metric", "")) != metric:
			continue
		var beat_id := String(beat.get("id", ""))
		var previous := int(plot_progress.get(beat_id, 0))
		var next := mini(int(beat.get("target", 1)), previous + amount)
		plot_progress[beat_id] = next
		if previous < int(beat.get("target", 1)) and next >= int(beat.get("target", 1)):
			newly_completed.append(beat_id)
			beat_completed.emit(plot_id, beat_id)
	progress[plot_id] = plot_progress
	var complete := _chapter_complete(plot_id)
	if complete:
		active_chapters.erase(plot_id)
		completed_chapters.append(plot_id)
		chapter_completed.emit(plot_id, Dictionary(chapter.get("chapter_reward", {})).duplicate(true))
	history.append({"plot_id": plot_id, "metric": metric, "amount": amount, "newly_completed": newly_completed, "at": int(Time.get_unix_time_from_system())})
	if history.size() > 200:
		history.pop_front()
	state_changed.emit()
	return {"ok": true, "plot_id": plot_id, "newly_completed": newly_completed, "chapter_complete": complete}

func get_view(plot_id: String) -> Dictionary:
	if not CHAPTERS.has(plot_id):
		return {}
	var view: Dictionary = CHAPTERS[plot_id].duplicate(true)
	view["plot_id"] = plot_id
	view["active"] = plot_id in active_chapters
	view["complete"] = plot_id in completed_chapters
	view["reward_claimed"] = plot_id in claimed_rewards
	var completed_count := 0
	var beat_views: Array[Dictionary] = []
	for beat: Dictionary in view.get("beats", []):
		var beat_view := beat.duplicate(true)
		var current := int(progress.get(plot_id, {}).get(String(beat.get("id", "")), 0))
		var target := int(beat.get("target", 1))
		beat_view["current"] = current
		beat_view["complete"] = current >= target
		beat_view["progress"] = clampf(float(current) / float(maxi(1, target)), 0.0, 1.0)
		if bool(beat_view["complete"]):
			completed_count += 1
		beat_views.append(beat_view)
	view["beats"] = beat_views
	view["completed_beats"] = completed_count
	view["progress"] = float(completed_count) / float(maxi(1, beat_views.size()))
	return view

func claim_chapter_reward(plot_id: String, expansion: StepCityPlotExpansion) -> Dictionary:
	if plot_id not in completed_chapters:
		return {"ok": false, "reason": "chapter_incomplete"}
	if plot_id in claimed_rewards:
		return {"ok": false, "reason": "already_claimed"}
	var reward: Dictionary = CHAPTERS[plot_id].get("chapter_reward", {})
	var material_reward: Dictionary = {}
	var primary_reward: Dictionary = {}
	for resource_id: String in reward:
		if resource_id in StepCityPlotExpansion.MATERIAL_IDS:
			material_reward[resource_id] = int(reward[resource_id])
		else:
			primary_reward[resource_id] = int(reward[resource_id])
	expansion.grant_materials(material_reward, "parcel_story", "story:%s" % plot_id)
	claimed_rewards.append(plot_id)
	state_changed.emit()
	return {"ok": true, "plot_id": plot_id, "reward": reward, "material_reward": material_reward, "primary_reward": primary_reward}

func get_active_views() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for plot_id: String in active_chapters:
		result.append(get_view(plot_id))
	return result

func get_summary() -> Dictionary:
	return {"active": active_chapters.size(), "completed": completed_chapters.size(), "claimed": claimed_rewards.size(), "total": CHAPTERS.size(), "ratio": float(completed_chapters.size()) / float(CHAPTERS.size())}

func serialize() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "active_chapters": active_chapters.duplicate(), "completed_chapters": completed_chapters.duplicate(), "progress": progress.duplicate(true), "claimed_rewards": claimed_rewards.duplicate(), "history": history.duplicate(true)}

func restore(data: Dictionary) -> Dictionary:
	if data.is_empty():
		initialize()
		return {"ok": true, "initialized": true}
	active_chapters = _chapter_array(data.get("active_chapters", []))
	completed_chapters = _chapter_array(data.get("completed_chapters", []))
	progress = Dictionary(data.get("progress", {})).duplicate(true) if data.get("progress", {}) is Dictionary else {}
	claimed_rewards = _chapter_array(data.get("claimed_rewards", []))
	history.clear()
	for entry: Variant in data.get("history", []):
		if entry is Dictionary:
			history.append(Dictionary(entry).duplicate(true))
	state_changed.emit()
	return {"ok": true}

func _chapter_complete(plot_id: String) -> bool:
	for beat: Dictionary in CHAPTERS[plot_id].get("beats", []):
		if int(progress.get(plot_id, {}).get(String(beat.get("id", "")), 0)) < int(beat.get("target", 1)):
			return false
	return true

func _chapter_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item: Variant in value:
			var plot_id := String(item)
			if CHAPTERS.has(plot_id):
				result.append(plot_id)
	return result
