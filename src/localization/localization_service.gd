class_name StepCityLocalization
extends RefCounted

## Lightweight launch localization facade with interpolation and plural helpers.

signal locale_changed(locale: String)
signal missing_key(key: String, locale: String)

const DEFAULT_LOCALE := "en"
const STRINGS: Dictionary = {
	"en": {
		"app.title": "StepCity", "nav.city": "City", "nav.build": "Build", "nav.goals": "Goals", "nav.friends": "Friends",
		"city.tap_building": "Tap a building to inspect it", "city.daily_activity": "Daily activity", "city.collect": "Collect", "city.upgrade": "Upgrade", "city.move": "Move", "city.rotate": "Rotate",
		"wallet.coins": "Coins", "wallet.strides": "Strides", "wallet.gems": "Gems", "wallet.wood": "Wood", "wallet.stone": "Stone", "wallet.food": "Food",
		"build.title": "Build something wonderful", "build.locked_level": "Unlocks at level {level}", "build.owned": "Owned: {count}", "build.place_hint": "Tap a free tile to place {name}",
		"quests.title": "Town goals", "quests.subtitle": "Small goals make a lively city.", "quests.claim": "Claim", "quests.claimed": "Claimed", "quests.in_progress": "In progress",
		"friends.title": "Neighbors", "friends.add": "Add friend", "friends.visit": "Visit", "friends.code": "Your friend code", "friends.empty": "Your neighborhood is waiting.",
		"health.title": "Daily activity", "health.deliver": "Deliver Strides", "health.permission": "Connect activity", "health.private": "Exact step totals stay private from friends.",
		"onboarding.eyebrow": "STEP CITY", "onboarding.title": "Your movement builds a world.", "onboarding.start": "Start building",
		"settings.title": "Settings & privacy", "settings.motion": "Reduce interface motion", "settings.music": "Music", "settings.effects": "Sound effects", "settings.haptics": "Haptics",
		"common.close": "Close", "common.back": "Back", "common.cancel": "Cancel", "common.confirm": "Confirm", "common.retry": "Try again", "common.loading": "Loading…",
		"error.offline": "You are offline. Your changes will sync later.", "error.generic": "Something went wrong. Please try again.", "error.not_enough": "You need more {resource}.",
		"toast.build_complete": "{name} is ready!", "toast.upgrade_complete": "Upgrade complete!", "toast.quest_complete": "Goal complete!", "toast.level_up": "Welcome to level {level}!"
	}
}

var locale := DEFAULT_LOCALE
var fallback_locale := DEFAULT_LOCALE
var runtime_overrides: Dictionary = {}

func set_locale(value: String) -> void:
	var normalized := value.to_lower().replace("_", "-").get_slice("-", 0)
	locale = normalized if STRINGS.has(normalized) else fallback_locale
	locale_changed.emit(locale)

func translate(key: String, variables: Dictionary = {}) -> String:
	var value := ""
	if runtime_overrides.get(locale, {}).has(key): value = String(runtime_overrides[locale][key])
	elif STRINGS.get(locale, {}).has(key): value = String(STRINGS[locale][key])
	elif STRINGS.get(fallback_locale, {}).has(key): value = String(STRINGS[fallback_locale][key])
	else: missing_key.emit(key, locale); return key
	for variable: String in variables: value = value.replace("{%s}" % variable, String(variables[variable]))
	return value

func plural(key_one: String, key_other: String, count: int, variables: Dictionary = {}) -> String:
	var values := variables.duplicate(true); values["count"] = count
	return translate(key_one if count == 1 else key_other, values)

func register_overrides(target_locale: String, values: Dictionary) -> Dictionary:
	if values.size() > 500: return {"ok": false, "reason": "too_many_overrides"}
	if not runtime_overrides.has(target_locale): runtime_overrides[target_locale] = {}
	for key: String in values:
		var text := String(values[key])
		if key.length() <= 100 and text.length() <= 500: runtime_overrides[target_locale][key] = text
	return {"ok": true}

func format_number(value: int) -> String: return StepCityComponents.format_number(value)
func format_duration(seconds: int) -> String:
	var safe := maxi(0, seconds); var hours := safe / 3600; var minutes := (safe % 3600) / 60; var remaining := safe % 60
	if hours > 0: return "%dh %02dm" % [hours, minutes]
	if minutes > 0: return "%dm %02ds" % [minutes, remaining]
	return "%ds" % remaining

func get_supported_locales() -> Array[String]:
	var result: Array[String] = []
	for key: String in STRINGS:
		result.append(key)
	return result

func audit_locale(target_locale: String) -> Dictionary:
	var baseline: Dictionary = STRINGS[fallback_locale]; var target: Dictionary = STRINGS.get(target_locale, {}); var missing: Array[String] = []; var extra: Array[String] = []
	for key: String in baseline:
		if not target.has(key): missing.append(key)
	for key: String in target:
		if not baseline.has(key): extra.append(key)
	return {"locale": target_locale, "complete": missing.is_empty(), "missing": missing, "extra": extra, "coverage": float(baseline.size() - missing.size()) / float(maxi(1, baseline.size()))}
