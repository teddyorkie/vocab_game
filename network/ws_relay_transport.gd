class_name WsRelayTransport
extends Node
## Client transport for the WebSocket relay server (6-char room codes across NATs).

signal room_hosted(room_code: String)
signal joined_room(room_code: String, peer_id: int)
signal peer_joined(peer_id: int, peer_name: String)
signal peer_left(peer_id: int)
signal packet_received(sender_id: int, payload: Dictionary)
signal room_info_received(info: Dictionary)
signal relay_availability_checked(available: bool, message: String)
signal relay_probe_status(message: String)
signal transport_error(message: String)
signal disconnected(reason: String)

const CONNECT_TIMEOUT_SEC := 3.0
const REMOTE_INITIAL_TRY_SEC := 4.0
const REMOTE_WAKE_WINDOW_SEC := 35.0
const REMOTE_RETRY_INTERVAL_SEC := 2.5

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

var _probe_ws: WebSocketPeer
var _probe_active := false
var _probe_sent := false
var _probe_code := ""
var _probe_mode := "room_info"  # "room_info" | "availability"
var _probe_url := ""
var _probe_is_remote := false
var _probe_elapsed := 0.0
var _probe_total_elapsed := 0.0
var _probe_retry_wait := 0.0
var _probe_wake_sent := false
var _wake_http: HTTPRequest
var _wake_in_flight := false


static func normalize_relay_url(raw: String) -> String:
	var s := raw.strip_edges()
	if s.is_empty():
		return ""
	while s.ends_with("/"):
		s = s.substr(0, s.length() - 1)
	var lower := s.to_lower()
	if lower.begins_with("https://"):
		s = "wss://" + s.substr(8)
	elif lower.begins_with("http://"):
		s = "ws://" + s.substr(7)
	elif not lower.begins_with("wss://") and not lower.begins_with("ws://"):
		s = "wss://" + s
	return s


static func to_http_health_url(ws_url: String) -> String:
	var clean := normalize_relay_url(ws_url)
	if clean.is_empty():
		return ""
	var lower := clean.to_lower()
	if lower.begins_with("wss://"):
		return "https://" + clean.substr(6) + "/"
	if lower.begins_with("ws://"):
		return "http://" + clean.substr(5) + "/"
	return clean + "/"


static func is_local_url(ws_url: String) -> bool:
	var lower := normalize_relay_url(ws_url).to_lower()
	return lower.contains("://127.0.0.1") or lower.contains("://localhost") or lower.contains("://[::1]")


func _process(delta: float) -> void:
	_poll_probe(delta)
	if not _active:
		return
	if not _connected and _active_retry_wait > 0.0:
		_active_total_elapsed += delta
		_active_retry_wait -= delta
		if _active_retry_wait <= 0.0:
			if _active_total_elapsed >= REMOTE_WAKE_WINDOW_SEC:
				close_transport()
				transport_error.emit("Relay server not available. Can only play Solo mode.")
				return
			_ws = WebSocketPeer.new()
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
		while _active and _ws != null and _ws.get_available_packet_count() > 0:
			var raw := _ws.get_packet().get_string_from_utf8()
			_handle_raw_message(raw)
	elif state == WebSocketPeer.STATE_CLOSED:
		var was_connected := _connected
		var code := _ws.get_close_code()
		var reason := _ws.get_close_reason()
		if was_connected:
			close_transport()
			disconnected.emit("Relay connection closed (%d %s)." % [code, reason])
		elif _active_is_remote and _active_total_elapsed < REMOTE_WAKE_WINDOW_SEC - 1.0:
			_schedule_active_wake_retry()
		else:
			close_transport()
			transport_error.emit("Relay server not available. Can only play Solo mode.")
	elif not _connected:
		_connect_elapsed += delta
		_active_total_elapsed += delta
		var try_limit := REMOTE_INITIAL_TRY_SEC if _active_is_remote else CONNECT_TIMEOUT_SEC
		if _connect_elapsed >= try_limit:
			if _active_is_remote and _active_total_elapsed < REMOTE_WAKE_WINDOW_SEC - 1.0:
				_schedule_active_wake_retry()
			else:
				close_transport()
				transport_error.emit("Relay server not available. Can only play Solo mode.")


func _schedule_active_wake_retry() -> void:
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_ws = null
	_connect_elapsed = 0.0
	_active_retry_wait = REMOTE_RETRY_INTERVAL_SEC
	if not _active_wake_sent:
		_active_wake_sent = true
		_trigger_http_wakeup(_active_url)
	var secs_left := maxi(1, ceili(REMOTE_WAKE_WINDOW_SEC - _active_total_elapsed))
	relay_probe_status.emit("Cloud relay is waking up — please wait up to 30s... (%ds)" % secs_left)


