class_name WordBank
extends RefCounted
## Deep persistence & selection module owning JSON word banks, multi-filter matching,
## Review Missed prioritization, Word Book filtering, Boss eligibility, and anti-repeat history.

const WORDS_PATH := "res://data/words.json"
const WORD_FORMATION_PATH := "res://data/word_formation.json"
const MAX_RECENT_HISTORY := 160

const WORD_BOOK_CEFR_RANK := {"A1": 1, "A2": 2, "B1": 3, "B2": 4, "C1": 5, "C2": 6}
const WORD_BOOK_GAME_ORDER: Array[String] = ["anagram", "word_formation", "collocations"]

var _anagram_bank: Array[Dictionary] = []
var _word_formation_bank: Array[Dictionary] = []
var _collocations_bank: Array[Dictionary] = []
var _word_book_catalog: Array[Dictionary] = []
var _recent_ids: Array[String] = []


func load_default_banks(
	words_path: String = WORDS_PATH,
	wf_path: String = WORD_FORMATION_PATH,
	collocations_path: String = CollocationsLogic.DATA_PATH
) -> void:
	_anagram_bank = load_words_from_file(words_path)
	_word_formation_bank = load_word_formation_from_file(wf_path)
	_collocations_bank = CollocationsLogic.load_from_file(collocations_path)
	_word_book_catalog.clear()


func get_anagram_bank() -> Array[Dictionary]:
	return _anagram_bank


func get_word_formation_bank() -> Array[Dictionary]:
	return _word_formation_bank


func get_collocations_bank() -> Array[Dictionary]:
	return _collocations_bank


func set_collocations_bank(entries: Array[Dictionary]) -> void:
	_collocations_bank = entries.duplicate()
	_word_book_catalog.clear()


func set_word_formation_bank(entries: Array[Dictionary]) -> void:
	_word_formation_bank = entries.duplicate()
	_word_book_catalog.clear()


func set_anagram_bank(entries: Array[Dictionary]) -> void:
	_anagram_bank = entries.duplicate()
	_word_book_catalog.clear()


func get_recent_ids() -> Array[String]:
	return _recent_ids.duplicate()


func get_topics() -> Array[String]:
	var topics: Array[String] = ["All", "Review Missed"]
	var seen: Array[String] = []
	for bank: Array[Dictionary] in [_anagram_bank, _word_formation_bank]:
		for entry: Dictionary in bank:
			var t := str(entry.get("topic", ""))
			if not t.is_empty() and not seen.has(t):
				seen.append(t)
	seen.sort()
	topics.append_array(seen)
	return topics


func record_recent_id(wid: String) -> void:
	if wid.is_empty():
		return
	_recent_ids.erase(wid)
	_recent_ids.append(wid)
	while _recent_ids.size() > MAX_RECENT_HISTORY:
		_recent_ids.pop_front()


func record_recent_entries(entries: Array[Dictionary]) -> void:
	for entry: Dictionary in entries:
		record_recent_id(str(entry.get("source_id", entry.get("id", ""))))


static func is_entry_needs_review(mastery_map: Dictionary, wid: String) -> bool:
	if wid.is_empty():
		return false
	var rec_v: Variant = mastery_map.get(wid, {})
	if not (rec_v is Dictionary):
		return false
	var rec := rec_v as Dictionary
	return int(rec.get("missed", 0)) > int(rec.get("solved", 0))


func select_words(
	game_id: String,
	count: int,
	settings: Dictionary,
	mastery_map: Dictionary = {},
	strict_filter: bool = false,
	context: Dictionary = {}
) -> Array[Dictionary]:
	if game_id == "collocations":
		if _collocations_bank.is_empty():
			_collocations_bank = CollocationsLogic.load_from_file()
		var round_offset := int(context.get("round_offset", 0))
		var picked_col := CollocationsLogic.select_entries(
			_collocations_bank,
			count,
			settings.get("cefr", "All"),
			str(settings.get("difficulty", "all")),
			mastery_map,
			_recent_ids,
			strict_filter,
			round_offset
		)
		record_recent_entries(picked_col)
		return picked_col

	var bank: Array[Dictionary] = _word_formation_bank if game_id == "word_formation" else _anagram_bank
	var picked := select_session_words(
		bank,
		settings.get("cefr", "All"),
		settings.get("topic", "All"),
		count,
		mastery_map,
		_recent_ids,
		strict_filter
	)
	record_recent_entries(picked)
	return picked


