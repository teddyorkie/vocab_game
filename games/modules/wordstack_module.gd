class_name WordStackModule
extends GameModule
## GameModule for WordStack Arena (falling-block Collocations with 6-word Smart Word Bank,
## tap-only Word Forge & Anagram Power Blocks, Boss Blocks, and leader-targeted Garbage Blocks).

const AI_PEER_ID := -1

const SPEC := {
	"id": "wordstack",
	"icon": "🧱",
	"logo": "res://assets/logos/wordstack.png",
	"title": "WordStack Arena",
	"badge": "Falling Collocations & Power Blocks",
	"description": "Pair bare-anchor blocks using your 6-word Smart Word Bank, fire Garbage at the leader, and trigger Slow-Mo Power Blocks!",
	"accent": Color(0.98, 0.56, 0.24),
	"next_label": "Next Match",
	"default_timer": 90,
	"timer_options": [
		{"label": "45 Seconds", "id": 45},
		{"label": "90 Seconds", "id": 90},
		{"label": "120 Seconds", "id": 120},
	],
	"length_options": [
		{"label": "1 Match (90s)", "id": 1},
		{"label": "Best of 3 (45s)", "id": 3},
	],
	"allow_endless": true,
	"difficulty_label": "Arena Mode",
	"default_difficulty": "ai_normal",
	"difficulty_options": [
		{"id": "ai_easy", "label": "VS AI (Chill)"},
		{"id": "ai_normal", "label": "VS AI (Rival)"},
		{"id": "ai_pro", "label": "VS AI (Pro)"},
		{"id": "survival", "label": "Survival (3 Hearts)"},
	],
	"mp_difficulty_label": "Speed Tier",
	"mp_default_difficulty": "standard",
	"mp_difficulty_options": [
		{"id": "chill", "label": "Chill (6.5s)"},
		{"id": "standard", "label": "Standard (5.0s)"},
		{"id": "turbo", "label": "Turbo (4.0s)"},
	],
	"setup_features": {"cefr": true, "topic": false, "length": true, "timer": true, "auto_assist": false, "difficulty": true},
	"multi_claim": true,
}


func get_id() -> String:
	return "wordstack"


func get_spec() -> Dictionary:
	var out := SPEC.duplicate(true)
	out["mp_difficulty_options"] = [
		{"id": "chill", "label": "Chill (%.1fs)" % WordStackLogic.get_speed_tier_drop_sec("chill")},
		{"id": "standard", "label": "Standard (%.1fs)" % WordStackLogic.get_speed_tier_drop_sec("standard")},
		{"id": "turbo", "label": "Turbo (%.1fs)" % WordStackLogic.get_speed_tier_drop_sec("turbo")},
	]
	return out


func create_board() -> ArcadeBoardBase:
	return WordStackBoard.new()


func uses_multi_claim() -> bool:
	return true


func preserves_summary_order() -> bool:
	return true


func shows_clear_button() -> bool:
	return false


func shows_submit_button() -> bool:
	return false


func shows_hint_button() -> bool:
	return false


func shows_global_clue_panel() -> bool:
	return false


func shows_global_action_bar() -> bool:
	return false


func get_round_unit_label() -> String:
	return "Match"


func get_stat_verb() -> String:
	return "Cleared"


func get_recommended_timer_for_length(length: int) -> int:
	if length == 3:
		return 45
	if length == 1:
		return 90
	return 0


func extract_post_match_remediation(word_entry: Dictionary, my_id: int) -> Array[Dictionary]:
	var mbp_v: Variant = word_entry.get("missed_by_peer", {})
	var out: Array[Dictionary] = []
	if mbp_v is Dictionary:
		var my_m_v: Variant = (mbp_v as Dictionary).get(my_id, (mbp_v as Dictionary).get(str(my_id), []))
		if my_m_v is Array:
			for m_it: Variant in (my_m_v as Array):
				if m_it is Dictionary:
					out.append((m_it as Dictionary).duplicate(true))
	return out


