class_name FamilyMedleyModule
extends GameModule
## GameModule for Family Medley (multi-game party playlist cycling all 5 modes).

const SPEC := {
	"id": "family_medley",
	"icon": "🎭",
	"logo": "res://assets/logos/family_medley.png",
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
	"difficulty_label": "Mix Filter",
	"default_difficulty": "all_games",
	"difficulty_options": [
		{"id": "all_games", "label": "All 6 Games"},
		{"id": "word_math", "label": "Word, Collocations & Math"},
		{"id": "brain_rush", "label": "Math, Pattern & Grid"},
	],
	"setup_features": {"cefr": false, "topic": false, "length": true, "timer": false, "auto_assist": false, "difficulty": true},
	"multi_claim": false,
}


func get_id() -> String:
	return "family_medley"


func get_spec() -> Dictionary:
	return SPEC


func is_medley() -> bool:
	return true


func preserves_summary_order() -> bool:
	return true


func get_round_unit_label() -> String:
	return "Medley"


func build_queue(count: int, settings: Dictionary, context: Dictionary = {}) -> Array[Dictionary]:
	var mix_id := str(settings.get("difficulty", str(SPEC["default_difficulty"])))
	var is_endless := bool(context.get("is_endless", int(settings.get("session_length", 5)) == 0))
	var round_offset := int(context.get("round_offset", 0))
	var wb: Variant = context.get("word_bank")
	var ana_bank: Array = (wb as WordBank).get_anagram_bank() if wb is WordBank else (context.get("anagram_bank", []) as Array)
	var wf_bank: Array = (wb as WordBank).get_word_formation_bank() if wb is WordBank else (context.get("word_formation_bank", []) as Array)
	var col_bank: Array = (wb as WordBank).get_collocations_bank() if wb is WordBank else (context.get("collocations_bank", []) as Array)
	var recent: Array = (wb as WordBank).get_recent_ids() if wb is WordBank else (context.get("recent_ids", []) as Array)
	var queue := generate_medley_queue(
		count,
		mix_id,
		ana_bank,
		wf_bank,
		context.get("mastery_map", {}) as Dictionary,
		recent,
		is_endless,
		round_offset,
		col_bank
	)
	if wb is WordBank:
		(wb as WordBank).record_recent_entries(queue)
	return queue


static func get_medley_subgames(mix_id: String) -> Array[String]:
	match mix_id:
		"word_math":
			return ["anagram", "word_formation", "collocations", "math_forge"]
		"brain_rush":
			return ["math_forge", "pattern_spark", "grid_hunt"]
	return ["anagram", "word_formation", "math_forge", "pattern_spark", "grid_hunt", "collocations"]


static func _build_sub_modules() -> Dictionary:
	var mods: Array[GameModule] = [
		AnagramModule.new(),
		WordForgeModule.new(),
		MathForgeModule.new(),
		PatternSparkModule.new(),
		GridHuntModule.new(),
		CollocationsModule.new(),
	]
	var map := {}
	for m: GameModule in mods:
		map[m.get_id()] = m
	return map


