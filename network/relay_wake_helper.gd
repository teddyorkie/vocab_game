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


static func configure_ws_buffers(ws: WebSocketPeer) -> void:
	if ws != null:
		ws.inbound_buffer_size = WS_BUFFER_BYTES
		ws.outbound_buffer_size = WS_BUFFER_BYTES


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