func prepare_post_match_remediation(items: Array[Dictionary]) -> Array[Dictionary]:
	return WordStackLogic.dedupe_remediation_items(items, WordStackLogic.MAX_REMEDIATION_CARDS)


func get_post_match_remediation_cooldown() -> float:
	return WordStackLogic.REMEDIATION_COOLDOWN_SEC


func get_cefr_choices() -> Array[String]:
	var out: Array[String] = ["All"]
	out.append_array(CollocationsLogic.CEFR_ORDER)
	return out


func filter_cefr_levels(selected: Array[String]) -> Array[String]:
	var allowed := get_cefr_choices()
	var kept: Array[String] = []
	for lvl: String in selected:
		if allowed.has(lvl):
			kept.append(lvl)
	if kept.is_empty():
		var fallback: Array[String] = ["All"]
		return fallback
	return kept


func get_difficulty_label(diff_id: String) -> String:
	for opt: Dictionary in (SPEC["difficulty_options"] as Array):
		if str(opt.get("id", "")) == diff_id:
			return str(opt.get("label", diff_id))
	for opt: Dictionary in (SPEC["mp_difficulty_options"] as Array):
		if str(opt.get("id", "")) == diff_id:
			return str(opt.get("label", diff_id))
	return diff_id


func format_settings_summary(settings: Dictionary) -> String:
	var cefr := format_filter_list(settings.get("cefr", "All"))
	var diff_id := str(settings.get("difficulty", str(SPEC["default_difficulty"])))
	var diff_lbl := get_difficulty_label(diff_id)
	var length := int(settings.get("session_length", 1))
	var timer_sec := int(settings.get("timer_seconds", int(SPEC["default_timer"])))
	return "%s • CEFR %s • %s • %d Match%s • %ds" % [
		str(SPEC["title"]),
		cefr,
		diff_lbl,
		length,
		"" if length == 1 else "es",
		timer_sec,
	]


func build_queue(count: int, settings: Dictionary, context: Dictionary = {}) -> Array[Dictionary]:
	var wb: Variant = context.get("word_bank")
	var col_bank: Array[Dictionary] = []
	var wf_bank: Array[Dictionary] = []
	var ana_bank: Array[Dictionary] = []
	if wb is WordBank:
		col_bank = (wb as WordBank).get_collocations_bank()
		wf_bank = (wb as WordBank).get_word_formation_bank()
		ana_bank = (wb as WordBank).get_anagram_bank()
	if col_bank.is_empty():
		col_bank = CollocationsLogic.load_from_file()
	if wf_bank.is_empty():
		wf_bank = WordBank.load_word_formation_from_file(WordBank.WORD_FORMATION_PATH)
	if ana_bank.is_empty():
		ana_bank = WordBank.load_words_from_file(WordBank.WORDS_PATH)

	var anchor_index := WordStackLogic.build_anchor_index(col_bank)
	var all_targets := WordStackLogic.collect_all_targets(col_bank)
	var diff_id := str(settings.get("difficulty", "ai_normal"))
	var is_survival := (diff_id == "survival") or bool(context.get("is_endless", false))
	var drop_sec := WordStackLogic.get_speed_tier_drop_sec(diff_id)
	var rounds := 1 if is_survival else maxi(1, count)
	var cefr_f: Variant = settings.get("cefr", "All")

	var queue: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i: int in range(rounds):
		var seed_val := rng.randi_range(1, 2147483000)
		var deck := WordStackLogic.build_deck(
			WordStackLogic.DEFAULT_DECK_SIZE,
			col_bank,
			wf_bank,
			ana_bank,
			cefr_f,
			seed_val
		)
		queue.append({
			"id": "ws_r_%d_%d" % [i + 1, seed_val],
			"word": "WORDSTACK",
			"game_type": "wordstack",
			"round_game_id": "wordstack",
			"round_is_boss": false,
			"disable_timer": is_survival,
			"cefr": format_filter_list(cefr_f),
			"seed": seed_val,
			"blocks": deck,
			"anchor_index": anchor_index,
			"all_targets": all_targets,
			"drop_sec": drop_sec,
			"mode": diff_id,
			"is_survival": is_survival,
			"round_timer": 0 if is_survival else int(settings.get("timer_seconds", 45 if rounds == 3 else 90)),
		})
	return queue


