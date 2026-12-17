class_name GameRegistry
extends RefCounted
## Single source of truth for WordSpark Arcade game specs, filters, queues, validation, and timeouts.

const SPECS: Array[Dictionary] = [
	{
		"id": "anagram",
		"icon": "🔤",
		"title": "Word Anagram",
		"badge": "A1–C2 • Tile Scramble",
		"description": "Unscramble colorful letter tiles against the clock. Spot 2 extra decoy letters on Boss Rounds!",
		"accent": Color(0.32, 0.88, 1.0),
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
	},
	{
		"id": "word_formation",
		"icon": "⚒️",
		"title": "Word Forge",
		"badge": "B1–C2 • Type Word Forms",
		"description": "Transform a root stem into the exact grammatical word that completes each sentence.",
		"accent": Color(0.45, 0.96, 0.70),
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
	},
	{
		"id": "math_forge",
		"icon": "🧮",
		"title": "Math Forge",
		"badge": "24 & Countdown • Arithmetic",
		"description": "Combine number tiles with + − × ÷ ( ) to hit the exact target number before your family does!",
		"accent": Color(1.0, 0.80, 0.30),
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
			{"id": "countdown_junior", "label": "Countdown Junior (10–99)"},
			{"id": "countdown_pro", "label": "Countdown Pro (100–999)"},
		],
		"setup_features": {"cefr": false, "topic": false, "length": true, "timer": true, "auto_assist": false, "difficulty": true},
		"multi_claim": false,
	},
	{
		"id": "pattern_spark",
		"icon": "🎵",
		"title": "Pattern Spark",
		"badge": "Memory & Music Duel",
		"description": "Watch glowing musical pads, then race to repeat the pattern—in REVERSE on Boss rounds!",
		"accent": Color(0.84, 0.56, 1.0),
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
	},
	{
		"id": "grid_hunt",
		"icon": "🔎",
		"title": "SparkGrid 4×4",
		"badge": "Shared Boggle Sprint",
		"description": "Everyone hunts the same 4×4 letter grid simultaneously! Claim words first to lock rivals out.",
		"accent": Color(1.0, 0.48, 0.66),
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
	},
]


static func get_spec(game_id: String) -> Dictionary:
	for s: Dictionary in SPECS:
		if str(s.get("id", "")) == game_id:
			return s
	return SPECS[0]


static func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for s: Dictionary in SPECS:
		ids.append(str(s.get("id", "")))
	return ids


static func is_word_game(game_id: String) -> bool:
	return game_id == "anagram" or game_id == "word_formation"


static func is_multi_claim(game_id: String) -> bool:
	return bool(get_spec(game_id).get("multi_claim", false))


static func create_board(game_id: String) -> ArcadeBoardBase:
	match game_id:
		"math_forge":
			return MathForgeBoard.new()
		"pattern_spark":
			return PatternSparkBoard.new()
		"grid_hunt":
			return GridHuntBoard.new()
	return null


static func get_difficulty_label(game_id: String, diff_id: String) -> String:
	var spec := get_spec(game_id)
	var opts: Variant = spec.get("difficulty_options", [])
	if opts is Array:
		for item: Variant in (opts as Array):
			if item is Dictionary and str((item as Dictionary).get("id", "")) == diff_id:
				return str((item as Dictionary).get("label", diff_id))
	return diff_id


static func generate_procedural_queue(game_id: String, count: int, settings: Dictionary, is_endless: bool = false) -> Array[Dictionary]:
	var diff := str(settings.get("difficulty", str(get_spec(game_id).get("default_difficulty", ""))))
	match game_id:
		"math_forge":
			return MathForgeLogic.generate_queue(count, diff, is_endless)
		"pattern_spark":
			return PatternSparkLogic.generate_queue(count, diff, is_endless)
		"grid_hunt":
			return GridHuntLogic.generate_queue(count, diff, is_endless)
	return []


static func validate_submission(game_id: String, entry: Dictionary, payload: String) -> Dictionary:
	var clean := payload.strip_edges()
	match game_id:
		"math_forge":
			return MathForgeLogic.validate_submission(entry, clean)
		"pattern_spark":
			return PatternSparkLogic.validate_submission(entry, clean)
		"word_formation":
			var ok_wf := _check_word_formation_guess(entry, clean)
			return {"ok": ok_wf, "reason": "Exact match!" if ok_wf else "Not quite!"}
		"anagram":
			var target := str(entry.get("word", "")).to_upper()
			var ok_ana := (clean.to_upper() == target)
			return {"ok": ok_ana, "reason": "Exact match!" if ok_ana else "Not quite!"}
	return {"ok": false, "reason": "Unsupported mode."}


static func resolve_timeout(game_id: String, entry: Dictionary, attempts_by_peer: Dictionary, is_boss: bool) -> Dictionary:
	if game_id != "math_forge" or not bool(entry.get("allow_closest", false)):
		return {}
	var best_pid := 0
	var best_pts := 0
	var best_diff := 9999
	var best_val := 0
	for pid_var: Variant in attempts_by_peer.keys():
		var pid := int(pid_var)
		var expr_txt := str(attempts_by_peer[pid_var])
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
	}


static func format_settings_summary(settings: Dictionary) -> String:
	var game_id := str(settings.get("game_type", "anagram"))
	var spec := get_spec(game_id)
	var title := str(spec.get("title", "Word Anagram"))
	var length := int(settings.get("session_length", 5))
	var timer_sec := int(settings.get("timer_seconds", int(spec.get("default_timer", 20))))

	if is_word_game(game_id):
		var cefr := _fmt_filter(settings.get("cefr", "All"))
		var topic := _fmt_filter(settings.get("topic", "All"))
		return "%s • CEFR %s • %s • %d Words • %ds Timer" % [title, cefr, topic, length, timer_sec]

	var diff_id := str(settings.get("difficulty", str(spec.get("default_difficulty", ""))))
	var diff_lbl := get_difficulty_label(game_id, diff_id)
	var unit := "Sprints" if game_id == "grid_hunt" else "Rounds"
	return "%s • %s • %d %s • %ds Timer" % [title, diff_lbl, length, unit, timer_sec]


static func _fmt_filter(raw: Variant) -> String:
	if raw is Array:
		var parts: PackedStringArray = []
		for item: Variant in (raw as Array):
			parts.append(str(item))
		return ", ".join(parts) if not parts.is_empty() else "All"
	var txt := str(raw)
	return txt if not txt.is_empty() else "All"


static func _check_word_formation_guess(entry: Dictionary, guess: String) -> bool:
	var clean := guess.strip_edges().to_lower()
	if clean.is_empty():
		return false
	if clean == str(entry.get("word", "")).strip_edges().to_lower():
		return true
	var acc: Variant = entry.get("accepted", [])
	if acc is Array:
		for item: Variant in (acc as Array):
			if clean == str(item).strip_edges().to_lower():
				return true
	return false
