class_name GpgsBridge
extends Node
## Safe, Android-guarded bridge to Google Play Games Services (PGS v2).
## Delegates platform/mock execution to an injected PlayGamesPort adapter.

signal sign_in_changed(is_signed_in: bool, player_name: String)
signal status_updated(message: String)
signal availability_changed(available: bool)

const CONFIG_PATH := "res://config/gpgs_ids.json"
const SIGN_IN_TIMEOUT_SEC := 12.0
const INCREMENTAL_ACHIEVEMENT_STEPS := {
	"word_collector_15": 15,
	"word_collector_50": 50,
}

var sign_in_timeout_sec := SIGN_IN_TIMEOUT_SEC

var _adapter: PlayGamesPort
var _initialized := false
var _is_signed_in := false
var _signing_in := false
var _manual_sign_in_attempted := false
var _sign_in_attempt_id := 0
var _auth_emitted_in_bind := false
var _pending_action: StringName = &""
var _player_name := ""
var _status_text := "Play Games: Not connected"
var _ids_config: Dictionary = {}


func _ready() -> void:
	load_ids_config()
	if _adapter == null:
		_bind_adapter(AndroidPlayGamesAdapter.new())


func _exit_tree() -> void:
	_release_adapter()


func use_adapter(port: PlayGamesPort, config_override: Dictionary = {}) -> void:
	_bind_adapter(port)
	if not config_override.is_empty():
		_ids_config = config_override.duplicate(true)
	else:
		load_ids_config()
	_initialized = false
	_is_signed_in = false
	_signing_in = false
	_manual_sign_in_attempted = false
	_sign_in_attempt_id += 1
	_pending_action = &""
	_player_name = ""
	_auth_emitted_in_bind = false
	if is_available():
		_initialized = _adapter.initialize(self)
		_set_status("Play Games: Ready" if _initialized else "Play Games: Service unavailable")
		if _initialized:
			_adapter.check_authenticated()
	else:
		_set_status("Play Games: Not connected")
	availability_changed.emit(is_available())
	if not _auth_emitted_in_bind:
		sign_in_changed.emit(_is_signed_in, _player_name)


func reset_default_adapter() -> void:
	use_adapter(AndroidPlayGamesAdapter.new())


func load_ids_config(path: String = CONFIG_PATH) -> Dictionary:
	_ids_config = {}
	if not FileAccess.file_exists(path):
		return _ids_config
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_ids_config = parsed as Dictionary
	return _ids_config


func get_ids_config() -> Dictionary:
	if _ids_config.is_empty():
		load_ids_config()
	return _ids_config.duplicate(true)


func is_available() -> bool:
	return _adapter != null and _adapter.is_platform_supported()


func is_signed_in() -> bool:
	return _is_signed_in


func is_signing_in() -> bool:
	return _signing_in


func get_pending_action() -> StringName:
	return _pending_action


func get_player_name() -> String:
	return _player_name


func get_status_text() -> String:
	return _status_text


static func is_valid_play_id(pgs_id: String) -> bool:
	var clean := pgs_id.strip_edges()
	if clean.is_empty():
		return false
	if clean.contains("PLACEHOLDER") or clean.begins_with("CgkI_ACH_"):
		return false
	return true


func initialize_and_auto_sign_in() -> void:
	if _adapter == null:
		_bind_adapter(AndroidPlayGamesAdapter.new())
	if not is_available():
		return
	if not _adapter.initialize(self):
		_set_status("Play Games: Service unavailable")
		return
	_initialized = true
	_adapter.check_authenticated()


func sign_in() -> void:
	if not is_available():
		return
	if not _initialized:
		if _adapter == null or not _adapter.initialize(self):
			_pending_action = &""
			_manual_sign_in_attempted = false
			_set_status("Play Games: Plugin not ready")
			sign_in_changed.emit(false, "")
			return
		_initialized = true
	_signing_in = true
	_manual_sign_in_attempted = true
	_sign_in_attempt_id += 1
	var attempt_id := _sign_in_attempt_id
	_set_status("Play Games: Signing in...")
	print("[GPGS] Manual sign_in started (debug=%s, app_id=%s)" % [OS.is_debug_build(), _masked_app_id_label()])
	_adapter.sign_in()
	if _signing_in and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.create_timer(sign_in_timeout_sec).timeout.connect(_on_sign_in_timeout.bind(attempt_id))


func _on_sign_in_timeout(attempt_id: int) -> void:
	if not _signing_in or _is_signed_in or attempt_id != _sign_in_attempt_id:
		return
	_signing_in = false
	_manual_sign_in_attempted = false
	_pending_action = &""
	_set_status("Play Games: Sign-in timed out (use Internal Testing)")
	sign_in_changed.emit(false, "")


