class_name RelayWakeHelper
extends RefCounted
## Shared WebSocket relay URL normalization, buffer sizing, and Render cold-start HTTP wakeup helper.

const CONNECT_TIMEOUT_SEC := 3.0
const REMOTE_INITIAL_TRY_SEC := 4.0
const REMOTE_WAKE_WINDOW_SEC := 35.0
const REMOTE_RETRY_INTERVAL_SEC := 2.5
const WS_BUFFER_BYTES := 262144

var _wake_http: HTTPRequest
var _wake_in_flight := false
var _on_awake := Callable()

var _socket_factory: Callable = Callable()
var _ws: Variant = null
var _active := false
var _connected := false
var _url := ""
var _is_remote := false
var _waking_prefix := "Cloud relay"
var _connect_elapsed := 0.0
var _total_elapsed := 0.0
var _retry_wait := 0.0
var _wake_sent := false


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


static func configure_ws_buffers(ws: Variant) -> void:
	if ws is WebSocketPeer:
		var peer := ws as WebSocketPeer
		peer.inbound_buffer_size = WS_BUFFER_BYTES
		peer.outbound_buffer_size = WS_BUFFER_BYTES


func set_socket_factory(factory: Callable) -> void:
	_socket_factory = factory


func _create_socket() -> Variant:
	var sock: Variant = _socket_factory.call() if _socket_factory.is_valid() else WebSocketPeer.new()
	configure_ws_buffers(sock)
	return sock


func begin_connect(host_node: Node, ws_url: String, waking_prefix: String = "Cloud relay") -> Error:
	close()
	var clean_url := normalize_relay_url(ws_url)
	var sock: Variant = _create_socket()
	if sock == null:
		return ERR_CANT_CREATE
	var err: Error = sock.connect_to_url(clean_url)
	if err != OK:
		return err
	_ws = sock
	_active = true
	_connected = false
	_url = clean_url
	_is_remote = not is_local_url(clean_url)
	_waking_prefix = waking_prefix
	_connect_elapsed = 0.0
	_total_elapsed = 0.0
	_retry_wait = 0.0
	_wake_sent = false
	_host_node = host_node
	return OK


func open_direct_socket(ws_url: String) -> Error:
	close()
	var clean_url := normalize_relay_url(ws_url)
	var sock: Variant = _create_socket()
	if sock == null:
		return ERR_CANT_CREATE
	var err: Error = sock.connect_to_url(clean_url)
	if err != OK:
		return err
	_ws = sock
	_active = true
	_connected = false
	_url = clean_url
	_is_remote = not is_local_url(clean_url)
	_connect_elapsed = 0.0
	return OK


func is_active() -> bool:
	return _active


func is_connected_open() -> bool:
	return _connected


func get_url() -> String:
	return _url


func is_remote() -> bool:
	return _is_remote


func poll(delta: float, allow_wake_retry: bool = true) -> Dictionary:
	if not _active:
		return {"event": "idle"}

	if not _connected and _retry_wait > 0.0:
		_total_elapsed += delta
		_retry_wait -= delta
		if _retry_wait <= 0.0:
			if _total_elapsed >= REMOTE_WAKE_WINDOW_SEC:
				close()
				return {"event": "unreachable", "message": "Relay server not available. Can only play Solo mode."}
			var next_sock: Variant = _create_socket()
			var r_err: Error = next_sock.connect_to_url(_url) if next_sock != null else ERR_CANT_CREATE
			if r_err != OK:
				_ws = null
				_retry_wait = REMOTE_RETRY_INTERVAL_SEC
			else:
				_ws = next_sock
				_connect_elapsed = 0.0
		return {"event": "connecting"}

	if _ws == null:
		return {"event": "idle"}

	_ws.poll()
	if _ws == null:
		return {"event": "idle"}

	var state: int = _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_connect_elapsed = 0.0
		_retry_wait = 0.0
		var just_opened := not _connected
		_connected = true
		var packets: Array[String] = []
		while _active and _ws != null and _ws.get_available_packet_count() > 0:
			packets.append(_ws.get_packet().get_string_from_utf8())
		return {"event": "open", "just_opened": just_opened, "packets": packets}

	if state == WebSocketPeer.STATE_CLOSED:
		var was_connected := _connected
		var close_code: int = _ws.get_close_code()
		var close_reason: String = str(_ws.get_close_reason())
		if was_connected:
			return {"event": "closed", "was_connected": true, "close_code": close_code, "close_reason": close_reason}
		if allow_wake_retry and _is_remote and _total_elapsed < REMOTE_WAKE_WINDOW_SEC - 1.0:
			return _schedule_wake_retry()
		close()
		return {"event": "unreachable", "message": "Relay server not available. Can only play Solo mode."}

	if not _connected:
		_connect_elapsed += delta
		_total_elapsed += delta
		var try_limit := REMOTE_INITIAL_TRY_SEC if (_is_remote and allow_wake_retry) else CONNECT_TIMEOUT_SEC
		if _connect_elapsed >= try_limit:
			if allow_wake_retry and _is_remote and _total_elapsed < REMOTE_WAKE_WINDOW_SEC - 1.0:
				return _schedule_wake_retry()
			if not allow_wake_retry:
				return {"event": "connect_timeout"}
			close()
			return {"event": "unreachable", "message": "Relay server not available. Can only play Solo mode."}

	return {"event": "connecting"}


func send_json(data: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(data))


func close() -> void:
	cancel()
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.poll()
		_ws.close()
	_ws = null
	_active = false
	_connected = false
	_url = ""
	_is_remote = false
	_connect_elapsed = 0.0
	_total_elapsed = 0.0
	_retry_wait = 0.0
	_wake_sent = false


var _host_node: Node = null


func _schedule_wake_retry() -> Dictionary:
	if _ws != null and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
	_ws = null
	_connect_elapsed = 0.0
	_retry_wait = REMOTE_RETRY_INTERVAL_SEC
	if not _wake_sent:
		_wake_sent = true
		trigger_wakeup(_host_node, _url, func() -> void:
			if _active and not _connected and _retry_wait > 0.0:
				_retry_wait = 0.01
		)
	var secs_left := maxi(1, ceili(REMOTE_WAKE_WINDOW_SEC - _total_elapsed))
	return {"event": "waking", "message": "%s is waking up — please wait up to 30s... (%ds)" % [_waking_prefix, secs_left]}


func trigger_wakeup(parent: Node, ws_url: String, on_awake: Callable) -> void:
	var http_url := to_http_health_url(ws_url)
	if http_url.is_empty() or _wake_in_flight or parent == null:
		return
	_on_awake = on_awake
	if _wake_http == null or not is_instance_valid(_wake_http):
		_wake_http = HTTPRequest.new()
		_wake_http.name = "RelayWakeHttp"
		_wake_http.timeout = 30.0
		parent.add_child(_wake_http)
		_wake_http.request_completed.connect(_on_wake_http_completed)
	_wake_in_flight = true
	if _wake_http.request(http_url) != OK:
		_wake_in_flight = false


func cancel() -> void:
	if _wake_http != null and is_instance_valid(_wake_http):
		_wake_http.cancel_request()
	_wake_in_flight = false
	_on_awake = Callable()


func _on_wake_http_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_wake_in_flight = false
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 400:
		if _on_awake.is_valid():
			_on_awake.call()
