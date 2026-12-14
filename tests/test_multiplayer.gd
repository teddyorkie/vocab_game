# res://tests/test_multiplayer.gd
# Two-instance headless verification helper:
#   godot --headless --path . --script res://tests/test_multiplayer.gd -- --host
#   godot --headless --path . --script res://tests/test_multiplayer.gd -- --join 127.0.0.1
extends SceneTree

const TEST_PORT := 7042


func _initialize() -> void:
	await process_frame
	var mp_session: Node = root.get_node("MatchSession")
	var args := OS.get_cmdline_user_args()
	if "--host" in args:
		await _run_host(mp_session)
	elif "--join" in args:
		await _run_client(mp_session)
	else:
		push_error("Pass --host or --join")
		quit(1)


func _run_host(mp_session: Node) -> void:
	var settings := {
		"cefr": "All",
		"topic": "All",
		"clue_mode": 2,
		"session_length": 2,
		"timer_enabled": true,
		"timer_seconds": 10,
		"auto_assist_mode": "semi_order",
		"wrong_penalty": "heart",
	}
	var err: Error = mp_session.call("host_room", "HostPlayer", settings, TEST_PORT)
	if err != OK:
		quit(1)
		return

	var wait_sec := 0.0
	while mp_session.get("players").size() < 2 and wait_sec < 8.0:
		await create_timer(0.1).timeout
		wait_sec += 0.1

	if mp_session.get("players").size() < 2:
		push_error("MP Host timed out waiting for client")
		quit(1)
		return

	var main_script: Script = load("res://main.gd")
	var words: Array[Dictionary] = main_script.load_words_from_file("res://data/words.json")
	var queue: Array[Dictionary] = main_script.select_session_words(words, "All", "All", 2)

	var state := {"round_wins": 0, "last_winner": 0, "done": false}
	mp_session.round_finished.connect(func(winner_id: int, _wname: String, pts: int, _reason: String, _scores: Dictionary, _streaks: Dictionary, _hearts: Dictionary, _entry: Dictionary) -> void:
		print("HOST observed round_finished winner=%d pts=%d" % [winner_id, pts])
		state["round_wins"] = int(state["round_wins"]) + 1
		state["last_winner"] = winner_id
	)
	mp_session.match_ended.connect(func(_scores: Dictionary, _streaks: Dictionary, _hearts: Dictionary, _players: Dictionary, reason: String) -> void:
		print("HOST observed match_ended: %s" % reason)
		state["done"] = true
	)

	mp_session.call("start_match", queue, settings)

	# Round 1: Client solves first
	var t := 0.0
	while int(state["round_wins"]) < 1 and t < 6.0:
		await create_timer(0.1).timeout
		t += 0.1
	var r1_winner: int = int(state["last_winner"])

	# Advance to Round 2 (restarts server timer); wait 0.4s so server timer sync ticks fire, then Host solves
	mp_session.call("request_next_round")
	await create_timer(0.4).timeout
	var w2: String = str(queue[1].get("word", "")).to_upper()
	mp_session.call("submit_guess", w2)

	t = 0.0
	while int(state["round_wins"]) < 2 and t < 5.0:
		await create_timer(0.1).timeout
		t += 0.1
	var r2_winner: int = int(state["last_winner"])

	mp_session.call("request_next_round")
	t = 0.0
	while not bool(state["done"]) and t < 5.0:
		await create_timer(0.1).timeout
		t += 0.1

	var ok: bool = bool(state["done"]) and int(state["round_wins"]) == 2 and r1_winner != 1 and r2_winner == 1
	print("HOST summary: wins=%d r1_winner=%d r2_winner=%d done=%s" % [int(state["round_wins"]), r1_winner, r2_winner, str(state["done"])])
	await create_timer(0.25).timeout
	mp_session.call("leave_room")
	quit(0 if ok else 1)


func _run_client(mp_session: Node) -> void:
	var state := {"joined": false, "rounds": 0, "ticks": 0, "match_done": false}

	mp_session.lobby_updated.connect(func(p_dict: Dictionary, _s: Dictionary) -> void:
		if p_dict.size() >= 2:
			state["joined"] = true
	)
	mp_session.round_started.connect(func(_idx: int, _tot: int, entry: Dictionary, _scram: Array, _boss: bool, _set: Dictionary) -> void:
		var current_word: String = str(entry.get("word", "")).to_upper()
		state["rounds"] = int(state["rounds"]) + 1
		var r_num: int = int(state["rounds"])
		print("CLIENT round_started idx=%d word=%s" % [r_num, current_word])
		if r_num == 1:
			mp_session.call("submit_guess", current_word)
	)
	mp_session.timer_synced.connect(func(_tl: float, _tot: float) -> void:
		state["ticks"] = int(state["ticks"]) + 1
	)
	mp_session.match_ended.connect(func(_sc: Dictionary, _st: Dictionary, _h: Dictionary, _p: Dictionary, reason: String) -> void:
		print("CLIENT observed match_ended: %s" % reason)
		state["match_done"] = true
	)

	var err: Error = mp_session.call("join_room", "GuestPlayer", "127.0.0.1:%d" % TEST_PORT)
	if err != OK:
		quit(1)
		return

	var t := 0.0
	while not bool(state["match_done"]) and t < 10.0:
		await create_timer(0.1).timeout
		t += 0.1

	var ok: bool = bool(state["joined"]) and int(state["rounds"]) == 2 and int(state["ticks"]) >= 1 and bool(state["match_done"])
	print("CLIENT summary: joined=%s rounds=%d ticks=%d match_done=%s" % [str(state["joined"]), int(state["rounds"]), int(state["ticks"]), str(state["match_done"])])
	mp_session.call("leave_room")
	quit(0 if ok else 1)
