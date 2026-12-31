extends Control
## Main game controller for Solo & Multiplayer ESL Anagram & Trivia prototype.

const BASE_SAFE_MARGIN := 20
const LOCKOUT_SECONDS := 2.0
const SOLO_REMEDIATION_COOLDOWN_SEC := 3.0
const MP_POST_MATCH_REMEDIATION_COOLDOWN_SEC := 5.0
const ENDLESS_SESSION_LENGTH := 0
const ENDLESS_BATCH_SIZE := 15
const DEFAULT_FONT_SCALE := 1.18
const MOBILE_FONT_SCALE := 1.35
const DESKTOP_LARGE_FONT_SCALE := 1.42
const MOBILE_LARGE_FONT_SCALE := 1.55
const CEFR_ORDER: Array[String] = ["A1", "A2", "B1", "B2", "C1", "C2"]

enum PlayMode { SOLO, HOST_MP, JOIN_MP }

# Hub & Setup / Lobby nodes
@onready var safe_margin: MarginContainer = %SafeMargin
@onready var scroll_wrap: ScrollContainer = %ScrollWrap
@onready var hub_view: PanelContainer = %HubView
@onready var game_cards_grid: GridContainer = %GameCardsGrid
@onready var hub_join_btn: Button = %HubJoinBtn
@onready var back_to_hub_btn: Button = %BackToHubBtn
@onready var setup_help_btn: Button = %SetupHelpBtn
@onready var game_help_btn: Button = %GameHelpBtn
@onready var setup_view: PanelContainer = %SetupView
@onready var setup_title_label: Label = %TitleLabel
@onready var filters_grid: GridContainer = %FiltersGrid
@onready var cefr_cell: Control = %CefrCell
@onready var topic_cell: Control = %TopicCell
@onready var length_cell: Control = %LengthCell
@onready var timer_duration_cell: Control = %TimerDurationCell
@onready var auto_assist_cell: Control = %AutoAssistCell
@onready var difficulty_cell: Control = %DifficultyCell
@onready var difficulty_option: OptionButton = %DifficultyOption
@onready var best_stats_label: Label = %BestStatsLabel
@onready var sound_toggle_btn: Button = %SoundToggleBtn
@onready var word_book_btn: Button = %WordBookBtn
@onready var achievements_btn: Button = %AchievementsBtn
@onready var leaderboards_btn: Button = %LeaderboardsBtn
@onready var settings_btn: Button = %SettingsBtn
@onready var solo_mode_btn: Button = %SoloModeBtn
@onready var host_mode_btn: Button = %HostModeBtn
@onready var join_mode_btn: Button = %JoinModeBtn
@onready var cefr_option: MenuButton = %CefrOption
@onready var topic_option: MenuButton = %TopicOption
@onready var length_option: OptionButton = %LengthOption
@onready var timer_duration_option: OptionButton = %TimerDurationOption
@onready var auto_assist_option: OptionButton = %AutoAssistOption
@onready var mp_lobby_panel: PanelContainer = %MpLobbyPanel
@onready var player_name_edit: LineEdit = %PlayerNameEdit
@onready var server_summary_label: Label = %ServerSummaryLabel
@onready var advanced_server_btn: Button = %AdvancedServerBtn
@onready var advanced_server_box: VBoxContainer = %AdvancedServerBox
@onready var transport_option: OptionButton = %TransportOption
@onready var relay_url_edit: LineEdit = %RelayUrlEdit
@onready var reset_relay_url_btn: Button = %ResetRelayUrlBtn
@onready var host_controls_vbox: VBoxContainer = %HostControlsVBox
@onready var create_room_btn: Button = %CreateRoomBtn
@onready var room_code_label: Label = %RoomCodeLabel
@onready var copy_code_btn: Button = %CopyCodeBtn
@onready var join_controls_hbox: HBoxContainer = %JoinControlsHBox
@onready var join_code_edit: LineEdit = %JoinCodeEdit
@onready var check_room_btn: Button = %CheckRoomBtn
@onready var join_room_btn: Button = %JoinRoomBtn
@onready var room_preview_label: Label = %RoomPreviewLabel
@onready var lobby_status_label: Label = %LobbyStatusLabel
@onready var lobby_players_label: Label = %LobbyPlayersLabel
@onready var start_button: Button = %StartButton

# Game nodes
@onready var game_view: VBoxContainer = %GameView
@onready var progress_label: Label = %ProgressLabel
@onready var streak_label: Label = %StreakLabel
@onready var score_label: Label = %ScoreLabel
@onready var quit_match_button: Button = %QuitMatchButton
@onready var mp_score_strip: Label = %MpScoreStrip
@onready var timer_hbox: HBoxContainer = %TimerHBox
@onready var timer_bar: ProgressBar = %TimerBar
@onready var timer_label: Label = %TimerLabel
@onready var boss_badge: Label = %BossBadge
@onready var clue_panel: PanelContainer = %CluePanel
@onready var clue_split: GridContainer = %ClueSplit
@onready var clue_vbox: VBoxContainer = %ClueVBox
@onready var meta_label: Label = %MetaLabel
@onready var definition_label: Label = %DefinitionLabel
@onready var sentence_clue_rich: RichTextLabel = %SentenceClueRich
@onready var secondary_clue_label: Label = %SecondaryClueLabel
@onready var clear_button: Button = %ClearButton
@onready var mini_game_mount: VBoxContainer = %MiniGameMount
@onready var status_banner_slot: MarginContainer = %StatusBannerSlot
@onready var status_banner_label: Label = %StatusBannerLabel
@onready var action_hbox: HFlowContainer = %ActionHBox
@onready var hint_button: Button = %HintButton
@onready var skip_button: Button = %SkipButton
@onready var check_button: Button = %CheckButton
@onready var feedback_side: VBoxContainer = %FeedbackSide
@onready var result_title_label: Label = %ResultTitleLabel
@onready var word_info_label: Label = %WordInfoLabel
@onready var example_rich_label: RichTextLabel = %ExampleRichLabel
@onready var feedback_audio_button: Button = %FeedbackAudioButton
@onready var next_word_button: Button = %NextWordButton

# Summary nodes
@onready var summary_view: PanelContainer = %SummaryView
@onready var summary_title_label: Label = %SummaryTitleLabel
@onready var final_score_label: Label = %FinalScoreLabel
@onready var best_streak_label: Label = %BestStreakLabel
@onready var accuracy_label: Label = %AccuracyLabel
@onready var rewards_label: Label = %RewardsLabel
@onready var mp_standings_label: Label = %MpStandingsLabel
@onready var summary_words_title: Label = %SummaryWordsTitle
@onready var summary_words_vbox: VBoxContainer = %SummaryWordsVBox
@onready var play_again_button: Button = %PlayAgainButton
@onready var change_filters_button: Button = %ChangeFiltersButton
@onready var quit_confirm_overlay: Control = %QuitConfirmOverlay
@onready var confirm_title_label: Label = %ConfirmTitle
@onready var confirm_body_label: Label = %ConfirmBody
@onready var cancel_quit_btn: Button = %CancelQuitBtn
@onready var confirm_quit_btn: Button = %ConfirmQuitBtn
@onready var rematch_confirm_overlay: Control = %RematchConfirmOverlay
@onready var rematch_invite_body: Label = %RematchInviteBody
@onready var accept_rematch_btn: Button = %AcceptRematchBtn
@onready var decline_rematch_btn: Button = %DeclineRematchBtn
@onready var rematch_notice_overlay: Control = %RematchNoticeOverlay
@onready var rematch_notice_title: Label = %RematchNoticeTitle
@onready var rematch_notice_body: Label = %RematchNoticeBody
@onready var rematch_notice_ok_btn: Button = %RematchNoticeOkBtn
@onready var fireworks_layer: Control = %FireworksLayer
@onready var word_book_panel: Control = %WordBookPanel
@onready var settings_panel: Control = %SettingsPanel
@onready var how_to_play_panel: Control = %HowToPlayPanel
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer
@onready var voice_player: AudioStreamPlayer = %VoicePlayer
@onready var music_player: AudioStreamPlayer = %MusicPlayer

var _word_bank := WordBank.new()
var _modal_focus: ModalFocus
var _play_mode: PlayMode = PlayMode.SOLO
var _game_id := "anagram"
var _stats: Dictionary = {}
var _sfx_streams: Dictionary = {}

# Active session UI state (driven via MatchSession signals for both Solo & MP)
var _active_settings: Dictionary = {}
var _is_endless_mode := false
var _reduce_motion := false
var _tile_min_size := Vector2(64, 64)
var _tile_font_size := 28
var _base_font_sizes: Dictionary = {}
var _last_font_scale := 0.0

# Active round UI state
var _round_active := false
var _current_entry: Dictionary = {}
var _time_left := 20.0
var _total_time := 20.0
var _lockout_left := 0.0
var _syncing_settings_ui := false
var _last_queried_code := ""
var _selected_cefrs: Array[String] = ["All"]
var _selected_topics: Array[String] = ["All"]
var _cefr_items: Array[String] = ["All", "A1", "A2", "B1", "B2", "C1", "C2"]
var _topic_items: Array[String] = []
var _safe_area_margins: Dictionary = {"left": 0, "top": 0, "right": 0, "bottom": 0}
var _virtual_keyboard_override_px := -1
var _last_kb_bottom_px := -1
var _relay_available := false
var _rematch_cancelled_exit := false
var _pending_decline_exit := false
var _last_rematch_notice := ""
var _pending_setup_pgs_feedback := false
var _hub_play_buttons: Dictionary = {}
var _active_board: ArcadeBoardBase = null
var _active_board_game_id := ""
var _firework_gen := 0
var _feedback_tween: Tween
var _kb_focus_timer: Timer
var _kb_focus_target_ref: WeakRef
var _decline_exit_timer: Timer
var _is_mp_reconnecting := false
var _showing_conn_banner := false
var _reserve_banner_slot := false
var _remediation_overlay: RemediationOverlay
var _round_had_miss := false
var _queued_rematch_invite: Dictionary = {}
var _last_room_info_code := ""
var _last_room_info_compat: Dictionary = {"ok": true}


func get_play_mode() -> PlayMode:
	return _play_mode


func get_active_game_id() -> String:
	return _game_id


func get_active_board() -> ArcadeBoardBase:
	return _active_board


func get_word_bank() -> WordBank:
	return _word_bank


func get_current_entry() -> Dictionary:
	return _current_entry.duplicate(true)


func get_cefr_items() -> Array[String]:
	return _cefr_items.duplicate()


func get_hub_play_button(game_id: String) -> Button:
	return _hub_play_buttons.get(game_id) as Button


func get_effective_font_scale_value() -> float:
	return _last_font_scale


func is_reduce_motion_enabled() -> bool:
	return _reduce_motion


func is_round_active() -> bool:
	return _round_active


func get_lockout_left() -> float:
	return _lockout_left


func get_remediation_overlay() -> RemediationOverlay:
	return _remediation_overlay


func is_modal_focus_locked() -> bool:
	return _modal_focus != null and _modal_focus.is_locked()


func set_virtual_keyboard_height_px(px: int) -> void:
	_virtual_keyboard_override_px = px
	_poll_virtual_keyboard()


func _ready() -> void:
	randomize()
	apply_accessibility_settings(Platform.profile.get_settings())
	_sfx_streams = SoundBank.build_all()
	if music_player != null and _sfx_streams.has(&"chill_bgm"):
		music_player.stream = _sfx_streams[&"chill_bgm"] as AudioStream
	start_button.add_theme_stylebox_override("normal", GameUITheme.make_primary_button_style())
	check_button.add_theme_stylebox_override("normal", GameUITheme.make_primary_button_style())
	hint_button.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
	skip_button.add_theme_stylebox_override("normal", GameUITheme.make_skip_button_style())
	play_again_button.add_theme_stylebox_override("normal", GameUITheme.make_primary_button_style())
	boss_badge.add_theme_stylebox_override("normal", GameUITheme.make_boss_badge_style())
	setup_help_btn.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
	game_help_btn.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
	hub_join_btn.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
	room_preview_label.add_theme_color_override("font_color", Color(0.99, 0.89, 0.44))

	_modal_focus = ModalFocus.new(safe_margin)
	_remediation_overlay = RemediationOverlay.new()
	add_child(_remediation_overlay)
	_remediation_overlay.remediation_dismissed.connect(_on_solo_remediation_dismissed)
	_remediation_overlay.queue_finished.connect(_on_mp_remediation_queue_finished)
	_word_bank.load_default_banks()
	_build_game_select_hub()
	_populate_setup_options()
	_connect_ui_signals()
	_connect_platform_and_network()
	status_banner_label.visibility_changed.connect(_sync_status_banner_slot)

	_stats = Platform.profile.load_stats()
	player_name_edit.text = Platform.profile.get_saved_player_name()
	relay_url_edit.text = Platform.profile.get_saved_relay_url()
	_refresh_best_stats_label()
	_apply_safe_area_margins(Platform.get_safe_area_margins())
	set_play_mode(PlayMode.SOLO)
	_show_screen(&"hub")
	_handle_cli_args()


func apply_accessibility_settings(s: Dictionary = {}) -> void:
	var cfg := Platform.profile.get_settings() if s.is_empty() else s
	_reduce_motion = bool(cfg.get("reduce_motion", false))
	var scale_val := _get_effective_font_scale(bool(cfg.get("large_text", false)))
	if theme == null or not is_equal_approx(_last_font_scale, scale_val):
		_last_font_scale = scale_val
		theme = GameUITheme.build_theme(scale_val)
	_apply_responsive_sizing(scale_val)
	_on_local_viewport_resized()
	if is_instance_valid(settings_panel) and settings_panel.has_method("_update_responsive_columns"):
		settings_panel.call("_update_responsive_columns")


static func get_font_scale_for(is_touch: bool, large_text: bool) -> float:
	if is_touch:
		return MOBILE_LARGE_FONT_SCALE if large_text else MOBILE_FONT_SCALE
	return DESKTOP_LARGE_FONT_SCALE if large_text else DEFAULT_FONT_SCALE


func _get_effective_font_scale(large_text: bool) -> float:
	return get_font_scale_for(Platform.is_touch_primary(), large_text)


