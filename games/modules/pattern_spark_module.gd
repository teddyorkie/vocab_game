class_name PatternSparkModule
extends GameModule
## GameModule for Pattern Spark (synced musical & shape sequence memory duel).

const SPEC := {
	"id": "pattern_spark",
	"icon": "🎵",
	"logo": "res://assets/logos/pattern_spark.png",
	"title": "Pattern Spark",
	"badge": "Memory & Music Duel",
	"description": "Watch glowing musical pads, then race to repeat the pattern—in REVERSE on Boss rounds!",
	"accent": Color(0.84, 0.56, 1.0),
	"next_label": "Next Pattern",
	"default_timer": 15,
	"timer_options": [
		{"label": "10 Seconds", "id": 10},
		{"label": "15 Seconds", "id": 15},
		{"label": "20 Seconds", "id": 20},
	],
	"length_options": [
		{"label": "5 Rounds (Test)", "id": 5},
		{"label": "10 Rounds", "id": 10},
		{"label": "15 Rounds", "id": 15},
	],
	"allow_endless": true,
	"default_difficulty": "quick",
	"difficulty_options": [
		{"id": "quick", "label": "Quick (4–6 Steps)"},
		{"id": "challenge", "label": "Challenge (5–8 Steps)"},
	],
	"setup_features": {"cefr": false, "topic": false, "length": true, "timer": true, "auto_assist": false, "difficulty": true},
	"multi_claim": false,
}


func get_id() -> String:
	return "pattern_spark"


func get_spec() -> Dictionary:
	return SPEC


func create_board() -> ArcadeBoardBase:
	return PatternSparkBoard.new()


func clears_input_on_penalty() -> bool:
	return true


func _generate_queue_for_difficulty(count: int, diff: String, is_endless: bool) -> Array[Dictionary]:
	return PatternSparkLogic.generate_queue(count, diff, is_endless)


func generate_medley_round(global_idx: int, is_boss: bool, rng: RandomNumberGenerator) -> Dictionary:
	return PatternSparkLogic.generate_round(global_idx, "quick", is_boss, rng)


func get_mp_watch_pause(entry: Dictionary) -> float:
	var seq_arr: Variant = entry.get("sequence", [])
	var seq_len := (seq_arr as Array).size() if seq_arr is Array else 4
	return 0.35 + float(entry.get("watch_step_sec", 0.44)) * float(seq_len)


func validate_submission(entry: Dictionary, payload: String) -> Dictionary:
	return PatternSparkLogic.validate_submission(entry, payload.strip_edges())


func format_feedback(entry: Dictionary) -> Dictionary:
	var seq_arr: Variant = entry.get("sequence", [])
	var seq_size := (seq_arr as Array).size() if seq_arr is Array else 0
	var seq_bb := str(entry.get("sequence_bbcode", ""))
	if seq_bb.is_empty():
		seq_bb = PatternSparkLogic.format_sequence_bbcode(PatternSparkLogic.expected_sequence(entry))
	return {
		"title": "Sequence (%d steps)" % seq_size,
		"body_bbcode": "Pattern: %s" % seq_bb,
		"show_audio": false,
	}


func format_summary_desc(entry: Dictionary) -> String:
	return "Sequence: %s" % str(entry.get("word", ""))


func get_guide_spec() -> Dictionary:
	return {
		"title": "❓ How to Play: Pattern Spark",
		"hud_time": "11.5s",
		"hud_val": 11.5,
		"hud_max": 15.0,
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
	}


func populate_guide_snapshot(board: VBoxContainer, callouts: Array, kit: Control) -> void:
	var top_box := VBoxContainer.new()
	top_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_theme_constant_override("separation", 6)
	top_box.add_child(kit.call("make_boss_banner", "★ BOSS: Repeat Sequence IN REVERSE ★"))
	var strip := ArcadeBoardBase.make_pill_strip("●  ▲  ○  ○", 42, Color(0.55, 0.96, 0.68))
	top_box.add_child(strip["panel"] as PanelContainer)
	board.add_child(kit.call("annotate_row", "2", kit.call("callout_color", callouts, 1), top_box))

	var pad_flow := ArcadeBoardBase.make_centered_flow(8, 6)
	for i: int in range(4):
		var pdef: Dictionary = PatternSparkLogic.PAD_DEFS[i]
		var norm_sb := GameUITheme._make_chunky_box(pdef["color"] as Color, pdef["border"] as Color, 2, 4, 12, 8)
		var btn := ArcadeBoardBase.make_chunky_tile("%s\n%s" % [str(pdef["symbol"]), str(pdef["note"])], i, Vector2(62, 54), 16, norm_sb, norm_sb)
		btn.add_theme_color_override("font_color", PatternSparkLogic.PAD_INK)
		btn.add_theme_color_override("font_disabled_color", PatternSparkLogic.PAD_INK)
		btn.disabled = true
		pad_flow.add_child(btn)
	board.add_child(kit.call("annotate_row", "3", kit.call("callout_color", callouts, 2), pad_flow))