func show_achievements() -> void:
	if not is_available():
		return
	if not _is_signed_in:
		_pending_action = &"achievements"
		sign_in()
		return
	_adapter.show_achievements()


func show_leaderboards() -> void:
	if not is_available():
		return
	if not _is_signed_in:
		_pending_action = &"leaderboards"
		sign_in()
		return
	var high_id := _get_leaderboard_id("high_score")
	_adapter.show_leaderboards(high_id if is_valid_play_id(high_id) else "")


func _run_pending_action() -> void:
	var action := _pending_action
	_pending_action = &""
	if action == &"achievements":
		show_achievements()
	elif action == &"leaderboards":
		show_leaderboards()


func sync_unlocked_achievements(badge_ids: Array) -> void:
	if not is_available() or not _is_signed_in:
		return
	var ach_map: Dictionary = get_ids_config().get("achievements", {}) as Dictionary
	for bid_var: Variant in badge_ids:
		var bid := str(bid_var)
		# Incremental achievements use step progression instead of unlock_achievement.
		if INCREMENTAL_ACHIEVEMENT_STEPS.has(bid):
			continue
		var ach_id := str(ach_map.get(bid, ""))
		if not is_valid_play_id(ach_id):
			continue
		_adapter.unlock_achievement(ach_id, bid)


func sync_incremental_achievements(mastered_count: int, synced_steps: Dictionary) -> Dictionary:
	var updated := synced_steps.duplicate(true)
	if not is_available() or not _is_signed_in:
		return updated
	var ach_map: Dictionary = get_ids_config().get("achievements", {}) as Dictionary
	for bid_var: Variant in INCREMENTAL_ACHIEVEMENT_STEPS.keys():
		var bid := str(bid_var)
		var max_steps := int(INCREMENTAL_ACHIEVEMENT_STEPS[bid])
		var ach_id := str(ach_map.get(bid, ""))
		if not is_valid_play_id(ach_id):
			continue
		var prev := clampi(int(updated.get(bid, 0)), 0, max_steps)
		var target := clampi(mastered_count, 0, max_steps)
		if target <= prev:
			continue
		var delta := target - prev
		_adapter.set_achievement_steps(ach_id, target, delta, bid)
		updated[bid] = target
	return updated


func submit_scores(best_score: int, best_streak: int) -> void:
	if not is_available() or not _is_signed_in:
		return
	var high_id := _get_leaderboard_id("high_score")
	var streak_id := _get_leaderboard_id("best_streak")
	if is_valid_play_id(high_id) and best_score > 0:
		_adapter.submit_score(high_id, best_score, "high_score")
	if is_valid_play_id(streak_id) and best_streak > 0:
		_adapter.submit_score(streak_id, best_streak, "best_streak")


func _get_leaderboard_id(key: String) -> String:
	var lbs: Dictionary = get_ids_config().get("leaderboards", {}) as Dictionary
	return str(lbs.get(key, ""))


func _bind_adapter(port: PlayGamesPort) -> void:
	_release_adapter()
	_adapter = port
	if _adapter != null:
		var cb := Callable(self, "_on_user_authenticated")
		if not _adapter.user_authenticated.is_connected(cb):
			_adapter.user_authenticated.connect(cb)


func _release_adapter() -> void:
	if _adapter != null:
		var cb := Callable(self, "_on_user_authenticated")
		if _adapter.user_authenticated.is_connected(cb):
			_adapter.user_authenticated.disconnect(cb)
		_adapter.release()
		_adapter = null


func _on_user_authenticated(is_authenticated: bool) -> void:
	_auth_emitted_in_bind = true
	var was_manual := _manual_sign_in_attempted
	_signing_in = false
	_manual_sign_in_attempted = false
	_sign_in_attempt_id += 1
	_is_signed_in = is_authenticated
	if is_authenticated:
		_player_name = "Play Games Player"
		_set_status("Play Games: Signed in")
		sign_in_changed.emit(_is_signed_in, _player_name)
		_run_pending_action()
	else:
		_pending_action = &""
		_player_name = ""
		if was_manual:
			var id_tag := _masked_app_id_label()
			print("[GPGS] user_authenticated(false) after manual sign_in (debug=%s, app_id=%s)" % [OS.is_debug_build(), id_tag])
			_set_status("Play Games: Sign-in failed (%s; publish App-Signing SHA-1 & check Testers)" % id_tag)
		else:
			_set_status("Play Games: Not signed in")
		sign_in_changed.emit(_is_signed_in, _player_name)


func _masked_app_id_label() -> String:
	var clean := str(get_ids_config().get("app_id", "")).strip_edges()
	if clean.is_empty():
		return "app_id=unset"
	return "id=...%s" % clean.right(4)


func _set_status(msg: String) -> void:
	_status_text = msg
	status_updated.emit(msg)
