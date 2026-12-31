extends Node
## Autoload ("MatchSession") — unified Solo + Multiplayer authoritative round engine
## sitting above a pluggable MatchTransport seam (ENet, WS Relay, or Loopback).

signal lobby_updated(players: Dictionary, host_settings: Dictionary)
signal room_info_received(info: Dictionary)
signal relay_availability_checked(available: bool, message: String)
signal connection_status_changed(status_text: String, is_connected: bool)
signal round_started(round_index: int, total_rounds: int, word_entry: Dictionary, scrambled_letters: Array, is_boss: bool, settings: Dictionary)
signal timer_synced(time_left: float, total_time: float)
signal auto_assist_received(slot_index: int, letter: String)
signal manual_hint_revealed(slot_index: int, letter: String)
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
signal version_mismatch_detected(info: Dictionary)

enum TransportMode { LAN_ENET, ONLINE_RELAY }

const PROTOCOL_VERSION := 2
const DISCONNECT_DROP_SECONDS := 15.0
const MAX_ROUND_LAG := 1
const DEFAULT_PORT := ENetMatchTransport.DEFAULT_PORT
const DEFAULT_RELAY_URL := "wss://vocab-game-relay-server.onrender.com"
const MAX_PLAYERS := ENetMatchTransport.MAX_PLAYERS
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
const MAX_REPEAT_SPOTLIGHTS := 3
const REPEAT_SPOTLIGHT_OFFSET := 3

var is_mp_active := false
var transport_mode: TransportMode = TransportMode.LAN_ENET
var relay_url := DEFAULT_RELAY_URL
var local_player_name := "Player 1"
var current_room_code := ""
var players: Dictionary = {}
var host_settings: Dictionary = {}

var _enet_transport: ENetMatchTransport
var _ws_transport: WsRelayTransport
var _active_transport: MatchTransport
var _relay_directory: RelayDirectory

var _solo_active := false
var _solo_paused := false
var _solo_watch_paused := false
var _solo_endless := false
var _endless_provider := Callable()
var _last_penalty_reason := ""
var _last_penalty_event: Dictionary = {}

var _word_queue: Array[Dictionary] = []
var _match_roster: Dictionary = {}
var _match_in_progress := false
var _round_index := -1
var _round_active := false
var _round_resolved := false
var _round_is_boss := false
var _round_time_left := 0.0
var _round_total_time := 20.0
var _sync_accum := 0.0
var _hint_state: Dictionary = {}
var _peer_manual_hints: Dictionary = {}
var _peer_lockout_left: Dictionary = {}
var _peer_auto_hints: int = 0
var _peer_skipped: Dictionary = {}
var _active_word_entry: Dictionary = {}
var _round_state: Dictionary = {}
var _peer_best_attempts: Dictionary = {}
var _round_missed_choice_by_peer: Dictionary = {}
var _peer_personal_missed: Dictionary = {}
var _local_personal_missed: Array[Dictionary] = []
var _round_history: Array[Dictionary] = []
var _solved_count := 0
var _solved_boss := false
var _solved_cefrs: Array[String] = []
var _multi_claim_words := 0
var _last_match_end_reason := ""
var _repeat_spotlights_used := 0
var _repeated_source_ids: Dictionary = {}
var _watch_pause_left := 0.0
var _feedback_advance_timer := 0.0
var _waiting_next_round := false
var _waiting_for_peers_ready := false
var _ready_wait_banner_accum := 0.0
var _peer_last_acked_round: Dictionary = {}
var _peer_stall_elapsed: Dictionary = {}
var _rematch_active := false
var _rematch_pending_peers: Array[int] = []
var _rematch_accepted_peers: Array[int] = []
var _rematch_declined_names: PackedStringArray = PackedStringArray()


func _ready() -> void:
	randomize()
	_enet_transport = ENetMatchTransport.new()
	_enet_transport.name = "ENetMatchTransport"
	add_child(_enet_transport)

	_ws_transport = WsRelayTransport.new()
	_ws_transport.name = "WsRelayTransport"
	add_child(_ws_transport)

	_relay_directory = RelayDirectory.new()
	_relay_directory.name = "RelayDirectory"
	add_child(_relay_directory)
	_relay_directory.room_info_received.connect(func(info: Dictionary) -> void: room_info_received.emit(info))
	_relay_directory.relay_availability_checked.connect(func(ok: bool, msg: String) -> void: relay_availability_checked.emit(ok, msg))
	_relay_directory.probe_status_changed.connect(func(msg: String) -> void: connection_status_changed.emit(msg, false))


func tick(delta: float) -> void:
	_process(delta)


func _process(delta: float) -> void:
	if not _is_round_authority():
		return

	if is_mp_active and is_authority_host() and _match_in_progress:
		var timed_out_peers: Array[int] = []
		var next_idx: int = _round_index + 1
		for pid_v: Variant in players.keys():
			var pid: int = int(pid_v)
			if pid == 1:
				continue
			var rec: Dictionary = players[pid]
			if bool(rec.get("left", false)):
				continue
			var is_reconn: bool = bool(rec.get("reconnecting", false))
			var last_acked: int = int(_peer_last_acked_round.get(pid, -1))
			var is_blocking: bool = _waiting_for_peers_ready and (next_idx - last_acked > MAX_ROUND_LAG)
			if is_reconn or is_blocking:
				var elapsed: float = float(_peer_stall_elapsed.get(pid, 0.0)) + delta
				_peer_stall_elapsed[pid] = elapsed
				if elapsed >= DISCONNECT_DROP_SECONDS:
					timed_out_peers.append(pid)
			else:
				_peer_stall_elapsed.erase(pid)
		for pid_drop: int in timed_out_peers:
			_drop_timed_out_peer(pid_drop)
			if not _match_in_progress:
				return
		if _waiting_for_peers_ready:
			if _try_release_ready_gate():
				return
			_ready_wait_banner_accum += delta
			if _ready_wait_banner_accum >= 1.0:
				_ready_wait_banner_accum = 0.0
				_broadcast_waiting_for_players()
			return

	if _waiting_next_round:
		_feedback_advance_timer -= delta
		if _feedback_advance_timer <= 0.0:
			_waiting_next_round = false
			_try_advance_or_wait_ready()
		return

	if not _round_active or _round_resolved:
		return

	if _solo_active and (_solo_paused or _solo_watch_paused):
		return

	if not _peer_lockout_left.is_empty():
		var expired: Array[int] = []
		for pid_l: int in _peer_lockout_left.keys():
			var next_l := maxf(0.0, float(_peer_lockout_left[pid_l]) - delta)
			if next_l <= 0.0:
				expired.append(pid_l)
			else:
				_peer_lockout_left[pid_l] = next_l
		for pid_ex: int in expired:
			_peer_lockout_left.erase(pid_ex)

	if _watch_pause_left > 0.0:
		_watch_pause_left = maxf(0.0, _watch_pause_left - delta)
		if _watch_pause_left <= 0.0:
			_sync_accum = 0.0
			_broadcast_timer_sync()
		return

	var timer_enabled: bool = bool(host_settings.get("timer_enabled", true)) and not bool(_active_word_entry.get("disable_timer", false))
	if not timer_enabled:
		return

	_round_time_left = maxf(0.0, _round_time_left - delta)
	if _solo_active:
		timer_synced.emit(_round_time_left, _round_total_time)
	else:
		_sync_accum += delta
		if _sync_accum >= TIMER_SYNC_INTERVAL:
			_sync_accum = 0.0
			_broadcast_timer_sync()

	var active_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
	var elapsed := maxf(0.0, _round_total_time - _round_time_left)
	var hint_events := active_mod.tick_hint_state(_hint_state, _active_word_entry, elapsed, delta)
	for ev: Dictionary in hint_events:
		if bool(ev.get("count_auto_hint", true)):
			_peer_auto_hints += 1
		_dispatch_to_clients({
			"op": "auto_assist",
			"slot_index": int(ev.get("slot_index", ev.get("tier", 0))),
			"letter": str(ev.get("letter", ev.get("tag", ""))),
		})

	if _round_time_left <= 0.0:
		_resolve_round_timeout()


