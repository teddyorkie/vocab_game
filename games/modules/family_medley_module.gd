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
	if wb is WordBank:
		var bank := wb as WordBank
		return generate_medley_queue(
			count,
			mix_id,
			bank.get_anagram_bank(),
			bank.get_word_formation_bank(),
			context.get("mastery_map", {}) as Dictionary,
			bank.get_recent_ids(),
			is_endless,
			round_offset,
			bank.get_collocations_bank(),
			bank
		)
	var ana_bank: Array = context.get("anagram_bank", []) as Array
	var wf_bank: Array = context.get("word_formation_bank", []) as Array
	var col_bank: Array = context.get("collocations_bank", []) as Array
	var recent: Array = context.get("recent_ids", []) as Array
	return generate_medley_queue(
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
	anagram_bank: Array,
	wf_bank: Array,
	mastery_map: Dictionary,
	recent_ids: Array,
	is_endless: bool = false,
	round_offset: int = 0,
	collocations_bank: Array = [],
	word_bank: WordBank = null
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

	var selector_bank := word_bank
	if selector_bank == null:
		selector_bank = WordBank.new()
		selector_bank.set_anagram_bank(WordBank.to_typed_entries(anagram_bank))
		selector_bank.set_word_formation_bank(WordBank.to_typed_entries(wf_bank))
		selector_bank.set_collocations_bank(WordBank.to_typed_entries(collocations_bank) if not collocations_bank.is_empty() else CollocationsLogic.load_from_file())
		for rid: Variant in recent_ids:
			selector_bank.record_recent_id(str(rid))

	var word_counts := {}
	for sg: String in slots:
		if sg in ["anagram", "word_formation", "collocations"]:
			word_counts[sg] = int(word_counts.get(sg, 0)) + 1

	var word_pools := {}
	var word_cursors := {}
	var word_settings := {
		"anagram": {"cefr": "All", "topic": "All"},
		"word_formation": {"cefr": ["B1", "B2", "C1", "C2"], "topic": "All"},
		"collocations": {"cefr": "All", "difficulty": "all"},
	}
	for sg_w: Variant in word_counts.keys():
		var w_id := str(sg_w)
		var needed := int(word_counts[w_id])
		if needed > 0:
			word_pools[w_id] = selector_bank.select_words(
				w_id,
				maxi(needed * 2, needed),
				word_settings[w_id] as Dictionary,
				mastery_map,
				is_endless,
				{"round_offset": round_offset}
			)
		word_cursors[w_id] = 0

	var queue: Array[Dictionary] = []
	for i: int in range(n):
		var global_idx := round_offset + i
		var is_boss := ((global_idx + 1) % 5 == 0) if is_endless else ((i == n - 1) or (n >= 10 and i == 4))
		var sg: String = slots[i]
		var sub_mod := GameRegistry.get_module(sg)
		var entry: Dictionary = {}
		if sg == "collocations":
			var col_pool: Array = word_pools.get("collocations", []) as Array
			if not col_pool.is_empty():
				var col_idx := int(word_cursors.get("collocations", 0))
				entry = CollocationsLogic.prepare_round_entry(col_pool[col_idx % col_pool.size()] as Dictionary, is_boss, false, rng)
				word_cursors["collocations"] = col_idx + 1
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