func _apply_responsive_sizing(scale_val: float) -> void:
	var ratio := scale_val / DEFAULT_FONT_SCALE
	var font_targets: Array[Control] = [
		definition_label,
		progress_label,
		streak_label,
		score_label,
		result_title_label,
		summary_title_label,
		confirm_title_label,
		rematch_notice_title,
		get_node_or_null("%HubTitleLabel") as Control,
		get_node_or_null("%TitleLabel") as Control,
	]
	if is_instance_valid(settings_panel) and settings_panel.get("title_label") is Control:
		font_targets.append(settings_panel.get("title_label") as Control)
	for ctrl: Control in font_targets:
		if ctrl == null or not is_instance_valid(ctrl):
			continue
		var key := ctrl.get_instance_id()
		if not _base_font_sizes.has(key):
			var cur := ctrl.get_theme_font_size("font_size")
			_base_font_sizes[key] = cur if cur > 0 else 22
		ctrl.add_theme_font_size_override("font_size", roundi(float(_base_font_sizes[key]) * ratio))

	var btn_h := 56 if scale_val >= 1.50 else (52 if scale_val >= 1.32 else 46)
	var tall_h := 60 if scale_val >= 1.50 else (56 if scale_val >= 1.32 else 52)
	var std_btns: Array[Control] = [
		solo_mode_btn, host_mode_btn, join_mode_btn, cefr_option, topic_option,
		length_option, timer_duration_option, auto_assist_option, difficulty_option,
		sound_toggle_btn, word_book_btn, settings_btn,
	]
	for b: Control in std_btns:
		if b != null and is_instance_valid(b):
			b.custom_minimum_size.y = btn_h
	var action_btns: Array[Control] = [
		start_button, clear_button, hint_button, skip_button, check_button,
		next_word_button, play_again_button, change_filters_button,
		hub_join_btn, back_to_hub_btn,
	]
	for b: Control in action_btns:
		if b != null and is_instance_valid(b):
			b.custom_minimum_size.y = tall_h

	if scale_val >= 1.50:
		_tile_min_size = Vector2(76, 76)
		_tile_font_size = 34
	elif scale_val >= 1.32:
		_tile_min_size = Vector2(72, 72)
		_tile_font_size = 32
	else:
		_tile_min_size = Vector2(64, 64)
		_tile_font_size = 28

	if is_instance_valid(sentence_clue_rich):
		var clue_sz := roundi(22.0 * ratio)
		sentence_clue_rich.add_theme_font_size_override("normal_font_size", clue_sz)
		sentence_clue_rich.add_theme_font_size_override("bold_font_size", clue_sz)

	if is_instance_valid(_active_board):
		_active_board.apply_responsive_scale(scale_val, _tile_min_size, _tile_font_size)
	if _reserve_banner_slot:
		_configure_status_banner_slot(true)


func _process(delta: float) -> void:
	_poll_virtual_keyboard()
	if not _round_active:
		return
	var is_paused := MatchSession.is_solo_active() and (how_to_play_panel.visible or quit_confirm_overlay.visible or (_remediation_overlay != null and _remediation_overlay.visible))
	MatchSession.set_solo_paused(is_paused)
	if is_paused:
		return

	if _lockout_left > 0.0:
		_lockout_left = maxf(0.0, _lockout_left - delta)
		if _lockout_left <= 0.0:
			status_banner_label.hide()
			check_button.disabled = false
			if is_instance_valid(_active_board) and not _has_open_modal():
				_active_board.focus_typing_control()

	# In multiplayer, the server broadcasts authoritative time ticks; interpolate smoothly between sync packets.
	# In Solo, MatchSession._process drives _round_time_left and emits timer_synced directly.
	if MatchSession.is_mp_active:
		_time_left = maxf(0.0, _time_left - delta)
		_update_timer_ui()
		_update_quit_button_state()


func _unhandled_input(event: InputEvent) -> void:
	if not game_view.visible or not _round_active or _has_open_modal():
		return
	if not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	if is_instance_valid(_active_board) and _active_board.handle_key_input(key_ev):
		var board_vp := get_viewport()
		if board_vp != null:
			board_vp.set_input_as_handled()
		return
	if key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER:
		submit_answer()
		var enter_vp := get_viewport()
		if enter_vp != null:
			enter_vp.set_input_as_handled()


func _get_current_game_id(settings_override: Dictionary = {}, entry_override: Dictionary = {}) -> String:
	var src: Dictionary = settings_override if not settings_override.is_empty() else _active_settings
	var ent: Dictionary = entry_override if not entry_override.is_empty() else _current_entry
	if not src.is_empty():
		return GameRegistry.resolve_round_game_id(src, ent)
	return _game_id


func _get_current_module(settings_override: Dictionary = {}, entry_override: Dictionary = {}) -> GameModule:
	return GameRegistry.get_module(_get_current_game_id(settings_override, entry_override))


func _populate_setup_options() -> void:
	_syncing_settings_ui = true
	_cefr_items = GameRegistry.get_module("anagram").get_cefr_choices()
	_setup_multi_menu(cefr_option, _cefr_items, true)

	_topic_items = _word_bank.get_topics()
	_setup_multi_menu(topic_option, _topic_items, false)
	_refresh_multi_filter_ui()

	transport_option.clear()
	transport_option.add_item("Online (Relay)", MatchSession.TransportMode.ONLINE_RELAY)
	transport_option.add_item("LAN / Local (ENet)", MatchSession.TransportMode.LAN_ENET)
	transport_option.select(0)

	_refresh_length_options(true)
	length_option.select(0)

	auto_assist_option.clear()
	auto_assist_option.add_item("Off", 0)
	auto_assist_option.add_item("Random Reveal", 1)
	auto_assist_option.add_item("Semi-Order", 2)
	auto_assist_option.select(1)

	_set_game_type("anagram")
	_syncing_settings_ui = false


func _connect_ui_signals() -> void:
	hub_join_btn.pressed.connect(_open_join_from_hub)
	back_to_hub_btn.pressed.connect(_on_back_to_hub_pressed)
	solo_mode_btn.pressed.connect(set_play_mode.bind(PlayMode.SOLO))
	host_mode_btn.pressed.connect(set_play_mode.bind(PlayMode.HOST_MP))
	join_mode_btn.pressed.connect(set_play_mode.bind(PlayMode.JOIN_MP))
	sound_toggle_btn.toggled.connect(_on_sound_toggled)
	setup_help_btn.pressed.connect(_on_help_pressed.bind(setup_help_btn))
	game_help_btn.pressed.connect(_on_help_pressed.bind(game_help_btn))
	word_book_btn.pressed.connect(_on_word_book_pressed)
	achievements_btn.pressed.connect(_on_setup_achievements_pressed)
	leaderboards_btn.pressed.connect(_on_setup_leaderboards_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)
	how_to_play_panel.closed.connect(_on_help_closed)
	word_book_panel.closed.connect(_on_modal_closed.bind(&"word_book", word_book_btn))
	settings_panel.closed.connect(_on_modal_closed.bind(&"settings", settings_btn))
	advanced_server_btn.toggled.connect(_on_advanced_server_toggled)
	reset_relay_url_btn.pressed.connect(_on_reset_relay_url_pressed)
	transport_option.item_selected.connect(_on_transport_changed)

	length_option.item_selected.connect(_on_length_option_selected)
	timer_duration_option.item_selected.connect(_on_any_setting_changed)
	auto_assist_option.item_selected.connect(_on_any_setting_changed)
	difficulty_option.item_selected.connect(_on_any_setting_changed)

	create_room_btn.pressed.connect(_on_create_room_pressed)
	copy_code_btn.pressed.connect(_on_copy_code_pressed)
	player_name_edit.text_submitted.connect(_on_player_name_submitted)
	player_name_edit.focus_exited.connect(_on_player_name_focus_exited)
	relay_url_edit.text_submitted.connect(_on_relay_url_submitted)
	relay_url_edit.focus_exited.connect(_on_relay_url_focus_exited)
	join_code_edit.text_changed.connect(_on_join_code_changed)
	check_room_btn.pressed.connect(_on_check_room_pressed)
	join_room_btn.pressed.connect(_on_join_room_pressed)
	start_button.pressed.connect(start_session)

	quit_match_button.pressed.connect(_on_quit_match_pressed)
	cancel_quit_btn.pressed.connect(_on_cancel_quit_pressed)
	confirm_quit_btn.pressed.connect(_on_confirm_quit_pressed)
	accept_rematch_btn.pressed.connect(_on_accept_rematch_pressed)
	decline_rematch_btn.pressed.connect(_on_decline_rematch_pressed)
	rematch_notice_ok_btn.pressed.connect(_on_rematch_notice_ok_pressed)
	feedback_audio_button.pressed.connect(_on_audio_pressed)
	clear_button.pressed.connect(_on_clear_pressed)
	hint_button.pressed.connect(trigger_hint)
	skip_button.pressed.connect(skip_round)
	check_button.pressed.connect(submit_answer)
	next_word_button.pressed.connect(_on_next_word_pressed)

	play_again_button.pressed.connect(_on_play_again_pressed)
	change_filters_button.pressed.connect(_on_change_filters_pressed)


func _connect_platform_and_network() -> void:
	Platform.safe_area_changed.connect(_apply_safe_area_margins)
	Platform.pronunciation_requested.connect(_on_pronunciation_requested)
	Platform.profile.settings_changed.connect(apply_accessibility_settings)
	Platform.gpgs.sign_in_changed.connect(_on_gpgs_sign_in_changed)
	Platform.gpgs.status_updated.connect(_on_gpgs_status_updated)
	Platform.gpgs.availability_changed.connect(_on_gpgs_availability_changed)
	_refresh_gpgs_buttons()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_local_viewport_resized)
		vp.gui_focus_changed.connect(_on_gui_focus_changed)

	MatchSession.connection_status_changed.connect(_on_mp_status_changed)
	MatchSession.relay_availability_checked.connect(_on_relay_availability_checked)
	MatchSession.lobby_updated.connect(_on_mp_lobby_updated)
	MatchSession.room_info_received.connect(_on_mp_room_info_received)
	MatchSession.round_started.connect(_on_session_round_started)
	MatchSession.timer_synced.connect(_on_session_timer_synced)
	MatchSession.auto_assist_received.connect(_on_session_auto_assist)
	MatchSession.manual_hint_revealed.connect(_on_session_manual_hint_revealed)
	MatchSession.round_finished.connect(_on_session_round_finished)
	MatchSession.player_penalized.connect(_on_session_player_penalized)
	MatchSession.game_event_received.connect(_on_session_game_event_received)
	MatchSession.match_ended.connect(_on_session_match_ended)
	MatchSession.rematch_requested.connect(_on_mp_rematch_requested)
	MatchSession.rematch_status_updated.connect(_on_mp_rematch_status_updated)
	MatchSession.rematch_declined_notice.connect(_on_mp_rematch_declined_notice)
	MatchSession.rematch_ready.connect(_on_mp_rematch_ready)
	MatchSession.rematch_cancelled.connect(_on_mp_rematch_cancelled)
	MatchSession.session_aborted.connect(_on_mp_session_aborted)
	MatchSession.connection_health_changed.connect(_on_mp_connection_health_changed)
	MatchSession.version_mismatch_detected.connect(_on_mp_version_mismatch_detected)


func _exit_tree() -> void:
	if _modal_focus != null:
		_modal_focus.clear_all()
		_modal_focus = null
	_hub_play_buttons.clear()
	_clear_fireworks()
	_clear_summary_cards()
	if _feedback_tween != null and is_instance_valid(_feedback_tween):
		_feedback_tween.kill()
		_feedback_tween = null
	if is_instance_valid(_kb_focus_timer):
		_kb_focus_timer.stop()
	if is_instance_valid(_decline_exit_timer):
		_decline_exit_timer.stop()
	_kb_focus_target_ref = null
	if is_instance_valid(_active_board):
		_active_board.queue_free()
		_active_board = null
	var vp := get_viewport()
	if vp != null:
		if vp.size_changed.is_connected(_on_local_viewport_resized):
			vp.size_changed.disconnect(_on_local_viewport_resized)
		if vp.gui_focus_changed.is_connected(_on_gui_focus_changed):
			vp.gui_focus_changed.disconnect(_on_gui_focus_changed)
	if Platform.safe_area_changed.is_connected(_apply_safe_area_margins):
		Platform.safe_area_changed.disconnect(_apply_safe_area_margins)
	if Platform.pronunciation_requested.is_connected(_on_pronunciation_requested):
		Platform.pronunciation_requested.disconnect(_on_pronunciation_requested)
	if Platform.profile != null and Platform.profile.settings_changed.is_connected(apply_accessibility_settings):
		Platform.profile.settings_changed.disconnect(apply_accessibility_settings)
	if Platform.gpgs != null:
		if Platform.gpgs.sign_in_changed.is_connected(_on_gpgs_sign_in_changed):
			Platform.gpgs.sign_in_changed.disconnect(_on_gpgs_sign_in_changed)
		if Platform.gpgs.status_updated.is_connected(_on_gpgs_status_updated):
			Platform.gpgs.status_updated.disconnect(_on_gpgs_status_updated)
		if Platform.gpgs.availability_changed.is_connected(_on_gpgs_availability_changed):
			Platform.gpgs.availability_changed.disconnect(_on_gpgs_availability_changed)
	var mp_pairs := [
		["connection_status_changed", Callable(self, "_on_mp_status_changed")],
		["relay_availability_checked", Callable(self, "_on_relay_availability_checked")],
		["lobby_updated", Callable(self, "_on_mp_lobby_updated")],
		["room_info_received", Callable(self, "_on_mp_room_info_received")],
		["round_started", Callable(self, "_on_session_round_started")],
		["timer_synced", Callable(self, "_on_session_timer_synced")],
		["auto_assist_received", Callable(self, "_on_session_auto_assist")],
		["manual_hint_revealed", Callable(self, "_on_session_manual_hint_revealed")],
		["round_finished", Callable(self, "_on_session_round_finished")],
		["player_penalized", Callable(self, "_on_session_player_penalized")],
		["game_event_received", Callable(self, "_on_session_game_event_received")],
		["match_ended", Callable(self, "_on_session_match_ended")],
		["rematch_requested", Callable(self, "_on_mp_rematch_requested")],
		["rematch_status_updated", Callable(self, "_on_mp_rematch_status_updated")],
		["rematch_declined_notice", Callable(self, "_on_mp_rematch_declined_notice")],
		["rematch_ready", Callable(self, "_on_mp_rematch_ready")],
		["rematch_cancelled", Callable(self, "_on_mp_rematch_cancelled")],
		["version_mismatch_detected", Callable(self, "_on_mp_version_mismatch_detected")],
		["session_aborted", Callable(self, "_on_mp_session_aborted")],
		["connection_health_changed", Callable(self, "_on_mp_connection_health_changed")],
	]
	for pair: Array in mp_pairs:
		var sig_name := StringName(str(pair[0]))
		var cb := pair[1] as Callable
		if MatchSession.is_connected(sig_name, cb):
			MatchSession.disconnect(sig_name, cb)


func _on_setup_achievements_pressed() -> void:
	_pending_setup_pgs_feedback = not Platform.gpgs.is_signed_in()
	Platform.gpgs.show_achievements()