func get_word_book_catalog() -> Array[Dictionary]:
	if _word_book_catalog.is_empty() and not (_anagram_bank.is_empty() and _word_formation_bank.is_empty() and _collocations_bank.is_empty()):
		_word_book_catalog = _build_word_book_catalog()
	return _word_book_catalog


func get_word_book_total_count() -> int:
	return get_word_book_catalog().size()


func filter_word_book_entries(cefr_filter: String = "All", game_filter: String = "all", search_query: String = "") -> Array[Dictionary]:
	var target_cefr := cefr_filter.strip_edges()
	var target_game := game_filter.strip_edges()
	var all_games := target_game.is_empty() or target_game.to_lower() == "all"
	var all_cefr := target_cefr.is_empty() or target_cefr == "All"
	var query := search_query.strip_edges().to_lower()

	var matched: Array[Dictionary] = []
	for entry: Dictionary in get_word_book_catalog():
		var variants: Dictionary = entry.get("variants", {}) as Dictionary
		if not all_games:
			if not variants.has(target_game):
				continue
			if not all_cefr:
				var g_entry: Dictionary = variants[target_game] as Dictionary
				if str(g_entry.get("cefr", "")) != target_cefr:
					continue
		elif not all_cefr:
			var cefrs: Array = entry.get("cefrs", []) as Array
			if not cefrs.has(target_cefr):
				continue

		if not query.is_empty() and not str(entry.get("search_blob", "")).contains(query):
			continue
		matched.append(entry)
	return matched


func _build_word_book_catalog() -> Array[Dictionary]:
	var by_key: Dictionary = {}
	for src: Dictionary in _anagram_bank:
		var head := str(src.get("word", "")).strip_edges()
		if not head.is_empty():
			_merge_word_book_variant(by_key, head.to_lower(), head, "anagram", src)
	for src: Dictionary in _word_formation_bank:
		var head := str(src.get("word", "")).strip_edges()
		if not head.is_empty():
			_merge_word_book_variant(by_key, head.to_lower(), head, "word_formation", src)
	for src: Dictionary in _collocations_bank:
		var head := str(src.get("phrase", src.get("word", ""))).strip_edges()
		if not head.is_empty():
			_merge_word_book_variant(by_key, head.to_lower(), head, "collocations", src)

	var catalog: Array[Dictionary] = []
	for k: Variant in by_key.keys():
		var rec: Dictionary = by_key[k] as Dictionary
		var cefrs: Array = rec.get("cefrs", []) as Array
		cefrs.sort_custom(func(a: String, b: String) -> bool:
			return int(WORD_BOOK_CEFR_RANK.get(a, 99)) < int(WORD_BOOK_CEFR_RANK.get(b, 99))
		)
		var primary_cefr := str(cefrs[0]) if not cefrs.is_empty() else ""
		rec["cefrs"] = cefrs
		rec["primary_cefr"] = primary_cefr
		rec["cefr_rank"] = int(WORD_BOOK_CEFR_RANK.get(primary_cefr, 99))
		rec["search_blob"] = " ".join(rec.get("_search_parts", []) as PackedStringArray).to_lower()
		rec.erase("_search_parts")
		catalog.append(rec)

	catalog.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := int(a.get("cefr_rank", 99))
		var rb := int(b.get("cefr_rank", 99))
		if ra != rb:
			return ra < rb
		return str(a.get("key", "")) < str(b.get("key", ""))
	)
	return catalog


