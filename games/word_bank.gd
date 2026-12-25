class_name WordBank
extends RefCounted
## Deep persistence & selection module owning JSON word banks, multi-filter matching,
## Review Missed prioritization, Word Book filtering, Boss eligibility, and anti-repeat history.

const WORDS_PATH := "res://data/words.json"
const WORD_FORMATION_PATH := "res://data/word_formation.json"
const MAX_RECENT_HISTORY := 160

var _anagram_bank: Array[Dictionary] = []
var _word_formation_bank: Array[Dictionary] = []
var _collocations_bank: Array[Dictionary] = []
var _recent_ids: Array[String] = []


func load_default_banks(
	words_path: String = WORDS_PATH,
	wf_path: String = WORD_FORMATION_PATH,
	collocations_path: String = CollocationsLogic.DATA_PATH
) -> void:
	_anagram_bank = load_words_from_file(words_path)
	_word_formation_bank = load_word_formation_from_file(wf_path)
	_collocations_bank = CollocationsLogic.load_from_file(collocations_path)


func get_anagram_bank() -> Array[Dictionary]:
	return _anagram_bank


func get_word_formation_bank() -> Array[Dictionary]:
	return _word_formation_bank


func get_collocations_bank() -> Array[Dictionary]:
	return _collocations_bank


func set_collocations_bank(entries: Array[Dictionary]) -> void:
	_collocations_bank = entries.duplicate()


func set_anagram_bank(entries: Array[Dictionary]) -> void:
	_anagram_bank = entries.duplicate()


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
		record_recent_id(str(entry.get("id", "")))


func select_words(game_id: String, count: int, settings: Dictionary, mastery_map: Dictionary = {}, strict_filter: bool = false) -> Array[Dictionary]:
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


func filter_word_book_entries(cefr_filter: String, status_id: int, mastery_map: Dictionary) -> Array[Dictionary]:
	var matched: Array[Dictionary] = []
	for entry: Dictionary in _anagram_bank:
		var cefr := str(entry.get("cefr", ""))
		if cefr_filter != "All" and cefr != cefr_filter:
			continue
		var wid := str(entry.get("id", ""))
		var rec: Dictionary = mastery_map.get(wid, {})
		var seen := int(rec.get("seen", 0))
		var solved := int(rec.get("solved", 0))
		var missed := int(rec.get("missed", 0))
		var is_mastered := solved > 0 and solved >= missed
		if status_id == 1 and not is_mastered:
			continue
		if status_id == 2 and not (seen > 0 and missed > solved):
			continue
		if status_id == 3 and seen > 0:
			continue
		matched.append(entry)
	return matched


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
			var rec: Dictionary = mastery_map.get(str(entry.get("id", "")), {})
			if int(rec.get("missed", 0)) > int(rec.get("solved", 0)) or int(rec.get("missed", 0)) > 0:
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
