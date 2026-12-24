class_name RelayDirectory
extends Node
## Pre-lobby directory client for checking WebSocket relay availability and room metadata.

signal room_info_received(info: Dictionary)
signal relay_availability_checked(available: bool, message: String)
signal probe_status_changed(message: String)

var _probe_ws: WebSocketPeer
var _probe_active := false
var _probe_sent := false
var _probe_mode := "room_info"  # "room_info" | "availability"
var _probe_code := ""
var _probe_url := ""
var _probe_is_remote := false
var _probe_elapsed := 0.0
var _probe_total_elapsed := 0.0
var _probe_retry_wait := 0.0
var _probe_wake_sent := false
var _wake_helper := RelayWakeHelper.new()


func _process(delta: float) -> void:
	if not _probe_active:
		return
	if _probe_retry_wait > 0.0:
		_probe_total_elapsed += delta
		_probe_retry_wait -= delta
		if _probe_retry_wait <= 0.0:
			if _probe_total_elapsed >= RelayWakeHelper.REMOTE_WAKE_WINDOW_SEC:
				_finish_probe_unreachable()
				return
			_probe_ws = WebSocketPeer.new()
			RelayWakeHelper.configure_ws_buffers(_probe_ws)
			var r_err := _probe_ws.connect_to_url(_probe_url)
			if r_err != OK:
				_probe_ws = null
				_probe_retry_wait = RelayWakeHelper.REMOTE_RETRY_INTERVAL_SEC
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
		if _probe_is_remote and _probe_total_elapsed < RelayWakeHelper.REMOTE_WAKE_WINDOW_SEC - 1.0:
			_schedule_probe_wake_retry()
		else:
			_finish_probe_unreachable()
	elif not _probe_sent:
		_probe_elapsed += delta
		_probe_total_elapsed += delta
		var try_limit := RelayWakeHelper.REMOTE_INITIAL_TRY_SEC if _probe_is_remote else RelayWakeHelper.CONNECT_TIMEOUT_SEC
		if _probe_elapsed >= try_limit:
			if _probe_is_remote and _probe_total_elapsed < RelayWakeHelper.REMOTE_WAKE_WINDOW_SEC - 1.0:
				_schedule_probe_wake_retry()
			else:
				_finish_probe_unreachable()


func probe_relay(relay_url: String) -> Error:
	return _start_probe(relay_url, "availability", "__PING__")


func query_room_info(relay_url: String, code: String) -> Error:
	var clean_code := code.strip_edges().to_upper()
	if clean_code.length() < 4:
		return ERR_INVALID_PARAMETER
	return _start_probe(relay_url, "room_info", clean_code)


func close_probe() -> void:
	_wake_helper.cancel()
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


func _start_probe(relay_url: String, mode: String, code: String) -> Error:
	close_probe()
	var clean_url := RelayWakeHelper.normalize_relay_url(relay_url)
	_probe_ws = WebSocketPeer.new()
	RelayWakeHelper.configure_ws_buffers(_probe_ws)
	var err := _probe_ws.connect_to_url(clean_url)
	if err != OK:
		_probe_ws = null
		return err
	_probe_active = true
	_probe_sent = false
	_probe_mode = mode
	_probe_code = code
	_probe_url = clean_url
	_probe_is_remote = not RelayWakeHelper.is_local_url(clean_url)
	_probe_elapsed = 0.0
	_probe_total_elapsed = 0.0
	_probe_retry_wait = 0.0
	_probe_wake_sent = false
	return OK


func _schedule_probe_wake_retry() -> void:
	if _probe_ws != null and _probe_ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_probe_ws.close()
	_probe_ws = null
	_probe_elapsed = 0.0
	_probe_sent = false
	_probe_retry_wait = RelayWakeHelper.REMOTE_RETRY_INTERVAL_SEC
	if not _probe_wake_sent:
		_probe_wake_sent = true
		_wake_helper.trigger_wakeup(self, _probe_url, func() -> void:
			if _probe_active and _probe_retry_wait > 0.0:
				_probe_retry_wait = 0.01
		)
	var secs_left := maxi(1, ceili(RelayWakeHelper.REMOTE_WAKE_WINDOW_SEC - _probe_total_elapsed))
	probe_status_changed.emit("Cloud server is waking up — please wait up to 30s... (%ds)" % secs_left)


func _finish_probe_unreachable() -> void:
	var q_code := _probe_code
	var p_mode := _probe_mode
	close_probe()
	if p_mode == "availability":
		relay_availability_checked.emit(false, "Relay server not available. Can only play Solo mode.")
	else:
		room_info_received.emit({"found": false, "code": q_code, "unreachable": true, "message": "Relay server not available. Can only play Solo mode."})
