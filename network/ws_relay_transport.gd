class_name WsRelayTransport
extends MatchTransport
## WebSocket relay MatchTransport adapter (6-char room codes across NATs, weak-link monitor, auto-reconnect).

const CONNECT_TIMEOUT_SEC := 3.0
const REMOTE_INITIAL_TRY_SEC := 4.0
const REMOTE_WAKE_WINDOW_SEC := 35.0
const REMOTE_RETRY_INTERVAL_SEC := 2.5
const WS_BUFFER_BYTES := 262144
const WEAK_LINK_SILENCE_SEC := 2.5
const RECONNECT_RETRY_MIN_SEC := 1.2
const RECONNECT_RETRY_MAX_SEC := 3.5

var _ws: WebSocketPeer
var _active := false
var _connected := false
var _is_host := false
var _pending_action := ""  # "create" | "join"
var _pending_code := ""
var _pending_name := "Player"
var _pending_metadata: Dictionary = {}
var _active_url := ""
var _active_is_remote := false
var _active_total_elapsed := 0.0
var _active_retry_wait := 0.0
var _active_wake_sent := false
var _local_peer_id := 0
var _room_code := ""
var _connect_elapsed := 0.0

var _allow_reconnect := false
var _reconnecting := false
var _reconnect_attempt := 0
var _reconnect_peer_id := 0
var _reconnect_code := ""
var _reconnect_name := ""
var _reconnect_url := ""
var _round_monitor_active := false
var _silence_elapsed := 0.0
var _weak_notified := false
var _deferred_timer_sync: Dictionary = {}

var _wake_helper := RelayWakeHelper.new()


static func normalize_relay_url(raw: String) -> String:
	return RelayWakeHelper.normalize_relay_url(raw)


static func to_http_health_url(ws_url: String) -> String:
	return RelayWakeHelper.to_http_health_url(ws_url)


static func is_local_url(ws_url: String) -> bool:
	return RelayWakeHelper.is_local_url(ws_url)


static func configure_ws_buffers(ws: WebSocketPeer) -> void:
	RelayWakeHelper.configure_ws_buffers(ws)


func set_round_monitor_active(active: bool) -> void:
	_round_monitor_active = active
	_silence_elapsed = 0.0
	if not active and _weak_notified:
		_weak_notified = false
		weak_connection_changed.emit(false, "")


func _process(delta: float) -> void:
	if not _active:
		return
	if not _connected and _active_retry_wait > 0.0:
		if _reconnecting:
			_active_retry_wait -= delta
			if _active_retry_wait <= 0.0:
				_begin_reconnect_socket()
			return
		_active_total_elapsed += delta
		_active_retry_wait -= delta
		if _active_retry_wait <= 0.0:
			if _active_total_elapsed >= REMOTE_WAKE_WINDOW_SEC:
				close_transport()
				transport_error.emit("Relay server not available. Can only play Solo mode.")
				return
			_ws = WebSocketPeer.new()
			configure_ws_buffers(_ws)
			var r_err := _ws.connect_to_url(_active_url)
			if r_err != OK:
				_ws = null
				_active_retry_wait = REMOTE_RETRY_INTERVAL_SEC
			else:
				_connect_elapsed = 0.0
		return
	if _ws == null:
		return
	_ws.poll()
	if _ws == null:
		return
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_connect_elapsed = 0.0
		_active_retry_wait = 0.0
		if not _connected:
			_connected = true
			_send_pending_handshake()
		var got_any_packet := false
		_deferred_timer_sync.clear()
		while _active and _ws != null and _ws.get_available_packet_count() > 0:
			got_any_packet = true
			var raw := _ws.get_packet().get_string_from_utf8()
			_handle_raw_message(raw)
		if not _deferred_timer_sync.is_empty():
			var timer_snap := _deferred_timer_sync.duplicate(true)
			_deferred_timer_sync.clear()
			packet_received.emit(1, timer_snap)
		if got_any_packet:
			_silence_elapsed = 0.0
			if _weak_notified:
				_weak_notified = false
				weak_connection_changed.emit(false, "")
		elif _connected and _round_monitor_active and not _is_host and not _reconnecting:
			_silence_elapsed += delta
			if _silence_elapsed >= WEAK_LINK_SILENCE_SEC and not _weak_notified:
				_weak_notified = true
				weak_connection_changed.emit(true, "Weak connection — syncing with room...")
	elif state == WebSocketPeer.STATE_CLOSED:
		var was_connected := _connected
		var code := _ws.get_close_code()
		var reason := _ws.get_close_reason()
		if _reconnecting or (was_connected and _allow_reconnect and not _is_host):
			_schedule_guest_reconnect()
		elif was_connected:
			close_transport()
			disconnected.emit("Relay connection closed (%d %s)." % [code, reason])
		elif _active_is_remote and _active_total_elapsed < REMOTE_WAKE_WINDOW_SEC - 1.0:
			_schedule_active_wake_retry()
		else:
			close_transport()
			transport_error.emit("Relay server not available. Can only play Solo mode.")
	elif not _connected:
		_connect_elapsed += delta
		var try_limit := REMOTE_INITIAL_TRY_SEC if (_active_is_remote and not _reconnecting) else CONNECT_TIMEOUT_SEC
		if _reconnecting:
			if _connect_elapsed >= try_limit:
				_schedule_guest_reconnect()
			return
		_active_total_elapsed += delta
		if _connect_elapsed >= try_limit:
			if _active_is_remote and _active_total_elapsed < REMOTE_WAKE_WINDOW_SEC - 1.0:
				_schedule_active_wake_retry()
			else:
				close_transport()
				transport_error.emit("Relay server not available. Can only play Solo mode.")