func _on_setup_leaderboards_pressed() -> void:
	_pending_setup_pgs_feedback = not Platform.gpgs.is_signed_in()
	Platform.gpgs.show_leaderboards()


func _on_gpgs_sign_in_changed(is_signed_in: bool, _player_name: String) -> void:
	_refresh_gpgs_buttons()
	if is_signed_in:
		_pending_setup_pgs_feedback = false


func _on_gpgs_status_updated(status_text: String) -> void:
	if _pending_setup_pgs_feedback and not Platform.gpgs.is_signed_in() and not status_text.contains("Signing in"):
		_pending_setup_pgs_feedback = false
		if setup_view != null and setup_view.visible and settings_panel != null and not settings_panel.visible:
			_on_settings_pressed()


func _on_gpgs_availability_changed(_available: bool) -> void:
	_refresh_gpgs_buttons()


func _refresh_gpgs_buttons() -> void:
	var avail: bool = Platform.gpgs.is_available()
	if is_instance_valid(achievements_btn):
		achievements_btn.visible = avail
	if is_instance_valid(leaderboards_btn):
		leaderboards_btn.visible = avail


func _handle_cli_args() -> void:
	var args := OS.get_cmdline_user_args()
	if "--host" in args:
		_show_screen(&"setup")
		_select_option_by_id(transport_option, MatchSession.TransportMode.LAN_ENET)
		set_play_mode(PlayMode.HOST_MP)
		_on_create_room_pressed()
	elif "--join" in args:
		_show_screen(&"setup")
		var idx := args.find("--join")
		var addr := args[idx + 1] if idx + 1 < args.size() else "127.0.0.1"
		_select_option_by_id(transport_option, MatchSession.TransportMode.LAN_ENET)
		_on_transport_changed(transport_option.selected)
		set_play_mode(PlayMode.JOIN_MP)
		join_code_edit.text = addr
		_on_join_room_pressed()
	else:
		var deep_code: String = Platform.get_pending_deep_link_code()
		if not deep_code.is_empty():
			_show_screen(&"setup")
			_select_option_by_id(transport_option, MatchSession.TransportMode.ONLINE_RELAY)
			_on_transport_changed(transport_option.selected)
			set_play_mode(PlayMode.JOIN_MP)
			join_code_edit.text = deep_code
			_on_join_room_pressed()


func _apply_safe_area_margins(margins: Dictionary) -> void:
	_safe_area_margins = margins.duplicate(true)
	safe_margin.add_theme_constant_override("margin_left", BASE_SAFE_MARGIN + int(_safe_area_margins.get("left", 0)))
	safe_margin.add_theme_constant_override("margin_top", BASE_SAFE_MARGIN + int(_safe_area_margins.get("top", 0)))
	safe_margin.add_theme_constant_override("margin_right", 12 + int(_safe_area_margins.get("right", 0)))
	_refresh_bottom_safe_margin()
	_on_local_viewport_resized()


func _get_effective_keyboard_height_ui() -> int:
	var kb_px := _virtual_keyboard_override_px
	if kb_px < 0:
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
			kb_px = DisplayServer.virtual_keyboard_get_height()
		else:
			kb_px = 0
	if kb_px <= 0:
		return 0
	var vp := get_viewport()
	var scale_y := 1.0
	var win_h := DisplayServer.window_get_size().y
	if _virtual_keyboard_override_px < 0 and vp != null and win_h > 0:
		scale_y = vp.get_visible_rect().size.y / float(win_h)
	return maxi(0, roundi(float(kb_px) * scale_y))


func _refresh_bottom_safe_margin() -> void:
	var base_bottom := int(_safe_area_margins.get("bottom", 0))
	var kb_ui := _get_effective_keyboard_height_ui()
	safe_margin.add_theme_constant_override("margin_bottom", BASE_SAFE_MARGIN + maxi(base_bottom, kb_ui))


func _poll_virtual_keyboard() -> void:
	var kb_ui := _get_effective_keyboard_height_ui()
	if kb_ui != _last_kb_bottom_px:
		_last_kb_bottom_px = kb_ui
		_refresh_bottom_safe_margin()
		if kb_ui > 0:
			_ensure_focused_edit_visible.call_deferred()


func _on_gui_focus_changed(ctrl: Control) -> void:
	if ctrl is LineEdit:
		_on_setup_edit_focus_entered(ctrl)


func _on_setup_edit_focus_entered(ctrl: Control) -> void:
	_ensure_focused_edit_visible.call_deferred(ctrl)
	if not is_inside_tree():
		return
	_kb_focus_target_ref = weakref(ctrl)
	if _kb_focus_timer == null:
		_kb_focus_timer = Timer.new()
		_kb_focus_timer.one_shot = true
		_kb_focus_timer.wait_time = 0.18
		_kb_focus_timer.timeout.connect(_on_kb_focus_timer_timeout)
		add_child(_kb_focus_timer)
	_kb_focus_timer.start()


func _on_kb_focus_timer_timeout() -> void:
	if _kb_focus_target_ref == null:
		return
	var target: Variant = _kb_focus_target_ref.get_ref()
	if target is Control and is_instance_valid(target) and (target as Control).has_focus():
		_poll_virtual_keyboard()
		_ensure_focused_edit_visible(target as Control)


func _ensure_focused_edit_visible(target_ctrl: Control = null) -> void:
	if scroll_wrap == null or not is_inside_tree():
		return
	var ctrl := target_ctrl
	if ctrl == null:
		var vp := get_viewport()
		if vp != null:
			ctrl = vp.gui_get_focus_owner()
	if ctrl != null and is_instance_valid(ctrl) and ctrl.is_visible_in_tree():
		scroll_wrap.ensure_control_visible(ctrl)


func _on_local_viewport_resized() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	var w := vp_size.x
	var h := vp_size.y
	var grid_threshold := 600.0 if _last_font_scale >= 1.45 else 440.0
	if game_cards_grid != null:
		game_cards_grid.columns = 3
	if filters_grid != null:
		filters_grid.columns = 1 if w < grid_threshold else 2
	_update_hub_cards_layout(w, h)
	_update_clue_split_columns()


func _update_hub_cards_layout(vp_w: float, vp_h: float) -> void:
	if hub_view == null or game_cards_grid == null:
		return
	var compact_port := vp_w < 900.0
	var narrow_port := vp_w < 640.0
	var logo_px := 76 if narrow_port else (96 if compact_port else (108 if vp_h < 700.0 else 116))
	var title_px := 18 if narrow_port else (24 if compact_port else (34 if vp_w < 1400.0 else 40))
	var min_card_w := 120 if narrow_port else (175 if compact_port else 240)
	var min_card_h := (logo_px + 14) if narrow_port else ((logo_px + 32) if compact_port else (logo_px + 10))
	var help_h := 24 if narrow_port else (32 if compact_port else 44)
	var help_w := 36 if narrow_port else (44 if not compact_port else 34)
	game_cards_grid.add_theme_constant_override("v_separation", 6 if compact_port else 8)

	var prompt_lbl := hub_view.get_node_or_null("HubVBox/HubPromptLabel") as Label
	if prompt_lbl != null:
		prompt_lbl.visible = (vp_h >= 700.0 and not narrow_port)

	for child: Node in game_cards_grid.get_children():
		var card := child as PanelContainer
		if card == null:
			continue
		var box := card.get_node_or_null("CardBox") as BoxContainer
		if box == null:
			continue
		box.vertical = compact_port
		box.add_theme_constant_override("separation", 3 if compact_port else 6)
		var play_btn := box.get_node_or_null("PlayBtn") as Button
		var help_btn := box.get_node_or_null("HelpBtn") as Button
		if play_btn != null:
			play_btn.custom_minimum_size = Vector2(min_card_w, min_card_h)
			play_btn.add_theme_constant_override("icon_max_width", logo_px)
			play_btn.add_theme_font_size_override("font_size", title_px)
			if compact_port:
				play_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
				play_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				play_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			else:
				play_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				play_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
				play_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		if help_btn != null:
			help_btn.custom_minimum_size = Vector2(help_w, help_h)
			help_btn.add_theme_font_size_override("font_size", 15 if narrow_port else 18)
			help_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compact_port else Control.SIZE_SHRINK_END
			help_btn.text = "? Guide" if compact_port else "?"


func _set_global_clue_visibility(panel_visible: bool, clue_visible: bool) -> void:
	if clue_panel != null:
		clue_panel.visible = panel_visible
	if clue_vbox != null:
		clue_vbox.visible = clue_visible


func _update_clue_split_columns() -> void:
	if clue_split == null:
		return
	if clue_vbox != null and not clue_vbox.visible:
		clue_split.columns = 1
		return
	var vp := get_viewport()
	var w := vp.get_visible_rect().size.x if vp != null else 1280.0
	clue_split.columns = 2 if (feedback_side != null and feedback_side.visible and w >= 600.0) else 1


func _refresh_length_options(include_endless: bool) -> void:
	if length_option == null:
		return
	var spec := GameRegistry.get_spec(_game_id)
	var opts: Variant = spec.get("length_options", [])
	var prev_id := length_option.get_item_id(length_option.selected) if length_option.item_count > 0 and length_option.selected >= 0 else -1
	length_option.clear()
	if opts is Array:
		for item: Variant in (opts as Array):
			if item is Dictionary:
				length_option.add_item(str((item as Dictionary).get("label", "")), int((item as Dictionary).get("id", 5)))
	if include_endless and bool(spec.get("allow_endless", true)):
		length_option.add_item("Endless", ENDLESS_SESSION_LENGTH)
	if not include_endless and prev_id == ENDLESS_SESSION_LENGTH and length_option.item_count > 1:
		length_option.select(1)
		return
	_select_option_by_id(length_option, prev_id)
	if length_option.selected < 0 and length_option.item_count > 0:
		length_option.select(0)


func _on_length_option_selected(idx: int) -> void:
	if not _syncing_settings_ui and length_option != null and idx >= 0:
		var len_id := length_option.get_item_id(idx)
		var mod := GameRegistry.get_module(_game_id)
		var rec_timer := mod.get_recommended_timer_for_length(len_id)
		if rec_timer > 0 and timer_duration_option != null:
			_select_option_by_id(timer_duration_option, rec_timer)
	_on_any_setting_changed(idx)


func _show_screen(which: StringName) -> void:
	if which != &"game":
		_clear_status_banner(true)
	if hub_view != null:
		hub_view.visible = (which == &"hub")
	setup_view.visible = (which == &"setup")
	game_view.visible = (which == &"game")
	summary_view.visible = (which == &"summary")
	if music_player != null:
		if which == &"hub" or which == &"setup":
			if music_player.stream != null and not music_player.playing:
				music_player.play()
		elif music_player.playing:
			music_player.stop()
	match which:
		&"hub":
			var first_btn := _hub_play_buttons.get("anagram") as Button
			if first_btn != null and is_instance_valid(first_btn):
				first_btn.grab_focus()
		&"setup":
			if _play_mode == PlayMode.JOIN_MP:
				join_code_edit.grab_focus()
			else:
				start_button.grab_focus()
		&"summary":
			play_again_button.grab_focus()


func _has_open_modal() -> bool:
	return (
		(_modal_focus != null and _modal_focus.is_locked())
		or (is_instance_valid(how_to_play_panel) and how_to_play_panel.visible)
		or (is_instance_valid(quit_confirm_overlay) and quit_confirm_overlay.visible)
		or (is_instance_valid(settings_panel) and settings_panel.visible)
		or (is_instance_valid(word_book_panel) and word_book_panel.visible)
		or (is_instance_valid(rematch_confirm_overlay) and rematch_confirm_overlay.visible)
		or (is_instance_valid(rematch_notice_overlay) and rematch_notice_overlay.visible)
		or (is_instance_valid(_remediation_overlay) and _remediation_overlay.visible)
	)


func _build_game_select_hub() -> void:
	if game_cards_grid == null:
		return
	for child: Node in game_cards_grid.get_children():
		game_cards_grid.remove_child(child)
		child.queue_free()
	_hub_play_buttons.clear()

	for spec: Dictionary in GameRegistry.SPECS:
		var gid := str(spec.get("id", ""))
		var title := str(spec.get("title", ""))
		var logo_path := str(spec.get("logo", ""))
		var accent := spec.get("accent", GameUITheme.COL_PANEL_BORDER) as Color

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", GameUITheme.make_compact_game_card_style(accent))

		var box := BoxContainer.new()
		box.name = "CardBox"
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 6)
		card.add_child(box)

		var play_btn := Button.new()
		play_btn.name = "PlayBtn"
		play_btn.text = title
		play_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		play_btn.custom_minimum_size = Vector2(220, 118)
		play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not logo_path.is_empty() and ResourceLoader.exists(logo_path):
			play_btn.icon = ResourceLoader.load(logo_path) as Texture2D
			play_btn.expand_icon = true
			play_btn.add_theme_constant_override("icon_max_width", 108)
		else:
			play_btn.text = "%s %s" % [str(spec.get("icon", "")), title]
		play_btn.add_theme_font_size_override("font_size", 36)
		play_btn.add_theme_color_override("font_color", accent.lightened(0.25))
		play_btn.add_theme_color_override("font_hover_color", GameUITheme.COL_TEXT)
		play_btn.add_theme_color_override("font_focus_color", GameUITheme.COL_FOCUS)
		play_btn.add_theme_stylebox_override("normal", GameUITheme._make_box(Color(0.16, 0.30, 0.56, 0.65), Color(0, 0, 0, 0), 0, 10, 6))
		play_btn.add_theme_stylebox_override("hover", GameUITheme._make_box(Color(0.24, 0.42, 0.74, 0.90), accent, 2, 10, 6))
		play_btn.add_theme_stylebox_override("focus", GameUITheme._make_box(Color(0.24, 0.42, 0.74, 0.90), GameUITheme.COL_FOCUS, 2, 10, 6))
		play_btn.pressed.connect(select_game.bind(gid))
		box.add_child(play_btn)
		_hub_play_buttons[gid] = play_btn

		var help_btn := Button.new()
		help_btn.name = "HelpBtn"
		help_btn.text = "?"
		help_btn.tooltip_text = "How to Play %s" % title
		help_btn.custom_minimum_size = Vector2(44, 44)
		help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		help_btn.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
		help_btn.pressed.connect(_on_help_pressed.bind(help_btn, gid))
		box.add_child(help_btn)

		game_cards_grid.add_child(card)
	var vp := get_viewport()
	if vp != null:
		var s := vp.get_visible_rect().size
		_update_hub_cards_layout(s.x, s.y)


func select_game(game_id: String) -> void:
	_set_game_type(game_id)
	if _play_mode == PlayMode.JOIN_MP:
		set_play_mode(PlayMode.SOLO)
	_show_screen(&"setup")


