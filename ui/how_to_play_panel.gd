extends Control
## Modal 3-page interactive visual guide ("How to Play") accessible from the top-left ? button.

signal closed

@onready var page_label: Label = %HelpPageLabel
@onready var close_btn: Button = %HelpCloseBtn
@onready var prev_btn: Button = %HelpPrevBtn
@onready var next_btn: Button = %HelpNextBtn
@onready var page1: VBoxContainer = %HelpPage1
@onready var page2: VBoxContainer = %HelpPage2
@onready var page3: VBoxContainer = %HelpPage3

var _current_page := 0
var _pages: Array[VBoxContainer] = []


func _ready() -> void:
	_pages = [page1, page2, page3]
	_build_page_1()
	_build_page_2()
	_build_page_3()
	close_btn.pressed.connect(_on_close_pressed)
	prev_btn.pressed.connect(_on_prev_pressed)
	next_btn.pressed.connect(_on_next_pressed)
	show_page(0)


func open_guide(start_page: int = 0) -> void:
	show_page(start_page)
	show()
	close_btn.grab_focus()


func show_page(idx: int) -> void:
	_current_page = clampi(idx, 0, _pages.size() - 1)
	for i: int in range(_pages.size()):
		_pages[i].visible = (i == _current_page)
	page_label.text = "Page %d / %d" % [_current_page + 1, _pages.size()]
	prev_btn.disabled = (_current_page == 0)
	next_btn.disabled = (_current_page == _pages.size() - 1)


func get_page_count() -> int:
	return _pages.size()


func get_current_page() -> int:
	return _current_page


func _on_prev_pressed() -> void:
	show_page(_current_page - 1)


func _on_next_pressed() -> void:
	show_page(_current_page + 1)


func _on_close_pressed() -> void:
	hide()
	closed.emit()


func _build_page_1() -> void:
	# 1. Timer slider bar mockup
	var timer_row := HBoxContainer.new()
	timer_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_row.add_theme_constant_override("separation", 10)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(140, 24)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = 20.0
	bar.value = 13.5
	bar.show_percentage = false
	timer_row.add_child(bar)
	var t_lbl := Label.new()
	t_lbl.text = "13.5s"
	timer_row.add_child(t_lbl)
	page1.add_child(_make_section_card(
		"1. Timer Bar (Speed Bonus & Auto-Assist)",
		timer_row,
		"Beat the countdown to earn extra speed points! If Auto-Assist is enabled, helper letters appear automatically as time drops."
	))

	# 2. Slots & Letter Tiles mockup
	var tile_box := VBoxContainer.new()
	tile_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile_box.add_theme_constant_override("separation", 8)
	var slot_flow := HFlowContainer.new()
	slot_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	slot_flow.add_theme_constant_override("h_separation", 8)
	for ch: String in ["S", "T", "", "R"]:
		slot_flow.add_child(_make_demo_tile(ch, 0, true))
	tile_box.add_child(slot_flow)

	var frame := DottedFrame.new()
	frame.pad_x = 14
	frame.pad_y = 12
	var bank_flow := HFlowContainer.new()
	bank_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	bank_flow.add_theme_constant_override("h_separation", 8)
	bank_flow.add_theme_constant_override("v_separation", 6)
	var demo_letters := ["R", "A", "T", "S"]
	for i: int in range(demo_letters.size()):
		var btn := _make_demo_tile(demo_letters[i], i, false)
		if i != 1:
			btn.text = ""
			btn.disabled = true
		bank_flow.add_child(btn)
	frame.add_child(bank_flow)
	tile_box.add_child(frame)
	page1.add_child(_make_section_card(
		"2. Letter Tiles & Answer Slots",
		tile_box,
		"Tap scrambled tiles (or type letters on desktop) to fill the golden answer slots. Tap a placed slot or Clear to put a letter back."
	))

	# 3. Hint element mockup
	var hint_visual := HFlowContainer.new()
	hint_visual.alignment = FlowContainer.ALIGNMENT_CENTER
	hint_visual.add_theme_constant_override("h_separation", 10)
	hint_visual.add_theme_constant_override("v_separation", 6)
	var hint_btn := Button.new()
	hint_btn.text = "Hint"
	hint_btn.disabled = true
	hint_btn.custom_minimum_size = Vector2(88, 44)
	hint_btn.add_theme_stylebox_override("disabled", GameUITheme.make_hint_button_style())
	hint_btn.add_theme_color_override("font_disabled_color", GameUITheme.COL_TEXT)
	hint_visual.add_child(hint_btn)

	var prefix := Label.new()
	prefix.text = "Hint:"
	prefix.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	hint_visual.add_child(prefix)

	for ch: String in ["_", "_", "A", "_"]:
		var cell := Label.new()
		cell.text = ch
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.custom_minimum_size = Vector2(32, 34)
		cell.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35) if ch != "_" else GameUITheme.COL_TEXT_MUTED)
		if ch != "_":
			var ring := Panel.new()
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ring.set_anchors_preset(Control.PRESET_FULL_RECT)
			var r_sb := StyleBoxFlat.new()
			r_sb.bg_color = Color(1.0, 0.88, 0.25, 0.20)
			r_sb.border_color = Color(1.0, 0.88, 0.25)
			r_sb.set_border_width_all(3)
			r_sb.set_corner_radius_all(18)
			ring.add_theme_stylebox_override("panel", r_sb)
			cell.add_child(ring)
		hint_visual.add_child(cell)
	page1.add_child(_make_section_card(
		"3. Hint Button & Clue Strip",
		hint_visual,
		"In Solo Play, tap Hint anytime to reveal one letter position with a gold ring at no point cost. Hints are disabled in Multiplayer."
	))


