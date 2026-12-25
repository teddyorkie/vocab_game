class_name AnagramModule
extends GameModule
## GameModule for Word Anagram (A1-C2 scrambled letter tiles & synonym clues).

const CEFR_ITEMS: Array[String] = ["All", "A1", "A2", "B1", "B2", "C1", "C2"]

const SPEC := {
	"id": "anagram",
	"icon": "🔤",
	"logo": "res://assets/logos/anagram.png",
	"title": "Word Anagram",
	"badge": "A1–C2 • Tile Scramble",
	"description": "Unscramble colorful letter tiles against the clock. Spot 2 extra decoy letters on Boss Rounds!",
	"accent": Color(0.32, 0.88, 1.0),
	"next_label": "Next Word",
	"default_timer": 20,
	"timer_options": [
		{"label": "10 Seconds", "id": 10},
		{"label": "20 Seconds", "id": 20},
		{"label": "30 Seconds", "id": 30},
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
	"setup_features": {"cefr": true, "topic": true, "length": true, "timer": true, "auto_assist": true, "difficulty": false},
	"multi_claim": false,
}


func get_id() -> String:
	return "anagram"


func get_spec() -> Dictionary:
	return SPEC


func create_board() -> ArcadeBoardBase:
	return AnagramBoard.new()


func is_word_game() -> bool:
	return true


func get_round_unit_label() -> String:
	return "Word"


func build_queue(count: int, settings: Dictionary, context: Dictionary = {}) -> Array[Dictionary]:
	return _build_word_queue("anagram_bank", count, settings, context)


func prepare_round_extras(entry: Dictionary, is_boss: bool) -> Array:
	var target_word := str(entry.get("word", "")).to_upper()
	var distractors_raw: Variant = entry.get("distractors", [])
	return AnagramBoard.build_scrambled_letters(target_word, distractors_raw, is_boss)


func create_hint_state(entry: Dictionary, timer_enabled: bool, total_time: float, auto_assist_mode: String, _is_solo: bool) -> Dictionary:
	var target_len := str(entry.get("word", "")).length()
	var revealed: Array[bool] = []
	for _i: int in range(target_len):
		revealed.append(false)
	var rem := 0
	var interval := 0.0
	if timer_enabled and auto_assist_mode != "off" and target_len > 1:
		rem = mini(target_len - 1, maxi(1, roundi(total_time / 5.0)))
		interval = total_time / float(rem + 1)
	return {
		"kind": "letter_reveals",
		"mode": auto_assist_mode,
		"revealed": revealed,
		"semi_cursor": -1,
		"auto_remaining": rem,
		"auto_interval": interval,
		"auto_elapsed": 0.0,
	}


func tick_hint_state(hint_state: Dictionary, entry: Dictionary, _elapsed: float, delta: float) -> Array[Dictionary]:
	var rem := int(hint_state.get("auto_remaining", 0))
	var interval := float(hint_state.get("auto_interval", 0.0))
	if rem <= 0 or interval <= 0.0:
		return []
	var rev_mask := get_revealed_mask(hint_state)
	var acc := float(hint_state.get("auto_elapsed", 0.0)) + delta
	var events: Array[Dictionary] = []
	while acc >= interval and int(hint_state.get("auto_remaining", 0)) > 0:
		acc -= interval
		var pick_info := AnagramBoard.pick_next_reveal_index(
			str(hint_state.get("mode", "random")),
			rev_mask,
			int(hint_state.get("semi_cursor", -1))
		)
		var slot_idx := int(pick_info.get("index", -1))
		if slot_idx == -1:
			break
		rev_mask[slot_idx] = true
		hint_state["revealed"] = rev_mask
		hint_state["semi_cursor"] = int(pick_info.get("next_cursor", -1))
		hint_state["auto_remaining"] = int(hint_state.get("auto_remaining", 0)) - 1
		var target_word := str(entry.get("word", "")).to_upper()
		events.append({"slot_index": slot_idx, "letter": target_word.substr(slot_idx, 1), "count_auto_hint": true})
	hint_state["auto_elapsed"] = acc
	return events


func request_manual_hint(hint_state: Dictionary, entry: Dictionary, manual_count: int) -> Dictionary:
	var rev_mask := get_revealed_mask(hint_state)
	if is_hint_capped(hint_state, manual_count, true, true):
		return {"ok": false}
	var pick_info := AnagramBoard.pick_next_reveal_index("random", rev_mask, -1)
	var pick := int(pick_info.get("index", -1))
	if pick == -1:
		return {"ok": false}
	rev_mask[pick] = true
	hint_state["revealed"] = rev_mask
	var target_word := str(entry.get("word", "")).to_upper()
	return {"ok": true, "emit": true, "slot_index": pick, "letter": target_word.substr(pick, 1)}


func get_revealed_mask(hint_state: Dictionary) -> Array[bool]:
	var raw: Variant = hint_state.get("revealed", [])
	var out: Array[bool] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			out.append(bool(item))
	return out


func is_hint_capped(hint_state: Dictionary, _manual_count: int, is_solo: bool, round_active: bool) -> bool:
	if not is_solo or not round_active:
		return true
	var revealed: Variant = hint_state.get("revealed", [])
	if not (revealed is Array) or (revealed as Array).is_empty():
		return true
	var c := 0
	for flag: Variant in (revealed as Array):
		if bool(flag):
			c += 1
	return (c * 2) >= (revealed as Array).size()


func validate_pre_submit(entry: Dictionary, payload: String) -> String:
	var target_len := str(entry.get("word", "")).length()
	if payload.strip_edges().length() < target_len:
		return "Fill all letter slots first!"
	return ""


func validate_submission(entry: Dictionary, payload: String) -> Dictionary:
	var target := str(entry.get("word", "")).to_upper()
	var ok_ana := (payload.strip_edges().to_upper() == target)
	return {"ok": ok_ana, "reason": "Exact match!" if ok_ana else "Not quite!"}


func get_auto_assist_mode(selected_id: int) -> String:
	if selected_id == 1:
		return "random"
	if selected_id == 2:
		return "semi_order"
	return "off"


func format_settings_summary(settings: Dictionary) -> String:
	return _format_word_settings_summary(settings)


func format_clue(entry: Dictionary) -> Dictionary:
	var syn_text := str(entry.get("synonym_hint", "")).strip_edges()
	return {
		"meta": "%s • %s" % [str(entry.get("cefr", "")), str(entry.get("topic", ""))],
		"definition": str(entry.get("definition", "")),
		"rich_sentence": "",
		"secondary": ("Synonym clue: %s" % syn_text) if not syn_text.is_empty() else "",
	}


func format_feedback(entry: Dictionary) -> Dictionary:
	var word_up := str(entry.get("word", "")).to_upper()
	var ipa := str(entry.get("ipa", ""))
	var example := str(entry.get("example", ""))
	var lower_ex := example.to_lower()
	var lower_w := word_up.to_lower()
	var pos := lower_ex.find(lower_w)
	var body := ("Example: %s" % example) if not example.is_empty() else "Example: (none)"
	if pos != -1:
		var matched := example.substr(pos, lower_w.length())
		body = "Example: %s[b][color=#FFD166]%s[/color][/b]%s" % [
			example.substr(0, pos),
			matched,
			example.substr(pos + lower_w.length()),
		]
	return {
		"title": "%s  %s" % [word_up, ipa],
		"body_bbcode": body,
		"show_audio": true,
	}


func get_guide_spec() -> Dictionary:
	return {
		"title": "❓ How to Play: Word Anagram",
		"hud_time": "13.5s",
		"hud_val": 13.5,
		"hud_max": 20.0,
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
	}


func populate_guide_snapshot(board: VBoxContainer, callouts: Array, kit: Control) -> void:
	var boss_box := VBoxContainer.new()
	boss_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_box.add_theme_constant_override("separation", 6)
	boss_box.add_child(kit.call("make_boss_banner", "★ BONUS ROUND — 2× SCORE ★"))

	var clue_lbl := Label.new()
	clue_lbl.text = "B1 • A bright heavenly body shining at night."
	clue_lbl.custom_minimum_size = Vector2(160, 0)
	clue_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_box.add_child(clue_lbl)
	board.add_child(kit.call("annotate_row", "2", kit.call("callout_color", callouts, 1), boss_box))

	var play_box := VBoxContainer.new()
	play_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_box.add_theme_constant_override("separation", 8)

	var hint_row := HFlowContainer.new()
	hint_row.alignment = FlowContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("h_separation", 8)
	hint_row.add_child(kit.call("make_tag_button", "Hint", GameUITheme.make_hint_button_style()))
	var h_lbl := Label.new()
	h_lbl.text = "Hint: _ _ A _"
	h_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	hint_row.add_child(h_lbl)
	play_box.add_child(hint_row)

	var slot_flow := HFlowContainer.new()
	slot_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	slot_flow.add_theme_constant_override("h_separation", 6)
	for ch: String in ["S", "T", "_", "R"]:
		slot_flow.add_child(kit.call("make_demo_tile", ch, 0, true))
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
		col_v.add_child(kit.call("make_demo_tile", str(t["ch"]), i, false, is_extra))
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
	board.add_child(kit.call("annotate_row", "3", kit.call("callout_color", callouts, 2), play_box))
