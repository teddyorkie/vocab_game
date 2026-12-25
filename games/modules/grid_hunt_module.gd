class_name GridHuntModule
extends GameModule
## GameModule for SparkGrid 4x4 (simultaneous multi-claim Boggle sprint).

const SPEC := {
	"id": "grid_hunt",
	"icon": "🔎",
	"logo": "res://assets/logos/grid_hunt.png",
	"title": "SparkGrid 4×4",
	"badge": "Shared Boggle Sprint",
	"description": "Everyone hunts the same 4×4 letter grid simultaneously! Claim words first to lock rivals out.",
	"accent": Color(1.0, 0.48, 0.66),
	"next_label": "Next Board",
	"default_timer": 45,
	"timer_options": [
		{"label": "30 Seconds", "id": 30},
		{"label": "45 Seconds", "id": 45},
		{"label": "60 Seconds", "id": 60},
	],
	"length_options": [
		{"label": "3 Sprints", "id": 3},
		{"label": "5 Sprints", "id": 5},
		{"label": "8 Sprints", "id": 8},
	],
	"allow_endless": true,
	"default_difficulty": "standard",
	"difficulty_options": [
		{"id": "standard", "label": "Standard 4×4 Board"},
		{"id": "bonus_cell", "label": "2× Gold Tile Board"},
	],
	"setup_features": {"cefr": false, "topic": false, "length": true, "timer": true, "auto_assist": false, "difficulty": true},
	"multi_claim": true,
}


func get_id() -> String:
	return "grid_hunt"


func get_spec() -> Dictionary:
	return SPEC


func create_board() -> ArcadeBoardBase:
	return GridHuntBoard.new()


func preserves_summary_order() -> bool:
	return true


func uses_multi_claim() -> bool:
	return true


func shows_hint_button() -> bool:
	return false


func get_submit_button_text() -> String:
	return "✔ Claim!"


func get_round_unit_label() -> String:
	return "Sprint"


func get_stat_verb() -> String:
	return "Found"


func _generate_queue_for_difficulty(count: int, diff: String, is_endless: bool) -> Array[Dictionary]:
	return GridHuntLogic.generate_queue(count, diff, is_endless)


func generate_medley_round(global_idx: int, is_boss: bool, rng: RandomNumberGenerator) -> Dictionary:
	return GridHuntLogic.generate_round(global_idx, "bonus_cell" if is_boss else "standard", is_boss, rng)


func create_round_state(_entry: Dictionary, players: Dictionary, _is_boss: bool) -> Dictionary:
	var board_stats := {}
	for pid: int in players.keys():
		var empty_words: Array[String] = []
		board_stats[pid] = {"name": str(players[pid].get("name", "Player")), "words": empty_words, "points": 0}
	return {"claimed": {}, "board_stats": board_stats}


func handle_peer_action(sender: int, action: Dictionary, entry: Dictionary, round_state: Dictionary, players: Dictionary, _is_boss: bool) -> Dictionary:
	if str(action.get("kind", "")) != "grid_claim" or not players.has(sender):
		return {}
	var path := GridHuntLogic.parse_path_csv(str(action.get("payload", "")))
	var grid_raw: Variant = entry.get("grid", [])
	var grid: Array = grid_raw if grid_raw is Array else []
	var vres := GridHuntLogic.validate_path(grid, path)
	if not bool(vres["ok"]):
		var rej_msg := str(vres["reason"])
		return {
			"accepted": false,
			"broadcast_event": {
				"kind": "grid_rejected",
				"accepted": false,
				"peer_id": sender,
				"reason": rej_msg,
				"banner_msg": rej_msg,
			},
		}

	var claimed: Dictionary = round_state.get("claimed", {}) as Dictionary
	var word_up := str(vres["word"]).to_upper()
	if claimed.has(word_up):
		var dup_msg := "'%s' already claimed!" % word_up
		return {
			"accepted": false,
			"broadcast_event": {
				"kind": "grid_rejected",
				"accepted": false,
				"peer_id": sender,
				"reason": dup_msg,
				"banner_msg": dup_msg,
			},
		}

	claimed[word_up] = sender
	round_state["claimed"] = claimed
	var hit_bonus := GridHuntLogic.path_hits_bonus(path, int(entry.get("bonus_idx", -1)))
	var pts := GridHuntLogic.score_word(word_up.length(), hit_bonus)
	var p_rec: Dictionary = players[sender]
	p_rec["score"] = int(p_rec.get("score", 0)) + pts
	var next_streak := int(p_rec.get("streak", 0)) + 1
	p_rec["streak"] = next_streak
	p_rec["best_streak"] = maxi(int(p_rec.get("best_streak", 0)), next_streak)
	var solved_arr: Array = p_rec.get("solved_words", [])
	solved_arr.append(word_up)
	p_rec["solved_words"] = solved_arr

	var board_stats: Dictionary = round_state.get("board_stats", {}) as Dictionary
	var b_rec: Dictionary = board_stats.get(sender, {"name": str(p_rec.get("name", "Player")), "words": [], "points": 0})
	var b_words: Array = b_rec.get("words", [])
	b_words.append(word_up)
	b_rec["words"] = b_words
	b_rec["points"] = int(b_rec.get("points", 0)) + pts
	b_rec["name"] = str(p_rec.get("name", "Player"))
	board_stats[sender] = b_rec
	round_state["board_stats"] = board_stats

	var scores := {}
	for pid: int in players.keys():
		scores[pid] = int(players[pid].get("score", 0))
	return {
		"accepted": true,
		"persist_stats": true,
		"broadcast_event": {
			"kind": "grid_claim",
			"accepted": true,
			"word": word_up,
			"owner_id": sender,
			"owner_name": str(p_rec.get("name", "Player")),
			"points": pts,
			"scores": scores,
		},
	}