func _is_round_authority() -> bool:
	return _solo_active or is_authority_host()


func is_authority_host() -> bool:
	if not is_mp_active or _active_transport == null:
		return false
	return _active_transport.is_host()


func is_solo_active() -> bool:
	return _solo_active


func is_round_active() -> bool:
	return _round_active


func is_match_in_progress() -> bool:
	return _match_in_progress


func get_round_index() -> int:
	return _round_index


func get_total_rounds() -> int:
	return _word_queue.size()


func get_word_queue() -> Array[Dictionary]:
	return _word_queue.duplicate(true)


func get_active_entry() -> Dictionary:
	return _active_word_entry.duplicate(true)


func get_revealed_positions() -> Array[bool]:
	var active_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
	return active_mod.get_revealed_mask(_hint_state)


func get_revealed_count() -> int:
	var c := 0
	for flag: bool in get_revealed_positions():
		if flag:
			c += 1
	return c


func get_wf_hint_tier() -> int:
	var active_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
	return active_mod.get_hint_tier(_hint_state)


func is_hint_capped() -> bool:
	var active_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
	return active_mod.is_hint_capped(_hint_state, int(_peer_manual_hints.get(1, 0)), _solo_active, _round_active)


func is_solo_hint_capped() -> bool:
	return is_hint_capped()


func get_last_penalty_reason() -> String:
	return _last_penalty_reason


func get_last_penalty_event() -> Dictionary:
	return _last_penalty_event.duplicate(true)


func get_local_personal_missed() -> Array[Dictionary]:
	return _local_personal_missed.duplicate(true)


func clear_local_personal_missed() -> void:
	_local_personal_missed.clear()


func is_solo_paused() -> bool:
	return _solo_paused


func get_local_score() -> int:
	var rec: Variant = players.get(get_local_peer_id(), {})
	return int((rec as Dictionary).get("score", 0)) if rec is Dictionary else 0


func get_local_streak() -> int:
	var rec: Variant = players.get(get_local_peer_id(), {})
	return int((rec as Dictionary).get("streak", 0)) if rec is Dictionary else 0


func get_local_best_streak() -> int:
	var rec: Variant = players.get(get_local_peer_id(), {})
	return int((rec as Dictionary).get("best_streak", 0)) if rec is Dictionary else 0


func get_round_history() -> Array[Dictionary]:
	return _round_history.duplicate(true)


func get_session_summary() -> Dictionary:
	var local_id := get_local_peer_id()
	var local_rec: Dictionary = players.get(local_id, {}) as Dictionary
	var sw_raw: Variant = local_rec.get("solved_words", [])
	var my_sw_count := (sw_raw as Array).size() if sw_raw is Array else _multi_claim_words
	var played_count := _round_history.size() if (_solo_active and _solo_endless) else maxi(_round_history.size(), get_total_rounds())
	return {
		"score": int(local_rec.get("score", 0)),
		"streak": int(local_rec.get("streak", 0)),
		"best_streak": int(local_rec.get("best_streak", 0)),
		"solved_count": _solved_count,
		"played_count": maxi(1, played_count),
		"history_count": _round_history.size(),
		"solved_boss": _solved_boss,
		"solved_cefrs": _solved_cefrs.duplicate(),
		"multi_claim_words": _multi_claim_words,
		"my_solved_words_count": my_sw_count,
		"history": _round_history.duplicate(true),
		"players": players.duplicate(true),
		"settings": host_settings.duplicate(true),
		"is_mp": is_mp_active,
		"is_endless": _solo_endless,
		"reason": _last_match_end_reason,
	}


func _reset_session_summary() -> void:
	_round_history.clear()
	_solved_count = 0
	_solved_boss = false
	_solved_cefrs.clear()
	_multi_claim_words = 0
	_last_match_end_reason = ""


func _recompute_summary_metrics_from_history(viewer_id: int) -> void:
	_solved_count = 0
	_solved_boss = false
	_solved_cefrs.clear()
	_multi_claim_words = 0
	for i: int in range(_round_history.size()):
		var item: Dictionary = _round_history[i]
		var resolved_gid := str(item.get("round_game_id", GameRegistry.resolve_round_game_id(host_settings, item)))
		var rmod := GameRegistry.get_module(resolved_gid)
		var b_stats: Variant = item.get("board_stats", {})
		var my_board_words: Array[String] = []
		var my_board_pts := 0
		if rmod.uses_multi_claim() and b_stats is Dictionary and not (b_stats as Dictionary).is_empty():
			var my_stat_v: Variant = (b_stats as Dictionary).get(viewer_id, (b_stats as Dictionary).get(str(viewer_id), {}))
			if my_stat_v is Dictionary:
				var my_bw: Variant = (my_stat_v as Dictionary).get("words", [])
				if my_bw is Array:
					for w: Variant in (my_bw as Array):
						my_board_words.append(str(w))
				my_board_pts = int((my_stat_v as Dictionary).get("points", 0))
			_multi_claim_words += my_board_words.size()
		item["board_words"] = my_board_words
		item["board_points"] = my_board_pts
		if rmod.uses_multi_claim() and not is_mp_active:
			item["points"] = my_board_pts
		var win_id := int(item.get("winner_id", 0))
		if win_id == viewer_id and win_id > 0:
			_solved_count += 1
			if bool(item.get("is_boss", false)):
				_solved_boss = true
			var cefr_val := str(item.get("cefr", ""))
			if not cefr_val.is_empty() and not _solved_cefrs.has(cefr_val):
				_solved_cefrs.append(cefr_val)


func _record_finished_round_summary(winner_id: int, winner_name: String, points: int, round_entry: Dictionary, was_boss: bool) -> void:
	var resolved_gid := GameRegistry.resolve_round_game_id(host_settings, round_entry)
	var rmod := GameRegistry.get_module(resolved_gid)
	var b_stats: Variant = round_entry.get("board_stats", {})
	var b_copy := (b_stats as Dictionary).duplicate(true) if b_stats is Dictionary else {}
	var my_id := get_local_peer_id()
	var my_board_words: Array[String] = []
	var my_board_pts := 0
	if rmod.uses_multi_claim() and not b_copy.is_empty():
		var my_stat_v: Variant = b_copy.get(my_id, b_copy.get(str(my_id), {}))
		if my_stat_v is Dictionary:
			var my_bw: Variant = (my_stat_v as Dictionary).get("words", [])
			if my_bw is Array:
				for w: Variant in (my_bw as Array):
					my_board_words.append(str(w))
			my_board_pts = int((my_stat_v as Dictionary).get("points", 0))
		_multi_claim_words += my_board_words.size()
	var item := round_entry.duplicate(true)
	item["round_game_id"] = resolved_gid
	item["word"] = str(round_entry.get("word", "")).to_upper()
	item["definition"] = rmod.format_summary_desc(round_entry)
	item["cefr"] = str(round_entry.get("cefr", ""))
	item["solved"] = (winner_id > 0)
	item["winner_id"] = winner_id
	item["winner_name"] = winner_name if (is_mp_active and winner_id > 0) else ""
	item["points"] = my_board_pts if (rmod.uses_multi_claim() and not is_mp_active) else (points if winner_id > 0 else 0)
	item["round_index"] = _round_history.size() + 1
	item["is_boss"] = was_boss
	item["board_words"] = my_board_words
	item["board_points"] = my_board_pts
	item["board_stats"] = b_copy
	_round_history.append(item)
	if winner_id == my_id and winner_id > 0:
		_solved_count += 1
		if was_boss:
			_solved_boss = true
		var cefr_val := str(item.get("cefr", ""))
		if not cefr_val.is_empty() and not _solved_cefrs.has(cefr_val):
			_solved_cefrs.append(cefr_val)


func get_peer_attempts_left(peer_id: int) -> int:
	var attempts_map: Variant = _round_state.get("attempts_left", {})
	if attempts_map is Dictionary and (attempts_map as Dictionary).has(peer_id):
		return int((attempts_map as Dictionary)[peer_id])
	return CollocationsModule.MAX_ATTEMPTS


