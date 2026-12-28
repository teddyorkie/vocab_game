class_name RemediationOverlay
extends PanelContainer
## Floating modal dialog for Solo wrong-attempt remediation (3s cooldown) and
## Multiplayer post-match personal remediation queue (10s cooldown per card).

signal remediation_dismissed
signal queue_finished

var _card: PanelContainer
var _title_lbl: Label
var _badge_lbl: Label
var _wrong_lbl: Label
var _phrase_lbl: Label
var _example_rich: RichTextLabel
var _note_lbl: Label
var _alt_lbl: Label
var _action_btn: Button

var _queue: Array[Dictionary] = []
var _current_idx := 0
var _is_queue_mode := false
var _cooldown_left := 0.0
var _cooldown_duration := 3.0


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", _make_backdrop_style())

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(300, 0)
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_theme_stylebox_override("panel", GameUITheme._make_box(GameUITheme.COL_PANEL, GameUITheme.COL_FOCUS, 3, 20, 18))
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(260, 0)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	_card.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", GameUITheme.COL_FOCUS)
	vb.add_child(_title_lbl)

	_badge_lbl = Label.new()
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_badge_lbl.add_theme_font_size_override("font_size", 17)
	_badge_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
	vb.add_child(_badge_lbl)

	_wrong_lbl = Label.new()
	_wrong_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrong_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wrong_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.56))
	vb.add_child(_wrong_lbl)

	_phrase_lbl = Label.new()
	_phrase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phrase_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phrase_lbl.add_theme_font_size_override("font_size", 23)
	_phrase_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	vb.add_child(_phrase_lbl)

	var ex_panel := PanelContainer.new()
	ex_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex_panel.add_theme_stylebox_override("panel", GameUITheme.make_pill_strip_style(Color(0.44, 0.82, 1.0)))
	vb.add_child(ex_panel)

	var ex_vb := VBoxContainer.new()
	ex_vb.add_theme_constant_override("separation", 6)
	ex_panel.add_child(ex_vb)

	var ex_hdr := Label.new()
	ex_hdr.text = "SECOND EXAMPLE"
	ex_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ex_hdr.add_theme_font_size_override("font_size", 15)
	ex_hdr.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0))
	ex_vb.add_child(ex_hdr)

	_example_rich = RichTextLabel.new()
	_example_rich.bbcode_enabled = true
	_example_rich.fit_content = true
	_example_rich.scroll_active = false
	_example_rich.custom_minimum_size = Vector2(220, 0)
	_example_rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_example_rich.add_theme_font_size_override("normal_font_size", 21)
	_example_rich.add_theme_font_size_override("bold_font_size", 21)
	ex_vb.add_child(_example_rich)

	_note_lbl = Label.new()
	_note_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT)
	vb.add_child(_note_lbl)

	_alt_lbl = Label.new()
	_alt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alt_lbl.add_theme_color_override("font_color", Color(0.76, 0.94, 0.86))
	vb.add_child(_alt_lbl)

	_action_btn = Button.new()
	_action_btn.custom_minimum_size = Vector2(240, 54)
	_action_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_action_btn.add_theme_stylebox_override("normal", GameUITheme.make_primary_button_style())
	_action_btn.pressed.connect(_on_action_pressed)
	vb.add_child(_action_btn)


func _process(delta: float) -> void:
	if not visible or _cooldown_left <= 0.0:
		return
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	_refresh_button_state()


func show_single_remediation(entry: Dictionary, chosen_wrong: String, cooldown_sec: float = 3.0) -> void:
	_is_queue_mode = false
	_queue.clear()
	_current_idx = 0
	_cooldown_duration = cooldown_sec
	_cooldown_left = maxf(0.0, cooldown_sec)
	_populate_card(entry, chosen_wrong)
	visible = true
	_refresh_button_state()


func show_post_match_queue(entries: Array[Dictionary], cooldown_sec: float = 10.0) -> void:
	_queue.clear()
	for e: Dictionary in entries:
		_queue.append(e.duplicate(true))
	if _queue.is_empty():
		visible = false
		queue_finished.emit()
		return
	_is_queue_mode = true
	_current_idx = 0
	_cooldown_duration = cooldown_sec
	_cooldown_left = maxf(0.0, cooldown_sec)
	var item := _queue[_current_idx]
	_populate_card(item, str(item.get("chosen_wrong", "")))
	visible = true
	_refresh_button_state()