func resolve_timeout(_entry: Dictionary, players: Dictionary, _peer_best_attempts: Dictionary, round_state: Dictionary, _is_boss: bool) -> Dictionary:
	var board_stats: Dictionary = round_state.get("board_stats", {}) as Dictionary
	var top_pid := 0
	var top_pts := -1
	for pid: int in players.keys():
		var b_pts := int((board_stats.get(pid, {}) as Dictionary).get("points", 0))
		if b_pts > top_pts:
			top_pts = b_pts
			top_pid = pid
	if top_pts <= 0:
		top_pid = 0
		top_pts = 0
	var top_name := str(players.get(top_pid, {}).get("name", "Sprint")) if top_pid > 0 else "Time Up"
	return {
		"peer_id": top_pid,
		"points": maxi(0, top_pts),
		"reason": "sprint_done",
		"winner_name": top_name,
		"already_scored": true,
		"keep_winner_streak": true,
	}


func finalize_round_entry(entry: Dictionary, players: Dictionary, round_state: Dictionary) -> Dictionary:
	var out := entry.duplicate(true)
	var board_stats: Dictionary = round_state.get("board_stats", {}) as Dictionary
	var full_stats := board_stats.duplicate(true)
	for pid: int in players.keys():
		if not full_stats.has(pid):
			full_stats[pid] = {"name": str(players[pid].get("name", "Player")), "words": [], "points": 0}
	out["board_stats"] = full_stats
	return out


func format_settings_summary(settings: Dictionary) -> String:
	var title := str(SPEC["title"])
	var length := int(settings.get("session_length", 3))
	var timer_sec := int(settings.get("timer_seconds", int(SPEC["default_timer"])))
	var diff_id := str(settings.get("difficulty", str(SPEC["default_difficulty"])))
	return "%s • %s • %d Sprints • %ds Timer" % [title, get_difficulty_label(diff_id), length, timer_sec]


func format_feedback(entry: Dictionary) -> Dictionary:
	var s_arr: Variant = entry.get("sample_solutions", [])
	return {
		"title": "Sprint Top Words",
		"body_bbcode": "Examples: [b][color=#FFD166]%s[/color][/b]" % (", ".join(s_arr as Array) if s_arr is Array else ""),
		"show_audio": false,
	}


func format_summary_desc(entry: Dictionary) -> String:
	var s_arr: Variant = entry.get("sample_solutions", [])
	return "Grid words: %s" % (", ".join(s_arr as Array) if s_arr is Array else "")


func format_solo_accuracy(_solved_count: int, played_count: int, solo_grid_total: int) -> String:
	return "Words Found: %d across %d Board%s" % [solo_grid_total, played_count, "" if played_count == 1 else "s"]


func format_mp_accuracy(_solved_count: int, played_count: int, my_solved_words: int, solo_grid_total: int) -> String:
	var count := my_solved_words if my_solved_words >= 0 else solo_grid_total
	return "Boards Played: %d  •  Words You Found: %d" % [maxi(1, played_count), count]


