extends Node
## Autoload singleton ("Platform") isolating mobile/desktop differences,
## safe-area insets, user:// atomic persistence, and store/invite hooks.

signal safe_area_changed(margins: Dictionary)
signal pronunciation_requested(word_text: String, ipa: String, audio_path: String, mode: String)

const SAVE_PATH := "user://player_stats.json"
const SAVE_VERSION := 1

var _adapter: PlatformAdapter
var _simulated_safe_area: Dictionary = {}
var _force_touch_override: int = -1  # -1 = auto, 0 = desktop, 1 = touch


func _ready() -> void:
	_select_adapter()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_size_changed)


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


func send_email_invite(recipient_email: String, room_code: String, host_name: String) -> Error:
	return _adapter.send_email_invite(recipient_email, room_code, host_name)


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


func save_stats(stats: Dictionary) -> Error:
	var payload := stats.duplicate(true)
	payload["version"] = SAVE_VERSION
	return _save_json_atomic(SAVE_PATH, payload)


func load_stats() -> Dictionary:
	var loaded := _load_json_safe(SAVE_PATH)
	if loaded.is_empty():
		return {"version": SAVE_VERSION, "best_score": 0, "best_streak": 0, "sessions_played": 0}
	return loaded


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
			if parsed is Dictionary and parsed.has("version"):
				var dict := parsed as Dictionary
				dict["version"] = int(dict.get("version", SAVE_VERSION))
				dict["best_score"] = int(dict.get("best_score", 0))
				dict["best_streak"] = int(dict.get("best_streak", 0))
				dict["sessions_played"] = int(dict.get("sessions_played", 0))
				return dict
	return {}


func _on_viewport_size_changed() -> void:
	safe_area_changed.emit(get_safe_area_margins())