func create_round_state(entry: Dictionary, players: Dictionary, _is_boss: bool) -> Dictionary:
	var wells := {}
	for pid_v: Variant in players.keys():
		var pid := int(pid_v)
		var p_rec: Dictionary = players[pid_v] as Dictionary
		var empty_missed: Array[Dictionary] = []
		wells[pid] = {
			"name": str(p_rec.get("name", "Player")),
			"score": 0,
			"streak": 0,
			"best_streak": 0,
			"stack_height": 0,
			"cleared_count": 0,
			"pending_garbage": 0,
			"alive": true,
			"missed_items": empty_missed,
			"completed_uids": {},
		}
	var is_survival := bool(entry.get("is_survival", false))
	if players.size() == 1 and not is_survival:
		var ai_prof := WordStackLogic.get_ai_profile(str(entry.get("mode", "ai_normal")))
		var empty_ai_missed: Array[Dictionary] = []
		wells[AI_PEER_ID] = {
			"name": str(ai_prof.get("name", "Bot Alex")),
			"score": 0,
			"streak": 0,
			"best_streak": 0,
			"stack_height": 0,
			"cleared_count": 0,
			"pending_garbage": 0,
			"alive": true,
			"missed_items": empty_ai_missed,
			"completed_uids": {},
			"is_ai": true,
		}
	return {"wells": wells}