func _ensure_wake_http() -> HTTPRequest:
	if _wake_http == null or not is_instance_valid(_wake_http):
		_wake_http = HTTPRequest.new()
		_wake_http.name = "WakeHttp"
		_wake_http.timeout = 30.0
		add_child(_wake_http)
		_wake_http.request_completed.connect(_on_wake_http_completed)
	return _wake_http


func _trigger_http_wakeup(ws_url: String) -> void:
	if DisplayServer.get_name() == "headless" and not OS.has_feature("android"):
		# Keep HTTP warmup active unless headless mock local URL (already gated by is_local_url)
		pass
	var http_url := to_http_health_url(ws_url)
	if http_url.is_empty() or _wake_in_flight:
		return
	var req := _ensure_wake_http()
	_wake_in_flight = true
	var err := req.request(http_url)
	if err != OK:
		_wake_in_flight = false


func _on_wake_http_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_wake_in_flight = false
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 400:
		if _probe_active and _probe_retry_wait > 0.0:
			_probe_retry_wait = 0.01
		if _active and not _connected and _active_retry_wait > 0.0:
			_active_retry_wait = 0.01


func host_room(relay_url: String, player_name: String, metadata: Dictionary = {}) -> Error:
	close_transport()
	var clean_url := normalize_relay_url(relay_url)
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(clean_url)
	if err != OK:
		_ws = null
		return err
	_active = true
	_connected = false
	_is_host = true
	_pending_action = "create"
	_pending_name = player_name
	_pending_metadata = metadata.duplicate(true)
	_active_url = clean_url
	_active_is_remote = not is_local_url(clean_url)
	_active_total_elapsed = 0.0
	_active_retry_wait = 0.0
	_active_wake_sent = false
	return OK


func update_room_metadata(metadata: Dictionary) -> void:
	_pending_metadata = metadata.duplicate(true)
	if _is_host and _connected:
		_send_json({"type": "update_room_meta", "metadata": _pending_metadata})


func probe_relay(relay_url: String) -> Error:
	close_probe()
	var clean_url := normalize_relay_url(relay_url)
	_probe_ws = WebSocketPeer.new()
	var err := _probe_ws.connect_to_url(clean_url)
	if err != OK:
		_probe_ws = null
		return err
	_probe_active = true
	_probe_sent = false
	_probe_mode = "availability"
	_probe_code = "__PING__"
	_probe_url = clean_url
	_probe_is_remote = not is_local_url(clean_url)
	_probe_elapsed = 0.0
	_probe_total_elapsed = 0.0
	_probe_retry_wait = 0.0
	_probe_wake_sent = false
	return OK


func query_room_info(relay_url: String, code: String) -> Error:
	close_probe()
	var clean_code := code.strip_edges().to_upper()
	if clean_code.length() < 4:
		return ERR_INVALID_PARAMETER
	var clean_url := normalize_relay_url(relay_url)
	_probe_ws = WebSocketPeer.new()
	var err := _probe_ws.connect_to_url(clean_url)
	if err != OK:
		_probe_ws = null
		return err
	_probe_active = true
	_probe_sent = false
	_probe_mode = "room_info"
	_probe_code = clean_code
	_probe_url = clean_url
	_probe_is_remote = not is_local_url(clean_url)
	_probe_elapsed = 0.0
	_probe_total_elapsed = 0.0
	_probe_retry_wait = 0.0
	_probe_wake_sent = false
	return OK


func close_probe() -> void:
	if _probe_ws != null and _probe_ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_probe_ws.close()
	_probe_ws = null
	_probe_active = false
	_probe_sent = false
	_probe_mode = "room_info"
	_probe_code = ""
	_probe_url = ""
	_probe_is_remote = false
	_probe_elapsed = 0.0
	_probe_total_elapsed = 0.0
	_probe_retry_wait = 0.0
	_probe_wake_sent = false


func join_room(relay_url: String, code: String, player_name: String) -> Error:
	close_transport()
	var clean_url := normalize_relay_url(relay_url)
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(clean_url)
	if err != OK:
		_ws = null
		return err
	_active = true
	_connected = false
	_is_host = false
	_pending_action = "join"
	_pending_code = code.strip_edges().to_upper()
	_pending_name = player_name
	_active_url = clean_url
	_active_is_remote = not is_local_url(clean_url)
	_active_total_elapsed = 0.0
	_active_retry_wait = 0.0
	_active_wake_sent = false
	return OK


func close_transport() -> void:
	close_probe()
	if _wake_http != null and is_instance_valid(_wake_http):
		_wake_http.cancel_request()
	_wake_in_flight = false
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_ws = null
	_active = false
	_connected = false
	_is_host = false
	_active_url = ""
	_active_is_remote = false
	_active_total_elapsed = 0.0
	_active_retry_wait = 0.0
	_active_wake_sent = false
	_local_peer_id = 0
	_room_code = ""
	_pending_metadata.clear()
	_connect_elapsed = 0.0


