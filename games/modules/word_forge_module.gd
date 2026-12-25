class_name WordForgeModule
extends GameModule
## GameModule for Word Forge: contextual B1-C2 grammatical word transformation.

const CEFR_ITEMS: Array[String] = ["All", "B1", "B2", "C1", "C2"]

const SPEC := {
	"id": "word_formation",
	"icon": "⚒️",
	"logo": "res://assets/logos/word_formation.png",
	"title": "Word Forge",
	"badge": "B1–C2 • Type Word Forms",
	"description": "Transform a root stem into the exact grammatical word that completes each sentence.",
	"accent": Color(0.45, 0.96, 0.70),
	"next_label": "Next Word",
	"default_timer": 45,
	"timer_options": [
		{"label": "30 Seconds", "id": 30},
		{"label": "45 Seconds", "id": 45},
		{"label": "60 Seconds", "id": 60},
	],
	"length_options": [
		{"label": "5 Words (Test)", "id": 5},
		{"label": "10 Words", "id": 10},
		{"label": "25 Words", "id": 25},
		{"label": "40 Words", "id": 40},
	],
	"allow_endless": true,
	"default_difficulty": "",
	"difficulty_options": [],
	"setup_features": {"cefr": true, "topic": true, "length": true, "timer": true, "auto_assist": false, "difficulty": false},
	"multi_claim": false,
}


func get_id() -> String:
	return "word_formation"


func get_spec() -> Dictionary:
	return SPEC


func create_board() -> ArcadeBoardBase:
	return WordForgeBoard.new()


func is_word_game() -> bool:
	return true


func shows_clear_button() -> bool:
	return false


func get_round_unit_label() -> String:
	return "Word"


func build_queue(count: int, settings: Dictionary, context: Dictionary = {}) -> Array[Dictionary]:
	return _build_word_queue("word_formation_bank", count, settings, context)


func create_hint_state(_entry: Dictionary, timer_enabled: bool, total_time: float, auto_assist_mode: String, is_solo: bool) -> Dictionary:
	var active := timer_enabled and (is_solo or auto_assist_mode != "off")
	return {
		"kind": "progressive_tiers",
		"next_tier": 1 if active else 4,
		"total_time": total_time,
	}


func tick_hint_state(hint_state: Dictionary, _entry: Dictionary, elapsed: float, _delta: float) -> Array[Dictionary]:
	var total := float(hint_state.get("total_time", 0.0))
	if total <= 0.0:
		return []
	var next_tier := int(hint_state.get("next_tier", 4))
	var thresholds := {1: [0.25, "pos"], 2: [0.50, "affix"], 3: [0.75, "pattern"]}
	var events: Array[Dictionary] = []
	if thresholds.has(next_tier):
		var rule: Array = thresholds[next_tier]
		if elapsed >= total * float(rule[0]):
			hint_state["next_tier"] = next_tier + 1
			events.append({"tier": next_tier, "tag": str(rule[1])})
	return events


func request_manual_hint(hint_state: Dictionary, _entry: Dictionary, manual_count: int) -> Dictionary:
	if int(hint_state.get("next_tier", 4)) > 1 or manual_count >= 1:
		return {"ok": false}
	hint_state["next_tier"] = maxi(int(hint_state.get("next_tier", 1)), 2)
	return {"ok": true, "emit": true, "tier": 1, "tag": "pos"}


func get_hint_tier(hint_state: Dictionary) -> int:
	if not hint_state.has("next_tier"):
		return 0
	return clampi(int(hint_state.get("next_tier", 1)) - 1, 0, 3)


func is_hint_capped(hint_state: Dictionary, _manual_count: int, is_solo: bool, round_active: bool) -> bool:
	if not is_solo or not round_active:
		return true
	return int(hint_state.get("next_tier", 4)) > 1


func validate_pre_submit(_entry: Dictionary, payload: String) -> String:
	if payload.strip_edges().is_empty():
		return "Type your formed word first!"
	return ""


func validate_submission(entry: Dictionary, payload: String) -> Dictionary:
	var clean := payload.strip_edges().to_lower()
	if clean.is_empty():
		return {"ok": false, "reason": "Not quite!"}
	if clean == str(entry.get("word", "")).strip_edges().to_lower():
		return {"ok": true, "reason": "Exact match!"}
	var acc: Variant = entry.get("accepted", [])
	if acc is Array:
		for item: Variant in (acc as Array):
			if clean == str(item).strip_edges().to_lower():
				return {"ok": true, "reason": "Exact match!"}
	return {"ok": false, "reason": "Not quite!"}


