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

	mp_session.transport_mode = mp_session.TransportMode.ONLINE_RELAY
	mp_session._ws_transport.set("_is_host", true)
	mp_session._ws_transport.set("_local_peer_id", 1)
	mp_session.set("is_mp_active", true)

	var early_match_ms: Array[float] = []
	var late_match_ms: Array[float] = []
	var node_count_match5 := 0
	var node_count_match25 := 0
	var flush_start := int(platform.get("_save_flush_count"))
	var failed := 0

	for m_idx: int in range(TOTAL_MATCHES):
		var gid: String = GAME_TYPES[m_idx % GAME_TYPES.size()]
		var t_match_start := Time.get_ticks_usec()

		var players_map := {
			1: mp_session.call("_make_player_record", "HostDad"),
			2: mp_session.call("_make_player_record", "FastKid"),
			3: mp_session.call("_make_player_record", "WeakWifiKid"),
		}
		mp_session.set("players", players_map)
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
		var queue: Array[Dictionary] = scene._build_queue_for_settings(settings, ROUNDS_PER_MATCH, false, 0)
		mp_session.call("start_match", queue, settings)
		await process_frame

		for r_idx: int in range(ROUNDS_PER_MATCH):
			# Simulate WeakWifiKid dropping during round 2 of every 6th match and reconnecting before round 3
			if (m_idx % 6 == 5) and r_idx == 1:
				mp_session.call("_on_ws_peer_reconnecting", 3, "WeakWifiKid")
				if not scene.mp_score_strip.text.contains("Reconnecting"):
					failed += 1
					push_error("FAIL mp_score_strip did not show Reconnecting tag during match %d" % m_idx)

			var entry: Dictionary = mp_session.get("_active_word_entry")
			var sub_gid := GameRegistry.resolve_round_game_id(settings, entry)
			match sub_gid:
				"math_forge":
					mp_session.call("_server_handle_submit_answer", 2, str(entry.get("solution", "")))
				"pattern_spark":
					var pboard := scene._active_board as PatternSparkBoard
					if pboard != null:
						pboard._finish_watch_phase(pboard._watch_token)
					mp_session.call("_server_handle_submit_answer", 2, str(entry.get("expected_csv", "")))
				"grid_hunt":
					mp_session.call("_server_handle_grid_claim", 1, "0,1,2,3")
					mp_session.call("_server_handle_grid_claim", 2, "0,1,2,3")
					mp_session.call("_resolve_round_timeout")
				_:
					mp_session.call("_server_handle_submit_answer", 2, str(entry.get("word", "")))

			await process_frame
			if (m_idx % 6 == 5) and r_idx == 1:
				mp_session.call("_on_ws_peer_rejoined", 3, "WeakWifiKid")
			if r_idx < ROUNDS_PER_MATCH - 1:
				mp_session.call("advance_to_next_round")
				await process_frame

		# Trigger match end + Host rematch invite -> accept flow
		mp_session.call("advance_to_next_round")
		await process_frame
		if m_idx < TOTAL_MATCHES - 1:
			mp_session.call("request_rematch", settings)
			mp_session.call("_server_handle_rematch_reply", 2, true)
			mp_session.call("_server_handle_rematch_reply", 3, true)

		var elapsed_ms := float(Time.get_ticks_usec() - t_match_start) / 1000.0
		if m_idx < 5:
			early_match_ms.append(elapsed_ms)
		elif m_idx >= TOTAL_MATCHES - 5:
			late_match_ms.append(elapsed_ms)

		if m_idx == 4:
			node_count_match5 = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		elif m_idx == TOTAL_MATCHES - 1:
			node_count_match25 = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

	var flushes_after := int(platform.get("_save_flush_count"))
	var flushes_delta := flushes_after - flush_start
	if flushes_delta > TOTAL_MATCHES + 4:
		failed += 1
		push_error("FAIL Too many synchronous saves (%d flushes for %d matches)" % [flushes_delta, TOTAL_MATCHES])

	if node_count_match25 > node_count_match5 + 15:
		failed += 1
		push_error("FAIL Node count grew unboundedly across 25 matches (%d -> %d)" % [node_count_match5, node_count_match25])

	var early_avg := _avg(early_match_ms)
	var late_avg := _avg(late_match_ms)
	if late_avg > maxf(early_avg * 1.8, early_avg + 15.0):
		failed += 1
		push_error("FAIL Match duration degraded severely (early=%.2fms late=%.2fms)" % [early_avg, late_avg])

	mp_session.call("leave_room")
	scene.queue_free()
	await process_frame
	await process_frame

	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans != 0:
		failed += 1
		push_error("FAIL Leaked %d orphan nodes after 25-match MP soak" % orphans)

	print(
		"MP STRESS RESULTS: %d matches (%d rounds, all 6 games) | early=%.2fms late=%.2fms | nodes m5=%d m25=%d | flushes=%d | orphans=%d | failed=%d" % [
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