func _open_join_from_hub() -> void:
	set_play_mode(PlayMode.JOIN_MP)
	_show_screen(&"setup")


func _on_back_to_hub_pressed() -> void:
	if MatchSession.is_mp_active:
		MatchSession.leave_room()
	set_play_mode(PlayMode.SOLO)
	_show_screen(&"hub")


func set_play_mode(mode: PlayMode) -> void:
	var mode_changed := (mode != _play_mode)
	_play_mode = mode
	solo_mode_btn.set_pressed_no_signal(mode == PlayMode.SOLO)
	host_mode_btn.set_pressed_no_signal(mode == PlayMode.HOST_MP)
	join_mode_btn.set_pressed_no_signal(mode == PlayMode.JOIN_MP)

	if mode_changed and MatchSession.is_mp_active:
		MatchSession.leave_room()
	if mode != PlayMode.HOST_MP:
		room_code_label.text = "Code: Not hosted"
		copy_code_btn.disabled = true
	_last_queried_code = ""
	room_preview_label.hide()
	if mode == PlayMode.JOIN_MP:
		join_code_edit.text = ""
		lobby_status_label.text = "Enter host room code or IP to join."
		lobby_players_label.text = "Players: None"

	setup_help_btn.visible = (mode != PlayMode.JOIN_MP)
	filters_grid.visible = (mode != PlayMode.JOIN_MP)
	mp_lobby_panel.visible = (mode != PlayMode.SOLO)
	host_controls_vbox.visible = (mode == PlayMode.HOST_MP)
	join_controls_hbox.visible = (mode == PlayMode.JOIN_MP)
	_refresh_length_options(mode == PlayMode.SOLO)
	_rebuild_difficulty_options_for_game(GameRegistry.get_spec(_game_id))
	_refresh_setup_game_header()

	var editable := (mode != PlayMode.JOIN_MP)
	_set_settings_editable(editable)

	if mode == PlayMode.SOLO:
		start_button.text = "Start Session"
		start_button.disabled = false
		_refresh_transport_ui()
	elif mode == PlayMode.HOST_MP:
		start_button.text = "Start Multiplayer Match"
		start_button.disabled = true
		copy_code_btn.disabled = true
		lobby_players_label.text = "Players: None"
		_refresh_transport_ui()
		_prepare_host_lobby()
	else:
		start_button.text = "Waiting for Host to Start..."
		start_button.disabled = true
		_refresh_transport_ui()


func _prepare_host_lobby() -> void:
	create_room_btn.visible = true
	create_room_btn.text = "Create Room"
	var mode_id := transport_option.get_item_id(transport_option.selected) as MatchSession.TransportMode
	if mode_id == MatchSession.TransportMode.ONLINE_RELAY:
		_relay_available = false
		create_room_btn.disabled = true
		room_code_label.text = "Code: Not created"
		var norm := RelayWakeHelper.normalize_relay_url(relay_url_edit.text)
		if not norm.is_empty():
			relay_url_edit.text = norm
		if not RelayWakeHelper.is_local_url(relay_url_edit.text):
			lobby_status_label.text = "Connecting to cloud relay (may take up to 30s if waking)..."
		else:
			lobby_status_label.text = "Checking relay server..."
		MatchSession.check_relay_availability(relay_url_edit.text)
	else:
		_relay_available = true
		create_room_btn.disabled = false
		room_code_label.text = "Code: Not created"
		lobby_status_label.text = "Set your name & filters, then tap Create Room."


func _on_relay_availability_checked(available: bool, message: String) -> void:
	if _play_mode != PlayMode.HOST_MP or MatchSession.is_mp_active:
		return
	var mode_id := transport_option.get_item_id(transport_option.selected) as MatchSession.TransportMode
	if mode_id != MatchSession.TransportMode.ONLINE_RELAY:
		return
	_relay_available = available
	create_room_btn.disabled = not available
	lobby_status_label.text = message
	if not available:
		room_code_label.text = "Code: Unavailable"
	else:
		room_code_label.text = "Code: Not created"


func _set_game_type(gid: String) -> void:
	var mod := GameRegistry.get_module(gid)
	_game_id = mod.get_id()
	_active_settings.clear()
	_current_entry.clear()
	var spec := mod.get_spec()
	_apply_setup_visibility_for_game(spec)
	_refresh_setup_game_header()
	_rebuild_cefr_options_for_game(mod)
	_refresh_length_options(_play_mode == PlayMode.SOLO)
	_rebuild_timer_options_for_game(spec)
	_rebuild_difficulty_options_for_game(spec)
	_on_any_setting_changed(0)


func _refresh_setup_game_header() -> void:
	if setup_title_label == null:
		return
	if _play_mode == PlayMode.JOIN_MP:
		setup_title_label.text = "🤝 Join Multiplayer Room"
		return
	var spec := GameRegistry.get_spec(_game_id)
	setup_title_label.text = "%s %s" % [str(spec.get("icon", "")), str(spec.get("title", "Setup"))]


func _apply_setup_visibility_for_game(spec: Dictionary) -> void:
	var feat := spec.get("setup_features", {}) as Dictionary
	if is_instance_valid(cefr_cell):
		cefr_cell.visible = bool(feat.get("cefr", true))
	if is_instance_valid(topic_cell):
		topic_cell.visible = bool(feat.get("topic", true))
	if is_instance_valid(length_cell):
		length_cell.visible = bool(feat.get("length", true))
	if is_instance_valid(timer_duration_cell):
		timer_duration_cell.visible = bool(feat.get("timer", true))
	if is_instance_valid(auto_assist_cell):
		auto_assist_cell.visible = bool(feat.get("auto_assist", true))
	if is_instance_valid(difficulty_cell):
		difficulty_cell.visible = bool(feat.get("difficulty", false))


func _rebuild_cefr_options_for_game(mod: GameModule) -> void:
	_cefr_items = mod.get_cefr_choices()
	_selected_cefrs = mod.filter_cefr_levels(_selected_cefrs)
	_setup_multi_menu(cefr_option, _cefr_items, true)
	_refresh_multi_filter_ui()


func _rebuild_timer_options_for_game(spec: Dictionary) -> void:
	if timer_duration_option == null:
		return
	var prev_id := timer_duration_option.get_item_id(timer_duration_option.selected) if timer_duration_option.item_count > 0 and timer_duration_option.selected >= 0 else -1
	timer_duration_option.clear()
	var valid_ids: Array[int] = []
	var t_opts: Variant = spec.get("timer_options", [])
	if t_opts is Array:
		for item: Variant in (t_opts as Array):
			if item is Dictionary:
				var tid := int((item as Dictionary).get("id", 20))
				timer_duration_option.add_item(str((item as Dictionary).get("label", "%ds" % tid)), tid)
				valid_ids.append(tid)
	var def_sec := int(spec.get("default_timer", 20))
	var target_sec := prev_id if valid_ids.has(prev_id) else def_sec
	_select_option_by_id(timer_duration_option, target_sec)
	if timer_duration_option.selected < 0 and timer_duration_option.item_count > 0:
		timer_duration_option.select(0)


func _rebuild_difficulty_options_for_game(spec: Dictionary) -> void:
	var use_mp_opts := (_play_mode != PlayMode.SOLO) and spec.has("mp_difficulty_options")
	var lbl_key := "mp_difficulty_label" if use_mp_opts else "difficulty_label"
	var opts_key := "mp_difficulty_options" if use_mp_opts else "difficulty_options"
	var def_key := "mp_default_difficulty" if use_mp_opts else "default_difficulty"
	if is_instance_valid(difficulty_cell):
		var lbl_node := difficulty_cell.get_node_or_null("DifficultyLabel") as Label
		if lbl_node != null:
			lbl_node.text = str(spec.get(lbl_key, spec.get("difficulty_label", "Difficulty")))
	if difficulty_option == null:
		return
	difficulty_option.clear()
	var d_opts: Variant = spec.get(opts_key, [])
	var def_id := str(spec.get(def_key, spec.get("default_difficulty", "")))
	var def_sel := 0
	if d_opts is Array:
		for i: int in range((d_opts as Array).size()):
			var item: Variant = (d_opts as Array)[i]
			if item is Dictionary:
				var opt_id := str((item as Dictionary).get("id", ""))
				difficulty_option.add_item(str((item as Dictionary).get("label", "")), i)
				difficulty_option.set_item_metadata(i, opt_id)
				if opt_id == def_id:
					def_sel = i
	if difficulty_option.item_count > 0:
		difficulty_option.select(def_sel)


func _set_settings_editable(editable: bool) -> void:
	cefr_option.disabled = not editable
	topic_option.disabled = not editable
	length_option.disabled = not editable
	timer_duration_option.disabled = not editable
	auto_assist_option.disabled = not editable
	if is_instance_valid(difficulty_option):
		difficulty_option.disabled = not editable


func _setup_multi_menu(btn: MenuButton, items: Array[String], is_cefr: bool) -> void:
	var popup := btn.get_popup()
	popup.clear()
	popup.hide_on_checkable_item_selection = false
	for i: int in range(items.size()):
		popup.add_check_item(items[i], i)
	if is_cefr:
		if not popup.index_pressed.is_connected(_on_cefr_menu_index_pressed):
			popup.index_pressed.connect(_on_cefr_menu_index_pressed)
	else:
		if not popup.index_pressed.is_connected(_on_topic_menu_index_pressed):
			popup.index_pressed.connect(_on_topic_menu_index_pressed)


func _on_cefr_menu_index_pressed(idx: int) -> void:
	toggle_filter_option(cefr_option, idx)


func _on_topic_menu_index_pressed(idx: int) -> void:
	toggle_filter_option(topic_option, idx)


func toggle_filter_option(btn: MenuButton, idx: int) -> void:
	var popup := btn.get_popup()
	if idx < 0 or idx >= popup.item_count:
		return
	var label := popup.get_item_text(idx)
	var is_cefr := (btn == cefr_option)
	var selected_list: Array[String] = _selected_cefrs if is_cefr else _selected_topics

	if label == "All":
		selected_list = ["All"]
	elif not is_cefr and label == "Review Missed":
		selected_list = ["Review Missed"]
	else:
		selected_list.erase("All")
		if not is_cefr:
			selected_list.erase("Review Missed")
		if selected_list.has(label):
			selected_list.erase(label)
		else:
			selected_list.append(label)
		if selected_list.is_empty():
			selected_list = ["All"]

	if is_cefr:
		_selected_cefrs = _sort_cefrs(selected_list)
	else:
		_selected_topics = selected_list
	_refresh_multi_filter_ui()
	_on_any_setting_changed(0)


static func _sort_cefrs(items: Array[String]) -> Array[String]:
	if items == ["All"] or items.is_empty():
		return ["All"]
	var ordered: Array[String] = []
	for lvl: String in CEFR_ORDER:
		if items.has(lvl):
			ordered.append(lvl)
	for extra: String in items:
		if extra != "All" and not ordered.has(extra):
			ordered.append(extra)
	return ["All"] if ordered.is_empty() else ordered


func set_cefr_selection(raw: Variant) -> void:
	_selected_cefrs = WordBank.normalize_filter_list(raw)
	_refresh_multi_filter_ui()


func set_topic_selection(raw: Variant) -> void:
	_selected_topics = WordBank.normalize_filter_list(raw)
	_refresh_multi_filter_ui()


func get_cefr_selection() -> Array[String]:
	return _selected_cefrs.duplicate()


func get_topic_selection() -> Array[String]:
	return _selected_topics.duplicate()


func _refresh_multi_filter_ui() -> void:
	_sync_menu_checks(cefr_option, _selected_cefrs)
	_sync_menu_checks(topic_option, _selected_topics)
	if _selected_cefrs == ["All"] or _selected_cefrs.is_empty():
		cefr_option.text = "All Levels"
	else:
		cefr_option.text = ", ".join(_sort_cefrs(_selected_cefrs))

	if _selected_topics == ["All"] or _selected_topics.is_empty():
		topic_option.text = "All Topics"
	elif _selected_topics.size() == 1:
		topic_option.text = _selected_topics[0]
	elif _selected_topics.size() == 2:
		var two := ", ".join(_selected_topics)
		topic_option.text = two if two.length() <= 18 else "2 Topics"
	else:
		topic_option.text = "%d Topics" % _selected_topics.size()


func _sync_menu_checks(btn: MenuButton, selected_list: Array[String]) -> void:
	var popup := btn.get_popup()
	for i: int in range(popup.item_count):
		var item_txt := popup.get_item_text(i)
		popup.set_item_checked(i, selected_list.has(item_txt))


func select_session_length(length_id: int) -> void:
	_select_option_by_id(length_option, length_id)


func gather_settings() -> Dictionary:
	var mod := GameRegistry.get_module(_game_id)
	var gid := mod.get_id()
	var cefr_val: Variant = _selected_cefrs[0] if _selected_cefrs.size() == 1 else _selected_cefrs.duplicate()
	var topic_val: Variant = _selected_topics[0] if _selected_topics.size() == 1 else _selected_topics.duplicate()
	var length := length_option.get_item_id(length_option.selected) if length_option.selected >= 0 else 5
	var timer_sec := timer_duration_option.get_item_id(timer_duration_option.selected) if timer_duration_option.selected >= 0 else int(mod.get_spec().get("default_timer", 20))
	var auto_id := auto_assist_option.get_item_id(auto_assist_option.selected) if auto_assist_option.selected >= 0 else 1
	var auto_mode := mod.get_auto_assist_mode(auto_id)
	var diff_id := str(mod.get_spec().get("default_difficulty", ""))
	if difficulty_option != null and difficulty_option.item_count > 0 and difficulty_option.selected >= 0:
		var meta_diff := str(difficulty_option.get_item_metadata(difficulty_option.selected))
		if not meta_diff.is_empty():
			diff_id = meta_diff
	return {
		"game_type": gid,
		"cefr": cefr_val,
		"topic": topic_val,
		"session_length": length,
		"timer_enabled": true,
		"timer_seconds": timer_sec,
		"auto_assist_mode": auto_mode,
		"difficulty": diff_id,
	}


