class_name MathForgeLogic
extends RefCounted
## Solver, generator, and safe exact integer evaluator for Math Forge (Classic 24 & Countdown).

const CLASSIC_24_TARGET := 24
const COUNTDOWN_CLOSEST_TOLERANCE := 10
const LARGE_TILES: Array[int] = [25, 50, 75, 100]


static func get_difficulty_options() -> Array[Dictionary]:
	return [
		{"id": "classic_24", "label": "Classic 24 (1–9)"},
		{"id": "countdown_junior", "label": "Countdown Junior (10–99)"},
		{"id": "countdown_pro", "label": "Countdown Pro (100–999)"},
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
	var tier := difficulty if difficulty in ["classic_24", "countdown_junior", "countdown_pro"] else "countdown_junior"
	var min_tiles := 3 if is_boss else 2
	var allow_square := is_boss

	if tier == "classic_24":
		return _generate_classic_24_round(idx, is_boss, allow_square, r)
	return _generate_countdown_round(idx, tier, is_boss, min_tiles, allow_square, r)


static func _generate_classic_24_round(idx: int, is_boss: bool, allow_square: bool, rng: RandomNumberGenerator) -> Dictionary:
	var min_tiles := 3 if is_boss else 2
	var max_n := 12 if is_boss else 9
	var picked_nums: Array[int] = []
	var sol := ""
	for _attempt: int in range(60):
		var cand: Array[int] = []
		for _j: int in range(4):
			cand.append(rng.randi_range(1, max_n))
		var found := find_solution(cand, CLASSIC_24_TARGET, allow_square, min_tiles)
		if not found.is_empty():
			picked_nums = cand
			sol = found
			break
	if picked_nums.is_empty():
		var fallbacks: Array[Array] = [
			[2, 3, 4, 6],
			[1, 3, 6, 8],
			[2, 4, 5, 7],
			[3, 4, 5, 9],
		]
		picked_nums.assign(fallbacks[idx % fallbacks.size()])
		sol = find_solution(picked_nums, CLASSIC_24_TARGET, allow_square, min_tiles)
	return {
		"id": "mf_24_%d_%d" % [idx, rng.randi_range(100, 999)],
		"word": str(CLASSIC_24_TARGET),
		"target": CLASSIC_24_TARGET,
		"numbers": picked_nums,
		"solution": sol,
		"difficulty": "classic_24",
		"allow_closest": false,
		"allow_square": allow_square,
		"min_tiles": min_tiles,
		"cefr": "C1" if is_boss else "B1",
		"topic": "Math 24",
		"definition": "Combine the tiles to make exactly 24%s." % (" (Boss: use >=3 tiles!)" if is_boss else ""),
		"boss_eligible": is_boss,
	}


static func _generate_countdown_round(idx: int, tier: String, is_boss: bool, min_tiles: int, allow_square: bool, rng: RandomNumberGenerator) -> Dictionary:
	var lo := 10 if tier == "countdown_junior" else 100
	var hi := 99 if tier == "countdown_junior" else 999
	var large_cnt := 1 if tier == "countdown_junior" else (2 if is_boss or rng.randf() < 0.6 else 1)

	for _attempt: int in range(50):
		var large_pool := LARGE_TILES.duplicate()
		_shuffle_ints(large_pool, rng)
		var nums: Array[int] = []
		for i: int in range(large_cnt):
			nums.append(int(large_pool[i]))
		while nums.size() < 5:
			nums.append(rng.randi_range(1, 10))
		_shuffle_ints(nums, rng)

		var synth := _synthesize_countdown_target(nums, lo, hi, min_tiles, allow_square, rng)
		if not synth.is_empty():
			var tgt := int(synth["target"])
			return {
				"id": "mf_cd_%d_%d" % [idx, rng.randi_range(100, 999)],
				"word": str(tgt),
				"target": tgt,
				"numbers": nums,
				"solution": str(synth["expr"]),
				"difficulty": tier,
				"allow_closest": true,
				"allow_square": allow_square,
				"min_tiles": min_tiles,
				"cefr": "C2" if tier == "countdown_pro" else "B2",
				"topic": "Countdown",
				"definition": "Reach %d (or within ±%d on timeout)%s." % [tgt, COUNTDOWN_CLOSEST_TOLERANCE, " — Boss: use >=3 tiles!" if is_boss else ""],
				"boss_eligible": is_boss,
			}

	var fallback_nums: Array[int] = [25, 4, 8, 3, 2]
	var fallback_tgt := 76 if tier == "countdown_junior" else 312
	var fallback_sol := "25 * 3 + 4 - 3" if tier == "countdown_junior" else "(25 + 4 + 2) * (8 + 2)"
	var exact_sol := find_solution(fallback_nums, fallback_tgt, allow_square, min_tiles)
	if exact_sol.is_empty():
		fallback_tgt = 206 if tier == "countdown_pro" else 64
		exact_sol = find_solution(fallback_nums, fallback_tgt, allow_square, min_tiles)
	return {
		"id": "mf_cd_fb_%d" % idx,
		"word": str(fallback_tgt),
		"target": fallback_tgt,
		"numbers": fallback_nums,
		"solution": exact_sol if not exact_sol.is_empty() else fallback_sol,
		"difficulty": tier,
		"allow_closest": true,
		"allow_square": allow_square,
		"min_tiles": min_tiles,
		"cefr": "C2" if tier == "countdown_pro" else "B2",
		"topic": "Countdown",
		"definition": "Reach %d (or within ±%d on timeout)." % [fallback_tgt, COUNTDOWN_CLOSEST_TOLERANCE],
		"boss_eligible": is_boss,
	}


static func _synthesize_countdown_target(nums: Array[int], lo: int, hi: int, min_tiles: int, allow_square: bool, rng: RandomNumberGenerator) -> Dictionary:
	var work: Array[Dictionary] = []
	for v: int in nums:
		work.append({"val": v, "expr": str(v), "used": 1})
	var best: Dictionary = {}
	var steps := rng.randi_range(maxi(min_tiles - 1, 2), nums.size() - 1)
	for _s: int in range(steps):
		if work.size() < 2:
			break
		var i := rng.randi_range(0, work.size() - 1)
		var j := rng.randi_range(0, work.size() - 1)
		while j == i:
			j = rng.randi_range(0, work.size() - 1)
		var a: Dictionary = work[i]
		var b: Dictionary = work[j]
		var pairs := _combine_pair(a, b)
		if allow_square and rng.randf() < 0.25 and abs(int(a["val"])) <= 25:
			var av := int(a["val"])
			pairs.append({"val": av * av, "expr": "(%s)^2" % str(a["expr"]), "used": int(a["used"]), "unary": true})
		if pairs.is_empty():
			continue
		var pick: Dictionary = pairs[rng.randi_range(0, pairs.size() - 1)]
		var pv := int(pick["val"])
		if pv < 0 or pv > 5000:
			continue
		if bool(pick.get("unary", false)):
			work[i] = {"val": pv, "expr": str(pick["expr"]), "used": int(pick["used"])}
		else:
			var hi_idx := maxi(i, j)
			var lo_idx := mini(i, j)
			work.remove_at(hi_idx)
			work.remove_at(lo_idx)
			work.append(pick)
		if pv >= lo and pv <= hi and int(pick["used"]) >= min_tiles:
			best = {"target": pv, "expr": str(pick["expr"])}
	return best


static func find_solution(nums: Array[int], target: int, allow_square: bool = false, min_tiles: int = 1) -> String:
	var init_items: Array[Dictionary] = []
	for v: int in nums:
		init_items.append({"val": v, "expr": str(v), "used": 1})
	return _dfs_solve(init_items, target, allow_square, min_tiles)


static func _dfs_solve(items: Array[Dictionary], target: int, allow_square: bool, min_tiles: int) -> String:
	for item: Dictionary in items:
		if int(item["val"]) == target and int(item["used"]) >= min_tiles:
			return str(item["expr"])
	if items.size() < 2 and not allow_square:
		return ""

	if allow_square:
		for i: int in range(items.size()):
			var v := int(items[i]["val"])
			if v > 1 and v <= 30:
				var sq_items := items.duplicate()
				sq_items[i] = {"val": v * v, "expr": "(%s)^2" % str(items[i]["expr"]), "used": int(items[i]["used"])}
				var sq_res := _dfs_solve(sq_items, target, false, min_tiles)
				if not sq_res.is_empty():
					return sq_res

	for i: int in range(items.size()):
		for j: int in range(i + 1, items.size()):
			var rest: Array[Dictionary] = []
			for k: int in range(items.size()):
				if k != i and k != j:
					rest.append(items[k])
			for comb: Dictionary in _combine_pair(items[i], items[j]):
				var cv := int(comb["val"])
				if cv < -10000 or cv > 20000:
					continue
				if cv == target and int(comb["used"]) >= min_tiles:
					return str(comb["expr"])
				var nxt := rest.duplicate()
				nxt.append(comb)
				var ans := _dfs_solve(nxt, target, false, min_tiles)
				if not ans.is_empty():
					return ans
	return ""


static func _combine_pair(a: Dictionary, b: Dictionary) -> Array[Dictionary]:
	var av := int(a["val"])
	var bv := int(b["val"])
	var ae := str(a["expr"])
	var be := str(b["expr"])
	var used := int(a["used"]) + int(b["used"])
	var out: Array[Dictionary] = [
		{"val": av + bv, "expr": "(%s + %s)" % [ae, be], "used": used},
		{"val": av * bv, "expr": "(%s * %s)" % [ae, be], "used": used},
	]
	if av >= bv:
		out.append({"val": av - bv, "expr": "(%s - %s)" % [ae, be], "used": used})
	else:
		out.append({"val": bv - av, "expr": "(%s - %s)" % [be, ae], "used": used})
	if bv != 0 and av % bv == 0:
		out.append({"val": av / bv, "expr": "(%s / %s)" % [ae, be], "used": used})
	if av != 0 and bv % av == 0 and av != bv:
		out.append({"val": bv / av, "expr": "(%s / %s)" % [be, ae], "used": used})
	return out


static func evaluate_expression(expr_text: String, available_nums: Array, allow_square: bool = false) -> Dictionary:
	var tokens := _tokenize(expr_text)
	if tokens.has("ERROR"):
		return {"ok": false, "value": 0, "used_count": 0, "error": str(tokens[1])}
	if tokens.is_empty():
		return {"ok": false, "value": 0, "used_count": 0, "error": "Build an expression first!"}

	# Strict multiset ownership check: every integer literal used must come from available_nums
	var avail_counts: Dictionary = {}
	for n: Variant in available_nums:
		var ni := int(n)
		avail_counts[ni] = int(avail_counts.get(ni, 0)) + 1

	var used_count := 0
	for tok: Dictionary in tokens:
		var kind := str(tok["kind"])
		if kind == "sq" and not allow_square:
			return {"ok": false, "value": 0, "used_count": 0, "error": "^2 is only enabled in Boss rounds."}
		if kind == "num":
			var val := int(tok["val"])
			var rem := int(avail_counts.get(val, 0))
			if rem <= 0:
				return {"ok": false, "value": 0, "used_count": 0, "error": "Tile %d is not available or already used." % val}
			avail_counts[val] = rem - 1
			used_count += 1

	var parser := {"tokens": tokens, "pos": 0, "error": ""}
	var val := _parse_add_sub(parser)
	if not str(parser["error"]).is_empty():
		return {"ok": false, "value": 0, "used_count": used_count, "error": str(parser["error"])}
	if int(parser["pos"]) != tokens.size():
		return {"ok": false, "value": 0, "used_count": used_count, "error": "Invalid syntax near token #%d." % (int(parser["pos"]) + 1)}

	return {"ok": true, "value": val, "used_count": used_count, "error": ""}


static func validate_submission(entry: Dictionary, expr_text: String) -> Dictionary:
	var avail: Variant = entry.get("numbers", [])
	var nums: Array = avail if avail is Array else []
	var allow_square := bool(entry.get("allow_square", false))
	var min_tiles := int(entry.get("min_tiles", 1))
	var target := int(entry.get("target", 24))
	var res := evaluate_expression(expr_text, nums, allow_square)
	if not bool(res["ok"]):
		return {"ok": false, "reason": str(res["error"]), "value": 0}
	if int(res["used_count"]) < min_tiles:
		return {"ok": false, "reason": "Boss round requires at least %d number tiles!" % min_tiles, "value": int(res["value"])}
	if int(res["value"]) != target:
		return {"ok": false, "reason": "Evaluates to %d (target is %d)." % [int(res["value"]), target], "value": int(res["value"])}
	return {"ok": true, "reason": "Exact match!", "value": target}


static func score_closest_timeout(entry: Dictionary, expr_text: String, is_boss: bool) -> Dictionary:
	if not bool(entry.get("allow_closest", false)) or expr_text.strip_edges().is_empty():
		return {"ok": false, "points": 0, "value": 0, "diff": 9999}
	var avail: Variant = entry.get("numbers", [])
	var nums: Array = avail if avail is Array else []
	var allow_square := bool(entry.get("allow_square", false))
	var min_tiles := int(entry.get("min_tiles", 1))
	var target := int(entry.get("target", 24))
	var res := evaluate_expression(expr_text, nums, allow_square)
	if not bool(res["ok"]) or int(res["used_count"]) < min_tiles:
		return {"ok": false, "points": 0, "value": 0, "diff": 9999}
	var val := int(res["value"])
	var diff := absi(val - target)
	if diff > COUNTDOWN_CLOSEST_TOLERANCE:
		return {"ok": false, "points": 0, "value": val, "diff": diff}
	var base := 120.0 if str(entry.get("difficulty", "")) == "countdown_pro" else 80.0
	var raw_pts := maxi(25, roundi(base * (1.0 - float(diff) / 12.0)))
	if is_boss:
		raw_pts *= 2
	return {"ok": true, "points": raw_pts, "value": val, "diff": diff}


static func get_first_step_hint(entry: Dictionary) -> String:
	var sol := str(entry.get("solution", "")).strip_edges()
	var nums: Variant = entry.get("numbers", [])
	if sol.is_empty():
		return "Try multiplying the largest tile first."
	var tokens := _tokenize(sol)
	var clean_parts: Array[String] = []
	for i: int in range(mini(5, tokens.size())):
		clean_parts.append(str(tokens[i].get("raw", "")))
	var snippet := " ".join(clean_parts)
	if nums is Array and (nums as Array).size() > 0:
		return "Hint starter: %s ..." % snippet
	return "Hint starter: %s ..." % snippet


static func _tokenize(raw_text: String) -> Array:
	var s := raw_text.replace("×", "*").replace("÷", "/").replace("−", "-")
	var out: Array = []
	var i := 0
	var n := s.length()
	while i < n:
		var ch := s.substr(i, 1)
		if ch == " " or ch == "\t" or ch == "\n":
			i += 1
			continue
		if ch >= "0" and ch <= "9":
			var start := i
			while i < n and s.substr(i, 1) >= "0" and s.substr(i, 1) <= "9":
				i += 1
			var num_str := s.substr(start, i - start)
			out.append({"kind": "num", "val": num_str.to_int(), "raw": num_str})
			continue
		if ch == "^":
			if i + 1 < n and s.substr(i + 1, 1) == "2":
				out.append({"kind": "sq", "raw": "^2"})
				i += 2
				continue
			return ["ERROR", "Only ^2 square power is supported."]
		if ch in ["+", "-", "*", "/"]:
			out.append({"kind": "op", "val": ch, "raw": ch})
			i += 1
			continue
		if ch == "(":
			out.append({"kind": "lparen", "raw": "("})
			i += 1
			continue
		if ch == ")":
			out.append({"kind": "rparen", "raw": ")"})
			i += 1
			continue
		return ["ERROR", "Unexpected symbol '%s'." % ch]
	return out


static func _parse_add_sub(p: Dictionary) -> int:
	var left := _parse_mul_div(p)
	var tokens: Array = p["tokens"]
	while str(p["error"]).is_empty() and int(p["pos"]) < tokens.size():
		var tok: Dictionary = tokens[int(p["pos"])]
		if str(tok["kind"]) == "op" and str(tok["val"]) in ["+", "-"]:
			p["pos"] = int(p["pos"]) + 1
			var right := _parse_mul_div(p)
			left = left + right if str(tok["val"]) == "+" else left - right
		else:
			break
	return left


static func _parse_mul_div(p: Dictionary) -> int:
	var left := _parse_postfix(p)
	var tokens: Array = p["tokens"]
	while str(p["error"]).is_empty() and int(p["pos"]) < tokens.size():
		var tok: Dictionary = tokens[int(p["pos"])]
		if str(tok["kind"]) == "op" and str(tok["val"]) in ["*", "/"]:
			p["pos"] = int(p["pos"]) + 1
			var right := _parse_postfix(p)
			if not str(p["error"]).is_empty():
				return 0
			if str(tok["val"]) == "*":
				left = left * right
			else:
				if right == 0:
					p["error"] = "Cannot divide by zero."
					return 0
				if left % right != 0:
					p["error"] = "%d / %d is not a whole number." % [left, right]
					return 0
				left = left / right
		else:
			break
	return left


static func _parse_postfix(p: Dictionary) -> int:
	var val := _parse_primary(p)
	var tokens: Array = p["tokens"]
	while str(p["error"]).is_empty() and int(p["pos"]) < tokens.size():
		var tok: Dictionary = tokens[int(p["pos"])]
		if str(tok["kind"]) == "sq":
			p["pos"] = int(p["pos"]) + 1
			if absi(val) > 10000:
				p["error"] = "Number too large to square."
				return 0
			val = val * val
		else:
			break
	return val


static func _parse_primary(p: Dictionary) -> int:
	var tokens: Array = p["tokens"]
	var pos := int(p["pos"])
	if pos >= tokens.size():
		p["error"] = "Expression is incomplete."
		return 0
	var tok: Dictionary = tokens[pos]
	var kind := str(tok["kind"])
	if kind == "num":
		p["pos"] = pos + 1
		return int(tok["val"])
	if kind == "lparen":
		p["pos"] = pos + 1
		var inner := _parse_add_sub(p)
		if not str(p["error"]).is_empty():
			return 0
		var next_pos := int(p["pos"])
		if next_pos >= tokens.size() or str(tokens[next_pos]["kind"]) != "rparen":
			p["error"] = "Missing closing parenthesis ')'."
			return 0
		p["pos"] = next_pos + 1
		return inner
	p["error"] = "Expected number or '(' before '%s'." % str(tok.get("raw", ""))
	return 0


static func _shuffle_ints(arr: Array[int], rng: RandomNumberGenerator) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
