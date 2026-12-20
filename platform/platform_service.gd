extends Node
## Autoload singleton ("Platform") isolating mobile/desktop differences,
## safe-area insets, user:// versioned atomic persistence (v2), audio bus routing,
## deep-link parsing, and store/invite hooks.

signal safe_area_changed(margins: Dictionary)
signal pronunciation_requested(word_text: String, ipa: String, audio_path: String, mode: String)
signal settings_changed(settings: Dictionary)
signal gpgs_status_changed(is_signed_in: bool, status_text: String)

const GpgsBridgeScript = preload("res://platform/gpgs_service.gd")

const SAVE_PATH := "user://player_stats.json"
const SAVE_VERSION := 2
const DEFAULT_RELAY_URL := "wss://vocab-game-relay-server.onrender.com"
const LEGACY_LOCAL_RELAY_URL := "ws://127.0.0.1:8765"

const BADGE_NAMES := {
	"first_win": "First Word!",
	"perfect_run": "Perfect Session",
	"streak_5": "5-Streak Fire",
	"boss_slayer": "Boss Slayer",
	"a1_a2_starter": "Rising Explorer",
	"advanced_scholar": "Word Scholar",
	"word_collector_15": "15 Words Mastered",
	"word_collector_50": "50 Words Mastered",
}

var _adapter: PlatformAdapter
var _simulated_safe_area: Dictionary = {}
var _force_touch_override: int = -1  # -1 = auto, 0 = desktop, 1 = touch
var _cached_stats: Dictionary = {}
var _stats_dirty := false
var _save_flush_count := 0
var gpgs: GpgsBridgeScript


func _ready() -> void:
	_select_adapter()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_size_changed)
	_cached_stats = load_stats()
	apply_audio_settings(_cached_stats.get("settings", default_settings()))
	gpgs = GpgsBridgeScript.new()
	gpgs.name = "GpgsBridge"
	add_child(gpgs)
	gpgs.sign_in_changed.connect(func(signed_in: bool, _p_name: String) -> void:
		if signed_in:
			_sync_progress_to_gpgs()
		gpgs_status_changed.emit(signed_in, gpgs.get_status_text())
	)
	gpgs.status_updated.connect(func(txt: String) -> void:
		gpgs_status_changed.emit(gpgs.is_signed_in(), txt)
	)
	gpgs.initialize_and_auto_sign_in.call_deferred()


func is_gpgs_available() -> bool:
	return gpgs != null and gpgs.is_available()


func set_gpgs_override(mode: int) -> void:
	if gpgs != null:
		gpgs.set_available_override(mode)
		gpgs_status_changed.emit(gpgs.is_signed_in(), gpgs.get_status_text())


func is_gpgs_signed_in() -> bool:
	return gpgs != null and gpgs.is_signed_in()


func get_gpgs_status_text() -> String:
	return gpgs.get_status_text() if gpgs != null else "Play Games: Not connected"


func gpgs_sign_in() -> void:
	if gpgs != null:
		gpgs.sign_in()


func show_gpgs_achievements() -> void:
	if gpgs != null:
		gpgs.show_achievements()


func show_gpgs_leaderboards() -> void:
	if gpgs != null:
		gpgs.show_leaderboards()


func get_gpgs_bridge() -> GpgsBridgeScript:
	return gpgs


func _select_adapter() -> void:
	if OS.has_feature("android") or OS.has_feature("ios"):
		_adapter = MobileAdapter.new()
	else:
		_adapter = DesktopAdapter.new()


func is_mobile_os() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")


func is_touch_primary() -> bool:
	if _force_touch_override == 0:
		return false
	if _force_touch_override == 1:
		return true
	return _adapter.is_touch_primary()


func set_touch_override(mode: int) -> void:
	_force_touch_override = mode


func set_simulated_safe_area(margins: Dictionary) -> void:
	_simulated_safe_area = margins.duplicate()
	safe_area_changed.emit(get_safe_area_margins())


func get_safe_area_margins() -> Dictionary:
	if not _simulated_safe_area.is_empty():
		return _simulated_safe_area.duplicate()
	var vp := get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	return _adapter.get_safe_area_insets(vp_size)


