extends Control
## Single-page annotated visual gameplay guide shared cleanly across all games (DRY).

signal closed

const GUIDE_SPECS := {
	"anagram": {
		"title": "❓ How to Play: Word Anagram",
		"hud_time": "13.5s",
		"hud_val": 13.5,
		"hud_max": 20.0,
		"board_kind": "anagram",
		"callouts": [
			{
				"num": "1",
				"color": Color(0.32, 0.88, 1.0),
				"label": "Score, Streak & Timer",
				"text": "Solve faster for speed points and build your 🔥 Streak! A wrong Check triggers a 2.0s lockout and resets your streak.",
			},
			{
				"num": "2",
				"color": Color(1.0, 0.45, 0.72),
				"label": "Boss Round (2 Extra Decoy Letters)",
				"text": "Every 5th & final word is a ★ BONUS ROUND ★! Watch out — 2 extra decoy tiles (like X and Z) are mixed in and won't fit the slots. Ignore decoys to earn 2× score!",
			},
			{
				"num": "3",
				"color": Color(1.0, 0.86, 0.30),
				"label": "Slots, Tile Bank & Solo Hint",
				"text": "Tap scrambled tiles (or type on keyboard) to fill golden slots. In Solo, Hint reveals 1 letter position with a gold ring (free, up to 50%; disabled in Multiplayer).",
			},
		],
	},
	"word_formation": {
		"title": "❓ How to Play: Word Forge",
		"hud_time": "32.0s",
		"hud_val": 32.0,
		"hud_max": 45.0,
		"board_kind": "word_forge",
		"callouts": [
			{
				"num": "1",
				"color": Color(0.32, 0.88, 1.0),
				"label": "Score, Streak & Timer",
				"text": "Type the exact word form before the clock runs out for speed points & 🔥 Streak! Wrong checks trigger a 2.0s lockout.",
			},
			{
				"num": "2",
				"color": Color(1.0, 0.45, 0.72),
				"label": "Sentence Clue & Boss Round",
				"text": "Use the sentence context around ______ to pick the right grammar form. ⚡ BOSS STEM rounds award 2× score!",
			},
			{
				"num": "3",
				"color": Color(0.45, 0.96, 0.70),
				"label": "Stem Bracket & Typing Box",
				"text": "Change the yellow uppercase word beside ______ (e.g. [COMFORT] → uncomfortable) inside the large box with the blinking cursor, then press Enter or Check.",
			},
			{
				"num": "4",
				"color": Color(1.0, 0.86, 0.30),
				"label": "Progressive Hints",
				"text": "Part of speech unlocks at 25% time elapsed (or tap Solo Hint once to show Part of Speech early; disabled in Multiplayer), followed by Prefix/Suffix (50%) and Pattern (75%).",
			},
		],
	},
	"math_forge": {
		"title": "❓ How to Play: Math Forge",
		"hud_time": "32.0s",
		"hud_val": 32.0,
		"hud_max": 45.0,
		"board_kind": "math_forge",
		"callouts": [
			{
				"num": "1",
				"color": Color(0.32, 0.88, 1.0),
				"label": "Score, Streak & Timer",
				"text": "Solve faster for speed points! In Countdown mode, if time expires with no exact hit, the closest balanced answer within ±10 wins partial points.",
			},
			{
				"num": "2",
				"color": Color(1.0, 0.45, 0.72),
				"label": "Target & Boss Rules",
				"text": "Make 24 (Classic) or the 2–3 digit Countdown target. Boss Rounds require using ≥3 number tiles and unlock the x² square chip for 2× points!",
			},
			{
				"num": "3",
				"color": Color(1.0, 0.86, 0.30),
				"label": "Number Tiles & Exact Division",
				"text": "Each number tile can only be tapped once per expression, and division ÷ must yield an exact whole number. Solo Hint previews an opening step!",
			},
		],
	},
	"pattern_spark": {
		"title": "❓ How to Play: Pattern Spark",
		"hud_time": "11.5s",
		"hud_val": 11.5,
		"hud_max": 15.0,
		"board_kind": "pattern_spark",
		"callouts": [
			{
				"num": "1",
				"color": Color(0.32, 0.88, 1.0),
				"label": "Synced Watch → Sprint Clock",
				"text": "The round timer pauses while musical pads light up. Once Go! appears, race to repeat the sequence before anyone else!",
			},
			{
				"num": "2",
				"color": Color(1.0, 0.45, 0.72),
				"label": "Boss Reverse Rounds",
				"text": "On ★ BONUS ROUND ★, repeat the pattern BACKWARDS (last note first) to score 2× points!",
			},
			{
				"num": "3",
				"color": Color(0.45, 0.96, 0.70),
				"label": "Shape, Color & Note Pads",
				"text": "Every pad pairs a bold shape, bright color, and crisp musical pitch (C4–C5). Wrong sequences clear and trigger a 2.0s lockout; Solo Hint highlights your next step.",
			},
		],
	},
	"grid_hunt": {
		"title": "❓ How to Play: SparkGrid 4×4",
		"hud_time": "34.0s",
		"hud_val": 34.0,
		"hud_max": 45.0,
		"board_kind": "grid_hunt",
		"callouts": [
			{
				"num": "1",
				"color": Color(0.32, 0.88, 1.0),
				"label": "Simultaneous 45s Sprint",
				"text": "Everyone hunts the same 4×4 board at the exact same time until the clock hits 0.0s!",
			},
			{
				"num": "2",
				"color": Color(1.0, 0.45, 0.72),
				"label": "2× Gold Bonus Tile",
				"text": "Include the glowing gold ★ cell in any valid word to double its points on that sprint!",
			},
			{
				"num": "3",
				"color": Color(1.0, 0.86, 0.30),
				"label": "Connected Path & Shared Lockout",
				"text": "Tap connected letters (or type A–Z with Backspace/Enter) to form 3+ letter words, then Claim! Once a player claims a word, nobody else can claim it.",
			},
		],
	},
	"collocations": {
		"title": "❓ How to Play: Collocations",
		"hud_time": "8.0s",
		"hud_val": 8.0,
		"hud_max": 10.0,
		"board_kind": "collocations",
		"callouts": [
			{
				"num": "1",
				"color": Color(0.28, 0.90, 0.72),
				"label": "Choosing Only — 2 Attempts",
				"text": "Tap the natural partner word or phrasal verb (or press 1-4 / 1-6). On Boss Rounds, face 6 confusable choices for 2× points!",
			},
			{
				"num": "2",
				"color": Color(1.0, 0.86, 0.30),
				"label": "Solo Pause & Second Example",
				"text": "Miss #1 pauses your timer and opens a 3s Second Example + Tip card, crosses out that option, and leaves 1 try. Solo Hint acts as 50/50!",
			},
			{
				"num": "3",
				"color": Color(1.0, 0.45, 0.72),
				"label": "Multiplayer Repeat Spotlight & Review",
				"text": "Each miss triggers a 2s lockout (2 tries/round). If nobody solves it, everyone gets a 6.5s Second Example + Repeat Spotlight later! Personal misses review after the match.",
			},
		],
	},
	"family_medley": {
		"title": "❓ How to Play: Family Medley",
		"hud_time": "Auto",
		"hud_val": 18.0,
		"hud_max": 30.0,
		"board_kind": "family_medley",
		"callouts": [
			{
				"num": "1",
				"color": Color(1.0, 0.72, 0.28),
				"label": "Every Round Switches Games",
				"text": "Rounds rotate automatically across Word Anagram, Word Forge, Math Forge, Pattern Spark, SparkGrid 4×4, and Collocations inside one continuous party match!",
			},
			{
				"num": "2",
				"color": Color(0.32, 0.88, 1.0),
				"label": "Auto-Tuned Timers & Mix Presets",
				"text": "Pick All 6 Games, Word, Collocations & Math, or Math, Pattern & Grid—every round automatically sets its ideal timer!",
			},
			{
				"num": "3",
				"color": Color(0.45, 0.96, 0.70),
				"label": "Shared Scoreboard & 2× Boss Rounds",
				"text": "Streaks, speed points, and 2× Boss Rounds carry straight through the playlist, ending in one combined podium!",
			},
		],
	},
}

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
	var resolved_id := game_id if GUIDE_SPECS.has(game_id) else "anagram"
	_active_game_id = resolved_id
	var spec: Dictionary = GUIDE_SPECS[resolved_id]
	title_label.text = str(spec.get("title", "❓ How to Play"))

	for child: Node in guide_content.get_children():
		guide_content.remove_child(child)
		child.queue_free()

	guide_content.add_child(_build_snapshot_card(spec))
	guide_content.add_child(_build_callout_legend(spec.get("callouts", [])))


