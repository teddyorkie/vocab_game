class_name CollocationsBoard
extends ArcadeBoardBase
## Choosing-only collocation & phrasal verb board (4 choices normal, 6 Boss choices, 50/50 Solo hint, 2s MP lockout).

var _badge_lbl: Label
var _sentence_panel: PanelContainer
var _sentence_lbl: RichTextLabel
var _status_lbl: Label
var _grid: GridContainer

var _choices: Array[String] = []
var _buttons: Array[Button] = []
var _crossed: Dictionary = {}
var _eliminated_5050: Dictionary = {}
var _selected_choice := ""
var _eliminated := false
var _lockout_left := 0.0
var _attempts_used := 0
var _is_mobile_layout := false
var _is_large_text := false


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	_badge_lbl = Label.new()
	_badge_lbl.text = ""
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_lbl.custom_minimum_size = Vector2(180, 0)
	_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_badge_lbl.add_theme_color_override("font_color", Color(0.70, 0.92, 1.0))
	add_child(_badge_lbl)

	var strip := make_pill_strip("", 64, GameUITheme.COL_TEXT, true)
	_sentence_panel = strip["panel"] as PanelContainer
	_sentence_lbl = strip["label"] as RichTextLabel
	_sentence_lbl.add_theme_font_size_override("normal_font_size", 21)
	_sentence_lbl.add_theme_font_size_override("bold_font_size", 21)
	add_child(_sentence_panel)

	_status_lbl = Label.new()
	_status_lbl.text = "Tap the natural partner word (or press 1-4)"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.custom_minimum_size = Vector2(180, 0)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	add_child(_status_lbl)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	add_child(_grid)


func _process(delta: float) -> void:
	if _lockout_left > 0.0 and not _round_finished and not _eliminated:
		_lockout_left = maxf(0.0, _lockout_left - delta)
		if _lockout_left <= 0.0:
			_refresh_button_states()
			_status_lbl.text = "Attempt 2 of 2 — choose carefully!"
		else:
			_status_lbl.text = "Wrong choice! Locked %.1fs (1 try left)" % _lockout_left


func _on_setup_round() -> void:
	_crossed.clear()
	_eliminated_5050.clear()
	_selected_choice = ""
	_eliminated = false
	_lockout_left = 0.0
	_attempts_used = 0
	_choices.clear()
	_buttons.clear()
	for child: Node in _grid.get_children():
		child.queue_free()

	var is_boss := bool(_entry.get("is_boss", _entry.get("boss_round", false)))
	var is_repeat := bool(_entry.get("is_repeat_spotlight", false))
	var raw_choices: Variant = _entry.get("round_choices", [])
	if raw_choices is Array and not (raw_choices as Array).is_empty():
		for item: Variant in (raw_choices as Array):
			_choices.append(str(item))
	else:
		_choices = CollocationsLogic.build_choices_for_round(_entry, is_boss)

	var type_lbl := str(_entry.get("type_label", _entry.get("topic", "Collocations")))
	var cefr := str(_entry.get("cefr", ""))
	if is_repeat:
		_badge_lbl.text = "🔁 REPEAT SPOTLIGHT • %s (%s) • New Example!" % [type_lbl, cefr]
		_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
	elif is_boss:
		_badge_lbl.text = "★ BOSS ROUND (2× PTS) • %s (%s) • 6 Confusables ★" % [type_lbl, cefr]
		_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.54, 0.78))
	else:
		_badge_lbl.text = "%s • CEFR %s" % [type_lbl, cefr]
		_badge_lbl.add_theme_color_override("font_color", Color(0.70, 0.92, 1.0))

	_render_prompt_sentence(false)
	_build_choice_buttons()
	_update_grid_layout()
	_status_lbl.text = "Tap the natural partner word (or press 1-%d)" % _choices.size()


func focus_initial_control() -> void:
	if _round_finished or _eliminated or _lockout_left > 0.0:
		return
	for btn: Button in _buttons:
		if is_instance_valid(btn) and not btn.disabled and btn.is_visible_in_tree():
			btn.grab_focus()
			return


func _render_prompt_sentence(revealed: bool) -> void:
	var tmpl := str(_entry.get("sentence", ""))
	var target := str(_entry.get("word", ""))
	if revealed:
		_sentence_lbl.text = "[center]%s[/center]" % CollocationsLogic.format_filled_sentence(tmpl, target, true)
	else:
		var highlighted := tmpl.replace("______", "[color=#FDE047][b]______[/b][/color]")
		_sentence_lbl.text = "[center]%s[/center]" % highlighted


