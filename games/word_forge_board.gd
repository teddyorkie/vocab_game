class_name WordForgeBoard
extends ArcadeBoardBase
## Typed sentence-completion board for Word Forge with 3-tier progressive hints.

var _prompt_label: Label
var _hint_label: Label
var _input: LineEdit

var _target_word := ""
var _hint_tier := 0


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	_prompt_label = Label.new()
	_prompt_label.text = "Type exact word form..."
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
	add_child(_prompt_label)

	_hint_label = Label.new()
	_hint_label.custom_minimum_size = Vector2(200, 0)
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	_hint_label.visible = false
	add_child(_hint_label)

	_input = LineEdit.new()
	_input.custom_minimum_size = Vector2(280, 76)
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_input.clear_button_enabled = true
	_input.caret_blink = true
	_input.caret_blink_interval = 0.55
	_input.caret_force_displayed = true
	_input.add_theme_font_size_override("font_size", 28)
	_input.add_theme_constant_override("caret_width", 4)
	_input.add_theme_color_override("caret_color", Color(1.0, 0.90, 0.25))
	_input.add_theme_stylebox_override("normal", GameUITheme.make_word_forge_input_style(false))
	_input.add_theme_stylebox_override("focus", GameUITheme.make_word_forge_input_style(true))
	_input.text_submitted.connect(func(txt: String) -> void:
		if not _round_finished:
			submit_requested.emit(txt.strip_edges())
	)
	add_child(_input)


func _on_setup_round() -> void:
	_target_word = str(_entry.get("word", "")).to_upper()
	_hint_tier = 0
	_hint_label.text = ""
	_hint_label.visible = false
	_input.text = ""
	_input.editable = true


func focus_initial_control() -> void:
	_focus_input()


func focus_typing_control() -> void:
	_focus_input()


func _focus_input() -> void:
	if _round_finished or not is_inside_tree() or not is_instance_valid(_input):
		return
	if not _input.is_visible_in_tree():
		return
	_input.editable = true
	_input.grab_focus()
	_input.edit()
	_input.caret_column = _input.text.length()


func clear_input() -> void:
	if _round_finished:
		return
	_input.text = ""
	_focus_input()


func get_submission_payload() -> String:
	return _input.text.strip_edges()


func on_server_event(event: Dictionary) -> void:
	var kind := str(event.get("kind", ""))
	if kind == "auto_assist" or kind == "manual_hint" or kind == "hint_tier":
		var tier_val := int(event.get("tier", event.get("slot_index", 0)))
		apply_hint_tier(tier_val)


func apply_hint_tier(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	if clamped <= _hint_tier:
		return
	_hint_tier = clamped
	var lines: Array[String] = []
	if _hint_tier >= 1:
		lines.append("Part of speech: %s" % str(_entry.get("target_pos", "word form")))
	if _hint_tier >= 2:
		lines.append("Affix: %s" % format_affix_hint(_entry))
	if _hint_tier >= 3:
		lines.append("Pattern: %s" % format_pattern_hint(_target_word))
	_hint_label.text = "\n".join(lines)
	_hint_label.visible = true


func on_round_finished(_won: bool, _entry_data: Dictionary) -> void:
	_round_finished = true
	if is_instance_valid(_input):
		_input.editable = false


func _on_apply_responsive_scale() -> void:
	if is_instance_valid(_input):
		var wf_h := 88 if _scale_val >= 1.50 else (82 if _scale_val >= 1.32 else 74)
		_input.custom_minimum_size = Vector2(280, wf_h)
		_input.add_theme_font_size_override("font_size", _tile_font_size)


func get_input_line_edit() -> LineEdit:
	return _input


func get_hint_text() -> String:
	return _hint_label.text if _hint_label.visible else ""


func is_hint_visible() -> bool:
	return _hint_label.visible


static func format_affix_hint(entry: Dictionary) -> String:
	var pfx := str(entry.get("prefix_hint", "")).strip_edges()
	var sfx := str(entry.get("suffix_hint", "")).strip_edges()
	var parts: Array[String] = []
	if not pfx.is_empty():
		parts.append("prefix %s" % pfx)
	if not sfx.is_empty():
		parts.append("suffix %s" % sfx)
	if parts.is_empty():
		return "Root stem change / internal spelling shift"
	return " + ".join(parts)


static func format_pattern_hint(word: String) -> String:
	var up := word.strip_edges().to_upper()
	var n := up.length()
	if n <= 1:
		return "%s (%d letter)" % [up, n]
	if n == 2:
		return "%s _ (%d letters)" % [up.substr(0, 1), n]
	var middle: Array[String] = []
	for _i: int in range(n - 2):
		middle.append("_")
	return "%s %s %s (%d letters)" % [up.substr(0, 1), " ".join(middle), up.substr(n - 1, 1), n]