func host_room(player_name: String, settings: Dictionary, config: Dictionary = {}) -> Error:
	close_transport()
	var clean_url := normalize_relay_url(str(config.get("relay_url", "")))
	_ws = WebSocketPeer.new()
	configure_ws_buffers(_ws)
	var err := _ws.connect_to_url(clean_url)
	if err != OK:
		_ws = null
		transport_error.emit("Relay server not available. Can only play Solo mode.")
		return err
	_active = true
	_connected = false
	_is_host = true
	_pending_action = "create"
	_pending_name = player_name
	_pending_metadata = settings.duplicate(true)
	_active_url = clean_url
	_active_is_remote = not is_local_url(clean_url)
	_active_total_elapsed = 0.0
	_active_retry_wait = 0.0
	_active_wake_sent = false
	if _active_is_remote:
		connection_status_changed.emit("Connecting to cloud relay (may take up to 30s if waking)...", false)
	else:
		connection_status_changed.emit("Checking relay server...", false)
	return OK


func join_room(player_name: String, code_or_address: String, config: Dictionary = {}) -> Error:
	close_transport()
	var clean_code := code_or_address.strip_edges().to_upper()
	if clean_code.length() < 4:
		connection_status_changed.emit("Enter the 6-character relay room code.", false)
		return ERR_INVALID_PARAMETER
	var clean_url := normalize_relay_url(str(config.get("relay_url", "")))
	_ws = WebSocketPeer.new()
	configure_ws_buffers(_ws)
	var err := _ws.connect_to_url(clean_url)
	if err != OK:
		_ws = null
		transport_error.emit("Relay error: %s" % error_string(err))
		return err
	_active = true
	_connected = false
	_is_host = false
	_pending_action = "join"
	_pending_code = clean_code
	_pending_name = player_name
	_active_url = clean_url
	_active_is_remote = not is_local_url(clean_url)
	_active_total_elapsed = 0.0
	_active_retry_wait = 0.0
	_active_wake_sent = false
	connection_status_changed.emit("Joining room %s via relay..." % clean_code, false)
	return OK


func update_room_metadata(metadata: Dictionary) -> void:
	_pending_metadata = metadata.duplicate(true)
	if _is_host and _connected:
		_send_json({"type": "update_room_meta", "metadata": _pending_metadata})


func leave_gracefully() -> void:
	_allow_reconnect = false
	_reconnecting = false
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send_json({"type": "leave_room"})
	close_transport()


func close_transport() -> void:
	_wake_helper.cancel()
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_ws = null
	_active = false
	_connected = false
	_is_host = false
	_allow_reconnect = false
	_reconnecting = false
	_reconnect_attempt = 0
	_reconnect_peer_id = 0
	_reconnect_code = ""
	_reconnect_name = ""
	_reconnect_url = ""
	_round_monitor_active = false
	_silence_elapsed = 0.0
	_weak_notified = false
	_deferred_timer_sync.clear()
	_active_url = ""
	_active_is_remote = false
	_active_total_elapsed = 0.0
	_active_retry_wait = 0.0
	_active_wake_sent = false
	_local_peer_id = 0
	_room_code = ""
	_pending_metadata.clear()
	_connect_elapsed = 0.0


func is_host() -> bool:
	return _is_host


func get_local_peer_id() -> int:
	return _local_peer_id


func get_room_code() -> String:
	return _room_code


func is_reconnecting() -> bool:
	return _reconnecting


func is_reconnect_allowed() -> bool:
	return _allow_reconnect


func send_to_host(payload: Dictionary) -> void:
	if _is_host:
		packet_received.emit(1, payload)
	else:
		_send_json({"type": "relay", "target": 1, "payload": payload})


func send_to_peer(target_id: int, payload: Dictionary) -> void:
	if target_id == _local_peer_id:
		packet_received.emit(_local_peer_id, payload)
	else:
		_send_json({"type": "relay", "target": target_id, "payload": payload})


func broadcast_from_host(payload: Dictionary, include_local: bool = true) -> void:
	if include_local:
		packet_received.emit(1, payload)
	_send_json({"type": "relay", "target": 0, "payload": payload})


