class_name CollocationsModule
extends GameModule
## GameModule for Collocations & Phrasal Verbs (Choosing-Only, 2-attempt remediation, Repeat Spotlight).

const MAX_ATTEMPTS := 2
const UNSOLVED_HOLD_SECONDS := 6.5

const SPEC := {
	"id": "collocations",
	"icon": "🔗",
	"logo": "res://assets/logos/collocations.png",
	"title": "Collocations",
	"badge": "Word Partnerships & Phrasal Verbs",
	"description": "Pick the natural partner word or phrasal verb—miss twice and study the second example!",
	"accent": Color(0.28, 0.90, 0.72),
	"next_label": "Next Partnership",
	"default_timer": 10,
	"timer_options": [
		{"label": "5 Seconds", "id": 5},
		{"label": "10 Seconds", "id": 10},
		{"label": "15 Seconds", "id": 15},
	],
	"length_options": [
		{"label": "10 Words", "id": 10},
		{"label": "25 Words", "id": 25},
		{"label": "50 Words", "id": 50},
	],
	"allow_endless": true,
	"difficulty_label": "Partnership Type",
	"default_difficulty": "all",
	"difficulty_options": [
		{"id": "all", "label": "All Types"},
		{"id": "verb_noun", "label": "Verb + Noun"},
		{"id": "adj_noun", "label": "Adjective + Noun"},
		{"id": "adverbs", "label": "Adverbs"},
		{"id": "phrasal_verbs", "label": "Phrasal Verbs"},
		{"id": "fixed_phrases", "label": "Fixed Phrases"},
	],
	"setup_features": {"cefr": true, "topic": false, "length": true, "timer": true, "auto_assist": false, "difficulty": true},
	"multi_claim": false,
}


func get_id() -> String:
	return "collocations"


func get_spec() -> Dictionary:
	return SPEC


func create_board() -> ArcadeBoardBase:
	return CollocationsBoard.new()


func shows_clear_button() -> bool:
	return false


func shows_submit_button() -> bool:
	return false


func get_hint_button_text() -> String:
	return "💡 50/50 Hint"


func get_round_unit_label() -> String:
	return "Partnership"


func preserves_hearts_on_penalty() -> bool:
	return true


func build_queue(count: int, settings: Dictionary, context: Dictionary = {}) -> Array[Dictionary]:
	var is_endless := bool(context.get("is_endless", int(settings.get("session_length", 10)) == 0))
	var mastery_map := context.get("mastery_map", {}) as Dictionary
	var wb: Variant = context.get("word_bank")
	if wb is WordBank:
		return (wb as WordBank).select_words("collocations", count, settings, mastery_map, is_endless, context)
	var bank: Array[Dictionary] = []
	if context.has("collocations_bank") and context["collocations_bank"] is Array:
		bank = WordBank.to_typed_entries(context["collocations_bank"] as Array)
	if bank.is_empty():
		bank = CollocationsLogic.load_from_file()
	var recent: Array[String] = WordBank.to_string_array(context["recent_ids"] as Array) if (context.has("recent_ids") and context["recent_ids"] is Array) else ([] as Array[String])
	return CollocationsLogic.select_entries(
		bank,
		count,
		settings.get("cefr", "All"),
		str(settings.get("difficulty", "all")),
		mastery_map,
		recent,
		is_endless,
		int(context.get("round_offset", 0))
	)


func create_round_state(_entry: Dictionary, players: Dictionary, _is_boss: bool) -> Dictionary:
	var attempts_left := {}
	for pid_v: Variant in players.keys():
		attempts_left[int(pid_v)] = MAX_ATTEMPTS
	return {"attempts_left": attempts_left}


func create_hint_state(_entry: Dictionary, _timer_enabled: bool, _total_time: float, _auto_assist_mode: String, _is_solo: bool) -> Dictionary:
	return {"kind": "fifty_fifty", "manual_cap": 1}


func is_hint_capped(hint_state: Dictionary, manual_count: int, is_solo: bool, round_active: bool) -> bool:
	if not is_solo or not round_active:
		return true
	var cap := int(hint_state.get("manual_cap", 1))
	return cap >= 0 and manual_count >= cap


