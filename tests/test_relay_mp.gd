# res://tests/test_relay_mp.gd
# Two-instance Online WebSocket Relay E2E verification helper:
#   godot --headless --path . --script res://tests/test_relay_mp.gd -- --relay-host ws://127.0.0.1:8765 <code_file>
#   godot --headless --path . --script res://tests/test_relay_mp.gd -- --relay-join ws://127.0.0.1:8765 <code_file>
extends SceneTree


func _initialize() -> void:
	await process_frame
	var mp_session: Node = root.get_node("MatchSession")
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3 and args[0] == "--relay-host":
		await _run_relay_host(mp_session, args[1], args[2])
	elif args.size() >= 3 and args[0] == "--relay-join":
		await _run_relay_join(mp_session, args[1], args[2])
	else:
		push_error("Usage: -- --relay-host <ws_url> <code_file> | --relay-join <ws_url> <code_file>")
		quit(1)


func _run_relay_host(mp_session: Node, relay_url: String, code_file: String) -> void:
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
	var err: Error = mp_session.call("host_room", "RelayHost", settings, 7000, mp_session.TransportMode.ONLINE_RELAY, relay_url)
	if err != OK:
		push_error("Relay host_room failed: %s" % error_string(err))
		quit(1)
		return

	var wait_code := 0.0
	while str(mp_session.get("current_room_code")).is_empty() and wait_code < 8.0:
		await create_timer(0.1).timeout
		wait_code += 0.1

	var room_code := str(mp_session.get("current_room_code"))
	if room_code.is_empty():
		push_error("Relay host timed out waiting for room code")
		quit(1)
		return

	var f := FileAccess.open(code_file, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write room code file: %s" % code_file)
		quit(1)
		return
	f.store_string(room_code)
	f.close()
	print("RELAY HOST room_code=%s" % room_code)

	var wait_guest := 0.0
	while (mp_session.get("players") as Dictionary).size() < 2 and wait_guest < 10.0:
		await create_timer(0.1).timeout
		wait_guest += 0.1

	if (mp_session.get("players") as Dictionary).size() < 2:
		push_error("Relay host timed out waiting for guest")
		quit(1)
		return

	var main_script: Script = load("res://main.gd")
	var words: Array[Dictionary] = main_script.load_words_from_file("res://data/words.json")
	var queue: Array[Dictionary] = main_script.select_session_words(words, "All", "All", 2)

	var state := {"round_wins": 0, "last_winner": 0, "done": false}
	mp_session.round_finished.connect(func(winner_id: int, _wname: String, pts: int, _reason: String, _scores: Dictionary, _streaks: Dictionary, _hearts: Dictionary, _entry: Dictionary) -> void:
		print("RELAY HOST round_finished winner=%d pts=%d" % [winner_id, pts])
		state["round_wins"] = int(state["round_wins"]) + 1
		state["last_winner"] = winner_id
	)
	mp_session.match_ended.connect(func(_scores: Dictionary, _streaks: Dictionary, _hearts: Dictionary, _players: Dictionary, reason: String) -> void:
		print("RELAY HOST match_ended: %s" % reason)
		state["done"] = true
	)

	mp_session.call("start_match", queue, settings)

	var t := 0.0
	while int(state["round_wins"]) < 1 and t < 8.0:
		await create_timer(0.1).timeout
		t += 0.1
	var r1_winner := int(state["last_winner"])

	mp_session.call("request_next_round")
	await create_timer(0.5).timeout
	var w2 := str(queue[1].get("word", "")).to_upper()
	mp_session.call("submit_guess", w2)

	t = 0.0
	while int(state["round_wins"]) < 2 and t < 8.0:
		await create_timer(0.1).timeout
		t += 0.1
	var r2_winner := int(state["last_winner"])

	mp_session.call("request_next_round")
	t = 0.0
	while not bool(state["done"]) and t < 6.0:
		await create_timer(0.1).timeout
		t += 0.1

	var ok := bool(state["done"]) and int(state["round_wins"]) == 2 and r1_winner != 1 and r2_winner == 1
	print("RELAY HOST summary: wins=%d r1_winner=%d r2_winner=%d done=%s" % [int(state["round_wins"]), r1_winner, r2_winner, str(state["done"])])
	mp_session.call("leave_room")
	await create_timer(0.1).timeout
	quit(0 if ok else 1)


func _run_relay_join(mp_session: Node, relay_url: String, code_file: String) -> void:
	var room_code := ""
	var wait_f := 0.0
	while wait_f < 10.0:
		if FileAccess.file_exists(code_file):
			room_code = FileAccess.get_file_as_string(code_file).strip_edges()
			if room_code.length() >= 4:
				break
		await create_timer(0.1).timeout
		wait_f += 0.1

	if room_code.is_empty():
		push_error("Relay guest timed out waiting for room code file")
		quit(1)
		return

	var state := {"preview_ok": false, "joined": false, "rounds": 0, "ticks": 0, "match_done": false}
	mp_session.room_info_received.connect(func(info: Dictionary) -> void:
		var meta: Dictionary = info.get("metadata", {}) as Dictionary
		if bool(info.get("found", false)) and str(info.get("host_name", "")) == "RelayHost" and int(meta.get("timer_seconds", 0)) == 10 and int(meta.get("session_length", 0)) == 2:
			state["preview_ok"] = true
			print("RELAY GUEST room_info preview verified: host=%s players=%s/%s" % [str(info.get("host_name")), str(info.get("player_count")), str(info.get("max_players"))])
	)
	mp_session.query_room_info(room_code, relay_url)
	var wait_meta := 0.0
	while not bool(state["preview_ok"]) and wait_meta < 5.0:
		await create_timer(0.1).timeout
		wait_meta += 0.1
	if not bool(state["preview_ok"]):
		push_error("Relay guest failed room_info metadata preview before join")
		quit(1)
		return

	mp_session.lobby_updated.connect(func(p_dict: Dictionary, _s: Dictionary) -> void:
		if p_dict.size() >= 2:
			state["joined"] = true
	)
	mp_session.round_started.connect(func(_idx: int, _tot: int, entry: Dictionary, _scram: Array, _boss: bool, _set: Dictionary) -> void:
		var current_word := str(entry.get("word", "")).to_upper()
		state["rounds"] = int(state["rounds"]) + 1
		var r_num := int(state["rounds"])
		print("RELAY GUEST round_started idx=%d word=%s" % [r_num, current_word])
		if r_num == 1:
			mp_session.call("submit_guess", current_word)
	)
	mp_session.timer_synced.connect(func(_tl: float, _tot: float) -> void:
		state["ticks"] = int(state["ticks"]) + 1
	)
	mp_session.match_ended.connect(func(_sc: Dictionary, _st: Dictionary, _h: Dictionary, _p: Dictionary, reason: String) -> void:
		print("RELAY GUEST match_ended: %s" % reason)
		state["match_done"] = true
	)

	var err: Error = mp_session.call("join_room", "RelayGuest", room_code, mp_session.TransportMode.ONLINE_RELAY, relay_url)
	if err != OK:
		push_error("Relay join_room failed: %s" % error_string(err))
		quit(1)
		return

	var t := 0.0
	while not bool(state["match_done"]) and t < 12.0:
		await create_timer(0.1).timeout
		t += 0.1

	var ok := bool(state["preview_ok"]) and bool(state["joined"]) and int(state["rounds"]) == 2 and int(state["ticks"]) >= 1 and bool(state["match_done"])
	print("RELAY GUEST summary: preview_ok=%s joined=%s rounds=%d ticks=%d match_done=%s" % [str(state["preview_ok"]), str(state["joined"]), int(state["rounds"]), int(state["ticks"]), str(state["match_done"])])
	mp_session.call("leave_room")
	await create_timer(0.1).timeout
	quit(0 if ok else 1)