func trigger_haptic(kind: StringName) -> void:
	_adapter.trigger_haptic(kind)


func play_pronunciation(word_text: String, ipa: String, audio_path: String = "") -> String:
	if not audio_path.is_empty() and ResourceLoader.exists(audio_path):
		pronunciation_requested.emit(word_text, ipa, audio_path, "stream")
		return "stream"
	var mode := _adapter.play_pronunciation(word_text, ipa)
	pronunciation_requested.emit(word_text, ipa, audio_path, mode)
	return mode


func set_sound_muted(muted: bool) -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, muted)


func is_sound_muted() -> bool:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx == -1:
		return false
	return AudioServer.is_bus_mute(master_idx)


func set_bus_linear_volume(bus_name: StringName, linear_val: float) -> void:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		return
	var clamped := clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_idx, clamped <= 0.0)
	if clamped > 0.0:
		AudioServer.set_bus_volume_linear(bus_idx, clamped)


func apply_audio_settings(s: Dictionary) -> void:
	set_bus_linear_volume(&"Music", float(s.get("music_vol", 0.75)))
	set_bus_linear_volume(&"SFX", float(s.get("sfx_vol", 0.90)))
	set_bus_linear_volume(&"Voice", float(s.get("voice_vol", 1.0)))


func default_settings() -> Dictionary:
	return {
		"music_vol": 0.75,
		"sfx_vol": 0.90,
		"voice_vol": 1.0,
		"reduce_motion": false,
		"large_text": false,
		"relay_url": DEFAULT_RELAY_URL,
		"player_name": "Player 1",
	}


func get_settings() -> Dictionary:
	if _cached_stats.is_empty():
		_cached_stats = load_stats()
	var s: Dictionary = _cached_stats.get("settings", default_settings())
	return s.duplicate(true)


func get_saved_player_name() -> String:
	var saved := str(get_settings().get("player_name", "Player 1")).strip_edges()
	return saved if not saved.is_empty() else "Player 1"


func set_saved_player_name(pname: String) -> void:
	var clean := pname.strip_edges()
	if clean.length() > 24:
		clean = clean.substr(0, 24).strip_edges()
	if clean.is_empty() or clean == get_saved_player_name():
		return
	update_settings({"player_name": clean})


func get_saved_relay_url() -> String:
	var saved := WsRelayTransport.normalize_relay_url(str(get_settings().get("relay_url", DEFAULT_RELAY_URL)))
	return saved if not saved.is_empty() else DEFAULT_RELAY_URL


func set_saved_relay_url(url: String) -> void:
	var clean := WsRelayTransport.normalize_relay_url(url)
	if clean.is_empty() or clean == get_saved_relay_url():
		return
	update_settings({"relay_url": clean})


func update_settings(new_settings: Dictionary) -> void:
	if _cached_stats.is_empty():
		_cached_stats = load_stats()
	var merged := default_settings()
	var existing: Variant = _cached_stats.get("settings", {})
	if existing is Dictionary:
		for k: Variant in (existing as Dictionary).keys():
			merged[k] = (existing as Dictionary)[k]
	for k: Variant in new_settings.keys():
		merged[k] = new_settings[k]
	_cached_stats["settings"] = merged
	apply_audio_settings(merged)
	save_stats(_cached_stats)
	settings_changed.emit(merged.duplicate(true))


func record_word_result(word_id: String, solved: bool) -> void:
	if word_id.is_empty():
		return
	if _cached_stats.is_empty():
		_cached_stats = load_stats()
	var mastery: Dictionary = _cached_stats.get("word_mastery", {})
	var rec: Dictionary = mastery.get(word_id, {"seen": 0, "solved": 0, "missed": 0})
	rec["seen"] = int(rec.get("seen", 0)) + 1
	if solved:
		rec["solved"] = int(rec.get("solved", 0)) + 1
	else:
		rec["missed"] = int(rec.get("missed", 0)) + 1
	mastery[word_id] = rec
	_cached_stats["word_mastery"] = mastery
	_stats_dirty = true