func handle_peer_action(sender: int, action: Dictionary, entry: Dictionary, round_state: Dictionary, players: Dictionary, _is_boss: bool) -> Dictionary:
	if not players.has(sender):
		return {}
	var wells: Dictionary = round_state.get("wells", {}) as Dictionary
	if not wells.has(sender):
		return {}
	var w: Dictionary = wells[sender] as Dictionary
	var kind := str(action.get("kind", ""))

	# Solo AI rival state sync from local host peer
	if kind == WordStackLogic.ACT_AI_SYNC and wells.has(AI_PEER_ID):
		var ai_w: Dictionary = wells[AI_PEER_ID] as Dictionary
		ai_w["score"] = maxi(0, int(action.get("score", ai_w.get("score", 0))))
		ai_w["streak"] = maxi(0, int(action.get("streak", ai_w.get("streak", 0))))
		ai_w["cleared_count"] = maxi(0, int(action.get("cleared_count", ai_w.get("cleared_count", 0))))
		ai_w["stack_height"] = clampi(int(action.get("stack_height", ai_w.get("stack_height", 0))), 0, WordStackLogic.MAX_STACK_ROWS)
		var ai_alive := bool(action.get("alive", true))
		wells[AI_PEER_ID] = ai_w
		round_state["wells"] = wells
		if not ai_alive:
			return _apply_ko(AI_PEER_ID, entry, wells, players, round_state)
		return {}

	if not bool(w.get("alive", true)):
		return {}

	var anchor_index: Dictionary = entry.get("anchor_index", {}) as Dictionary
	var blocks: Array = entry.get("blocks", []) as Array
	var is_survival := bool(entry.get("is_survival", false))

	if kind == WordStackLogic.ACT_MATCH:
		var uid := int(action.get("uid", -1))
		var completed: Dictionary = w.get("completed_uids", {}) as Dictionary
		if uid < 0 or completed.has(uid):
			return {}
		var chosen := str(action.get("chosen", "")).strip_edges()
		var block := _find_block_by_uid(blocks, uid)
		if block.is_empty():
			return {}
		var ok := WordStackLogic.validate_block_submission(block, chosen, anchor_index)
		if not ok:
			return _apply_miss(sender, block, chosen, wells, players, round_state)

		completed[uid] = true
		w["completed_uids"] = completed

		var b_kind := str(block.get("kind", WordStackLogic.KIND_COL))
		var next_streak := int(w.get("streak", 0)) + 1
		var cur_pend := int(w.get("pending_garbage", 0))
		var outcome := WordStackLogic.compute_match_outcome(b_kind, next_streak, cur_pend)
		var pts := int(outcome["points"])
		var rows_cleared := int(outcome["rows_cleared"])
		var canceled := int(outcome["canceled"])
		var outgoing := int(outcome["outgoing"])

		w["streak"] = next_streak
		w["best_streak"] = maxi(int(w.get("best_streak", 0)), next_streak)
		w["cleared_count"] = int(w.get("cleared_count", 0)) + 1
		w["score"] = int(w.get("score", 0)) + pts
		var p_rec: Dictionary = players[sender] as Dictionary
		p_rec["score"] = int(p_rec.get("score", 0)) + pts
		p_rec["streak"] = next_streak
		p_rec["best_streak"] = maxi(int(p_rec.get("best_streak", 0)), next_streak)
		var sw: Array = p_rec.get("solved_words", [])
		sw.append(str(block.get("phrase", block.get("word", ""))))
		p_rec["solved_words"] = sw

		w["pending_garbage"] = maxi(0, cur_pend - canceled)
		var garb_applied := clampi(int(action.get("garbage_applied", 0)), 0, int(w["pending_garbage"]))
		if garb_applied > 0:
			w["pending_garbage"] = maxi(0, int(w["pending_garbage"]) - garb_applied)

		var next_stack := int(w.get("stack_height", 0)) + garb_applied
		if rows_cleared > 0:
			next_stack = maxi(0, next_stack - rows_cleared)
		w["stack_height"] = clampi(next_stack, 0, WordStackLogic.MAX_STACK_ROWS)

		var target_pid := 0
		if outgoing > 0:
			target_pid = WordStackLogic.pick_leader_rival(wells, sender)
			if target_pid != 0 and wells.has(target_pid):
				var tw: Dictionary = wells[target_pid] as Dictionary
				tw["pending_garbage"] = int(tw.get("pending_garbage", 0)) + outgoing
				wells[target_pid] = tw

		wells[sender] = w
		round_state["wells"] = wells
		if not is_survival and int(w["stack_height"]) >= WordStackLogic.MAX_STACK_ROWS:
			return _apply_ko(sender, entry, wells, players, round_state)

		return {
			"accepted": true,
			"persist_stats": true,
			"broadcast_event": {
				"kind": "ws_state",
				"suppress_generic_banner": true,
				"action": "match",
				"peer_id": sender,
				"points": pts,
				"rows_cleared": rows_cleared,
				"canceled": canceled,
				"outgoing": outgoing,
				"target_id": target_pid,
				"wells": _public_wells_snapshot(wells),
				"scores": _scores_snapshot(players),
			},
		}

	if kind == WordStackLogic.ACT_MISS:
		var uid := int(action.get("uid", -1))
		var chosen := str(action.get("chosen", "")).strip_edges()
		var block := _find_block_by_uid(blocks, uid)
		return _apply_miss(sender, block, chosen, wells, players, round_state)

	if kind == WordStackLogic.ACT_LANDED:
		var uid := int(action.get("uid", -1))
		var completed: Dictionary = w.get("completed_uids", {}) as Dictionary
		if uid >= 0 and completed.has(uid):
			return {}
		if uid >= 0:
			completed[uid] = true
			w["completed_uids"] = completed
		var block := _find_block_by_uid(blocks, uid)
		var garbage_applied := clampi(int(action.get("garbage_applied", 0)), 0, int(w.get("pending_garbage", 0)))
		w["streak"] = 0
		(players[sender] as Dictionary)["streak"] = 0
		if garbage_applied > 0:
			w["pending_garbage"] = maxi(0, int(w.get("pending_garbage", 0)) - garbage_applied)
		if is_survival and action.has("stack_height"):
			w["stack_height"] = clampi(int(action.get("stack_height", 0)), 0, WordStackLogic.MAX_STACK_ROWS)
		else:
			w["stack_height"] = clampi(int(w.get("stack_height", 0)) + 1 + garbage_applied, 0, WordStackLogic.MAX_STACK_ROWS)
		if not block.is_empty():
			_record_miss(w, block, WordStackLogic.DROPPED_CHOICE_SENTINEL)
		wells[sender] = w
		round_state["wells"] = wells

		if not is_survival and int(w.get("stack_height", 0)) >= WordStackLogic.MAX_STACK_ROWS:
			return _apply_ko(sender, entry, wells, players, round_state)
		return {
			"accepted": false,
			"broadcast_event": {
				"kind": "ws_state",
				"suppress_generic_banner": true,
				"action": "landed",
				"peer_id": sender,
				"wells": _public_wells_snapshot(wells),
				"scores": _scores_snapshot(players),
			},
		}

	if kind == WordStackLogic.ACT_KO:
		return _apply_ko(sender, entry, wells, players, round_state)

	return {}


