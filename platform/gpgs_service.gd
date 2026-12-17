class_name GpgsBridge
extends Node
## Safe, Android-guarded bridge to GodotPlayGameServices (PGS v2).
## Loads plugin clients dynamically at runtime so Desktop/iOS builds and headless tests
## run cleanly without requiring Android plugin binaries to be installed locally.

signal sign_in_changed(is_signed_in: bool, player_name: String)
signal status_updated(message: String)

const CONFIG_PATH := "res://config/gpgs_ids.json"
const SIGN_IN_TIMEOUT_SEC := 12.0
const INCREMENTAL_ACHIEVEMENT_STEPS := {
	"word_collector_15": 15,
	"word_collector_50": 50,
}

var _override_available: int = -1  # -1 = auto (OS android), 0 = off, 1 = simulated
var _initialized := false
var _native_initialized := false
var _is_signed_in := false
var _signing_in := false
var _manual_sign_in_attempted := false
var _sign_in_attempt_id := 0
var _pending_action: StringName = &""
var _player_name := ""
var _status_text := "Play Games: Not connected"
var _ids_config: Dictionary = {}

# Runtime plugin / client instances (typed as Object/Node to avoid compile-time addon dependency)
var _autoload_pgs: Node
var _android_singleton: Object
var _sign_in_client: Node
var _achievements_client: Node
var _leaderboards_client: Node

# Recorded calls when simulated in headless tests
var mock_log: Array[Dictionary] = []


func _ready() -> void:
	load_ids_config()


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


func set_available_override(mode: int) -> void:
	_override_available = mode


func is_available() -> bool:
	if _override_available == 0:
		return false
	if _override_available == 1:
		return true
	return OS.has_feature("android")


func is_signed_in() -> bool:
	return _is_signed_in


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
	if not is_available():
		return
	if _override_available == 1 and not OS.has_feature("android"):
		_initialized = true
		_set_status("Play Games: Ready (Simulated)")
		return
	if not _bind_runtime_clients():
		_set_status("Play Games: Service unavailable")
		return
	_initialized = true
	if _sign_in_client != null and _sign_in_client.has_method("is_authenticated"):
		_sign_in_client.call("is_authenticated")
	elif _android_singleton != null and _android_singleton.has_method("isAuthenticated"):
		_android_singleton.call("isAuthenticated")


func sign_in() -> void:
	if not is_available():
		return
	if _override_available == 1 and not OS.has_feature("android"):
		_is_signed_in = true
		_signing_in = false
		_manual_sign_in_attempted = false
		_player_name = "TestLearner"
		_set_status("Play Games: Signed in as %s" % _player_name)
		sign_in_changed.emit(true, _player_name)
		mock_log.append({"op": "sign_in"})
		_run_pending_action()
		return
	if not _initialized and not _bind_runtime_clients():
		_pending_action = &""
		_manual_sign_in_attempted = false
		_set_status("Play Games: Plugin not ready")
		sign_in_changed.emit(false, "")
		return
	if _sign_in_client == null and _android_singleton == null:
		_pending_action = &""
		_manual_sign_in_attempted = false
		_set_status("Play Games: Plugin missing")
		sign_in_changed.emit(false, "")
		return
	_signing_in = true
	_manual_sign_in_attempted = true
	_sign_in_attempt_id += 1
	var attempt_id := _sign_in_attempt_id
	_set_status("Play Games: Signing in...")
	print("[GPGS] Manual sign_in started (debug=%s, app_id=%s)" % [OS.is_debug_build(), _masked_app_id_label()])
	if _sign_in_client != null and _sign_in_client.has_method("sign_in"):
		_sign_in_client.call("sign_in")
	elif _android_singleton != null and _android_singleton.has_method("signIn"):
		_android_singleton.call("signIn")
	if is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.create_timer(SIGN_IN_TIMEOUT_SEC).timeout.connect(_on_sign_in_timeout.bind(attempt_id))


