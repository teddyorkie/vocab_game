class_name WordStackLogic
extends RefCounted
## Pure deterministic core engine for WordStack Arena: bare-anchor collocation
## decomposition, single-valid-partner Smart Word Bank, Power/Boss block rhythm,
## shared match-outcome rules, leader auto-targeting, tie-breaking, and AI profiles.

const MAX_STACK_ROWS := 8
const BANK_SIZE := 6
const BASE_DROP_SEC := 5.0
const MIN_DROP_SEC := 3.5
const LOCKOUT_SEC := 1.5
const POWER_EVERY := 6
const BOSS_OFFSET := 3 # 9, 15, 21... (never collides with 6, 12, 18...)
const SLOW_MO_FACTOR := 0.50
const SURVIVAL_MAX_SPEED := 1.4
const SURVIVAL_HEARTS := 3
const SURVIVAL_RECOVER_CLEAR := 4
const GARBAGE_MIN_WARNING_SEC := 1.8
const STREAK_GARBAGE_AT := 3
const MAX_REMEDIATION_CARDS := 5
const REMEDIATION_COOLDOWN_SEC := 3.0
const DEFAULT_DECK_SIZE := 64

const KIND_COL := "col"
const KIND_BOSS := "boss"
const KIND_POWER_WF := "power_wf"
const KIND_POWER_ANA := "power_ana"

const ACT_MATCH := "ws_match"
const ACT_MISS := "ws_miss"
const ACT_LANDED := "ws_landed"
const ACT_KO := "ws_ko"
const ACT_AI_SYNC := "ws_ai_sync"
const DROPPED_CHOICE_SENTINEL := "(dropped)"

const SPEED_TIERS := {
	"chill": 6.5,
	"standard": 5.0,
	"turbo": 4.0,
}

const AI_PROFILES := {
	"ai_easy": {"name": "Bot Sam", "interval": 4.8, "accuracy": 0.80},
	"ai_normal": {"name": "Bot Alex", "interval": 3.6, "accuracy": 0.88},
	"ai_pro": {"name": "Bot Maya", "interval": 2.7, "accuracy": 0.94},
}


static func is_power_kind(kind: String) -> bool:
	return kind == KIND_POWER_WF or kind == KIND_POWER_ANA


static func is_power_block(block: Dictionary) -> bool:
	return is_power_kind(str(block.get("kind", KIND_COL)))


static func compute_match_outcome(block_kind: String, next_streak: int, pending_garbage: int) -> Dictionary:
	var is_power := is_power_kind(block_kind)
	var is_boss := (block_kind == KIND_BOSS)
	var pts := 220 if is_power else ((100 + mini(next_streak, 5) * 20) * (2 if is_boss else 1))
	var rows_cleared := 2 if is_power else (1 if is_boss else 0)
	var garbage_only_clear := is_boss
	var cancel_power := 2 if is_power else 1
	var canceled := mini(maxi(0, pending_garbage), cancel_power)
	var outgoing := 2 if is_power else (1 if (next_streak >= STREAK_GARBAGE_AT and (next_streak % STREAK_GARBAGE_AT == 0)) else 0)
	return {
		"points": pts,
		"rows_cleared": rows_cleared,
		"garbage_only_clear": garbage_only_clear,
		"canceled": canceled,
		"outgoing": outgoing,
	}


static func get_speed_tier_drop_sec(speed_id: String) -> float:
	if SPEED_TIERS.has(speed_id):
		return float(SPEED_TIERS[speed_id])
	return BASE_DROP_SEC


static func get_ai_profile(diff_id: String) -> Dictionary:
	if AI_PROFILES.has(diff_id):
		return (AI_PROFILES[diff_id] as Dictionary).duplicate(true)
	return (AI_PROFILES["ai_normal"] as Dictionary).duplicate(true)


static func is_power_slot(one_based_index: int) -> bool:
	return one_based_index > 0 and (one_based_index % POWER_EVERY == 0)


static func is_boss_slot(one_based_index: int) -> bool:
	return one_based_index >= (POWER_EVERY + BOSS_OFFSET) and ((one_based_index - BOSS_OFFSET) % POWER_EVERY == 0)


