class_name PatternSparkLogic
extends RefCounted
## Accessible procedural musical & shape sequence logic for Pattern Spark (Option 2).

const PAD_DEFS: Array[Dictionary] = [
	{"id": 0, "symbol": "●", "name": "Red", "note": "C4", "sfx": &"pad_0", "color": Color(0.90, 0.28, 0.34), "border": Color(1.0, 0.68, 0.72)},
	{"id": 1, "symbol": "▲", "name": "Blue", "note": "D4", "sfx": &"pad_1", "color": Color(0.20, 0.54, 0.94), "border": Color(0.62, 0.86, 1.0)},
	{"id": 2, "symbol": "■", "name": "Gold", "note": "E4", "sfx": &"pad_2", "color": Color(0.88, 0.62, 0.12), "border": Color(1.0, 0.90, 0.50)},
	{"id": 3, "symbol": "★", "name": "Mint", "note": "G4", "sfx": &"pad_3", "color": Color(0.14, 0.70, 0.50), "border": Color(0.52, 0.96, 0.80)},
	{"id": 4, "symbol": "◆", "name": "Plum", "note": "A4", "sfx": &"pad_4", "color": Color(0.58, 0.34, 0.88), "border": Color(0.84, 0.68, 1.0)},
	{"id": 5, "symbol": "⬢", "name": "Coral", "note": "C5", "sfx": &"pad_5", "color": Color(0.90, 0.44, 0.18), "border": Color(1.0, 0.78, 0.50)},
]


static func get_difficulty_options() -> Array[Dictionary]:
	return [
		{"id": "quick", "label": "Quick (4–6 Steps)"},
		{"id": "challenge", "label": "Challenge (5–8 Steps)"},
	]


static func generate_queue(count: int, difficulty: String, is_endless: bool = false) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var queue: Array[Dictionary] = []
	for i: int in range(maxi(1, count)):
		var is_boss := ((i + 1) % 5 == 0) if is_endless else ((i == count - 1) or (count >= 10 and i == 4))
		queue.append(generate_round(i, difficulty, is_boss, rng))
	return queue


static func generate_round(idx: int, difficulty: String, is_boss: bool, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var is_challenge := (difficulty == "challenge")
	var pad_count := 6 if (is_challenge or idx >= 3 or is_boss) else 4
	var base_len := 5 if is_challenge else 4
	var max_len := 8 if is_challenge else 6
	var seq_len := mini(max_len, base_len + int(idx / 2))

	var seq: Array[int] = []
	for _k: int in range(seq_len):
		var pick := r.randi_range(0, pad_count - 1)
		if seq.size() >= 2 and seq[seq.size() - 1] == pick and seq[seq.size() - 2] == pick:
			pick = (pick + 1) % pad_count
		seq.append(pick)

	var expected := _build_expected(seq, is_boss)
	var exp_str := sequence_to_string(expected)
	var clue_txt := "Watch the glowing sequence, then repeat it %s!" % ("in REVERSE order (Boss 2×)" if is_boss else "in exact ORDER")
	return {
		"id": "ps_%d_%d" % [idx, r.randi_range(100, 999)],
		"word": format_sequence_symbols(expected),
		"expected_csv": exp_str,
		"sequence": seq,
		"pad_count": pad_count,
		"reverse_required": is_boss,
		"watch_step_sec": 0.46 if not is_challenge else 0.38,
		"difficulty": "challenge" if is_challenge else "quick",
		"cefr": "C1" if is_boss else "B1",
		"topic": "Memory",
		"definition": clue_txt,
		"boss_eligible": is_boss,
	}


static func _build_expected(seq: Array[int], reversed: bool) -> Array[int]:
	var out := seq.duplicate()
	if reversed:
		out.reverse()
	return out


static func expected_sequence(entry: Dictionary) -> Array[int]:
	var raw: Variant = entry.get("sequence", [])
	var seq: Array[int] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			seq.append(int(item))
	return _build_expected(seq, bool(entry.get("reverse_required", false)))


static func sequence_to_string(seq: Array[int]) -> String:
	var parts: PackedStringArray = []
	for v: int in seq:
		parts.append(str(v))
	return ",".join(parts)


static func parse_sequence(raw: String) -> Array[int]:
	var out: Array[int] = []
	for seg: String in raw.strip_edges().split(",", false):
		if seg.is_valid_int():
			out.append(seg.to_int())
	return out


static func validate_submission(entry: Dictionary, payload: String) -> Dictionary:
	var expected := expected_sequence(entry)
	var submitted := parse_sequence(payload)
	if submitted.size() != expected.size():
		return {"ok": false, "reason": "Complete all %d steps first!" % expected.size()}
	for i: int in range(expected.size()):
		if submitted[i] != expected[i]:
			return {"ok": false, "reason": "Sequence mismatch at step %d!" % (i + 1)}
	return {"ok": true, "reason": "Perfect sequence!"}


static func format_sequence_symbols(seq: Array[int]) -> String:
	var parts: PackedStringArray = []
	for idx: int in seq:
		if idx >= 0 and idx < PAD_DEFS.size():
			var d: Dictionary = PAD_DEFS[idx]
			parts.append("%s%s" % [str(d["symbol"]), str(d["note"])])
	return " → ".join(parts)
