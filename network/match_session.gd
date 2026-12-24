extends Node
## Autoload ("MatchSession") supporting both LAN ENet and Online WebSocket Relay
## multiplayer with server-authoritative rounds, synced timer, and first-correct-wins.

signal lobby_updated(players: Dictionary, host_settings: Dictionary)
signal room_info_received(info: Dictionary)
signal relay_availability_checked(available: bool, message: String)
signal connection_status_changed(status_text: String, is_connected: bool)
signal round_started(round_index: int, total_rounds: int, word_entry: Dictionary, scrambled_letters: Array, is_boss: bool, settings: Dictionary)
signal timer_synced(time_left: float, total_time: float)
signal auto_assist_received(slot_index: int, letter: String)
signal round_finished(winner_id: int, winner_name: String, points_awarded: int, reason: String, scores: Dictionary, streaks: Dictionary, hearts: Dictionary, word_entry: Dictionary)
signal player_penalized(peer_id: int, hearts_left: int, lockout_sec: float)
signal match_ended(scores: Dictionary, streaks: Dictionary, hearts: Dictionary, players: Dictionary, reason: String)
signal rematch_requested(host_name: String, settings: Dictionary)
signal rematch_status_updated(status_text: String)
signal rematch_declined_notice(decliner_names: PackedStringArray, remaining_count: int)
signal rematch_ready(settings: Dictionary)
signal rematch_cancelled(reason: String)
signal session_aborted(reason: String)
signal game_event_received(event: Dictionary)
signal connection_health_changed(is_weak: bool, reconnecting: bool, message: String)

enum TransportMode { LAN_ENET, ONLINE_RELAY }

const DEFAULT_PORT := 7000
const DEFAULT_RELAY_URL := "wss://vocab-game-relay-server.onrender.com"
const MAX_PLAYERS := 4
const TIMER_SYNC_INTERVAL := 1.0
const BASE_POINTS_BY_CEFR := {"A1": 60, "A2": 80, "B1": 100, "B2": 130, "C1": 160, "C2": 200}
const TIME_BONUS_PER_SEC := 5
const STREAK_STEP := 25
const MAX_STREAK_MULT := 5
const MANUAL_HINT_PENALTY := 0
const AUTO_HINT_PENALTY := 10
const MIN_WORD_SCORE := 25
const BOSS_MULTIPLIER := 2
const MAX_HEARTS := 3
const WRONG_LOCKOUT_SECONDS := 2.0
const COLLOCATIONS_MAX_ATTEMPTS := 2
const COLLOCATIONS_UNSOLVED_HOLD_SECONDS := 6.5
const COLLOCATIONS_MAX_REPEAT_SPOTLIGHTS := 3
const COLLOCATIONS_REPEAT_OFFSET := 3

var is_mp_active := false
var transport_mode: TransportMode = TransportMode.LAN_ENET
var relay_url := DEFAULT_RELAY_URL
var local_player_name := "Player 1"
var current_room_code := ""
var players: Dictionary = {}  # peer_id (int) -> { "name": String, "score": int, "streak": int, "best_streak": int, "hearts": int }
var host_settings: Dictionary = {}

var _ws_transport: WsRelayTransport
var _word_queue: Array[Dictionary] = []
var _match_roster: Dictionary = {}  # peer_id (int) -> full player record kept even if peer leaves midgame
var _match_in_progress := false
var _round_index := -1
var _round_active := false
var _round_resolved := false
var _round_time_left := 0.0
var _round_total_time := 20.0
var _sync_accum := 0.0
var _auto_assist_elapsed := 0.0
var _auto_assist_interval := 0.0
var _auto_assist_remaining := 0
var _revealed_positions: Array[bool] = []
var _semi_cursor := -1
var _peer_manual_hints: Dictionary = {}
var _peer_auto_hints: int = 0
var _peer_skipped: Dictionary = {}
var _active_word_entry: Dictionary = {}
var _wf_next_hint_tier := 1
var _claimed_grid_words: Dictionary = {}
var _sprint_board_stats: Dictionary = {}  # peer_id -> {"name": String, "words": Array[String], "points": int}
var _peer_best_attempts: Dictionary = {}
var _peer_attempts_left: Dictionary = {}
var _repeat_spotlights_used := 0
var _repeated_source_ids: Dictionary = {}
var _watch_pause_left := 0.0
var _feedback_advance_timer := 0.0
var _waiting_next_round := false
var _rematch_active := false
var _rematch_pending_peers: Array[int] = []
var _rematch_accepted_peers: Array[int] = []
var _rematch_declined_names: PackedStringArray = PackedStringArray()


func _ready() -> void:
	randomize()
	_ws_transport = WsRelayTransport.new()
	_ws_transport.name = "WsRelayTransport"
	add_child(_ws_transport)

	_ws_transport.room_hosted.connect(_on_ws_room_hosted)
	_ws_transport.joined_room.connect(_on_ws_joined_room)
	_ws_transport.peer_joined.connect(_on_ws_peer_joined)
	_ws_transport.peer_left.connect(_on_ws_peer_left)
	_ws_transport.peer_reconnecting.connect(_on_ws_peer_reconnecting)
	_ws_transport.peer_rejoined.connect(_on_ws_peer_rejoined)
	_ws_transport.weak_connection_changed.connect(_on_ws_weak_connection_changed)
	_ws_transport.reconnecting_changed.connect(_on_ws_reconnecting_changed)
	_ws_transport.packet_received.connect(_on_ws_packet_received)
	_ws_transport.room_info_received.connect(func(info: Dictionary) -> void: room_info_received.emit(info))
	_ws_transport.relay_availability_checked.connect(func(ok: bool, msg: String) -> void: relay_availability_checked.emit(ok, msg))
	_ws_transport.relay_probe_status.connect(func(msg: String) -> void: connection_status_changed.emit(msg, false))
	_ws_transport.transport_error.connect(_on_ws_error)
	_ws_transport.disconnected.connect(_on_ws_disconnected)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if not is_mp_active or not is_authority_host():
		return

	if _waiting_next_round:
		_feedback_advance_timer -= delta
		if _feedback_advance_timer <= 0.0:
			_waiting_next_round = false
			advance_to_next_round()
		return

	if not _round_active or _round_resolved:
		return

	if _watch_pause_left > 0.0:
		_watch_pause_left = maxf(0.0, _watch_pause_left - delta)
		if _watch_pause_left <= 0.0:
			_sync_accum = 0.0
			_broadcast_timer_sync()
		return

	var timer_enabled: bool = bool(host_settings.get("timer_enabled", true))
	if not timer_enabled:
		return

	_round_time_left = maxf(0.0, _round_time_left - delta)
	_sync_accum += delta
	if _sync_accum >= TIMER_SYNC_INTERVAL:
		_sync_accum = 0.0
		_broadcast_timer_sync()

	var game_type := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
	var auto_assist_mode := str(host_settings.get("auto_assist_mode", "random"))
	if game_type == "word_formation":
		if _round_total_time > 0.0:
			var elapsed := _round_total_time - _round_time_left
			if _wf_next_hint_tier == 1 and elapsed >= _round_total_time * 0.25:
				_trigger_wf_hint_tier(1, "pos")
			elif _wf_next_hint_tier == 2 and elapsed >= _round_total_time * 0.50:
				_trigger_wf_hint_tier(2, "affix")
			elif _wf_next_hint_tier == 3 and elapsed >= _round_total_time * 0.75:
				_trigger_wf_hint_tier(3, "pattern")
	elif auto_assist_mode != "off" and _auto_assist_remaining > 0 and _auto_assist_interval > 0.0:
		_auto_assist_elapsed += delta
		if _auto_assist_elapsed >= _auto_assist_interval:
			_auto_assist_elapsed -= _auto_assist_interval
			_trigger_server_auto_assist()

	if _round_time_left <= 0.0:
		_resolve_round_timeout()