func validate_pre_submit(_entry: Dictionary, payload: String) -> String:
	if payload.strip_edges().is_empty():
		return "Tap a partner option first!"
	return ""


func validate_submission(entry: Dictionary, payload: String) -> Dictionary:
	var vres := CollocationsLogic.validate_submission(entry, payload.strip_edges())
	var ok := bool(vres.get("ok", false))
	return {"ok": ok, "reason": "Natural partnership!" if ok else "Not the natural partner!"}


func handle_wrong_submission(
	sender: int,
	guess: String,
	_entry: Dictionary,
	round_state: Dictionary,
	players: Dictionary,
	is_solo: bool
) -> Dictionary:
	var attempts_map: Dictionary = round_state.get("attempts_left", {}) as Dictionary
	var prev_left := int(attempts_map.get(sender, MAX_ATTEMPTS))
	if prev_left <= 0:
		return {"ignore": true}
	var rem := maxi(0, prev_left - 1)
	attempts_map[sender] = rem
	round_state["attempts_left"] = attempts_map
	if players.has(sender):
		players[sender]["streak"] = 0

	var all_exhausted := _are_all_players_exhausted(attempts_map, players)
	var eliminated := (rem <= 0)
	var lockout := 0.0 if is_solo else MatchSession.WRONG_LOCKOUT_SECONDS
	var banner_msg := ""
	if not is_solo:
		banner_msg = "Wrong twice — watching others finish this round!" if eliminated else ("Wrong! Locked %.1fs (1 try left)" % lockout)

	return {
		"ignore": false,
		"attempts_left": rem,
		"hearts_param": rem,
		"wrong_choice": guess.strip_edges(),
		"eliminated": eliminated,
		"remediate_solo": is_solo and not eliminated,
		"track_personal_miss": not is_solo,
		"lockout": lockout,
		"end_round_all_missed": all_exhausted,
		"reason": "Wrong choice! 1 try left" if rem > 0 else "No attempts left this round",
		"banner_msg": banner_msg,
	}


func on_peer_left(round_state: Dictionary, players: Dictionary) -> Dictionary:
	var attempts_v: Variant = round_state.get("attempts_left", {})
	if not (attempts_v is Dictionary) or players.is_empty():
		return {}
	if _are_all_players_exhausted(attempts_v as Dictionary, players):
		return {"end_round_all_missed": true}
	return {}


func _are_all_players_exhausted(attempts_map: Dictionary, players: Dictionary) -> bool:
	if players.is_empty():
		return false
	for pid_k: Variant in players.keys():
		var rec: Dictionary = players[pid_k]
		if bool(rec.get("left", false)) or bool(rec.get("reconnecting", false)):
			continue
		if int(attempts_map.get(int(pid_k), MAX_ATTEMPTS)) > 0:
			return false
	return true


func should_schedule_repeat_round(winner_id: int, reason: String, is_solo: bool, _round_entry: Dictionary) -> bool:
	return (not is_solo) and winner_id <= 0 and (reason == "timeout" or reason == "all_missed")


func build_repeat_round(entry: Dictionary) -> Dictionary:
	var rep_entry := CollocationsLogic.prepare_round_entry(entry, false, true)
	if entry.has("round_game_id"):
		rep_entry["round_game_id"] = str(entry["round_game_id"])
	if entry.has("round_timer"):
		rep_entry["round_timer"] = int(entry.get("round_timer", 10))
	rep_entry["round_is_boss"] = false
	return rep_entry


func get_round_feedback_hold_sec(winner_id: int, reason: String, _round_entry: Dictionary) -> float:
	if winner_id <= 0 and (reason == "timeout" or reason == "all_missed"):
		return UNSOLVED_HOLD_SECONDS
	return 3.5


func get_cefr_choices() -> Array[String]:
	var out: Array[String] = ["All"]
	out.append_array(CollocationsLogic.CEFR_ORDER)
	return out