func _apply_settings_to_ui(settings: Dictionary) -> void:
	_syncing_settings_ui = true
	var gid := str(settings.get("game_type", "anagram"))
	_set_game_type(gid)
	var mod := GameRegistry.get_module(_game_id)
	_selected_cefrs = mod.filter_cefr_levels(_sort_cefrs(WordBank.normalize_filter_list(settings.get("cefr", "All"))))
	_selected_topics = WordBank.normalize_filter_list(settings.get("topic", "All"))
	_refresh_multi_filter_ui()
	_select_option_by_id(length_option, int(settings.get("session_length", 5)))
	var default_timer := int(GameRegistry.get_spec(gid).get("default_timer", 20))
	_select_option_by_id(timer_duration_option, int(settings.get("timer_seconds", default_timer)))
	var diff_val := str(settings.get("difficulty", ""))
	if difficulty_option != null and not diff_val.is_empty():
		for i: int in range(difficulty_option.item_count):
			if str(difficulty_option.get_item_metadata(i)) == diff_val:
				difficulty_option.select(i)
				break
	var auto_mode := str(settings.get("auto_assist_mode", "random"))
	var auto_id := 0
	if auto_mode == "random":
		auto_id = 1
	elif auto_mode == "semi_order":
		auto_id = 2
	_select_option_by_id(auto_assist_option, auto_id)
	_set_settings_editable(_play_mode != PlayMode.JOIN_MP)
	_syncing_settings_ui = false


func _select_option_by_text(opt: OptionButton, target: String) -> void:
	for i: int in range(opt.item_count):
		if opt.get_item_text(i) == target:
			opt.select(i)
			return


func _select_option_by_id(opt: OptionButton, id_val: int) -> void:
	for i: int in range(opt.item_count):
		if opt.get_item_id(i) == id_val:
			opt.select(i)
			return


func _on_any_setting_changed(_arg: Variant) -> void:
	if _syncing_settings_ui:
		return
	if _play_mode == PlayMode.HOST_MP and MatchSession.is_mp_active and MatchSession.is_authority_host():
		MatchSession.update_host_settings(gather_settings())


func _on_transport_changed(_idx: int) -> void:
	_refresh_transport_ui()
	if _play_mode == PlayMode.HOST_MP:
		if MatchSession.is_mp_active:
			MatchSession.leave_room()
		_prepare_host_lobby()


func _on_advanced_server_toggled(toggled_on: bool) -> void:
	advanced_server_box.visible = toggled_on


func _on_reset_relay_url_pressed() -> void:
	relay_url_edit.text = MatchSession.DEFAULT_RELAY_URL
	Platform.profile.set_saved_relay_url(relay_url_edit.text)
	_refresh_transport_ui()
	if _play_mode == PlayMode.HOST_MP:
		if MatchSession.is_mp_active:
			MatchSession.leave_room()
		_prepare_host_lobby()


func _on_relay_url_submitted(_text: String) -> void:
	var norm := RelayWakeHelper.normalize_relay_url(relay_url_edit.text)
	if not norm.is_empty():
		relay_url_edit.text = norm
	Platform.profile.set_saved_relay_url(relay_url_edit.text)
	_refresh_transport_ui()
	if _play_mode == PlayMode.HOST_MP:
		if MatchSession.is_mp_active:
			MatchSession.leave_room()
		_prepare_host_lobby()


func _on_relay_url_focus_exited() -> void:
	var norm := RelayWakeHelper.normalize_relay_url(relay_url_edit.text)
	if not norm.is_empty():
		relay_url_edit.text = norm
	Platform.profile.set_saved_relay_url(relay_url_edit.text)
	_refresh_transport_ui()


func _refresh_transport_ui() -> void:
	var mode_id := transport_option.get_item_id(transport_option.selected)
	var is_relay := (mode_id == MatchSession.TransportMode.ONLINE_RELAY)
	relay_url_edit.visible = is_relay
	reset_relay_url_btn.visible = is_relay
	check_room_btn.visible = is_relay
	if is_relay:
		var norm := RelayWakeHelper.normalize_relay_url(relay_url_edit.text)
		if norm == MatchSession.DEFAULT_RELAY_URL or norm.is_empty():
			server_summary_label.text = "Server: Cloud Relay (Online)"
		elif RelayWakeHelper.is_local_url(norm):
			server_summary_label.text = "Server: Local Relay"
		else:
			server_summary_label.text = "Server: Custom Relay"
	else:
		server_summary_label.text = "Server: LAN / Local (ENet)"
	if _play_mode == PlayMode.JOIN_MP:
		join_code_edit.placeholder_text = "Enter 6-char Relay Code (e.g. K9X4M2)" if is_relay else "Enter Room Code or IP (e.g. 127.0.0.1)"


func _on_player_name_submitted(_text: String) -> void:
	_persist_player_name()


func _on_player_name_focus_exited() -> void:
	_persist_player_name()


func _persist_player_name() -> void:
	Platform.profile.set_saved_player_name(player_name_edit.text)
	var saved := Platform.profile.get_saved_player_name()
	if not player_name_edit.text.strip_edges().is_empty():
		player_name_edit.text = saved


func _on_create_room_pressed() -> void:
	_persist_player_name()
	var mode_id := transport_option.get_item_id(transport_option.selected) as MatchSession.TransportMode
	if mode_id == MatchSession.TransportMode.ONLINE_RELAY:
		room_code_label.text = "Code: Checking server..."
		copy_code_btn.disabled = true
		start_button.disabled = true
	var err := MatchSession.host_room(player_name_edit.text, gather_settings(), MatchSession.DEFAULT_PORT, mode_id, relay_url_edit.text)
	if err == OK and mode_id == MatchSession.TransportMode.LAN_ENET:
		room_code_label.text = "Code: %s" % MatchSession.current_room_code
		copy_code_btn.disabled = false
		start_button.disabled = false
	elif err != OK and mode_id == MatchSession.TransportMode.ONLINE_RELAY:
		room_code_label.text = "Code: Unavailable"
		copy_code_btn.disabled = true
		start_button.disabled = true
		lobby_status_label.text = "Relay server not available. Can only play Solo mode."


func _on_copy_code_pressed() -> void:
	if not MatchSession.current_room_code.is_empty():
		DisplayServer.clipboard_set(MatchSession.current_room_code)
		lobby_status_label.text = "Copied room code: %s" % MatchSession.current_room_code


func _parse_and_sync_join_target(raw_text: String) -> Dictionary:
	var parsed := RelayDirectory.parse_join_target(raw_text)
	if bool(parsed.get("was_deep_link", false)):
		join_code_edit.text = str(parsed.get("target", ""))
	return parsed


func _on_join_code_changed(raw_text: String) -> void:
	if _play_mode != PlayMode.JOIN_MP:
		return
	var parsed := _parse_and_sync_join_target(raw_text)
	var mode_id := transport_option.get_item_id(transport_option.selected)
	if mode_id != MatchSession.TransportMode.ONLINE_RELAY:
		return
	var code := str(parsed.get("code", ""))
	if bool(parsed.get("is_relay_code", false)):
		if code != _last_queried_code:
			_request_room_preview(code)
	elif code.length() < 6:
		_last_queried_code = ""
		room_preview_label.hide()


func _on_check_room_pressed() -> void:
	var parsed := _parse_and_sync_join_target(join_code_edit.text)
	var code := str(parsed.get("code", ""))
	if code.length() < 4:
		lobby_status_label.text = "Enter a valid relay room code to preview."
		return
	_request_room_preview(code)


func _request_room_preview(code: String) -> void:
	_last_queried_code = code
	Platform.profile.set_saved_relay_url(relay_url_edit.text)
	room_preview_label.text = "Checking room %s..." % code
	room_preview_label.show()
	MatchSession.query_room_info(code, relay_url_edit.text)


func _on_mp_room_info_received(info: Dictionary) -> void:
	if _play_mode != PlayMode.JOIN_MP:
		return
	if bool(info.get("unreachable", false)):
		_last_room_info_compat = {"ok": true}
		join_room_btn.disabled = false
		room_preview_label.hide()
		lobby_status_label.text = str(info.get("message", "Relay server not available. Can only play Solo mode."))
		return
	var code := str(info.get("code", "")).strip_edges().to_upper()
	if bool(info.get("found", false)):
		var meta: Dictionary = info.get("metadata", {}) as Dictionary
		var host_name := str(info.get("host_name", "Host"))
		var p_count := int(info.get("player_count", 1))
		var max_p := int(info.get("max_players", MatchSession.MAX_PLAYERS))
		var compat: Dictionary = MatchSession.check_room_compatibility(meta)
		_last_room_info_code = code
		_last_room_info_compat = compat.duplicate(true)
		if not bool(compat.get("ok", true)):
			join_room_btn.disabled = true
			room_preview_label.text = "Host: %s (%d/%d players)\nUpdate required to join this room." % [
				host_name,
				p_count,
				max_p,
			]
			room_preview_label.show()
			_show_update_required_dialog(compat)
			return
		join_room_btn.disabled = false
		room_preview_label.text = "Host: %s (%d/%d players)\nGame Type: %s" % [
			host_name,
			p_count,
			max_p,
			MatchSession.format_settings_summary(meta),
		]
		room_preview_label.show()
		lobby_status_label.text = "Room %s found! Tap Join when ready." % code
	else:
		_last_room_info_code = code
		_last_room_info_compat = {"ok": true}
		join_room_btn.disabled = false
		room_preview_label.hide()
		lobby_status_label.text = str(info.get("message", "Room %s not found." % code))


func _on_mp_version_mismatch_detected(info: Dictionary) -> void:
	_show_update_required_dialog(info)


func _show_update_required_dialog(info: Dictionary) -> void:
	var reason: String = str(info.get("reason", "missing_game"))
	var gid: String = str(info.get("game_id", "")).strip_edges()
	var host_ver: String = str(info.get("host_app_version", "")).strip_edges()
	var local_ver: String = str(info.get("local_app_version", "")).strip_edges()
	rematch_notice_title.text = "Update Required"
	if reason == "missing_game":
		var game_label: String = gid.capitalize().replace("_", " ") if not gid.is_empty() else "this game mode"
		rematch_notice_body.text = "This room is playing %s, which isn't available in your installed version%s.\n\nPlease update WordSpark ESL to join." % [
			game_label,
			(" (v%s)" % local_ver) if not local_ver.is_empty() else "",
		]
	else:
		var ver_detail: String = ""
		if not host_ver.is_empty() and not local_ver.is_empty():
			ver_detail = "\nHost version: v%s | Your version: v%s" % [host_ver, local_ver]
		rematch_notice_body.text = "Your game version is incompatible with this room.%s\n\nPlease update WordSpark ESL to join." % ver_detail
	_rematch_cancelled_exit = false
	rematch_notice_ok_btn.text = "OK"
	rematch_notice_ok_btn.show()
	rematch_notice_overlay.show()
	if _play_mode == PlayMode.JOIN_MP and is_instance_valid(lobby_status_label):
		lobby_status_label.text = "Update required to join this room."
	if _modal_focus != null:
		var fallback: Control = join_room_btn if is_instance_valid(join_room_btn) and join_room_btn.visible else null
		_modal_focus.push(&"rematch_notice", rematch_notice_ok_btn, fallback)


func _on_join_room_pressed() -> void:
	var clean_code := join_code_edit.text.strip_edges().to_upper()
	if not clean_code.is_empty() and clean_code == _last_room_info_code and not bool(_last_room_info_compat.get("ok", true)):
		_show_update_required_dialog(_last_room_info_compat)
		return
	_persist_player_name()
	var mode_id := transport_option.get_item_id(transport_option.selected) as MatchSession.TransportMode
	if mode_id == MatchSession.TransportMode.ONLINE_RELAY:
		Platform.profile.set_saved_relay_url(relay_url_edit.text)
	MatchSession.join_room(player_name_edit.text, join_code_edit.text, mode_id, relay_url_edit.text)


func _on_mp_status_changed(status_text: String, connected: bool) -> void:
	lobby_status_label.text = status_text
	if connected and MatchSession.transport_mode == MatchSession.TransportMode.ONLINE_RELAY:
		Platform.profile.set_saved_relay_url(relay_url_edit.text)
	if _play_mode == PlayMode.HOST_MP:
		if connected and MatchSession.is_authority_host():
			room_code_label.text = "Code: %s" % MatchSession.current_room_code
			copy_code_btn.disabled = false
			start_button.disabled = false
		elif not connected and not MatchSession.is_mp_active:
			room_code_label.text = "Code: Unavailable"
			copy_code_btn.disabled = true
			start_button.disabled = true


func _on_mp_lobby_updated(synced_players: Dictionary, synced_settings: Dictionary) -> void:
	var names: Array[String] = []
	for pid: Variant in synced_players.keys():
		var rec: Dictionary = synced_players[pid]
		var tag := " (Host)" if int(pid) == 1 else (" (Reconnecting...)" if bool(rec.get("reconnecting", false)) else "")
		names.append("• %s%s" % [str(rec.get("name", "Player")), tag])
	lobby_players_label.text = "Players (%d): %s" % [names.size(), "  ".join(names)]
	if is_instance_valid(mp_score_strip):
		_refresh_mp_strip()
	if _play_mode == PlayMode.JOIN_MP:
		_apply_settings_to_ui(synced_settings)
		room_preview_label.text = "Match Rules: %s" % MatchSession.format_settings_summary(synced_settings)
		room_preview_label.show()


func build_queue_for_settings(settings: Dictionary, req_count: int, is_endless: bool, round_offset: int = 0) -> Array[Dictionary]:
	var mod := GameRegistry.get_module(str(settings.get("game_type", "anagram")))
	return mod.build_queue(req_count, settings, {
		"word_bank": _word_bank,
		"mastery_map": Platform.profile.get_word_mastery_map(),
		"is_endless": is_endless,
		"round_offset": round_offset,
	})


func start_session() -> void:
	if _play_mode == PlayMode.SOLO:
		_start_solo_session()
	elif _play_mode == PlayMode.HOST_MP and MatchSession.is_mp_active and MatchSession.is_authority_host():
		var settings := gather_settings()
		var queue := build_queue_for_settings(settings, int(settings["session_length"]), false)
		MatchSession.start_match(queue, settings)


func _start_solo_session() -> void:
	_active_settings = gather_settings()
	var req_len := int(_active_settings.get("session_length", 5))
	_is_endless_mode = (req_len == ENDLESS_SESSION_LENGTH)
	var initial_count := ENDLESS_BATCH_SIZE if _is_endless_mode else req_len
	var queue := build_queue_for_settings(_active_settings, initial_count, _is_endless_mode, 0)
	rewards_label.hide()
	mp_score_strip.hide()
	var endless_cb := Callable()
	if _is_endless_mode:
		var captured_settings := _active_settings.duplicate(true)
		endless_cb = func(offset: int) -> Array[Dictionary]:
			return build_queue_for_settings(captured_settings, ENDLESS_BATCH_SIZE, true, offset)
	MatchSession.start_solo_match(queue, _active_settings, endless_cb)


