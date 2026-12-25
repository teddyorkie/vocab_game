class_name MatchTransport
extends Node
## Port defining the multiplayer transport seam between MatchSession and concrete network adapters.

@warning_ignore("unused_signal")
signal room_hosted(room_code: String, status_text: String)
@warning_ignore("unused_signal")
signal joined_room(room_code: String, peer_id: int, status_text: String)
@warning_ignore("unused_signal")
signal peer_joined(peer_id: int, peer_name: String)
@warning_ignore("unused_signal")
signal peer_left(peer_id: int)
@warning_ignore("unused_signal")
signal peer_reconnecting(peer_id: int, peer_name: String)
@warning_ignore("unused_signal")
signal peer_rejoined(peer_id: int, peer_name: String)
@warning_ignore("unused_signal")
signal weak_connection_changed(is_weak: bool, message: String)
@warning_ignore("unused_signal")
signal reconnecting_changed(active: bool, message: String)
@warning_ignore("unused_signal")
signal connection_status_changed(status_text: String, is_connected: bool)
@warning_ignore("unused_signal")
signal packet_received(sender_id: int, payload: Dictionary)
@warning_ignore("unused_signal")
signal transport_error(message: String)
@warning_ignore("unused_signal")
signal disconnected(reason: String)


func host_room(_player_name: String, _settings: Dictionary, _config: Dictionary = {}) -> Error:
	return ERR_UNAVAILABLE


func join_room(_player_name: String, _code_or_address: String, _config: Dictionary = {}) -> Error:
	return ERR_UNAVAILABLE


func leave_gracefully() -> void:
	pass


func is_host() -> bool:
	return false


func get_local_peer_id() -> int:
	return 0


func get_room_code() -> String:
	return ""


func send_to_host(_payload: Dictionary) -> void:
	pass


func send_to_peer(_target_id: int, _payload: Dictionary) -> void:
	pass


func broadcast_from_host(_payload: Dictionary, _include_local: bool = true) -> void:
	pass


func update_room_metadata(_metadata: Dictionary) -> void:
	pass


func set_round_monitor_active(_active: bool) -> void:
	pass
