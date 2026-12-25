class_name LoopbackMatchTransport
extends MatchTransport
## In-memory MatchTransport adapter for deterministic headless tests and multi-peer simulation.

var outbound_to_host: Array[Dictionary] = []
var outbound_to_peers: Array[Dictionary] = []
var outbound_broadcasts: Array[Dictionary] = []
var latest_metadata: Dictionary = {}
var round_monitor_active := false

var _is_host := false
var _local_peer_id := 0
var _room_code := ""


func host_room(player_name: String, settings: Dictionary, config: Dictionary = {}) -> Error:
	outbound_to_host.clear()
	outbound_to_peers.clear()
	outbound_broadcasts.clear()
	round_monitor_active = false
	_is_host = true
	_local_peer_id = 1
	_room_code = str(config.get("room_code", "LOOP01"))
	latest_metadata = settings.duplicate(true)
	room_hosted.emit(_room_code, "Hosting Test Room %s (%s)" % [_room_code, player_name])
	return OK


func join_room(_player_name: String, code_or_address: String, config: Dictionary = {}) -> Error:
	outbound_to_host.clear()
	outbound_to_peers.clear()
	outbound_broadcasts.clear()
	round_monitor_active = false
	_is_host = false
	_local_peer_id = int(config.get("peer_id", 2))
	_room_code = code_or_address.strip_edges().to_upper()
	joined_room.emit(_room_code, _local_peer_id, "Connected to Test Room %s!" % _room_code)
	return OK


func leave_gracefully() -> void:
	_is_host = false
	_local_peer_id = 0
	_room_code = ""
	round_monitor_active = false


func is_host() -> bool:
	return _is_host


func get_local_peer_id() -> int:
	return _local_peer_id


func get_room_code() -> String:
	return _room_code


func send_to_host(payload: Dictionary) -> void:
	var copy := payload.duplicate(true)
	outbound_to_host.append(copy)
	if _is_host:
		packet_received.emit(1, copy)


func send_to_peer(target_id: int, payload: Dictionary) -> void:
	var copy := payload.duplicate(true)
	outbound_to_peers.append({"target": target_id, "payload": copy})
	if target_id == _local_peer_id:
		packet_received.emit(1, copy)


func broadcast_from_host(payload: Dictionary, include_local: bool = true) -> void:
	var copy := payload.duplicate(true)
	outbound_broadcasts.append({"include_local": include_local, "payload": copy})
	if include_local:
		packet_received.emit(1, copy)


func update_room_metadata(metadata: Dictionary) -> void:
	latest_metadata = metadata.duplicate(true)


func set_round_monitor_active(active: bool) -> void:
	round_monitor_active = active


func simulate_peer_joined(peer_id: int, peer_name: String) -> void:
	peer_joined.emit(peer_id, peer_name)


func simulate_peer_left(peer_id: int) -> void:
	peer_left.emit(peer_id)


func simulate_peer_reconnecting(peer_id: int, peer_name: String) -> void:
	peer_reconnecting.emit(peer_id, peer_name)


func simulate_peer_rejoined(peer_id: int, peer_name: String) -> void:
	peer_rejoined.emit(peer_id, peer_name)


func inject_from_peer(peer_id: int, payload: Dictionary) -> void:
	packet_received.emit(peer_id, payload.duplicate(true))


func simulate_disconnect(reason: String) -> void:
	disconnected.emit(reason)