func get_mastered_count() -> int:
	if _cached_stats.is_empty():
		_cached_stats = load_stats()
	var mastery: Dictionary = _cached_stats.get("word_mastery", {})
	var count := 0
	for k: Variant in mastery.keys():
		var rec: Dictionary = mastery[k]
		if int(rec.get("solved", 0)) > 0 and int(rec.get("solved", 0)) >= int(rec.get("missed", 0)):
			count += 1
	return count


func get_word_mastery_map() -> Dictionary:
	if _cached_stats.is_empty():
		_cached_stats = load_stats()
	return (_cached_stats.get("word_mastery", {}) as Dictionary).duplicate(true)


func record_session_summary(session_score: int, session_streak: int, solved_count: int, total_count: int, topic_filter: String, solved_boss: bool, solved_cefrs: Array[String]) -> Array[String]:
	if _cached_stats.is_empty():
		_cached_stats = load_stats()
	_cached_stats["best_score"] = maxi(int(_cached_stats.get("best_score", 0)), session_score)
	_cached_stats["best_streak"] = maxi(int(_cached_stats.get("best_streak", 0)), session_streak)
	_cached_stats["sessions_played"] = int(_cached_stats.get("sessions_played", 0)) + 1

	if topic_filter != "All" and topic_filter != "Review Missed" and total_count > 0:
		var ratio := float(solved_count) / float(total_count)
		var stars := 0
		if ratio >= 0.99:
			stars = 3
		elif ratio >= 0.65:
			stars = 2
		elif ratio >= 0.35:
			stars = 1
		var topic_stars: Dictionary = _cached_stats.get("topic_stars", {})
		topic_stars[topic_filter] = maxi(int(topic_stars.get(topic_filter, 0)), stars)
		_cached_stats["topic_stars"] = topic_stars

	var badges: Array = _cached_stats.get("badges", [])
	var newly_unlocked: Array[String] = []
	var check_unlock := func(bid: String, cond: bool) -> void:
		if cond and not badges.has(bid):
			badges.append(bid)
			newly_unlocked.append(bid)

	check_unlock.call("first_win", solved_count >= 1)
	check_unlock.call("perfect_run", total_count >= 5 and solved_count == total_count)
	check_unlock.call("streak_5", session_streak >= 5)
	check_unlock.call("boss_slayer", solved_boss)
	check_unlock.call("a1_a2_starter", ("A1" in solved_cefrs) or ("A2" in solved_cefrs))
	check_unlock.call("advanced_scholar", ("C1" in solved_cefrs) or ("C2" in solved_cefrs))
	var mastered := get_mastered_count()
	check_unlock.call("word_collector_15", mastered >= 15)
	check_unlock.call("word_collector_50", mastered >= 50)

	_cached_stats["badges"] = badges
	save_stats(_cached_stats)
	_sync_progress_to_gpgs()
	return newly_unlocked


func _sync_progress_to_gpgs() -> void:
	if gpgs == null or not gpgs.is_available() or not gpgs.is_signed_in():
		return
	if _cached_stats.is_empty():
		_cached_stats = load_stats()
	var badges: Array = _cached_stats.get("badges", []) as Array
	gpgs.sync_unlocked_achievements(badges)
	var prev_steps: Dictionary = (_cached_stats.get("gpgs_synced_steps", {}) as Dictionary).duplicate(true)
	var next_steps: Dictionary = gpgs.sync_incremental_achievements(get_mastered_count(), prev_steps)
	if next_steps != prev_steps:
		_cached_stats["gpgs_synced_steps"] = next_steps
		save_stats(_cached_stats)
	gpgs.submit_scores(int(_cached_stats.get("best_score", 0)), int(_cached_stats.get("best_streak", 0)))


func parse_join_code_from_url(raw: String) -> String:
	var s := raw.strip_edges()
	var idx := s.find("code=")
	if idx == -1:
		return ""
	var tail := s.substr(idx + 5)
	var amp := tail.find("&")
	if amp != -1:
		tail = tail.substr(0, amp)
	return tail.uri_decode().strip_edges().to_upper()


