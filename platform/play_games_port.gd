class_name PlayGamesPort
extends RefCounted
## Port isolating GpgsBridge from Android plugin bindings and test fakes.

@warning_ignore("unused_signal")
signal user_authenticated(is_authenticated: bool)


func is_platform_supported() -> bool:
	return false


func initialize(_host_node: Node) -> bool:
	return false


func check_authenticated() -> void:
	pass


func sign_in() -> void:
	pass


func show_achievements() -> void:
	pass


func show_leaderboards(_default_lb_id: String = "") -> void:
	pass


func unlock_achievement(_ach_id: String, _badge_id: String = "") -> void:
	pass


func set_achievement_steps(_ach_id: String, _target: int, _delta: int, _badge_id: String = "") -> void:
	pass


func submit_score(_lb_id: String, _value: int, _board_key: String = "") -> void:
	pass


func release() -> void:
	pass