func _build_snapshot_card(spec: Dictionary) -> PanelContainer:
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
	board.add_child(_annotate_row("1", _callout_color(callouts, 0), _make_hud_preview(spec)))
	match str(spec.get("board_kind", "anagram")):
		"word_forge":
			_populate_word_forge_snapshot(board, callouts)
		"math_forge":
			_populate_math_forge_snapshot(board, callouts)
		"pattern_spark":
			_populate_pattern_spark_snapshot(board, callouts)
		"grid_hunt":
			_populate_grid_hunt_snapshot(board, callouts)
		"collocations":
			_populate_collocations_snapshot(board, callouts)
		"family_medley":
			_populate_family_medley_snapshot(board, callouts)
		_:
			_populate_anagram_snapshot(board, callouts)
	return frame


func _make_boss_banner(txt: String) -> Label:
	var badge := Label.new()
	badge.text = txt
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(160, 0)
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	badge.add_theme_stylebox_override("normal", GameUITheme.make_boss_badge_style())
	return badge


func _populate_collocations_snapshot(board: VBoxContainer, callouts: Array) -> void:
	var sent_box := VBoxContainer.new()
	sent_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sent_box.add_theme_constant_override("separation", 6)
	sent_box.add_child(_make_boss_banner("★ BOSS ROUND — 6 CHOICES (2× SCORE) ★"))

	var sent_lbl := Label.new()
	sent_lbl.text = "Verb + Noun • B1: Please ______ attention to the rules."
	sent_lbl.custom_minimum_size = Vector2(160, 0)
	sent_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sent_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sent_box.add_child(sent_lbl)

	var opt_flow := HFlowContainer.new()
	opt_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	opt_flow.add_theme_constant_override("h_separation", 8)
	opt_flow.add_theme_constant_override("v_separation", 6)
	for opt_txt: String in ["1. pay", "2. give", "3. put", "4. take"]:
		opt_flow.add_child(_make_tag_button(opt_txt, GameUITheme._make_chunky_box(GameUITheme.COL_BTN, GameUITheme.COL_PANEL_BORDER, 2, 4, 12, 8)))
	sent_box.add_child(opt_flow)
	board.add_child(_annotate_row("2", _callout_color(callouts, 1), sent_box))

	var rev_lbl := Label.new()
	rev_lbl.text = "Miss #1: Pauses & shows Second Example + Tip -> Try again!\nUnsolved in MP: 6.5s shared spotlight + Repeat Spotlight round."
	rev_lbl.custom_minimum_size = Vector2(160, 0)
	rev_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rev_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
	board.add_child(_annotate_row("3", _callout_color(callouts, 2), rev_lbl))