func _build_page_2() -> void:
	# 1. Score, streak & diamonds HUD mockup
	var hud_flow := HFlowContainer.new()
	hud_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	hud_flow.add_theme_constant_override("h_separation", 14)
	hud_flow.add_theme_constant_override("v_separation", 6)

	var score_lbl := Label.new()
	score_lbl.text = "Score: 245"
	score_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	hud_flow.add_child(score_lbl)

	var streak_lbl := Label.new()
	streak_lbl.text = "🔥 3"
	hud_flow.add_child(streak_lbl)

	var d_box := HBoxContainer.new()
	d_box.add_theme_constant_override("separation", 4)
	for filled_flag: bool in [true, true, false]:
		var d := DiamondIcon.new()
		d.custom_minimum_size = Vector2(30, 30)
		d.filled = filled_flag
		d_box.add_child(d)
	hud_flow.add_child(d_box)

	page2.add_child(_make_section_card(
		"Score, Streak & Diamonds (💎)",
		hud_flow,
		"Correct answers build your 🔥 Streak bonus! You start with 3 green Diamonds — a wrong check or timeout costs 1 diamond (or a 1.5s lockout)."
	))

	# 2. Completed word card mockup
	var word_card := VBoxContainer.new()
	word_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word_card.add_theme_constant_override("separation", 6)

	var solved_lbl := Label.new()
	solved_lbl.text = "✔ Correct! +165 pts — STAR /stɑːr/"
	solved_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	solved_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	word_card.add_child(solved_lbl)

	var ex_lbl := RichTextLabel.new()
	ex_lbl.bbcode_enabled = true
	ex_lbl.fit_content = true
	ex_lbl.add_theme_color_override("default_color", Color(0.5, 0.96, 0.64))
	ex_lbl.text = "Example: Every bright [b][color=#FFD166]star[/color][/b] shines in the night sky."
	word_card.add_child(ex_lbl)

	var audio_btn := Button.new()
	audio_btn.text = "🔊 Pronunciation"
	audio_btn.disabled = true
	audio_btn.custom_minimum_size = Vector2(180, 42)
	audio_btn.add_theme_stylebox_override("disabled", GameUITheme.make_primary_button_style())
	audio_btn.add_theme_color_override("font_disabled_color", GameUITheme.COL_TEXT)
	word_card.add_child(audio_btn)

	page2.add_child(_make_section_card(
		"Completed Word Review & Audio",
		word_card,
		"After each turn, check the green example sentence and hear pronunciation. At session end, missed words appear first in red so you can review them."
	))