func get_round_total_time() -> float:
	return _round_total_time


func get_round_time_left() -> float:
	return _round_time_left


func get_local_peer_id() -> int:
	if not is_mp_active or _active_transport == null:
		return 1
	return _active_transport.get_local_peer_id()


func host_room(player_name: String, settings: Dictionary, port: int = DEFAULT_PORT, mode: TransportMode = TransportMode.LAN_ENET, custom_relay_url: String = "") -> Error:
	transport_mode = mode
	if not custom_relay_url.strip_edges().is_empty():
		relay_url = RelayWakeHelper.normalize_relay_url(custom_relay_url)
	var transport: MatchTransport = _ws_transport if mode == TransportMode.ONLINE_RELAY else _enet_transport
	return host_with_transport(transport, player_name, settings, "", {"port": port, "relay_url": relay_url})


static func get_client_capabilities() -> Dictionary:
	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var build_num: int = int(ProjectSettings.get_setting("application/config/build_number", 1))
	return {
		"protocol_version": PROTOCOL_VERSION,
		"app_version": app_ver,
		"build_number": build_num,
		"supported_games": GameRegistry.get_all_ids(),
	}


static func _with_capabilities(settings: Dictionary) -> Dictionary:
	var out: Dictionary = settings.duplicate(true)
	var caps: Dictionary = get_client_capabilities()
	for k in caps.keys():
		out[k] = caps[k]
	return out


static func check_room_compatibility(meta: Dictionary) -> Dictionary:
	var local_ver: String = str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	if meta.is_empty():
		return {"ok": true}
	var gid: String = str(meta.get("game_id", "")).strip_edges()
	if not gid.is_empty() and not GameRegistry.has_module(gid):
		return {
			"ok": false,
			"reason": "missing_game",
			"game_id": gid,
			"host_protocol": int(meta.get("protocol_version", 1)),
			"local_protocol": PROTOCOL_VERSION,
			"host_app_version": str(meta.get("app_version", "")),
			"local_app_version": local_ver,
		}
	if meta.has("protocol_version"):
		var host_proto: int = int(meta.get("protocol_version", PROTOCOL_VERSION))
		if host_proto != PROTOCOL_VERSION:
			return {
				"ok": false,
				"reason": "protocol_mismatch",
				"game_id": gid,
				"host_protocol": host_proto,
				"local_protocol": PROTOCOL_VERSION,
				"host_app_version": str(meta.get("app_version", "")),
				"local_app_version": local_ver,
			}
	return {"ok": true}


func host_with_transport(transport: MatchTransport, player_name: String, settings: Dictionary, room_code: String = "", config: Dictionary = {}) -> Error:
	if transport == null:
		return ERR_INVALID_PARAMETER
	leave_room()
	_bind_transport(transport)
	local_player_name = player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Host"
	host_settings = _with_capabilities(settings)
	is_mp_active = true
	players.clear()
	players[1] = _make_player_record(local_player_name)

	var cfg := config.duplicate(true)
	if not room_code.is_empty():
		cfg["room_code"] = room_code
	var err := _active_transport.host_room(local_player_name, host_settings, cfg)
	if err != OK:
		is_mp_active = false
		players.clear()
		_unbind_transport()
		return err
	return OK


func join_room(player_name: String, code_or_address: String, mode: TransportMode = TransportMode.LAN_ENET, custom_relay_url: String = "") -> Error:
	transport_mode = mode
	if not custom_relay_url.strip_edges().is_empty():
		relay_url = RelayWakeHelper.normalize_relay_url(custom_relay_url)
	var transport: MatchTransport = _ws_transport if mode == TransportMode.ONLINE_RELAY else _enet_transport
	return join_with_transport(transport, player_name, code_or_address, {"relay_url": relay_url})


func join_with_transport(transport: MatchTransport, player_name: String, code_or_address: String, config: Dictionary = {}) -> Error:
	if transport == null:
		return ERR_INVALID_PARAMETER
	leave_room()
	_bind_transport(transport)
	local_player_name = player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Guest"
	current_room_code = code_or_address.strip_edges().to_upper()
	is_mp_active = true
	var err := _active_transport.join_room(local_player_name, code_or_address, config)
	if err != OK:
		is_mp_active = false
		current_room_code = ""
		_unbind_transport()
		return err
	return OK


func leave_room() -> void:
	is_mp_active = false
	_solo_active = false
	_solo_paused = false
	_solo_watch_paused = false
	_solo_endless = false
	_endless_provider = Callable()
	_last_penalty_reason = ""
	_last_penalty_event.clear()
	_round_active = false
	_round_resolved = false
	_waiting_next_round = false
	_waiting_for_peers_ready = false
	_ready_wait_banner_accum = 0.0
	_peer_last_acked_round.clear()
	_peer_stall_elapsed.clear()
	_peer_lockout_left.clear()
	_round_missed_choice_by_peer.clear()
	_peer_personal_missed.clear()
	_local_personal_missed.clear()
	_reset_session_summary()
	_rematch_active = false
	_rematch_pending_peers.clear()
	_rematch_accepted_peers.clear()
	_rematch_declined_names = PackedStringArray()
	players.clear()
	_match_roster.clear()
	_match_in_progress = false
	_word_queue.clear()
	current_room_code = ""
	if _relay_directory != null:
		_relay_directory.close_probe()
	if _active_transport != null:
		_active_transport.leave_gracefully()
		_unbind_transport()
	else:
		if _ws_transport != null:
			_ws_transport.leave_gracefully()
		if _enet_transport != null:
			_enet_transport.leave_gracefully()


func set_relay_socket_factory(factory: Callable) -> void:
	if _relay_directory != null:
		_relay_directory.set_socket_factory(factory)
	if _ws_transport != null:
		_ws_transport.set_socket_factory(factory)


func check_relay_availability(custom_relay_url: String = "") -> Error:
	if not custom_relay_url.strip_edges().is_empty():
		relay_url = RelayWakeHelper.normalize_relay_url(custom_relay_url)
	var err := _relay_directory.probe_relay(relay_url)
	if err != OK:
		relay_availability_checked.emit(false, "Relay server not available. Can only play Solo mode.")
	return err


func query_room_info(code: String, custom_relay_url: String = "") -> Error:
	if not custom_relay_url.strip_edges().is_empty():
		relay_url = RelayWakeHelper.normalize_relay_url(custom_relay_url)
	var clean_code := code.strip_edges().to_upper()
	var err := _relay_directory.query_room_info(relay_url, clean_code)
	if err != OK:
		room_info_received.emit({
			"found": false,
			"code": clean_code,
			"unreachable": true,
			"message": "Relay server not available. Can only play Solo mode.",
		})
	return err


func update_host_settings(settings: Dictionary) -> void:
	host_settings = _with_capabilities(settings)
	if is_mp_active and is_authority_host():
		_broadcast_lobby_sync()
		if _active_transport != null:
			_active_transport.update_room_metadata(host_settings)


static func format_settings_summary(settings: Dictionary) -> String:
	return GameRegistry.format_settings_summary(settings)


func start_solo_match(queue: Array[Dictionary], settings: Dictionary, endless_provider: Callable = Callable()) -> void:
	leave_room()
	_solo_active = true
	_solo_paused = false
	_solo_watch_paused = false
	host_settings = settings.duplicate(true)
	_solo_endless = (int(host_settings.get("session_length", 5)) == 0)
	_endless_provider = endless_provider
	_word_queue = queue.duplicate(true)
	_round_index = -1
	_waiting_next_round = false
	_match_in_progress = true
	_repeat_spotlights_used = 0
	_repeated_source_ids.clear()
	_peer_personal_missed.clear()
	_local_personal_missed.clear()
	players.clear()
	players[1] = _make_player_record("You")
	_match_roster = {1: (players[1] as Dictionary).duplicate(true)}
	advance_to_next_round()