func get_cefr_choices() -> Array[String]:
	return CEFR_ITEMS.duplicate()


func filter_cefr_levels(selected: Array[String]) -> Array[String]:
	var kept: Array[String] = []
	for lvl: String in selected:
		if CEFR_ITEMS.has(lvl):
			kept.append(lvl)
	if kept.is_empty():
		var fallback: Array[String] = ["All"]
		return fallback
	return kept


func format_settings_summary(settings: Dictionary) -> String:
	return _format_word_settings_summary(settings)


func format_clue(entry: Dictionary) -> Dictionary:
	var raw_sent := str(entry.get("sentence", ""))
	var stem_up := str(entry.get("stem", "")).to_upper()
	var stem_tag := "[b][color=#FFD166][%s][/color][/b]" % stem_up
	var rich_sent := raw_sent.replace("______", "______ %s" % stem_tag) if raw_sent.contains("______") else "%s  %s" % [raw_sent, stem_tag]
	return {
		"meta": "WORD FORGE • %s • %s" % [str(entry.get("cefr", "")), str(entry.get("topic", ""))],
		"definition": "",
		"rich_sentence": rich_sent,
		"secondary": "",
	}


func format_feedback(entry: Dictionary) -> Dictionary:
	var word_up := str(entry.get("word", "")).to_upper()
	var ipa := str(entry.get("ipa", ""))
	var sentence_raw := str(entry.get("sentence", ""))
	var grammar_note := str(entry.get("grammar_note", ""))
	var filled := sentence_raw.replace("______", "[b][color=#FFD166]%s[/color][/b]" % str(entry.get("word", "")))
	var body := "%s\n[color=#B8E994]%s[/color]" % [filled, grammar_note] if not grammar_note.is_empty() else filled
	return {
		"title": "%s  %s" % [word_up, ipa],
		"body_bbcode": body,
		"show_audio": true,
	}


func format_summary_desc(entry: Dictionary) -> String:
	var stem := str(entry.get("stem", "")).to_upper()
	var note := str(entry.get("grammar_note", "")).strip_edges()
	var sent := str(entry.get("sentence", "")).strip_edges()
	if not note.is_empty():
		return "[%s] %s" % [stem, note] if not stem.is_empty() else note
	return "[%s] %s" % [stem, sent] if not stem.is_empty() else sent


func get_guide_spec() -> Dictionary:
	return {
		"title": "❓ How to Play: Word Forge",
		"hud_time": "32.0s",
		"hud_val": 32.0,
		"hud_max": 45.0,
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
	}


func populate_guide_snapshot(board: VBoxContainer, callouts: Array, kit: Control) -> void:
	var clue_card := VBoxContainer.new()
	clue_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_card.add_theme_constant_override("separation", 6)
	clue_card.add_child(kit.call("make_boss_banner", "⚡ BOSS STEM — 2× SCORE"))

	var sent := RichTextLabel.new()
	sent.bbcode_enabled = true
	sent.fit_content = true
	sent.scroll_active = false
	sent.text = "WORD FORGE • B1 — Sitting on the hard bench felt quite ______ [b][color=#FFD166][COMFORT][/color][/b]."
	sent.custom_minimum_size = Vector2(160, 0)
	sent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_card.add_child(sent)
	board.add_child(kit.call("annotate_row", "2", kit.call("callout_color", callouts, 1), clue_card))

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
	board.add_child(kit.call("annotate_row", "3", kit.call("callout_color", callouts, 2), input_card))

	var hint_box := HFlowContainer.new()
	hint_box.alignment = FlowContainer.ALIGNMENT_CENTER
	hint_box.add_theme_constant_override("h_separation", 8)
	hint_box.add_theme_constant_override("v_separation", 4)
	hint_box.add_child(kit.call("make_tag_button", "Hint", GameUITheme.make_hint_button_style()))
	var tier_lbl := Label.new()
	tier_lbl.text = "25% Part of speech  •  50% un- / -able  •  75% Pattern"
	tier_lbl.custom_minimum_size = Vector2(160, 0)
	tier_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tier_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	hint_box.add_child(tier_lbl)
	board.add_child(kit.call("annotate_row", "4", kit.call("callout_color", callouts, 3), hint_box))
