class_name AndroidPlayGamesAdapter
extends PlayGamesPort
## Production PlayGamesPort adapter wrapping GodotPlayGameServices v3.4.0 runtime clients.

var _autoload_pgs: Node
var _android_singleton: Object
var _sign_in_client: Node
var _achievements_client: Node
var _leaderboards_client: Node
var _owned_clients: Array[Node] = []
static var _native_initialized := false


func is_platform_supported() -> bool:
	return OS.has_feature("android")


func initialize(host_node: Node) -> bool:
	if not is_platform_supported() or host_node == null:
		return false
	var tree := host_node.get_tree()
	var root := tree.get_root() if tree != null else null
	if root != null:
		_autoload_pgs = root.get_node_or_null("GodotPlayGameServices")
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

	if _autoload_pgs != null:
		_sign_in_client = _spawn_client_node(host_node, [
			"res://addons/GodotPlayGameServices/scripts/sign_in/sign_in_client.gd",
			"res://addons/GodotPlayGameServices/autoloads/sign_in_client.gd",
		], "PlayGamesSignInClient")
		_achievements_client = _spawn_client_node(host_node, [
			"res://addons/GodotPlayGameServices/scripts/achievements/achievements_client.gd",
			"res://addons/GodotPlayGameServices/autoloads/achievements_client.gd",
		], "PlayGamesAchievementsClient")
		_leaderboards_client = _spawn_client_node(host_node, [
			"res://addons/GodotPlayGameServices/scripts/leaderboards/leaderboards_client.gd",
			"res://addons/GodotPlayGameServices/autoloads/leaderboards_client.gd",
		], "PlayGamesLeaderboardsClient")

	_set_auth_signal_connected(true)

	print("[GPGS] Bound runtime clients (autoload=%s, singleton=%s, sign_in=%s, ach=%s, lb=%s)" % [
		_autoload_pgs != null,
		_android_singleton != null,
		_sign_in_client != null,
		_achievements_client != null,
		_leaderboards_client != null,
	])
	return _sign_in_client != null or _android_singleton != null or _autoload_pgs != null


func check_authenticated() -> void:
	if _sign_in_client != null and _sign_in_client.has_method("is_authenticated"):
		_sign_in_client.call("is_authenticated")
	elif _android_singleton != null and _android_singleton.has_method("isAuthenticated"):
		_android_singleton.call("isAuthenticated")


func sign_in() -> void:
	if _sign_in_client != null and _sign_in_client.has_method("sign_in"):
		_sign_in_client.call("sign_in")
	elif _android_singleton != null and _android_singleton.has_method("signIn"):
		_android_singleton.call("signIn")


func show_achievements() -> void:
	if _achievements_client != null and _achievements_client.has_method("show_achievements"):
		_achievements_client.call("show_achievements")
	elif _android_singleton != null and _android_singleton.has_method("showAchievements"):
		_android_singleton.call("showAchievements")


func show_leaderboards(default_lb_id: String = "") -> void:
	if _leaderboards_client != null:
		if _leaderboards_client.has_method("show_all_leaderboards"):
			_leaderboards_client.call("show_all_leaderboards")
		elif _leaderboards_client.has_method("show_leaderboard") and not default_lb_id.is_empty():
			_leaderboards_client.call("show_leaderboard", default_lb_id)
	elif _android_singleton != null:
		if _android_singleton.has_method("showAllLeaderboards"):
			_android_singleton.call("showAllLeaderboards")
		elif _android_singleton.has_method("showLeaderboard") and not default_lb_id.is_empty():
			_android_singleton.call("showLeaderboard", default_lb_id)


func unlock_achievement(ach_id: String, _badge_id: String = "") -> void:
	if _achievements_client != null and _achievements_client.has_method("unlock_achievement"):
		_achievements_client.call("unlock_achievement", ach_id)
	elif _android_singleton != null and _android_singleton.has_method("unlockAchievement"):
		_android_singleton.call("unlockAchievement", ach_id)


func set_achievement_steps(ach_id: String, target: int, delta: int, _badge_id: String = "") -> void:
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


func submit_score(lb_id: String, value: int, _board_key: String = "") -> void:
	if _leaderboards_client != null and _leaderboards_client.has_method("submit_score"):
		_leaderboards_client.call("submit_score", lb_id, value)
	elif _android_singleton != null and _android_singleton.has_method("submitScore"):
		_android_singleton.call("submitScore", lb_id, value)


func release() -> void:
	_set_auth_signal_connected(false)
	for client_node: Node in _owned_clients:
		if client_node != null and is_instance_valid(client_node):
			var parent := client_node.get_parent()
			if parent != null:
				parent.remove_child(client_node)
			client_node.queue_free()
	_owned_clients.clear()
	_sign_in_client = null
	_achievements_client = null
	_leaderboards_client = null
	_autoload_pgs = null
	_android_singleton = null


func _set_auth_signal_connected(enable: bool) -> void:
	var cb := Callable(self, "_on_native_auth")
	if _sign_in_client != null and is_instance_valid(_sign_in_client) and _sign_in_client.has_signal(&"user_authenticated"):
		if enable and not _sign_in_client.is_connected(&"user_authenticated", cb):
			_sign_in_client.connect(&"user_authenticated", cb)
		elif not enable and _sign_in_client.is_connected(&"user_authenticated", cb):
			_sign_in_client.disconnect(&"user_authenticated", cb)
	elif _android_singleton != null and is_instance_valid(_android_singleton) and _android_singleton.has_signal(&"userAuthenticated"):
		if enable and not _android_singleton.is_connected(&"userAuthenticated", cb):
			_android_singleton.connect(&"userAuthenticated", cb)
		elif not enable and _android_singleton.is_connected(&"userAuthenticated", cb):
			_android_singleton.disconnect(&"userAuthenticated", cb)


func _on_native_auth(ok: bool) -> void:
	user_authenticated.emit(ok)


func _spawn_client_node(host_node: Node, candidate_paths: Array[String], fallback_class: String) -> Node:
	var tree := host_node.get_tree()
	var root := tree.get_root() if tree != null else null
	if root != null:
		var global_existing := root.get_node_or_null(fallback_class)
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
					host_node.add_child(node_inst)
					_owned_clients.append(node_inst)
					return node_inst
	if ClassDB.class_exists(StringName(fallback_class)):
		var db_inst: Variant = ClassDB.instantiate(StringName(fallback_class))
		if db_inst is Node:
			var n := db_inst as Node
			n.name = fallback_class
			host_node.add_child(n)
			_owned_clients.append(n)
			return n
	return null