func _populate_card(entry: Dictionary, chosen_wrong: String) -> void:
	var type_lbl := str(entry.get("type_label", entry.get("topic", "Collocations")))
	var cefr := str(entry.get("cefr", ""))
	if _is_queue_mode:
		_title_lbl.text = "📖 Post-Match Review (%d of %d)" % [_current_idx + 1, _queue.size()]
	else:
		_title_lbl.text = "📖 Learn This Partnership (1 Try Left!)"
	_badge_lbl.text = "%s • CEFR %s" % [type_lbl, cefr]

	var trimmed_wrong := chosen_wrong.strip_edges()
	var is_dropped := bool(entry.get("was_dropped", false)) or trimmed_wrong == WordStackLogic.DROPPED_CHOICE_SENTINEL
	if is_dropped:
		var prompt_anchor := str(entry.get("anchor", "")).strip_edges()
		if prompt_anchor.is_empty() and not str(entry.get("phrase", "")).strip_edges().is_empty():
			prompt_anchor = str(WordStackLogic.decompose_entry(entry).get("anchor", "")).strip_edges()
		if prompt_anchor.contains("___"):
			_wrong_lbl.text = "You didn't answer %s" % prompt_anchor
		else:
			_wrong_lbl.text = "You didn't answer this word"
		_wrong_lbl.show()
	elif not trimmed_wrong.is_empty():
		_wrong_lbl.text = "Your choice: \"%s\" — not the natural pair" % trimmed_wrong
		_wrong_lbl.show()
	else:
		_wrong_lbl.hide()

	_phrase_lbl.text = "Natural Partnership: \"%s\"" % str(entry.get("phrase", str(entry.get("word", ""))))
	_example_rich.text = "[center]%s[/center]" % CollocationsLogic.format_second_example_bbcode(entry)

	var note_txt := str(entry.get("note", "")).strip_edges()
	_note_lbl.text = "Tip: %s" % note_txt if not note_txt.is_empty() else ""
	_note_lbl.visible = not note_txt.is_empty()

	var alts_raw: Variant = entry.get("alt_answers", [])
	var alt_parts: PackedStringArray = []
	if alts_raw is Array:
		for a: Variant in (alts_raw as Array):
			var s := str(a).strip_edges()
			if not s.is_empty():
				alt_parts.append(s)
	if not alt_parts.is_empty():
		_alt_lbl.text = "Also natural: %s" % ", ".join(alt_parts)
		_alt_lbl.show()
	else:
		_alt_lbl.hide()

	if is_inside_tree():
		var vp_w := get_viewport_rect().size.x
		_card.custom_minimum_size = Vector2(clampf(vp_w - 64.0, 280.0, 620.0), 0)


func _refresh_button_state() -> void:
	if _cooldown_left > 0.0:
		_action_btn.disabled = true
		_action_btn.text = "Study Second Example... (%.1fs)" % _cooldown_left
		return
	_action_btn.disabled = false
	if _is_queue_mode:
		if _current_idx + 1 < _queue.size():
			_action_btn.text = "Next Missed Word (%d/%d)" % [_current_idx + 2, _queue.size()]
		else:
			_action_btn.text = "Continue to Summary"
	else:
		_action_btn.text = "Got it — Try Again (1 Left)"


func _on_action_pressed() -> void:
	if _cooldown_left > 0.0:
		return
	if not _is_queue_mode:
		visible = false
		remediation_dismissed.emit()
		return
	_current_idx += 1
	if _current_idx >= _queue.size():
		visible = false
		_is_queue_mode = false
		_queue.clear()
		queue_finished.emit()
		return
	_cooldown_left = maxf(0.0, _cooldown_duration)
	var item := _queue[_current_idx]
	_populate_card(item, str(item.get("chosen_wrong", "")))
	_refresh_button_state()


func skip_cooldown_for_test() -> void:
	_cooldown_left = 0.0
	_refresh_button_state()


func get_cooldown_left() -> float:
	return _cooldown_left


func get_card_count() -> int:
	return _queue.size() if _is_queue_mode else (1 if visible else 0)


func get_current_card_index() -> int:
	return _current_idx


func is_active() -> bool:
	return visible


func get_action_button() -> Button:
	return _action_btn


func get_wrong_label_text() -> String:
	return _wrong_lbl.text if _wrong_lbl.visible else ""


static func _make_backdrop_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.16, 0.86)
	return sb
