class_name GridHuntLogic
extends RefCounted
## Offline dictionary, 4x4 Boggle board solver/generator, and multi-claim rules for SparkGrid 4x4.

const GRID_DICT_PATH := "res://data/grid_words.txt"
const WORDS_JSON_PATH := "res://data/words.json"
const WF_JSON_PATH := "res://data/word_formation.json"
const MIN_WORDS_REQUIRED := 14

# English weighted tile distribution inspired by classic 16-cube Boggle with vowel protection.
const VOWELS := ["A", "E", "I", "O", "U"]
const WEIGHTED_LETTERS := "EEEEEEEEAAAAIIIIOOOOUUURRRRRTTTTTNNNNNSSSSSLLLLLCCCCCDDDDPPPMMMBGHFVYKWJXQZ"

const SCORE_BY_LEN := {3: 40, 4: 70, 5: 110, 6: 160, 7: 220, 8: 280}

static var _loaded := false
static var _word_set: Dictionary = {}
static var _prefix_set: Dictionary = {}


static func get_difficulty_options() -> Array[Dictionary]:
	return [
		{"id": "standard", "label": "Standard 4×4 Board"},
		{"id": "bonus_cell", "label": "2× Gold Tile Board"},
	]


static func ensure_dictionary_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_word_set.clear()
	_prefix_set.clear()

	if FileAccess.file_exists(GRID_DICT_PATH):
		var raw := FileAccess.get_file_as_string(GRID_DICT_PATH)
		for line: String in raw.split("\n", false):
			_register_word(line.strip_edges())

	_merge_json_words(WORDS_JSON_PATH, "words", ["word"])
	_merge_json_words(WF_JSON_PATH, "items", ["word", "stem"])


static func _merge_json_words(path: String, list_key: String, fields: Array[String]) -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	var arr: Variant = (parsed as Dictionary).get(list_key, [])
	if not (arr is Array):
		return
	for item: Variant in (arr as Array):
		if item is Dictionary:
			var d := item as Dictionary
			for f: String in fields:
				_register_word(str(d.get(f, "")))


static func _register_word(raw_w: String) -> void:
	var w := raw_w.strip_edges().to_lower()
	if w.length() < 3 or w.length() > 16:
		return
	for i: int in range(w.length()):
		var c := w.unicode_at(i)
		if c < 97 or c > 122:
			return
	_word_set[w] = true
	for l: int in range(1, w.length() + 1):
		_prefix_set[w.substr(0, l)] = true


static func has_word(word_txt: String) -> bool:
	ensure_dictionary_loaded()
	return _word_set.has(word_txt.strip_edges().to_lower())


static func has_prefix(prefix_txt: String) -> bool:
	ensure_dictionary_loaded()
	return _prefix_set.has(prefix_txt.strip_edges().to_lower())


static func dictionary_size() -> int:
	ensure_dictionary_loaded()
	return _word_set.size()


static func generate_queue(count: int, difficulty: String, is_endless: bool = false) -> Array[Dictionary]:
	ensure_dictionary_loaded()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var queue: Array[Dictionary] = []
	for i: int in range(maxi(1, count)):
		var is_boss := ((i + 1) % 5 == 0) if is_endless else ((i == count - 1) or (count >= 10 and i == 4))
		queue.append(generate_round(i, difficulty, is_boss, rng))
	return queue


static func generate_round(idx: int, difficulty: String, is_boss: bool, rng: RandomNumberGenerator = null) -> Dictionary:
	ensure_dictionary_loaded()
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var grid: Array[String] = []
	var solved: Array[String] = []

	for _attempt: int in range(24):
		var cand := _roll_grid(r)
		var words := solve_board(cand, 60)
		if words.size() >= MIN_WORDS_REQUIRED:
			grid = cand
			solved = words
			break

	if grid.is_empty():
		var fallback_boards: Array[Array] = [
			["S", "T", "A", "R", "P", "L", "E", "N", "C", "O", "I", "D", "B", "A", "G", "S"],
			["T", "R", "E", "E", "P", "L", "A", "Y", "S", "N", "I", "M", "D", "O", "G", "C"],
		]
		grid.assign(fallback_boards[idx % fallback_boards.size()])
		solved = solve_board(grid, 60)

	solved.sort_custom(func(a: String, b: String) -> bool:
		if a.length() != b.length():
			return a.length() > b.length()
		return a < b
	)
	var samples: Array[String] = []
	for k: int in range(mini(8, solved.size())):
		samples.append(solved[k].to_upper())

	var has_bonus := is_boss or (difficulty == "bonus_cell")
	var bonus_idx := r.randi_range(0, 15) if has_bonus else -1
	var top_word := samples[0] if not samples.is_empty() else "STAR"
	return {
		"id": "gh_%d_%d" % [idx, r.randi_range(100, 999)],
		"word": top_word,
		"grid": grid,
		"bonus_idx": bonus_idx,
		"sample_solutions": samples,
		"total_found": solved.size(),
		"difficulty": difficulty,
		"cefr": "C1" if is_boss else "B1",
		"topic": "Word Grid",
		"definition": "Claim unique 3+ letter words along connected tiles!%s" % (" ★ Gold cell = 2× word!" if bonus_idx >= 0 else ""),
		"boss_eligible": is_boss,
	}


