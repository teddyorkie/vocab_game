class_name MathForgeModule
extends GameModule
## GameModule for Math Forge (Classic 24 & Countdown arithmetic).

const SPEC := {
	"id": "math_forge",
	"icon": "🧮",
	"logo": "res://assets/logos/math_forge.png",
	"title": "Math Forge",
	"badge": "24 & Countdown • Arithmetic",
	"description": "Combine number tiles with + − × ÷ ( ) to hit the exact target number before your family does!",
	"accent": Color(1.0, 0.80, 0.30),
	"next_label": "Next Target",
	"default_timer": 45,
	"timer_options": [
		{"label": "30 Seconds", "id": 30},
		{"label": "45 Seconds", "id": 45},
		{"label": "60 Seconds", "id": 60},
	],
	"length_options": [
		{"label": "5 Rounds (Test)", "id": 5},
		{"label": "10 Rounds", "id": 10},
		{"label": "15 Rounds", "id": 15},
	],
	"allow_endless": true,
	"default_difficulty": "countdown_junior",
	"difficulty_options": [
		{"id": "classic_24", "label": "Classic 24 (1–9)"},
		{"id": "countdown_junior", "label": "Junior Archer (10–99)"},
		{"id": "countdown_pro", "label": "Pro Shooter (100–999)"},
	],
	"setup_features": {"cefr": false, "topic": false, "length": true, "timer": true, "auto_assist": false, "difficulty": true},
	"multi_claim": false,
}


func get_id() -> String:
	return "math_forge"


func get_spec() -> Dictionary:
	return SPEC


func create_board() -> ArcadeBoardBase:
	return MathForgeBoard.new()


func _generate_queue_for_difficulty(count: int, diff: String, is_endless: bool) -> Array[Dictionary]:
	return MathForgeLogic.generate_queue(count, diff, is_endless)


func generate_medley_round(global_idx: int, is_boss: bool, rng: RandomNumberGenerator) -> Dictionary:
	return MathForgeLogic.generate_round(global_idx, "countdown_junior", is_boss, rng)


func validate_submission(entry: Dictionary, payload: String) -> Dictionary:
	return MathForgeLogic.validate_submission(entry, payload.strip_edges())


func should_track_fallback_attempt(entry: Dictionary, payload: String, is_boss: bool) -> bool:
	if not bool(entry.get("allow_closest", false)):
		return false
	var closest_check := MathForgeLogic.score_closest_timeout(entry, payload.strip_edges(), is_boss)
	return bool(closest_check.get("ok", false))


func resolve_timeout(entry: Dictionary, players: Dictionary, peer_best_attempts: Dictionary, _sprint_board_stats: Dictionary, is_boss: bool) -> Dictionary:
	if not bool(entry.get("allow_closest", false)):
		return {}
	var best_pid := 0
	var best_pts := 0
	var best_diff := 9999
	var best_val := 0
	for pid_var: Variant in peer_best_attempts.keys():
		var pid := int(pid_var)
		var expr_txt := str(peer_best_attempts[pid_var])
		var res := MathForgeLogic.score_closest_timeout(entry, expr_txt, is_boss)
		if bool(res["ok"]):
			var diff := int(res["diff"])
			var pts := int(res["points"])
			if diff < best_diff or (diff == best_diff and pts > best_pts):
				best_pid = pid
				best_pts = pts
				best_diff = diff
				best_val = int(res["value"])
	if best_pid <= 0:
		return {}
	return {
		"peer_id": best_pid,
		"points": best_pts,
		"diff": best_diff,
		"value": best_val,
		"reason": "Closest within ±%d (%d)!" % [best_diff, best_val],
		"solved_label": "%s (%d)" % [str(entry.get("word", "")), best_val],
		"winner_name": str(players.get(best_pid, {}).get("name", "Player")),
	}


func format_feedback(entry: Dictionary) -> Dictionary:
	return {
		"title": "TARGET: %s" % str(entry.get("target", 24)),
		"body_bbcode": "Solution: [b][color=#FFD166]%s[/color][/b]" % str(entry.get("solution", "")),
		"show_audio": false,
	}


func format_summary_desc(entry: Dictionary) -> String:
	return "Target %s • Solution: %s" % [str(entry.get("target", "")), str(entry.get("solution", ""))]


func get_guide_spec() -> Dictionary:
	return {
		"title": "❓ How to Play: Math Forge",
		"hud_time": "32.0s",
		"hud_val": 32.0,
		"hud_max": 45.0,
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
	}


func populate_guide_snapshot(board: VBoxContainer, callouts: Array, kit: Control) -> void:
	var top_box := VBoxContainer.new()
	top_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_theme_constant_override("separation", 6)
	top_box.add_child(kit.call("make_boss_banner", "★ TARGET: 312 (Use ≥3 tiles • x²) ★"))
	var strip := ArcadeBoardBase.make_pill_strip("( 25 + 4 + 2 ) × 10 = 310 (Close!)", 44, Color(1.0, 0.84, 0.28))
	top_box.add_child(strip["panel"] as PanelContainer)
	board.add_child(kit.call("annotate_row", "2", kit.call("callout_color", callouts, 1), top_box))

	var tiles_flow := ArcadeBoardBase.make_centered_flow(6, 6)
	var num_vals := ["25", "4", "8", "×"]
	for i: int in range(4):
		var btn := ArcadeBoardBase.make_chunky_tile(num_vals[i], i, Vector2(48, 44), 18)
		btn.disabled = true
		tiles_flow.add_child(btn)
	board.add_child(kit.call("annotate_row", "3", kit.call("callout_color", callouts, 2), tiles_flow))
