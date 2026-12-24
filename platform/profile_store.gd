class_name ProfileStore
extends RefCounted
## Deep persistence module for career stats, word mastery, topic stars, badges,
## atomic versioned JSON writes, and player preferences behind an injectable save path.

signal settings_changed(settings: Dictionary)

const DEFAULT_SAVE_PATH := "user://player_stats.json"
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

var _save_path := DEFAULT_SAVE_PATH
var _cached_stats: Dictionary = {}
var _stats_dirty := false
var _save_flush_count := 0


func _init(save_path: String = DEFAULT_SAVE_PATH) -> void:
	_save_path = save_path if not save_path.strip_edges().is_empty() else DEFAULT_SAVE_PATH


func get_flush_count() -> int:
	return _save_flush_count


func _ensure_loaded() -> void:
	if _cached_stats.is_empty():
		_cached_stats = load_stats()


static func _merge_settings(raw_settings: Variant, overrides: Dictionary = {}) -> Dictionary:
	var merged := default_settings()
	if raw_settings is Dictionary:
		for k: Variant in (raw_settings as Dictionary).keys():
			merged[k] = (raw_settings as Dictionary)[k]
	for k: Variant in overrides.keys():
		merged[k] = overrides[k]
	return merged


static func default_settings() -> Dictionary:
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
	_ensure_loaded()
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
	var saved := RelayWakeHelper.normalize_relay_url(str(get_settings().get("relay_url", DEFAULT_RELAY_URL)))
	return saved if not saved.is_empty() else DEFAULT_RELAY_URL


func set_saved_relay_url(url: String) -> void:
	var clean := RelayWakeHelper.normalize_relay_url(url)
	if clean.is_empty() or clean == get_saved_relay_url():
		return
	update_settings({"relay_url": clean})


func update_settings(new_settings: Dictionary) -> void:
	_ensure_loaded()
	var merged := _merge_settings(_cached_stats.get("settings", {}), new_settings)
	_cached_stats["settings"] = merged
	save_stats(_cached_stats)
	settings_changed.emit(merged.duplicate(true))


func record_word_result(word_id: String, solved: bool) -> void:
	if word_id.is_empty():
		return
	_ensure_loaded()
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
	_ensure_loaded()
	var mastery: Dictionary = _cached_stats.get("word_mastery", {})
	var count := 0
	for k: Variant in mastery.keys():
		var rec: Dictionary = mastery[k]
		if int(rec.get("solved", 0)) > 0 and int(rec.get("solved", 0)) >= int(rec.get("missed", 0)):
			count += 1
	return count


func get_word_mastery_map() -> Dictionary:
	_ensure_loaded()
	return (_cached_stats.get("word_mastery", {}) as Dictionary).duplicate(true)


func record_session_summary(session_score: int, session_streak: int, solved_count: int, total_count: int, topic_filter: String, solved_boss: bool, solved_cefrs: Array[String]) -> Array[String]:
	_ensure_loaded()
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
	return newly_unlocked


func get_gpgs_sync_snapshot() -> Dictionary:
	_ensure_loaded()
	return {
		"badges": (_cached_stats.get("badges", []) as Array).duplicate(),
		"mastered_count": get_mastered_count(),
		"synced_steps": (_cached_stats.get("gpgs_synced_steps", {}) as Dictionary).duplicate(true),
		"best_score": int(_cached_stats.get("best_score", 0)),
		"best_streak": int(_cached_stats.get("best_streak", 0)),
	}


func set_gpgs_synced_steps(steps: Dictionary) -> void:
	_ensure_loaded()
	var prev: Variant = _cached_stats.get("gpgs_synced_steps", {})
	if prev is Dictionary and (prev as Dictionary) == steps:
		return
	_cached_stats["gpgs_synced_steps"] = steps.duplicate(true)
	save_stats(_cached_stats)


func save_stats(stats: Dictionary) -> Error:
	var payload := stats.duplicate(true)
	payload["version"] = SAVE_VERSION
	_cached_stats = payload.duplicate(true)
	_stats_dirty = false
	_save_flush_count += 1
	return _save_json_atomic(_save_path, payload)


func flush() -> Error:
	if not _stats_dirty or _cached_stats.is_empty():
		return OK
	return save_stats(_cached_stats)


func load_stats() -> Dictionary:
	if _stats_dirty and not _cached_stats.is_empty():
		flush()
	var loaded := _load_json_safe(_save_path)
	if loaded.is_empty():
		return _default_save_v2()
	_cached_stats = loaded.duplicate(true)
	_stats_dirty = false
	return loaded


static func _default_save_v2() -> Dictionary:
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


static func migrate_save_data(raw: Dictionary) -> Dictionary:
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
	var merged_settings := _merge_settings(data.get("settings", {}))
	var saved_relay := RelayWakeHelper.normalize_relay_url(str(merged_settings.get("relay_url", "")))
	if saved_relay.is_empty() or saved_relay == LEGACY_LOCAL_RELAY_URL:
		merged_settings["relay_url"] = DEFAULT_RELAY_URL
	else:
		merged_settings["relay_url"] = saved_relay
	data["settings"] = merged_settings
	return data


static func _migrate_v1_to_v2(d: Dictionary) -> Dictionary:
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