func _populate_anagram_snapshot(board: VBoxContainer, callouts: Array) -> void:
	var boss_box := VBoxContainer.new()
	boss_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_box.add_theme_constant_override("separation", 6)
	boss_box.add_child(_make_boss_banner("★ BONUS ROUND — 2× SCORE ★"))

	var clue_lbl := Label.new()
	clue_lbl.text = "B1 • A bright heavenly body shining at night."
	clue_lbl.custom_minimum_size = Vector2(160, 0)
	clue_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_box.add_child(clue_lbl)
	board.add_child(_annotate_row("2", _callout_color(callouts, 1), boss_box))

	var play_box := VBoxContainer.new()
	play_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_box.add_theme_constant_override("separation", 8)

	var hint_row := HFlowContainer.new()
	hint_row.alignment = FlowContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("h_separation", 8)
	var hint_btn := _make_tag_button("Hint", GameUITheme.make_hint_button_style())
	hint_row.add_child(hint_btn)
	var h_lbl := Label.new()
	h_lbl.text = "Hint: _ _ A _"
	h_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	hint_row.add_child(h_lbl)
	play_box.add_child(hint_row)

	var slot_flow := HFlowContainer.new()
	slot_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	slot_flow.add_theme_constant_override("h_separation", 6)
	for ch: String in ["S", "T", "_", "R"]:
		slot_flow.add_child(_make_demo_tile(ch, 0, true))
	play_box.add_child(slot_flow)

	var bank_frame := DottedFrame.new()
	bank_frame.pad_x = 12
	bank_frame.pad_y = 10
	var bank_flow := HFlowContainer.new()
	bank_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	bank_flow.add_theme_constant_override("h_separation", 6)
	bank_flow.add_theme_constant_override("v_separation", 6)
	var tiles := [
		{"ch": "R", "extra": false},
		{"ch": "X", "extra": true},
		{"ch": "A", "extra": false},
		{"ch": "T", "extra": false},
		{"ch": "Z", "extra": true},
		{"ch": "S", "extra": false},
	]
	for i: int in range(tiles.size()):
		var t: Dictionary = tiles[i]
		var is_extra := bool(t["extra"])
		var col_v := VBoxContainer.new()
		col_v.add_theme_constant_override("separation", 2)
		col_v.add_child(_make_demo_tile(str(t["ch"]), i, false, is_extra))
		if is_extra:
			var tag := Label.new()
			tag.text = "Extra"
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.add_theme_font_size_override("font_size", 12)
			tag.add_theme_color_override("font_color", Color(1.0, 0.56, 0.72))
			col_v.add_child(tag)
		bank_flow.add_child(col_v)
	bank_frame.add_child(bank_flow)
	play_box.add_child(bank_frame)
	board.add_child(_annotate_row("3", _callout_color(callouts, 2), play_box))


