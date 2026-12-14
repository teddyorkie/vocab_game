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
signal transport_error(message: String)
signal disconnected(reason: String)

const CONNECT_TIMEOUT_SEC := 3.0

var _ws: WebSocketPeer
var _active := false
var _connected := false
var _is_host := false
var _pending_action := ""  # "create" | "join"
var _pending_code := ""
var _pending_name := "Player"
var _pending_metadata: Dictionary = {}
var _local_peer_id := 0
var _room_code := ""
var _connect_elapsed := 0.0

var _probe_ws: WebSocketPeer
var _probe_active := false
var _probe_sent := false
var _probe_code := ""
var _probe_mode := "room_info"  # "room_info" | "availability"
var _probe_elapsed := 0.0


func _process(delta: float) -> void:
	_poll_probe(delta)
	if not _active or _ws == null:
		return
	_ws.poll()
	if _ws == null:
		return
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_connect_elapsed = 0.0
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
		close_transport()
		if was_connected:
			disconnected.emit("Relay connection closed (%d %s)." % [code, reason])
		else:
			transport_error.emit("Relay server not available. Can only play Solo mode.")
	elif not _connected:
		_connect_elapsed += delta
		if _connect_elapsed >= CONNECT_TIMEOUT_SEC:
			close_transport()
			transport_error.emit("Relay server not available. Can only play Solo mode.")


func host_room(relay_url: String, player_name: String, metadata: Dictionary = {}) -> Error:
	close_transport()
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(relay_url)
	if err != OK:
		return err
	_active = true
	_connected = false
	_is_host = true
	_pending_action = "create"
	_pending_name = player_name
	_pending_metadata = metadata.duplicate(true)
	return OK


func update_room_metadata(metadata: Dictionary) -> void:
	_pending_metadata = metadata.duplicate(true)
	if _is_host and _connected:
		_send_json({"type": "update_room_meta", "metadata": _pending_metadata})


func probe_relay(relay_url: String) -> Error:
	close_probe()
	_probe_ws = WebSocketPeer.new()
	var err := _probe_ws.connect_to_url(relay_url)
	if err != OK:
		_probe_ws = null
		return err
	_probe_active = true
	_probe_sent = false
	_probe_mode = "availability"
	_probe_code = "__PING__"
	_probe_elapsed = 0.0
	return OK


func query_room_info(relay_url: String, code: String) -> Error:
	close_probe()
	var clean_code := code.strip_edges().to_upper()
	if clean_code.length() < 4:
		return ERR_INVALID_PARAMETER
	_probe_ws = WebSocketPeer.new()
	var err := _probe_ws.connect_to_url(relay_url)
	if err != OK:
		_probe_ws = null
		return err
	_probe_active = true
	_probe_sent = false
	_probe_mode = "room_info"
	_probe_code = clean_code
	_probe_elapsed = 0.0
	return OK


func close_probe() -> void:
	if _probe_ws != null and _probe_ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_probe_ws.close()
	_probe_ws = null
	_probe_active = false
	_probe_sent = false
	_probe_mode = "room_info"
	_probe_code = ""
	_probe_elapsed = 0.0


func join_room(relay_url: String, code: String, player_name: String) -> Error:
	close_transport()
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(relay_url)
	if err != OK:
		return err
	_active = true
	_connected = false
	_is_host = false
	_pending_action = "join"
	_pending_code = code.strip_edges().to_upper()
	_pending_name = player_name
	return OK


func close_transport() -> void:
	close_probe()
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_ws = null
	_active = false
	_connected = false
	_is_host = false
	_local_peer_id = 0
	_room_code = ""
	_pending_metadata.clear()
	_connect_elapsed = 0.0


func _poll_probe(delta: float) -> void:
	if not _probe_active or _probe_ws == null:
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
		var q_code := _probe_code
		var p_mode := _probe_mode
		close_probe()
		if p_mode == "availability":
			relay_availability_checked.emit(false, "Relay server not available. Can only play Solo mode.")
		else:
			room_info_received.emit({"found": false, "code": q_code, "unreachable": true, "message": "Relay server not available. Can only play Solo mode."})
	elif not _probe_sent:
		_probe_elapsed += delta
		if _probe_elapsed >= CONNECT_TIMEOUT_SEC:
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
