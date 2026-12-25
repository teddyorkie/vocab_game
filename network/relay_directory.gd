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


static func extract_deep_link_code(raw: String) -> String:
	var s := raw.strip_edges()
	var idx := s.find("code=")
	if idx == -1:
		return ""
	var tail := s.substr(idx + 5)
	var amp := tail.find("&")
	if amp != -1:
		tail = tail.substr(0, amp)
	return tail.uri_decode().strip_edges().to_upper()


static func parse_join_target(raw_text: String) -> Dictionary:
	var cleaned := raw_text.strip_edges()
	var was_deep_link := false
	if cleaned.to_lower().begins_with("vocabgame://"):
		var extracted := extract_deep_link_code(cleaned)
		if not extracted.is_empty():
			cleaned = extracted
			was_deep_link = true
	var upper := cleaned.to_upper()
	var is_relay_code := (upper.length() == 6 and not upper.contains(".") and not upper.contains(":"))
	var lan_endpoint := ENetMatchTransport.decode_room_code(upper) if not upper.is_empty() else {}
	return {
		"target": upper if is_relay_code else cleaned,
		"code": upper,
		"was_deep_link": was_deep_link,
		"is_relay_code": is_relay_code,
		"is_lan_target": not lan_endpoint.is_empty(),
		"lan_endpoint": lan_endpoint,
	}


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