func _mount_board_for_game(gid: String) -> void:
	if is_instance_valid(_active_board) and _active_board_game_id != gid:
		_active_board.queue_free()
		_active_board = null

	if not is_instance_valid(_active_board):
		_active_board = GameRegistry.create_board(gid)
		_active_board_game_id = gid
		if _active_board != null:
			_active_board.submit_requested.connect(_on_board_submit_requested)
			_active_board.banner_requested.connect(_on_board_banner_requested)
			_active_board.sfx_requested.connect(_on_board_sfx_requested)
			_active_board.best_attempt_updated.connect(_on_board_best_attempt_updated)
			_active_board.timer_pause_changed.connect(_on_board_timer_pause_changed)
			_active_board.action_requested.connect(_on_board_action_requested)
			_active_board.skip_requested.connect(skip_round)
			mini_game_mount.add_child(_active_board)
	mini_game_mount.visible = is_instance_valid(_active_board)


func _on_board_action_requested(action: Dictionary) -> void:
	MatchSession.send_game_action(action)


func _on_board_submit_requested(_payload: String) -> void:
	submit_answer()


func _sync_status_banner_slot() -> void:
	if is_instance_valid(status_banner_slot) and is_instance_valid(status_banner_label):
		status_banner_slot.visible = _reserve_banner_slot or status_banner_label.visible


func _configure_status_banner_slot(reserve_slot: bool) -> void:
	_reserve_banner_slot = reserve_slot
	if not is_instance_valid(status_banner_slot) or not is_instance_valid(status_banner_label):
		return
	if reserve_slot:
		var f := status_banner_label.get_theme_font("font")
		var fs := status_banner_label.get_theme_font_size("font_size")
		var line_h := f.get_height(fs) if f != null else 24.0
		status_banner_slot.custom_minimum_size = Vector2(0, maxf(30.0, ceilf(line_h + 4.0)))
		status_banner_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		status_banner_label.clip_text = true
		status_banner_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		status_banner_slot.custom_minimum_size = Vector2.ZERO
		status_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_banner_label.clip_text = false
		status_banner_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_sync_status_banner_slot()


func _clear_status_banner(release_slot: bool = true) -> void:
	if release_slot:
		_configure_status_banner_slot(false)
	if is_instance_valid(status_banner_label):
		status_banner_label.text = ""
		status_banner_label.hide()
	_sync_status_banner_slot()


func _on_board_banner_requested(msg: String) -> void:
	if not _round_active:
		return
	status_banner_label.text = msg
	status_banner_label.show()


func _on_board_sfx_requested(sfx_name: StringName, jitter: float) -> void:
	_play_sfx(sfx_name, jitter)


func _on_board_timer_pause_changed(paused: bool) -> void:
	MatchSession.set_solo_watch_paused(paused)
	_update_hint_button_state()


func _on_board_best_attempt_updated(payload: String) -> void:
	MatchSession.send_game_action({"kind": "best_attempt", "payload": payload})


func _begin_turn_ui(word_idx: int, total: int, entry: Dictionary, scrambled: Array, is_boss: bool, settings: Dictionary) -> void:
	_active_settings = settings.duplicate(true)
	_current_entry = entry.duplicate(true)
	if not scrambled.is_empty():
		_current_entry["scrambled"] = scrambled
	_round_active = true
	_showing_conn_banner = false
	_round_had_miss = false
	if is_instance_valid(_remediation_overlay):
		_remediation_overlay.hide()
	_clear_fireworks()
	_lockout_left = 0.0

	var gid := _get_current_game_id(settings, entry)
	var mod := GameRegistry.get_module(gid)
	var top_mod := GameRegistry.get_module(str(settings.get("game_type", gid)))
	var label_unit := top_mod.get_round_unit_label() if top_mod.is_medley() else mod.get_round_unit_label()
	if not MatchSession.is_mp_active and _is_endless_mode:
		progress_label.text = "%s %d (Endless)" % [label_unit, word_idx + 1]
	else:
		progress_label.text = "%s %d / %d" % [label_unit, word_idx + 1, total]
	_refresh_hud_counters()
	boss_badge.visible = is_boss
	timer_hbox.visible = not bool(entry.get("disable_timer", false))
	var show_global_clue := mod.shows_global_clue_panel()
	var show_global_actions := mod.shows_global_action_bar()
	_set_global_clue_visibility(show_global_clue, show_global_clue)
	game_view.size_flags_vertical = Control.SIZE_EXPAND_FILL if not show_global_clue else Control.SIZE_SHRINK_BEGIN
	mini_game_mount.size_flags_vertical = Control.SIZE_EXPAND_FILL if not show_global_clue else Control.SIZE_SHRINK_BEGIN
	clear_button.visible = mod.shows_clear_button()
	hint_button.visible = mod.shows_hint_button()
	hint_button.text = mod.get_hint_button_text()
	check_button.visible = mod.shows_submit_button()
	check_button.text = mod.get_submit_button_text()
	feedback_side.hide()
	next_word_button.hide()
	action_hbox.visible = show_global_actions
	_configure_status_banner_slot(not show_global_clue)
	_clear_status_banner(false)
	check_button.disabled = false
	skip_button.disabled = false
	_update_clue_split_columns()

	_apply_word_clues(_current_entry, mod)
	_mount_board_for_game(gid)
	if is_instance_valid(_active_board):
		_active_board.set_session_context(not MatchSession.is_mp_active, MatchSession.get_local_peer_id())
		_active_board.apply_responsive_scale(_last_font_scale, _tile_min_size, _tile_font_size)
		_active_board.setup_round(_current_entry, is_boss, settings)
	_update_hint_button_state()
	_update_quit_button_state()
	if is_boss:
		_play_sfx(&"boss")

	if is_instance_valid(_active_board) and not _has_open_modal():
		_active_board.focus_initial_control()


func _apply_word_clues(entry: Dictionary, mod: GameModule = null) -> void:
	var m := mod if mod != null else _get_current_module()
	var clue := m.format_clue(entry)
	meta_label.text = str(clue.get("meta", ""))
	var def_txt := str(clue.get("definition", ""))
	definition_label.text = def_txt
	definition_label.visible = not def_txt.is_empty()
	var rich_sent := str(clue.get("rich_sentence", ""))
	sentence_clue_rich.text = rich_sent
	sentence_clue_rich.visible = not rich_sent.is_empty()
	var sec_txt := str(clue.get("secondary", ""))
	secondary_clue_label.text = sec_txt
	secondary_clue_label.visible = not sec_txt.is_empty()


func _on_clear_pressed() -> void:
	if not _round_active:
		return
	Platform.trigger_haptic(&"tap")
	_play_sfx(&"undo", 0.04)
	if is_instance_valid(_active_board):
		_active_board.clear_input()


func _is_hint_limit_reached() -> bool:
	var board_blocked := (not is_instance_valid(_active_board)) or (not _active_board.can_use_solo_hint())
	return board_blocked or MatchSession.is_hint_capped()


func _update_hint_button_state() -> void:
	hint_button.disabled = (not _round_active) or MatchSession.is_mp_active or _is_hint_limit_reached()


static func get_entry_summary_desc(entry: Dictionary, settings: Dictionary = {}) -> String:
	var rgid := GameRegistry.resolve_round_game_id(settings, entry)
	return GameRegistry.get_module(rgid).format_summary_desc(entry)


func trigger_hint() -> void:
	if not _round_active or MatchSession.is_mp_active or _is_hint_limit_reached():
		return
	var triggered := true
	if is_instance_valid(_active_board):
		triggered = _active_board.trigger_solo_hint()
	if triggered and MatchSession.request_hint():
		_update_hint_button_state()
		Platform.trigger_haptic(&"tap")
		_play_sfx(&"hint", 0.02)
		if is_instance_valid(_active_board) and not _has_open_modal():
			_active_board.focus_typing_control()


func skip_round() -> void:
	if not _round_active:
		return
	if MatchSession.is_mp_active:
		skip_button.disabled = true
		if is_instance_valid(_active_board):
			_active_board.set_round_skipped()
		status_banner_label.text = "Skipped — waiting for opponent or timer..."
		status_banner_label.show()
	MatchSession.submit_skip()


func submit_answer() -> void:
	if not _round_active or _lockout_left > 0.0:
		return
	var mod := _get_current_module()
	var guess := _active_board.get_submission_payload().strip_edges() if is_instance_valid(_active_board) else ""
	var pre_err := mod.validate_pre_submit(_current_entry, guess)
	if not pre_err.is_empty():
		status_banner_label.text = pre_err
		status_banner_label.show()
		if is_instance_valid(_active_board) and not _has_open_modal():
			_active_board.focus_typing_control()
		return
	if mod.uses_multi_claim():
		MatchSession.send_game_action({"kind": "grid_claim", "payload": guess})
		if is_instance_valid(_active_board):
			_active_board.clear_input()
		return
	MatchSession.submit_guess(guess)


func _show_turn_feedback(headline: String, entry: Dictionary, is_mp: bool, celebrate: bool = false) -> void:
	_clear_status_banner(true)
	var gid := _get_current_game_id({}, entry)
	var mod := GameRegistry.get_module(gid)
	var show_global_clue := mod.shows_global_clue_panel()
	_set_global_clue_visibility(true, show_global_clue)
	if not show_global_clue:
		mini_game_mount.hide()
		game_view.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	action_hbox.hide()
	feedback_side.show()
	next_word_button.show()
	_update_clue_split_columns()
	if _feedback_tween != null and is_instance_valid(_feedback_tween):
		_feedback_tween.kill()
		_feedback_tween = null
	if celebrate and is_inside_tree() and not _reduce_motion:
		feedback_side.modulate.a = 0.0
		_feedback_tween = create_tween()
		_feedback_tween.tween_property(feedback_side, "modulate:a", 1.0, 0.24)
	else:
		feedback_side.modulate.a = 1.0
	result_title_label.text = headline
	var fb := mod.format_feedback(entry)
	if is_instance_valid(feedback_audio_button):
		feedback_audio_button.visible = bool(fb.get("show_audio", false))
	word_info_label.text = str(fb.get("title", ""))
	example_rich_label.text = str(fb.get("body_bbcode", ""))

	var top_gid := str(_active_settings.get("game_type", gid))
	var top_mod := GameRegistry.get_module(top_gid)
	var next_base := str(top_mod.get_spec().get("next_label", "Next Word")) if top_mod.is_medley() else str(mod.get_spec().get("next_label", "Next Word"))
	if is_mp:
		var is_host := MatchSession.is_authority_host()
		next_word_button.text = "%s Now →" % next_base if is_host else "%s Starting Soon..." % next_base
		next_word_button.disabled = not is_host
	else:
		var is_last := (not _is_endless_mode) and (MatchSession.get_round_index() >= MatchSession.get_total_rounds() - 1)
		next_word_button.text = "See Summary →" if is_last else "%s →" % next_base
		next_word_button.disabled = false
	if not next_word_button.disabled:
		next_word_button.grab_focus()


func _on_next_word_pressed() -> void:
	MatchSession.request_next_round()


func show_summary(summary_data: Dictionary = {}, open_screen: bool = true) -> void:
	_round_active = false
	_clear_status_banner(true)
	var data := MatchSession.get_session_summary() if summary_data.is_empty() else summary_data
	var is_mp := bool(data.get("is_mp", false))
	var is_endless := bool(data.get("is_endless", _is_endless_mode))
	var history_raw: Variant = data.get("history", [])
	var history: Array[Dictionary] = []
	if history_raw is Array:
		for item: Variant in (history_raw as Array):
			if item is Dictionary:
				history.append(item as Dictionary)
	var final_players := (data.get("players", {}) as Dictionary) if data.get("players") is Dictionary else {}
	var settings_used := (data.get("settings", _active_settings) as Dictionary) if data.get("settings") is Dictionary else _active_settings
	var top_gid := str(settings_used.get("game_type", _game_id))
	var top_mod := GameRegistry.get_module(top_gid)
	var my_id := MatchSession.get_local_peer_id()
	var score_val := int(data.get("score", MatchSession.get_local_score()))
	var best_streak_val := int(data.get("best_streak", MatchSession.get_local_best_streak()))
	var solved_cnt := int(data.get("solved_count", 0))
	var played_cnt := maxi(1, int(data.get("played_count", history.size())))
	var solved_boss := bool(data.get("solved_boss", false))
	var solved_cefrs: Array[String] = []
	if data.get("solved_cefrs") is Array:
		for c_v: Variant in (data["solved_cefrs"] as Array):
			solved_cefrs.append(str(c_v))
	var multi_words := int(data.get("multi_claim_words", 0))
	var my_sw_raw: Variant = final_players.get(my_id, final_players.get(str(my_id), {})).get("solved_words", [])
	var my_sw_count := (my_sw_raw as Array).size() if my_sw_raw is Array else int(data.get("my_solved_words_count", multi_words))
	var topic_list := WordBank.normalize_filter_list(settings_used.get("topic", "All"))
	var topic_used := "All" if is_mp else (topic_list[0] if topic_list.size() == 1 else "All")
	var should_commit := bool(data.get("commit_profile", summary_data.is_empty()))
	var unlocked: Array[String] = []
	if should_commit:
		unlocked = _commit_session_summary(score_val, best_streak_val, solved_cnt, played_cnt, topic_used, solved_boss, solved_cefrs)

	if is_mp:
		var sorted_recs: Array[Dictionary] = []
		var best_pid := 0
		var best_pts := -1
		for pid: Variant in final_players.keys():
			var rec: Dictionary = (final_players[pid] as Dictionary).duplicate(true)
			var pts := int(rec.get("score", 0))
			if pts > best_pts:
				best_pts = pts
				best_pid = int(pid)
			sorted_recs.append(rec)
		sorted_recs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("score", 0)) > int(b.get("score", 0))
		)
		var stat_verb := top_mod.get_stat_verb()
		var lines: Array[String] = []
		for rec: Dictionary in sorted_recs:
			var pts := int(rec.get("score", 0))
			var left_tag := " (Left)" if bool(rec.get("left", false)) else ""
			var sw_raw: Variant = rec.get("solved_words", [])
			var sw_arr: Array[String] = []
			if sw_raw is Array:
				for w: Variant in (sw_raw as Array):
					sw_arr.append(str(w))
			var solved_txt := ", ".join(sw_arr) if not sw_arr.is_empty() else "None"
			lines.append("%s%s: %d pts (Best 🔥%d) — %s (%d): %s" % [
				str(rec.get("name", "Player")),
				left_tag,
				pts,
				int(rec.get("best_streak", 0)),
				stat_verb,
				sw_arr.size(),
				solved_txt,
			])
		var winner_rec: Dictionary = final_players.get(best_pid, final_players.get(str(best_pid), {})) as Dictionary
		var winner_label := str(winner_rec.get("name", "Winner"))
		var reason := str(data.get("reason", ""))
		summary_title_label.text = "%s Wins! (%s)" % [winner_label, reason]
		final_score_label.text = "Your Final Score: %d pts" % score_val
		best_streak_label.text = "Your Best Streak: 🔥 %d" % best_streak_val
		accuracy_label.text = top_mod.format_mp_accuracy(solved_cnt, maxi(1, history.size()), my_sw_count, multi_words)
		mp_standings_label.text = "Standings:\n" + "\n".join(lines)
		mp_standings_label.show()
		rewards_label.hide()
		play_again_button.visible = MatchSession.is_authority_host()
	else:
		summary_title_label.text = "Endless Run Complete!" if is_endless else "Session Complete!"
		final_score_label.text = "Final Score: %d pts" % score_val
		best_streak_label.text = "Best Streak: 🔥 %d" % best_streak_val
		accuracy_label.text = top_mod.format_solo_accuracy(solved_cnt, played_cnt, multi_words)
		var reward_parts: Array[String] = []
		if topic_used != "All" and topic_used != "Review Missed":
			var stars := int((_stats.get("topic_stars", {}) as Dictionary).get(topic_used, 0))
			if stars > 0:
				reward_parts.append("%s Stars: %s" % [topic_used, "⭐".repeat(stars)])
		for bid: String in unlocked:
			reward_parts.append("🏅 Unlocked: %s" % str(ProfileStore.BADGE_NAMES.get(bid, bid)))
		if reward_parts.is_empty():
			rewards_label.hide()
		else:
			rewards_label.text = "  •  ".join(reward_parts)
			rewards_label.show()
		mp_standings_label.hide()
		play_again_button.show()

	_populate_summary_words(history, settings_used, final_players)
	if open_screen:
		_show_screen(&"summary")