func _populate_word_forge_snapshot(board: VBoxContainer, callouts: Array) -> void:
	var clue_card := VBoxContainer.new()
	clue_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_card.add_theme_constant_override("separation", 6)
	clue_card.add_child(_make_boss_banner("⚡ BOSS STEM — 2× SCORE"))

	var sent := RichTextLabel.new()
	sent.bbcode_enabled = true
	sent.fit_content = true
	sent.scroll_active = false
	sent.text = "WORD FORGE • B1 — Sitting on the hard bench felt quite ______ [b][color=#FFD166][COMFORT][/color][/b]."
	sent.custom_minimum_size = Vector2(160, 0)
	sent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_card.add_child(sent)
	board.add_child(_annotate_row("2", _callout_color(callouts, 1), clue_card))

	var input_card := VBoxContainer.new()
	input_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_card.add_theme_constant_override("separation", 6)

	var stem_lbl := Label.new()
	stem_lbl.text = "Type exact word form..."
	stem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stem_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
	input_card.add_child(stem_lbl)

	var mock_input := PanelContainer.new()
	mock_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mock_input.add_theme_stylebox_override("panel", GameUITheme.make_word_forge_input_style(true))
	var mock_txt := Label.new()
	mock_txt.text = "uncomfortable|"
	mock_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mock_txt.add_theme_font_size_override("font_size", 24)
	mock_input.add_child(mock_txt)
	input_card.add_child(mock_input)
	board.add_child(_annotate_row("3", _callout_color(callouts, 2), input_card))

	var hint_box := HFlowContainer.new()
	hint_box.alignment = FlowContainer.ALIGNMENT_CENTER
	hint_box.add_theme_constant_override("h_separation", 8)
	hint_box.add_theme_constant_override("v_separation", 4)
	hint_box.add_child(_make_tag_button("Hint", GameUITheme.make_hint_button_style()))
	var tier_lbl := Label.new()
	tier_lbl.text = "25% Part of speech  •  50% un- / -able  •  75% Pattern"
	tier_lbl.custom_minimum_size = Vector2(160, 0)
	tier_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tier_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	hint_box.add_child(tier_lbl)
	board.add_child(_annotate_row("4", _callout_color(callouts, 3), hint_box))


func _populate_math_forge_snapshot(board: VBoxContainer, callouts: Array) -> void:
	var top_box := VBoxContainer.new()
	top_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_theme_constant_override("separation", 6)
	top_box.add_child(_make_boss_banner("★ TARGET: 312 (Use ≥3 tiles • x²) ★"))
	var strip := ArcadeBoardBase.make_pill_strip("( 25 + 4 + 2 ) × 10 = 310 (Close!)", 44, Color(1.0, 0.84, 0.28))
	top_box.add_child(strip["panel"] as PanelContainer)
	board.add_child(_annotate_row("2", _callout_color(callouts, 1), top_box))

	var tiles_flow := ArcadeBoardBase.make_centered_flow(6, 6)
	for i: int in range(4):
		var num_vals := ["25", "4", "8", "×"]
		var btn := ArcadeBoardBase.make_chunky_tile(num_vals[i], i, Vector2(48, 44), 18)
		btn.disabled = true
		tiles_flow.add_child(btn)
	board.add_child(_annotate_row("3", _callout_color(callouts, 2), tiles_flow))