func _apply_miss(sender: int, block: Dictionary, chosen: String, wells: Dictionary, players: Dictionary, round_state: Dictionary) -> Dictionary:
	var w: Dictionary = wells[sender] as Dictionary
	w["streak"] = 0
	if players.has(sender):
		(players[sender] as Dictionary)["streak"] = 0
	if not block.is_empty():
		_record_miss(w, block, chosen)
	wells[sender] = w
	round_state["wells"] = wells
	return {
		"accepted": false,
		"broadcast_event": {
			"kind": "ws_state",
			"suppress_generic_banner": true,
			"action": "miss",
			"peer_id": sender,
			"wells": _public_wells_snapshot(wells),
			"scores": _scores_snapshot(players),
		},
	}


func _apply_ko(sender: int, entry: Dictionary, wells: Dictionary, players: Dictionary, round_state: Dictionary) -> Dictionary:
	var w: Dictionary = wells[sender] as Dictionary
	w["alive"] = false
	w["stack_height"] = WordStackLogic.MAX_STACK_ROWS
	w["streak"] = 0
	wells[sender] = w
	round_state["wells"] = wells

	var is_survival := bool(entry.get("is_survival", false))
	var is_solo_human_ko := (is_survival or wells.has(AI_PEER_ID)) and sender != AI_PEER_ID
	var alive_count := 0
	for pid_v: Variant in wells.keys():
		if bool((wells[pid_v] as Dictionary).get("alive", true)):
			alive_count += 1
	var total_players := wells.size()
	var end_round := (not is_solo_human_ko) and (alive_count <= (0 if total_players <= 1 else 1))

	var res := {
		"accepted": false,
		"broadcast_event": {
			"kind": "ws_state",
			"suppress_generic_banner": true,
			"action": "ko",
			"peer_id": sender,
			"wells": _public_wells_snapshot(wells),
			"scores": _scores_snapshot(players),
		},
	}
	if end_round:
		var win := WordStackLogic.resolve_winner(wells)
		res["end_round"] = true
		res["finish_match"] = is_survival
		res["winner_id"] = int(win["winner_id"])
		res["winner_name"] = str(win["winner_name"])
		res["winner_points"] = int(win["points"])
		res["reason"] = "knockout"
	return res


func resolve_timeout(_entry: Dictionary, _players: Dictionary, _peer_best_attempts: Dictionary, round_state: Dictionary, _is_boss: bool) -> Dictionary:
	var wells: Dictionary = round_state.get("wells", {}) as Dictionary
	var win := WordStackLogic.resolve_winner(wells)
	return {
		"peer_id": int(win["winner_id"]),
		"points": int(win["points"]),
		"reason": "shared_win" if bool(win["shared"]) else "time_up",
		"winner_name": str(win["winner_name"]),
		"already_scored": true,
		"keep_winner_streak": true,
	}


