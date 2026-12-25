class_name PatternSparkLogic
extends RefCounted
## Accessible procedural musical & shape sequence logic for Pattern Spark (Option 2).

const PAD_INK := Color(0.06, 0.08, 0.14)

const PAD_DEFS: Array[Dictionary] = [
	{"id": 0, "symbol": "●", "name": "Red", "note": "C4", "sfx": &"pad_0", "hex": "#FF7082", "color": Color(1.0, 0.44, 0.51), "border": Color(1.0, 0.72, 0.76)},
	{"id": 1, "symbol": "▲", "name": "Blue", "note": "D4", "sfx": &"pad_1", "hex": "#56C2FF", "color": Color(0.34, 0.76, 1.0), "border": Color(0.68, 0.89, 1.0)},
	{"id": 2, "symbol": "■", "name": "Gold", "note": "E4", "sfx": &"pad_2", "hex": "#FFE354", "color": Color(1.0, 0.89, 0.33), "border": Color(1.0, 0.96, 0.68)},
	{"id": 3, "symbol": "★", "name": "Mint", "note": "G4", "sfx": &"pad_3", "hex": "#4CF5B2", "color": Color(0.30, 0.96, 0.70), "border": Color(0.64, 1.0, 0.86)},
	{"id": 4, "symbol": "◆", "name": "Plum", "note": "A4", "sfx": &"pad_4", "hex": "#D694FF", "color": Color(0.84, 0.58, 1.0), "border": Color(0.93, 0.78, 1.0)},
	{"id": 5, "symbol": "⬢", "name": "Coral", "note": "C5", "sfx": &"pad_5", "hex": "#FFA854", "color": Color(1.0, 0.66, 0.33), "border": Color(1.0, 0.83, 0.64)},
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
	# Boss rounds stay in REVERSE order, capped at the minimum step count for the chosen difficulty
	var seq_len := base_len if is_boss else mini(max_len, base_len + int(idx / 2))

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
		"sequence_bbcode": format_sequence_bbcode(expected),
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


static func format_sequence_bbcode(seq: Array[int]) -> String:
	var parts: PackedStringArray = []
	for idx: int in seq:
		if idx >= 0 and idx < PAD_DEFS.size():
			var d: Dictionary = PAD_DEFS[idx]
			parts.append("[color=%s][b]%s%s[/b][/color]" % [str(d.get("hex", "#FFFFFF")), str(d["symbol"]), str(d["note"])])
	return " → ".join(parts)