func _build_choice_buttons() -> void:
	for i: int in range(_choices.size()):
		var choice_txt := _choices[i]
		var pal: Array = GameUITheme.TILE_PALETTE[i % GameUITheme.TILE_PALETTE.size()]
		var border_col := pal[1] as Color
		var base_col := (pal[0] as Color).darkened(0.32)
		var norm_sb := GameUITheme._make_chunky_box(base_col, border_col, 2, 5, 14, 10)
		var hov_sb := GameUITheme._make_chunky_box(base_col.lightened(0.16), GameUITheme.COL_FOCUS, 3, 5, 14, 10)
		var btn := make_chunky_tile("%d. %s" % [i + 1, choice_txt], i, Vector2(140, 56), 20, norm_sb, hov_sb)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = false
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(_on_choice_pressed.bind(i))
		_grid.add_child(btn)
		_buttons.append(btn)


func _on_choice_pressed(idx: int) -> void:
	if _round_finished or _eliminated or _lockout_left > 0.0:
		return
	if idx < 0 or idx >= _choices.size():
		return
	var choice_txt := _choices[idx]
	var low := choice_txt.to_lower()
	if _crossed.has(low) or _eliminated_5050.has(low):
		return
	_selected_choice = choice_txt
	sfx_requested.emit(&"tap", 0.03)
	submit_requested.emit(choice_txt)


func on_penalty(event: Dictionary) -> void:
	var wrong_pick := str(event.get("wrong_choice", "")).strip_edges()
	if not wrong_pick.is_empty():
		mark_wrong_choice(wrong_pick)
	if bool(event.get("eliminated", false)):
		set_eliminated()
	elif float(event.get("lockout", 0.0)) > 0.0:
		set_locked_out(float(event["lockout"]))


func get_choice_buttons() -> Array[Button]:
	return _buttons.duplicate()


func is_choice_crossed(choice_txt: String) -> bool:
	return _crossed.has(choice_txt.strip_edges().to_lower())


func is_choice_eliminated_5050(choice_txt: String) -> bool:
	return _eliminated_5050.has(choice_txt.strip_edges().to_lower())


func mark_wrong_choice(choice_txt: String) -> void:
	var low := choice_txt.strip_edges().to_lower()
	if not low.is_empty():
		_crossed[low] = true
	_attempts_used += 1
	_refresh_button_states()


func set_locked_out(seconds: float) -> void:
	if _round_finished or _eliminated:
		return
	_lockout_left = maxf(0.0, seconds)
	_refresh_button_states()
	if _lockout_left > 0.0:
		_status_lbl.text = "Wrong choice! Locked %.1fs (1 try left)" % _lockout_left


func set_eliminated() -> void:
	_eliminated = true
	_lockout_left = 0.0
	_refresh_button_states()
	_status_lbl.text = "No attempts left this round"


func _refresh_button_states() -> void:
	var target_low := str(_entry.get("word", "")).to_lower()
	for i: int in range(mini(_buttons.size(), _choices.size())):
		var btn := _buttons[i]
		var choice_txt := _choices[i]
		var low := choice_txt.to_lower()
		var is_crossed := _crossed.has(low)
		var is_5050 := _eliminated_5050.has(low)
		var pal: Array = GameUITheme.TILE_PALETTE[i % GameUITheme.TILE_PALETTE.size()]
		var border_col := pal[1] as Color
		var base_col := (pal[0] as Color).darkened(0.32)

		if _round_finished and low == target_low:
			var win_sb := GameUITheme._make_chunky_box(Color(0.11, 0.56, 0.33), Color(0.45, 0.96, 0.70), 3, 5, 14, 10)
			btn.add_theme_stylebox_override("normal", win_sb)
			btn.add_theme_stylebox_override("disabled", win_sb)
			btn.add_theme_color_override("font_disabled_color", GameUITheme.COL_TEXT)
			btn.text = "✓ %s" % choice_txt
			btn.disabled = true
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		elif is_crossed:
			var bad_sb := GameUITheme._make_box(Color(0.32, 0.14, 0.19), Color(0.78, 0.28, 0.34), 2, 14, 10)
			btn.add_theme_stylebox_override("disabled", bad_sb)
			btn.add_theme_color_override("font_disabled_color", Color(0.95, 0.65, 0.68))
			btn.text = "✕ %s" % choice_txt
			btn.disabled = true
			btn.modulate = Color(0.92, 0.80, 0.82, 0.85)
		elif is_5050:
			var dim_sb := GameUITheme._make_box(GameUITheme.COL_BTN_DISABLED, Color(0.24, 0.34, 0.52), 1, 14, 10)
			btn.add_theme_stylebox_override("disabled", dim_sb)
			btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.64, 0.78))
			btn.text = "— %s" % choice_txt
			btn.disabled = true
			btn.modulate = Color(0.72, 0.76, 0.84, 0.65)
		else:
			var norm_sb := GameUITheme._make_chunky_box(base_col, border_col, 2, 5, 14, 10)
			var hov_sb := GameUITheme._make_chunky_box(base_col.lightened(0.16), GameUITheme.COL_FOCUS, 3, 5, 14, 10)
			btn.add_theme_stylebox_override("normal", norm_sb)
			btn.add_theme_stylebox_override("hover", hov_sb)
			btn.add_theme_stylebox_override("disabled", GameUITheme._make_box(GameUITheme.COL_BTN_DISABLED, Color(0.24, 0.34, 0.52), 1, 14, 10))
			btn.text = "%d. %s" % [i + 1, choice_txt]
			btn.disabled = _round_finished or _eliminated or _lockout_left > 0.0
			btn.modulate = Color(0.84, 0.88, 0.95, 0.78) if _lockout_left > 0.0 else Color(1.0, 1.0, 1.0, 1.0)