func finalize_round_entry(entry: Dictionary, players: Dictionary, round_state: Dictionary) -> Dictionary:
	var out := entry.duplicate(true)
	var wells: Dictionary = round_state.get("wells", {}) as Dictionary
	out["wells_final"] = _public_wells_snapshot(wells)
	var missed_by_peer := {}
	for pid_v: Variant in wells.keys():
		if int(pid_v) == AI_PEER_ID:
			continue
		var w: Dictionary = wells[pid_v] as Dictionary
		var raw_m: Variant = w.get("missed_items", [])
		var typed_m: Array[Dictionary] = []
		if raw_m is Array:
			for it: Variant in (raw_m as Array):
				if it is Dictionary:
					typed_m.append(it as Dictionary)
		missed_by_peer[int(pid_v)] = WordStackLogic.dedupe_remediation_items(typed_m, WordStackLogic.MAX_REMEDIATION_CARDS)
	out["missed_by_peer"] = missed_by_peer

	var board_stats := {}
	for pid_v: Variant in players.keys():
		var pid := int(pid_v)
		var w: Dictionary = wells.get(pid, {}) as Dictionary
		board_stats[pid] = {
			"name": str(players[pid].get("name", "Player")),
			"points": int(w.get("score", 0)),
			"cleared": int(w.get("cleared_count", 0)),
			"stack_height": int(w.get("stack_height", 0)),
			"alive": bool(w.get("alive", true)),
		}
	out["board_stats"] = board_stats
	return out


func format_clue(_entry: Dictionary) -> Dictionary:
	return {"meta": "", "definition": "", "rich_sentence": "", "secondary": ""}


func format_feedback(entry: Dictionary) -> Dictionary:
	var wells: Variant = entry.get("wells_final", {})
	var lines: Array[String] = []
	if wells is Dictionary:
		for pid_v: Variant in (wells as Dictionary).keys():
			var w: Dictionary = (wells as Dictionary)[pid_v] as Dictionary
			var ko_tag := "" if bool(w.get("alive", true)) else " (KO)"
			lines.append("%s%s: %d pts • %d cleared • stack %d/%d" % [
				str(w.get("name", "Player")),
				ko_tag,
				int(w.get("score", 0)),
				int(w.get("cleared_count", 0)),
				int(w.get("stack_height", 0)),
				WordStackLogic.MAX_STACK_ROWS,
			])
	return {
		"title": "WordStack Arena Results",
		"body_bbcode": "\n".join(lines),
		"show_audio": false,
	}


func format_summary_desc(entry: Dictionary) -> String:
	var wells: Variant = entry.get("wells_final", {})
	if wells is Dictionary and not (wells as Dictionary).is_empty():
		var parts: PackedStringArray = []
		for pid_v: Variant in (wells as Dictionary).keys():
			var w: Dictionary = (wells as Dictionary)[pid_v] as Dictionary
			parts.append("%s: %d pts (%d cleared)" % [str(w.get("name", "P")), int(w.get("score", 0)), int(w.get("cleared_count", 0))])
		return " • ".join(parts)
	return "WordStack Arena match"


func format_summary_card(item: Dictionary, card_idx: int, _is_medley_mode: bool, _final_players: Dictionary) -> Dictionary:
	var pts := int(item.get("points", 0))
	var solved := bool(item.get("solved", false))
	var solver := str(item.get("winner_name", ""))
	var by_str := " • %s" % solver if not solver.is_empty() else ""
	return {
		"header": "🧱 Match %d • +%d pts%s" % [card_idx, pts, by_str],
		"body": str(item.get("definition", "")),
		"header_color": Color(0.55, 0.96, 0.68) if solved else Color(1.0, 0.78, 0.38),
		"body_color": GameUITheme.COL_TEXT_MUTED,
	}


func format_solo_accuracy(_solved_count: int, played_count: int, _solo_grid_total: int) -> String:
	return "Matches Played: %d" % maxi(1, played_count)


func format_mp_accuracy(_solved_count: int, played_count: int, my_solved_words: int, _solo_grid_total: int) -> String:
	return "Matches: %d  •  Blocks Cleared: %d" % [maxi(1, played_count), maxi(0, my_solved_words)]


