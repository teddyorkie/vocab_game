class_name ArcadeBoardBase
extends VBoxContainer
## Shared base controller and reusable UI widget toolkit for Arcade mini-game boards.

@warning_ignore("unused_signal")
signal submit_requested(payload: String)
@warning_ignore("unused_signal")
signal banner_requested(msg: String)
@warning_ignore("unused_signal")
signal sfx_requested(sfx_name: StringName, jitter: float)
@warning_ignore("unused_signal")
signal best_attempt_updated(payload: String)
@warning_ignore("unused_signal")
signal timer_pause_changed(paused: bool)
@warning_ignore("unused_signal")
signal action_requested(action: Dictionary)
@warning_ignore("unused_signal")
signal skip_requested

var _entry: Dictionary = {}
var _is_boss := false
var _settings: Dictionary = {}
var _hint_used := false
var _round_finished := false
var _tile_size := Vector2(64, 64)
var _tile_font_size := 24
var _scale_val := 1.18


func setup_round(entry: Dictionary, is_boss: bool, settings: Dictionary) -> void:
	_entry = entry.duplicate(true)
	_is_boss = is_boss
	_settings = settings.duplicate(true)
	_hint_used = false
	_round_finished = false
	_on_setup_round()


func set_session_context(_is_solo: bool, _local_peer_id: int) -> void:
	pass


func _on_setup_round() -> void:
	pass


func can_use_solo_hint() -> bool:
	return not _round_finished and not _hint_used


func trigger_solo_hint() -> bool:
	if not can_use_solo_hint():
		return false
	_hint_used = true
	var ok := _on_trigger_solo_hint()
	if not ok:
		_hint_used = false
	return ok


func _on_trigger_solo_hint() -> bool:
	return true


func clear_input() -> void:
	pass


func focus_initial_control() -> void:
	pass


func focus_typing_control() -> void:
	pass


func handle_key_input(_key_ev: InputEventKey) -> bool:
	return false


func get_submission_payload() -> String:
	return ""


func on_server_event(_event: Dictionary) -> void:
	pass


func on_penalty(_event: Dictionary) -> void:
	pass


func set_round_skipped() -> void:
	pass


func on_round_finished(_won: bool, _entry: Dictionary) -> void:
	_round_finished = true


func apply_responsive_scale(scale_val: float, tile_sz: Vector2, font_sz: int) -> void:
	_scale_val = scale_val
	_tile_size = tile_sz
	_tile_font_size = font_sz
	_on_apply_responsive_scale()


func _on_apply_responsive_scale() -> void:
	pass


static func make_chunky_tile(
	label_txt: String,
	palette_idx: int,
	min_sz: Vector2 = Vector2(62, 58),
	font_sz: int = 24,
	normal_override: StyleBoxFlat = null,
	hover_override: StyleBoxFlat = null
) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.custom_minimum_size = min_sz
	btn.add_theme_font_size_override("font_size", font_sz)
	var n_sb := normal_override if normal_override != null else GameUITheme.make_letter_tile_style(palette_idx)
	var h_sb := hover_override if hover_override != null else GameUITheme.make_letter_tile_hover_style(palette_idx)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("disabled", n_sb)
	return btn


static func make_pill_strip(
	default_text: String,
	min_h: int = 54,
	border_col: Color = GameUITheme.COL_PANEL_BORDER,
	use_bbcode: bool = false
) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(200, min_h)
	panel.add_theme_stylebox_override("panel", GameUITheme.make_pill_strip_style(border_col))

	if use_bbcode:
		var rich := RichTextLabel.new()
		rich.bbcode_enabled = true
		rich.fit_content = true
		rich.scroll_active = false
		rich.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rich.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rich.custom_minimum_size = Vector2(160, 0)
		rich.text = default_text
		panel.add_child(rich)
		return {"panel": panel, "label": rich}

	var lbl := Label.new()
	lbl.text = default_text
	lbl.custom_minimum_size = Vector2(160, 0)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(lbl)
	return {"panel": panel, "label": lbl}


static func make_centered_flow(h_sep: int = 8, v_sep: int = 8) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", h_sep)
	flow.add_theme_constant_override("v_separation", v_sep)
	return flow


static func spawn_pulse_ring(cell: Control, ring_color: Color = Color(1.0, 0.88, 0.25)) -> void:
	if cell == null or not is_instance_valid(cell) or not cell.is_inside_tree():
		return
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.pivot_offset_ratio = Vector2(0.5, 0.5)
	ring.add_theme_stylebox_override("panel", GameUITheme.make_pulse_ring_style(ring_color))
	ring.scale = Vector2(0.35, 0.35)
	ring.modulate.a = 1.0
	cell.add_child(ring)

	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.16, 1.16), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.12)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.32).set_delay(0.14)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ring):
			ring.queue_free()
	)