func can_use_solo_hint() -> bool:
	if _hint_used or _round_finished or _eliminated:
		return false
	return _count_active_wrong_choices() >= 2


func _count_active_wrong_choices() -> int:
	var target_low := str(_entry.get("word", "")).to_lower()
	var cnt := 0
	for c: String in _choices:
		var low := c.to_lower()
		if low != target_low and not _crossed.has(low) and not _eliminated_5050.has(low):
			cnt += 1
	return cnt


func _on_trigger_solo_hint() -> bool:
	var target_low := str(_entry.get("word", "")).to_lower()
	var wrong_candidates: Array[String] = []
	for c: String in _choices:
		var low := c.to_lower()
		if low != target_low and not _crossed.has(low) and not _eliminated_5050.has(low):
			wrong_candidates.append(low)
	if wrong_candidates.size() < 2:
		return false

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i: int in range(wrong_candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := wrong_candidates[i]
		wrong_candidates[i] = wrong_candidates[j]
		wrong_candidates[j] = tmp

	_eliminated_5050[wrong_candidates[0]] = true
	_eliminated_5050[wrong_candidates[1]] = true
	_refresh_button_states()
	sfx_requested.emit(&"hint", 0.0)
	banner_requested.emit("50/50 Hint: 2 wrong options removed!")
	return true


func clear_input() -> void:
	_selected_choice = ""


func get_submission_payload() -> String:
	return _selected_choice


func get_choice_texts() -> Array[String]:
	return _choices.duplicate()


func get_active_choice_count() -> int:
	var cnt := 0
	for c: String in _choices:
		var low := c.to_lower()
		if not _crossed.has(low) and not _eliminated_5050.has(low):
			cnt += 1
	return cnt


func handle_key_input(key_ev: InputEventKey) -> bool:
	if _round_finished or _eliminated or _lockout_left > 0.0:
		return false
	if key_ev.ctrl_pressed or key_ev.alt_pressed or key_ev.meta_pressed:
		return false
	var kc := key_ev.keycode
	var idx := -1
	if kc >= KEY_1 and kc <= KEY_6:
		idx = int(kc) - int(KEY_1)
	elif kc >= KEY_KP_1 and kc <= KEY_KP_6:
		idx = int(kc) - int(KEY_KP_1)
	if idx >= 0 and idx < _choices.size():
		_on_choice_pressed(idx)
		return true
	return false


func on_round_finished(_won: bool, _entry_data: Dictionary) -> void:
	_round_finished = true
	_lockout_left = 0.0
	_render_prompt_sentence(true)
	_refresh_button_states()
	var phrase := str(_entry.get("phrase", str(_entry.get("word", ""))))
	_status_lbl.text = "Partnership: %s" % phrase


func _on_apply_responsive_scale() -> void:
	_is_large_text = _scale_val >= 1.40 or _tile_font_size >= 32
	_is_mobile_layout = (_scale_val >= 1.32 or _tile_font_size >= 30) and (get_viewport_rect().size.x < 1000.0 if is_inside_tree() else false)
	_update_grid_layout()


func _update_grid_layout() -> void:
	var is_boss := _choices.size() > 4
	var vp_w := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	if is_boss:
		_grid.columns = 2 if (vp_w < 780.0) else 3
	else:
		_grid.columns = 2

	var btn_h := 68 if _is_large_text else (62 if _is_mobile_layout else 56)
	var btn_w := 120 if vp_w < 780.0 else 160
	var font_sz := 23 if _is_large_text else (21 if _is_mobile_layout else 20)
	for btn: Button in _buttons:
		btn.custom_minimum_size = Vector2(btn_w, btn_h)
		btn.add_theme_font_size_override("font_size", font_sz)

	var sent_sz := 24 if _is_large_text else (22 if _is_mobile_layout else 21)
	_sentence_lbl.add_theme_font_size_override("normal_font_size", sent_sz)
	_sentence_lbl.add_theme_font_size_override("bold_font_size", sent_sz)