func is_signing_in() -> bool:
	return _signing_in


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
	if _override_available == 1 and not OS.has_feature("android"):
		mock_log.append({"op": "show_achievements"})
		return
	if _achievements_client != null and _achievements_client.has_method("show_achievements"):
		_achievements_client.call("show_achievements")
	elif _android_singleton != null and _android_singleton.has_method("showAchievements"):
		_android_singleton.call("showAchievements")


func show_leaderboards() -> void:
	if not is_available():
		return
	if not _is_signed_in:
		_pending_action = &"leaderboards"
		sign_in()
		return
	if _override_available == 1 and not OS.has_feature("android"):
		mock_log.append({"op": "show_leaderboards"})
		return
	if _leaderboards_client != null:
		if _leaderboards_client.has_method("show_all_leaderboards"):
			_leaderboards_client.call("show_all_leaderboards")
		elif _leaderboards_client.has_method("show_leaderboard"):
			var lb_id := _get_leaderboard_id("high_score")
			if is_valid_play_id(lb_id):
				_leaderboards_client.call("show_leaderboard", lb_id)
	elif _android_singleton != null:
		if _android_singleton.has_method("showAllLeaderboards"):
			_android_singleton.call("showAllLeaderboards")
		elif _android_singleton.has_method("showLeaderboard"):
			var lb_id2 := _get_leaderboard_id("high_score")
			if is_valid_play_id(lb_id2):
				_android_singleton.call("showLeaderboard", lb_id2)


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
		if _override_available == 1 and not OS.has_feature("android"):
			mock_log.append({"op": "unlock_achievement", "badge": bid, "id": ach_id})
			continue
		if _achievements_client != null and _achievements_client.has_method("unlock_achievement"):
			_achievements_client.call("unlock_achievement", ach_id)
		elif _android_singleton != null and _android_singleton.has_method("unlockAchievement"):
			_android_singleton.call("unlockAchievement", ach_id)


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
		_dispatch_incremental_steps(bid, ach_id, target, delta)
		updated[bid] = target
	return updated


func _dispatch_incremental_steps(badge: String, ach_id: String, target: int, delta: int) -> void:
	if _override_available == 1 and not OS.has_feature("android"):
		mock_log.append({"op": "increment_achievement", "badge": badge, "id": ach_id, "steps": delta, "target": target})
		return
	if _achievements_client != null:
		if _achievements_client.has_method("set_steps"):
			_achievements_client.call("set_steps", ach_id, target)
			return
		if _achievements_client.has_method("set_achievement_steps"):
			_achievements_client.call("set_achievement_steps", ach_id, target)
			return
		if _achievements_client.has_method("increment_achievement"):
			_achievements_client.call("increment_achievement", ach_id, delta)
			return
	if _android_singleton != null:
		if _android_singleton.has_method("setAchievementSteps"):
			_android_singleton.call("setAchievementSteps", ach_id, target)
			return
		if _android_singleton.has_method("setSteps"):
			_android_singleton.call("setSteps", ach_id, target)
			return
		if _android_singleton.has_method("incrementAchievement"):
			_android_singleton.call("incrementAchievement", ach_id, delta)


func submit_scores(best_score: int, best_streak: int) -> void:
	if not is_available() or not _is_signed_in:
		return
	var high_id := _get_leaderboard_id("high_score")
	var streak_id := _get_leaderboard_id("best_streak")
	if is_valid_play_id(high_id) and best_score > 0:
		_dispatch_submit_score("high_score", high_id, best_score)
	if is_valid_play_id(streak_id) and best_streak > 0:
		_dispatch_submit_score("best_streak", streak_id, best_streak)


func _dispatch_submit_score(key: String, lb_id: String, value: int) -> void:
	if _override_available == 1 and not OS.has_feature("android"):
		mock_log.append({"op": "submit_score", "board": key, "id": lb_id, "value": value})
		return
	if _leaderboards_client != null and _leaderboards_client.has_method("submit_score"):
		_leaderboards_client.call("submit_score", lb_id, value)
	elif _android_singleton != null and _android_singleton.has_method("submitScore"):
		_android_singleton.call("submitScore", lb_id, value)


