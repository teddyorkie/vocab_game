# res://tests/test_ui_layout.gd
# Run: godot --headless --path . --script res://tests/test_ui_layout.gd
extends SceneTree

# Test desktop landscape, ultrawide, and mobile portrait (with notch safe-area simulation)
const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1536, 648),
	Vector2i(720, 1280),
	Vector2i(540, 960),
]


func _initialize() -> void:
	await process_frame
	var platform: Node = root.get_node("Platform")
	var failed := 0

	for size: Vector2i in SIZES:
		var is_portrait := size.y > size.x
		if is_portrait:
			platform.call("set_touch_override", 1)
			platform.call("set_simulated_safe_area", {"left": 0, "top": 44, "right": 0, "bottom": 34})
		else:
			platform.call("set_touch_override", 0)
			platform.call("set_simulated_safe_area", {})

		var vp := SubViewport.new()
		vp.size = size
		root.add_child(vp)

		var ui: Control = load("res://main.tscn").instantiate()
		vp.add_child(ui)
		await process_frame
		await process_frame

		# Check SetupView bounds & focus
		failed += _check_viewport_ui(vp, ui, size, "SetupView")

		# Switch to GameView (5-word session)
		ui._on_start_pressed()
		await process_frame
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "GameView")

		vp.queue_free()
		await process_frame

	platform.call("set_touch_override", -1)
	platform.call("set_simulated_safe_area", {})
	print("UI Layout Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func _check_viewport_ui(vp: SubViewport, ui: Control, size: Vector2i, stage: String) -> int:
	var errors := 0
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var scroll_wrap: Control = ui.get_node("%ScrollWrap") as Control

	for node: Node in ui.find_children("*", "Control", true, false):
		var c := node as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var rect := c.get_global_rect()
		if _is_descendant_of(c, scroll_wrap) and c != scroll_wrap:
			if rect.position.x < -1.0 or rect.end.x > float(size.x) + 1.0:
				errors += 1
				push_error("[%s] %s overflows horizontally at %s: %s" % [stage, ui.get_path_to(c), size, rect])
		else:
			if not screen.encloses(rect):
				errors += 1
				push_error("[%s] %s off-screen at %s: %s" % [stage, ui.get_path_to(c), size, rect])

	if stage == "SetupView" and vp.gui_get_focus_owner() == null:
		errors += 1
		push_error("[%s] nothing has focus at %s" % [stage, size])
	return errors


func _is_descendant_of(node: Node, ancestor: Node) -> bool:
	var cur := node.get_parent()
	while cur != null:
		if cur == ancestor:
			return true
		cur = cur.get_parent()
	return false
