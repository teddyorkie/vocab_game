class_name ModalFocus
extends RefCounted
## Stack-managed background input/focus lock and focus restoration for modal overlays.

var _background_root: Control
var _stack: Array[Dictionary] = []


func _init(background_root: Control = null) -> void:
	_background_root = background_root


func is_locked() -> bool:
	return not _stack.is_empty()


func push(modal_id: StringName, focus_target: Control = null, return_focus_to: Control = null) -> void:
	for i: int in range(_stack.size() - 1, -1, -1):
		if _stack[i]["id"] == modal_id:
			_stack.remove_at(i)
	_stack.append({
		"id": modal_id,
		"focus": focus_target,
		"restore": return_focus_to,
	})
	_apply_lock(true)
	if focus_target != null and is_instance_valid(focus_target) and focus_target.is_visible_in_tree():
		focus_target.grab_focus()


func pop(modal_id: StringName, explicit_restore: Control = null, restore_focus: bool = true) -> Control:
	if _stack.is_empty():
		return null
	var idx := -1
	if modal_id == &"":
		idx = _stack.size() - 1
	else:
		for i: int in range(_stack.size() - 1, -1, -1):
			if _stack[i]["id"] == modal_id:
				idx = i
				break
	if idx == -1:
		return null

	var removed: Dictionary = _stack[idx]
	_stack.remove_at(idx)

	var restore_ctrl: Control = explicit_restore
	if restore_ctrl == null:
		var raw_restore: Variant = removed.get("restore")
		if raw_restore is Control:
			restore_ctrl = raw_restore as Control

	if _stack.is_empty():
		_apply_lock(false)
		if restore_focus and restore_ctrl != null and is_instance_valid(restore_ctrl) and restore_ctrl.is_visible_in_tree():
			restore_ctrl.grab_focus()
		return restore_ctrl

	if restore_focus:
		var top_focus: Variant = _stack[_stack.size() - 1].get("focus")
		if top_focus is Control and is_instance_valid(top_focus) and (top_focus as Control).is_visible_in_tree():
			(top_focus as Control).grab_focus()
	return restore_ctrl


func clear_all() -> void:
	_stack.clear()
	_apply_lock(false)


func _apply_lock(locked: bool) -> void:
	if _background_root == null or not is_instance_valid(_background_root):
		return
	_background_root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if locked else Control.FOCUS_BEHAVIOR_INHERITED
	_background_root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if locked else Control.MOUSE_BEHAVIOR_INHERITED