func filter_cefr_levels(selected: Array[String]) -> Array[String]:
	var allowed := get_cefr_choices()
	var kept: Array[String] = []
	for lvl: String in selected:
		if allowed.has(lvl):
			kept.append(lvl)
	if kept.is_empty():
		var fallback: Array[String] = ["All"]
		return fallback
	return kept


func format_settings_summary(settings: Dictionary) -> String:
	var cefr := format_filter_list(settings.get("cefr", "All"))
	var diff_id := str(settings.get("difficulty", str(SPEC["default_difficulty"])))
	var diff_lbl := get_difficulty_label(diff_id)
	var length := int(settings.get("session_length", 10))
	var timer_sec := int(settings.get("timer_seconds", int(SPEC["default_timer"])))
	return "%s • CEFR %s • %s • %d Words • %ds Timer" % [str(SPEC["title"]), cefr, diff_lbl, length, timer_sec]


func format_clue(entry: Dictionary) -> Dictionary:
	return {
		"meta": "COLLOCATIONS • %s • %s" % [str(entry.get("type_label", entry.get("topic", ""))), str(entry.get("cefr", ""))],
		"definition": "",
		"rich_sentence": "",
		"secondary": "",
	}


func format_feedback(entry: Dictionary) -> Dictionary:
	var phrase := str(entry.get("phrase", str(entry.get("word", ""))))
	var ex1 := CollocationsLogic.format_filled_sentence(str(entry.get("sentence", "")), str(entry.get("word", "")), true)
	var ex2 := CollocationsLogic.format_second_example_bbcode(entry)
	var note_txt := str(entry.get("note", "")).strip_edges()
	var lines: Array[String] = [ex1, "[b]2nd Example:[/b] %s" % ex2]
	if not note_txt.is_empty():
		lines.append("[color=#B8E994]Tip: %s[/color]" % note_txt)
	var alts_v: Variant = entry.get("alt_answers", [])
	if alts_v is Array and not (alts_v as Array).is_empty():
		var alt_p: PackedStringArray = []
		for av: Variant in (alts_v as Array):
			alt_p.append(str(av))
		lines.append("[color=#A5F3FC]Also natural: %s[/color]" % ", ".join(alt_p))
	if bool(entry.get("repeat_scheduled", false)):
		lines.append("[color=#FDE047]🔁 Nobody solved — queued for Repeat Spotlight![/color]")
	return {
		"title": phrase,
		"body_bbcode": "\n".join(lines),
		"show_audio": false,
	}


func get_guide_spec() -> Dictionary:
	return {
		"title": "❓ How to Play: Collocations",
		"hud_time": "8.0s",
		"hud_val": 8.0,
		"hud_max": 10.0,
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
	}


func populate_guide_snapshot(board: VBoxContainer, callouts: Array, kit: Control) -> void:
	var sent_box := VBoxContainer.new()
	sent_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sent_box.add_theme_constant_override("separation", 6)
	sent_box.add_child(kit.call("make_boss_banner", "★ BOSS ROUND — 6 CHOICES (2× SCORE) ★"))

	var sent_lbl := Label.new()
	sent_lbl.text = "Verb + Noun • B1: Please ______ attention to the rules."
	sent_lbl.custom_minimum_size = Vector2(160, 0)
	sent_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sent_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sent_box.add_child(sent_lbl)

	var opt_flow := ArcadeBoardBase.make_centered_flow(8, 6)
	for opt_txt: String in ["1. pay", "2. give", "3. put", "4. take"]:
		var chip := ArcadeBoardBase.make_chunky_tile(opt_txt, 0, Vector2(96, 40), 15)
		chip.disabled = true
		opt_flow.add_child(chip)
	sent_box.add_child(opt_flow)
	board.add_child(kit.call("annotate_row", "2", kit.call("callout_color", callouts, 1), sent_box))

	var rev_lbl := Label.new()
	rev_lbl.text = "Miss #1: Pauses & shows Second Example + Tip -> Try again!\nUnsolved in MP: 6.5s shared spotlight + Repeat Spotlight round."
	rev_lbl.custom_minimum_size = Vector2(160, 0)
	rev_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rev_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
	board.add_child(kit.call("annotate_row", "3", kit.call("callout_color", callouts, 2), rev_lbl))
