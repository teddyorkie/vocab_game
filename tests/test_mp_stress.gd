# res://tests/test_mp_stress.gd
# Run: godot --headless --path . --script res://tests/test_mp_stress.gd
# 25+ match (125+ round) 3-player MP soak & slow-peer recovery benchmark across all 6 merged games.
extends SceneTree

const TOTAL_MATCHES := 25
const ROUNDS_PER_MATCH := 5
const GAME_TYPES: Array[String] = [
	"anagram",
	"word_formation",
	"math_forge",
	"pattern_spark",
	"grid_hunt",
	"family_medley",
]


func _initialize() -> void:
	await process_frame
	var mp_session: Node = root.get_node("MatchSession")
	var platform: Node = root.get_node("Platform")
	mp_session.call("leave_room")

	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	var lb := LoopbackMatchTransport.new()
	lb.name = "StressLoopbackTransport"
	root.add_child(lb)

	var early_match_ms: Array[float] = []
	var late_match_ms: Array[float] = []
	var node_count_match5 := 0
	var node_count_match25 := 0
	var flush_start := int(platform.profile.get_flush_count())
	var failed := 0

	var init_settings := {"game_type": "anagram", "cefr": "All", "topic": "All", "session_length": ROUNDS_PER_MATCH, "timer_enabled": true, "timer_seconds": 20, "auto_assist_mode": "random"}
	mp_session.call("host_with_transport", lb, "HostDad", init_settings, "STRESS")
	lb.simulate_peer_joined(2, "FastKid")
	lb.simulate_peer_joined(3, "WeakWifiKid")

	for m_idx: int in range(TOTAL_MATCHES):
		var gid: String = GAME_TYPES[m_idx % GAME_TYPES.size()]
		var t_match_start := Time.get_ticks_usec()
		var settings := {
			"game_type": gid,
			"cefr": ["B1", "B2"] if gid == "word_formation" else "All",
			"topic": "All",
			"difficulty": "all_games" if gid == "family_medley" else str(GameRegistry.get_spec(gid).get("default_difficulty", "")),
			"session_length": ROUNDS_PER_MATCH,
			"timer_enabled": true,
			"timer_seconds": int(GameRegistry.get_spec(gid).get("default_timer", 20)),
			"auto_assist_mode": "random",
		}
		var queue: Array[Dictionary] = scene.build_queue_for_settings(settings, ROUNDS_PER_MATCH, false, 0)
		mp_session.call("start_match", queue, settings)
		await process_frame

		for r_idx: int in range(ROUNDS_PER_MATCH):
			# Simulate WeakWifiKid dropping during round 2 of every 6th match and reconnecting before round 3
			if (m_idx % 6 == 5) and r_idx == 1:
				lb.simulate_peer_reconnecting(3, "WeakWifiKid")
				if not scene.mp_score_strip.text.contains("Reconnecting"):
					failed += 1
					push_error("FAIL mp_score_strip did not show Reconnecting tag during match %d" % m_idx)

			var entry: Dictionary = mp_session.call("get_active_entry")
			var sub_gid := GameRegistry.resolve_round_game_id(settings, entry)
			match sub_gid:
				"math_forge":
					lb.inject_from_peer(2, {"op": "submit_answer", "guess": str(entry.get("solution", ""))})
				"pattern_spark":
					var pboard := scene.get_active_board() as PatternSparkBoard
					if pboard != null:
						pboard._finish_watch_phase(pboard._watch_token)
					lb.inject_from_peer(2, {"op": "submit_answer", "guess": str(entry.get("expected_csv", ""))})
				"grid_hunt":
					lb.inject_from_peer(1, {"op": "game_action", "action": {"kind": "grid_claim", "payload": "0,1,2,3"}})
					lb.inject_from_peer(2, {"op": "game_action", "action": {"kind": "grid_claim", "payload": "0,1,2,3"}})
					mp_session.call("tick", float(mp_session.call("get_round_total_time")) + 1.0)
				_:
					lb.inject_from_peer(2, {"op": "submit_answer", "guess": str(entry.get("word", ""))})

			await process_frame
			if (m_idx % 6 == 5) and r_idx == 1:
				lb.simulate_peer_rejoined(3, "WeakWifiKid")
			if r_idx < ROUNDS_PER_MATCH - 1:
				mp_session.call("request_next_round")
				await process_frame

		# Trigger match end + Host rematch invite -> accept flow
		mp_session.call("request_next_round")
		await process_frame
		if m_idx < TOTAL_MATCHES - 1:
			mp_session.call("request_rematch", settings)
			lb.inject_from_peer(2, {"op": "rematch_reply", "accepted": true})
			lb.inject_from_peer(3, {"op": "rematch_reply", "accepted": true})

		var elapsed_ms := float(Time.get_ticks_usec() - t_match_start) / 1000.0
		if m_idx < 5:
			early_match_ms.append(elapsed_ms)
		elif m_idx >= TOTAL_MATCHES - 5:
			late_match_ms.append(elapsed_ms)

		if m_idx == 6:
			node_count_match5 = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		elif m_idx == TOTAL_MATCHES - 1:
			node_count_match25 = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

	var flushes_after := int(platform.profile.get_flush_count())
	var flushes_delta := flushes_after - flush_start
	if flushes_delta > TOTAL_MATCHES + 4:
		failed += 1
		push_error("FAIL Too many synchronous saves (%d flushes for %d matches)" % [flushes_delta, TOTAL_MATCHES])

	# Same mode (anagram) at m7 vs m25: allow <= 24 for word length / tile count delta, catching any per-match leak
	if node_count_match25 > node_count_match5 + 24:
		failed += 1
		push_error("FAIL Node count grew unboundedly across matches 7->25 (%d -> %d)" % [node_count_match5, node_count_match25])

	var early_avg := _avg(early_match_ms)
	var late_avg := _avg(late_match_ms)
	if late_avg > maxf(early_avg * 1.8, early_avg + 15.0):
		failed += 1
		push_error("FAIL Match duration degraded severely (early=%.2fms late=%.2fms)" % [early_avg, late_avg])

	mp_session.call("leave_room")
	lb.queue_free()
	scene.queue_free()
	await process_frame
	await process_frame

	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans != 0:
		failed += 1
		push_error("FAIL Leaked %d orphan nodes after 25-match MP soak" % orphans)

	print(
		"MP STRESS RESULTS: %d matches (%d rounds, all 6 games) | early=%.2fms late=%.2fms | nodes m7=%d m25=%d | flushes=%d | orphans=%d | failed=%d" % [
			TOTAL_MATCHES,
			TOTAL_MATCHES * ROUNDS_PER_MATCH,
			early_avg,
			late_avg,
			node_count_match5,
			node_count_match25,
			flushes_delta,
			orphans,
			failed,
		]
	)
	quit(1 if failed > 0 else 0)


func _avg(arr: Array[float]) -> float:
	if arr.is_empty():
		return 0.0
	var s := 0.0
	for v: float in arr:
		s += v
	return s / float(arr.size())
