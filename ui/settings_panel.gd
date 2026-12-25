extends Control
## Modal Settings screen for Music/SFX/Voice volume sliders and accessibility toggles.

signal closed

@onready var music_slider: HSlider = %MusicSlider
@onready var sfx_slider: HSlider = %SfxSlider
@onready var voice_slider: HSlider = %VoiceSlider
@onready var music_val_label: Label = %MusicValLabel
@onready var sfx_val_label: Label = %SfxValLabel
@onready var voice_val_label: Label = %VoiceValLabel
@onready var body_grid: GridContainer = %BodyGrid
@onready var title_label: Label = %Title
@onready var reduce_motion_check: CheckButton = %ReduceMotionCheck
@onready var large_text_check: CheckButton = %LargeTextCheck
@onready var pgs_section: VBoxContainer = %PgsSection
@onready var pgs_status_label: Label = %PgsStatusLabel
@onready var pgs_sign_in_btn: Button = %PgsSignInBtn
@onready var pgs_achievements_btn: Button = %PgsAchievementsBtn
@onready var pgs_leaderboards_btn: Button = %PgsLeaderboardsBtn
@onready var version_label: Label = %VersionLabel
@onready var close_btn: Button = %SettingsCloseBtn

var _syncing := false


func _ready() -> void:
	music_slider.value_changed.connect(_on_changed)
	sfx_slider.value_changed.connect(_on_changed)
	voice_slider.value_changed.connect(_on_changed)
	reduce_motion_check.toggled.connect(_on_changed)
	large_text_check.toggled.connect(_on_changed)
	pgs_sign_in_btn.pressed.connect(func() -> void: Platform.gpgs.sign_in())
	pgs_achievements_btn.pressed.connect(func() -> void: Platform.gpgs.show_achievements())
	pgs_leaderboards_btn.pressed.connect(func() -> void: Platform.gpgs.show_leaderboards())
	Platform.gpgs.sign_in_changed.connect(_on_gpgs_state_changed)
	Platform.gpgs.status_updated.connect(_on_gpgs_signal_refresh)
	Platform.gpgs.availability_changed.connect(_on_gpgs_signal_refresh)
	close_btn.pressed.connect(_on_close_pressed)
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_responsive_columns):
		vp.size_changed.connect(_update_responsive_columns)
	_refresh_pgs_ui()
	_refresh_version_label()
	_update_responsive_columns()


func _exit_tree() -> void:
	if Platform.gpgs != null:
		if Platform.gpgs.sign_in_changed.is_connected(_on_gpgs_state_changed):
			Platform.gpgs.sign_in_changed.disconnect(_on_gpgs_state_changed)
		if Platform.gpgs.status_updated.is_connected(_on_gpgs_signal_refresh):
			Platform.gpgs.status_updated.disconnect(_on_gpgs_signal_refresh)
		if Platform.gpgs.availability_changed.is_connected(_on_gpgs_signal_refresh):
			Platform.gpgs.availability_changed.disconnect(_on_gpgs_signal_refresh)


func open_with_settings(s: Dictionary) -> void:
	_syncing = true
	music_slider.value = float(s.get("music_vol", 0.75))
	sfx_slider.value = float(s.get("sfx_vol", 0.90))
	voice_slider.value = float(s.get("voice_vol", 1.0))
	reduce_motion_check.button_pressed = bool(s.get("reduce_motion", false))
	large_text_check.button_pressed = bool(s.get("large_text", false))
	_refresh_value_labels()
	_refresh_pgs_ui()
	_refresh_version_label()
	_syncing = false
	show()
	close_btn.grab_focus()


func _on_gpgs_state_changed(_is_signed_in: bool, _player_name: String) -> void:
	_refresh_pgs_ui()


func _on_gpgs_signal_refresh(_arg: Variant = null) -> void:
	_refresh_pgs_ui()


func _refresh_pgs_ui() -> void:
	if not is_instance_valid(pgs_section):
		return
	var avail: bool = Platform.gpgs.is_available()
	pgs_section.visible = avail
	_update_responsive_columns()
	if not avail:
		return
	var signed_in: bool = Platform.gpgs.is_signed_in()
	var signing_in: bool = Platform.gpgs.is_signing_in()
	pgs_status_label.text = Platform.gpgs.get_status_text()
	pgs_sign_in_btn.disabled = signed_in or signing_in
	pgs_sign_in_btn.text = "✅ Signed In" if signed_in else ("⏳ Signing in..." if signing_in else "🎮 Sign In")


func _update_responsive_columns() -> void:
	if not is_instance_valid(body_grid):
		return
	var vp := get_viewport()
	var w := vp.get_visible_rect().size.x if vp != null else 1280.0
	var show_two := is_instance_valid(pgs_section) and pgs_section.visible and w >= 640.0
	body_grid.columns = 2 if show_two else 1


func _on_changed(_val: Variant) -> void:
	if _syncing:
		return
	_refresh_value_labels()
	Platform.profile.update_settings({
		"music_vol": music_slider.value,
		"sfx_vol": sfx_slider.value,
		"voice_vol": voice_slider.value,
		"reduce_motion": reduce_motion_check.button_pressed,
		"large_text": large_text_check.button_pressed,
	})


func _refresh_version_label() -> void:
	if not is_instance_valid(version_label):
		return
	var ver_name := str(ProjectSettings.get_setting("application/config/version", "1.0.0")).strip_edges()
	if ver_name.is_empty():
		ver_name = "1.0.0"
	var build_num := int(ProjectSettings.get_setting("application/config/build_number", 1))
	version_label.text = "Version: v%s (Build %d)" % [ver_name, build_num]


func _refresh_value_labels() -> void:
	music_val_label.text = "%d%%" % roundi(music_slider.value * 100.0)
	sfx_val_label.text = "%d%%" % roundi(sfx_slider.value * 100.0)
	voice_val_label.text = "%d%%" % roundi(voice_slider.value * 100.0)


func _on_close_pressed() -> void:
	hide()
	closed.emit()
