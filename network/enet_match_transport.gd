class_name ENetMatchTransport
extends MatchTransport
## ENetMultiplayerPeer adapter satisfying MatchTransport via carrier RPCs.

const DEFAULT_PORT := 7000
const MAX_PLAYERS := 4

var _active := false
var _room_code := ""


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host_room(_player_name: String, _settings: Dictionary, config: Dictionary = {}) -> Error:
	leave_gracefully()
	var port := int(config.get("port", DEFAULT_PORT))
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		transport_error.emit("Cannot host on port %d: %s" % [port, error_string(err)])
		return err

	multiplayer.multiplayer_peer = peer
	_active = true
	var host_ip := detect_local_ip()
	_room_code = encode_room_code(host_ip, port)
	print("MP host_room started code=%s ip=%s port=%d" % [_room_code, host_ip, port])
	room_hosted.emit(_room_code, "Hosting Room %s (Local: %s:%d)" % [_room_code, host_ip, port])
	return OK


func join_room(_player_name: String, code_or_address: String, _config: Dictionary = {}) -> Error:
	leave_gracefully()
	var endpoint := decode_room_code(code_or_address)
	if endpoint.is_empty():
		transport_error.emit("Invalid room code or IP address.")
		return ERR_INVALID_PARAMETER

	var address := str(endpoint["ip"])
	var port := int(endpoint["port"])
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		transport_error.emit("Cannot join %s:%d: %s" % [address, port, error_string(err)])
		return err

	multiplayer.multiplayer_peer = peer
	_active = true
	_room_code = code_or_address.strip_edges().to_upper()
	print("MP join_room connecting to %s:%d" % [address, port])
	connection_status_changed.emit("Connecting to %s:%d..." % [address, port], false)
	return OK


func leave_gracefully() -> void:
	_active = false
	_room_code = ""
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func is_host() -> bool:
	return _active and multiplayer.is_server()


func get_local_peer_id() -> int:
	if not _active:
		return 0
	return multiplayer.get_unique_id()


func get_room_code() -> String:
	return _room_code


func send_to_host(payload: Dictionary) -> void:
	if not _active:
		return
	_rpc_to_server.rpc_id(1, payload)


func send_to_peer(target_id: int, payload: Dictionary) -> void:
	if not _active:
		return
	_rpc_to_client.rpc_id(target_id, payload)


func broadcast_from_host(payload: Dictionary, include_local: bool = true) -> void:
	if not _active:
		return
	var op := str(payload.get("op", ""))
	if not include_local:
		_rpc_to_remote_clients.rpc(payload)
	elif op == "sync_timer":
		_rpc_to_all_unreliable.rpc(payload)
	else:
		_rpc_to_all_reliable.rpc(payload)


func _on_peer_connected(id: int) -> void:
	if _active:
		print("MP peer_connected ", id)


func _on_peer_disconnected(id: int) -> void:
	if not _active:
		return
	print("MP peer_disconnected ", id)
	peer_left.emit(id)


func _on_connected_to_server() -> void:
	if not _active:
		return
	print("MP connected_to_server")
	joined_room.emit(_room_code, multiplayer.get_unique_id(), "Connected to room %s!" % _room_code)


func _on_connection_failed() -> void:
	if not _active:
		return
	print("MP connection_failed")
	leave_gracefully()
	transport_error.emit("Connection failed. Check room code / host IP.")


func _on_server_disconnected() -> void:
	if not _active:
		return
	print("MP server_disconnected")
	leave_gracefully()
	disconnected.emit("Host disconnected from the match.")


@rpc("any_peer", "call_local", "reliable")
func _rpc_to_server(payload: Dictionary) -> void:
	if not _active or not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		sender = 1
	packet_received.emit(sender, payload.duplicate(true))


@rpc("authority", "call_local", "reliable")
func _rpc_to_all_reliable(payload: Dictionary) -> void:
	if _active:
		packet_received.emit(1, payload.duplicate(true))


@rpc("authority", "call_local", "unreliable_ordered")
func _rpc_to_all_unreliable(payload: Dictionary) -> void:
	if _active:
		packet_received.emit(1, payload.duplicate(true))


@rpc("authority", "call_remote", "reliable")
func _rpc_to_remote_clients(payload: Dictionary) -> void:
	if _active:
		packet_received.emit(1, payload.duplicate(true))


@rpc("authority", "call_local", "reliable")
func _rpc_to_client(payload: Dictionary) -> void:
	if _active:
		packet_received.emit(1, payload.duplicate(true))


static func encode_room_code(ip: String, port: int) -> String:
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


static func decode_room_code(raw: String) -> Dictionary:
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


static func detect_local_ip() -> String:
	for addr: String in IP.get_local_addresses():
		if addr.contains(".") and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			return addr
	return "127.0.0.1"