func get_guide_spec() -> Dictionary:
	return {
		"title": "❓ How to Play: WordStack Arena",
		"hud_time": "72.0s",
		"hud_val": 72.0,
		"hud_max": 90.0,
		"callouts": [
			{
				"num": "1",
				"color": Color(0.98, 0.56, 0.24),
				"label": "Bare-Anchor Falling Blocks (%.1fs)" % WordStackLogic.BASE_DROP_SEC,
				"text": "Tap the 1 valid partner in your 6-word Smart Word Bank (or press 1-6) before the block lands. Wrong taps freeze the drop for %.1fs!" % WordStackLogic.LOCKOUT_SEC,
			},
			{
				"num": "2",
				"color": Color(1.0, 0.86, 0.30),
				"label": "Power Blocks (%d, %d...) & Boss (%d, %d...)" % [WordStackLogic.POWER_EVERY, WordStackLogic.POWER_EVERY * 2, WordStackLogic.POWER_EVERY + WordStackLogic.BOSS_OFFSET, WordStackLogic.POWER_EVERY * 2 + WordStackLogic.BOSS_OFFSET],
				"text": "Every %dth block triggers %.1f× Slow-Mo (Word Forge 4-choice or Anagram tiles, no typing!), clearing 2 rows & sending +2 Garbage. Boss Blocks score 2× and clear 1 Garbage row!" % [WordStackLogic.POWER_EVERY, WordStackLogic.SLOW_MO_FACTOR],
			},
			{
				"num": "3",
				"color": Color(1.0, 0.45, 0.72),
				"label": "Rival Mini-Wells & Garbage Canceling",
				"text": "%d-streaks (+1) and Power clears (+2) auto-target the leading rival. Clear a block during the %.1fs warning to cancel incoming Garbage!" % [WordStackLogic.STREAK_GARBAGE_AT, WordStackLogic.GARBAGE_MIN_WARNING_SEC],
			},
		],
	}


func populate_guide_snapshot(board: VBoxContainer, callouts: Array, kit: Control) -> void:
	var blk_strip := ArcadeBoardBase.make_pill_strip("FALLING:  ___ up   |   NEXT: ⚡ Power", 46, Color(0.98, 0.56, 0.24))
	board.add_child(kit.call("annotate_row", "2", kit.call("callout_color", callouts, 1), blk_strip["panel"] as PanelContainer))

	var bank_flow := ArcadeBoardBase.make_centered_flow(6, 6)
	var sample_labels := ["1. give", "2. rain", "3. coffee", "4. lie", "5. notes", "6. cold"]
	for i: int in range(6):
		var btn := ArcadeBoardBase.make_chunky_tile(sample_labels[i], i % 4, Vector2(88, 38), 15)
		btn.disabled = true
		bank_flow.add_child(btn)
	board.add_child(kit.call("annotate_row", "3", kit.call("callout_color", callouts, 2), bank_flow))


func _find_block_by_uid(blocks: Array, uid: int) -> Dictionary:
	for bv: Variant in blocks:
		if bv is Dictionary and int((bv as Dictionary).get("uid", -2)) == uid:
			return bv as Dictionary
	return {}


func _record_miss(well: Dictionary, block: Dictionary, chosen_wrong: String) -> void:
	if WordStackLogic.is_power_block(block):
		return
	var copy := block.duplicate(true)
	copy["chosen_wrong"] = chosen_wrong
	copy["was_dropped"] = (chosen_wrong == WordStackLogic.DROPPED_CHOICE_SENTINEL)
	var arr: Array = well.get("missed_items", []) as Array
	arr.append(copy)
	well["missed_items"] = arr


func _public_wells_snapshot(wells: Dictionary) -> Dictionary:
	var out := {}
	for pid_v: Variant in wells.keys():
		var w: Dictionary = wells[pid_v] as Dictionary
		out[int(pid_v)] = {
			"name": str(w.get("name", "Player")),
			"score": int(w.get("score", 0)),
			"streak": int(w.get("streak", 0)),
			"stack_height": int(w.get("stack_height", 0)),
			"cleared_count": int(w.get("cleared_count", 0)),
			"pending_garbage": int(w.get("pending_garbage", 0)),
			"alive": bool(w.get("alive", true)),
		}
	return out


func _scores_snapshot(players: Dictionary) -> Dictionary:
	var scores := {}
	for pid_v: Variant in players.keys():
		scores[int(pid_v)] = int((players[pid_v] as Dictionary).get("score", 0))
	return scores
