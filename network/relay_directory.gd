class_name RelayDirectory
extends Node
## Pre-lobby directory client for checking WebSocket relay availability and room metadata.

signal room_info_received(info: Dictionary)
signal relay_availability_checked(available: bool, message: String)
signal probe_status_changed(message: String)

var _probe_active := false
var _probe_sent := false
var _probe_mode := "room_info"  # "room_info" | "availability"
var _probe_code := ""
var _connector := RelayWakeHelper.new()


func set_socket_factory(factory: Callable) -> void:
	_connector.set_socket_factory(factory)


func _process(delta: float) -> void:
	if not _probe_active:
		return
	var res: Dictionary = _connector.poll(delta, true)
	var evt := str(res.get("event", "idle"))
	match evt:
		"open":
			if bool(res.get("just_opened", false)) and not _probe_sent:
				_probe_sent = true
				_connector.send_json({"type": "room_info", "code": _probe_code})
			for raw_v: Variant in (res.get("packets", []) as Array):
				var parsed: Variant = JSON.parse_string(str(raw_v))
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
		"waking":
			probe_status_changed.emit(str(res.get("message", "")))
		"closed", "unreachable":
			_finish_probe_unreachable()


func probe_relay(relay_url: String) -> Error:
	return _start_probe(relay_url, "availability", "__PING__")


func query_room_info(relay_url: String, code: String) -> Error:
	var clean_code := code.strip_edges().to_upper()
	if clean_code.length() < 4:
		return ERR_INVALID_PARAMETER
	return _start_probe(relay_url, "room_info", clean_code)


func close_probe() -> void:
	_connector.close()
	_probe_active = false
	_probe_sent = false
	_probe_mode = "room_info"
	_probe_code = ""


func _start_probe(relay_url: String, mode: String, code: String) -> Error:
	close_probe()
	var err := _connector.begin_connect(self, relay_url, "Cloud server")
	if err != OK:
		return err
	_probe_active = true
	_probe_sent = false
	_probe_mode = mode
	_probe_code = code
	return OK


func _finish_probe_unreachable() -> void:
	var q_code := _probe_code
	var p_mode := _probe_mode
	close_probe()
	if p_mode == "availability":
		relay_availability_checked.emit(false, "Relay server not available. Can only play Solo mode.")
	else:
		room_info_received.emit({"found": false, "code": q_code, "unreachable": true, "message": "Relay server not available. Can only play Solo mode."})
