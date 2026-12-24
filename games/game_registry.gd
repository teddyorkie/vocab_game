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
	},
	{
		"id": "word_formation",
		"icon": "⚒️",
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
	},
	{
		"id": "math_forge",
		"icon": "🧮",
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
	},
	{
		"id": "pattern_spark",
		"icon": "🎵",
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
	},
	{
		"id": "grid_hunt",
		"icon": "🔎",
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
	},
	{
		"id": "collocations",
		"icon": "🔗",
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
		"default_difficulty": "all",
		"difficulty_label": "Partnership Type",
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
	},
	{
		"id": "family_medley",
		"icon": "🎭",
		"title": "Family Medley",
		"badge": "All 6 Games • Party Playlist",
		"description": "Every round rotates through Anagram, Word Forge, Math Forge, Pattern Spark, SparkGrid, and Collocations!",
		"accent": Color(1.0, 0.72, 0.28),
		"next_label": "Next Round",
		"default_timer": 45,
		"timer_options": [
			{"label": "Auto per Game", "id": 45},
		],
		"length_options": [
			{"label": "5-Round Mix", "id": 5},
			{"label": "10-Round Medley", "id": 10},
			{"label": "15-Round Marathon", "id": 15},
		],
		"allow_endless": true,
		"default_difficulty": "all_games",
		"difficulty_options": [
			{"id": "all_games", "label": "All 6 Games"},
			{"id": "word_math", "label": "Word, Collocations & Math"},
			{"id": "brain_rush", "label": "Math, Pattern & Grid"},
		],
		"setup_features": {"cefr": false, "topic": false, "length": true, "timer": false, "auto_assist": false, "difficulty": true},
		"multi_claim": false,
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


static func is_medley_mode(game_id: String) -> bool:
	return game_id == "family_medley"


static func resolve_round_game_id(settings: Dictionary, entry: Dictionary = {}) -> String:
	var round_gid := str(entry.get("round_game_id", "")).strip_edges()
	if not round_gid.is_empty():
		return round_gid
	return str(settings.get("game_type", "anagram"))


static func get_next_label(game_id: String) -> String:
	return str(get_spec(game_id).get("next_label", "Next Word"))


static func get_medley_subgames(mix_id: String) -> Array[String]:
	match mix_id:
		"word_math":
			return ["anagram", "word_formation", "collocations", "math_forge"]
		"brain_rush":
			return ["math_forge", "pattern_spark", "grid_hunt"]
	return ["anagram", "word_formation", "math_forge", "pattern_spark", "grid_hunt", "collocations"]


static func generate_medley_queue(
	count: int,
	mix_id: String,
	anagram_bank: Array[Dictionary],
	wf_bank: Array[Dictionary],
	mastery_map: Dictionary,
	recent_ids: Array[String],
	select_words_fn: Callable,
	is_endless: bool = false,
	round_offset: int = 0,
	collocations_bank: Array[Dictionary] = []
) -> Array[Dictionary]:
	var n := maxi(1, count)
	var pool := get_medley_subgames(mix_id)
	var slots: Array[String] = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	while slots.size() < n:
		var chunk := pool.duplicate()
		for i: int in range(chunk.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: String = chunk[i]
			chunk[i] = chunk[j]
			chunk[j] = tmp
		if not slots.is_empty() and chunk.size() > 1 and chunk[0] == slots[slots.size() - 1]:
			var swap_val: String = chunk[0]
			chunk[0] = chunk[1]
			chunk[1] = swap_val
		slots.append_array(chunk)
	slots.resize(n)

	var ana_needed := 0
	var wf_needed := 0
	var col_needed := 0
	for sg: String in slots:
		if sg == "anagram":
			ana_needed += 1
		elif sg == "word_formation":
			wf_needed += 1
		elif sg == "collocations":
			col_needed += 1
	var ana_pool: Array = []
	if ana_needed > 0 and not anagram_bank.is_empty() and select_words_fn.is_valid():
		ana_pool = select_words_fn.call(anagram_bank, "All", "All", maxi(ana_needed * 2, ana_needed), mastery_map, recent_ids)
	var wf_pool: Array = []
	if wf_needed > 0 and not wf_bank.is_empty() and select_words_fn.is_valid():
		wf_pool = select_words_fn.call(wf_bank, ["B1", "B2", "C1", "C2"], "All", maxi(wf_needed * 2, wf_needed), mastery_map, recent_ids)
	var col_pool: Array[Dictionary] = []
	if col_needed > 0:
		var cbank := collocations_bank if not collocations_bank.is_empty() else CollocationsLogic.load_from_file()
		if not cbank.is_empty():
			col_pool = CollocationsLogic.select_entries(cbank, maxi(col_needed * 2, col_needed), "All", "all", mastery_map, recent_ids, is_endless, round_offset)

	var ana_idx := 0
	var wf_idx := 0
	var col_idx := 0
	var queue: Array[Dictionary] = []
	for i: int in range(n):
		var global_idx := round_offset + i
		var is_boss := ((global_idx + 1) % 5 == 0) if is_endless else ((i == n - 1) or (n >= 10 and i == 4))
		var sg: String = slots[i]
		var entry: Dictionary = {}
		match sg:
			"anagram":
				entry = _pick_word_entry(ana_pool, ana_idx, is_boss)
				ana_idx += 1
			"word_formation":
				entry = _pick_word_entry(wf_pool, wf_idx, is_boss)
				wf_idx += 1
			"collocations":
				if not col_pool.is_empty():
					entry = CollocationsLogic.prepare_round_entry(col_pool[col_idx % col_pool.size()], is_boss, false, rng)
					col_idx += 1
			"math_forge":
				entry = MathForgeLogic.generate_round(global_idx, "countdown_junior", is_boss, rng)
			"pattern_spark":
				entry = PatternSparkLogic.generate_round(global_idx, "quick", is_boss, rng)
			"grid_hunt":
				entry = GridHuntLogic.generate_round(global_idx, "bonus_cell" if is_boss else "standard", is_boss, rng)
		entry["round_game_id"] = sg
		entry["round_timer"] = int(get_spec(sg).get("default_timer", 30))
		entry["round_is_boss"] = is_boss
		queue.append(entry)
	return queue


static func _pick_word_entry(pool: Array, idx_pos: int, prefer_boss: bool) -> Dictionary:
	if pool.is_empty():
		return {}
	var start := idx_pos % pool.size()
	if prefer_boss:
		for off: int in range(pool.size()):
			var cand: Variant = pool[(start + off) % pool.size()]
			if cand is Dictionary and bool((cand as Dictionary).get("boss_eligible", false)):
				return (cand as Dictionary).duplicate(true)
	var item: Variant = pool[start]
	return (item as Dictionary).duplicate(true) if item is Dictionary else {}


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
		"collocations":
			return CollocationsBoard.new()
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
		"collocations":
			var res_col := CollocationsLogic.validate_submission(entry, clean)
			var ok_col := bool(res_col.get("ok", false))
			return {"ok": ok_col, "reason": "Natural partnership!" if ok_col else "Wrong choice!"}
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

	if is_medley_mode(game_id):
		var mix_id := str(settings.get("difficulty", str(spec.get("default_difficulty", "all_games"))))
		var mix_lbl := get_difficulty_label(game_id, mix_id)
		return "%s • %s • %d Rounds • Auto Timers" % [title, mix_lbl, length]

	if is_word_game(game_id):
		var cefr := _fmt_filter(settings.get("cefr", "All"))
		var topic := _fmt_filter(settings.get("topic", "All"))
		return "%s • CEFR %s • %s • %d Words • %ds Timer" % [title, cefr, topic, length, timer_sec]

	if game_id == "collocations":
		var cefr_c := _fmt_filter(settings.get("cefr", "All"))
		var diff_c := get_difficulty_label(game_id, str(settings.get("difficulty", str(spec.get("default_difficulty", "all")))))
		return "%s • CEFR %s • %s • %d Words • %ds Timer" % [title, cefr_c, diff_c, length, timer_sec]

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
