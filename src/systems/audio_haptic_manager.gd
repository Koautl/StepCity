class_name StepCityAudioHaptics
extends Node

## Centralized audio and haptic policy. Callers use semantic cue names; missing
## streams fail quietly so the game remains functional before final audio assets land.

signal settings_changed(settings: Dictionary)
signal cue_played(cue: String)

const CUE_PATHS: Dictionary = {
	"tap": "res://assets/audio/ui_tap.ogg", "confirm": "res://assets/audio/ui_confirm.ogg",
	"cancel": "res://assets/audio/ui_cancel.ogg", "coin": "res://assets/audio/coin_collect.ogg",
	"stride": "res://assets/audio/stride_delivery.ogg", "build": "res://assets/audio/build_complete.ogg",
	"upgrade": "res://assets/audio/upgrade_complete.ogg", "quest": "res://assets/audio/quest_complete.ogg",
	"level_up": "res://assets/audio/level_up.ogg", "error": "res://assets/audio/ui_error.ogg",
	"friend": "res://assets/audio/friend_arrival.ogg", "production": "res://assets/audio/production_ready.ogg"
}

const HAPTIC_DURATIONS: Dictionary = {"tap": 12, "confirm": 22, "cancel": 16, "coin": 18, "stride": 32, "build": 36, "upgrade": 45, "quest": 42, "level_up": 70, "error": 55, "friend": 24, "production": 28}

var music_enabled := true
var effects_enabled := true
var haptics_enabled := true
var music_volume := 0.72
var effects_volume := 0.84
var _effect_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _stream_cache: Dictionary = {}
var _last_cue_at: Dictionary = {}

func _ready() -> void:
	_music_player = AudioStreamPlayer.new(); _music_player.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"; add_child(_music_player)
	for _index: int in 6:
		var player := AudioStreamPlayer.new(); player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"; add_child(player); _effect_players.append(player)
	_apply_volumes()

func play(cue: String, allow_overlap: bool = true) -> bool:
	if not effects_enabled or not CUE_PATHS.has(cue): return false
	var now := Time.get_ticks_msec()
	if not allow_overlap and now - int(_last_cue_at.get(cue, 0)) < 120: return false
	var stream := _load_stream(cue)
	if stream == null: return false
	var player := _available_effect_player()
	if player == null: return false
	player.stream = stream; player.volume_db = linear_to_db(effects_volume); player.play(); _last_cue_at[cue] = now
	if haptics_enabled: _vibrate(cue)
	cue_played.emit(cue); return true

func play_music(path: String, fade_seconds: float = 0.7) -> bool:
	if not ResourceLoader.exists(path): return false
	var stream: AudioStream = load(path)
	if stream == null: return false
	_music_player.stream = stream; _music_player.volume_db = -50.0; _music_player.play()
	if music_enabled:
		var tween := create_tween(); tween.tween_property(_music_player, "volume_db", linear_to_db(music_volume), maxf(0.05, fade_seconds))
	return true

func stop_music(fade_seconds: float = 0.5) -> void:
	if not _music_player.playing: return
	var tween := create_tween(); tween.tween_property(_music_player, "volume_db", -50.0, maxf(0.05, fade_seconds)); tween.tween_callback(_music_player.stop)

func set_music_enabled(value: bool) -> void:
	music_enabled = value
	if value and _music_player.stream != null and not _music_player.playing: _music_player.play()
	elif not value: _music_player.stop()
	_emit_settings()

func set_effects_enabled(value: bool) -> void:
	effects_enabled = value
	if not value:
		for player: AudioStreamPlayer in _effect_players: player.stop()
	_emit_settings()

func set_haptics_enabled(value: bool) -> void: haptics_enabled = value; _emit_settings()
func set_music_volume(value: float) -> void: music_volume = clampf(value, 0.0, 1.0); _apply_volumes(); _emit_settings()
func set_effects_volume(value: float) -> void: effects_volume = clampf(value, 0.0, 1.0); _apply_volumes(); _emit_settings()

func _load_stream(cue: String) -> AudioStream:
	if _stream_cache.has(cue): return _stream_cache[cue]
	var path := String(CUE_PATHS[cue])
	if not ResourceLoader.exists(path): return null
	var stream: AudioStream = load(path); _stream_cache[cue] = stream; return stream

func _available_effect_player() -> AudioStreamPlayer:
	for player: AudioStreamPlayer in _effect_players:
		if not player.playing: return player
	return _effect_players[0] if not _effect_players.is_empty() else null

func _vibrate(cue: String) -> void:
	if OS.has_feature("mobile"): Input.vibrate_handheld(int(HAPTIC_DURATIONS.get(cue, 18)))

func _apply_volumes() -> void:
	if _music_player != null: _music_player.volume_db = linear_to_db(maxf(0.0001, music_volume))
	for player: AudioStreamPlayer in _effect_players: player.volume_db = linear_to_db(maxf(0.0001, effects_volume))

func _emit_settings() -> void: settings_changed.emit(serialize())

func serialize() -> Dictionary:
	return {"music_enabled": music_enabled, "effects_enabled": effects_enabled, "haptics_enabled": haptics_enabled, "music_volume": music_volume, "effects_volume": effects_volume}

func restore(data: Dictionary) -> void:
	music_enabled = bool(data.get("music_enabled", true)); effects_enabled = bool(data.get("effects_enabled", true)); haptics_enabled = bool(data.get("haptics_enabled", true)); music_volume = clampf(float(data.get("music_volume", 0.72)), 0.0, 1.0); effects_volume = clampf(float(data.get("effects_volume", 0.84)), 0.0, 1.0); _apply_volumes(); _emit_settings()
