class_name CollocationsLogic
extends RefCounted
## Bank loader, selector, sentence formatter, and choice validator for Collocations.

const DATA_PATH := "res://data/collocations.json"

const CEFR_ORDER: Array[String] = ["A2", "B1", "B2", "C1"]

const TYPE_OPTIONS: Array[Dictionary] = [
	{"id": "all", "label": "All Types"},
	{"id": "verb_noun", "label": "Verb + Noun"},
	{"id": "adj_noun", "label": "Adjective + Noun"},
	{"id": "adverbs", "label": "Adverbs"},
	{"id": "phrasal_verbs", "label": "Phrasal Verbs"},
	{"id": "fixed_phrases", "label": "Fixed Phrases"},
]

const TYPE_LABELS := {
	"verb_noun": "Verb + Noun",
	"adj_noun": "Adjective + Noun",
	"adverbs": "Adverbs",
	"phrasal_verbs": "Phrasal Verbs",
	"fixed_phrases": "Fixed Phrases",
}


static func get_difficulty_options() -> Array[Dictionary]:
	return TYPE_OPTIONS.duplicate(true)


static func load_from_file(path: String = DATA_PATH) -> Array[Dictionary]:
	if not FileAccess.file_exists(path):
		push_error("CollocationsLogic: missing data file %s" % path)
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("CollocationsLogic: cannot open %s" % path)
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		push_error("CollocationsLogic: invalid JSON root in %s" % path)
		return []
	var raw_items: Variant = (parsed as Dictionary).get("items", [])
	if not (raw_items is Array):
		return []

	var out: Array[Dictionary] = []
	for item_v: Variant in (raw_items as Array):
		if not (item_v is Dictionary):
			continue
		var d: Dictionary = (item_v as Dictionary).duplicate(true)
		var target := str(d.get("word", "")).strip_edges()
		var phrase := str(d.get("phrase", "")).strip_edges()
		var type_id := str(d.get("type", "verb_noun")).strip_edges()
		var type_lbl := str(d.get("type_label", TYPE_LABELS.get(type_id, "Collocation")))
		var second_ex := str(d.get("second_example", "")).strip_edges()
		var note := str(d.get("note", "")).strip_edges()
		if target.is_empty() or phrase.is_empty():
			continue
		d["word"] = target
		d["target"] = target
		d["type"] = type_id
		d["type_label"] = type_lbl
		d["topic"] = type_lbl
		d["definition"] = "%s — %s" % [phrase, note] if not note.is_empty() else phrase
		d["example"] = format_filled_sentence(second_ex, target, false)
		d["pos"] = type_lbl
		d["game_type"] = "collocations"
		out.append(d)
	return out


static func select_entries(
	bank: Array[Dictionary],
	count: int,
	cefr_filter: Variant,
	type_filter: String,
	mastery_map: Dictionary = {},
	recent_ids: Array[String] = [],
	is_endless: bool = false,
	round_offset: int = 0
) -> Array[Dictionary]:
	if bank.is_empty() or count <= 0:
		return []

	var allowed_cefrs: Dictionary = {}
	if cefr_filter is Array:
		for c: Variant in (cefr_filter as Array):
			var cs := str(c).strip_edges()
			if cs == "All" or cs == "All Levels":
				allowed_cefrs.clear()
				break
			if not cs.is_empty():
				allowed_cefrs[cs] = true
	elif cefr_filter is String:
		var cs := str(cefr_filter).strip_edges()
		if cs != "All" and cs != "All Levels" and not cs.is_empty():
			allowed_cefrs[cs] = true

	var type_key := type_filter.strip_edges()
	var filter_by_type := not type_key.is_empty() and type_key != "all"

	var filtered: Array[Dictionary] = []
	for item: Dictionary in bank:
		if not allowed_cefrs.is_empty() and not allowed_cefrs.has(str(item.get("cefr", ""))):
			continue
		if filter_by_type and str(item.get("type", "")) != type_key:
			continue
		filtered.append(item)

	if filtered.is_empty():
		for item: Dictionary in bank:
			if filter_by_type and str(item.get("type", "")) != type_key:
				continue
			filtered.append(item)
	if filtered.is_empty():
		filtered = bank.duplicate()

	var recent_set: Dictionary = {}
	for rid: String in recent_ids:
		recent_set[rid] = true

	var review_fresh: Array[Dictionary] = []
	var new_fresh: Array[Dictionary] = []
	var review_recent: Array[Dictionary] = []
	var new_recent: Array[Dictionary] = []

	for item: Dictionary in filtered:
		var id_s := str(item.get("id", ""))
		var m_info: Variant = mastery_map.get(id_s, {})
		var needs_review := false
		if m_info is Dictionary:
			var status := str((m_info as Dictionary).get("status", ""))
			needs_review = (status == "missed") or int((m_info as Dictionary).get("wrong", 0)) > int((m_info as Dictionary).get("correct", 0))
		var is_rec := recent_set.has(id_s)
		if needs_review and not is_rec:
			review_fresh.append(item)
		elif not needs_review and not is_rec:
			new_fresh.append(item)
		elif needs_review:
			review_recent.append(item)
		else:
			new_recent.append(item)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_shuffle_dicts(review_fresh, rng)
	_shuffle_dicts(new_fresh, rng)
	_shuffle_dicts(review_recent, rng)
	_shuffle_dicts(new_recent, rng)

	var ordered: Array[Dictionary] = []
	ordered.append_array(review_fresh)
	ordered.append_array(new_fresh)
	ordered.append_array(review_recent)
	ordered.append_array(new_recent)

	var selected: Array[Dictionary] = []
	for i: int in range(count):
		if ordered.is_empty():
			break
		var src: Dictionary = ordered[i % ordered.size()]
		var global_idx := round_offset + i
		var is_boss := ((global_idx + 1) % 5 == 0) if is_endless else ((i == count - 1) or (count >= 10 and i == 4))
		selected.append(prepare_round_entry(src, is_boss, false, rng))
	return selected