func _get_leaderboard_id(key: String) -> String:
	var lbs: Dictionary = get_ids_config().get("leaderboards", {}) as Dictionary
	return str(lbs.get(key, ""))


func _bind_runtime_clients() -> bool:
	_autoload_pgs = get_node_or_null("/root/GodotPlayGameServices")
	if _autoload_pgs != null and _autoload_pgs.has_method("initialize"):
		if not _native_initialized:
			_autoload_pgs.call("initialize")
			_native_initialized = true
		var ap: Variant = _autoload_pgs.get("android_plugin")
		if ap is Object:
			_android_singleton = ap as Object
	if _android_singleton == null and Engine.has_singleton("GodotPlayGameServices"):
		_android_singleton = Engine.get_singleton("GodotPlayGameServices")
	if _android_singleton != null and not _native_initialized and _android_singleton.has_method("initialize"):
		_android_singleton.call("initialize")
		_native_initialized = true

	# GodotPlayGameServices v3.4.0 client scripts reference global GodotPlayGameServices autoload directly;
	# only instantiate them when that autoload is present, otherwise use _android_singleton directly.
	if _autoload_pgs != null:
		_sign_in_client = _spawn_client_node([
			"res://addons/GodotPlayGameServices/scripts/sign_in/sign_in_client.gd",
			"res://addons/GodotPlayGameServices/autoloads/sign_in_client.gd",
		], "PlayGamesSignInClient")

		_achievements_client = _spawn_client_node([
			"res://addons/GodotPlayGameServices/scripts/achievements/achievements_client.gd",
			"res://addons/GodotPlayGameServices/autoloads/achievements_client.gd",
		], "PlayGamesAchievementsClient")

		_leaderboards_client = _spawn_client_node([
			"res://addons/GodotPlayGameServices/scripts/leaderboards/leaderboards_client.gd",
			"res://addons/GodotPlayGameServices/autoloads/leaderboards_client.gd",
		], "PlayGamesLeaderboardsClient")

	if _sign_in_client != null and _sign_in_client.has_signal(&"user_authenticated"):
		var cb := Callable(self, "_on_user_authenticated")
		if not _sign_in_client.is_connected(&"user_authenticated", cb):
			_sign_in_client.connect(&"user_authenticated", cb)
	elif _android_singleton != null and _android_singleton.has_signal(&"userAuthenticated"):
		var cb2 := Callable(self, "_on_user_authenticated")
		if not _android_singleton.is_connected(&"userAuthenticated", cb2):
			_android_singleton.connect(&"userAuthenticated", cb2)

	print("[GPGS] Bound runtime clients (autoload=%s, singleton=%s, sign_in=%s, ach=%s, lb=%s)" % [
		_autoload_pgs != null,
		_android_singleton != null,
		_sign_in_client != null,
		_achievements_client != null,
		_leaderboards_client != null,
	])
	return _sign_in_client != null or _android_singleton != null or _autoload_pgs != null


func _spawn_client_node(candidate_paths: Array[String], fallback_class: String) -> Node:
	var global_existing := get_node_or_null("/root/%s" % fallback_class)
	if global_existing != null:
		return global_existing
	for path: String in candidate_paths:
		if ResourceLoader.exists(path):
			var loaded: Variant = load(path)
			if loaded is GDScript:
				var inst: Variant = (loaded as GDScript).new()
				if inst is Node:
					var node_inst := inst as Node
					node_inst.name = fallback_class
					add_child(node_inst)
					return node_inst
	if ClassDB.class_exists(StringName(fallback_class)):
		var db_inst: Variant = ClassDB.instantiate(StringName(fallback_class))
		if db_inst is Node:
			var n := db_inst as Node
			n.name = fallback_class
			add_child(n)
			return n
	return null


func _on_user_authenticated(is_authenticated: bool) -> void:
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