func is_authority_host() -> bool:
	if not is_mp_active:
		return false
	if transport_mode == TransportMode.ONLINE_RELAY:
		return _ws_transport.is_host()
	return multiplayer.is_server()


func get_local_peer_id() -> int:
	if not is_mp_active:
		return 1
	if transport_mode == TransportMode.ONLINE_RELAY:
		return _ws_transport.get_local_peer_id()
	return multiplayer.get_unique_id()


func host_room(player_name: String, settings: Dictionary, port: int = DEFAULT_PORT, mode: TransportMode = TransportMode.LAN_ENET, custom_relay_url: String = "") -> Error:
	leave_room()
	transport_mode = mode
	if not custom_relay_url.strip_edges().is_empty():
		relay_url = WsRelayTransport.normalize_relay_url(custom_relay_url)
	local_player_name = player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Host"
	host_settings = settings.duplicate(true)

	if mode == TransportMode.ONLINE_RELAY:
		is_mp_active = true
		players.clear()
		players[1] = _make_player_record(local_player_name)
		var ws_err := _ws_transport.host_room(relay_url, local_player_name, host_settings)
		if ws_err != OK:
			is_mp_active = false
			connection_status_changed.emit("Relay server not available. Can only play Solo mode.", false)
			return ws_err
		if not WsRelayTransport.is_local_url(relay_url):
			connection_status_changed.emit("Connecting to cloud relay (may take up to 30s if waking)...", false)
		else:
			connection_status_changed.emit("Checking relay server...", false)
		return OK

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		connection_status_changed.emit("Cannot host on port %d: %s" % [port, error_string(err)], false)
		return err

	multiplayer.multiplayer_peer = peer
	is_mp_active = true
	players.clear()
	players[1] = _make_player_record(local_player_name)

	var host_ip := _detect_local_ip()
	current_room_code = encode_room_code(host_ip, port)
	print("MP host_room started code=%s ip=%s port=%d" % [current_room_code, host_ip, port])
	connection_status_changed.emit("Hosting Room %s (Local: %s:%d)" % [current_room_code, host_ip, port], true)
	lobby_updated.emit(players.duplicate(true), host_settings.duplicate(true))
	return OK


func join_room(player_name: String, code_or_address: String, mode: TransportMode = TransportMode.LAN_ENET, custom_relay_url: String = "") -> Error:
	leave_room()
	transport_mode = mode
	if not custom_relay_url.strip_edges().is_empty():
		relay_url = WsRelayTransport.normalize_relay_url(custom_relay_url)
	local_player_name = player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Guest"

	if mode == TransportMode.ONLINE_RELAY:
		var code := code_or_address.strip_edges().to_upper()
		if code.length() < 4:
			connection_status_changed.emit("Enter the 6-character relay room code.", false)
			return ERR_INVALID_PARAMETER
		is_mp_active = true
		current_room_code = code
		var ws_err := _ws_transport.join_room(relay_url, code, local_player_name)
		if ws_err != OK:
			is_mp_active = false
			connection_status_changed.emit("Relay error: %s" % error_string(ws_err), false)
			return ws_err
		connection_status_changed.emit("Joining room %s via relay..." % code, false)
		return OK

	var endpoint := decode_room_code(code_or_address)
	if endpoint.is_empty():
		connection_status_changed.emit("Invalid room code or IP address.", false)
		return ERR_INVALID_PARAMETER

	var address: String = str(endpoint["ip"])
	var port: int = int(endpoint["port"])
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		connection_status_changed.emit("Cannot join %s:%d: %s" % [address, port, error_string(err)], false)
		return err

	multiplayer.multiplayer_peer = peer
	is_mp_active = true
	current_room_code = code_or_address.strip_edges().to_upper()
	print("MP join_room connecting to %s:%d" % [address, port])
	connection_status_changed.emit("Connecting to %s:%d..." % [address, port], false)
	return OK


func leave_room() -> void:
	is_mp_active = false
	_round_active = false
	_round_resolved = false
	_waiting_next_round = false
	_rematch_active = false
	_rematch_pending_peers.clear()
	_rematch_accepted_peers.clear()
	_rematch_declined_names = PackedStringArray()
	players.clear()
	_match_roster.clear()
	_match_in_progress = false
	_word_queue.clear()
	current_room_code = ""
	if _ws_transport != null:
		_ws_transport.leave_gracefully()
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func check_relay_availability(custom_relay_url: String = "") -> Error:
	if not custom_relay_url.strip_edges().is_empty():
		relay_url = WsRelayTransport.normalize_relay_url(custom_relay_url)
	var err := _ws_transport.probe_relay(relay_url)
	if err != OK:
		relay_availability_checked.emit(false, "Relay server not available. Can only play Solo mode.")
	return err


func query_room_info(code: String, custom_relay_url: String = "") -> Error:
	if not custom_relay_url.strip_edges().is_empty():
		relay_url = WsRelayTransport.normalize_relay_url(custom_relay_url)
	var clean_code := code.strip_edges().to_upper()
	var err := _ws_transport.query_room_info(relay_url, clean_code)
	if err != OK:
		room_info_received.emit({
			"found": false,
			"code": clean_code,
			"unreachable": true,
			"message": "Relay server not available. Can only play Solo mode.",
		})
	return err


func update_host_settings(settings: Dictionary) -> void:
	host_settings = settings.duplicate(true)
	if is_mp_active and is_authority_host():
		_broadcast_lobby_sync()
		if transport_mode == TransportMode.ONLINE_RELAY:
			_ws_transport.update_room_metadata(host_settings)


func _format_filter_value(val: Variant) -> String:
	if val is Array:
		var arr := val as Array
		if arr.is_empty():
			return "All"
		var parts: PackedStringArray = PackedStringArray()
		for item: Variant in arr:
			var s := str(item).strip_edges()
			if s == "All":
				return "All"
			if not s.is_empty():
				parts.append(s)
		return "All" if parts.is_empty() else ", ".join(parts)
	var single := str(val).strip_edges()
	return "All" if single.is_empty() else single


func format_settings_summary(settings: Dictionary) -> String:
	return GameRegistry.format_settings_summary(settings)


func start_match(queue: Array[Dictionary], settings: Dictionary) -> void:
	if not is_mp_active or not is_authority_host():
		return
	host_settings = settings.duplicate(true)
	_word_queue = queue.duplicate(true)
	_round_index = -1
	_waiting_next_round = false
	_match_in_progress = true
	_repeat_spotlights_used = 0
	_repeated_source_ids.clear()
	_match_roster.clear()
	for pid: int in players.keys():
		var rec: Dictionary = players[pid]
		rec["score"] = 0
		rec["streak"] = 0
		rec["best_streak"] = 0
		rec["hearts"] = MAX_HEARTS
		rec["left"] = false
		rec["reconnecting"] = false
		var solved_list: Array[String] = []
		rec["solved_words"] = solved_list
		_match_roster[pid] = rec.duplicate(true)
	_broadcast_lobby_sync()
	advance_to_next_round()