static func decompose_entry(entry: Dictionary) -> Dictionary:
	var target := str(entry.get("word", "")).strip_edges()
	var phrase := str(entry.get("phrase", "")).strip_edges()
	var anchor := phrase
	if not target.is_empty() and not phrase.is_empty():
		var tokens := phrase.split(" ", false)
		var low_target := target.to_lower()
		var found_idx := -1
		for i: int in range(tokens.size()):
			if tokens[i].to_lower() == low_target:
				found_idx = i
				break
		if found_idx >= 0:
			var parts: PackedStringArray = []
			for i: int in range(tokens.size()):
				parts.append("___" if i == found_idx else tokens[i])
			anchor = " ".join(parts)
		else:
			anchor = "___ %s" % phrase
	var out := entry.duplicate(true)
	out["word"] = target
	out["anchor"] = anchor
	out["anchor_key"] = anchor.to_lower()
	return out


static func build_anchor_index(collocations: Array[Dictionary]) -> Dictionary:
	var index: Dictionary = {}
	for raw: Dictionary in collocations:
		var d := decompose_entry(raw)
		var akey := str(d.get("anchor_key", "")).strip_edges()
		if akey.is_empty():
			continue
		var list_v: Variant = index.get(akey, [])
		var list: Array[String] = []
		if list_v is Array:
			for x: Variant in (list_v as Array):
				var sx := str(x).strip_edges().to_lower()
				if not sx.is_empty() and not list.has(sx):
					list.append(sx)
		var w := str(d.get("word", "")).strip_edges().to_lower()
		if not w.is_empty() and not list.has(w):
			list.append(w)
		var alts_v: Variant = d.get("alt_answers", [])
		if alts_v is Array:
			for av: Variant in (alts_v as Array):
				var sa := str(av).strip_edges().to_lower()
				if not sa.is_empty() and not list.has(sa):
					list.append(sa)
		index[akey] = list
	return index


static func get_valid_words_for_block(block: Dictionary, anchor_index: Dictionary) -> Array[String]:
	if is_power_block(block):
		var w := str(block.get("word", "")).strip_edges().to_lower()
		return [w] if not w.is_empty() else []
	var akey := str(block.get("anchor_key", str(block.get("anchor", "")).to_lower())).strip_edges()
	var out: Array[String] = []
	if anchor_index.has(akey) and anchor_index[akey] is Array:
		for item: Variant in (anchor_index[akey] as Array):
			var s := str(item).strip_edges().to_lower()
			if not s.is_empty() and not out.has(s):
				out.append(s)
	var canonical := str(block.get("word", "")).strip_edges().to_lower()
	if not canonical.is_empty() and not out.has(canonical):
		out.append(canonical)
	var alts_v: Variant = block.get("alt_answers", [])
	if alts_v is Array:
		for av: Variant in (alts_v as Array):
			var sa := str(av).strip_edges().to_lower()
			if not sa.is_empty() and not out.has(sa):
				out.append(sa)
	return out


static func collect_all_targets(collocations: Array[Dictionary]) -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for c: Dictionary in collocations:
		var w := str(c.get("word", "")).strip_edges()
		var low := w.to_lower()
		if not low.is_empty() and not seen.has(low):
			seen[low] = true
			out.append(w)
	return out