func _merge_word_book_variant(by_key: Dictionary, key: String, headword: String, game_id: String, src: Dictionary) -> void:
	if not by_key.has(key):
		var empty_games: Array[String] = []
		var empty_cefrs: Array[String] = []
		by_key[key] = {
			"key": key,
			"headword": headword,
			"games": empty_games,
			"variants": {},
			"cefrs": empty_cefrs,
			"_search_parts": PackedStringArray([headword]),
		}
	var rec: Dictionary = by_key[key] as Dictionary
	var games: Array[String] = rec["games"] as Array[String]
	if not games.has(game_id):
		games.append(game_id)
		games.sort_custom(func(a: String, b: String) -> bool:
			return WORD_BOOK_GAME_ORDER.find(a) < WORD_BOOK_GAME_ORDER.find(b)
		)
	var variants: Dictionary = rec["variants"] as Dictionary
	variants[game_id] = src.duplicate(true)

	var cefr := str(src.get("cefr", "")).strip_edges()
	var cefrs: Array[String] = rec["cefrs"] as Array[String]
	if not cefr.is_empty() and not cefrs.has(cefr):
		cefrs.append(cefr)

	var parts: PackedStringArray = rec["_search_parts"] as PackedStringArray
	var target_word := str(src.get("word", "")).strip_edges()
	for field_name: String in ["word", "phrase", "stem", "cefr", "topic", "type_label", "target_pos", "definition", "synonym_hint", "example", "grammar_note", "note"]:
		var val := str(src.get(field_name, "")).strip_edges()
		if not val.is_empty():
			parts.append(val)
	for sent_field: String in ["sentence", "second_example"]:
		var raw_sent := str(src.get(sent_field, "")).strip_edges()
		if not raw_sent.is_empty():
			parts.append(CollocationsLogic.format_filled_sentence(raw_sent, target_word, false))
	for arr_field: String in ["accepted", "alt_answers"]:
		var arr_v: Variant = src.get(arr_field, [])
		if arr_v is Array:
			for item: Variant in (arr_v as Array):
				var s := str(item).strip_edges()
				if not s.is_empty():
					parts.append(s)
	rec["_search_parts"] = parts