static func format_grid_board_summary(board_item: Dictionary, board_num: int, final_players: Dictionary = {}) -> Dictionary:
	var b_stats: Variant = board_item.get("board_stats", {})
	var lines: Array[String] = []
	var total_words := 0
	var total_pts := 0
	if b_stats is Dictionary and not (b_stats as Dictionary).is_empty():
		var rows: Array[Dictionary] = []
		for pid_v: Variant in (b_stats as Dictionary).keys():
			var rec: Dictionary = ((b_stats as Dictionary)[pid_v] as Dictionary)
			var w_raw: Variant = rec.get("words", [])
			var w_list: Array[String] = []
			if w_raw is Array:
				for w: Variant in (w_raw as Array):
					w_list.append(str(w))
			var pts := int(rec.get("points", 0))
			var pid_int := int(pid_v)
			var p_info: Variant = final_players.get(pid_int, final_players.get(str(pid_int), {}))
			var left_tag := " (Left)" if (p_info is Dictionary and bool((p_info as Dictionary).get("left", false))) else ""
			var pname := str(rec.get("name", "Player")) + left_tag
			total_words += w_list.size()
			total_pts += pts
			rows.append({"name": pname, "words": w_list, "points": pts})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["points"]) > int(b["points"])
		)
		for row: Dictionary in rows:
			var wl: Array = row["words"]
			var wtxt := ", ".join(wl) if not wl.is_empty() else "None"
			lines.append("%s: %d word%s (+%d pts) — %s" % [str(row["name"]), wl.size(), "" if wl.size() == 1 else "s", int(row["points"]), wtxt])
	else:
		var bw_raw: Variant = board_item.get("board_words", [])
		var bw_list: Array[String] = []
		if bw_raw is Array:
			for w: Variant in (bw_raw as Array):
				bw_list.append(str(w))
		total_words = bw_list.size()
		total_pts = int(board_item.get("board_points", board_item.get("points", 0)))
		var wtxt := ", ".join(bw_list) if not bw_list.is_empty() else "None"
		lines.append("Found %d word%s (+%d pts) — %s" % [total_words, "" if total_words == 1 else "s", total_pts, wtxt])
	return {
		"header": "🔎 Board %d • %d word%s • +%d pts" % [board_num, total_words, "" if total_words == 1 else "s", total_pts],
		"body": "\n".join(lines),
		"any_solved": total_words > 0,
	}


func format_summary_card(item: Dictionary, card_idx: int, is_medley_mode: bool, final_players: Dictionary) -> Dictionary:
	var bnum := int(item.get("round_index", card_idx)) if is_medley_mode else card_idx
	var gsum := format_grid_board_summary(item, bnum, final_players)
	var any_ok := bool(gsum["any_solved"])
	return {
		"header": str(gsum["header"]),
		"body": str(gsum["body"]),
		"header_color": Color(0.55, 0.96, 0.68) if any_ok else Color(1.0, 0.44, 0.44),
		"body_color": GameUITheme.COL_TEXT_MUTED if any_ok else Color(1.0, 0.72, 0.72),
	}


func get_guide_spec() -> Dictionary:
	return {
		"title": "❓ How to Play: SparkGrid 4×4",
		"hud_time": "34.0s",
		"hud_val": 34.0,
		"hud_max": 45.0,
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
	}


func populate_guide_snapshot(board: VBoxContainer, callouts: Array, kit: Control) -> void:
	var top_box := VBoxContainer.new()
	top_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_theme_constant_override("separation", 6)
	top_box.add_child(kit.call("make_boss_banner", "★ Gold Tile (A★) = 2× Word Score! ★"))
	var strip := ArcadeBoardBase.make_pill_strip("STAR (+140 • 2×!)  •  Alice: CAT (+40)", 44, Color(0.42, 0.82, 1.0))
	top_box.add_child(strip["panel"] as PanelContainer)
	board.add_child(kit.call("annotate_row", "2", kit.call("callout_color", callouts, 1), top_box))

	var grid_flow := ArcadeBoardBase.make_centered_flow(6, 6)
	var sample_cells := ["S", "T", "A★", "R"]
	for i: int in range(sample_cells.size()):
		var sb := GameUITheme.make_answer_slot_style() if i == 2 else null
		var btn := ArcadeBoardBase.make_chunky_tile(sample_cells[i], i, Vector2(48, 44), 18, sb, sb)
		btn.disabled = true
		grid_flow.add_child(btn)
	board.add_child(kit.call("annotate_row", "3", kit.call("callout_color", callouts, 2), grid_flow))