func set_solo_paused(paused: bool) -> void:
	if _solo_active:
		_solo_paused = paused


func set_solo_watch_paused(paused: bool) -> void:
	if _solo_active:
		_solo_watch_paused = paused


func is_solo_watch_paused() -> bool:
	return _solo_watch_paused


func request_hint() -> bool:
	if not _solo_active or not _round_active or _round_resolved:
		return false
	var active_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
	var res := active_mod.request_manual_hint(_hint_state, _active_word_entry, int(_peer_manual_hints.get(1, 0)))
	if not bool(res.get("ok", false)):
		return false
	_peer_manual_hints[1] = int(_peer_manual_hints.get(1, 0)) + 1
	if bool(res.get("emit", false)):
		manual_hint_revealed.emit(int(res.get("slot_index", res.get("tier", 0))), str(res.get("letter", res.get("tag", ""))))
	return true


func request_solo_hint() -> bool:
	return request_hint()


func finish_solo_match(reason: String = "Session complete!") -> void:
	if not _solo_active or not _match_in_progress:
		return
	if _round_active and not _round_resolved:
		var active_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
		if active_mod.uses_multi_claim():
			_resolve_round_timeout()
	_finish_match(reason)


func start_match(queue: Array[Dictionary], settings: Dictionary) -> void:
	if not is_mp_active or not is_authority_host():
		return
	host_settings = _with_capabilities(settings)
	_word_queue = queue.duplicate(true)
	_round_index = -1
	_waiting_next_round = false
	_waiting_for_peers_ready = false
	_ready_wait_banner_accum = 0.0
	_match_in_progress = true
	_repeat_spotlights_used = 0
	_repeated_source_ids.clear()
	_peer_personal_missed.clear()
	_local_personal_missed.clear()
	_peer_last_acked_round.clear()
	_peer_stall_elapsed.clear()
	_last_penalty_event.clear()
	_reset_session_summary()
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
		if pid != 1:
			_peer_last_acked_round[pid] = 0
	_broadcast_lobby_sync()
	advance_to_next_round()


func advance_to_next_round() -> void:
	if not _is_round_authority():
		return
	_round_index += 1
	if _round_index >= _word_queue.size():
		if _solo_active and _solo_endless and _endless_provider.is_valid():
			var next_batch: Variant = _endless_provider.call(_word_queue.size())
			if next_batch is Array and not (next_batch as Array).is_empty():
				for item: Variant in (next_batch as Array):
					if item is Dictionary:
						_word_queue.append(item as Dictionary)
		if _round_index >= _word_queue.size():
			_finish_match("Endless Run Complete!" if (_solo_active and _solo_endless) else "Session complete!")
			return
	if not _solo_active and _count_alive_players() <= 0:
		_finish_match("Session complete!")
		return

	_active_word_entry = _word_queue[_round_index]
	var total_rounds := _word_queue.size()
	var default_boss := ((_round_index + 1) % 5 == 0) if (_solo_active and _solo_endless) else ((_round_index == total_rounds - 1) or (total_rounds >= 10 and _round_index == 4))
	_round_is_boss = bool(_active_word_entry.get("round_is_boss", default_boss))
	var game_type := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
	var active_mod := GameRegistry.get_module(game_type)
	var scrambled: Array = active_mod.prepare_round_extras(_active_word_entry, _round_is_boss)

	_round_resolved = false
	_round_active = true
	_solo_watch_paused = false
	_peer_manual_hints.clear()
	_peer_lockout_left.clear()
	_peer_skipped.clear()
	_peer_auto_hints = 0
	_round_missed_choice_by_peer.clear()
	_round_state = active_mod.create_round_state(_active_word_entry, players, _round_is_boss)
	_peer_best_attempts.clear()
	_watch_pause_left = active_mod.get_mp_watch_pause(_active_word_entry) if not _solo_active else 0.0
	_sync_accum = 0.0

	var disable_timer := bool(_active_word_entry.get("disable_timer", false))
	var timer_enabled := bool(host_settings.get("timer_enabled", true)) and not disable_timer
	var spec := active_mod.get_spec()
	var default_sec := int(spec.get("default_timer", 20))
	var round_timer_override := int(_active_word_entry.get("round_timer", 0))
	_round_total_time = 0.0 if disable_timer else (float(round_timer_override) if round_timer_override > 0 else float(host_settings.get("timer_seconds", default_sec)))
	_round_time_left = _round_total_time if timer_enabled else 0.0

	var auto_assist_mode := str(host_settings.get("auto_assist_mode", "random"))
	_hint_state = active_mod.create_hint_state(_active_word_entry, timer_enabled, _round_total_time, auto_assist_mode, _solo_active)

	_dispatch_to_clients({
		"op": "start_round",
		"round_idx": _round_index,
		"total_rounds": total_rounds,
		"word_entry": _active_word_entry,
		"scrambled": scrambled,
		"is_boss": _round_is_boss,
		"settings": host_settings,
		"time_left": _round_time_left,
		"total_time": _round_total_time,
	})


func submit_guess(guess: String) -> void:
	if not (_solo_active or is_mp_active):
		return
	_dispatch_to_authority({"op": "submit_answer", "guess": guess})


func send_game_action(action: Dictionary) -> void:
	if not (_solo_active or is_mp_active):
		return
	_dispatch_to_authority({"op": "game_action", "action": action})


func submit_skip() -> void:
	if not (_solo_active or is_mp_active):
		return
	_dispatch_to_authority({"op": "skip_round"})


func request_next_round() -> void:
	if _solo_active and _match_in_progress and not _round_active:
		advance_to_next_round()
	elif is_mp_active and is_authority_host() and _waiting_next_round:
		_waiting_next_round = false
		_try_advance_or_wait_ready()


func _get_blocking_peers_for_next_round() -> Array[int]:
	var blocking: Array[int] = []
	var next_idx: int = _round_index + 1
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		if pid == 1:
			continue
		var rec: Dictionary = players[pid]
		if bool(rec.get("left", false)):
			continue
		var last_acked: int = int(_peer_last_acked_round.get(pid, -1))
		if bool(rec.get("reconnecting", false)) or (next_idx - last_acked > MAX_ROUND_LAG):
			blocking.append(pid)
	return blocking


func _try_advance_or_wait_ready() -> void:
	if not is_mp_active or not is_authority_host() or not _match_in_progress:
		return
	var next_idx: int = _round_index + 1
	if next_idx >= _word_queue.size():
		_waiting_for_peers_ready = false
		advance_to_next_round()
		return
	var blocking: Array[int] = _get_blocking_peers_for_next_round()
	if blocking.is_empty():
		_waiting_for_peers_ready = false
		_ready_wait_banner_accum = 0.0
		advance_to_next_round()
	else:
		_waiting_for_peers_ready = true
		_ready_wait_banner_accum = 0.0
		_broadcast_waiting_for_players()


func _try_release_ready_gate() -> bool:
	if not _waiting_for_peers_ready:
		return false
	var blocking: Array[int] = _get_blocking_peers_for_next_round()
	if not blocking.is_empty():
		return false
	_waiting_for_peers_ready = false
	_ready_wait_banner_accum = 0.0
	advance_to_next_round()
	return true


func _broadcast_waiting_for_players() -> void:
	var blocking: Array[int] = _get_blocking_peers_for_next_round()
	var names: PackedStringArray = PackedStringArray()
	var max_elapsed: float = 0.0
	for pid: int in blocking:
		var rec: Dictionary = players.get(pid, {}) as Dictionary
		names.append(str(rec.get("name", "Player %d" % pid)))
		max_elapsed = maxf(max_elapsed, float(_peer_stall_elapsed.get(pid, 0.0)))
	var wait_left: int = maxi(1, int(ceilf(DISCONNECT_DROP_SECONDS - max_elapsed)))
	var msg: String = "Waiting for %s to sync (%ds)..." % [", ".join(names), wait_left]
	_dispatch_to_clients({
		"op": "waiting_for_players",
		"names": Array(names),
		"seconds_left": wait_left,
		"message": msg,
	})
	connection_health_changed.emit(false, false, msg)


