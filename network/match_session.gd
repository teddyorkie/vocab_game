extends Node
## Autoload ("MatchSession") managing server-authoritative ENet multiplayer,
## room code encoding/decoding, synced server round timer, and first-correct-wins scoring.

signal lobby_updated(players: Dictionary, host_settings: Dictionary)
signal connection_status_changed(status_text: String, is_connected: bool)
signal round_started(round_index: int, total_rounds: int, word_entry: Dictionary, scrambled_letters: Array, is_boss: bool, settings: Dictionary)
signal timer_synced(time_left: float, total_time: float)
signal auto_assist_received(slot_index: int, letter: String)
signal round_finished(winner_id: int, winner_name: String, points_awarded: int, reason: String, scores: Dictionary, streaks: Dictionary, hearts: Dictionary, word_entry: Dictionary)
signal player_penalized(peer_id: int, hearts_left: int, lockout_sec: float)
signal match_ended(scores: Dictionary, streaks: Dictionary, hearts: Dictionary, players: Dictionary, reason: String)
signal session_aborted(reason: String)

const DEFAULT_PORT := 7000
const MAX_PLAYERS := 4
const TIMER_SYNC_INTERVAL := 0.25
const BASE_POINTS_BY_CEFR := {"B1": 100, "B2": 130, "C1": 160, "C2": 200}
const TIME_BONUS_PER_SEC := 5
const STREAK_STEP := 25
const MAX_STREAK_MULT := 5
const MANUAL_HINT_PENALTY := 0
const AUTO_HINT_PENALTY := 10
const MIN_WORD_SCORE := 25
const BOSS_MULTIPLIER := 2
const MAX_HEARTS := 3

var is_mp_active := false
var local_player_name := "Player 1"
var current_room_code := ""
var players: Dictionary = {}  # peer_id (int) -> { "name": String, "score": int, "streak": int, "best_streak": int, "hearts": int }
var host_settings: Dictionary = {}

# Server-only round state
var _word_queue: Array[Dictionary] = []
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
var _feedback_advance_timer := 0.0
var _waiting_next_round := false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if not is_mp_active or not multiplayer.is_server():
		return

	if _waiting_next_round:
		_feedback_advance_timer -= delta
		if _feedback_advance_timer <= 0.0:
			_waiting_next_round = false
			advance_to_next_round()
		return

	if not _round_active or _round_resolved:
		return

	var timer_enabled: bool = bool(host_settings.get("timer_enabled", true))
	if not timer_enabled:
		return

	_round_time_left = maxf(0.0, _round_time_left - delta)
	_sync_accum += delta
	if _sync_accum >= TIMER_SYNC_INTERVAL:
		_sync_accum = 0.0
		_rpc_sync_timer.rpc(_round_time_left, _round_total_time)

	var auto_assist_mode := str(host_settings.get("auto_assist_mode", "random"))
	if auto_assist_mode != "off" and _auto_assist_remaining > 0 and _auto_assist_interval > 0.0:
		_auto_assist_elapsed += delta
		if _auto_assist_elapsed >= _auto_assist_interval:
			_auto_assist_elapsed -= _auto_assist_interval
			_trigger_server_auto_assist()

	if _round_time_left <= 0.0:
		_resolve_round_timeout()


func host_room(player_name: String, settings: Dictionary, port: int = DEFAULT_PORT) -> Error:
	leave_room()
	local_player_name = player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Host"
	host_settings = settings.duplicate(true)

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


func join_room(player_name: String, code_or_address: String) -> Error:
	leave_room()
	local_player_name = player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Guest"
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
	players.clear()
	_word_queue.clear()
	current_room_code = ""
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func update_host_settings(settings: Dictionary) -> void:
	host_settings = settings.duplicate(true)
	if is_mp_active and multiplayer.is_server():
		_rpc_sync_lobby.rpc(players, host_settings)


func start_match(queue: Array[Dictionary], settings: Dictionary) -> void:
	if not is_mp_active or not multiplayer.is_server():
		return
	host_settings = settings.duplicate(true)
	_word_queue = queue.duplicate(true)
	_round_index = -1
	_waiting_next_round = false
	for pid: int in players.keys():
		var rec: Dictionary = players[pid]
		rec["score"] = 0
		rec["streak"] = 0
		rec["best_streak"] = 0
		rec["hearts"] = MAX_HEARTS
	advance_to_next_round()