func _schedule_guest_reconnect() -> void:
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_ws = null
	_connected = false
	_connect_elapsed = 0.0
	_silence_elapsed = 0.0
	if not _reconnecting:
		_reconnecting = true
		_reconnect_attempt = 0
		_reconnect_peer_id = _local_peer_id
		_reconnect_code = _room_code if not _room_code.is_empty() else _pending_code
		_reconnect_name = _pending_name
		_reconnect_url = _active_url
	_reconnect_attempt += 1
	_active_retry_wait = minf(RECONNECT_RETRY_MAX_SEC, RECONNECT_RETRY_MIN_SEC + 0.35 * float(mini(6, _reconnect_attempt - 1)))
	var msg := "Weak connection — trying to reconnect for the next round (attempt #%d)..." % _reconnect_attempt
	reconnecting_changed.emit(true, msg)
	connection_status_changed.emit(msg, false)


func _begin_reconnect_socket() -> void:
	if not _active or not _allow_reconnect or _reconnect_url.is_empty():
		return
	_ws = WebSocketPeer.new()
	configure_ws_buffers(_ws)
	_pending_action = "join"
	_pending_code = _reconnect_code
	_pending_name = _reconnect_name
	var err := _ws.connect_to_url(_reconnect_url)
	if err != OK:
		_ws = null
		_schedule_guest_reconnect()
	else:
		_connect_elapsed = 0.0


func _schedule_active_wake_retry() -> void:
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_ws = null
	_connect_elapsed = 0.0
	_active_retry_wait = REMOTE_RETRY_INTERVAL_SEC
	if not _active_wake_sent:
		_active_wake_sent = true
		_wake_helper.trigger_wakeup(self, _active_url, func() -> void:
			if _active and not _connected and _active_retry_wait > 0.0:
				_active_retry_wait = 0.01
		)
	var secs_left := maxi(1, ceili(REMOTE_WAKE_WINDOW_SEC - _active_total_elapsed))
	connection_status_changed.emit("Cloud relay is waking up — please wait up to 30s... (%ds)" % secs_left, false)


func _send_pending_handshake() -> void:
	if _pending_action == "create":
		_send_json({"type": "create_room", "name": _pending_name, "metadata": _pending_metadata})
	elif _pending_action == "join":
		var join_msg := {"type": "join_room", "code": _pending_code, "name": _pending_name}
		if _reconnecting and _reconnect_peer_id > 1:
			join_msg["resume_peer_id"] = _reconnect_peer_id
		_send_json(join_msg)


func _send_json(data: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(data))


func _handle_raw_message(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var msg := parsed as Dictionary
	var mtype := str(msg.get("type", ""))

	match mtype:
		"room_created":
			_room_code = str(msg.get("code", ""))
			_local_peer_id = int(msg.get("peer_id", 1))
			_allow_reconnect = false
			room_hosted.emit(_room_code, "Hosting Online Room: %s" % _room_code)
		"joined_room":
			var was_reconn := _reconnecting or bool(msg.get("reconnected", false))
			_room_code = str(msg.get("code", ""))
			_local_peer_id = int(msg.get("peer_id", 0))
			_allow_reconnect = true
			_reconnecting = false
			_reconnect_attempt = 0
			_weak_notified = false
			_silence_elapsed = 0.0
			if was_reconn:
				reconnecting_changed.emit(false, "Reconnected! Ready for the next round.")
			joined_room.emit(_room_code, _local_peer_id, "Connected to Online Room %s!" % _room_code)
		"peer_joined":
			peer_joined.emit(int(msg.get("peer_id", 0)), str(msg.get("name", "Player")))
		"peer_left":
			peer_left.emit(int(msg.get("peer_id", 0)))
		"peer_reconnecting":
			peer_reconnecting.emit(int(msg.get("peer_id", 0)), str(msg.get("name", "Player")))
		"peer_rejoined":
			peer_rejoined.emit(int(msg.get("peer_id", 0)), str(msg.get("name", "Player")))
		"relay":
			var sender := int(msg.get("sender", 0))
			var payload: Variant = msg.get("payload", {})
			if payload is Dictionary:
				var pdict := payload as Dictionary
				var op := str(pdict.get("op", ""))
				if op == "sync_timer":
					_deferred_timer_sync = pdict
					return
				if op in ["start_round", "round_finished", "match_ended"]:
					_deferred_timer_sync.clear()
				if op == "match_ended" or op == "rematch_bye":
					_allow_reconnect = false
				packet_received.emit(sender, pdict)
		"room_closed":
			var reason := str(msg.get("reason", "Room closed."))
			close_transport()
			disconnected.emit(reason)
		"error":
			var err_code := str(msg.get("code", ""))
			var err_msg := str(msg.get("message", "Relay error"))
			if _reconnecting and err_code != "match_over" and err_code != "room_not_found":
				_schedule_guest_reconnect()
				return
			close_transport()
			transport_error.emit(err_msg)