static func sort_summary_words(items: Array[Dictionary]) -> Array[Dictionary]:
	var sorted := items.duplicate(true)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_solved := bool(a.get("solved", false))
		var b_solved := bool(b.get("solved", false))
		if a_solved != b_solved:
			return not a_solved
		var len_a := str(a.get("word", "")).length()
		var len_b := str(b.get("word", "")).length()
		if len_a != len_b:
			return len_a < len_b
		return int(a.get("points", 0)) < int(b.get("points", 0))
	)
	return sorted


func _populate_summary_words(history: Array[Dictionary], settings_used: Dictionary = {}, final_players: Dictionary = {}) -> void:
	for child: Node in summary_words_vbox.get_children():
		child.queue_free()

	var top_gid := str(settings_used.get("game_type", _game_id))
	var top_mod := GameRegistry.get_module(top_gid)
	var preserve_order := top_mod.preserves_summary_order()
	var ordered: Array[Dictionary] = history.duplicate(true) if preserve_order else sort_summary_words(history)
	summary_words_title.visible = not ordered.is_empty()
	summary_words_vbox.visible = not ordered.is_empty()

	var multi_claim_counter := 0
	for i: int in range(ordered.size()):
		var item: Dictionary = ordered[i]
		var rgid := str(item.get("round_game_id", top_gid))
		var rmod := GameRegistry.get_module(rgid)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var header := Label.new()
		header.custom_minimum_size = Vector2(180, 0)
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var def_lbl := Label.new()
		def_lbl.custom_minimum_size = Vector2(180, 0)
		def_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		def_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var card_idx := i + 1
		if rmod.uses_multi_claim():
			multi_claim_counter += 1
			card_idx = multi_claim_counter
		var card_info := rmod.format_summary_card(item, card_idx, top_mod.is_medley(), final_players)
		header.add_theme_color_override("font_color", card_info.get("header_color", Color(0.55, 0.96, 0.68)) as Color)
		header.text = str(card_info.get("header", ""))
		def_lbl.add_theme_color_override("font_color", card_info.get("body_color", GameUITheme.COL_TEXT_MUTED) as Color)
		def_lbl.text = str(card_info.get("body", ""))

		vb.add_child(header)
		vb.add_child(def_lbl)
		summary_words_vbox.add_child(card)


func _commit_session_summary(session_score: int, session_streak: int, solved_count: int, total_count: int, topic_filter: String, solved_boss: bool, solved_cefrs: Array[String]) -> Array[String]:
	var unlocked := Platform.profile.record_session_summary(session_score, session_streak, solved_count, total_count, topic_filter, solved_boss, solved_cefrs)
	Platform.sync_progress_to_gpgs()
	_stats = Platform.profile.load_stats()
	relay_url_edit.text = Platform.profile.get_saved_relay_url()
	_refresh_best_stats_label()
	return unlocked


func _refresh_best_stats_label() -> void:
	var mastered := Platform.profile.get_mastered_count()
	best_stats_label.text = "Best: %d pts | 🔥 %d | ⭐ %d" % [int(_stats.get("best_score", 0)), int(_stats.get("best_streak", 0)), mastered]


func _refresh_hud_counters() -> void:
	streak_label.text = "🔥 %d" % MatchSession.get_local_streak()
	score_label.text = "Score: %d" % MatchSession.get_local_score()


func _update_timer_ui() -> void:
	timer_bar.max_value = maxf(1.0, _total_time)
	timer_bar.value = _time_left
	timer_label.text = "%.1fs" % _time_left


func _update_quit_button_state() -> void:
	if not MatchSession.is_mp_active and _is_endless_mode:
		quit_match_button.text = "🏁 Finish"
		quit_match_button.disabled = false
		return
	quit_match_button.text = "✖ Quit"
	var timer_running := _round_active and _time_left > 0.0 and not _is_mp_reconnecting
	quit_match_button.disabled = timer_running


func _on_quit_match_pressed() -> void:
	if quit_match_button.disabled:
		return
	if not MatchSession.is_mp_active and _is_endless_mode:
		confirm_title_label.text = "Finish Endless Run?"
		confirm_body_label.text = "End your Endless run and save your score to Summary?"
		confirm_quit_btn.text = "Finish & Summary"
	else:
		confirm_title_label.text = "Quit Match?"
		confirm_body_label.text = "Return to Setup? Current match progress will be lost."
		confirm_quit_btn.text = "Quit to Setup"
	quit_confirm_overlay.show()
	_modal_focus.push(&"quit_confirm", cancel_quit_btn, quit_match_button)


func _on_cancel_quit_pressed() -> void:
	quit_confirm_overlay.hide()
	_modal_focus.pop(&"quit_confirm", quit_match_button)


func _on_confirm_quit_pressed() -> void:
	quit_confirm_overlay.hide()
	_modal_focus.pop(&"quit_confirm")
	_lockout_left = 0.0
	if MatchSession.is_solo_active() and _is_endless_mode:
		_round_active = false
		MatchSession.finish_solo_match("Endless Run Complete!")
		return
	_round_active = false
	_is_endless_mode = false
	MatchSession.leave_room()
	set_play_mode(PlayMode.SOLO)
	_show_screen(&"setup")


func _on_help_pressed(source_btn: Button = null, game_id_override: String = "") -> void:
	_modal_focus.push(&"help", how_to_play_panel.close_btn, source_btn)
	var guide_id := game_id_override if not game_id_override.is_empty() else _game_id
	how_to_play_panel.call("open_guide", guide_id)


func _on_help_closed() -> void:
	var restore := _modal_focus.pop(&"help", null, false)
	if _modal_focus.is_locked():
		return
	if game_view.visible and _round_active and is_instance_valid(_active_board):
		_active_board.focus_initial_control()
		return
	if restore != null and is_instance_valid(restore) and restore.is_visible_in_tree():
		restore.grab_focus()
	elif hub_view != null and hub_view.visible:
		var first_hub := _hub_play_buttons.get("anagram") as Button
		if first_hub != null and is_instance_valid(first_hub):
			first_hub.grab_focus()
	elif setup_view.visible and is_instance_valid(setup_help_btn):
		setup_help_btn.grab_focus()
	elif game_view.visible and is_instance_valid(game_help_btn):
		game_help_btn.grab_focus()


func _on_word_book_pressed() -> void:
	word_book_panel.call("open_book", _word_bank)
	_modal_focus.push(&"word_book", word_book_panel.close_btn, word_book_btn)


func _on_settings_pressed() -> void:
	settings_panel.call("open_with_settings", Platform.profile.get_settings())
	_modal_focus.push(&"settings", settings_panel.close_btn, settings_btn)


func _on_modal_closed(modal_id: StringName, restore_btn: Button) -> void:
	_modal_focus.pop(modal_id, restore_btn)


func _on_sound_toggled(sound_on: bool) -> void:
	Platform.set_sound_muted(not sound_on)
	sound_toggle_btn.text = "🔊 Sound ON" if sound_on else "🔇 Muted"


func _play_sfx(sfx_name: StringName, pitch_jitter: float = 0.0) -> void:
	if sfx_player == null or not _sfx_streams.has(sfx_name):
		return
	sfx_player.stream = _sfx_streams[sfx_name] as AudioStream
	sfx_player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	sfx_player.play()


func _on_audio_pressed() -> void:
	Platform.play_pronunciation(
		str(_current_entry.get("word", "")),
		str(_current_entry.get("ipa", "")),
		str(_current_entry.get("audio_path", ""))
	)


func _on_pronunciation_requested(_word_text: String, _ipa: String, audio_path: String, mode: String) -> void:
	if mode == "stream" and ResourceLoader.exists(audio_path):
		voice_player.stream = load(audio_path) as AudioStream
		voice_player.play()
	elif mode != "tts":
		if voice_player != null and _sfx_streams.has(&"voice_cue"):
			voice_player.stream = _sfx_streams[&"voice_cue"] as AudioStream
			voice_player.play()


func _on_play_again_pressed() -> void:
	if MatchSession.is_mp_active:
		if MatchSession.is_authority_host():
			_last_rematch_notice = ""
			_rematch_cancelled_exit = false
			rematch_notice_title.text = "Inviting Players..."
			rematch_notice_body.text = "Asking connected players to play again..."
			rematch_notice_ok_btn.hide()
			rematch_notice_overlay.show()
			_modal_focus.push(&"rematch_notice", null, play_again_button)
			MatchSession.request_rematch(gather_settings())
		else:
			_show_screen(&"setup")
	else:
		_start_solo_session()


func _on_mp_rematch_requested(host_name: String, inv_settings: Dictionary) -> void:
	if _remediation_overlay != null and _remediation_overlay.visible:
		_queued_rematch_invite = {"host_name": host_name, "settings": inv_settings.duplicate(true)}
		return
	rematch_invite_body.text = "%s wants to play again!\nRules: %s" % [host_name, MatchSession.format_settings_summary(inv_settings)]
	rematch_confirm_overlay.show()
	var fallback_btn: Control = play_again_button if play_again_button.visible else change_filters_button
	_modal_focus.push(&"rematch_confirm", accept_rematch_btn, fallback_btn)


func _on_accept_rematch_pressed() -> void:
	rematch_confirm_overlay.hide()
	_modal_focus.pop(&"rematch_confirm")
	summary_title_label.text = "Accepted! Waiting for Host to start..."
	play_again_button.hide()
	MatchSession.respond_rematch(true)


func _on_decline_rematch_pressed() -> void:
	rematch_confirm_overlay.hide()
	_modal_focus.pop(&"rematch_confirm")
	_pending_decline_exit = true
	MatchSession.respond_rematch(false)
	if not is_inside_tree():
		return
	if _decline_exit_timer == null:
		_decline_exit_timer = Timer.new()
		_decline_exit_timer.one_shot = true
		_decline_exit_timer.wait_time = 0.35
		_decline_exit_timer.timeout.connect(_on_decline_exit_timer_timeout)
		add_child(_decline_exit_timer)
	_decline_exit_timer.start()


func _on_decline_exit_timer_timeout() -> void:
	if _pending_decline_exit and is_inside_tree():
		_pending_decline_exit = false
		if MatchSession.is_mp_active:
			MatchSession.leave_room()
		_on_mp_session_aborted("You exited the multiplayer rematch.")


func _on_mp_rematch_status_updated(status_text: String) -> void:
	if rematch_notice_overlay.visible:
		rematch_notice_body.text = status_text


func _on_mp_rematch_declined_notice(decliner_names: PackedStringArray, remaining_count: int) -> void:
	if remaining_count > 0:
		_last_rematch_notice = "%s exited — starting with %d remaining player(s)." % [", ".join(decliner_names), remaining_count]
	else:
		_last_rematch_notice = "%s declined to play again." % ", ".join(decliner_names)


func _on_mp_rematch_ready(settings: Dictionary) -> void:
	rematch_notice_overlay.hide()
	_modal_focus.pop(&"rematch_notice")
	var queue := build_queue_for_settings(settings, int(settings.get("session_length", 5)), false, 0)
	MatchSession.start_match(queue, settings)


func _on_mp_rematch_cancelled(reason: String) -> void:
	_rematch_cancelled_exit = true
	rematch_notice_title.text = "Rematch Ended"
	rematch_notice_body.text = reason
	rematch_notice_ok_btn.show()
	rematch_notice_overlay.show()
	_modal_focus.push(&"rematch_notice", rematch_notice_ok_btn, play_again_button)


func _on_rematch_notice_ok_pressed() -> void:
	rematch_notice_overlay.hide()
	if _rematch_cancelled_exit:
		_modal_focus.pop(&"rematch_notice", null, false)
		_rematch_cancelled_exit = false
		var reason := rematch_notice_body.text
		if MatchSession.is_mp_active:
			MatchSession.leave_room()
		set_play_mode(PlayMode.SOLO)
		lobby_status_label.text = reason
		_show_screen(&"setup")
		return
	_modal_focus.pop(&"rematch_notice")


func _on_change_filters_pressed() -> void:
	if MatchSession.is_mp_active:
		MatchSession.leave_room()
		set_play_mode(PlayMode.SOLO)
	_show_screen(&"setup")


# --- Unified Session Event Handlers (Solo + Multiplayer) ---

func _on_session_round_started(round_idx: int, total_rounds: int, word_entry: Dictionary, scrambled: Array, is_boss: bool, settings: Dictionary) -> void:
	var is_mp := MatchSession.is_mp_active
	if is_mp:
		_is_endless_mode = false
	else:
		_is_endless_mode = (int(settings.get("session_length", 5)) == ENDLESS_SESSION_LENGTH) or bool(word_entry.get("is_survival", false))
	if round_idx == 0:
		_is_mp_reconnecting = false
		_queued_rematch_invite.clear()
		if is_instance_valid(_remediation_overlay):
			_remediation_overlay.hide()
		_clear_summary_cards()
	_show_screen(&"game")
	if is_mp:
		mp_score_strip.show()
		_refresh_mp_strip()
	else:
		mp_score_strip.hide()
	_begin_turn_ui(round_idx, total_rounds, word_entry, scrambled, is_boss, settings)
	if is_mp and round_idx == 0 and not _last_rematch_notice.is_empty():
		status_banner_label.text = _last_rematch_notice
		status_banner_label.show()
		_last_rematch_notice = ""