func advance_to_next_round() -> void:
	if not is_mp_active or not is_authority_host():
		return
	_round_index += 1
	if _round_index >= _word_queue.size() or _count_alive_players() <= 0:
		_finish_match("Session complete!")
		return

	_active_word_entry = _word_queue[_round_index]
	var total_rounds := _word_queue.size()
	var is_boss := bool(_active_word_entry.get("round_is_boss", (_round_index == total_rounds - 1) or (total_rounds >= 10 and _round_index == 4)))
	var game_type := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
	var target_word: String = str(_active_word_entry.get("word", "")).to_upper()
	var scrambled: Array = build_scrambled_letters(target_word, _active_word_entry.get("distractors", []), is_boss) if game_type == "anagram" else []

	_round_resolved = false
	_round_active = true
	_peer_manual_hints.clear()
	_peer_skipped.clear()
	_peer_auto_hints = 0
	_claimed_grid_words.clear()
	_sprint_board_stats.clear()
	_peer_best_attempts.clear()
	_peer_attempts_left.clear()
	if game_type == "collocations":
		for pid_k: Variant in players.keys():
			_peer_attempts_left[int(pid_k)] = COLLOCATIONS_MAX_ATTEMPTS
	_watch_pause_left = 0.0
	if game_type == "pattern_spark":
		var seq_arr: Variant = _active_word_entry.get("sequence", [])
		var seq_len := (seq_arr as Array).size() if seq_arr is Array else 4
		_watch_pause_left = 0.35 + float(_active_word_entry.get("watch_step_sec", 0.44)) * float(seq_len)
	_sync_accum = 0.0

	var timer_enabled: bool = bool(host_settings.get("timer_enabled", true))
	var spec := GameRegistry.get_spec(game_type)
	var default_sec := int(spec.get("default_timer", 20))
	var round_timer_override := int(_active_word_entry.get("round_timer", 0))
	_round_total_time = float(round_timer_override) if round_timer_override > 0 else float(host_settings.get("timer_seconds", default_sec))
	_round_time_left = _round_total_time if timer_enabled else 0.0

	_revealed_positions.clear()
	for idx: int in range(target_word.length()):
		_revealed_positions.append(false)
	_semi_cursor = -1

	var auto_assist_mode := str(host_settings.get("auto_assist_mode", "random"))
	if game_type == "word_formation":
		_wf_next_hint_tier = 1 if (timer_enabled and auto_assist_mode != "off") else 4
		_auto_assist_remaining = 0
		_auto_assist_interval = 0.0
	elif timer_enabled and auto_assist_mode != "off" and target_word.length() > 1:
		var max_auto := mini(target_word.length() - 1, maxi(1, roundi(_round_total_time / 5.0)))
		_auto_assist_remaining = max_auto
		_auto_assist_interval = _round_total_time / float(max_auto + 1)
		_auto_assist_elapsed = 0.0
	else:
		_auto_assist_remaining = 0
		_auto_assist_interval = 0.0

	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({
			"op": "start_round",
			"round_idx": _round_index,
			"total_rounds": total_rounds,
			"word_entry": _active_word_entry,
			"scrambled": scrambled,
			"is_boss": is_boss,
			"settings": host_settings,
			"time_left": _round_time_left,
			"total_time": _round_total_time,
		})
	else:
		_rpc_start_round.rpc(_round_index, total_rounds, _active_word_entry, scrambled, is_boss, host_settings, _round_time_left, _round_total_time)


func submit_guess(guess: String) -> void:
	if not is_mp_active:
		return
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.send_to_host({"op": "submit_answer", "guess": guess})
	else:
		_rpc_submit_answer.rpc_id(1, guess)


func send_game_action(action: Dictionary) -> void:
	if not is_mp_active:
		return
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.send_to_host({"op": "game_action", "action": action})
	else:
		_rpc_game_action.rpc_id(1, action)


func _broadcast_game_event(event: Dictionary) -> void:
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({"op": "game_event", "event": event})
	else:
		_rpc_game_event.rpc(event)


func report_manual_hint() -> void:
	if not is_mp_active:
		return
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.send_to_host({"op": "manual_hint"})
	else:
		_rpc_report_manual_hint.rpc_id(1)


func submit_skip() -> void:
	if not is_mp_active:
		return
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.send_to_host({"op": "skip_round"})
	else:
		_rpc_skip_round.rpc_id(1)


func request_next_round() -> void:
	if is_mp_active and is_authority_host() and _waiting_next_round:
		_waiting_next_round = false
		advance_to_next_round()


func request_rematch(updated_settings: Dictionary = {}) -> void:
	if not is_mp_active or not is_authority_host():
		return
	if not updated_settings.is_empty():
		host_settings = updated_settings.duplicate(true)
	_rematch_pending_peers.clear()
	_rematch_accepted_peers.clear()
	_rematch_declined_names = PackedStringArray()
	for pid: Variant in players.keys():
		var peer_id := int(pid)
		if peer_id != 1:
			_rematch_pending_peers.append(peer_id)

	if _rematch_pending_peers.is_empty():
		_rematch_active = false
		rematch_cancelled.emit("No other players remain in the room.")
		return

	_rematch_active = true
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({
			"op": "rematch_invite",
			"host_name": local_player_name,
			"settings": host_settings,
		}, false)
	else:
		for peer_id: int in _rematch_pending_peers:
			_rpc_rematch_invite.rpc_id(peer_id, local_player_name, host_settings)
	rematch_status_updated.emit("Waiting for %d player(s) to respond..." % _rematch_pending_peers.size())


func respond_rematch(accepted: bool) -> void:
	if not is_mp_active or is_authority_host():
		return
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.send_to_host({"op": "rematch_reply", "accepted": accepted})
	else:
		_rpc_rematch_reply.rpc_id(1, accepted)


func _server_handle_rematch_reply(sender_id: int, accepted: bool) -> void:
	if not is_authority_host() or not _rematch_active:
		return
	if not _rematch_pending_peers.has(sender_id):
		return
	_rematch_pending_peers.erase(sender_id)
	if accepted:
		if not _rematch_accepted_peers.has(sender_id):
			_rematch_accepted_peers.append(sender_id)
	else:
		var pname := str((players.get(sender_id, {}) as Dictionary).get("name", "Player %d" % sender_id))
		_rematch_declined_names.append(pname)
		players.erase(sender_id)
		_broadcast_lobby_sync()
		if transport_mode == TransportMode.ONLINE_RELAY:
			_ws_transport.send_to_peer(sender_id, {"op": "rematch_bye"})
		else:
			_rpc_rematch_bye.rpc_id(sender_id)
	_evaluate_rematch_progress()