func _drop_timed_out_peer(peer_id: int) -> void:
	if not players.has(peer_id):
		_peer_stall_elapsed.erase(peer_id)
		_peer_last_acked_round.erase(peer_id)
		return
	var drop_name: String = str((players.get(peer_id, {}) as Dictionary).get("name", "Player %d" % peer_id))
	_archive_leaver_if_needed(peer_id)
	players.erase(peer_id)
	_peer_stall_elapsed.erase(peer_id)
	_peer_last_acked_round.erase(peer_id)
	_handle_rematch_peer_disconnect(peer_id, drop_name)
	_broadcast_lobby_sync()
	connection_health_changed.emit(false, false, "%s disconnected (timed out after 15s)." % drop_name)
	if players.size() <= 1:
		_waiting_for_peers_ready = false
		_finish_match("Opponent disconnected.")
	elif _round_active and not _round_resolved:
		var left_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
		var left_res := left_mod.on_peer_left(_round_state, players)
		if bool(left_res.get("end_round_all_missed", false)):
			_round_resolved = true
			_round_active = false
			_peer_lockout_left.clear()
			_broadcast_round_finished(0, "All Missed", 0, "all_missed")


func request_rematch(updated_settings: Dictionary = {}) -> void:
	if not is_mp_active or not is_authority_host():
		return
	if not updated_settings.is_empty():
		host_settings = _with_capabilities(updated_settings)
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
	_dispatch_to_clients({
		"op": "rematch_invite",
		"host_name": local_player_name,
		"settings": host_settings,
	}, false)
	rematch_status_updated.emit("Waiting for %d player(s) to respond..." % _rematch_pending_peers.size())


func respond_rematch(accepted: bool) -> void:
	if not is_mp_active or is_authority_host():
		return
	_dispatch_to_authority({"op": "rematch_reply", "accepted": accepted})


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
		if _active_transport != null:
			_active_transport.send_to_peer(sender_id, {"op": "rematch_bye"})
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


static func build_scrambled_letters(word_upper: String, distractors: Array, is_boss: bool) -> Array[String]:
	return AnagramBoard.build_scrambled_letters(word_upper, distractors, is_boss)


static func encode_room_code(ip: String, port: int) -> String:
	return ENetMatchTransport.encode_room_code(ip, port)


static func decode_room_code(raw: String) -> Dictionary:
	return ENetMatchTransport.decode_room_code(raw)


static func compute_turn_score(cefr: String, timer_enabled: bool, time_left: float, next_streak: int, manual_hints: int, auto_hints: int, is_boss: bool) -> int:
	var base: int = int(BASE_POINTS_BY_CEFR.get(cefr, 100))
	var time_bonus := roundi(time_left * TIME_BONUS_PER_SEC) if timer_enabled else 0
	var streak_bonus := mini(next_streak, MAX_STREAK_MULT) * STREAK_STEP
	var raw := base + time_bonus + streak_bonus - (manual_hints * MANUAL_HINT_PENALTY) - (auto_hints * AUTO_HINT_PENALTY)
	return maxi(MIN_WORD_SCORE, raw) * (BOSS_MULTIPLIER if is_boss else 1)


static func pick_next_reveal_index(mode: String, revealed: Array[bool], semi_cursor: int) -> Dictionary:
	return AnagramBoard.pick_next_reveal_index(mode, revealed, semi_cursor)


static func _make_player_record(p_name: String) -> Dictionary:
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


func _count_alive_players() -> int:
	return players.size()


func _dispatch_to_authority(payload: Dictionary) -> void:
	if _solo_active:
		_handle_authority_packet(1, payload)
	elif _active_transport != null:
		_active_transport.send_to_host(payload)


func _dispatch_to_clients(payload: Dictionary, include_local: bool = true) -> void:
	if _solo_active:
		if include_local:
			_handle_client_packet(payload)
	elif _active_transport != null:
		_active_transport.broadcast_from_host(payload, include_local)


func _broadcast_lobby_sync() -> void:
	_dispatch_to_clients({"op": "sync_lobby", "players": players, "settings": host_settings})


func _broadcast_timer_sync() -> void:
	_dispatch_to_clients({"op": "sync_timer", "time_left": _round_time_left, "total_time": _round_total_time})


func _broadcast_game_event(event: Dictionary) -> void:
	_dispatch_to_clients({"op": "game_event", "event": event})


func _resolve_round_timeout() -> void:
	_round_resolved = true
	_round_active = false
	var active_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
	var res := active_mod.resolve_timeout(_active_word_entry, players, _peer_best_attempts, _round_state, _round_is_boss)
	if res.is_empty():
		for pid: int in players.keys():
			players[pid]["streak"] = 0
		_broadcast_round_finished(0, "Time Up", 0, "timeout")
		return

	var win_pid := int(res.get("peer_id", 0))
	var pts := int(res.get("points", 0))
	if not bool(res.get("already_scored", false)) and win_pid > 0 and players.has(win_pid):
		players[win_pid]["score"] = int(players[win_pid].get("score", 0)) + pts
		var solved_arr: Array = players[win_pid].get("solved_words", [])
		solved_arr.append(str(res.get("solved_label", str(_active_word_entry.get("word", "")))))
		players[win_pid]["solved_words"] = solved_arr
		_sync_player_to_roster(win_pid)

	var keep_streak := bool(res.get("keep_winner_streak", false))
	for pid: int in players.keys():
		if not keep_streak or pid != win_pid or win_pid == 0:
			players[pid]["streak"] = 0
			_sync_player_to_roster(pid)
	var win_name := str(res.get("winner_name", str(players.get(win_pid, {}).get("name", "Player"))))
	_broadcast_round_finished(win_pid, win_name, pts, str(res.get("reason", "timeout")))


func _broadcast_round_finished(winner_id: int, winner_name: String, points: int, reason: String) -> void:
	if _active_transport != null:
		_active_transport.set_round_monitor_active(false)
	var round_gid := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
	var active_mod := GameRegistry.get_module(round_gid)
	var round_entry := active_mod.finalize_round_entry(_active_word_entry, players, _round_state)
	var hold_sec := active_mod.get_round_feedback_hold_sec(winner_id, reason, round_entry)
	if active_mod.should_schedule_repeat_round(winner_id, reason, _solo_active, round_entry):
		round_entry["feedback_hold_sec"] = hold_sec
		round_entry["repeat_scheduled"] = _schedule_repeat_round_if_eligible(active_mod, _active_word_entry)
	if not _solo_active and winner_id > 0 and not bool(round_entry.get("repeat_scheduled", false)):
		for missed_pid_v: Variant in _round_missed_choice_by_peer.keys():
			var missed_pid := int(missed_pid_v)
			if missed_pid != winner_id:
				var missed_item := _active_word_entry.duplicate(true)
				missed_item["chosen_wrong"] = str(_round_missed_choice_by_peer[missed_pid_v])
				if not _peer_personal_missed.has(missed_pid):
					_peer_personal_missed[missed_pid] = []
				(_peer_personal_missed[missed_pid] as Array).append(missed_item)
	for pid: int in players.keys():
		var extra_rem := active_mod.extract_post_match_remediation(round_entry, pid)
		if not extra_rem.is_empty():
			if not _peer_personal_missed.has(pid):
				_peer_personal_missed[pid] = []
			(_peer_personal_missed[pid] as Array).append_array(extra_rem)
	_round_missed_choice_by_peer.clear()

	var scores := {}
	var streaks := {}
	var hearts := {}
	for pid: int in players.keys():
		scores[pid] = int(players[pid].get("score", 0))
		streaks[pid] = int(players[pid].get("streak", 0))
		hearts[pid] = int(players[pid].get("hearts", MAX_HEARTS))
	_waiting_next_round = not _solo_active
	if _waiting_next_round:
		_feedback_advance_timer = hold_sec
	_dispatch_to_clients({
		"op": "round_finished",
		"winner_id": winner_id,
		"winner_name": winner_name,
		"points": points,
		"reason": reason,
		"is_boss": _round_is_boss,
		"scores": scores,
		"streaks": streaks,
		"hearts": hearts,
		"word_entry": round_entry,
	})


