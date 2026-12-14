class_name PlatformAdapter
extends RefCounted
## Base interface isolating OS/store/device differences from gameplay and UI.


func get_safe_area_insets(_viewport_size: Vector2) -> Dictionary:
	return {"left": 0, "top": 0, "right": 0, "bottom": 0}


func is_touch_primary() -> bool:
	return false


func trigger_haptic(_kind: StringName) -> void:
	pass


func play_pronunciation(word_text: String, _ipa: String) -> String:
	if DisplayServer.get_name() == "headless":
		return "headless"
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if not voices.is_empty():
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(word_text, voices[0], 80, 1.0, 0.95)
		return "tts"
	return "cue"


func request_purchase(_product_id: String) -> void:
	# Hook for Google Play Billing (Android) / StoreKit 2 (iOS).
	pass
