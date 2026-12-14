class_name MobileAdapter
extends PlatformAdapter
## Android / iOS implementation using DisplayServer safe areas and haptics.


func get_safe_area_insets(viewport_size: Vector2) -> Dictionary:
	var win_size := Vector2(DisplayServer.window_get_size())
	if win_size.x <= 0.0 or win_size.y <= 0.0:
		return {"left": 0, "top": 0, "right": 0, "bottom": 0}
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var win_pos := Vector2(DisplayServer.window_get_position())
	var win_rect := Rect2(win_pos, win_size)
	var inner := safe.intersection(win_rect)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return {"left": 0, "top": 0, "right": 0, "bottom": 0}
	var to_ui := viewport_size / win_size
	return {
		"left": maxi(0, roundi((inner.position.x - win_rect.position.x) * to_ui.x)),
		"top": maxi(0, roundi((inner.position.y - win_rect.position.y) * to_ui.y)),
		"right": maxi(0, roundi((win_rect.end.x - inner.end.x) * to_ui.x)),
		"bottom": maxi(0, roundi((win_rect.end.y - inner.end.y) * to_ui.y)),
	}


func is_touch_primary() -> bool:
	return true


func trigger_haptic(kind: StringName) -> void:
	var duration_ms := 18
	match kind:
		&"tap":
			duration_ms = 12
		&"success":
			duration_ms = 35
		&"error":
			duration_ms = 65
	Input.vibrate_handheld(duration_ms)