static func enforce_smart_bank(
	bank_in: Array[String],
	ages_in: Array[int],
	age_tick_in: int,
	block: Dictionary,
	anchor_index: Dictionary,
	all_targets: Array[String],
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()

	var bank: Array[String] = []
	var ages: Array[int] = []
	for i: int in range(BANK_SIZE):
		bank.append(bank_in[i] if i < bank_in.size() else "")
		ages.append(ages_in[i] if i < ages_in.size() else 0)
	var age_tick := age_tick_in

	if is_power_block(block):
		return {"bank": bank, "ages": ages, "age_tick": age_tick, "valid_count": 0}

	var valid_list := get_valid_words_for_block(block, anchor_index)
	var valid_set: Dictionary = {}
	for vw: String in valid_list:
		valid_set[vw] = true

	var pref_choices: Array[String] = []
	var raw_choices: Variant = block.get("choices", [])
	if raw_choices is Array:
		for cv: Variant in (raw_choices as Array):
			pref_choices.append(str(cv).strip_edges())

	var prev_empty_slots: Array[int] = []
	for i: int in range(BANK_SIZE):
		if bank[i].strip_edges().is_empty():
			prev_empty_slots.append(i)

	var mutated := false

	# Remove duplicates (keep newest slot)
	var seen_slot: Dictionary = {}
	for i: int in range(BANK_SIZE):
		var low := bank[i].strip_edges().to_lower()
		if low.is_empty():
			continue
		if seen_slot.has(low):
			var prev_i := int(seen_slot[low])
			if ages[i] >= ages[prev_i]:
				bank[prev_i] = ""
				seen_slot[low] = i
			else:
				bank[i] = ""
			mutated = true
		else:
			seen_slot[low] = i

	var valid_indices: Array[int] = []
	for i: int in range(BANK_SIZE):
		var low := bank[i].strip_edges().to_lower()
		if not low.is_empty() and valid_set.has(low):
			valid_indices.append(i)

	# HARD INVARIANT: keep AT MOST 1 valid partner (replace extras with non-matching distractors)
	if valid_indices.size() > 1:
		for k: int in range(1, valid_indices.size()):
			var idx := valid_indices[k]
			var used := _used_lower_set(bank)
			bank[idx] = _pick_distractor(valid_set, used, pref_choices, all_targets, r)
			age_tick += 1
			ages[idx] = age_tick
		valid_indices = [valid_indices[0]]
		mutated = true

	# Ensure EXACTLY 1 valid partner exists in the bank
	if valid_indices.is_empty():
		var target_idx := -1
		for i: int in range(BANK_SIZE):
			if bank[i].strip_edges().is_empty():
				target_idx = i
				break
		if target_idx == -1:
			target_idx = 0
			for i: int in range(1, BANK_SIZE):
				if ages[i] < ages[target_idx]:
					target_idx = i
		bank[target_idx] = str(block.get("word", "")).strip_edges()
		age_tick += 1
		ages[target_idx] = age_tick
		mutated = true

	# Fill any remaining empty slots with non-valid unique distractors
	for i: int in range(BANK_SIZE):
		if bank[i].strip_edges().is_empty():
			var used := _used_lower_set(bank)
			bank[i] = _pick_distractor(valid_set, used, pref_choices, all_targets, r)
			age_tick += 1
			ages[i] = age_tick
			mutated = true

	# Mix up all 6 choices (keeping ages paired) whenever words are added/refilled
	if mutated:
		_shuffle_bank_with_ages(bank, ages, r)
		if prev_empty_slots.size() == 1:
			var cleared_slot := prev_empty_slots[0]
			var cur_valid := -1
			for i: int in range(BANK_SIZE):
				if valid_set.has(bank[i].strip_edges().to_lower()):
					cur_valid = i
					break
			if cur_valid == cleared_slot:
				var swap_idx := (cleared_slot + r.randi_range(1, BANK_SIZE - 1)) % BANK_SIZE
				_swap_bank_slots(bank, ages, cur_valid, swap_idx)

	var final_valid := 0
	for w: String in bank:
		if valid_set.has(w.strip_edges().to_lower()):
			final_valid += 1
	return {"bank": bank, "ages": ages, "age_tick": age_tick, "valid_count": final_valid}


static func _swap_bank_slots(bank: Array[String], ages: Array[int], i: int, j: int) -> void:
	if i == j:
		return
	var tmp_w := bank[i]
	var tmp_a := ages[i]
	bank[i] = bank[j]
	ages[i] = ages[j]
	bank[j] = tmp_w
	ages[j] = tmp_a


static func _shuffle_bank_with_ages(bank: Array[String], ages: Array[int], rng: RandomNumberGenerator) -> void:
	for i: int in range(bank.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		_swap_bank_slots(bank, ages, i, j)


static func _used_lower_set(bank: Array[String]) -> Dictionary:
	var s: Dictionary = {}
	for w: String in bank:
		var low := w.strip_edges().to_lower()
		if not low.is_empty():
			s[low] = true
	return s


static func _pick_distractor(
	forbidden: Dictionary,
	used: Dictionary,
	prefer_choices: Array[String],
	all_targets: Array[String],
	rng: RandomNumberGenerator
) -> String:
	var pref_copy := prefer_choices.duplicate()
	_shuffle_array(pref_copy, rng)
	for cand: String in pref_copy:
		var low := cand.strip_edges().to_lower()
		if not low.is_empty() and not forbidden.has(low) and not used.has(low):
			return cand.strip_edges()
	var pool := all_targets.duplicate()
	_shuffle_array(pool, rng)
	for cand: String in pool:
		var low := cand.strip_edges().to_lower()
		if not low.is_empty() and not forbidden.has(low) and not used.has(low):
			return cand.strip_edges()
	for fallback: String in ["brief", "quiet", "plain", "eager", "clear", "solid", "steady"]:
		if not forbidden.has(fallback) and not used.has(fallback):
			return fallback
	return "extra"


static func _parse_allowed_cefrs(cefr_filter: Variant) -> Dictionary:
	var allowed: Dictionary = {}
	if cefr_filter is Array:
		for c: Variant in (cefr_filter as Array):
			var cs := str(c).strip_edges()
			if cs == "All" or cs == "All Levels":
				allowed.clear()
				break
			if not cs.is_empty():
				allowed[cs] = true
	elif cefr_filter is String:
		var cs := str(cefr_filter).strip_edges()
		if cs != "All" and cs != "All Levels" and not cs.is_empty():
			allowed[cs] = true
	return allowed


static func is_a2_only_filter(cefr_filter: Variant) -> bool:
	var allowed := _parse_allowed_cefrs(cefr_filter)
	return allowed.size() == 1 and allowed.has("A2")


static func _expand_anagram_cefrs(allowed_cefrs: Dictionary) -> Dictionary:
	if allowed_cefrs.is_empty():
		return {}
	var expanded := allowed_cefrs.duplicate()
	if allowed_cefrs.has("A2"):
		expanded["A1"] = true
	if allowed_cefrs.has("C2"):
		expanded["C1"] = true
	return expanded


static func _filter_pool_with_fallback(
	raw_items: Array[Dictionary],
	allowed_cefrs: Dictionary,
	validator: Callable
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in raw_items:
		if not allowed_cefrs.is_empty() and not allowed_cefrs.has(str(item.get("cefr", ""))):
			continue
		if validator.is_valid() and not bool(validator.call(item)):
			continue
		out.append(item.duplicate(true))
	if out.is_empty() and not allowed_cefrs.is_empty():
		for item: Dictionary in raw_items:
			if validator.is_valid() and not bool(validator.call(item)):
				continue
			out.append(item.duplicate(true))
	return out


static func build_deck(
	count: int,
	collocations: Array[Dictionary],
	wf_bank: Array[Dictionary],
	anagram_bank: Array[Dictionary],
	cefr_filter: Variant = "All",
	seed_val: int = 0
) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var allowed_cefrs := _parse_allowed_cefrs(cefr_filter)

	var raw_cols: Array[Dictionary] = []
	for raw: Dictionary in collocations:
		raw_cols.append(decompose_entry(raw))
	var col_pool := _filter_pool_with_fallback(raw_cols, allowed_cefrs, Callable())
	var boss_pool := _filter_pool_with_fallback(raw_cols, {"B2": true, "C1": true}, Callable())
	if boss_pool.is_empty():
		boss_pool = col_pool.duplicate()

	var wf_pool: Array[Dictionary] = []
	var a2_only := is_a2_only_filter(cefr_filter)
	if not a2_only:
		wf_pool = _filter_pool_with_fallback(wf_bank, allowed_cefrs, func(it: Dictionary) -> bool:
			var ch_v: Variant = it.get("choices", [])
			return ch_v is Array and (ch_v as Array).size() == 4
		)

	var ana_cefrs := _expand_anagram_cefrs(allowed_cefrs)
	var ana_pool := _filter_pool_with_fallback(anagram_bank, ana_cefrs, func(it: Dictionary) -> bool:
		var w_len := str(it.get("word", "")).strip_edges().length()
		return w_len >= 4 and w_len <= 6
	)

	_shuffle_array(col_pool, rng)
	_shuffle_array(boss_pool, rng)
	_shuffle_array(wf_pool, rng)
	_shuffle_array(ana_pool, rng)

	var col_idx := 0
	var boss_idx := 0
	var wf_idx := 0
	var ana_idx := 0
	var power_toggle := true

	var deck: Array[Dictionary] = []
	for i: int in range(maxi(1, count)):
		var slot := i + 1
		var block: Dictionary = {}
		if is_power_slot(slot):
			var want_wf := power_toggle and not wf_pool.is_empty()
			if not a2_only:
				power_toggle = not power_toggle
			if want_wf:
				var wf_src := wf_pool[wf_idx % wf_pool.size()]
				wf_idx += 1
				var ch_list: Array[String] = []
				for cv: Variant in (wf_src.get("choices", []) as Array):
					ch_list.append(str(cv))
				_shuffle_array(ch_list, rng)
				block = {
					"uid": slot,
					"kind": KIND_POWER_WF,
					"id": str(wf_src.get("id", "wf_%d" % slot)),
					"word": str(wf_src.get("word", "")).strip_edges(),
					"stem": str(wf_src.get("stem", "")).strip_edges().to_upper(),
					"sentence": str(wf_src.get("sentence", "")),
					"cefr": str(wf_src.get("cefr", "B1")),
					"choices": ch_list,
					"grammar_note": str(wf_src.get("grammar_note", "")),
				}
			elif not ana_pool.is_empty():
				var a_src := ana_pool[ana_idx % ana_pool.size()]
				ana_idx += 1
				var target_up := str(a_src.get("word", "")).strip_edges().to_upper()
				var letters: Array[String] = []
				for ch_i: int in range(target_up.length()):
					letters.append(target_up.substr(ch_i, 1))
				_shuffle_array(letters, rng)
				if "".join(letters) == target_up and letters.size() > 1:
					var tmp := letters[0]
					letters[0] = letters[1]
					letters[1] = tmp
				block = {
					"uid": slot,
					"kind": KIND_POWER_ANA,
					"id": str(a_src.get("id", "ana_%d" % slot)),
					"word": target_up,
					"cefr": str(a_src.get("cefr", "A1")),
					"hint": str(a_src.get("synonym_hint", a_src.get("definition", ""))),
					"scrambled": letters,
				}
		elif is_boss_slot(slot) and not boss_pool.is_empty():
			block = boss_pool[boss_idx % boss_pool.size()].duplicate(true)
			boss_idx += 1
			block["uid"] = slot
			block["kind"] = KIND_BOSS
		else:
			if col_pool.is_empty():
				continue
			block = col_pool[col_idx % col_pool.size()].duplicate(true)
			col_idx += 1
			block["uid"] = slot
			block["kind"] = KIND_COL

		if not block.is_empty():
			deck.append(block)
	return deck


static func validate_block_submission(block: Dictionary, chosen: String, anchor_index: Dictionary) -> bool:
	var clean := chosen.strip_edges().to_lower()
	if clean.is_empty():
		return false
	if is_power_block(block):
		return clean == str(block.get("word", "")).strip_edges().to_lower()
	var valid_words := get_valid_words_for_block(block, anchor_index)
	return valid_words.has(clean)


static func pick_leader_rival(wells: Dictionary, sender_id: int) -> int:
	var best_pid := 0
	var best_score := -1
	var best_stack := 999
	for pid_v: Variant in wells.keys():
		var pid := int(pid_v)
		if pid == sender_id:
			continue
		var w: Dictionary = wells[pid_v] as Dictionary
		if not bool(w.get("alive", true)):
			continue
		var sc := int(w.get("score", 0))
		var st := int(w.get("stack_height", 0))
		if sc > best_score or (sc == best_score and st < best_stack) or (sc == best_score and st == best_stack and (best_pid == 0 or pid < best_pid)):
			best_score = sc
			best_stack = st
			best_pid = pid
	return best_pid


static func resolve_winner(wells: Dictionary) -> Dictionary:
	# Tie-break order: alive first -> highest score -> lowest stack height -> most cleared -> shared win
	var candidates: Array[Dictionary] = []
	for pid_v: Variant in wells.keys():
		var w: Dictionary = wells[pid_v] as Dictionary
		candidates.append({
			"pid": int(pid_v),
			"name": str(w.get("name", "Player")),
			"alive": bool(w.get("alive", true)),
			"score": int(w.get("score", 0)),
			"stack_height": int(w.get("stack_height", 0)),
			"cleared_count": int(w.get("cleared_count", 0)),
		})
	if candidates.is_empty():
		return {"winner_id": 0, "winner_name": "Draw", "points": 0, "shared": true}

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["alive"]) != bool(b["alive"]):
			return bool(a["alive"])
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) > int(b["score"])
		if int(a["stack_height"]) != int(b["stack_height"]):
			return int(a["stack_height"]) < int(b["stack_height"])
		if int(a["cleared_count"]) != int(b["cleared_count"]):
			return int(a["cleared_count"]) > int(b["cleared_count"])
		return int(a["pid"]) < int(b["pid"])
	)
	var top := candidates[0]
	var is_shared := false
	if candidates.size() >= 2:
		var runner := candidates[1]
		is_shared = (
			bool(top["alive"]) == bool(runner["alive"])
			and int(top["score"]) == int(runner["score"])
			and int(top["stack_height"]) == int(runner["stack_height"])
			and int(top["cleared_count"]) == int(runner["cleared_count"])
		)
	return {
		"winner_id": 0 if is_shared else int(top["pid"]),
		"winner_name": "Shared Win!" if is_shared else str(top["name"]),
		"points": int(top["score"]),
		"shared": is_shared,
	}


static func dedupe_remediation_items(items: Array[Dictionary], max_cards: int = MAX_REMEDIATION_CARDS) -> Array[Dictionary]:
	var seen: Dictionary = {}
	var out: Array[Dictionary] = []
	for item: Dictionary in items:
		if is_power_block(item):
			continue
		var key := str(item.get("id", item.get("phrase", item.get("word", "")))).strip_edges().to_lower()
		if key.is_empty() or seen.has(key):
			continue
		seen[key] = true
		out.append(item.duplicate(true))
		if out.size() >= max_cards:
			break
	return out


static func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
