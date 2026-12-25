class_name FakePlayGamesAdapter
extends PlayGamesPort
## In-memory PlayGamesPort adapter for headless verification without Android binaries.

var available := true
var auto_complete_sign_in := true
var initial_authenticated := false
var call_log: Array[Dictionary] = []


func is_platform_supported() -> bool:
	return available


func initialize(_host_node: Node) -> bool:
	return available


func check_authenticated() -> void:
	user_authenticated.emit(initial_authenticated)


func sign_in() -> void:
	call_log.append({"op": "sign_in"})
	if auto_complete_sign_in:
		user_authenticated.emit(true)


func emit_authenticated(is_authenticated: bool) -> void:
	user_authenticated.emit(is_authenticated)


func show_achievements() -> void:
	call_log.append({"op": "show_achievements"})


func show_leaderboards(_default_lb_id: String = "") -> void:
	call_log.append({"op": "show_leaderboards"})


func unlock_achievement(ach_id: String, badge_id: String = "") -> void:
	call_log.append({"op": "unlock_achievement", "badge": badge_id, "id": ach_id})


func set_achievement_steps(ach_id: String, target: int, delta: int, badge_id: String = "") -> void:
	call_log.append({"op": "increment_achievement", "badge": badge_id, "id": ach_id, "steps": delta, "target": target})


func submit_score(lb_id: String, value: int, board_key: String = "") -> void:
	call_log.append({"op": "submit_score", "board": board_key, "id": lb_id, "value": value})