func _build_page_3() -> void:
	# Boss/Bonus round with 2 extra letters
	var boss_wrap := VBoxContainer.new()
	boss_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_wrap.add_theme_constant_override("separation", 10)

	var badge := Label.new()
	badge.text = "★ BONUS ROUND — 2× SCORE & +1 💎 ★"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge.add_theme_stylebox_override("normal", GameUITheme.make_boss_badge_style())
	boss_wrap.add_child(badge)

	var slot_flow := HFlowContainer.new()
	slot_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	slot_flow.add_theme_constant_override("h_separation", 8)
	for ch: String in ["P", "L", "A", "N", "T"]:
		slot_flow.add_child(_make_demo_tile(ch, 0, true))
	boss_wrap.add_child(slot_flow)

	var frame := DottedFrame.new()
	frame.pad_x = 14
	frame.pad_y = 12
	var bank_flow := HFlowContainer.new()
	bank_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	bank_flow.add_theme_constant_override("h_separation", 8)
	bank_flow.add_theme_constant_override("v_separation", 6)
	var bank_items := [
		{"ch": "N", "extra": false},
		{"ch": "X", "extra": true},
		{"ch": "P", "extra": false},
		{"ch": "T", "extra": false},
		{"ch": "Z", "extra": true},
		{"ch": "L", "extra": false},
		{"ch": "A", "extra": false},
	]
	for i: int in range(bank_items.size()):
		var item: Dictionary = bank_items[i]
		var col_box := VBoxContainer.new()
		col_box.add_theme_constant_override("separation", 2)
		var is_extra := bool(item["extra"])
		col_box.add_child(_make_demo_tile(str(item["ch"]), i, false, is_extra))
		if is_extra:
			var tag := Label.new()
			tag.text = "Extra"
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.add_theme_font_size_override("font_size", 13)
			tag.add_theme_color_override("font_color", Color(1.0, 0.56, 0.72))
			col_box.add_child(tag)
		bank_flow.add_child(col_box)
	frame.add_child(bank_flow)
	boss_wrap.add_child(frame)

	page3.add_child(_make_section_card(
		"Bonus Round: 2 Extra Decoy Letters!",
		boss_wrap,
		"Word 5 and the final word trigger a Bonus Round! Look closely — 2 extra decoy letters (like X and Z above) are mixed into the tile bank and won't fit the slots. Solve it to earn 2× points and recover +1 💎!"
	))


func _make_section_card(heading: String, visual: Control, explanation: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var h_lbl := Label.new()
	h_lbl.text = heading
	h_lbl.custom_minimum_size = Vector2(180, 0)
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	vb.add_child(h_lbl)

	vb.add_child(visual)

	var exp_lbl := Label.new()
	exp_lbl.text = explanation
	exp_lbl.custom_minimum_size = Vector2(180, 0)
	exp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exp_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
	vb.add_child(exp_lbl)

	return card


func _make_demo_tile(letter: String, palette_idx: int, is_slot: bool, is_extra: bool = false) -> Button:
	var btn := Button.new()
	btn.text = letter
	btn.disabled = true
	btn.custom_minimum_size = Vector2(46, 46)
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_disabled_color", GameUITheme.COL_TEXT)
	if is_slot:
		btn.add_theme_stylebox_override("disabled", GameUITheme.make_answer_slot_style())
	elif is_extra:
		btn.add_theme_stylebox_override("disabled", GameUITheme.make_skip_button_style())
	else:
		btn.add_theme_stylebox_override("disabled", GameUITheme.make_letter_tile_style(palette_idx))
	return btn
