extends Node
## Autoload singleton ("Platform") isolating OS hardware adapters (insets, haptics, TTS),
## audio bus routing, and deep-link parsing while hosting ProfileStore and GpgsBridge.

signal safe_area_changed(margins: Dictionary)
signal pronunciation_requested(word_text: String, ipa: String, audio_path: String, mode: String)

var _adapter: PlatformAdapter
var _simulated_safe_area: Dictionary = {}
var _force_touch_override: int = -1  # -1 = auto, 0 = desktop, 1 = touch

var profile: ProfileStore
var gpgs: GpgsBridge


func _ready() -> void:
	_select_adapter()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_size_changed)

	profile = ProfileStore.new()
	var initial := profile.load_stats()
	apply_audio_settings(initial.get("settings", ProfileStore.default_settings()))
	profile.settings_changed.connect(apply_audio_settings)

	gpgs = GpgsBridge.new()
	gpgs.name = "GpgsBridge"
	add_child(gpgs)
	gpgs.sign_in_changed.connect(_on_gpgs_sign_in_changed)
	gpgs.initialize_and_auto_sign_in.call_deferred()


func _on_gpgs_sign_in_changed(signed_in: bool, _p_name: String) -> void:
	if signed_in:
		sync_progress_to_gpgs()


func sync_progress_to_gpgs() -> void:
	if profile == null or gpgs == null or not gpgs.is_available() or not gpgs.is_signed_in():
		return
	var snap := profile.get_gpgs_sync_snapshot()
	gpgs.sync_unlocked_achievements(snap.get("badges", []) as Array)
	var prev_steps := snap.get("synced_steps", {}) as Dictionary
	var next_steps := gpgs.sync_incremental_achievements(int(snap.get("mastered_count", 0)), prev_steps)
	if next_steps != prev_steps:
		profile.set_gpgs_synced_steps(next_steps)
	gpgs.submit_scores(int(snap.get("best_score", 0)), int(snap.get("best_streak", 0)))


func _select_adapter() -> void:
	if OS.has_feature("android") or OS.has_feature("ios"):
		_adapter = MobileAdapter.new()
	else:
		_adapter = PlatformAdapter.new()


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


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if profile != null:
			profile.flush()


func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)
	if gpgs != null and gpgs.sign_in_changed.is_connected(_on_gpgs_sign_in_changed):
		gpgs.sign_in_changed.disconnect(_on_gpgs_sign_in_changed)
	if profile != null:
		if profile.settings_changed.is_connected(apply_audio_settings):
			profile.settings_changed.disconnect(apply_audio_settings)
		profile.flush()
	_adapter = null
	profile = null
	gpgs = null


func _on_viewport_size_changed() -> void:
	safe_area_changed.emit(get_safe_area_margins())
