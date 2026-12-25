extends Control
## Single-page annotated visual gameplay guide populated polymorphically from GameModules.

signal closed

@onready var title_label: Label = %HelpTitleLabel
@onready var close_btn: Button = %HelpCloseBtn
@onready var guide_content: VBoxContainer = %GuideContent

var _active_game_id := "anagram"


func _ready() -> void:
	close_btn.pressed.connect(_on_close_pressed)
	_rebuild_for_game("anagram")


func open_guide(game_id: String = "anagram") -> void:
	_rebuild_for_game(game_id)
	show()
	close_btn.grab_focus()


func get_active_game_id() -> String:
	return _active_game_id


func get_page_count() -> int:
	return 1


func _on_close_pressed() -> void:
	hide()
	closed.emit()


func _rebuild_for_game(game_id: String) -> void:
	var mod := GameRegistry.get_module(game_id)
	_active_game_id = mod.get_id()
	var spec := mod.get_guide_spec()
	title_label.text = str(spec.get("title", "❓ How to Play"))

	for child: Node in guide_content.get_children():
		guide_content.remove_child(child)
		child.queue_free()

	guide_content.add_child(_build_snapshot_card(mod, spec))
	guide_content.add_child(_build_callout_legend(spec.get("callouts", [])))


func _build_snapshot_card(mod: GameModule, spec: Dictionary) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.16, 0.33)
	sb.border_color = Color(0.42, 0.80, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(12)
	frame.add_theme_stylebox_override("panel", sb)

	var board := VBoxContainer.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_constant_override("separation", 10)
	frame.add_child(board)

	var caption := Label.new()
	caption.text = "Gameplay Preview & Callouts"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 15)
	caption.add_theme_color_override("font_color", Color(0.74, 0.90, 1.0))
	board.add_child(caption)

	var callouts: Array = spec.get("callouts", []) as Array
	board.add_child(annotate_row("1", callout_color(callouts, 0), _make_hud_preview(spec)))
	mod.populate_guide_snapshot(board, callouts, self)
	return frame


func make_boss_banner(txt: String) -> Label:
	var badge := Label.new()
	badge.text = txt
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(160, 0)
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge.add_theme_stylebox_override("normal", GameUITheme.make_boss_badge_style())
	return badge


func _make_hud_preview(spec: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)

	var stats_row := HFlowContainer.new()
	stats_row.add_theme_constant_override("h_separation", 12)
	var score_l := Label.new()
	score_l.text = "Score: 245"
	score_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	stats_row.add_child(score_l)
	var streak_l := Label.new()
	streak_l.text = "🔥 3"
	stats_row.add_child(streak_l)
	box.add_child(stats_row)

	var timer_row := HBoxContainer.new()
	timer_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_row.add_theme_constant_override("separation", 8)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(100, 20)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = float(spec.get("hud_max", 20.0))
	bar.value = float(spec.get("hud_val", 13.5))
	bar.show_percentage = false
	timer_row.add_child(bar)
	var t_lbl := Label.new()
	t_lbl.text = str(spec.get("hud_time", "13.5s"))
	timer_row.add_child(t_lbl)
	box.add_child(timer_row)
	return box


func annotate_row(num: String, accent: Color, content: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	row.add_child(_make_callout_pill(num, accent))
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(content)
	return row


func _build_callout_legend(callouts: Array) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	for entry: Variant in callouts:
		if not (entry is Dictionary):
			continue
		var item := entry as Dictionary
		var accent := item.get("color", GameUITheme.COL_FOCUS) as Color
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hbox := HBoxContainer.new()
		hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)
		hbox.add_child(_make_callout_pill(str(item.get("num", "1")), accent))

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		var hdr := Label.new()
		hdr.text = str(item.get("label", ""))
		hdr.custom_minimum_size = Vector2(140, 0)
		hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hdr.add_theme_color_override("font_color", accent)
		vb.add_child(hdr)

		var desc := Label.new()
		desc.text = str(item.get("text", ""))
		desc.custom_minimum_size = Vector2(140, 0)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
		vb.add_child(desc)
		hbox.add_child(vb)
		list.add_child(card)
	return list


func callout_color(callouts: Array, idx: int) -> Color:
	if idx >= 0 and idx < callouts.size() and callouts[idx] is Dictionary:
		return (callouts[idx] as Dictionary).get("color", GameUITheme.COL_FOCUS) as Color
	return GameUITheme.COL_FOCUS


func _make_callout_pill(num: String, accent: Color) -> Label:
	var pill := Label.new()
	pill.text = num
	pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.custom_minimum_size = Vector2(30, 30)
	pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pill.add_theme_font_size_override("font_size", 16)
	pill.add_theme_color_override("font_color", Color(0.06, 0.11, 0.22))
	var sb := StyleBoxFlat.new()
	sb.bg_color = accent
	sb.set_corner_radius_all(15)
	sb.set_content_margin_all(4)
	pill.add_theme_stylebox_override("normal", sb)
	return pill


func make_tag_button(label_text: String, style: StyleBoxFlat) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.disabled = true
	btn.custom_minimum_size = Vector2(78, 38)
	btn.add_theme_stylebox_override("disabled", style)
	btn.add_theme_color_override("font_disabled_color", GameUITheme.COL_TEXT)
	return btn


func make_demo_tile(letter: String, palette_idx: int, is_slot: bool, is_extra: bool = false) -> Button:
	var btn := Button.new()
	btn.text = letter
	btn.disabled = true
	btn.custom_minimum_size = Vector2(40, 40)
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_disabled_color", GameUITheme.COL_TEXT)
	if is_slot:
		btn.add_theme_stylebox_override("disabled", GameUITheme.make_answer_slot_style())
	elif is_extra:
		btn.add_theme_stylebox_override("disabled", GameUITheme.make_skip_button_style())
	else:
		btn.add_theme_stylebox_override("disabled", GameUITheme.make_letter_tile_style(palette_idx))
	return btn
