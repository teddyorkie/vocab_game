class_name PatternSparkBoard
extends ArcadeBoardBase
## Synced Watch-then-Tap accessible musical/color sequence board for Pattern Spark.

var _pad_grid: GridContainer
var _status_lbl: Label
var _progress_panel: PanelContainer
var _progress_lbl: RichTextLabel

var _pad_btns: Array[Button] = []
var _seq: Array[int] = []
var _expected: Array[int] = []
var _taps: Array[int] = []
var _is_watching := false
var _watch_token := 0
var _watch_step_idx := -1
var _watch_wait_left := 0.0
var _watch_step_sec := 0.44


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	var strip := make_pill_strip("Watch closely...", 56, Color(0.55, 0.96, 0.68), true)
	_progress_panel = strip["panel"] as PanelContainer
	_progress_lbl = strip["label"] as RichTextLabel
	_progress_lbl.add_theme_font_size_override("normal_font_size", 22)
	_progress_lbl.add_theme_font_size_override("bold_font_size", 22)
	add_child(_progress_panel)

	_status_lbl = Label.new()
	_status_lbl.text = ""
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.custom_minimum_size = Vector2(180, 0)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	add_child(_status_lbl)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(center)

	_pad_grid = GridContainer.new()
	_pad_grid.columns = 2
	_pad_grid.add_theme_constant_override("h_separation", 12)
	_pad_grid.add_theme_constant_override("v_separation", 12)
	center.add_child(_pad_grid)
	set_process(false)


func _on_setup_round() -> void:
	_watch_token += 1
	_is_watching = false
	set_process(false)
	_taps.clear()
	_pad_btns.clear()
	for c: Node in _pad_grid.get_children():
		c.queue_free()

	_seq.clear()
	var raw_seq: Variant = _entry.get("sequence", [])
	if raw_seq is Array:
		for item: Variant in (raw_seq as Array):
			_seq.append(int(item))
	_expected = PatternSparkLogic.expected_sequence(_entry)

	var pad_count := clampi(int(_entry.get("pad_count", 4)), 4, 6)
	_pad_grid.columns = 3 if pad_count > 4 else 2

	for i: int in range(pad_count):
		var pdef: Dictionary = PatternSparkLogic.PAD_DEFS[i]
		var base_col := pdef["color"] as Color
		var border_col := pdef["border"] as Color
		var norm_sb := GameUITheme._make_chunky_box(base_col, border_col, 3, 6, 16, 10)
		var hov_sb := GameUITheme._make_chunky_box(base_col.lightened(0.16), GameUITheme.COL_FOCUS, 3, 6, 16, 10)
		var label_txt := "%s\n%s" % [str(pdef["symbol"]), str(pdef["note"])]
		var pad_btn := make_chunky_tile(label_txt, i, Vector2(92, 82), 24, norm_sb, hov_sb)
		pad_btn.add_theme_color_override("font_color", PatternSparkLogic.PAD_INK)
		pad_btn.add_theme_color_override("font_hover_color", PatternSparkLogic.PAD_INK)
		pad_btn.add_theme_color_override("font_pressed_color", PatternSparkLogic.PAD_INK)
		pad_btn.add_theme_color_override("font_focus_color", PatternSparkLogic.PAD_INK)
		pad_btn.add_theme_color_override("font_disabled_color", PatternSparkLogic.PAD_INK)
		pad_btn.disabled = true
		pad_btn.pressed.connect(_on_pad_pressed.bind(i))
		_pad_grid.add_child(pad_btn)
		_pad_btns.append(pad_btn)

	_update_progress_strip()
	if is_inside_tree():
		_play_watch_sequence()
	else:
		_finish_watch_phase(_watch_token)


func _play_watch_sequence() -> void:
	_is_watching = true
	_watch_step_idx = -1
	_watch_wait_left = 0.28
	_watch_step_sec = clampf(float(_entry.get("watch_step_sec", 0.44)), 0.25, 0.70)
	timer_pause_changed.emit(true)
	_status_lbl.text = "Watch sequence (%d steps)..." % _seq.size()
	for btn: Button in _pad_btns:
		btn.disabled = true
	set_process(true)