static func prepare_round_entry(
	src: Dictionary,
	is_boss: bool,
	is_repeat_spotlight: bool = false,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var entry: Dictionary = src.duplicate(true)
	entry["game_type"] = "collocations"
	entry["is_boss"] = is_boss and not is_repeat_spotlight
	entry["boss_round"] = bool(entry["is_boss"])
	entry["is_repeat_spotlight"] = is_repeat_spotlight
	if not entry.has("source_id"):
		entry["source_id"] = str(entry.get("id", ""))
	if is_repeat_spotlight:
		entry["sentence"] = str(entry.get("second_example", entry.get("sentence", "")))
		entry["id"] = "%s_rep_%d" % [str(entry.get("source_id", "col")), r.randi_range(100, 999)]
	entry["round_choices"] = build_choices_for_round(entry, bool(entry["is_boss"]), r)
	return entry


static func build_choices_for_round(entry: Dictionary, is_boss: bool, rng: RandomNumberGenerator = null) -> Array[String]:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var target := str(entry.get("word", "")).strip_edges()
	var raw_pool: Variant = entry.get("boss_choices", []) if is_boss else entry.get("choices", [])
	if not (raw_pool is Array) or (raw_pool as Array).is_empty():
		raw_pool = entry.get("choices", [])

	var seen: Dictionary = {}
	var out: Array[String] = []
	if raw_pool is Array:
		for item: Variant in (raw_pool as Array):
			var cs := str(item).strip_edges()
			var low := cs.to_lower()
			if not cs.is_empty() and not seen.has(low):
				seen[low] = true
				out.append(cs)
	if not target.is_empty() and not seen.has(target.to_lower()):
		out.append(target)

	var want_len := 6 if is_boss else 4
	if out.size() > want_len:
		var kept: Array[String] = [target]
		for opt: String in out:
			if opt.to_lower() != target.to_lower() and kept.size() < want_len:
				kept.append(opt)
		out = kept

	for i: int in range(out.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp := out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


static func validate_submission(entry: Dictionary, guess: String) -> Dictionary:
	var canonical := str(entry.get("word", "")).strip_edges()
	var cleaned := guess.strip_edges()
	var ok := (not cleaned.is_empty()) and cleaned.to_lower() == canonical.to_lower()
	return {
		"ok": ok,
		"canonical": canonical,
	}


static func format_filled_sentence(template_sentence: String, target_word: String, highlight_bbcode: bool = false) -> String:
	var replacement := "[color=#6EE7B7][u][b]%s[/b][/u][/color]" % target_word if highlight_bbcode else target_word
	if "______" in template_sentence:
		return template_sentence.replace("______", replacement)
	return "%s (%s)" % [template_sentence, replacement]


static func format_second_example_bbcode(entry: Dictionary) -> String:
	var sec := str(entry.get("second_example", "")).strip_edges()
	var target := str(entry.get("word", "")).strip_edges()
	if sec.is_empty():
		return format_filled_sentence(str(entry.get("sentence", "")), target, true)
	return format_filled_sentence(sec, target, true)


static func _shuffle_dicts(arr: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