func _populate_pattern_spark_snapshot(board: VBoxContainer, callouts: Array) -> void:
	var top_box := VBoxContainer.new()
	top_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_theme_constant_override("separation", 6)
	top_box.add_child(_make_boss_banner("★ BOSS: Repeat Sequence IN REVERSE ★"))
	var strip := ArcadeBoardBase.make_pill_strip("●  ▲  ○  ○", 42, Color(0.55, 0.96, 0.68))
	top_box.add_child(strip["panel"] as PanelContainer)
	board.add_child(_annotate_row("2", _callout_color(callouts, 1), top_box))

	var pad_flow := ArcadeBoardBase.make_centered_flow(8, 6)
	for i: int in range(4):
		var pdef: Dictionary = PatternSparkLogic.PAD_DEFS[i]
		var norm_sb := GameUITheme._make_chunky_box(pdef["color"] as Color, pdef["border"] as Color, 2, 4, 12, 8)
		var btn := ArcadeBoardBase.make_chunky_tile("%s\n%s" % [str(pdef["symbol"]), str(pdef["note"])], i, Vector2(62, 54), 16, norm_sb, norm_sb)
		btn.add_theme_color_override("font_color", PatternSparkLogic.PAD_INK)
		btn.add_theme_color_override("font_disabled_color", PatternSparkLogic.PAD_INK)
		btn.disabled = true
		pad_flow.add_child(btn)
	board.add_child(_annotate_row("3", _callout_color(callouts, 2), pad_flow))


func _populate_family_medley_snapshot(board: VBoxContainer, callouts: Array) -> void:
	var mix_strip := ArcadeBoardBase.make_pill_strip("🔤 Anagram → ⚒️ Forge → 🧮 Math → 🎵 Pattern → 🔎 Grid", 46, Color(1.0, 0.72, 0.28))
	board.add_child(_annotate_row("2", _callout_color(callouts, 1), mix_strip["panel"] as PanelContainer))

	var badges := ArcadeBoardBase.make_centered_flow(8, 6)
	var icons := ["🔤 20s", "⚒️ 45s", "🧮 45s", "🎵 15s", "🔎 45s"]
	for i: int in range(icons.size()):
		var btn := ArcadeBoardBase.make_chunky_tile(icons[i], i % 4, Vector2(82, 44), 15)
		btn.disabled = true
		badges.add_child(btn)
	board.add_child(_annotate_row("3", _callout_color(callouts, 2), badges))


func _populate_grid_hunt_snapshot(board: VBoxContainer, callouts: Array) -> void:
	var top_box := VBoxContainer.new()
	top_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_theme_constant_override("separation", 6)
	top_box.add_child(_make_boss_banner("★ Gold Tile (A★) = 2× Word Score! ★"))
	var strip := ArcadeBoardBase.make_pill_strip("STAR (+140 • 2×!)  •  Alice: CAT (+40)", 44, Color(0.42, 0.82, 1.0))
	top_box.add_child(strip["panel"] as PanelContainer)
	board.add_child(_annotate_row("2", _callout_color(callouts, 1), top_box))

	var grid_flow := ArcadeBoardBase.make_centered_flow(6, 6)
	var sample_cells := ["S", "T", "A★", "R"]
	for i: int in range(sample_cells.size()):
		var is_gold := (i == 2)
		var sb := GameUITheme.make_answer_slot_style() if is_gold else null
		var btn := ArcadeBoardBase.make_chunky_tile(sample_cells[i], i, Vector2(48, 44), 18, sb, sb)
		btn.disabled = true
		grid_flow.add_child(btn)
	board.add_child(_annotate_row("3", _callout_color(callouts, 2), grid_flow))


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


func _annotate_row(num: String, accent: Color, content: Control) -> HBoxContainer:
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


func _callout_color(callouts: Array, idx: int) -> Color:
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


func _make_tag_button(label_text: String, style: StyleBoxFlat) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.disabled = true
	btn.custom_minimum_size = Vector2(78, 38)
	btn.add_theme_stylebox_override("disabled", style)
	btn.add_theme_color_override("font_disabled_color", GameUITheme.COL_TEXT)
	return btn


func _make_demo_tile(letter: String, palette_idx: int, is_slot: bool, is_extra: bool = false) -> Button:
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