static func _roll_grid(rng: RandomNumberGenerator) -> Array[String]:
	var cells: Array[String] = []
	var vowel_count := rng.randi_range(5, 6)
	for _v: int in range(vowel_count):
		cells.append(VOWELS[rng.randi_range(0, VOWELS.size() - 1)])
	while cells.size() < 16:
		var pos := rng.randi_range(0, WEIGHTED_LETTERS.length() - 1)
		cells.append(WEIGHTED_LETTERS.substr(pos, 1))
	for i: int in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := cells[i]
		cells[i] = cells[j]
		cells[j] = tmp
	return cells


static func is_adjacent(idx_a: int, idx_b: int) -> bool:
	if idx_a < 0 or idx_a >= 16 or idx_b < 0 or idx_b >= 16 or idx_a == idx_b:
		return false
	var ra := int(idx_a / 4)
	var ca := idx_a % 4
	var rb := int(idx_b / 4)
	var cb := idx_b % 4
	return absi(ra - rb) <= 1 and absi(ca - cb) <= 1


static func validate_path(grid: Array, path_indices: Array) -> Dictionary:
	ensure_dictionary_loaded()
	if grid.size() != 16:
		return {"ok": false, "word": "", "reason": "Invalid 4×4 board."}
	if path_indices.size() < 3:
		return {"ok": false, "word": "", "reason": "Select at least 3 connected letters."}

	var seen: Dictionary = {}
	var word := ""
	var prev := -1
	for raw_idx: Variant in path_indices:
		var idx := int(raw_idx)
		if idx < 0 or idx >= 16:
			return {"ok": false, "word": "", "reason": "Tile index out of bounds."}
		if seen.has(idx):
			return {"ok": false, "word": "", "reason": "Cannot reuse the same tile twice."}
		if prev != -1 and not is_adjacent(prev, idx):
			return {"ok": false, "word": "", "reason": "Tiles must touch horizontally, vertically, or diagonally."}
		seen[idx] = true
		prev = idx
		word += str(grid[idx]).to_upper()

	if not has_word(word):
		return {"ok": false, "word": word, "reason": "'%s' is not in the SparkGrid dictionary." % word}
	return {"ok": true, "word": word, "reason": "Valid word!"}


static func score_word(word_len: int, hit_bonus_tile: bool) -> int:
	var capped := clampi(word_len, 3, 8)
	var base := int(SCORE_BY_LEN.get(capped, 40))
	return base * 2 if hit_bonus_tile else base


static func path_hits_bonus(path_indices: Array, bonus_idx: int) -> bool:
	if bonus_idx < 0:
		return false
	for idx: Variant in path_indices:
		if int(idx) == bonus_idx:
			return true
	return false


static func parse_path_csv(raw: String) -> Array[int]:
	var out: Array[int] = []
	for seg: String in raw.strip_edges().split(",", false):
		if seg.is_valid_int():
			out.append(seg.to_int())
	return out


static func path_to_csv(path_indices: Array) -> String:
	var parts: PackedStringArray = []
	for idx: Variant in path_indices:
		parts.append(str(int(idx)))
	return ",".join(parts)


static func solve_board(grid: Array, max_words: int = 80) -> Array[String]:
	ensure_dictionary_loaded()
	if grid.size() != 16:
		return []
	var lower_cells: Array[String] = []
	for c: Variant in grid:
		lower_cells.append(str(c).to_lower())
	var found: Dictionary = {}
	for start_idx: int in range(16):
		if found.size() >= max_words:
			break
		_dfs_board(lower_cells, start_idx, 1 << start_idx, lower_cells[start_idx], found, max_words)
	var result: Array[String] = []
	for w: Variant in found.keys():
		result.append(str(w))
	return result


static func _dfs_board(cells: Array[String], idx: int, mask: int, prefix: String, found: Dictionary, max_words: int) -> void:
	if found.size() >= max_words or not _prefix_set.has(prefix):
		return
	if prefix.length() >= 3 and _word_set.has(prefix):
		found[prefix] = true
	if prefix.length() >= 8:
		return
	var r := int(idx / 4)
	var c := idx % 4
	for dr: int in range(-1, 2):
		for dc: int in range(-1, 2):
			if dr == 0 and dc == 0:
				continue
			var nr := r + dr
			var nc := c + dc
			if nr < 0 or nr >= 4 or nc < 0 or nc >= 4:
				continue
			var nidx := nr * 4 + nc
			if (mask & (1 << nidx)) != 0:
				continue
			_dfs_board(cells, nidx, mask | (1 << nidx), prefix + cells[nidx], found, max_words)