func advance_to_next_round() -> void:
	if not is_mp_active or not multiplayer.is_server():
		return
	_round_index += 1
	if _round_index >= _word_queue.size() or _count_alive_players() <= 0:
		_finish_match("Session complete!")
		return

	_active_word_entry = _word_queue[_round_index]
	var total_rounds := _word_queue.size()
	var is_boss := (_round_index == total_rounds - 1) or (total_rounds >= 10 and _round_index == 4)
	var target_word: String = str(_active_word_entry.get("word", "")).to_upper()
	var scrambled := build_scrambled_letters(target_word, _active_word_entry.get("distractors", []), is_boss)

	_round_resolved = false
	_round_active = true
	_peer_manual_hints.clear()
	_peer_skipped.clear()
	_peer_auto_hints = 0
	_sync_accum = 0.0

	var timer_enabled: bool = bool(host_settings.get("timer_enabled", true))
	_round_total_time = float(host_settings.get("timer_seconds", 20))
	_round_time_left = _round_total_time if timer_enabled else 0.0

	_revealed_positions.clear()
	for idx: int in range(target_word.length()):
		_revealed_positions.append(false)
	_semi_cursor = -1

	var auto_assist_mode := str(host_settings.get("auto_assist_mode", "random"))
	if timer_enabled and auto_assist_mode != "off" and target_word.length() > 1:
		var max_auto := mini(target_word.length() - 1, maxi(1, roundi(_round_total_time / 5.0)))
		_auto_assist_remaining = max_auto
		_auto_assist_interval = _round_total_time / float(max_auto + 1)
		_auto_assist_elapsed = 0.0
	else:
		_auto_assist_remaining = 0
		_auto_assist_interval = 0.0

	_rpc_start_round.rpc(_round_index, total_rounds, _active_word_entry, scrambled, is_boss, host_settings, _round_time_left, _round_total_time)


func submit_guess(guess: String) -> void:
	if is_mp_active:
		_rpc_submit_answer.rpc_id(1, guess)


func report_manual_hint() -> void:
	if is_mp_active:
		_rpc_report_manual_hint.rpc_id(1)


func submit_skip() -> void:
	if is_mp_active:
		_rpc_skip_round.rpc_id(1)


func request_next_round() -> void:
	if is_mp_active and multiplayer.is_server() and _waiting_next_round:
		_waiting_next_round = false
		advance_to_next_round()


func build_scrambled_letters(word_upper: String, distractors: Array, is_boss: bool) -> Array[String]:
	var letters: Array[String] = []
	for i: int in range(word_upper.length()):
		letters.append(word_upper.substr(i, 1))
	if is_boss:
		var extra_cap := mini(3, distractors.size())
		for i: int in range(extra_cap):
			letters.append(str(distractors[i]).to_upper())
	letters.shuffle()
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


func compute_turn_score(cefr: String, timer_enabled: bool, time_left: float, next_streak: int, manual_hints: int, auto_hints: int, is_boss: bool) -> int:
	var base: int = int(BASE_POINTS_BY_CEFR.get(cefr, 100))
	var time_bonus := roundi(time_left * TIME_BONUS_PER_SEC) if timer_enabled else 0
	var streak_bonus := mini(next_streak, MAX_STREAK_MULT) * STREAK_STEP
	var raw := base + time_bonus + streak_bonus - (manual_hints * MANUAL_HINT_PENALTY) - (auto_hints * AUTO_HINT_PENALTY)
	return maxi(MIN_WORD_SCORE, raw) * (BOSS_MULTIPLIER if is_boss else 1)


func _make_player_record(p_name: String) -> Dictionary:
	return {
		"name": p_name,
		"score": 0,
		"streak": 0,
		"best_streak": 0,
		"hearts": MAX_HEARTS,
	}


func _detect_local_ip() -> String:
	for addr: String in IP.get_local_addresses():
		if addr.contains(".") and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			return addr
	return "127.0.0.1"


func _count_alive_players() -> int:
	var use_hearts := str(host_settings.get("wrong_penalty", "heart")) == "heart"
	if not use_hearts:
		return players.size()
	var alive := 0
	for pid: int in players.keys():
		if int(players[pid].get("hearts", 0)) > 0:
			alive += 1
	return alive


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
	_rpc_auto_assist.rpc(slot_idx, letter)