func _on_session_timer_synced(time_left: float, total_time: float) -> void:
	_total_time = total_time
	_time_left = time_left
	_update_timer_ui()
	_update_quit_button_state()


func _on_session_auto_assist(slot_index: int, letter: String) -> void:
	if not _round_active:
		return
	if is_instance_valid(_active_board):
		_active_board.on_server_event({"kind": "auto_assist", "slot_index": slot_index, "letter": letter})
	_update_hint_button_state()
	_play_sfx(&"hint", 0.02)


func _on_session_manual_hint_revealed(slot_index: int, letter: String) -> void:
	if not _round_active:
		return
	Platform.trigger_haptic(&"tap")
	_play_sfx(&"hint", 0.02)
	if is_instance_valid(_active_board):
		_active_board.on_server_event({"kind": "manual_hint", "slot_index": slot_index, "letter": letter})
		if not _has_open_modal():
			_active_board.focus_typing_control()
	_update_hint_button_state()


func _on_session_player_penalized(peer_id: int, _attempts_or_hearts: int, lockout_sec: float) -> void:
	var my_id := MatchSession.get_local_peer_id()
	if peer_id == my_id:
		_refresh_hud_counters()
		Platform.trigger_haptic(&"error")
		_play_sfx(&"wrong")
		var pen_ev := MatchSession.get_last_penalty_event()
		if is_instance_valid(_active_board):
			_active_board.on_penalty(pen_ev)
		if bool(pen_ev.get("track_personal_miss", false)) or bool(pen_ev.get("remediate_solo", false)) or bool(pen_ev.get("eliminated", false)):
			_round_had_miss = true
		if bool(pen_ev.get("remediate_solo", false)):
			MatchSession.set_solo_paused(true)
			if is_instance_valid(_remediation_overlay):
				_remediation_overlay.show_single_remediation(_current_entry, str(pen_ev.get("wrong_choice", "")), SOLO_REMEDIATION_COOLDOWN_SEC)
				_modal_focus.push(&"remediation", _remediation_overlay.get_action_button())
			_update_hint_button_state()
			return
		if bool(pen_ev.get("eliminated", false)):
			_lockout_left = lockout_sec if lockout_sec > 0.0 else LOCKOUT_SECONDS
			var elim_msg := str(pen_ev.get("banner_msg", ""))
			if not elim_msg.is_empty():
				status_banner_label.text = elim_msg
				status_banner_label.show()
			return

		_lockout_left = lockout_sec if lockout_sec > 0.0 else LOCKOUT_SECONDS
		check_button.disabled = true
		var mod := _get_current_module()
		if mod.clears_input_on_penalty() and is_instance_valid(_active_board):
			_active_board.clear_input()
		var custom_banner := str(pen_ev.get("banner_msg", ""))
		if not custom_banner.is_empty():
			status_banner_label.text = custom_banner
		else:
			var reason_txt := MatchSession.get_last_penalty_reason()
			if reason_txt.is_empty():
				reason_txt = "Wrong!"
			status_banner_label.text = "%s Wait %.1fs..." % [reason_txt, _lockout_left]
		status_banner_label.show()
		if is_instance_valid(_active_board) and not _has_open_modal():
			_active_board.focus_typing_control()
	if MatchSession.is_mp_active:
		_refresh_mp_strip()


func _on_solo_remediation_dismissed() -> void:
	if _modal_focus != null:
		_modal_focus.pop(&"remediation", null, false)
	if not _round_active:
		return
	MatchSession.set_solo_paused(false)
	_update_hint_button_state()
	if is_instance_valid(_active_board) and not _has_open_modal():
		_active_board.focus_initial_control()
	status_banner_label.text = "Attempt 2 of 2 — try the natural partner now!"
	status_banner_label.show()


func _on_session_game_event_received(event: Dictionary) -> void:
	if is_instance_valid(_active_board):
		_active_board.on_server_event(event)
	if bool(event.get("suppress_generic_banner", false)):
		if MatchSession.is_mp_active:
			_refresh_mp_strip()
		_refresh_hud_counters()
		return
	if bool(event.get("accepted", false)):
		if MatchSession.is_mp_active:
			_refresh_mp_strip()
		if int(event.get("owner_id", 0)) == MatchSession.get_local_peer_id():
			_refresh_hud_counters()
			Platform.trigger_haptic(&"success")
			_play_sfx(&"hint", 0.05)
			var prefix := "✔ You claimed" if MatchSession.is_mp_active else "✔ Claimed"
			status_banner_label.text = "%s %s (+%d pts)!" % [prefix, str(event.get("word", "")), int(event.get("points", 0))]
			status_banner_label.show()
	elif event.has("peer_id") and int(event.get("peer_id", 0)) == MatchSession.get_local_peer_id():
		Platform.trigger_haptic(&"error")
		_play_sfx(&"wrong")
		status_banner_label.text = str(event.get("banner_msg", event.get("reason", "Invalid claim!")))
		status_banner_label.show()


func _on_session_round_finished(winner_id: int, winner_name: String, points_awarded: int, reason: String, _scores: Dictionary, _streaks: Dictionary, _hearts: Dictionary, word_entry: Dictionary) -> void:
	_round_active = false
	var is_mp := MatchSession.is_mp_active
	var my_id := MatchSession.get_local_peer_id()
	var i_won := (winner_id == my_id)
	if is_instance_valid(_active_board):
		_active_board.on_round_finished(i_won, word_entry)
	Platform.profile.record_word_result(str(word_entry.get("id", "")), i_won and not _round_had_miss)
	if i_won:
		Platform.trigger_haptic(&"success")
		_play_fireworks()

	_refresh_hud_counters()
	if is_mp:
		_refresh_mp_strip()
	_update_quit_button_state()

	var rmod := _get_current_module({}, word_entry)
	var hist := MatchSession.get_round_history()
	var last_hist: Dictionary = hist[hist.size() - 1] if not hist.is_empty() else {}
	var my_board_words: Array = last_hist.get("board_words", []) as Array
	var my_board_pts := int(last_hist.get("board_points", 0))
	var headline := ""
	if is_mp:
		if winner_id == my_id:
			headline = "You finished first! +%d pts" % points_awarded
		elif winner_id > 0:
			headline = "%s won the round! (+%d pts)" % [winner_name, points_awarded]
		elif reason == "timeout":
			headline = "Time's Up! (0 pts)"
		else:
			headline = "Round Ended (%s)" % reason
	else:
		if reason == "skipped":
			headline = "Word Skipped"
		elif rmod.uses_multi_claim():
			headline = "Sprint Complete! (%d word%s • +%d pts)" % [my_board_words.size(), "" if my_board_words.size() == 1 else "s", my_board_pts]
		elif i_won and reason == "solved":
			headline = "Correct! +%d pts" % points_awarded
		elif i_won:
			headline = "%s +%d pts" % [reason, points_awarded]
		else:
			headline = "Time's Up!"
	_show_turn_feedback(headline, word_entry, is_mp, i_won)


func _on_session_match_ended(scores: Dictionary, streaks: Dictionary, _final_hearts: Dictionary, final_players: Dictionary, reason: String) -> void:
	_round_active = false
	var is_mp := MatchSession.is_mp_active
	var my_id := MatchSession.get_local_peer_id()
	var summary := MatchSession.get_session_summary()
	summary["is_mp"] = is_mp
	summary["score"] = int(scores.get(my_id, summary.get("score", 0)))
	summary["best_streak"] = maxi(int(summary.get("best_streak", 0)), int(streaks.get(my_id, 0)))
	summary["players"] = final_players.duplicate(true)
	summary["reason"] = reason
	summary["commit_profile"] = true
	var top_mod := GameRegistry.get_module(str(_active_settings.get("game_type", "anagram")))
	var raw_missed := MatchSession.get_local_personal_missed()
	var personal_missed := top_mod.prepare_post_match_remediation(raw_missed) if not raw_missed.is_empty() else ([] as Array[Dictionary])
	if not is_mp:
		var solo_cd := top_mod.get_post_match_remediation_cooldown()
		if solo_cd > 0.0 and not personal_missed.is_empty() and is_instance_valid(_remediation_overlay):
			show_summary(summary, false)
			_remediation_overlay.show_post_match_queue(personal_missed, solo_cd)
			_modal_focus.push(&"post_match_remediation", _remediation_overlay.get_action_button())
			return
		show_summary(summary, true)
		return
	if not personal_missed.is_empty() and is_instance_valid(_remediation_overlay):
		var mod_cd := top_mod.get_post_match_remediation_cooldown()
		var cd := mod_cd if mod_cd > 0.0 else MP_POST_MATCH_REMEDIATION_COOLDOWN_SEC
		show_summary(summary, false)
		_remediation_overlay.show_post_match_queue(personal_missed, cd)
		_modal_focus.push(&"post_match_remediation", _remediation_overlay.get_action_button())
		return
	show_summary(summary, true)


func _on_mp_remediation_queue_finished() -> void:
	if _modal_focus != null:
		_modal_focus.pop(&"post_match_remediation", null, false)
	MatchSession.clear_local_personal_missed()
	_show_screen(&"summary")
	if not _queued_rematch_invite.is_empty():
		var inv := _queued_rematch_invite.duplicate(true)
		_queued_rematch_invite.clear()
		_on_mp_rematch_requested(str(inv.get("host_name", "Host")), inv.get("settings", {}) as Dictionary)


func _on_mp_session_aborted(reason: String) -> void:
	_pending_decline_exit = false
	_rematch_cancelled_exit = false
	_is_mp_reconnecting = false
	_showing_conn_banner = false
	_clear_fireworks()
	rematch_confirm_overlay.hide()
	rematch_notice_overlay.hide()
	quit_confirm_overlay.hide()
	if is_instance_valid(how_to_play_panel):
		how_to_play_panel.hide()
	if is_instance_valid(settings_panel):
		settings_panel.hide()
	if is_instance_valid(word_book_panel):
		word_book_panel.hide()
	if is_instance_valid(_remediation_overlay):
		_remediation_overlay.hide()
	MatchSession.clear_local_personal_missed()
	_queued_rematch_invite.clear()
	if _modal_focus != null:
		_modal_focus.clear_all()
	_round_active = false
	set_play_mode(PlayMode.SOLO)
	lobby_status_label.text = reason
	_show_screen(&"setup")


func _on_mp_connection_health_changed(is_weak: bool, is_reconnecting: bool, message: String) -> void:
	_is_mp_reconnecting = is_reconnecting
	_update_quit_button_state()
	if message.is_empty() and not is_weak and not is_reconnecting:
		if _showing_conn_banner and is_instance_valid(status_banner_label):
			status_banner_label.hide()
			_showing_conn_banner = false
		return
	if is_instance_valid(status_banner_label) and not message.is_empty():
		status_banner_label.text = ("⚠️ " + message) if (is_weak or is_reconnecting) else message
		status_banner_label.show()
		_showing_conn_banner = true


func _refresh_mp_strip() -> void:
	var parts: Array[String] = []
	for pid: Variant in MatchSession.players.keys():
		var rec: Dictionary = MatchSession.players[pid]
		var reconn_tag := " (Reconnecting...)" if bool(rec.get("reconnecting", false)) else ""
		parts.append("%s%s: %d (🔥%d)" % [str(rec.get("name", "P")), reconn_tag, int(rec.get("score", 0)), int(rec.get("streak", 0))])
	mp_score_strip.text = "Standings: " + "  |  ".join(parts)


func _clear_summary_cards() -> void:
	if is_instance_valid(summary_words_vbox):
		for child: Node in summary_words_vbox.get_children():
			child.queue_free()


func _clear_fireworks() -> void:
	_firework_gen += 1
	if is_instance_valid(fireworks_layer):
		for child: Node in fireworks_layer.get_children():
			child.queue_free()


func _play_fireworks() -> void:
	_play_sfx(&"win_fanfare")
	if _reduce_motion or not is_inside_tree() or fireworks_layer == null:
		return

	var vp_size := fireworks_layer.size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = get_viewport_rect().size
	var burst_colors: Array[Color] = [
		Color(1.0, 0.85, 0.20),
		Color(1.0, 0.36, 0.64),
		Color(0.32, 0.92, 1.0),
	]
	var origins: Array[Vector2] = [
		Vector2(vp_size.x * 0.25, vp_size.y * 0.28),
		Vector2(vp_size.x * 0.50, vp_size.y * 0.20),
		Vector2(vp_size.x * 0.75, vp_size.y * 0.30),
	]
	var my_gen := _firework_gen
	for i: int in range(origins.size()):
		var delay := float(i) * 0.14
		var pos := origins[i]
		var col := burst_colors[i]
		if delay <= 0.0:
			_spawn_firework_burst(pos, col)
		else:
			var delay_timer := Timer.new()
			delay_timer.one_shot = true
			delay_timer.wait_time = delay
			delay_timer.autostart = true
			fireworks_layer.add_child(delay_timer)
			var t_ref: WeakRef = weakref(delay_timer)
			delay_timer.timeout.connect(func() -> void:
				var dt: Variant = t_ref.get_ref()
				if dt is Node and is_instance_valid(dt):
					(dt as Node).queue_free()
				if is_inside_tree() and _firework_gen == my_gen:
					_spawn_firework_burst(pos, col)
			)


func _spawn_firework_burst(pos: Vector2, base_color: Color) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.94
	p.amount = 44
	p.lifetime = 1.05
	p.spread = 180.0
	p.direction = Vector2.UP
	p.initial_velocity_min = 160.0
	p.initial_velocity_max = 380.0
	p.gravity = Vector2(0.0, 260.0)
	p.damping_min = 40.0
	p.damping_max = 80.0
	p.scale_amount_min = 6.0
	p.scale_amount_max = 12.0

	var grad := Gradient.new()
	grad.set_color(0, base_color.lightened(0.3))
	grad.add_point(0.55, base_color)
	grad.set_color(grad.get_point_count() - 1, Color(base_color.r, base_color.g, base_color.b, 0.0))
	p.color_ramp = grad

	fireworks_layer.add_child(p)
	p.emitting = true
	_play_sfx(&"firework_pop", 0.12)
	var cleanup_timer := Timer.new()
	cleanup_timer.one_shot = true
	cleanup_timer.wait_time = 1.4
	cleanup_timer.autostart = true
	p.add_child(cleanup_timer)
	var p_ref: WeakRef = weakref(p)
	cleanup_timer.timeout.connect(func() -> void:
		var node_ref: Variant = p_ref.get_ref()
		if node_ref is Node and is_instance_valid(node_ref):
			(node_ref as Node).queue_free()
	)
