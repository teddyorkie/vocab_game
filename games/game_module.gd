class_name GameModule
extends RefCounted
## Polymorphic module contract owning spec, queue building, round rules,
## claims, timeouts, formatting, and guide presentation for a game mode.


func get_id() -> String:
	return ""


func get_spec() -> Dictionary:
	return {}


func create_board() -> ArcadeBoardBase:
	return null


func is_word_game() -> bool:
	return false


func is_medley() -> bool:
	return false


func preserves_summary_order() -> bool:
	return false


func uses_multi_claim() -> bool:
	return false


func shows_clear_button() -> bool:
	return true


func shows_submit_button() -> bool:
	return true


func shows_hint_button() -> bool:
	return true


func shows_global_clue_panel() -> bool:
	return true


func shows_global_action_bar() -> bool:
	return true


func get_hint_button_text() -> String:
	return "💡 Hint"


func get_submit_button_text() -> String:
	return "✔ Check"


func get_round_unit_label() -> String:
	return "Round"


func get_stat_verb() -> String:
	return "Solved"


func clears_input_on_penalty() -> bool:
	return false


func build_queue(count: int, settings: Dictionary, _context: Dictionary = {}) -> Array[Dictionary]:
	var spec := get_spec()
	var diff := str(settings.get("difficulty", str(spec.get("default_difficulty", ""))))
	var is_endless := (int(settings.get("session_length", 5)) == 0)
	return _generate_queue_for_difficulty(count, diff, is_endless)


func generate_medley_round(_global_idx: int, _is_boss: bool, _rng: RandomNumberGenerator) -> Dictionary:
	return {}


func _generate_queue_for_difficulty(_count: int, _diff: String, _is_endless: bool) -> Array[Dictionary]:
	return []


func _build_word_queue(bank_key: String, count: int, settings: Dictionary, context: Dictionary) -> Array[Dictionary]:
	var wb: Variant = context.get("word_bank")
	if wb is WordBank:
		return (wb as WordBank).select_words(get_id(), count, settings, context.get("mastery_map", {}) as Dictionary, bool(context.get("is_endless", false)))
	var bank: Array = context.get(bank_key, []) as Array
	if bank.is_empty():
		return []
	var typed_bank := WordBank.to_typed_entries(bank)
	var is_endless := bool(context.get("is_endless", int(settings.get("session_length", 5)) == 0))
	var raw_recent: Variant = context.get("recent_ids", [])
	var recent := WordBank.to_string_array(raw_recent as Array) if raw_recent is Array else ([] as Array[String])
	return WordBank.select_session_words(
		typed_bank,
		settings.get("cefr", "All"),
		settings.get("topic", "All"),
		count,
		context.get("mastery_map", {}) as Dictionary,
		recent,
		is_endless
	)


func prepare_round_extras(_entry: Dictionary, _is_boss: bool) -> Array:
	return []


func get_mp_watch_pause(_entry: Dictionary) -> float:
	return 0.0


func create_round_state(_entry: Dictionary, _players: Dictionary, _is_boss: bool) -> Dictionary:
	return {}


func handle_peer_action(_sender: int, _action: Dictionary, _entry: Dictionary, _round_state: Dictionary, _players: Dictionary, _is_boss: bool) -> Dictionary:
	return {}


func create_hint_state(_entry: Dictionary, _timer_enabled: bool, _total_time: float, _auto_assist_mode: String, _is_solo: bool) -> Dictionary:
	return {"manual_cap": 1}


func tick_hint_state(_hint_state: Dictionary, _entry: Dictionary, _elapsed: float, _delta: float) -> Array[Dictionary]:
	return []


func request_manual_hint(hint_state: Dictionary, _entry: Dictionary, manual_count: int) -> Dictionary:
	var cap := int(hint_state.get("manual_cap", 1))
	if cap >= 0 and manual_count >= cap:
		return {"ok": false}
	return {"ok": true, "emit": false}


func is_hint_capped(hint_state: Dictionary, manual_count: int, is_solo: bool, round_active: bool) -> bool:
	if not is_solo or not round_active:
		return true
	var cap := int(hint_state.get("manual_cap", 1))
	return cap >= 0 and manual_count >= cap


func get_revealed_mask(_hint_state: Dictionary) -> Array[bool]:
	return []


func get_hint_tier(_hint_state: Dictionary) -> int:
	return 0


func validate_pre_submit(_entry: Dictionary, payload: String) -> String:
	if payload.strip_edges().is_empty():
		return "Enter your move first!"
	return ""


func validate_submission(_entry: Dictionary, _payload: String) -> Dictionary:
	return {"ok": false, "reason": "Unsupported mode."}


func should_track_fallback_attempt(_entry: Dictionary, _payload: String, _is_boss: bool) -> bool:
	return false


func preserves_hearts_on_penalty() -> bool:
	return false


func handle_wrong_submission(
	_sender: int,
	_guess: String,
	_entry: Dictionary,
	_round_state: Dictionary,
	_players: Dictionary,
	_is_solo: bool
) -> Dictionary:
	return {}


func get_round_feedback_hold_sec(_winner_id: int, _reason: String, _round_entry: Dictionary) -> float:
	return 3.5


func should_schedule_repeat_round(_winner_id: int, _reason: String, _is_solo: bool, _round_entry: Dictionary) -> bool:
	return false


func build_repeat_round(_entry: Dictionary) -> Dictionary:
	return {}