func _resolve_round_timeout() -> void:
	_round_resolved = true
	_round_active = false
	for pid: int in players.keys():
		players[pid]["streak"] = 0
	_broadcast_round_finished(0, "Time Up", 0, "timeout")


func _broadcast_round_finished(winner_id: int, winner_name: String, points: int, reason: String) -> void:
	var scores := {}
	var streaks := {}
	var hearts := {}
	for pid: int in players.keys():
		scores[pid] = int(players[pid].get("score", 0))
		streaks[pid] = int(players[pid].get("streak", 0))
		hearts[pid] = int(players[pid].get("hearts", MAX_HEARTS))
	_waiting_next_round = true
	_feedback_advance_timer = 3.5
	_rpc_round_finished.rpc(winner_id, winner_name, points, reason, scores, streaks, hearts, _active_word_entry)


func _finish_match(reason: String) -> void:
	_round_active = false
	_round_resolved = true
	_waiting_next_round = false
	var scores := {}
	var streaks := {}
	var hearts := {}
	for pid: int in players.keys():
		scores[pid] = int(players[pid].get("score", 0))
		streaks[pid] = int(players[pid].get("best_streak", 0))
		hearts[pid] = int(players[pid].get("hearts", 0))
	_rpc_match_ended.rpc(scores, streaks, hearts, players, reason)


func _on_peer_connected(id: int) -> void:
	print("MP peer_connected ", id)


func _on_peer_disconnected(id: int) -> void:
	print("MP peer_disconnected ", id)
	if not is_mp_active:
		return
	players.erase(id)
	if multiplayer.is_server():
		_rpc_sync_lobby.rpc(players, host_settings)
		if _round_active and players.size() <= 1:
			_finish_match("Opponent disconnected.")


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


# --- RPCs (identical across all builds) ---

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
	if not multiplayer.is_server() or not _round_active or _round_resolved:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	if not players.has(sender):
		return

	var target := str(_active_word_entry.get("word", "")).to_upper()
	var clean_guess := guess.strip_edges().to_upper()
	var p_rec: Dictionary = players[sender]

	if clean_guess == target:
		_round_resolved = true
		_round_active = false
		var next_streak := int(p_rec.get("streak", 0)) + 1
		p_rec["streak"] = next_streak
		p_rec["best_streak"] = maxi(int(p_rec.get("best_streak", 0)), next_streak)
		var is_boss := (_round_index == _word_queue.size() - 1) or (_word_queue.size() >= 10 and _round_index == 4)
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
		if is_boss and str(host_settings.get("wrong_penalty", "heart")) == "heart":
			p_rec["hearts"] = mini(MAX_HEARTS, int(p_rec.get("hearts", MAX_HEARTS)) + 1)
		for pid: int in players.keys():
			if pid != sender:
				players[pid]["streak"] = 0
		_broadcast_round_finished(sender, str(p_rec.get("name", "Player")), pts, "solved")
	else:
		p_rec["streak"] = 0
		var penalty_mode := str(host_settings.get("wrong_penalty", "heart"))
		var lockout := 0.0
		if penalty_mode == "heart":
			p_rec["hearts"] = maxi(0, int(p_rec.get("hearts", MAX_HEARTS)) - 1)
		else:
			lockout = 1.5
		_rpc_player_penalized.rpc(sender, int(p_rec["hearts"]), lockout)
		if _count_alive_players() <= 0:
			_round_resolved = true
			_round_active = false
			_broadcast_round_finished(0, "No Survivors", 0, "eliminated")


@rpc("any_peer", "call_local", "reliable")
func _rpc_skip_round() -> void:
	if not multiplayer.is_server() or not _round_active or _round_resolved:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	_peer_skipped[sender] = true
	if players.has(sender):
		players[sender]["streak"] = 0
	if _peer_skipped.size() >= players.size():
		_round_resolved = true
		_round_active = false
		_broadcast_round_finished(0, "Skipped", 0, "skipped")


@rpc("authority", "call_local", "reliable")
func _rpc_player_penalized(peer_id: int, hearts_left: int, lockout_sec: float) -> void:
	if players.has(peer_id):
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