func _finish_match(reason: String) -> void:
	var had_unfinished_round := _round_active and not _round_resolved and not _active_word_entry.is_empty()
	_round_active = false
	_round_resolved = true
	_waiting_next_round = false
	_match_in_progress = false
	_last_match_end_reason = reason
	if had_unfinished_round:
		var fin_gid := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
		var fin_mod := GameRegistry.get_module(fin_gid)
		var fin_entry := fin_mod.finalize_round_entry(_active_word_entry, players, _round_state)
		_record_finished_round_summary(0, "", 0, fin_entry, _round_is_boss)
	if _active_transport != null:
		_active_transport.set_round_monitor_active(false)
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
	_dispatch_to_clients({
		"op": "match_ended",
		"scores": scores,
		"streaks": streaks,
		"hearts": hearts,
		"players": final_players,
		"personal_missed": _peer_personal_missed.duplicate(true),
		"round_history": _round_history.duplicate(true),
		"solved_count": _solved_count,
		"solved_boss": _solved_boss,
		"solved_cefrs": _solved_cefrs.duplicate(),
		"multi_claim_words": _multi_claim_words,
		"reason": reason,
	})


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
	if float(_peer_lockout_left.get(sender, 0.0)) > 0.0:
		return
	var game_type := GameRegistry.resolve_round_game_id(host_settings, _active_word_entry)
	var active_mod := GameRegistry.get_module(game_type)
	if active_mod.uses_multi_claim():
		_server_handle_game_action(sender, {"kind": "grid_claim", "payload": guess})
		return
	var target := str(_active_word_entry.get("word", "")).to_upper()
	var clean_guess := guess.strip_edges()
	var vres := active_mod.validate_submission(_active_word_entry, clean_guess)
	var is_correct := bool(vres.get("ok", false))
	var p_rec: Dictionary = players[sender]

	if not is_correct and active_mod.should_track_fallback_attempt(_active_word_entry, clean_guess, _round_is_boss):
		_peer_best_attempts[sender] = clean_guess

	if is_correct:
		_round_resolved = true
		_round_active = false
		_peer_lockout_left.clear()
		var next_streak := int(p_rec.get("streak", 0)) + 1
		p_rec["streak"] = next_streak
		p_rec["best_streak"] = maxi(int(p_rec.get("best_streak", 0)), next_streak)
		var timer_enabled := bool(host_settings.get("timer_enabled", true))
		var manual_hints := int(_peer_manual_hints.get(sender, 0))
		var pts := compute_turn_score(
			str(_active_word_entry.get("cefr", "B1")),
			timer_enabled,
			_round_time_left,
			next_streak,
			manual_hints,
			_peer_auto_hints,
			_round_is_boss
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
		var wrong_res := active_mod.handle_wrong_submission(sender, clean_guess, _active_word_entry, _round_state, players, _solo_active)
		if not wrong_res.is_empty():
			if bool(wrong_res.get("ignore", false)):
				return
			var lockout := float(wrong_res.get("lockout", WRONG_LOCKOUT_SECONDS))
			if lockout > 0.0:
				_peer_lockout_left[sender] = lockout
			if bool(wrong_res.get("track_personal_miss", false)) and not _solo_active:
				_round_missed_choice_by_peer[sender] = str(wrong_res.get("wrong_choice", clean_guess))
			var penalty_reason := str(wrong_res.get("reason", "Wrong choice!"))
			_last_penalty_reason = penalty_reason
			_last_penalty_event = wrong_res.duplicate(true)
			_dispatch_to_clients({
				"op": "player_penalized",
				"peer_id": sender,
				"hearts_left": int(wrong_res.get("hearts_param", p_rec.get("hearts", MAX_HEARTS))),
				"lockout": lockout,
				"reason": penalty_reason,
				"penalty_event": wrong_res.duplicate(true),
			})
			if bool(wrong_res.get("end_round_all_missed", false)):
				_round_resolved = true
				_round_active = false
				_peer_lockout_left.clear()
				_broadcast_round_finished(0, "All Missed", 0, "all_missed")
			return
		_peer_lockout_left[sender] = WRONG_LOCKOUT_SECONDS
		var penalty_reason := str(vres.get("reason", "Not quite!"))
		var fallback_event := {"lockout": WRONG_LOCKOUT_SECONDS, "reason": penalty_reason}
		_last_penalty_reason = penalty_reason
		_last_penalty_event = fallback_event.duplicate(true)
		_dispatch_to_clients({
			"op": "player_penalized",
			"peer_id": sender,
			"hearts_left": int(p_rec.get("hearts", MAX_HEARTS)),
			"lockout": WRONG_LOCKOUT_SECONDS,
			"reason": penalty_reason,
			"penalty_event": fallback_event,
		})


func _schedule_repeat_round_if_eligible(active_mod: GameModule, entry: Dictionary) -> bool:
	if _repeat_spotlights_used >= MAX_REPEAT_SPOTLIGHTS:
		return false
	if bool(entry.get("is_repeat_spotlight", false)):
		return false
	var source_id := str(entry.get("source_id", entry.get("id", ""))).strip_edges()
	if source_id.is_empty() or _repeated_source_ids.has(source_id):
		return false
	var rep_entry := active_mod.build_repeat_round(entry)
	if rep_entry.is_empty():
		return false
	_repeated_source_ids[source_id] = true
	_repeat_spotlights_used += 1
	var insert_idx := mini(_word_queue.size(), _round_index + 1 + REPEAT_SPOTLIGHT_OFFSET)
	_word_queue.insert(insert_idx, rep_entry)
	return true


func _server_handle_game_action(sender: int, action: Dictionary) -> void:
	if not _round_active or _round_resolved or not players.has(sender):
		return
	var kind := str(action.get("kind", ""))
	if kind == "best_attempt":
		_peer_best_attempts[sender] = str(action.get("payload", ""))
		return
	var active_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
	var res := active_mod.handle_peer_action(sender, action, _active_word_entry, _round_state, players, _round_is_boss)
	if res.is_empty():
		return
	if bool(res.get("persist_stats", false)):
		_sync_player_to_roster(sender)
	if res.has("broadcast_event") and res["broadcast_event"] is Dictionary:
		_broadcast_game_event(res["broadcast_event"] as Dictionary)
	if bool(res.get("end_round", false)):
		if bool(res.get("finish_match", false)):
			_solo_endless = false
		_round_resolved = true
		_round_active = false
		_peer_lockout_left.clear()
		var w_pid := int(res.get("winner_id", 0))
		var w_name := str(res.get("winner_name", str(players.get(w_pid, {}).get("name", "Winner"))))
		var w_pts := int(res.get("winner_points", 0))
		_broadcast_round_finished(w_pid, w_name, w_pts, str(res.get("reason", "knockout")))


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
		if bool(_active_word_entry.get("is_survival", false)):
			_solo_endless = false
		_round_resolved = true
		_round_active = false
		_broadcast_round_finished(0, "Skipped", 0, "skipped")


func _bind_transport(transport: MatchTransport) -> void:
	_unbind_transport()
	_active_transport = transport
	if _active_transport == null:
		return
	_active_transport.room_hosted.connect(_on_transport_room_hosted)
	_active_transport.joined_room.connect(_on_transport_joined_room)
	_active_transport.peer_joined.connect(_on_transport_peer_joined)
	_active_transport.peer_left.connect(_on_transport_peer_left)
	_active_transport.peer_reconnecting.connect(_on_transport_peer_reconnecting)
	_active_transport.peer_rejoined.connect(_on_transport_peer_rejoined)
	_active_transport.weak_connection_changed.connect(_on_transport_weak_connection_changed)
	_active_transport.reconnecting_changed.connect(_on_transport_reconnecting_changed)
	_active_transport.connection_status_changed.connect(_on_transport_status_changed)
	_active_transport.packet_received.connect(_on_transport_packet_received)
	_active_transport.transport_error.connect(_on_transport_error)
	_active_transport.disconnected.connect(_on_transport_disconnected)


func _unbind_transport() -> void:
	if _active_transport == null:
		return
	var pairs := [
		["room_hosted", Callable(self, "_on_transport_room_hosted")],
		["joined_room", Callable(self, "_on_transport_joined_room")],
		["peer_joined", Callable(self, "_on_transport_peer_joined")],
		["peer_left", Callable(self, "_on_transport_peer_left")],
		["peer_reconnecting", Callable(self, "_on_transport_peer_reconnecting")],
		["peer_rejoined", Callable(self, "_on_transport_peer_rejoined")],
		["weak_connection_changed", Callable(self, "_on_transport_weak_connection_changed")],
		["reconnecting_changed", Callable(self, "_on_transport_reconnecting_changed")],
		["connection_status_changed", Callable(self, "_on_transport_status_changed")],
		["packet_received", Callable(self, "_on_transport_packet_received")],
		["transport_error", Callable(self, "_on_transport_error")],
		["disconnected", Callable(self, "_on_transport_disconnected")],
	]
	for pair: Array in pairs:
		var sig_name := StringName(str(pair[0]))
		var cb := pair[1] as Callable
		if _active_transport.is_connected(sig_name, cb):
			_active_transport.disconnect(sig_name, cb)
	_active_transport = null


func _on_transport_room_hosted(code: String, status_text: String) -> void:
	current_room_code = code
	connection_status_changed.emit(status_text, true)
	lobby_updated.emit(players.duplicate(true), host_settings.duplicate(true))


func _on_transport_joined_room(code: String, _pid: int, status_text: String) -> void:
	current_room_code = code
	connection_status_changed.emit(status_text, true)
	var reg: Dictionary = {"op": "register", "name": local_player_name}
	var caps: Dictionary = get_client_capabilities()
	for k in caps.keys():
		reg[k] = caps[k]
	_dispatch_to_authority(reg)


func _on_transport_peer_joined(peer_id: int, peer_name: String) -> void:
	if not is_authority_host():
		return
	players[peer_id] = _make_player_record(peer_name)
	_broadcast_lobby_sync()


func _on_transport_peer_reconnecting(peer_id: int, peer_name: String) -> void:
	if not is_authority_host():
		return
	if players.has(peer_id):
		players[peer_id]["reconnecting"] = true
		if not _peer_stall_elapsed.has(peer_id):
			_peer_stall_elapsed[peer_id] = 0.0
		_sync_player_to_roster(peer_id)
		_broadcast_lobby_sync()
		connection_health_changed.emit(false, false, "%s has a weak connection (reconnecting for next round)." % peer_name)


func _on_transport_peer_rejoined(peer_id: int, peer_name: String) -> void:
	if not is_authority_host():
		return
	if players.has(peer_id):
		players[peer_id]["reconnecting"] = false
		players[peer_id]["left"] = false
		players[peer_id]["name"] = peer_name
		_sync_player_to_roster(peer_id)
	else:
		players[peer_id] = _make_player_record(peer_name)
	_peer_stall_elapsed.erase(peer_id)
	_broadcast_lobby_sync()
	if _active_transport != null:
		_active_transport.send_to_peer(peer_id, {
			"op": "round_catchup",
			"round_idx": _round_index,
			"round_active": _round_active,
			"waiting_next": _waiting_next_round,
			"waiting_ready": _waiting_for_peers_ready,
		})
	connection_health_changed.emit(false, false, "%s reconnected!" % peer_name)


func _on_transport_weak_connection_changed(is_weak: bool, message: String) -> void:
	connection_health_changed.emit(is_weak, false, message)


func _on_transport_reconnecting_changed(active: bool, message: String) -> void:
	connection_health_changed.emit(active, active, message)


func _on_transport_status_changed(status_text: String, is_connected_flag: bool) -> void:
	connection_status_changed.emit(status_text, is_connected_flag)


func _on_transport_peer_left(peer_id: int) -> void:
	if not is_mp_active:
		return
	var left_name := str((players.get(peer_id, {}) as Dictionary).get("name", "Player %d" % peer_id))
	if is_authority_host():
		_archive_leaver_if_needed(peer_id)
	players.erase(peer_id)
	_peer_last_acked_round.erase(peer_id)
	_peer_stall_elapsed.erase(peer_id)
	if is_authority_host():
		_handle_rematch_peer_disconnect(peer_id, left_name)
		_broadcast_lobby_sync()
		if (_round_active or _waiting_next_round or _waiting_for_peers_ready) and players.size() <= 1:
			_waiting_for_peers_ready = false
			_finish_match("Opponent disconnected.")
		elif _waiting_for_peers_ready:
			_try_release_ready_gate()
		elif _round_active and not _round_resolved:
			var left_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
			var left_res := left_mod.on_peer_left(_round_state, players)
			if bool(left_res.get("end_round_all_missed", false)):
				_round_resolved = true
				_round_active = false
				_peer_lockout_left.clear()
				_broadcast_round_finished(0, "All Missed", 0, "all_missed")


func _on_transport_error(message: String) -> void:
	leave_room()
	connection_status_changed.emit(message, false)


func _on_transport_disconnected(reason: String) -> void:
	if not is_mp_active:
		return
	leave_room()
	session_aborted.emit(reason)


func _on_transport_packet_received(sender_id: int, payload: Dictionary) -> void:
	if is_authority_host() and _handle_authority_packet(sender_id, payload):
		return
	_handle_client_packet(payload)


func _handle_authority_packet(sender_id: int, payload: Dictionary) -> bool:
	var op := str(payload.get("op", ""))
	match op:
		"register":
			var host_gid: String = str(host_settings.get("game_id", "")).strip_edges()
			var legacy_games: Array[String] = ["anagram", "word_formation", "math_forge", "pattern_spark", "grid_hunt", "collocations", "family_medley"]
			var peer_games_var: Variant = payload.get("supported_games", null)
			var peer_compatible: bool = true
			if peer_games_var is Array:
				var peer_games: Array = peer_games_var as Array
				if not host_gid.is_empty() and not peer_games.has(host_gid):
					peer_compatible = false
			elif not host_gid.is_empty() and not legacy_games.has(host_gid):
				peer_compatible = false
			if not peer_compatible:
				if _active_transport != null:
					_active_transport.send_to_peer(sender_id, {
						"op": "join_rejected",
						"code": "update_required",
						"reason": "missing_game",
						"game_id": host_gid,
						"host_protocol": PROTOCOL_VERSION,
						"host_app_version": str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
					})
				players.erase(sender_id)
				return true
			var clean := str(payload.get("name", "Player")).strip_edges()
			if clean.is_empty():
				clean = "Player %d" % sender_id
			players[sender_id] = _make_player_record(clean)
			_broadcast_lobby_sync()
			return true
		"round_ack":
			var ack_idx: int = int(payload.get("round_idx", -1))
			if ack_idx > int(_peer_last_acked_round.get(sender_id, -1)):
				_peer_last_acked_round[sender_id] = ack_idx
			_peer_stall_elapsed.erase(sender_id)
			if _waiting_for_peers_ready:
				_try_release_ready_gate()
			return true
		"manual_hint":
			if _round_active and not _round_resolved:
				_peer_manual_hints[sender_id] = int(_peer_manual_hints.get(sender_id, 0)) + 1
			return true
		"submit_answer":
			_server_handle_submit_answer(sender_id, str(payload.get("guess", "")))
			return true
		"game_action":
			var act_var: Variant = payload.get("action", {})
			if act_var is Dictionary:
				_server_handle_game_action(sender_id, act_var as Dictionary)
			return true
		"skip_round":
			_server_handle_skip(sender_id)
			return true
		"rematch_reply":
			_server_handle_rematch_reply(sender_id, bool(payload.get("accepted", false)))
			return true
	return false


func _handle_client_packet(payload: Dictionary) -> void:
	var op := str(payload.get("op", ""))
	match op:
		"join_rejected":
			if not is_authority_host():
				var reject_info: Dictionary = {
					"ok": false,
					"reason": str(payload.get("reason", "missing_game")),
					"code": str(payload.get("code", "update_required")),
					"game_id": str(payload.get("game_id", "")),
					"host_protocol": int(payload.get("host_protocol", PROTOCOL_VERSION)),
					"local_protocol": PROTOCOL_VERSION,
					"host_app_version": str(payload.get("host_app_version", "")),
					"local_app_version": str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
				}
				leave_room()
				version_mismatch_detected.emit(reject_info)
		"rematch_invite":
			if not is_authority_host():
				var inv_settings: Dictionary = (payload.get("settings", host_settings) as Dictionary).duplicate(true)
				var inv_compat: Dictionary = check_room_compatibility(inv_settings)
				if not bool(inv_compat.get("ok", true)):
					leave_room()
					version_mismatch_detected.emit(inv_compat)
					return
				host_settings = inv_settings
				rematch_requested.emit(str(payload.get("host_name", "Host")), inv_settings)
		"rematch_bye":
			if not is_authority_host():
				leave_room()
				session_aborted.emit("Left the room after match.")
		"sync_lobby":
			var lobby_settings: Dictionary = (payload.get("settings", {}) as Dictionary).duplicate(true)
			if not is_authority_host():
				var lobby_compat: Dictionary = check_room_compatibility(lobby_settings)
				if not bool(lobby_compat.get("ok", true)):
					leave_room()
					version_mismatch_detected.emit(lobby_compat)
					return
			players = _normalize_players_dict(payload.get("players", {}))
			host_settings = lobby_settings
			lobby_updated.emit(players.duplicate(true), host_settings.duplicate(true))
		"start_round":
			var round_idx := int(payload.get("round_idx", 0))
			var round_settings: Dictionary = (payload.get("settings", {}) as Dictionary).duplicate(true)
			if not is_authority_host():
				var round_compat: Dictionary = check_room_compatibility(round_settings)
				if not bool(round_compat.get("ok", true)):
					leave_room()
					version_mismatch_detected.emit(round_compat)
					return
			if round_idx == 0 and not is_authority_host():
				_reset_session_summary()
			host_settings = round_settings
			var entry: Dictionary = (payload.get("word_entry", {}) as Dictionary).duplicate(true)
			_active_word_entry = entry.duplicate(true)
			var scram: Array = payload.get("scrambled", [])
			if _active_transport != null:
				_active_transport.set_round_monitor_active(not is_authority_host())
			if not is_authority_host():
				_dispatch_to_authority({"op": "round_ack", "round_idx": round_idx})
			round_started.emit(
				round_idx,
				int(payload.get("total_rounds", 0)),
				entry,
				scram,
				bool(payload.get("is_boss", false)),
				host_settings
			)
			timer_synced.emit(float(payload.get("time_left", 0.0)), float(payload.get("total_time", 20.0)))
		"round_catchup":
			if not is_authority_host() and not bool(payload.get("round_active", false)):
				_dispatch_to_authority({"op": "round_ack", "round_idx": int(payload.get("round_idx", -1))})
			connection_health_changed.emit(false, false, "Reconnected! Participating automatically on the next round...")
		"waiting_for_players":
			connection_health_changed.emit(false, false, str(payload.get("message", "Waiting for players to sync...")))
		"sync_timer":
			timer_synced.emit(float(payload.get("time_left", 0.0)), float(payload.get("total_time", 20.0)))
		"auto_assist":
			auto_assist_received.emit(int(payload.get("slot_index", 0)), str(payload.get("letter", "")))
		"player_penalized":
			var pid := int(payload.get("peer_id", 0))
			var hl := int(payload.get("hearts_left", MAX_HEARTS))
			_last_penalty_reason = str(payload.get("reason", "Not quite!"))
			var p_evt: Variant = payload.get("penalty_event", {})
			if p_evt is Dictionary and not (p_evt as Dictionary).is_empty():
				_last_penalty_event = (p_evt as Dictionary).duplicate(true)
			else:
				_last_penalty_event = {"lockout": float(payload.get("lockout", 0.0)), "reason": _last_penalty_reason}
			var pen_mod := GameRegistry.get_module(GameRegistry.resolve_round_game_id(host_settings, _active_word_entry))
			if players.has(pid):
				players[pid]["streak"] = 0
				if not pen_mod.preserves_hearts_on_penalty():
					players[pid]["hearts"] = hl
			player_penalized.emit(pid, hl, float(payload.get("lockout", 0.0)))
		"round_finished":
			if _active_transport != null:
				_active_transport.set_round_monitor_active(false)
			var sc := _normalize_int_map(payload.get("scores", {}))
			var st := _normalize_int_map(payload.get("streaks", {}))
			var ht := _normalize_int_map(payload.get("hearts", {}))
			for pid: int in sc.keys():
				if players.has(pid):
					players[pid]["score"] = sc[pid]
					var next_s := int(st.get(pid, 0))
					players[pid]["streak"] = next_s
					players[pid]["best_streak"] = maxi(int(players[pid].get("best_streak", 0)), next_s)
					players[pid]["hearts"] = int(ht.get(pid, MAX_HEARTS))
			var win_id := int(payload.get("winner_id", 0))
			var win_name := str(payload.get("winner_name", ""))
			var pts := int(payload.get("points", 0))
			var we_copy := (payload.get("word_entry", {}) as Dictionary).duplicate(true)
			var was_boss := bool(payload.get("is_boss", we_copy.get("round_is_boss", we_copy.get("is_boss", _round_is_boss))))
			_record_finished_round_summary(win_id, win_name, pts, we_copy, was_boss)
			round_finished.emit(
				win_id,
				win_name,
				pts,
				str(payload.get("reason", "")),
				sc,
				st,
				ht,
				we_copy
			)
		"match_ended":
			if _active_transport != null:
				_active_transport.set_round_monitor_active(false)
			players = _normalize_players_dict(payload.get("players", {}))
			_last_match_end_reason = str(payload.get("reason", ""))
			var local_id := get_local_peer_id()
			if payload.has("round_history") and payload["round_history"] is Array:
				_round_history.clear()
				for h_item: Variant in payload["round_history"] as Array:
					if h_item is Dictionary:
						_round_history.append((h_item as Dictionary).duplicate(true))
				_recompute_summary_metrics_from_history(local_id)
			_local_personal_missed.clear()
			var pm_map: Variant = payload.get("personal_missed", {})
			if pm_map is Dictionary:
				var raw_list: Variant = (pm_map as Dictionary).get(local_id, (pm_map as Dictionary).get(str(local_id), []))
				if raw_list is Array:
					for item: Variant in raw_list as Array:
						if item is Dictionary:
							_local_personal_missed.append((item as Dictionary).duplicate(true))
			var sc := _normalize_int_map(payload.get("scores", {}))
			var st := _normalize_int_map(payload.get("streaks", {}))
			var ht := _normalize_int_map(payload.get("hearts", {}))
			match_ended.emit(sc, st, ht, players.duplicate(true), _last_match_end_reason)
		"game_event":
			var ev_var: Variant = payload.get("event", {})
			if ev_var is Dictionary:
				_handle_client_game_event((ev_var as Dictionary).duplicate(true))


func _handle_client_game_event(event: Dictionary) -> void:
	if event.has("scores") and event["scores"] is Dictionary:
		var sc := _normalize_int_map(event["scores"])
		for pid: int in sc.keys():
			if players.has(pid):
				players[pid]["score"] = sc[pid]
	if not is_authority_host() and not _solo_active and bool(event.get("accepted", false)):
		var claim_pid := int(event.get("owner_id", event.get("peer_id", 0)))
		if players.has(claim_pid):
			var next_s := int(players[claim_pid].get("streak", 0)) + 1
			players[claim_pid]["streak"] = next_s
			players[claim_pid]["best_streak"] = maxi(int(players[claim_pid].get("best_streak", 0)), next_s)
	game_event_received.emit(event)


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