func get_pending_deep_link_code() -> String:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for i: int in range(all_args.size()):
		var arg := all_args[i]
		if arg == "--join-code" and i + 1 < all_args.size():
			return all_args[i + 1].strip_edges().to_upper()
		if arg.begins_with("vocabgame://"):
			return parse_join_code_from_url(arg)
	return ""


func save_stats(stats: Dictionary) -> Error:
	var payload := stats.duplicate(true)
	payload["version"] = SAVE_VERSION
	_cached_stats = payload.duplicate(true)
	_stats_dirty = false
	_save_flush_count += 1
	return _save_json_atomic(SAVE_PATH, payload)


func flush_stats() -> Error:
	if not _stats_dirty or _cached_stats.is_empty():
		return OK
	return save_stats(_cached_stats)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush_stats()


func _exit_tree() -> void:
	flush_stats()


func load_stats() -> Dictionary:
	if _stats_dirty and not _cached_stats.is_empty():
		flush_stats()
	var loaded := _load_json_safe(SAVE_PATH)
	if loaded.is_empty():
		return _default_save_v2()
	_cached_stats = loaded.duplicate(true)
	_stats_dirty = false
	return loaded


func _default_save_v2() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"best_score": 0,
		"best_streak": 0,
		"sessions_played": 0,
		"word_mastery": {},
		"topic_stars": {},
		"badges": [],
		"gpgs_synced_steps": {},
		"settings": default_settings(),
	}


func migrate_save_data(raw: Dictionary) -> Dictionary:
	if not raw.has("version"):
		return _default_save_v2()
	var v := int(raw.get("version", 1))
	if v > SAVE_VERSION:
		push_warning("Refusing save from newer version %d (supported <= %d)" % [v, SAVE_VERSION])
		return _default_save_v2()

	var data := raw.duplicate(true)
	if v == 1:
		data = _migrate_v1_to_v2(data)
		v = 2
	data["version"] = v
	data["best_score"] = int(data.get("best_score", 0))
	data["best_streak"] = int(data.get("best_streak", 0))
	data["sessions_played"] = int(data.get("sessions_played", 0))
	if not (data.get("word_mastery") is Dictionary):
		data["word_mastery"] = {}
	if not (data.get("topic_stars") is Dictionary):
		data["topic_stars"] = {}
	if not (data.get("badges") is Array):
		data["badges"] = []
	if not (data.get("gpgs_synced_steps") is Dictionary):
		data["gpgs_synced_steps"] = {}
	var merged_settings := default_settings()
	var raw_settings: Variant = data.get("settings", {})
	if raw_settings is Dictionary:
		for k: Variant in (raw_settings as Dictionary).keys():
			merged_settings[k] = (raw_settings as Dictionary)[k]
	var saved_relay := WsRelayTransport.normalize_relay_url(str(merged_settings.get("relay_url", "")))
	if saved_relay.is_empty() or saved_relay == LEGACY_LOCAL_RELAY_URL:
		merged_settings["relay_url"] = DEFAULT_RELAY_URL
	else:
		merged_settings["relay_url"] = saved_relay
	data["settings"] = merged_settings
	return data


func _migrate_v1_to_v2(d: Dictionary) -> Dictionary:
	var out := _default_save_v2()
	out["best_score"] = int(d.get("best_score", 0))
	out["best_streak"] = int(d.get("best_streak", 0))
	out["sessions_played"] = int(d.get("sessions_played", 0))
	return out


func _save_json_atomic(path: String, data: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var ok := f.store_string(JSON.stringify(data))
	f.close()
	if not ok:
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak"))
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


func _load_json_safe(path: String) -> Dictionary:
	for candidate: String in [path, path + ".bak"]:
		if FileAccess.file_exists(candidate):
			var raw := FileAccess.get_file_as_string(candidate)
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary and (parsed as Dictionary).has("version"):
				return migrate_save_data(parsed as Dictionary)
	return {}


func _on_viewport_size_changed() -> void:
	safe_area_changed.emit(get_safe_area_margins())
