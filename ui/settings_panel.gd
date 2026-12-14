extends Control
## Modal Settings screen for Music/SFX/Voice volume sliders and accessibility toggles.

signal closed

@onready var music_slider: HSlider = %MusicSlider
@onready var sfx_slider: HSlider = %SfxSlider
@onready var voice_slider: HSlider = %VoiceSlider
@onready var music_val_label: Label = %MusicValLabel
@onready var sfx_val_label: Label = %SfxValLabel
@onready var voice_val_label: Label = %VoiceValLabel
@onready var reduce_motion_check: CheckButton = %ReduceMotionCheck
@onready var large_text_check: CheckButton = %LargeTextCheck
@onready var close_btn: Button = %SettingsCloseBtn

var _syncing := false


func _ready() -> void:
	music_slider.value_changed.connect(_on_changed)
	sfx_slider.value_changed.connect(_on_changed)
	voice_slider.value_changed.connect(_on_changed)
	reduce_motion_check.toggled.connect(_on_changed)
	large_text_check.toggled.connect(_on_changed)
	close_btn.pressed.connect(_on_close_pressed)


func open_with_settings(s: Dictionary) -> void:
	_syncing = true
	music_slider.value = float(s.get("music_vol", 0.75))
	sfx_slider.value = float(s.get("sfx_vol", 0.90))
	voice_slider.value = float(s.get("voice_vol", 1.0))
	reduce_motion_check.button_pressed = bool(s.get("reduce_motion", false))
	large_text_check.button_pressed = bool(s.get("large_text", false))
	_refresh_value_labels()
	_syncing = false
	show()
	close_btn.grab_focus()


func _on_changed(_val: Variant) -> void:
	if _syncing:
		return
	_refresh_value_labels()
	Platform.update_settings({
		"music_vol": music_slider.value,
		"sfx_vol": sfx_slider.value,
		"voice_vol": voice_slider.value,
		"reduce_motion": reduce_motion_check.button_pressed,
		"large_text": large_text_check.button_pressed,
	})


func _refresh_value_labels() -> void:
	music_val_label.text = "%d%%" % roundi(music_slider.value * 100.0)
	sfx_val_label.text = "%d%%" % roundi(sfx_slider.value * 100.0)
	voice_val_label.text = "%d%%" % roundi(voice_slider.value * 100.0)


func _on_close_pressed() -> void:
	hide()
	closed.emit()