static func to_typed_entries(raw: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Variant in raw:
		if item is Dictionary:
			out.append(item as Dictionary)
	return out


static func to_string_array(raw: Array) -> Array[String]:
	var out: Array[String] = []
	for item: Variant in raw:
		out.append(str(item))
	return out


static func load_words_from_file(path: String) -> Array[Dictionary]:
	return _load_json_entries(path, "words", "", "word bank")


static func load_word_formation_from_file(path: String) -> Array[Dictionary]:
	return _load_json_entries(path, "items", "words", "word formation")


static func _load_json_entries(path: String, primary_key: String, fallback_key: String, label: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		push_error("Missing %s file: %s" % [label, path])
		return result
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("Invalid JSON format in %s" % path)
		return result
	var dict := parsed as Dictionary
	var raw_entries: Variant = dict.get(primary_key, dict.get(fallback_key, []) if not fallback_key.is_empty() else [])
	if raw_entries is Array:
		return to_typed_entries(raw_entries as Array)
	return result


static func normalize_filter_list(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			var s := str(item).strip_edges()
			if s == "All":
				return ["All"]
			if not s.is_empty() and not out.has(s):
				out.append(s)
	else:
		var single := str(raw).strip_edges()
		if single.is_empty() or single == "All":
			return ["All"]
		if single.contains(","):
			for piece: String in single.split(","):
				var clean := piece.strip_edges()
				if not clean.is_empty() and not out.has(clean):
					out.append(clean)
		else:
			out.append(single)
	if out.is_empty():
		return ["All"]
	return out


static func _shuffle_with_rng(items: Array[Dictionary], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out := items.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


static func _prioritize_non_recent(items: Array[Dictionary], recent_ids: Array[String], rng: RandomNumberGenerator) -> Array[Dictionary]:
	if recent_ids.is_empty():
		return _shuffle_with_rng(items, rng)
	var fresh: Array[Dictionary] = []
	var stale: Array[Dictionary] = []
	for entry: Dictionary in items:
		var wid := str(entry.get("id", ""))
		if not wid.is_empty() and recent_ids.has(wid):
			stale.append(entry)
		else:
			fresh.append(entry)
	var combined: Array[Dictionary] = []
	combined.append_array(_shuffle_with_rng(fresh, rng))
	combined.append_array(_shuffle_with_rng(stale, rng))
	return combined


static func _fill_with_boss_last(pool: Array[Dictionary], target_count: int, recent_ids: Array[String], rng: RandomNumberGenerator) -> Array[Dictionary]:
	if target_count <= 0 or pool.is_empty():
		return []
	var boss_candidates: Array[Dictionary] = []
	var normal_candidates: Array[Dictionary] = []
	for entry: Dictionary in pool:
		if bool(entry.get("boss_eligible", false)):
			boss_candidates.append(entry)
		else:
			normal_candidates.append(entry)
	normal_candidates = _prioritize_non_recent(normal_candidates, recent_ids, rng)
	boss_candidates = _prioritize_non_recent(boss_candidates, recent_ids, rng)
	boss_candidates.reverse()

	var chosen: Array[Dictionary] = []
	for entry: Dictionary in normal_candidates:
		if chosen.size() >= target_count - 1:
			break
		chosen.append(entry)
	while chosen.size() < target_count - 1 and not boss_candidates.is_empty():
		chosen.append(boss_candidates.pop_back())
	if chosen.size() < target_count:
		if not boss_candidates.is_empty():
			chosen.append(boss_candidates.pop_back())
		else:
			for entry: Dictionary in normal_candidates:
				if not chosen.has(entry):
					chosen.append(entry)
					if chosen.size() >= target_count:
						break
	return chosen


static func select_session_words(bank: Array[Dictionary], cefr_filter: Variant, topic_filter: Variant, count: int, mastery_map: Dictionary = {}, recent_ids: Array[String] = [], strict_filter: bool = false) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var cefr_list := normalize_filter_list(cefr_filter)
	var topic_list := normalize_filter_list(topic_filter)
	var cefr_all := (cefr_list.size() == 1 and cefr_list[0] == "All")
	var topic_all := (topic_list.size() == 1 and topic_list[0] == "All")
	var review_missed := (topic_list.has("Review Missed"))

	if review_missed:
		var missed_pool: Array[Dictionary] = []
		for entry: Dictionary in bank:
			if not (cefr_all or cefr_list.has(str(entry.get("cefr", "")))):
				continue
			var wid := str(entry.get("id", ""))
			var rec: Dictionary = mastery_map.get(wid, {})
			if is_entry_needs_review(mastery_map, wid) or int(rec.get("missed", 0)) > 0:
				missed_pool.append(entry)
		missed_pool = _prioritize_non_recent(missed_pool, recent_ids, rng)
		var chosen_rev: Array[Dictionary] = []
		for m_entry: Dictionary in missed_pool:
			if chosen_rev.size() >= count:
				break
			chosen_rev.append(m_entry)
		if chosen_rev.size() < count:
			var filler_pool: Array[Dictionary] = []
			for entry: Dictionary in bank:
				if (cefr_all or cefr_list.has(str(entry.get("cefr", "")))) and not chosen_rev.has(entry):
					filler_pool.append(entry)
			if chosen_rev.size() + filler_pool.size() < count and not strict_filter:
				for entry: Dictionary in bank:
					if not chosen_rev.has(entry) and not filler_pool.has(entry):
						filler_pool.append(entry)
			var needed := mini(count - chosen_rev.size(), filler_pool.size())
			chosen_rev.append_array(_fill_with_boss_last(filler_pool, needed, recent_ids, rng))
		return chosen_rev

	var pool: Array[Dictionary] = []
	for entry: Dictionary in bank:
		var c_ok := cefr_all or cefr_list.has(str(entry.get("cefr", "")))
		var t_ok := topic_all or topic_list.has(str(entry.get("topic", "")))
		if c_ok and t_ok:
			pool.append(entry)

	if pool.size() < count and (not strict_filter or pool.is_empty()):
		var fallback: Array[Dictionary] = []
		for entry: Dictionary in bank:
			if not pool.has(entry):
				fallback.append(entry)
		pool.append_array(_prioritize_non_recent(fallback, recent_ids, rng))

	return _fill_with_boss_last(pool, mini(count, pool.size()), recent_ids, rng)