func _process(delta: float) -> void:
	if not _is_watching or _round_finished:
		set_process(false)
		return
	_watch_wait_left -= delta
	if _watch_wait_left > 0.0:
		return
	_watch_step_idx += 1
	if _watch_step_idx >= _seq.size():
		_finish_watch_phase(_watch_token)
		return
	var pad_idx := _seq[_watch_step_idx]
	if pad_idx >= 0 and pad_idx < _pad_btns.size():
		var pdef: Dictionary = PatternSparkLogic.PAD_DEFS[pad_idx]
		var btn := _pad_btns[pad_idx]
		spawn_pulse_ring(btn, pdef["border"] as Color)
		sfx_requested.emit(pdef["sfx"] as StringName, 0.0)
		var watch_tokens: PackedStringArray = []
		for wi: int in range(_seq.size()):
			if wi <= _watch_step_idx:
				var wd: Dictionary = PatternSparkLogic.PAD_DEFS[_seq[wi]]
				watch_tokens.append("[color=%s][b]%s[/b][/color]" % [str(wd.get("hex", "#FFFFFF")), str(wd["symbol"])])
			else:
				watch_tokens.append("[color=#7A8BA8]○[/color]")
		_progress_lbl.text = "Watch: %s" % " ".join(watch_tokens)
	_watch_wait_left = _watch_step_sec


func _finish_watch_phase(token: int) -> void:
	if token != _watch_token or _round_finished:
		return
	_is_watching = false
	set_process(false)
	timer_pause_changed.emit(false)
	for btn: Button in _pad_btns:
		btn.disabled = false
	if bool(_entry.get("reverse_required", false)):
		_status_lbl.text = "★ BOSS: Tap in REVERSE order! ★"
	else:
		_status_lbl.text = "Your turn! Tap in ORDER!"
	_update_progress_strip()


func _on_pad_pressed(pad_idx: int) -> void:
	if _round_finished or _is_watching or pad_idx < 0 or pad_idx >= _pad_btns.size():
		return
	var pdef: Dictionary = PatternSparkLogic.PAD_DEFS[pad_idx]
	spawn_pulse_ring(_pad_btns[pad_idx], pdef["border"] as Color)
	sfx_requested.emit(pdef["sfx"] as StringName, 0.0)

	if _taps.size() >= _expected.size():
		return
	_taps.append(pad_idx)
	_update_progress_strip()
	if _taps.size() == _expected.size():
		submit_requested.emit(get_submission_payload())


func skip_watch_phase_for_test() -> void:
	_finish_watch_phase(_watch_token)


func tap_pad(pad_idx: int) -> void:
	_on_pad_pressed(pad_idx)


func get_pad_buttons() -> Array[Button]:
	return _pad_btns.duplicate()


func get_progress_text() -> String:
	return _progress_lbl.text


func clear_input() -> void:
	_taps.clear()
	_update_progress_strip()


func get_submission_payload() -> String:
	return PatternSparkLogic.sequence_to_string(_taps)


func _update_progress_strip() -> void:
	if _expected.is_empty():
		_progress_lbl.text = "Ready"
		return
	var tokens: PackedStringArray = []
	for i: int in range(_expected.size()):
		if i < _taps.size():
			var pid := _taps[i]
			var pdef: Dictionary = PatternSparkLogic.PAD_DEFS[pid]
			tokens.append("[color=%s][b]%s[/b][/color]" % [str(pdef.get("hex", "#FFFFFF")), str(pdef["symbol"])])
		else:
			tokens.append("[color=#7A8BA8]○[/color]")
	_progress_lbl.text = "  ".join(tokens)


func can_use_solo_hint() -> bool:
	return super.can_use_solo_hint() and not _is_watching


func _on_trigger_solo_hint() -> bool:
	if _is_watching or _taps.size() >= _expected.size():
		return false
	var next_pad := _expected[_taps.size()]
	if next_pad >= 0 and next_pad < _pad_btns.size():
		var pdef: Dictionary = PatternSparkLogic.PAD_DEFS[next_pad]
		spawn_pulse_ring(_pad_btns[next_pad], Color(1.0, 0.88, 0.25))
		sfx_requested.emit(pdef["sfx"] as StringName, 0.0)
		banner_requested.emit("Hint step #%d: %s %s (%s)" % [_taps.size() + 1, str(pdef["symbol"]), str(pdef["name"]), str(pdef["note"])])
		return true
	return false


func on_round_finished(_won: bool, _entry_data: Dictionary) -> void:
	_round_finished = true
	_watch_token += 1
	_is_watching = false
	set_process(false)
	for btn: Button in _pad_btns:
		btn.disabled = true