static func generate_medley_queue(
	count: int,
	mix_id: String,
	anagram_bank: Array,
	wf_bank: Array,
	mastery_map: Dictionary,
	recent_ids: Array,
	is_endless: bool = false,
	round_offset: int = 0,
	collocations_bank: Array = []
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

	var sub_modules := _build_sub_modules()
	var word_banks := {"anagram": anagram_bank, "word_formation": wf_bank}
	var word_pools := {}
	var word_cursors := {}
	var word_cefrs := {"anagram": "All", "word_formation": ["B1", "B2", "C1", "C2"]}
	var col_needed := 0
	for sg: String in slots:
		if word_banks.has(sg):
			word_cursors[sg] = int(word_cursors.get(sg, 0)) + 1
		elif sg == "collocations":
			col_needed += 1
	for sg_w: Variant in word_cursors.keys():
		var w_id := str(sg_w)
		var needed := int(word_cursors[w_id])
		var bank_arr: Array = word_banks[w_id] as Array
		if needed > 0 and not bank_arr.is_empty():
			var typed_arr := WordBank.to_typed_entries(bank_arr)
			var recent_str := WordBank.to_string_array(recent_ids)
			word_pools[w_id] = WordBank.select_session_words(typed_arr, word_cefrs[w_id], "All", maxi(needed * 2, needed), mastery_map, recent_str)
		word_cursors[w_id] = 0
	var col_pool: Array[Dictionary] = []
	var col_idx := 0
	if col_needed > 0:
		var typed_col := WordBank.to_typed_entries(collocations_bank) if not collocations_bank.is_empty() else CollocationsLogic.load_from_file()
		var recent_col := WordBank.to_string_array(recent_ids)
		col_pool = CollocationsLogic.select_entries(typed_col, maxi(col_needed * 2, col_needed), "All", "all", mastery_map, recent_col, is_endless, round_offset)

	var queue: Array[Dictionary] = []
	for i: int in range(n):
		var global_idx := round_offset + i
		var is_boss := ((global_idx + 1) % 5 == 0) if is_endless else ((i == n - 1) or (n >= 10 and i == 4))
		var sg: String = slots[i]
		var sub_mod := sub_modules[sg] as GameModule
		var entry: Dictionary = {}
		if sg == "collocations":
			if not col_pool.is_empty():
				entry = CollocationsLogic.prepare_round_entry(col_pool[col_idx % col_pool.size()], is_boss, false, rng)
				col_idx += 1
		elif sub_mod.is_word_game():
			var idx_pos := int(word_cursors.get(sg, 0))
			entry = _pick_word_entry(word_pools.get(sg, []) as Array, idx_pos, is_boss)
			word_cursors[sg] = idx_pos + 1
		else:
			entry = sub_mod.generate_medley_round(global_idx, is_boss, rng)
		entry["round_game_id"] = sg
		entry["round_timer"] = int(sub_mod.get_spec().get("default_timer", 30))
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


func format_settings_summary(settings: Dictionary) -> String:
	var mix_id := str(settings.get("difficulty", str(SPEC["default_difficulty"])))
	var length := int(settings.get("session_length", 5))
	return "%s • %s • %d Rounds • Auto Timers" % [str(SPEC["title"]), get_difficulty_label(mix_id), length]


func get_guide_spec() -> Dictionary:
	return {
		"title": "❓ How to Play: Family Medley",
		"hud_time": "Auto",
		"hud_val": 18.0,
		"hud_max": 30.0,
		"callouts": [
			{
				"num": "1",
				"color": Color(1.0, 0.72, 0.28),
				"label": "Every Round Switches Games",
				"text": "Rounds rotate automatically across Word Anagram, Word Forge, Math Forge, Pattern Spark, SparkGrid 4×4, and Collocations inside one party match!",
			},
			{
				"num": "2",
				"color": Color(0.32, 0.88, 1.0),
				"label": "Auto-Tuned Timers & Mix Presets",
				"text": "Pick All 6 Games, Word/Collocations/Math, or Math/Pattern/Grid—every round automatically sets its ideal timer (10s Collocations, 15s Pattern, 20s Anagram, 45s Forge/Grid).",
			},
			{
				"num": "3",
				"color": Color(0.45, 0.96, 0.70),
				"label": "Shared Scoreboard & 2× Boss Rounds",
				"text": "Streaks, speed points, and 2× Boss Rounds carry straight through the playlist, ending in one combined podium!",
			},
		],
	}


func populate_guide_snapshot(board: VBoxContainer, callouts: Array, kit: Control) -> void:
	var mix_strip := ArcadeBoardBase.make_pill_strip("🔤 Anagram → ⚒️ Forge → 🔗 Collocations → 🧮 Math → 🎵 Pattern → 🔎 Grid", 46, Color(1.0, 0.72, 0.28))
	board.add_child(kit.call("annotate_row", "2", kit.call("callout_color", callouts, 1), mix_strip["panel"] as PanelContainer))

	var badges := ArcadeBoardBase.make_centered_flow(8, 6)
	var icons := ["🔤 20s", "⚒️ 45s", "🧮 45s", "🎵 15s", "🔎 45s", "🔗 10s"]
	for i: int in range(icons.size()):
		var btn := ArcadeBoardBase.make_chunky_tile(icons[i], i % 4, Vector2(82, 44), 15)
		btn.disabled = true
		badges.add_child(btn)
	board.add_child(kit.call("annotate_row", "3", kit.call("callout_color", callouts, 2), badges))