func _handle_rematch_peer_disconnect(peer_id: int, peer_name: String) -> void:
	if not is_authority_host() or not _rematch_active:
		return
	if _rematch_pending_peers.has(peer_id):
		_rematch_pending_peers.erase(peer_id)
		_rematch_declined_names.append(peer_name)
		_evaluate_rematch_progress()
	elif _rematch_accepted_peers.has(peer_id):
		_rematch_accepted_peers.erase(peer_id)
		_rematch_declined_names.append(peer_name)
		_evaluate_rematch_progress()


func _evaluate_rematch_progress() -> void:
	if not _rematch_active:
		return
	if not _rematch_pending_peers.is_empty():
		rematch_status_updated.emit("Waiting for %d more player(s)..." % _rematch_pending_peers.size())
		return
	_rematch_active = false
	if not _rematch_declined_names.is_empty():
		rematch_declined_notice.emit(_rematch_declined_names, _rematch_accepted_peers.size())
	if not _rematch_accepted_peers.is_empty():
		rematch_ready.emit(host_settings.duplicate(true))
	else:
		var reason := "Other players exited the match."
		if not _rematch_declined_names.is_empty():
			reason = "%s declined to play again." % ", ".join(_rematch_declined_names)
		rematch_cancelled.emit(reason)


func build_scrambled_letters(word_upper: String, distractors: Array, is_boss: bool) -> Array[String]:
	var letters: Array[String] = []
	for i: int in range(word_upper.length()):
		letters.append(word_upper.substr(i, 1))
	if is_boss:
		var extra_cap := mini(3, distractors.size())
		for i: int in range(extra_cap):
			letters.append(str(distractors[i]).to_upper())
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i: int in range(letters.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap_val: String = letters[i]
		letters[i] = letters[j]
		letters[j] = swap_val
	if letters.size() > 1:
		var joined := "".join(letters)
		if joined == word_upper:
			var tmp: String = letters[0]
			letters[0] = letters[letters.size() - 1]
			letters[letters.size() - 1] = tmp
	return letters


func encode_room_code(ip: String, port: int) -> String:
	var parts := ip.strip_edges().split(".")
	if parts.size() != 4:
		return "%s:%d" % [ip, port]
	var hex_ip := ""
	for p: String in parts:
		if not p.is_valid_int():
			return "%s:%d" % [ip, port]
		var octet := clampi(p.to_int(), 0, 255)
		hex_ip += "%02X" % octet
	return "%s-%04X" % [hex_ip, clampi(port, 1, 65535)]


func decode_room_code(raw: String) -> Dictionary:
	var cleaned := raw.strip_edges()
	if cleaned.is_empty():
		return {}
	if cleaned.to_lower() == "localhost":
		return {"ip": "127.0.0.1", "port": DEFAULT_PORT}
	if cleaned.contains(":"):
		var hp := cleaned.split(":")
		if hp.size() == 2 and hp[1].is_valid_int():
			return {"ip": hp[0], "port": hp[1].to_int()}
		return {}
	if cleaned.contains("."):
		return {"ip": cleaned, "port": DEFAULT_PORT}

	var upper := cleaned.to_upper()
	var segs := upper.split("-")
	if segs.size() == 2 and segs[0].length() == 8 and segs[1].length() == 4:
		var ip_octets: PackedStringArray = []
		for i: int in range(0, 8, 2):
			var chunk := segs[0].substr(i, 2)
			if not chunk.is_valid_hex_number(false):
				return {}
			ip_octets.append(str(("0x" + chunk).hex_to_int()))
		if not segs[1].is_valid_hex_number(false):
			return {}
		var port_val := ("0x" + segs[1]).hex_to_int()
		return {"ip": ".".join(ip_octets), "port": port_val}
	return {}


static func is_word_formation_guess_correct(entry: Dictionary, guess: String) -> bool:
	var clean := guess.strip_edges().to_upper()
	if clean.is_empty():
		return false
	if clean == str(entry.get("word", "")).to_upper():
		return true
	var accepted: Variant = entry.get("accepted", [])
	if accepted is Array:
		for alt: Variant in (accepted as Array):
			if clean == str(alt).strip_edges().to_upper():
				return true
	return false


func compute_turn_score(cefr: String, timer_enabled: bool, time_left: float, next_streak: int, manual_hints: int, auto_hints: int, is_boss: bool) -> int:
	var base: int = int(BASE_POINTS_BY_CEFR.get(cefr, 100))
	var time_bonus := roundi(time_left * TIME_BONUS_PER_SEC) if timer_enabled else 0
	var streak_bonus := mini(next_streak, MAX_STREAK_MULT) * STREAK_STEP
	var raw := base + time_bonus + streak_bonus - (manual_hints * MANUAL_HINT_PENALTY) - (auto_hints * AUTO_HINT_PENALTY)
	return maxi(MIN_WORD_SCORE, raw) * (BOSS_MULTIPLIER if is_boss else 1)


func pick_next_reveal_index(mode: String, revealed: Array[bool], semi_cursor: int) -> Dictionary:
	var candidates: Array[int] = []
	for i: int in range(revealed.size()):
		if not revealed[i]:
			candidates.append(i)
	if candidates.is_empty():
		return {"index": -1, "next_cursor": -1}

	if mode == "semi_order":
		if semi_cursor >= 0 and semi_cursor < revealed.size() and not revealed[semi_cursor]:
			return {"index": semi_cursor, "next_cursor": semi_cursor + 1}
		var pick: int = candidates[randi() % candidates.size()]
		return {"index": pick, "next_cursor": pick + 1}

	var rand_pick: int = candidates[randi() % candidates.size()]
	return {"index": rand_pick, "next_cursor": -1}


func _make_player_record(p_name: String) -> Dictionary:
	var solved_list: Array[String] = []
	return {
		"name": p_name,
		"score": 0,
		"streak": 0,
		"best_streak": 0,
		"hearts": MAX_HEARTS,
		"left": false,
		"reconnecting": false,
		"solved_words": solved_list,
	}


func _detect_local_ip() -> String:
	for addr: String in IP.get_local_addresses():
		if addr.contains(".") and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			return addr
	return "127.0.0.1"


func _count_alive_players() -> int:
	return players.size()


func _broadcast_lobby_sync() -> void:
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({"op": "sync_lobby", "players": players, "settings": host_settings})
	else:
		_rpc_sync_lobby.rpc(players, host_settings)


func _broadcast_timer_sync() -> void:
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({"op": "sync_timer", "time_left": _round_time_left, "total_time": _round_total_time})
	else:
		_rpc_sync_timer.rpc(_round_time_left, _round_total_time)


func _trigger_wf_hint_tier(tier: int, kind: String) -> void:
	_wf_next_hint_tier = tier + 1
	_peer_auto_hints += 1
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({"op": "auto_assist", "slot_index": tier, "letter": kind})
	else:
		_rpc_auto_assist.rpc(tier, kind)


func _trigger_server_auto_assist() -> void:
	var mode := str(host_settings.get("auto_assist_mode", "random"))
	var pick_info := pick_next_reveal_index(mode, _revealed_positions, _semi_cursor)
	var slot_idx := int(pick_info.get("index", -1))
	if slot_idx == -1:
		return
	_revealed_positions[slot_idx] = true
	_semi_cursor = int(pick_info.get("next_cursor", -1))
	_auto_assist_remaining -= 1
	_peer_auto_hints += 1
	var target_word: String = str(_active_word_entry.get("word", "")).to_upper()
	var letter := target_word.substr(slot_idx, 1)
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({"op": "auto_assist", "slot_index": slot_idx, "letter": letter})
	else:
		_rpc_auto_assist.rpc(slot_idx, letter)


func _resolve_round_timeout() -> void:
	_round_resolved = true
	_round_active = false
	var game_type := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
	var is_boss := bool(_active_word_entry.get("round_is_boss", (_round_index == _word_queue.size() - 1) or (_word_queue.size() >= 10 and _round_index == 4)))

	if game_type == "grid_hunt":
		var top_pid := 0
		var top_pts := -1
		for pid: int in players.keys():
			var b_pts := int((_sprint_board_stats.get(pid, {}) as Dictionary).get("points", 0))
			if b_pts > top_pts:
				top_pts = b_pts
				top_pid = pid
		if top_pts <= 0:
			top_pid = 0
			top_pts = 0
		var top_name := str(players.get(top_pid, {}).get("name", "Sprint")) if top_pid > 0 else "Time Up"
		_broadcast_round_finished(top_pid, top_name, maxi(0, top_pts), "sprint_done")
		return

	var closest := GameRegistry.resolve_timeout(game_type, _active_word_entry, _peer_best_attempts, is_boss)
	if not closest.is_empty():
		var win_pid := int(closest["peer_id"])
		var pts := int(closest["points"])
		if players.has(win_pid):
			players[win_pid]["score"] = int(players[win_pid].get("score", 0)) + pts
			var solved_arr: Array = players[win_pid].get("solved_words", [])
			solved_arr.append("%s (%d)" % [str(_active_word_entry.get("word", "")), int(closest["value"])])
			players[win_pid]["solved_words"] = solved_arr
			_sync_player_to_roster(win_pid)
		for pid: int in players.keys():
			players[pid]["streak"] = 0
		_broadcast_round_finished(win_pid, str(players.get(win_pid, {}).get("name", "Player")), pts, str(closest["reason"]))
		return

	for pid: int in players.keys():
		players[pid]["streak"] = 0
	_broadcast_round_finished(0, "Time Up", 0, "timeout")


func _broadcast_round_finished(winner_id: int, winner_name: String, points: int, reason: String) -> void:
	if _ws_transport != null:
		_ws_transport.set_round_monitor_active(false)
	var round_gid := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
	var broadcast_entry := _active_word_entry.duplicate(true)
	if round_gid == "grid_hunt":
		var full_stats := _sprint_board_stats.duplicate(true)
		for pid: int in players.keys():
			if not full_stats.has(pid):
				full_stats[pid] = {"name": str(players[pid].get("name", "Player")), "words": [], "points": 0}
		broadcast_entry["board_stats"] = full_stats

	var hold_sec := 3.5
	if round_gid == "collocations" and winner_id <= 0 and (reason == "timeout" or reason == "all_missed"):
		hold_sec = COLLOCATIONS_UNSOLVED_HOLD_SECONDS
		broadcast_entry["feedback_hold_sec"] = hold_sec
		broadcast_entry["repeat_scheduled"] = _schedule_repeat_spotlight_if_eligible(_active_word_entry)

	var scores := {}
	var streaks := {}
	var hearts := {}
	for pid: int in players.keys():
		scores[pid] = int(players[pid].get("score", 0))
		streaks[pid] = int(players[pid].get("streak", 0))
		hearts[pid] = int(players[pid].get("hearts", MAX_HEARTS))
	_waiting_next_round = true
	_feedback_advance_timer = hold_sec
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({
			"op": "round_finished",
			"winner_id": winner_id,
			"winner_name": winner_name,
			"points": points,
			"reason": reason,
			"scores": scores,
			"streaks": streaks,
			"hearts": hearts,
			"word_entry": broadcast_entry,
		})
	else:
		_rpc_round_finished.rpc(winner_id, winner_name, points, reason, scores, streaks, hearts, broadcast_entry)


func _finish_match(reason: String) -> void:
	_round_active = false
	_round_resolved = true
	_waiting_next_round = false
	_match_in_progress = false
	if _ws_transport != null:
		_ws_transport.set_round_monitor_active(false)
	for pid_active: int in players.keys():
		if bool(players[pid_active].get("reconnecting", false)):
			players[pid_active]["reconnecting"] = false
			players[pid_active]["left"] = true
			_archive_leaver_if_needed(pid_active)
	var final_players := _build_final_players_snapshot()
	var scores := {}
	var streaks := {}
	var hearts := {}
	for pid: int in final_players.keys():
		scores[pid] = int(final_players[pid].get("score", 0))
		streaks[pid] = int(final_players[pid].get("best_streak", 0))
		hearts[pid] = int(final_players[pid].get("hearts", 0))
	if transport_mode == TransportMode.ONLINE_RELAY:
		_ws_transport.broadcast_from_host({
			"op": "match_ended",
			"scores": scores,
			"streaks": streaks,
			"hearts": hearts,
			"players": final_players,
			"reason": reason,
		})
	else:
		_rpc_match_ended.rpc(scores, streaks, hearts, final_players, reason)


func _build_final_players_snapshot() -> Dictionary:
	var out := {}
	for pid: Variant in _match_roster.keys():
		out[int(pid)] = (_match_roster[pid] as Dictionary).duplicate(true)
	for pid: Variant in players.keys():
		out[int(pid)] = (players[pid] as Dictionary).duplicate(true)
	return out


func _sync_player_to_roster(pid: int) -> void:
	if _match_in_progress and players.has(pid):
		_match_roster[pid] = (players[pid] as Dictionary).duplicate(true)


func _archive_leaver_if_needed(pid: int) -> void:
	if _match_in_progress and players.has(pid):
		var rec := (players[pid] as Dictionary).duplicate(true)
		rec["left"] = true
		_match_roster[pid] = rec


func _server_handle_submit_answer(sender: int, guess: String) -> void:
	if not _round_active or _round_resolved or not players.has(sender):
		return
	var game_type := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
	if GameRegistry.is_multi_claim(game_type):
		_server_handle_grid_claim(sender, guess)
		return
	var target := str(_active_word_entry.get("word", "")).to_upper()
	var clean_guess := guess.strip_edges()
	if game_type == "collocations" and int(_peer_attempts_left.get(sender, COLLOCATIONS_MAX_ATTEMPTS)) <= 0:
		return
	var vres := GameRegistry.validate_submission(game_type, _active_word_entry, clean_guess)
	var is_correct := bool(vres.get("ok", false))
	var p_rec: Dictionary = players[sender]

	if not is_correct and game_type == "math_forge" and bool(_active_word_entry.get("allow_closest", false)):
		var is_boss_mf := bool(_active_word_entry.get("round_is_boss", (_round_index == _word_queue.size() - 1) or (_word_queue.size() >= 10 and _round_index == 4)))
		var closest_check := MathForgeLogic.score_closest_timeout(_active_word_entry, clean_guess, is_boss_mf)
		if bool(closest_check["ok"]):
			_peer_best_attempts[sender] = clean_guess

	if is_correct:
		_round_resolved = true
		_round_active = false
		var next_streak := int(p_rec.get("streak", 0)) + 1
		p_rec["streak"] = next_streak
		p_rec["best_streak"] = maxi(int(p_rec.get("best_streak", 0)), next_streak)
		var is_boss := bool(_active_word_entry.get("round_is_boss", (_round_index == _word_queue.size() - 1) or (_word_queue.size() >= 10 and _round_index == 4)))
		var timer_enabled := bool(host_settings.get("timer_enabled", true))
		var manual_hints := int(_peer_manual_hints.get(sender, 0))
		var pts := compute_turn_score(
			str(_active_word_entry.get("cefr", "B1")),
			timer_enabled,
			_round_time_left,
			next_streak,
			manual_hints,
			_peer_auto_hints,
			is_boss
		)
		p_rec["score"] = int(p_rec.get("score", 0)) + pts
		var solved_arr: Array = p_rec.get("solved_words", [])
		solved_arr.append(target)
		p_rec["solved_words"] = solved_arr
		_sync_player_to_roster(sender)
		for pid: int in players.keys():
			if pid != sender:
				players[pid]["streak"] = 0
				_sync_player_to_roster(pid)
		_broadcast_round_finished(sender, str(p_rec.get("name", "Player")), pts, "solved")
	else:
		p_rec["streak"] = 0
		var lockout := WRONG_LOCKOUT_SECONDS
		var param_left := int(p_rec.get("hearts", MAX_HEARTS))
		if game_type == "collocations":
			param_left = maxi(0, int(_peer_attempts_left.get(sender, COLLOCATIONS_MAX_ATTEMPTS)) - 1)
			_peer_attempts_left[sender] = param_left
		if transport_mode == TransportMode.ONLINE_RELAY:
			_ws_transport.broadcast_from_host({
				"op": "player_penalized",
				"peer_id": sender,
				"hearts_left": param_left,
				"lockout": lockout,
			})
		else:
			_rpc_player_penalized.rpc(sender, param_left, lockout)
		if game_type == "collocations" and _all_collocations_players_exhausted():
			_round_resolved = true
			_round_active = false
			_broadcast_round_finished(0, "All Missed", 0, "all_missed")


func _schedule_repeat_spotlight_if_eligible(entry: Dictionary) -> bool:
	if _repeat_spotlights_used >= COLLOCATIONS_MAX_REPEAT_SPOTLIGHTS:
		return false
	if bool(entry.get("is_repeat_spotlight", false)):
		return false
	var source_id := str(entry.get("source_id", entry.get("id", ""))).strip_edges()
	if source_id.is_empty() or _repeated_source_ids.has(source_id):
		return false
	_repeated_source_ids[source_id] = true
	_repeat_spotlights_used += 1
	var rep_entry := CollocationsLogic.prepare_round_entry(entry, false, true)
	if entry.has("round_game_id"):
		rep_entry["round_game_id"] = "collocations"
	if entry.has("round_timer"):
		rep_entry["round_timer"] = int(entry.get("round_timer", 10))
	rep_entry["round_is_boss"] = false
	var insert_idx := mini(_word_queue.size(), _round_index + 1 + COLLOCATIONS_REPEAT_OFFSET)
	_word_queue.insert(insert_idx, rep_entry)
	return true


func _all_collocations_players_exhausted() -> bool:
	if players.is_empty():
		return false
	for pid_k: Variant in players.keys():
		var rec: Dictionary = players[pid_k]
		if bool(rec.get("left", false)) or bool(rec.get("reconnecting", false)):
			continue
		if int(_peer_attempts_left.get(int(pid_k), COLLOCATIONS_MAX_ATTEMPTS)) > 0:
			return false
	return true


func get_word_queue() -> Array[Dictionary]:
	return _word_queue.duplicate(true)


func get_peer_attempts_left(peer_id: int) -> int:
	return int(_peer_attempts_left.get(peer_id, COLLOCATIONS_MAX_ATTEMPTS))


func _server_handle_game_action(sender: int, action: Dictionary) -> void:
	if not _round_active or _round_resolved or not players.has(sender):
		return
	var kind := str(action.get("kind", ""))
	if kind == "best_attempt":
		_peer_best_attempts[sender] = str(action.get("payload", ""))
	elif kind == "grid_claim":
		_server_handle_grid_claim(sender, str(action.get("payload", "")))


func _server_handle_grid_claim(sender: int, path_csv: String) -> void:
	if not _round_active or _round_resolved or not players.has(sender):
		return
	var path := GridHuntLogic.parse_path_csv(path_csv)
	var grid_raw: Variant = _active_word_entry.get("grid", [])
	var grid: Array = grid_raw if grid_raw is Array else []
	var vres := GridHuntLogic.validate_path(grid, path)
	if not bool(vres["ok"]):
		_broadcast_game_event({"kind": "grid_rejected", "peer_id": sender, "reason": str(vres["reason"])})
		return
	var word_up := str(vres["word"]).to_upper()
	if _claimed_grid_words.has(word_up):
		_broadcast_game_event({"kind": "grid_rejected", "peer_id": sender, "reason": "'%s' already claimed!" % word_up})
		return

	_claimed_grid_words[word_up] = sender
	var hit_bonus := GridHuntLogic.path_hits_bonus(path, int(_active_word_entry.get("bonus_idx", -1)))
	var pts := GridHuntLogic.score_word(word_up.length(), hit_bonus)
	var p_rec: Dictionary = players[sender]
	p_rec["score"] = int(p_rec.get("score", 0)) + pts
	var solved_arr: Array = p_rec.get("solved_words", [])
	solved_arr.append(word_up)
	p_rec["solved_words"] = solved_arr
	var b_rec: Dictionary = _sprint_board_stats.get(sender, {"name": str(p_rec.get("name", "Player")), "words": [], "points": 0})
	var b_words: Array = b_rec.get("words", [])
	b_words.append(word_up)
	b_rec["words"] = b_words
	b_rec["points"] = int(b_rec.get("points", 0)) + pts
	b_rec["name"] = str(p_rec.get("name", "Player"))
	_sprint_board_stats[sender] = b_rec
	_sync_player_to_roster(sender)

	var scores := {}
	for pid: int in players.keys():
		scores[pid] = int(players[pid].get("score", 0))
	_broadcast_game_event({
		"kind": "grid_claim",
		"word": word_up,
		"owner_id": sender,
		"owner_name": str(p_rec.get("name", "Player")),
		"points": pts,
		"scores": scores,
	})


func _server_handle_skip(sender: int) -> void:
	if not _round_active or _round_resolved:
		return
	_peer_skipped[sender] = true
	if players.has(sender):
		players[sender]["streak"] = 0
	var active_peers := 0
	for pid: int in players.keys():
		if not bool(players[pid].get("reconnecting", false)):
			active_peers += 1
	if _peer_skipped.size() >= maxi(1, active_peers):
		_round_resolved = true
		_round_active = false
		_broadcast_round_finished(0, "Skipped", 0, "skipped")


# --- WebSocket Relay Callbacks ---

func _on_ws_room_hosted(code: String) -> void:
	current_room_code = code
	print("WS host_room started code=%s" % code)
	connection_status_changed.emit("Hosting Online Room: %s" % code, true)
	lobby_updated.emit(players.duplicate(true), host_settings.duplicate(true))


func _on_ws_joined_room(code: String, _pid: int) -> void:
	current_room_code = code
	print("WS joined_room code=%s" % code)
	connection_status_changed.emit("Connected to Online Room %s!" % code, true)
	_ws_transport.send_to_host({"op": "register", "name": local_player_name})


func _on_ws_peer_joined(peer_id: int, peer_name: String) -> void:
	if not is_authority_host():
		return
	players[peer_id] = _make_player_record(peer_name)
	_broadcast_lobby_sync()


func _on_ws_peer_reconnecting(peer_id: int, peer_name: String) -> void:
	if not is_authority_host():
		return
	if players.has(peer_id):
		players[peer_id]["reconnecting"] = true
		_sync_player_to_roster(peer_id)
		_broadcast_lobby_sync()
		connection_health_changed.emit(false, false, "%s has a weak connection (reconnecting for next round)." % peer_name)


func _on_ws_peer_rejoined(peer_id: int, peer_name: String) -> void:
	if not is_authority_host():
		return
	if players.has(peer_id):
		players[peer_id]["reconnecting"] = false
		players[peer_id]["left"] = false
		players[peer_id]["name"] = peer_name
		_sync_player_to_roster(peer_id)
	else:
		players[peer_id] = _make_player_record(peer_name)
	_broadcast_lobby_sync()
	_ws_transport.send_to_peer(peer_id, {
		"op": "round_catchup",
		"round_idx": _round_index,
		"round_active": _round_active,
		"waiting_next": _waiting_next_round,
	})
	connection_health_changed.emit(false, false, "%s reconnected!" % peer_name)


func _on_ws_weak_connection_changed(is_weak: bool, message: String) -> void:
	connection_health_changed.emit(is_weak, false, message)


func _on_ws_reconnecting_changed(active: bool, message: String) -> void:
	connection_health_changed.emit(active, active, message)


func _on_ws_peer_left(peer_id: int) -> void:
	if not is_mp_active:
		return
	var left_name := str((players.get(peer_id, {}) as Dictionary).get("name", "Player %d" % peer_id))
	if is_authority_host():
		_archive_leaver_if_needed(peer_id)
	players.erase(peer_id)
	if is_authority_host():
		_handle_rematch_peer_disconnect(peer_id, left_name)
		_broadcast_lobby_sync()
		if (_round_active or _waiting_next_round) and players.size() <= 1:
			_finish_match("Opponent disconnected.")
		elif _round_active and not _round_resolved and GameRegistry.resolve_round_game_id(host_settings, _active_word_entry) == "collocations" and _all_collocations_players_exhausted():
			_round_resolved = true
			_round_active = false
			_broadcast_round_finished(0, "All Missed", 0, "all_missed")


func _on_ws_error(message: String) -> void:
	leave_room()
	connection_status_changed.emit(message, false)


func _on_ws_disconnected(reason: String) -> void:
	if not is_mp_active:
		return
	leave_room()
	session_aborted.emit(reason)


func _on_ws_packet_received(sender_id: int, payload: Dictionary) -> void:
	var op := str(payload.get("op", ""))
	if is_authority_host():
		match op:
			"register":
				var clean := str(payload.get("name", "Player")).strip_edges()
				if clean.is_empty():
					clean = "Player %d" % sender_id
				players[sender_id] = _make_player_record(clean)
				_broadcast_lobby_sync()
				return
			"manual_hint":
				if _round_active and not _round_resolved:
					_peer_manual_hints[sender_id] = int(_peer_manual_hints.get(sender_id, 0)) + 1
				return
			"submit_answer":
				_server_handle_submit_answer(sender_id, str(payload.get("guess", "")))
				return
			"game_action":
				var act_var: Variant = payload.get("action", {})
				if act_var is Dictionary:
					_server_handle_game_action(sender_id, act_var as Dictionary)
				return
			"skip_round":
				_server_handle_skip(sender_id)
				return
			"rematch_reply":
				_server_handle_rematch_reply(sender_id, bool(payload.get("accepted", false)))
				return

	# Authority -> client handlers (also runs locally on host via call_local simulation)
	match op:
		"rematch_invite":
			if not is_authority_host():
				var inv_settings: Dictionary = (payload.get("settings", host_settings) as Dictionary).duplicate(true)
				host_settings = inv_settings
				rematch_requested.emit(str(payload.get("host_name", "Host")), inv_settings)
		"rematch_bye":
			if not is_authority_host():
				leave_room()
				session_aborted.emit("Left the room after match.")
		"sync_lobby":
			players = _normalize_players_dict(payload.get("players", {}))
			host_settings = (payload.get("settings", {}) as Dictionary).duplicate(true)
			lobby_updated.emit(players.duplicate(true), host_settings.duplicate(true))
		"start_round":
			host_settings = (payload.get("settings", {}) as Dictionary).duplicate(true)
			var entry: Dictionary = (payload.get("word_entry", {}) as Dictionary).duplicate(true)
			_active_word_entry = entry.duplicate(true)
			var scram: Array = payload.get("scrambled", [])
			if _ws_transport != null:
				_ws_transport.set_round_monitor_active(not is_authority_host())
			round_started.emit(
				int(payload.get("round_idx", 0)),
				int(payload.get("total_rounds", 0)),
				entry,
				scram,
				bool(payload.get("is_boss", false)),
				host_settings
			)
			timer_synced.emit(float(payload.get("time_left", 0.0)), float(payload.get("total_time", 20.0)))
		"round_catchup":
			connection_health_changed.emit(false, false, "Reconnected! Participating automatically on the next round...")
		"sync_timer":
			timer_synced.emit(float(payload.get("time_left", 0.0)), float(payload.get("total_time", 20.0)))
		"auto_assist":
			auto_assist_received.emit(int(payload.get("slot_index", 0)), str(payload.get("letter", "")))
		"player_penalized":
			var pid := int(payload.get("peer_id", 0))
			var hl := int(payload.get("hearts_left", MAX_HEARTS))
			if players.has(pid) and GameRegistry.resolve_round_game_id(host_settings, _active_word_entry) != "collocations":
				players[pid]["hearts"] = hl
			player_penalized.emit(pid, hl, float(payload.get("lockout", 0.0)))
		"round_finished":
			if _ws_transport != null:
				_ws_transport.set_round_monitor_active(false)
			var sc := _normalize_int_map(payload.get("scores", {}))
			var st := _normalize_int_map(payload.get("streaks", {}))
			var ht := _normalize_int_map(payload.get("hearts", {}))
			for pid: int in sc.keys():
				if players.has(pid):
					players[pid]["score"] = sc[pid]
					players[pid]["streak"] = int(st.get(pid, 0))
					players[pid]["hearts"] = int(ht.get(pid, MAX_HEARTS))
			round_finished.emit(
				int(payload.get("winner_id", 0)),
				str(payload.get("winner_name", "")),
				int(payload.get("points", 0)),
				str(payload.get("reason", "")),
				sc,
				st,
				ht,
				(payload.get("word_entry", {}) as Dictionary).duplicate(true)
			)
		"match_ended":
			if _ws_transport != null:
				_ws_transport.set_round_monitor_active(false)
			players = _normalize_players_dict(payload.get("players", {}))
			var sc := _normalize_int_map(payload.get("scores", {}))
			var st := _normalize_int_map(payload.get("streaks", {}))
			var ht := _normalize_int_map(payload.get("hearts", {}))
			match_ended.emit(sc, st, ht, players.duplicate(true), str(payload.get("reason", "")))
		"game_event":
			var ev_var: Variant = payload.get("event", {})
			if ev_var is Dictionary:
				_handle_client_game_event((ev_var as Dictionary).duplicate(true))


func _normalize_int_map(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for k: Variant in (raw as Dictionary).keys():
			out[int(k)] = int((raw as Dictionary)[k])
	return out


func _normalize_players_dict(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for k: Variant in (raw as Dictionary).keys():
			var rec: Dictionary = ((raw as Dictionary)[k] as Dictionary).duplicate(true)
			rec["score"] = int(rec.get("score", 0))
			rec["streak"] = int(rec.get("streak", 0))
			rec["best_streak"] = int(rec.get("best_streak", 0))
			rec["hearts"] = int(rec.get("hearts", MAX_HEARTS))
			rec["left"] = bool(rec.get("left", false))
			rec["reconnecting"] = bool(rec.get("reconnecting", false))
			var sw_raw: Variant = rec.get("solved_words", [])
			var sw_out: Array[String] = []
			if sw_raw is Array:
				for item: Variant in (sw_raw as Array):
					sw_out.append(str(item))
			rec["solved_words"] = sw_out
			out[int(k)] = rec
	return out


# --- ENet Callbacks & RPCs ---

func _on_peer_connected(id: int) -> void:
	print("MP peer_connected ", id)


func _on_peer_disconnected(id: int) -> void:
	print("MP peer_disconnected ", id)
	if not is_mp_active or transport_mode != TransportMode.LAN_ENET:
		return
	var left_name := str((players.get(id, {}) as Dictionary).get("name", "Player %d" % id))
	if multiplayer.is_server():
		_archive_leaver_if_needed(id)
	players.erase(id)
	if multiplayer.is_server():
		_handle_rematch_peer_disconnect(id, left_name)
		_rpc_sync_lobby.rpc(players, host_settings)
		if (_round_active or _waiting_next_round) and players.size() <= 1:
			_finish_match("Opponent disconnected.")
		elif _round_active and not _round_resolved and GameRegistry.resolve_round_game_id(host_settings, _active_word_entry) == "collocations" and _all_collocations_players_exhausted():
			_round_resolved = true
			_round_active = false
			_broadcast_round_finished(0, "All Missed", 0, "all_missed")


func _on_connected_to_server() -> void:
	print("MP connected_to_server")
	connection_status_changed.emit("Connected to room %s!" % current_room_code, true)
	_rpc_register_player.rpc_id(1, local_player_name)


func _on_connection_failed() -> void:
	print("MP connection_failed")
	leave_room()
	connection_status_changed.emit("Connection failed. Check room code / host IP.", false)


func _on_server_disconnected() -> void:
	print("MP server_disconnected")
	leave_room()
	session_aborted.emit("Host disconnected from the match.")


@rpc("any_peer", "call_local", "reliable")
func _rpc_register_player(p_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	var clean_name := p_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Player %d" % sender
	players[sender] = _make_player_record(clean_name)
	_rpc_sync_lobby.rpc(players, host_settings)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_lobby(synced_players: Dictionary, synced_settings: Dictionary) -> void:
	players = synced_players.duplicate(true)
	host_settings = synced_settings.duplicate(true)
	lobby_updated.emit(players.duplicate(true), host_settings.duplicate(true))


@rpc("authority", "call_local", "reliable")
func _rpc_start_round(round_idx: int, total_rounds: int, word_entry: Dictionary, scrambled: Array, is_boss: bool, settings: Dictionary, time_left: float, total_time: float) -> void:
	host_settings = settings.duplicate(true)
	_active_word_entry = word_entry.duplicate(true)
	round_started.emit(round_idx, total_rounds, word_entry, scrambled, is_boss, settings)
	timer_synced.emit(time_left, total_time)


@rpc("authority", "call_local", "unreliable_ordered")
func _rpc_sync_timer(time_left: float, total_time: float) -> void:
	timer_synced.emit(time_left, total_time)


@rpc("authority", "call_local", "reliable")
func _rpc_auto_assist(slot_index: int, letter: String) -> void:
	auto_assist_received.emit(slot_index, letter)


@rpc("any_peer", "call_local", "reliable")
func _rpc_report_manual_hint() -> void:
	if not multiplayer.is_server() or not _round_active or _round_resolved:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	_peer_manual_hints[sender] = int(_peer_manual_hints.get(sender, 0)) + 1


@rpc("any_peer", "call_local", "reliable")
func _rpc_submit_answer(guess: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	_server_handle_submit_answer(sender, guess)


@rpc("any_peer", "call_local", "reliable")
func _rpc_game_action(action: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	_server_handle_game_action(sender, action)


@rpc("authority", "call_local", "reliable")
func _rpc_game_event(event: Dictionary) -> void:
	_handle_client_game_event(event.duplicate(true))


func _handle_client_game_event(event: Dictionary) -> void:
	if str(event.get("kind", "")) == "grid_claim":
		var sc_raw: Variant = event.get("scores", {})
		if sc_raw is Dictionary:
			var sc := _normalize_int_map(sc_raw)
			for pid: int in sc.keys():
				if players.has(pid):
					players[pid]["score"] = sc[pid]
	game_event_received.emit(event)


@rpc("any_peer", "call_local", "reliable")
func _rpc_skip_round() -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	_server_handle_skip(sender)


@rpc("authority", "call_local", "reliable")
func _rpc_player_penalized(peer_id: int, hearts_left: int, lockout_sec: float) -> void:
	if players.has(peer_id) and GameRegistry.resolve_round_game_id(host_settings, _active_word_entry) != "collocations":
		players[peer_id]["hearts"] = hearts_left
	player_penalized.emit(peer_id, hearts_left, lockout_sec)


@rpc("authority", "call_local", "reliable")
func _rpc_round_finished(winner_id: int, winner_name: String, points_awarded: int, reason: String, scores: Dictionary, streaks: Dictionary, hearts: Dictionary, word_entry: Dictionary) -> void:
	for pid: int in scores.keys():
		if players.has(pid):
			players[pid]["score"] = int(scores[pid])
			players[pid]["streak"] = int(streaks.get(pid, 0))
			players[pid]["hearts"] = int(hearts.get(pid, MAX_HEARTS))
	round_finished.emit(winner_id, winner_name, points_awarded, reason, scores, streaks, hearts, word_entry)


@rpc("authority", "call_local", "reliable")
func _rpc_match_ended(scores: Dictionary, streaks: Dictionary, hearts: Dictionary, final_players: Dictionary, reason: String) -> void:
	players = final_players.duplicate(true)
	match_ended.emit(scores, streaks, hearts, players.duplicate(true), reason)


@rpc("authority", "call_remote", "reliable")
func _rpc_rematch_invite(host_name: String, inv_settings: Dictionary) -> void:
	host_settings = inv_settings.duplicate(true)
	rematch_requested.emit(host_name, inv_settings.duplicate(true))


@rpc("any_peer", "call_local", "reliable")
func _rpc_rematch_reply(accepted: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	_server_handle_rematch_reply(sender, accepted)


@rpc("authority", "call_remote", "reliable")
func _rpc_rematch_bye() -> void:
	leave_room()
	session_aborted.emit("Left the room after match.")