func _poll_probe(delta: float) -> void:
	if not _probe_active:
		return
	if _probe_retry_wait > 0.0:
		_probe_total_elapsed += delta
		_probe_retry_wait -= delta
		if _probe_retry_wait <= 0.0:
			if _probe_total_elapsed >= REMOTE_WAKE_WINDOW_SEC:
				_finish_probe_unreachable()
				return
			_probe_ws = WebSocketPeer.new()
			var r_err := _probe_ws.connect_to_url(_probe_url)
			if r_err != OK:
				_probe_ws = null
				_probe_retry_wait = REMOTE_RETRY_INTERVAL_SEC
			else:
				_probe_elapsed = 0.0
				_probe_sent = false
		return
	if _probe_ws == null:
		return
	_probe_ws.poll()
	if _probe_ws == null:
		return
	var state := _probe_ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_probe_elapsed = 0.0
		if not _probe_sent:
			_probe_sent = true
			_probe_ws.send_text(JSON.stringify({"type": "room_info", "code": _probe_code}))
		while _probe_active and _probe_ws != null and _probe_ws.get_available_packet_count() > 0:
			var raw := _probe_ws.get_packet().get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				var msg := parsed as Dictionary
				if str(msg.get("type", "")) == "room_info":
					var p_mode := _probe_mode
					close_probe()
					if p_mode == "availability":
						relay_availability_checked.emit(true, "Relay server ready — set your name & filters, then tap Create Room.")
					else:
						room_info_received.emit(msg)
					return
	elif state == WebSocketPeer.STATE_CLOSED:
		if _probe_is_remote and _probe_total_elapsed < REMOTE_WAKE_WINDOW_SEC - 1.0:
			_schedule_probe_wake_retry()
		else:
			_finish_probe_unreachable()
	elif not _probe_sent:
		_probe_elapsed += delta
		_probe_total_elapsed += delta
		var try_limit := REMOTE_INITIAL_TRY_SEC if _probe_is_remote else CONNECT_TIMEOUT_SEC
		if _probe_elapsed >= try_limit:
			if _probe_is_remote and _probe_total_elapsed < REMOTE_WAKE_WINDOW_SEC - 1.0:
				_schedule_probe_wake_retry()
			else:
				_finish_probe_unreachable()


func _schedule_probe_wake_retry() -> void:
	if _probe_ws != null and _probe_ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_probe_ws.close()
	_probe_ws = null
	_probe_elapsed = 0.0
	_probe_sent = false
	_probe_retry_wait = REMOTE_RETRY_INTERVAL_SEC
	if not _probe_wake_sent:
		_probe_wake_sent = true
		_trigger_http_wakeup(_probe_url)
	var secs_left := maxi(1, ceili(REMOTE_WAKE_WINDOW_SEC - _probe_total_elapsed))
	relay_probe_status.emit("Cloud server is waking up — please wait up to 30s... (%ds)" % secs_left)


func _finish_probe_unreachable() -> void:
	var q_code := _probe_code
	var p_mode := _probe_mode
	close_probe()
	if p_mode == "availability":
		relay_availability_checked.emit(false, "Relay server not available. Can only play Solo mode.")
	else:
		room_info_received.emit({"found": false, "code": q_code, "unreachable": true, "message": "Relay server not available. Can only play Solo mode."})


func is_host() -> bool:
	return _is_host


func get_local_peer_id() -> int:
	return _local_peer_id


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


func _send_pending_handshake() -> void:
	if _pending_action == "create":
		_send_json({"type": "create_room", "name": _pending_name, "metadata": _pending_metadata})
	elif _pending_action == "join":
		_send_json({"type": "join_room", "code": _pending_code, "name": _pending_name})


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
			room_hosted.emit(_room_code)
		"joined_room":
			_room_code = str(msg.get("code", ""))
			_local_peer_id = int(msg.get("peer_id", 0))
			joined_room.emit(_room_code, _local_peer_id)
		"peer_joined":
			peer_joined.emit(int(msg.get("peer_id", 0)), str(msg.get("name", "Player")))
		"peer_left":
			peer_left.emit(int(msg.get("peer_id", 0)))
		"relay":
			var sender := int(msg.get("sender", 0))
			var payload: Variant = msg.get("payload", {})
			if payload is Dictionary:
				packet_received.emit(sender, payload as Dictionary)
		"room_closed":
			var reason := str(msg.get("reason", "Room closed."))
			close_transport()
			disconnected.emit(reason)
		"error":
			transport_error.emit(str(msg.get("message", "Relay error")))