func on_peer_left(_round_state: Dictionary, _players: Dictionary) -> Dictionary:
	return {}


func resolve_timeout(_entry: Dictionary, _players: Dictionary, _peer_best_attempts: Dictionary, _round_state: Dictionary, _is_boss: bool) -> Dictionary:
	return {}


func finalize_round_entry(entry: Dictionary, _players: Dictionary, _round_state: Dictionary) -> Dictionary:
	return entry.duplicate(true)


func get_recommended_timer_for_length(_length: int) -> int:
	return 0


func extract_post_match_remediation(_word_entry: Dictionary, _my_id: int) -> Array[Dictionary]:
	return []


func prepare_post_match_remediation(items: Array[Dictionary]) -> Array[Dictionary]:
	return items


func get_post_match_remediation_cooldown() -> float:
	return -1.0


func get_auto_assist_mode(_selected_id: int) -> String:
	return "timed"


func get_cefr_choices() -> Array[String]:
	return ["All", "A1", "A2", "B1", "B2", "C1", "C2"]


func filter_cefr_levels(selected: Array[String]) -> Array[String]:
	return selected.duplicate()


func get_difficulty_label(diff_id: String) -> String:
	var opts: Variant = get_spec().get("difficulty_options", [])
	if opts is Array:
		for item: Variant in (opts as Array):
			if item is Dictionary and str((item as Dictionary).get("id", "")) == diff_id:
				return str((item as Dictionary).get("label", diff_id))
	return diff_id


func format_settings_summary(settings: Dictionary) -> String:
	var spec := get_spec()
	var title := str(spec.get("title", "Game"))
	var length := int(settings.get("session_length", 5))
	var timer_sec := int(settings.get("timer_seconds", int(spec.get("default_timer", 20))))
	var diff_id := str(settings.get("difficulty", str(spec.get("default_difficulty", ""))))
	var diff_lbl := get_difficulty_label(diff_id)
	return "%s • %s • %d Rounds • %ds Timer" % [title, diff_lbl, length, timer_sec]


func _format_word_settings_summary(settings: Dictionary) -> String:
	var spec := get_spec()
	var cefr := format_filter_list(settings.get("cefr", "All"))
	var topic := format_filter_list(settings.get("topic", "All"))
	var length := int(settings.get("session_length", 5))
	var timer_sec := int(settings.get("timer_seconds", int(spec.get("default_timer", 20))))
	return "%s • CEFR %s • %s • %d Words • %ds Timer" % [str(spec.get("title", "")), cefr, topic, length, timer_sec]


func format_clue(entry: Dictionary) -> Dictionary:
	var spec := get_spec()
	return {
		"meta": "%s • %s" % [str(spec.get("title", "")).to_upper(), str(entry.get("topic", ""))],
		"definition": str(entry.get("definition", "")),
		"rich_sentence": "",
		"secondary": "",
	}


func format_feedback(entry: Dictionary) -> Dictionary:
	return {
		"title": str(entry.get("word", "")).to_upper(),
		"body_bbcode": str(entry.get("definition", "")),
		"show_audio": false,
	}


func format_summary_desc(entry: Dictionary) -> String:
	return str(entry.get("definition", "")).strip_edges()


func format_summary_card(item: Dictionary, _card_idx: int, is_medley_mode: bool, _final_players: Dictionary) -> Dictionary:
	var spec := get_spec()
	var word_up := str(item.get("word", "")).to_upper()
	var cefr := str(item.get("cefr", ""))
	var pts := int(item.get("points", 0))
	var solved := bool(item.get("solved", false))
	var solver := str(item.get("winner_name", ""))
	var def_text := str(item.get("definition", ""))
	var prefix_icon := "%s " % str(spec.get("icon", "")) if is_medley_mode else ""
	var tag_info := cefr if not cefr.is_empty() else str(spec.get("title", ""))
	var header_txt := ""
	if not solved:
		header_txt = "✘ %s%s (%s • 0 pts)" % [prefix_icon, word_up, tag_info]
	else:
		var by_str := " • %s" % solver if not solver.is_empty() else ""
		header_txt = "✔ %s%s (%s • +%d pts%s)" % [prefix_icon, word_up, tag_info, pts, by_str]
	return {
		"header": header_txt,
		"body": def_text,
		"header_color": Color(0.55, 0.96, 0.68) if solved else Color(1.0, 0.44, 0.44),
		"body_color": GameUITheme.COL_TEXT_MUTED if solved else Color(1.0, 0.72, 0.72),
	}


func format_solo_accuracy(solved_count: int, played_count: int, _solo_grid_total: int) -> String:
	if is_word_game():
		return "Words Solved: %d / %d" % [solved_count, played_count]
	return "Rounds Won: %d / %d" % [solved_count, played_count]


func format_mp_accuracy(solved_count: int, _played_count: int, _my_solved_words: int, _solo_grid_total: int) -> String:
	return "Rounds You Won: %d" % solved_count


func get_guide_spec() -> Dictionary:
	return {}


func populate_guide_snapshot(_board: VBoxContainer, _callouts: Array, _kit: Control) -> void:
	pass


static func format_filter_list(raw: Variant) -> String:
	if raw is Array:
		var parts: PackedStringArray = []
		for item: Variant in (raw as Array):
			parts.append(str(item))
		return ", ".join(parts) if not parts.is_empty() else "All"
	var txt := str(raw)
	return txt if not txt.is_empty() else "All"
