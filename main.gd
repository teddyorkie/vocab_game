extends Control
## Main game controller for Solo & Multiplayer ESL Anagram & Trivia prototype.

const WORDS_PATH := "res://data/words.json"
const WORD_FORMATION_PATH := "res://data/word_formation.json"
const COLLOCATIONS_PATH := "res://data/collocations.json"
const BASE_SAFE_MARGIN := 20
const LOCKOUT_SECONDS := 2.0
const SOLO_REMEDIATION_COOLDOWN_SEC := 3.0
const MP_POST_MATCH_REMEDIATION_COOLDOWN_SEC := 10.0
const ENDLESS_SESSION_LENGTH := 0
const ENDLESS_BATCH_SIZE := 15
const DEFAULT_FONT_SCALE := 1.18
const MOBILE_FONT_SCALE := 1.35
const DESKTOP_LARGE_FONT_SCALE := 1.42
const MOBILE_LARGE_FONT_SCALE := 1.55
const ANAGRAM_CEFR_ITEMS: Array[String] = ["All", "A1", "A2", "B1", "B2", "C1", "C2"]
const WF_CEFR_ITEMS: Array[String] = ["All", "B1", "B2", "C1", "C2"]
const COLLOCATIONS_CEFR_ITEMS: Array[String] = ["All", "A2", "B1", "B2", "C1"]
const CEFR_ORDER: Array[String] = ["A1", "A2", "B1", "B2", "C1", "C2"]

enum PlayMode { SOLO, HOST_MP, JOIN_MP }
enum GameType { ANAGRAM, WORD_FORMATION, MATH_FORGE, PATTERN_SPARK, GRID_HUNT, COLLOCATIONS, FAMILY_MEDLEY }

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
@onready var clue_split: GridContainer = %ClueSplit
@onready var meta_label: Label = %MetaLabel
@onready var definition_label: Label = %DefinitionLabel
@onready var sentence_clue_rich: RichTextLabel = %SentenceClueRich
@onready var secondary_clue_label: Label = %SecondaryClueLabel
@onready var hint_row: HBoxContainer = %HintRow
@onready var hint_letters_flow: HFlowContainer = %HintLettersFlow
@onready var answer_slots_flow: HFlowContainer = %AnswerSlotsFlow
@onready var clear_button: Button = %ClearButton
@onready var tile_bank_frame: Control = %TileBankFrame
@onready var tile_bank_flow: HFlowContainer = %TileBankFlow
@onready var word_forge_box: Control = %WordForgeBox
@onready var stem_badge_label: Label = %StemBadgeLabel
@onready var word_forge_hint_label: Label = %WordForgeHintLabel
@onready var word_forge_input: LineEdit = %WordForgeInput
@onready var mini_game_mount: VBoxContainer = %MiniGameMount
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

var _word_bank: Array[Dictionary] = []
var _word_formation_bank: Array[Dictionary] = []
var _collocations_bank: Array[Dictionary] = []
var _play_mode: PlayMode = PlayMode.SOLO
var _game_type: GameType = GameType.ANAGRAM
var _stats: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _tile_styles: Array[StyleBoxFlat] = []
var _tile_hover_styles: Array[StyleBoxFlat] = []
var _slot_style: StyleBoxFlat
var _slot_hover_style: StyleBoxFlat

# Active session state (Solo + Shared Turn UI)
var _session_words: Array[Dictionary] = []
var _active_settings: Dictionary = {}
var _current_word_idx := 0
var _score := 0
var _streak := 0
var _best_streak := 0
var _is_endless_mode := false
var _solved_count := 0
var _solved_boss := false
var _solved_cefrs: Array[String] = []
var _session_history: Array[Dictionary] = []
var _reduce_motion := false
var _tile_min_size := Vector2(64, 64)
var _tile_font_size := 28
var _base_font_sizes: Dictionary = {}
var _last_font_scale := 0.0

# Active round state
var _round_active := false
var _is_boss_round := false
var _current_entry: Dictionary = {}
var _target_word := ""
var _slots: Array[Dictionary] = []  # { "letter": String, "locked": bool, "tile_idx": int, "btn": Button }
var _tiles: Array[Dictionary] = []  # { "letter": String, "used": bool, "btn": Button }
var _time_left := 20.0
var _total_time := 20.0
var _auto_assist_elapsed := 0.0
var _auto_assist_interval := 0.0
var _auto_assist_remaining := 0
var _revealed_positions: Array[bool] = []
var _hint_letter_cells: Array[Control] = []
var _hint_anim_shown := false
var _semi_cursor := -1
var _manual_hints_used := 0
var _auto_hints_used := 0
var _wf_hint_tier := 0
var _lockout_left := 0.0
var _syncing_settings_ui := false
var _last_queried_code := ""
var _selected_cefrs: Array[String] = ["All"]
var _selected_topics: Array[String] = ["All"]
var _cefr_items: Array[String] = ["All", "A1", "A2", "B1", "B2", "C1", "C2"]
var _topic_items: Array[String] = []
var _recent_word_ids: Array[String] = []
var _safe_area_margins: Dictionary = {"left": 0, "top": 0, "right": 0, "bottom": 0}
var _virtual_keyboard_override_px := -1
var _last_kb_bottom_px := -1
var _help_return_btn: Button
var _relay_available := false
var _rematch_cancelled_exit := false
var _pending_decline_exit := false
var _last_rematch_notice := ""
var _pending_setup_pgs_feedback := false
var _hub_play_buttons: Dictionary = {}
var _active_board: ArcadeBoardBase = null
var _active_board_game_id := ""
var _solo_timer_paused := false
var _solo_best_attempt := ""
var _solo_claimed_words: Dictionary = {}
var _solo_grid_board_words: Array[String] = []
var _solo_grid_board_pts := 0
var _solo_grid_total_words := 0
var _firework_gen := 0
var _feedback_tween: Tween
var _is_mp_reconnecting := false
var _showing_conn_banner := false
var _remediation_overlay: RemediationOverlay
var _solo_attempts_left := 2
var _solo_round_had_miss := false
var _mp_pending_choice := ""
var _mp_round_missed_choice := ""
var _mp_personal_missed: Array[Dictionary] = []
var _mp_post_match_pending_summary: Dictionary = {}
var _queued_rematch_invite: Dictionary = {}


func _ready() -> void:
	randomize()
	_apply_accessibility_settings(Platform.get_settings())
	_sfx_streams = SoundBank.build_all()
	if music_player != null and _sfx_streams.has(&"chill_bgm"):
		music_player.stream = _sfx_streams[&"chill_bgm"] as AudioStream
	for i: int in range(GameUITheme.TILE_PALETTE.size()):
		_tile_styles.append(GameUITheme.make_letter_tile_style(i))
		_tile_hover_styles.append(GameUITheme.make_letter_tile_hover_style(i))
	_slot_style = GameUITheme.make_answer_slot_style()
	_slot_hover_style = GameUITheme.make_answer_slot_hover_style()
	start_button.add_theme_stylebox_override("normal", GameUITheme.make_primary_button_style())
	check_button.add_theme_stylebox_override("normal", GameUITheme.make_primary_button_style())
	hint_button.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
	skip_button.add_theme_stylebox_override("normal", GameUITheme.make_skip_button_style())
	play_again_button.add_theme_stylebox_override("normal", GameUITheme.make_primary_button_style())
	boss_badge.add_theme_stylebox_override("normal", GameUITheme.make_boss_badge_style())
	setup_help_btn.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
	game_help_btn.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
	hub_join_btn.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
	word_forge_input.add_theme_stylebox_override("normal", GameUITheme.make_word_forge_input_style(false))
	word_forge_input.add_theme_stylebox_override("focus", GameUITheme.make_word_forge_input_style(true))
	word_forge_input.add_theme_color_override("caret_color", Color(1.0, 0.90, 0.25))
	word_forge_input.add_theme_constant_override("caret_width", 4)
	word_forge_input.caret_blink = true
	word_forge_input.caret_blink_interval = 0.55
	word_forge_input.caret_force_displayed = true
	room_preview_label.add_theme_color_override("font_color", Color(0.99, 0.89, 0.44))

	_load_word_bank()
	_remediation_overlay = RemediationOverlay.new()
	add_child(_remediation_overlay)
	_remediation_overlay.remediation_dismissed.connect(_on_solo_remediation_dismissed)
	_remediation_overlay.queue_finished.connect(_on_mp_remediation_queue_finished)
	_build_game_select_hub()
	_populate_setup_options()
	_connect_ui_signals()
	_connect_platform_and_network()

	_stats = Platform.load_stats()
	player_name_edit.text = Platform.get_saved_player_name()
	relay_url_edit.text = Platform.get_saved_relay_url()
	_refresh_best_stats_label()
	_apply_safe_area_margins(Platform.get_safe_area_margins())
	_set_play_mode(PlayMode.SOLO)
	_show_screen(&"hub")
	_handle_cli_args()


func _apply_accessibility_settings(s: Dictionary) -> void:
	_reduce_motion = bool(s.get("reduce_motion", false))
	var scale_val := _get_effective_font_scale(bool(s.get("large_text", false)))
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
		get_node_or_null("%HintPrefixLabel") as Control,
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

	if is_instance_valid(word_forge_input):
		var wf_h := 88 if scale_val >= 1.50 else (82 if scale_val >= 1.32 else 74)
		word_forge_input.custom_minimum_size = Vector2(280, wf_h)
		word_forge_input.add_theme_font_size_override("font_size", _tile_font_size)
	if is_instance_valid(sentence_clue_rich):
		var clue_sz := roundi(22.0 * ratio)
		sentence_clue_rich.add_theme_font_size_override("normal_font_size", clue_sz)
		sentence_clue_rich.add_theme_font_size_override("bold_font_size", clue_sz)

	for slot_item: Dictionary in _slots:
		var sbtn: Button = slot_item.get("btn") as Button
		if sbtn != null and is_instance_valid(sbtn):
			sbtn.custom_minimum_size = _tile_min_size
			sbtn.add_theme_font_size_override("font_size", _tile_font_size)
	for tile_item: Dictionary in _tiles:
		var tbtn: Button = tile_item.get("btn") as Button
		if tbtn != null and is_instance_valid(tbtn):
			tbtn.custom_minimum_size = _tile_min_size
			tbtn.add_theme_font_size_override("font_size", _tile_font_size)
	if is_instance_valid(_active_board):
		_active_board.apply_responsive_scale(scale_val, _tile_min_size, _tile_font_size)


func _process(delta: float) -> void:
	_poll_virtual_keyboard()
	if not _round_active:
		return
	if not MatchSession.is_mp_active and (how_to_play_panel.visible or quit_confirm_overlay.visible):
		return

	if _lockout_left > 0.0:
		_lockout_left = maxf(0.0, _lockout_left - delta)
		if _lockout_left <= 0.0:
			status_banner_label.hide()
			check_button.disabled = false
			_focus_word_forge_input()

	# In multiplayer, the server broadcasts authoritative time ticks and auto-assist events;
	# clients interpolate locally between 0.25s sync packets.
	if not MatchSession.is_mp_active and _solo_timer_paused:
		return
	_time_left = maxf(0.0, _time_left - delta)
	_update_timer_ui()
	_update_quit_button_state()

	if not MatchSession.is_mp_active:
		var cur_gid := _get_current_game_id()
		var auto_mode := str(_active_settings.get("auto_assist_mode", "random"))
		if cur_gid == "word_formation":
			if _total_time > 0.0:
				var frac_elapsed := (_total_time - _time_left) / _total_time
				if _wf_hint_tier < 1 and frac_elapsed >= 0.25:
					_trigger_solo_wf_auto_assist(1)
				elif _wf_hint_tier < 2 and frac_elapsed >= 0.50:
					_trigger_solo_wf_auto_assist(2)
				elif _wf_hint_tier < 3 and frac_elapsed >= 0.75:
					_trigger_solo_wf_auto_assist(3)
		elif cur_gid == "anagram" and auto_mode != "off" and _auto_assist_remaining > 0 and _auto_assist_interval > 0.0:
			_auto_assist_elapsed += delta
			if _auto_assist_elapsed >= _auto_assist_interval:
				_auto_assist_elapsed -= _auto_assist_interval
				_trigger_solo_auto_assist()
		if _time_left <= 0.0:
			_handle_solo_timeout()


func _handle_solo_timeout() -> void:
	var cur_gid := _get_current_game_id()
	if cur_gid == "grid_hunt":
		var cnt := _solo_claimed_words.size()
		_finish_solo_turn(cnt > 0, "Sprint Complete! (%d word%s • +%d pts)" % [cnt, "" if cnt == 1 else "s", _solo_grid_board_pts], _solo_grid_board_pts)
		return
	var closest := GameRegistry.resolve_timeout(cur_gid, _current_entry, {1: _solo_best_attempt}, _is_boss_round)
	if not closest.is_empty():
		var pts := int(closest["points"])
		_score += pts
		_solved_count += 1
		if _is_boss_round:
			_solved_boss = true
		Platform.trigger_haptic(&"success")
		_finish_solo_turn(true, "%s +%d pts" % [str(closest["reason"]), pts], pts)
		return
	_finish_solo_turn(false, "Time's Up!", 0)


func _unhandled_input(event: InputEvent) -> void:
	if not game_view.visible or not _round_active or quit_confirm_overlay.visible or how_to_play_panel.visible or word_book_panel.visible or settings_panel.visible or (_remediation_overlay != null and _remediation_overlay.visible):
		return
	if not (event is InputEventKey):
		return
	var key_ev := event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	if _is_mini_game_active():
		if is_instance_valid(_active_board) and _active_board.handle_key_input(key_ev):
			var mg_vp := get_viewport()
			if mg_vp != null:
				mg_vp.set_input_as_handled()
			return
		if key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER:
			_on_check_pressed()
			var mg_enter_vp := get_viewport()
			if mg_enter_vp != null:
				mg_enter_vp.set_input_as_handled()
		return

	if _is_word_formation_active():
		if key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER:
			_on_check_pressed()
			var wf_vp := get_viewport()
			if wf_vp != null:
				wf_vp.set_input_as_handled()
		return

	if key_ev.keycode == KEY_BACKSPACE or key_ev.keycode == KEY_DELETE:
		_clear_tile_focus()
		if _remove_last_filled_slot():
			Platform.trigger_haptic(&"tap")
			_play_sfx(&"undo", 0.04)
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		return

	if key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER:
		_on_check_pressed()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		return

	var uc := key_ev.unicode
	if (uc >= 65 and uc <= 90) or (uc >= 97 and uc <= 122):
		_clear_tile_focus()
		var ch := String.chr(uc).to_upper()
		var t_idx := _find_unused_tile_for(ch)
		if t_idx != -1:
			_on_tile_clicked(t_idx)
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _clear_tile_focus() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var owner_ctrl := vp.gui_get_focus_owner()
	if owner_ctrl != null and owner_ctrl.get_parent() == tile_bank_flow:
		owner_ctrl.release_focus()


func _remove_last_filled_slot() -> bool:
	for i: int in range(_slots.size() - 1, -1, -1):
		if not str(_slots[i]["letter"]).is_empty():
			_release_slot(i)
			return true
	return false


func _load_word_bank() -> void:
	_word_bank = load_words_from_file(WORDS_PATH)
	_word_formation_bank = load_word_formation_from_file(WORD_FORMATION_PATH)
	_collocations_bank = CollocationsLogic.load_from_file(COLLOCATIONS_PATH)


static func load_words_from_file(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		push_error("Missing word bank file: %s" % path)
		return result
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("Invalid JSON format in %s" % path)
		return result
	var raw_words: Variant = (parsed as Dictionary).get("words", [])
	if raw_words is Array:
		for item: Variant in raw_words:
			if item is Dictionary:
				result.append(item as Dictionary)
	return result


static func load_word_formation_from_file(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		push_error("Missing word formation file: %s" % path)
		return result
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("Invalid JSON format in %s" % path)
		return result
	var raw_items: Variant = (parsed as Dictionary).get("items", (parsed as Dictionary).get("words", []))
	if raw_items is Array:
		for item: Variant in raw_items:
			if item is Dictionary:
				result.append(item as Dictionary)
	return result


static func game_type_to_id(gt: GameType) -> String:
	match gt:
		GameType.WORD_FORMATION:
			return "word_formation"
		GameType.MATH_FORGE:
			return "math_forge"
		GameType.PATTERN_SPARK:
			return "pattern_spark"
		GameType.GRID_HUNT:
			return "grid_hunt"
		GameType.COLLOCATIONS:
			return "collocations"
		GameType.FAMILY_MEDLEY:
			return "family_medley"
	return "anagram"


static func game_type_from_id(id_str: String) -> GameType:
	match id_str:
		"word_formation":
			return GameType.WORD_FORMATION
		"math_forge":
			return GameType.MATH_FORGE
		"pattern_spark":
			return GameType.PATTERN_SPARK
		"grid_hunt":
			return GameType.GRID_HUNT
		"collocations":
			return GameType.COLLOCATIONS
		"family_medley":
			return GameType.FAMILY_MEDLEY
	return GameType.ANAGRAM


func _get_active_word_bank(gt: GameType = _game_type) -> Array[Dictionary]:
	return _word_formation_bank if gt == GameType.WORD_FORMATION else _word_bank


func _get_current_game_id(settings_override: Dictionary = {}, entry_override: Dictionary = {}) -> String:
	var src: Dictionary = settings_override if not settings_override.is_empty() else _active_settings
	var ent: Dictionary = entry_override if not entry_override.is_empty() else _current_entry
	if not src.is_empty():
		return GameRegistry.resolve_round_game_id(src, ent)
	return game_type_to_id(_game_type)


func _is_word_formation_active(settings_override: Dictionary = {}, entry_override: Dictionary = {}) -> bool:
	return _get_current_game_id(settings_override, entry_override) == "word_formation"


func _is_mini_game_active(settings_override: Dictionary = {}, entry_override: Dictionary = {}) -> bool:
	return not GameRegistry.is_word_game(_get_current_game_id(settings_override, entry_override))


static func _normalize_filter_list(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			var s := str(item).strip_edges()
			if s == "All":
				return ["All"]
			if not s.is_empty() and not out.has(s):
				out.append(s)
	else:
		var single := str(raw).strip_edges()
		if single.is_empty() or single == "All":
			return ["All"]
		if single.contains(","):
			for piece: String in single.split(","):
				var clean := piece.strip_edges()
				if not clean.is_empty() and not out.has(clean):
					out.append(clean)
		else:
			out.append(single)
	if out.is_empty():
		return ["All"]
	return out


static func _shuffle_with_rng(items: Array[Dictionary], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out := items.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


static func _prioritize_non_recent(items: Array[Dictionary], recent_ids: Array[String], rng: RandomNumberGenerator, preserve_order: bool = false) -> Array[Dictionary]:
	if recent_ids.is_empty():
		return items.duplicate() if preserve_order else _shuffle_with_rng(items, rng)
	var fresh: Array[Dictionary] = []
	var stale: Array[Dictionary] = []
	for entry: Dictionary in items:
		var wid := str(entry.get("id", ""))
		if not wid.is_empty() and recent_ids.has(wid):
			stale.append(entry)
		else:
			fresh.append(entry)
	if not preserve_order:
		fresh = _shuffle_with_rng(fresh, rng)
		stale = _shuffle_with_rng(stale, rng)
	var combined: Array[Dictionary] = []
	combined.append_array(fresh)
	combined.append_array(stale)
	return combined


static func select_session_words(bank: Array[Dictionary], cefr_filter: Variant, topic_filter: Variant, count: int, mastery_map: Dictionary = {}, recent_ids: Array[String] = [], strict_filter: bool = false) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var cefr_list := _normalize_filter_list(cefr_filter)
	var topic_list := _normalize_filter_list(topic_filter)
	var cefr_all := (cefr_list.size() == 1 and cefr_list[0] == "All")
	var topic_all := (topic_list.size() == 1 and topic_list[0] == "All")
	var review_missed := (topic_list.has("Review Missed"))

	var pool: Array[Dictionary] = []
	if review_missed:
		var missed_pool: Array[Dictionary] = []
		for entry: Dictionary in bank:
			var c_ok := cefr_all or cefr_list.has(str(entry.get("cefr", "")))
			if not c_ok:
				continue
			var rec: Dictionary = mastery_map.get(str(entry.get("id", "")), {})
			if int(rec.get("missed", 0)) > int(rec.get("solved", 0)) or int(rec.get("missed", 0)) > 0:
				missed_pool.append(entry)
		missed_pool = _prioritize_non_recent(missed_pool, recent_ids, rng, false)
		pool.append_array(missed_pool)
		if pool.size() < count:
			var extra_boss: Array[Dictionary] = []
			var extra_norm: Array[Dictionary] = []
			for entry: Dictionary in bank:
				var c_ok := cefr_all or cefr_list.has(str(entry.get("cefr", "")))
				if c_ok and not pool.has(entry):
					if bool(entry.get("boss_eligible", false)):
						extra_boss.append(entry)
					else:
						extra_norm.append(entry)
			extra_norm = _prioritize_non_recent(extra_norm, recent_ids, rng, false)
			extra_boss = _prioritize_non_recent(extra_boss, recent_ids, rng, false)
			extra_boss.reverse()
			for entry: Dictionary in extra_norm:
				if pool.size() >= count - 1:
					break
				pool.append(entry)
			while pool.size() < count - 1 and not extra_boss.is_empty():
				pool.append(extra_boss.pop_back())
			if pool.size() < count:
				if not extra_boss.is_empty():
					pool.append(extra_boss.pop_back())
				elif not extra_norm.is_empty():
					pool.append(extra_norm.pop_back())
	else:
		for entry: Dictionary in bank:
			var c_ok := cefr_all or cefr_list.has(str(entry.get("cefr", "")))
			var t_ok := topic_all or topic_list.has(str(entry.get("topic", "")))
			if c_ok and t_ok:
				pool.append(entry)

	if pool.size() < count and (not strict_filter or pool.is_empty()):
		var fallback: Array[Dictionary] = []
		for entry: Dictionary in bank:
			if not pool.has(entry):
				fallback.append(entry)
		fallback = _prioritize_non_recent(fallback, recent_ids, rng, false)
		pool.append_array(fallback)

	var boss_candidates: Array[Dictionary] = []
	var normal_candidates: Array[Dictionary] = []
	for entry: Dictionary in pool:
		if bool(entry.get("boss_eligible", false)):
			boss_candidates.append(entry)
		else:
			normal_candidates.append(entry)

	if not review_missed:
		normal_candidates = _prioritize_non_recent(normal_candidates, recent_ids, rng, false)
		boss_candidates = _prioritize_non_recent(boss_candidates, recent_ids, rng, false)
	boss_candidates.reverse()  # pop_back() picks priority item from the end

	var chosen: Array[Dictionary] = []
	var target_count := mini(count, pool.size())
	for entry: Dictionary in normal_candidates:
		if chosen.size() >= target_count - 1:
			break
		chosen.append(entry)
	while chosen.size() < target_count - 1 and not boss_candidates.is_empty():
		chosen.append(boss_candidates.pop_back())

	if not boss_candidates.is_empty():
		chosen.append(boss_candidates.pop_back())
	elif chosen.size() < target_count:
		for entry: Dictionary in pool:
			if not chosen.has(entry):
				chosen.append(entry)
				break

	return chosen


func _populate_setup_options() -> void:
	_syncing_settings_ui = true
	_cefr_items = ANAGRAM_CEFR_ITEMS.duplicate()
	_setup_multi_menu(cefr_option, _cefr_items, true)

	_topic_items = ["All", "Review Missed"]
	var seen_topics: Array[String] = []
	for bank: Array[Dictionary] in [_word_bank, _word_formation_bank]:
		for entry: Dictionary in bank:
			var t := str(entry.get("topic", ""))
			if not t.is_empty() and not seen_topics.has(t):
				seen_topics.append(t)
	seen_topics.sort()
	_topic_items.append_array(seen_topics)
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

	_set_game_type(GameType.ANAGRAM)
	_syncing_settings_ui = false


func _connect_ui_signals() -> void:
	hub_join_btn.pressed.connect(_open_join_from_hub)
	back_to_hub_btn.pressed.connect(_on_back_to_hub_pressed)
	solo_mode_btn.pressed.connect(_set_play_mode.bind(PlayMode.SOLO))
	host_mode_btn.pressed.connect(_set_play_mode.bind(PlayMode.HOST_MP))
	join_mode_btn.pressed.connect(_set_play_mode.bind(PlayMode.JOIN_MP))
	sound_toggle_btn.toggled.connect(_on_sound_toggled)
	setup_help_btn.pressed.connect(_on_help_pressed.bind(setup_help_btn))
	game_help_btn.pressed.connect(_on_help_pressed.bind(game_help_btn))
	word_book_btn.pressed.connect(_on_word_book_pressed)
	achievements_btn.pressed.connect(_on_setup_achievements_pressed)
	leaderboards_btn.pressed.connect(_on_setup_leaderboards_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)
	how_to_play_panel.closed.connect(_on_help_closed)
	word_book_panel.closed.connect(_on_modal_closed.bind(word_book_btn))
	settings_panel.closed.connect(_on_modal_closed.bind(settings_btn))
	advanced_server_btn.toggled.connect(_on_advanced_server_toggled)
	reset_relay_url_btn.pressed.connect(_on_reset_relay_url_pressed)
	transport_option.item_selected.connect(_on_transport_changed)

	length_option.item_selected.connect(_on_any_setting_changed)
	timer_duration_option.item_selected.connect(_on_any_setting_changed)
	auto_assist_option.item_selected.connect(_on_any_setting_changed)
	difficulty_option.item_selected.connect(_on_any_setting_changed)

	create_room_btn.pressed.connect(_on_create_room_pressed)
	copy_code_btn.pressed.connect(_on_copy_code_pressed)
	player_name_edit.focus_entered.connect(_on_setup_edit_focus_entered.bind(player_name_edit))
	player_name_edit.text_submitted.connect(_on_player_name_submitted)
	player_name_edit.focus_exited.connect(_on_player_name_focus_exited)
	relay_url_edit.focus_entered.connect(_on_setup_edit_focus_entered.bind(relay_url_edit))
	join_code_edit.focus_entered.connect(_on_setup_edit_focus_entered.bind(join_code_edit))
	word_forge_input.focus_entered.connect(_on_setup_edit_focus_entered.bind(word_forge_input))
	word_forge_input.text_submitted.connect(func(_t: String) -> void: _on_check_pressed())
	relay_url_edit.text_submitted.connect(_on_relay_url_submitted)
	relay_url_edit.focus_exited.connect(_on_relay_url_focus_exited)
	join_code_edit.text_changed.connect(_on_join_code_changed)
	check_room_btn.pressed.connect(_on_check_room_pressed)
	join_room_btn.pressed.connect(_on_join_room_pressed)
	start_button.pressed.connect(_on_start_pressed)

	quit_match_button.pressed.connect(_on_quit_match_pressed)
	cancel_quit_btn.pressed.connect(_on_cancel_quit_pressed)
	confirm_quit_btn.pressed.connect(_on_confirm_quit_pressed)
	accept_rematch_btn.pressed.connect(_on_accept_rematch_pressed)
	decline_rematch_btn.pressed.connect(_on_decline_rematch_pressed)
	rematch_notice_ok_btn.pressed.connect(_on_rematch_notice_ok_pressed)
	feedback_audio_button.pressed.connect(_on_audio_pressed)
	clear_button.pressed.connect(_on_clear_pressed)
	hint_button.pressed.connect(_on_hint_pressed)
	skip_button.pressed.connect(_on_skip_pressed)
	check_button.pressed.connect(_on_check_pressed)
	next_word_button.pressed.connect(_on_next_word_pressed)

	play_again_button.pressed.connect(_on_play_again_pressed)
	change_filters_button.pressed.connect(_on_change_filters_pressed)


func _connect_platform_and_network() -> void:
	Platform.safe_area_changed.connect(_apply_safe_area_margins)
	Platform.pronunciation_requested.connect(_on_pronunciation_requested)
	Platform.settings_changed.connect(_apply_accessibility_settings)
	Platform.gpgs_status_changed.connect(_on_gpgs_status_changed)
	_refresh_gpgs_buttons()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_local_viewport_resized)

	MatchSession.connection_status_changed.connect(_on_mp_status_changed)
	MatchSession.relay_availability_checked.connect(_on_relay_availability_checked)
	MatchSession.lobby_updated.connect(_on_mp_lobby_updated)
	MatchSession.room_info_received.connect(_on_mp_room_info_received)
	MatchSession.round_started.connect(_on_mp_round_started)
	MatchSession.timer_synced.connect(_on_mp_timer_synced)
	MatchSession.auto_assist_received.connect(_on_mp_auto_assist)
	MatchSession.round_finished.connect(_on_mp_round_finished)
	MatchSession.player_penalized.connect(_on_mp_player_penalized)
	MatchSession.game_event_received.connect(_on_mp_game_event_received)
	MatchSession.match_ended.connect(_on_mp_match_ended)
	MatchSession.rematch_requested.connect(_on_mp_rematch_requested)
	MatchSession.rematch_status_updated.connect(_on_mp_rematch_status_updated)
	MatchSession.rematch_declined_notice.connect(_on_mp_rematch_declined_notice)
	MatchSession.rematch_ready.connect(_on_mp_rematch_ready)
	MatchSession.rematch_cancelled.connect(_on_mp_rematch_cancelled)
	MatchSession.session_aborted.connect(_on_mp_session_aborted)
	MatchSession.connection_health_changed.connect(_on_mp_connection_health_changed)


func _exit_tree() -> void:
	_hub_play_buttons.clear()
	_clear_fireworks()
	_clear_summary_cards()
	if _feedback_tween != null and is_instance_valid(_feedback_tween):
		_feedback_tween.kill()
		_feedback_tween = null
	if is_instance_valid(_active_board):
		_active_board.queue_free()
		_active_board = null
	_tile_styles.clear()
	_tile_hover_styles.clear()
	if Platform.gpgs_status_changed.is_connected(_on_gpgs_status_changed):
		Platform.gpgs_status_changed.disconnect(_on_gpgs_status_changed)


func _on_setup_achievements_pressed() -> void:
	_pending_setup_pgs_feedback = not Platform.is_gpgs_signed_in()
	Platform.show_gpgs_achievements()


func _on_setup_leaderboards_pressed() -> void:
	_pending_setup_pgs_feedback = not Platform.is_gpgs_signed_in()
	Platform.show_gpgs_leaderboards()


func _on_gpgs_status_changed(is_signed_in: bool, status_text: String) -> void:
	_refresh_gpgs_buttons()
	if is_signed_in:
		_pending_setup_pgs_feedback = false
		return
	if _pending_setup_pgs_feedback and not status_text.contains("Signing in"):
		_pending_setup_pgs_feedback = false
		if setup_view != null and setup_view.visible and settings_panel != null and not settings_panel.visible:
			_on_settings_pressed()


func _refresh_gpgs_buttons() -> void:
	var avail: bool = Platform.is_gpgs_available()
	if is_instance_valid(achievements_btn):
		achievements_btn.visible = avail
	if is_instance_valid(leaderboards_btn):
		leaderboards_btn.visible = avail


func _handle_cli_args() -> void:
	var args := OS.get_cmdline_user_args()
	if "--host" in args:
		_show_screen(&"setup")
		_select_option_by_id(transport_option, MatchSession.TransportMode.LAN_ENET)
		_set_play_mode(PlayMode.HOST_MP)
		_on_create_room_pressed()
	elif "--join" in args:
		_show_screen(&"setup")
		var idx := args.find("--join")
		var addr := args[idx + 1] if idx + 1 < args.size() else "127.0.0.1"
		_select_option_by_id(transport_option, MatchSession.TransportMode.LAN_ENET)
		_on_transport_changed(transport_option.selected)
		_set_play_mode(PlayMode.JOIN_MP)
		join_code_edit.text = addr
		_on_join_room_pressed()
	else:
		var deep_code: String = Platform.get_pending_deep_link_code()
		if not deep_code.is_empty():
			_show_screen(&"setup")
			_select_option_by_id(transport_option, MatchSession.TransportMode.ONLINE_RELAY)
			_on_transport_changed(transport_option.selected)
			_set_play_mode(PlayMode.JOIN_MP)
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


func _on_setup_edit_focus_entered(ctrl: Control) -> void:
	_ensure_focused_edit_visible.call_deferred(ctrl)
	if is_inside_tree():
		var ctrl_ref: WeakRef = weakref(ctrl)
		get_tree().create_timer(0.18).timeout.connect(func() -> void:
			var target: Variant = ctrl_ref.get_ref()
			if target is Control and is_instance_valid(target) and (target as Control).has_focus():
				_poll_virtual_keyboard()
				_ensure_focused_edit_visible(target as Control)
		)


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
	var w := vp.get_visible_rect().size.x
	var grid_threshold := 600.0 if _last_font_scale >= 1.45 else 440.0
	if game_cards_grid != null:
		game_cards_grid.columns = 1 if w < 780.0 else 2
	if filters_grid != null:
		filters_grid.columns = 1 if w < grid_threshold else 2
	_update_clue_split_columns()


func _update_clue_split_columns() -> void:
	if clue_split == null:
		return
	var vp := get_viewport()
	var w := vp.get_visible_rect().size.x if vp != null else 1280.0
	clue_split.columns = 2 if (feedback_side != null and feedback_side.visible and w >= 600.0) else 1


func _refresh_length_options(include_endless: bool) -> void:
	if length_option == null:
		return
	var spec := GameRegistry.get_spec(game_type_to_id(_game_type))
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


func _show_screen(which: StringName) -> void:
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


func _find_game_spec(game_id: String) -> Dictionary:
	return GameRegistry.get_spec(game_id)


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
		var icon := str(spec.get("icon", ""))
		var badge_txt := str(spec.get("badge", ""))
		var desc_txt := str(spec.get("description", ""))
		var accent := spec.get("accent", GameUITheme.COL_PANEL_BORDER) as Color

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", GameUITheme.make_game_card_style(accent))
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 8)
		card.add_child(vb)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 8)
		var name_lbl := Label.new()
		name_lbl.text = "%s %s" % [icon, title]
		name_lbl.custom_minimum_size = Vector2(120, 0)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.add_theme_font_size_override("font_size", 22)
		name_lbl.add_theme_color_override("font_color", accent)
		top_row.add_child(name_lbl)

		var help_btn := Button.new()
		help_btn.text = "?"
		help_btn.tooltip_text = "How to Play %s" % title
		help_btn.custom_minimum_size = Vector2(40, 40)
		help_btn.add_theme_stylebox_override("normal", GameUITheme.make_hint_button_style())
		help_btn.pressed.connect(_on_help_pressed.bind(null, gid))
		top_row.add_child(help_btn)
		vb.add_child(top_row)

		var badge_lbl := Label.new()
		badge_lbl.text = badge_txt
		badge_lbl.custom_minimum_size = Vector2(140, 0)
		badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		badge_lbl.add_theme_font_size_override("font_size", 15)
		badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
		vb.add_child(badge_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = desc_txt
		desc_lbl.custom_minimum_size = Vector2(160, 0)
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
		vb.add_child(desc_lbl)

		var play_btn := Button.new()
		play_btn.text = "Play %s →" % title
		play_btn.custom_minimum_size = Vector2(180, 48)
		play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		play_btn.add_theme_stylebox_override("normal", GameUITheme.make_primary_button_style())
		play_btn.pressed.connect(_select_game_from_hub.bind(gid))
		vb.add_child(play_btn)
		_hub_play_buttons[gid] = play_btn

		game_cards_grid.add_child(card)


func _select_game_from_hub(game_id: String) -> void:
	_set_game_type(game_type_from_id(game_id))
	if _play_mode == PlayMode.JOIN_MP:
		_set_play_mode(PlayMode.SOLO)
	_show_screen(&"setup")


func _open_join_from_hub() -> void:
	_set_play_mode(PlayMode.JOIN_MP)
	_show_screen(&"setup")


func _on_back_to_hub_pressed() -> void:
	if MatchSession.is_mp_active:
		MatchSession.leave_room()
	_set_play_mode(PlayMode.SOLO)
	_show_screen(&"hub")


func _set_play_mode(mode: PlayMode) -> void:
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
		var norm := WsRelayTransport.normalize_relay_url(relay_url_edit.text)
		if not norm.is_empty():
			relay_url_edit.text = norm
		if not WsRelayTransport.is_local_url(relay_url_edit.text):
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


func _set_game_type(gt: GameType) -> void:
	_game_type = gt
	_active_settings.clear()
	_current_entry.clear()
	var gid := game_type_to_id(gt)
	var spec := _find_game_spec(gid)
	_apply_setup_visibility_for_game(spec)
	_refresh_setup_game_header()
	_rebuild_cefr_options_for_game(gt)
	_refresh_length_options(_play_mode == PlayMode.SOLO)
	_rebuild_timer_options_for_game(gt)
	_rebuild_difficulty_options_for_game(spec)
	_on_any_setting_changed(0)


func _refresh_setup_game_header() -> void:
	if setup_title_label == null:
		return
	if _play_mode == PlayMode.JOIN_MP:
		setup_title_label.text = "🤝 Join Multiplayer Room"
		return
	var spec := _find_game_spec(game_type_to_id(_game_type))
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


func _rebuild_cefr_options_for_game(gt: GameType) -> void:
	if gt == GameType.WORD_FORMATION:
		_cefr_items = WF_CEFR_ITEMS.duplicate()
	elif gt == GameType.COLLOCATIONS:
		_cefr_items = COLLOCATIONS_CEFR_ITEMS.duplicate()
	else:
		_cefr_items = ANAGRAM_CEFR_ITEMS.duplicate()
	if gt == GameType.WORD_FORMATION or gt == GameType.COLLOCATIONS:
		var kept: Array[String] = []
		for lvl: String in _selected_cefrs:
			if _cefr_items.has(lvl):
				kept.append(lvl)
		if kept.is_empty():
			_selected_cefrs = ["All"]
		else:
			_selected_cefrs = kept
	_setup_multi_menu(cefr_option, _cefr_items, true)
	_refresh_multi_filter_ui()


func _rebuild_timer_options_for_game(gt: GameType) -> void:
	if timer_duration_option == null:
		return
	var spec := _find_game_spec(game_type_to_id(gt))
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
	if is_instance_valid(difficulty_cell):
		var lbl_node := difficulty_cell.get_node_or_null("DifficultyLabel") as Label
		if lbl_node != null:
			var sid := str(spec.get("id", ""))
			if spec.has("difficulty_label"):
				lbl_node.text = str(spec.get("difficulty_label", "Difficulty"))
			elif sid == "family_medley":
				lbl_node.text = "Mix Filter"
			else:
				lbl_node.text = "Difficulty"
	if difficulty_option == null:
		return
	difficulty_option.clear()
	var d_opts: Variant = spec.get("difficulty_options", [])
	var def_id := str(spec.get("default_difficulty", ""))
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
	_selected_cefrs = _normalize_filter_list(raw)
	_refresh_multi_filter_ui()


func set_topic_selection(raw: Variant) -> void:
	_selected_topics = _normalize_filter_list(raw)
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


func _gather_settings() -> Dictionary:
	var gid := game_type_to_id(_game_type)
	var cefr_val: Variant = _selected_cefrs[0] if _selected_cefrs.size() == 1 else _selected_cefrs.duplicate()
	var topic_val: Variant = _selected_topics[0] if _selected_topics.size() == 1 else _selected_topics.duplicate()
	var length := length_option.get_item_id(length_option.selected) if length_option.selected >= 0 else 5
	var timer_sec := timer_duration_option.get_item_id(timer_duration_option.selected) if timer_duration_option.selected >= 0 else int(GameRegistry.get_spec(gid).get("default_timer", 20))
	var auto_id := auto_assist_option.get_item_id(auto_assist_option.selected) if auto_assist_option.selected >= 0 else 1
	var auto_mode := "timed" if not GameRegistry.is_word_game(gid) or gid == "word_formation" else "off"
	if gid == "anagram":
		if auto_id == 1:
			auto_mode = "random"
		elif auto_id == 2:
			auto_mode = "semi_order"
	var diff_id := str(GameRegistry.get_spec(gid).get("default_difficulty", ""))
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
	var gt := game_type_from_id(gid)
	_set_game_type(gt)
	_selected_cefrs = _sort_cefrs(_normalize_filter_list(settings.get("cefr", "All")))
	if gt == GameType.WORD_FORMATION or gt == GameType.COLLOCATIONS:
		var allowed_items := WF_CEFR_ITEMS if gt == GameType.WORD_FORMATION else COLLOCATIONS_CEFR_ITEMS
		var wf_kept: Array[String] = []
		for lvl: String in _selected_cefrs:
			if allowed_items.has(lvl):
				wf_kept.append(lvl)
		if wf_kept.is_empty():
			_selected_cefrs = ["All"]
		else:
			_selected_cefrs = wf_kept
	_selected_topics = _normalize_filter_list(settings.get("topic", "All"))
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
		MatchSession.update_host_settings(_gather_settings())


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
	Platform.set_saved_relay_url(relay_url_edit.text)
	_refresh_transport_ui()
	if _play_mode == PlayMode.HOST_MP:
		if MatchSession.is_mp_active:
			MatchSession.leave_room()
		_prepare_host_lobby()


func _on_relay_url_submitted(_text: String) -> void:
	var norm := WsRelayTransport.normalize_relay_url(relay_url_edit.text)
	if not norm.is_empty():
		relay_url_edit.text = norm
	Platform.set_saved_relay_url(relay_url_edit.text)
	_refresh_transport_ui()
	if _play_mode == PlayMode.HOST_MP:
		if MatchSession.is_mp_active:
			MatchSession.leave_room()
		_prepare_host_lobby()


func _on_relay_url_focus_exited() -> void:
	var norm := WsRelayTransport.normalize_relay_url(relay_url_edit.text)
	if not norm.is_empty():
		relay_url_edit.text = norm
	Platform.set_saved_relay_url(relay_url_edit.text)
	_refresh_transport_ui()


func _refresh_transport_ui() -> void:
	var mode_id := transport_option.get_item_id(transport_option.selected)
	var is_relay := (mode_id == MatchSession.TransportMode.ONLINE_RELAY)
	relay_url_edit.visible = is_relay
	reset_relay_url_btn.visible = is_relay
	check_room_btn.visible = is_relay
	if is_relay:
		var norm := WsRelayTransport.normalize_relay_url(relay_url_edit.text)
		if norm == MatchSession.DEFAULT_RELAY_URL or norm.is_empty():
			server_summary_label.text = "Server: Cloud Relay (Online)"
		elif WsRelayTransport.is_local_url(norm):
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
	Platform.set_saved_player_name(player_name_edit.text)
	var saved := Platform.get_saved_player_name()
	if not player_name_edit.text.strip_edges().is_empty():
		player_name_edit.text = saved


func _on_create_room_pressed() -> void:
	_persist_player_name()
	var mode_id := transport_option.get_item_id(transport_option.selected) as MatchSession.TransportMode
	if mode_id == MatchSession.TransportMode.ONLINE_RELAY:
		room_code_label.text = "Code: Checking server..."
		copy_code_btn.disabled = true
		start_button.disabled = true
	var err := MatchSession.host_room(player_name_edit.text, _gather_settings(), MatchSession.DEFAULT_PORT, mode_id, relay_url_edit.text)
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


func _on_join_code_changed(raw_text: String) -> void:
	if _play_mode != PlayMode.JOIN_MP:
		return
	var cleaned := raw_text.strip_edges()
	if cleaned.begins_with("vocabgame://"):
		var extracted: String = Platform.parse_join_code_from_url(cleaned)
		if not extracted.is_empty():
			join_code_edit.text = extracted
			cleaned = extracted
	var mode_id := transport_option.get_item_id(transport_option.selected)
	if mode_id != MatchSession.TransportMode.ONLINE_RELAY:
		return
	var code := cleaned.to_upper()
	if code.length() == 6 and not code.contains(".") and not code.contains(":"):
		if code != _last_queried_code:
			_request_room_preview(code)
	elif code.length() < 6:
		_last_queried_code = ""
		room_preview_label.hide()


func _on_check_room_pressed() -> void:
	var code := join_code_edit.text.strip_edges().to_upper()
	if code.begins_with("VOCABGAME://"):
		code = Platform.parse_join_code_from_url(join_code_edit.text.strip_edges())
		if not code.is_empty():
			join_code_edit.text = code
	if code.length() < 4:
		lobby_status_label.text = "Enter a valid relay room code to preview."
		return
	_request_room_preview(code)


func _request_room_preview(code: String) -> void:
	_last_queried_code = code
	Platform.set_saved_relay_url(relay_url_edit.text)
	room_preview_label.text = "Checking room %s..." % code
	room_preview_label.show()
	MatchSession.query_room_info(code, relay_url_edit.text)


func _on_mp_room_info_received(info: Dictionary) -> void:
	if _play_mode != PlayMode.JOIN_MP:
		return
	if bool(info.get("unreachable", false)):
		room_preview_label.hide()
		lobby_status_label.text = str(info.get("message", "Relay server not available. Can only play Solo mode."))
		return
	var code := str(info.get("code", ""))
	if bool(info.get("found", false)):
		var meta: Dictionary = info.get("metadata", {}) as Dictionary
		var host_name := str(info.get("host_name", "Host"))
		var p_count := int(info.get("player_count", 1))
		var max_p := int(info.get("max_players", MatchSession.MAX_PLAYERS))
		room_preview_label.text = "Host: %s (%d/%d players)\nGame Type: %s" % [
			host_name,
			p_count,
			max_p,
			MatchSession.format_settings_summary(meta),
		]
		room_preview_label.show()
		lobby_status_label.text = "Room %s found! Tap Join when ready." % code
	else:
		room_preview_label.hide()
		lobby_status_label.text = str(info.get("message", "Room %s not found." % code))


func _on_join_room_pressed() -> void:
	_persist_player_name()
	var mode_id := transport_option.get_item_id(transport_option.selected) as MatchSession.TransportMode
	if mode_id == MatchSession.TransportMode.ONLINE_RELAY:
		Platform.set_saved_relay_url(relay_url_edit.text)
	MatchSession.join_room(player_name_edit.text, join_code_edit.text, mode_id, relay_url_edit.text)


func _on_mp_status_changed(status_text: String, connected: bool) -> void:
	lobby_status_label.text = status_text
	if connected and MatchSession.transport_mode == MatchSession.TransportMode.ONLINE_RELAY:
		Platform.set_saved_relay_url(relay_url_edit.text)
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


func _build_queue_for_settings(settings: Dictionary, req_count: int, is_endless: bool, round_offset: int = 0) -> Array[Dictionary]:
	var gid := str(settings.get("game_type", "anagram"))
	if GameRegistry.is_medley_mode(gid):
		var mix_id := str(settings.get("difficulty", "all_games"))
		var medley_q := GameRegistry.generate_medley_queue(
			req_count,
			mix_id,
			_word_bank,
			_word_formation_bank,
			Platform.get_word_mastery_map(),
			_recent_word_ids,
			Callable(self, "select_session_words"),
			is_endless,
			round_offset,
			_collocations_bank
		)
		_record_recent_words(medley_q)
		return medley_q
	if gid == "collocations":
		var col_q := CollocationsLogic.select_entries(
			_collocations_bank,
			req_count,
			settings.get("cefr", "All"),
			str(settings.get("difficulty", "all")),
			Platform.get_word_mastery_map(),
			_recent_word_ids,
			is_endless,
			round_offset
		)
		_record_recent_words(col_q)
		return col_q
	if GameRegistry.is_word_game(gid):
		var bank := _get_active_word_bank(game_type_from_id(gid))
		var queue := select_session_words(
			bank,
			settings.get("cefr", "All"),
			settings.get("topic", "All"),
			req_count,
			Platform.get_word_mastery_map(),
			_recent_word_ids,
			is_endless
		)
		_record_recent_words(queue)
		return queue
	return GameRegistry.generate_procedural_queue(gid, req_count, settings, is_endless)


func _on_start_pressed() -> void:
	if _play_mode == PlayMode.SOLO:
		_start_solo_session()
	elif _play_mode == PlayMode.HOST_MP and MatchSession.is_mp_active and MatchSession.is_authority_host():
		var settings := _gather_settings()
		var queue := _build_queue_for_settings(settings, int(settings["session_length"]), false)
		MatchSession.start_match(queue, settings)


func _start_solo_session() -> void:
	_active_settings = _gather_settings()
	var req_len := int(_active_settings.get("session_length", 5))
	_is_endless_mode = (req_len == ENDLESS_SESSION_LENGTH)
	var initial_count := ENDLESS_BATCH_SIZE if _is_endless_mode else req_len
	_session_words = _build_queue_for_settings(_active_settings, initial_count, _is_endless_mode, 0)
	_current_word_idx = -1
	_score = 0
	_streak = 0
	_best_streak = 0
	_solved_count = 0
	_solved_boss = false
	_solved_cefrs.clear()
	_session_history.clear()
	_clear_summary_cards()
	_solo_grid_total_words = 0
	rewards_label.hide()
	mp_score_strip.hide()
	_show_screen(&"game")
	_advance_solo_word()


func _record_recent_words(entries: Array[Dictionary]) -> void:
	for entry: Dictionary in entries:
		var wid := str(entry.get("id", ""))
		if wid.is_empty():
			continue
		_recent_word_ids.erase(wid)
		_recent_word_ids.append(wid)
	while _recent_word_ids.size() > 160:
		_recent_word_ids.pop_front()


func _advance_solo_word() -> void:
	_current_word_idx += 1
	if _current_word_idx >= _session_words.size():
		if _is_endless_mode:
			var next_batch := _build_queue_for_settings(_active_settings, ENDLESS_BATCH_SIZE, true, _session_words.size())
			if next_batch.is_empty():
				_show_solo_summary()
				return
			_session_words.append_array(next_batch)
		else:
			_show_solo_summary()
			return

	var total := _session_words.size()
	var entry := _session_words[_current_word_idx]
	var gid := GameRegistry.resolve_round_game_id(_active_settings, entry)
	var is_boss := bool(entry.get("round_is_boss", ((_current_word_idx + 1) % 5 == 0) if _is_endless_mode else ((_current_word_idx == total - 1) or (total >= 10 and _current_word_idx == 4))))
	var target := str(entry.get("word", "")).to_upper()
	var scrambled: Array = MatchSession.build_scrambled_letters(target, entry.get("distractors", []), is_boss) if gid == "anagram" else []
	_begin_turn_ui(_current_word_idx, total, entry, scrambled, is_boss, _active_settings)

	var default_timer := int(GameRegistry.get_spec(gid).get("default_timer", 20))
	var round_timer_override := int(entry.get("round_timer", 0))
	_total_time = float(round_timer_override) if round_timer_override > 0 else float(_active_settings.get("timer_seconds", default_timer))
	_time_left = _total_time
	var auto_mode := str(_active_settings.get("auto_assist_mode", "random"))
	if gid == "anagram" and auto_mode != "off" and _target_word.length() > 1:
		var max_auto := mini(_target_word.length() - 1, maxi(1, roundi(_total_time / 5.0)))
		_auto_assist_remaining = max_auto
		_auto_assist_interval = _total_time / float(max_auto + 1)
		_auto_assist_elapsed = 0.0
	else:
		_auto_assist_remaining = 0
		_auto_assist_interval = 0.0
	_update_timer_ui()
	_update_quit_button_state()


func _mount_board_for_game(gid: String) -> void:
	if GameRegistry.is_word_game(gid):
		if is_instance_valid(_active_board):
			_active_board.queue_free()
			_active_board = null
		_active_board_game_id = ""
		mini_game_mount.hide()
		return

	if is_instance_valid(_active_board) and _active_board_game_id != gid:
		_active_board.queue_free()
		_active_board = null

	if not is_instance_valid(_active_board):
		_active_board = GameRegistry.create_board(gid)
		_active_board_game_id = gid
		if _active_board != null:
			_active_board.submit_requested.connect(func(_payload: String) -> void: _on_check_pressed())
			_active_board.claim_requested.connect(func(_payload: String) -> void: _on_check_pressed())
			_active_board.banner_requested.connect(func(msg: String) -> void:
				status_banner_label.text = msg
				status_banner_label.show()
			)
			_active_board.sfx_requested.connect(func(sfx_name: StringName, jitter: float) -> void:
				_play_sfx(sfx_name, jitter)
			)
			_active_board.best_attempt_updated.connect(_on_board_best_attempt_updated)
			_active_board.timer_pause_changed.connect(func(paused: bool) -> void:
				_solo_timer_paused = paused
			)
			mini_game_mount.add_child(_active_board)
	mini_game_mount.show()


func _on_board_best_attempt_updated(payload: String) -> void:
	_solo_best_attempt = payload
	if MatchSession.is_mp_active:
		MatchSession.send_game_action({"kind": "best_attempt", "payload": payload})


func _begin_turn_ui(word_idx: int, total: int, entry: Dictionary, scrambled: Array, is_boss: bool, settings: Dictionary) -> void:
	_active_settings = settings.duplicate(true)
	_current_entry = entry.duplicate(true)
	_target_word = str(entry.get("word", "")).to_upper()
	_is_boss_round = is_boss
	_round_active = true
	_manual_hints_used = 0
	_auto_hints_used = 0
	_wf_hint_tier = 0
	_solo_timer_paused = false
	_solo_attempts_left = 2
	_solo_round_had_miss = false
	_mp_pending_choice = ""
	if is_instance_valid(_remediation_overlay):
		_remediation_overlay.hide()
	_solo_best_attempt = ""
	_solo_claimed_words.clear()
	_solo_grid_board_words.clear()
	_solo_grid_board_pts = 0
	_showing_conn_banner = false
	_clear_fireworks()
	_lockout_left = 0.0
	_semi_cursor = -1
	_hint_anim_shown = false
	_revealed_positions.clear()
	for _i: int in range(_target_word.length()):
		_revealed_positions.append(false)

	var gid := _get_current_game_id(settings, entry)
	var is_wf := (gid == "word_formation")
	var is_col := (gid == "collocations")
	var is_mini := _is_mini_game_active(settings, entry)
	var label_unit := "Medley" if GameRegistry.is_medley_mode(str(settings.get("game_type", ""))) else ("Sprint" if gid == "grid_hunt" else ("Round" if is_mini else "Word"))
	if not MatchSession.is_mp_active and _is_endless_mode:
		progress_label.text = "%s %d (Endless)" % [label_unit, word_idx + 1]
	else:
		progress_label.text = "%s %d / %d" % [label_unit, word_idx + 1, total]
	_refresh_hud_counters()
	boss_badge.visible = is_boss
	timer_hbox.show()
	hint_row.hide()
	answer_slots_flow.visible = (gid == "anagram")
	tile_bank_frame.visible = (gid == "anagram")
	word_forge_box.visible = is_wf
	clear_button.visible = (not is_wf and not is_col)
	hint_button.visible = (gid != "grid_hunt")
	hint_button.text = "💡 50/50 Hint" if is_col else "💡 Hint"
	check_button.visible = not is_col
	check_button.text = "✔ Claim!" if gid == "grid_hunt" else "✔ Check"
	feedback_side.hide()
	next_word_button.hide()
	action_hbox.show()
	status_banner_label.hide()
	check_button.disabled = false
	skip_button.disabled = false
	_update_clue_split_columns()

	_apply_word_clues(entry)
	_rebuild_slots_and_tiles(scrambled)
	_mount_board_for_game(gid)
	if is_mini and is_instance_valid(_active_board):
		_active_board.apply_responsive_scale(_last_font_scale, _tile_min_size, _tile_font_size)
		_active_board.setup_round(entry, is_boss, settings)
	_update_hint_button_state()
	if is_wf:
		stem_badge_label.hide()
		word_forge_hint_label.text = ""
		word_forge_hint_label.hide()
		word_forge_input.text = ""
		word_forge_input.editable = true
	_update_quit_button_state()
	if is_boss:
		_play_sfx(&"boss")

	if is_wf:
		_focus_word_forge_input()
		_focus_word_forge_input.call_deferred()
	elif gid == "anagram" and not _tiles.is_empty():
		(_tiles[0]["btn"] as Button).grab_focus()


func _focus_word_forge_input() -> void:
	if not _round_active or not _is_word_formation_active() or not is_instance_valid(word_forge_input):
		return
	if how_to_play_panel.visible or quit_confirm_overlay.visible or settings_panel.visible or word_book_panel.visible or (_remediation_overlay != null and _remediation_overlay.visible):
		return
	word_forge_input.editable = true
	word_forge_input.grab_focus()
	word_forge_input.edit()
	word_forge_input.caret_column = word_forge_input.text.length()


func _apply_word_clues(entry: Dictionary) -> void:
	var gid := _get_current_game_id()
	if gid == "collocations":
		sentence_clue_rich.hide()
		secondary_clue_label.hide()
		definition_label.hide()
		meta_label.text = "COLLOCATIONS • %s • %s" % [str(entry.get("type_label", entry.get("topic", ""))), str(entry.get("cefr", ""))]
		return
	if not GameRegistry.is_word_game(gid):
		sentence_clue_rich.hide()
		secondary_clue_label.hide()
		var spec := GameRegistry.get_spec(gid)
		meta_label.text = "%s • %s" % [str(spec.get("title", "")).to_upper(), str(entry.get("topic", ""))]
		definition_label.text = str(entry.get("definition", ""))
		definition_label.show()
		return
	if gid == "word_formation":
		meta_label.text = "WORD FORGE • %s • %s" % [str(entry.get("cefr", "")), str(entry.get("topic", ""))]
		definition_label.hide()
		var raw_sent := str(entry.get("sentence", ""))
		var stem_up := str(entry.get("stem", "")).to_upper()
		var stem_tag := "[b][color=#FFD166][%s][/color][/b]" % stem_up
		if raw_sent.contains("______"):
			sentence_clue_rich.text = raw_sent.replace("______", "______ %s" % stem_tag)
		else:
			sentence_clue_rich.text = "%s  %s" % [raw_sent, stem_tag]
		sentence_clue_rich.show()
		secondary_clue_label.hide()
		return
	sentence_clue_rich.hide()
	meta_label.text = "%s • %s" % [str(entry.get("cefr", "")), str(entry.get("topic", ""))]
	definition_label.text = str(entry.get("definition", ""))
	definition_label.show()
	var syn_text := str(entry.get("synonym_hint", "")).strip_edges()
	if syn_text.is_empty():
		secondary_clue_label.hide()
	else:
		secondary_clue_label.text = "Synonym clue: %s" % syn_text
		secondary_clue_label.show()


func _rebuild_slots_and_tiles(scrambled: Array) -> void:
	for child: Node in hint_letters_flow.get_children():
		child.queue_free()
	for child: Node in answer_slots_flow.get_children():
		child.queue_free()
	for child: Node in tile_bank_flow.get_children():
		child.queue_free()
	_hint_letter_cells.clear()
	_slots.clear()
	_tiles.clear()
	if _get_current_game_id() != "anagram":
		return

	for i: int in range(_target_word.length()):
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(40, 44)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.name = "Letter"
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 24)
		lbl.add_theme_color_override("font_color", Color(0.50, 0.96, 0.64))
		lbl.text = "_"
		cell.add_child(lbl)
		hint_letters_flow.add_child(cell)
		_hint_letter_cells.append(cell)

		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = _tile_min_size
		slot_btn.text = "_"
		slot_btn.add_theme_font_size_override("font_size", _tile_font_size)
		slot_btn.add_theme_stylebox_override("normal", _slot_style)
		slot_btn.add_theme_stylebox_override("hover", _slot_hover_style)
		slot_btn.pressed.connect(_on_slot_clicked.bind(i))
		answer_slots_flow.add_child(slot_btn)
		_slots.append({"letter": "", "tile_idx": -1, "btn": slot_btn})

	for j: int in range(scrambled.size()):
		var letter := str(scrambled[j]).to_upper()
		var tile_btn := Button.new()
		tile_btn.custom_minimum_size = _tile_min_size
		tile_btn.text = letter
		var style_idx := posmod(j, _tile_styles.size())
		tile_btn.add_theme_font_size_override("font_size", _tile_font_size)
		tile_btn.add_theme_stylebox_override("normal", _tile_styles[style_idx])
		tile_btn.add_theme_stylebox_override("hover", _tile_hover_styles[style_idx])
		tile_btn.pressed.connect(_on_tile_clicked.bind(j))
		tile_bank_flow.add_child(tile_btn)
		_tiles.append({"letter": letter, "used": false, "btn": tile_btn})


func _on_tile_clicked(tile_idx: int) -> void:
	if not _round_active or tile_idx < 0 or tile_idx >= _tiles.size():
		return
	var tile: Dictionary = _tiles[tile_idx]
	if bool(tile["used"]):
		return
	var open_idx := _find_first_empty_slot()
	if open_idx == -1:
		return
	Platform.trigger_haptic(&"tap")
	_play_sfx(&"tap", 0.06)
	_assign_tile_to_slot(tile_idx, open_idx)


func _on_slot_clicked(slot_idx: int) -> void:
	if not _round_active or slot_idx < 0 or slot_idx >= _slots.size():
		return
	var slot: Dictionary = _slots[slot_idx]
	if str(slot["letter"]).is_empty():
		return
	Platform.trigger_haptic(&"tap")
	_play_sfx(&"undo", 0.04)
	_release_slot(slot_idx)


func _find_first_empty_slot() -> int:
	for i: int in range(_slots.size()):
		if str(_slots[i]["letter"]).is_empty():
			return i
	return -1


func _assign_tile_to_slot(tile_idx: int, slot_idx: int) -> void:
	var tile: Dictionary = _tiles[tile_idx]
	var slot: Dictionary = _slots[slot_idx]
	tile["used"] = true
	var t_btn := tile["btn"] as Button
	t_btn.disabled = true
	t_btn.text = ""
	t_btn.modulate = Color(1.0, 1.0, 1.0, 0.22)
	t_btn.focus_mode = Control.FOCUS_NONE
	if t_btn.has_focus():
		t_btn.release_focus()

	slot["letter"] = str(tile["letter"])
	slot["tile_idx"] = tile_idx
	var s_btn := slot["btn"] as Button
	s_btn.text = str(tile["letter"])


func _release_slot(slot_idx: int) -> void:
	var slot: Dictionary = _slots[slot_idx]
	var tile_idx := int(slot["tile_idx"])
	if tile_idx >= 0 and tile_idx < _tiles.size():
		_tiles[tile_idx]["used"] = false
		var t_btn := _tiles[tile_idx]["btn"] as Button
		t_btn.disabled = false
		t_btn.text = str(_tiles[tile_idx]["letter"])
		t_btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		t_btn.focus_mode = Control.FOCUS_ALL
	slot["letter"] = ""
	slot["tile_idx"] = -1
	(slot["btn"] as Button).text = "_"


func _reveal_letter_at(slot_idx: int, animate: bool) -> void:
	if slot_idx < 0 or slot_idx >= _revealed_positions.size():
		return
	_revealed_positions[slot_idx] = true
	hint_row.show()
	if slot_idx < _hint_letter_cells.size():
		var cell: Control = _hint_letter_cells[slot_idx]
		var lbl := cell.get_node_or_null("Letter") as Label
		if lbl != null:
			lbl.text = _target_word.substr(slot_idx, 1)
		if animate:
			_spawn_hint_circle(cell)
	_update_hint_button_state()


func _spawn_hint_circle(cell: Control) -> void:
	ArcadeBoardBase.spawn_pulse_ring(cell)


func _find_unused_tile_for(letter: String) -> int:
	for i: int in range(_tiles.size()):
		if not bool(_tiles[i]["used"]) and str(_tiles[i]["letter"]) == letter:
			return i
	return -1


func _current_guess() -> String:
	var out := ""
	for slot: Dictionary in _slots:
		out += str(slot["letter"])
	return out


func _on_clear_pressed() -> void:
	if not _round_active:
		return
	_play_sfx(&"undo", 0.04)
	if _is_word_formation_active():
		word_forge_input.text = ""
		_focus_word_forge_input()
		return
	if _is_mini_game_active() and is_instance_valid(_active_board):
		_active_board.clear_input()
		return
	for i: int in range(_slots.size()):
		_release_slot(i)


func _revealed_count() -> int:
	var count := 0
	for flag: bool in _revealed_positions:
		if flag:
			count += 1
	return count


func _is_hint_limit_reached() -> bool:
	var gid := _get_current_game_id()
	if gid == "word_formation":
		return _wf_hint_tier >= 1
	if not GameRegistry.is_word_game(gid):
		if not is_instance_valid(_active_board):
			return true
		return not _active_board.can_use_solo_hint()
	if _target_word.is_empty():
		return true
	return _revealed_count() * 2 >= _target_word.length()


func _update_hint_button_state() -> void:
	hint_button.disabled = (not _round_active) or MatchSession.is_mp_active or _is_hint_limit_reached()


static func format_wf_affix_hint(entry: Dictionary) -> String:
	var pfx := str(entry.get("prefix_hint", "")).strip_edges()
	var sfx := str(entry.get("suffix_hint", "")).strip_edges()
	var parts: Array[String] = []
	if not pfx.is_empty():
		parts.append("prefix %s" % pfx)
	if not sfx.is_empty():
		parts.append("suffix %s" % sfx)
	if parts.is_empty():
		return "Root stem change / internal spelling shift"
	return " + ".join(parts)


static func format_wf_pattern_hint(word: String) -> String:
	var up := word.strip_edges().to_upper()
	var n := up.length()
	if n <= 1:
		return "%s (%d letter)" % [up, n]
	if n == 2:
		return "%s _ (%d letters)" % [up.substr(0, 1), n]
	var middle: Array[String] = []
	for _i: int in range(n - 2):
		middle.append("_")
	return "%s %s %s (%d letters)" % [up.substr(0, 1), " ".join(middle), up.substr(n - 1, 1), n]


static func get_entry_summary_desc(entry: Dictionary) -> String:
	var def_txt := str(entry.get("definition", "")).strip_edges()
	if not def_txt.is_empty():
		return def_txt
	var stem := str(entry.get("stem", "")).to_upper()
	var note := str(entry.get("grammar_note", "")).strip_edges()
	var sent := str(entry.get("sentence", "")).strip_edges()
	if not note.is_empty():
		return "[%s] %s" % [stem, note] if not stem.is_empty() else note
	if entry.has("target") and entry.has("numbers"):
		return "Target %s • Solution: %s" % [str(entry.get("target", "")), str(entry.get("solution", ""))]
	if entry.has("sequence"):
		return "Sequence: %s" % str(entry.get("word", ""))
	if entry.has("grid"):
		var s_arr: Variant = entry.get("sample_solutions", [])
		return "Grid words: %s" % (", ".join(s_arr as Array) if s_arr is Array else "")
	return "[%s] %s" % [stem, sent] if not stem.is_empty() else sent


func _apply_wf_hint_tier(tier: int) -> void:
	var clamped := clampi(tier, 0, 3)
	if clamped <= _wf_hint_tier:
		return
	_wf_hint_tier = clamped
	var lines: Array[String] = []
	if _wf_hint_tier >= 1:
		lines.append("Part of speech: %s" % str(_current_entry.get("target_pos", "word form")))
	if _wf_hint_tier >= 2:
		lines.append("Affix: %s" % format_wf_affix_hint(_current_entry))
	if _wf_hint_tier >= 3:
		lines.append("Pattern: %s" % format_wf_pattern_hint(_target_word))
	word_forge_hint_label.text = "\n".join(lines)
	word_forge_hint_label.show()
	_update_hint_button_state()


func _trigger_solo_wf_auto_assist(tier: int) -> void:
	if tier <= _wf_hint_tier:
		return
	_auto_hints_used += 1
	_apply_wf_hint_tier(tier)
	_play_sfx(&"hint", 0.02)


func _on_hint_pressed() -> void:
	if not _round_active or MatchSession.is_mp_active or _is_hint_limit_reached():
		return
	if _is_word_formation_active():
		_manual_hints_used += 1
		_apply_wf_hint_tier(1)
		_focus_word_forge_input()
		Platform.trigger_haptic(&"tap")
		_play_sfx(&"hint", 0.02)
		return
	if _is_mini_game_active() and is_instance_valid(_active_board):
		if _active_board.trigger_solo_hint():
			_manual_hints_used += 1
			_update_hint_button_state()
			Platform.trigger_haptic(&"tap")
			_play_sfx(&"hint", 0.02)
		return
	var pick_info := MatchSession.pick_next_reveal_index("random", _revealed_positions, -1)
	var pick := int(pick_info.get("index", -1))
	if pick == -1:
		return
	_manual_hints_used += 1
	_hint_anim_shown = true
	_reveal_letter_at(pick, true)
	Platform.trigger_haptic(&"tap")
	_play_sfx(&"hint", 0.02)


func _trigger_solo_auto_assist() -> void:
	var mode := str(_active_settings.get("auto_assist_mode", "random"))
	var pick_info := MatchSession.pick_next_reveal_index(mode, _revealed_positions, _semi_cursor)
	var pick := int(pick_info.get("index", -1))
	if pick == -1:
		return
	_semi_cursor = int(pick_info.get("next_cursor", -1))
	_auto_assist_remaining -= 1
	_auto_hints_used += 1
	var show_anim := not _hint_anim_shown
	_hint_anim_shown = true
	_reveal_letter_at(pick, show_anim)
	_play_sfx(&"hint", 0.02)


func _on_skip_pressed() -> void:
	if not _round_active:
		return
	if MatchSession.is_mp_active:
		skip_button.disabled = true
		status_banner_label.text = "Skipped — waiting for opponent or timer..."
		status_banner_label.show()
		MatchSession.submit_skip()
	else:
		_finish_solo_turn(false, "Word Skipped", 0)


func _on_check_pressed() -> void:
	if not _round_active or _lockout_left > 0.0:
		return
	var gid := _get_current_game_id()
	var is_wf := (gid == "word_formation")
	var is_mini := not GameRegistry.is_word_game(gid)
	var guess := ""
	if is_wf:
		guess = word_forge_input.text.strip_edges()
	elif is_mini and is_instance_valid(_active_board):
		guess = _active_board.get_submission_payload().strip_edges()
	else:
		guess = _current_guess()

	if gid == "grid_hunt":
		_handle_grid_hunt_claim(guess)
		return
	if is_wf and guess.is_empty():
		status_banner_label.text = "Type your formed word first!"
		status_banner_label.show()
		_focus_word_forge_input()
		return
	if is_mini and guess.is_empty():
		status_banner_label.text = "Enter your move first!"
		status_banner_label.show()
		return
	if gid == "anagram" and guess.length() < _target_word.length():
		status_banner_label.text = "Fill all letter slots first!"
		status_banner_label.show()
		return

	if MatchSession.is_mp_active:
		if gid == "collocations":
			_mp_pending_choice = guess
		MatchSession.submit_guess(guess)
		return

	var vres := GameRegistry.validate_submission(gid, _current_entry, guess)
	var won := bool(vres.get("ok", false))
	if won:
		_streak += 1
		_best_streak = maxi(_best_streak, _streak)
		_solved_count += 1
		if _is_boss_round:
			_solved_boss = true
		var cefr_val := str(_current_entry.get("cefr", ""))
		if not cefr_val.is_empty() and not _solved_cefrs.has(cefr_val):
			_solved_cefrs.append(cefr_val)
		var pts := MatchSession.compute_turn_score(
			str(_current_entry.get("cefr", "B1")),
			true,
			_time_left,
			_streak,
			_manual_hints_used,
			_auto_hints_used,
			_is_boss_round
		)
		_score += pts
		Platform.trigger_haptic(&"success")
		_finish_solo_turn(true, "Correct! +%d pts" % pts, pts)
	else:
		_streak = 0
		Platform.trigger_haptic(&"error")
		_play_sfx(&"wrong")
		if gid == "collocations" and is_instance_valid(_active_board) and _active_board is CollocationsBoard:
			_solo_attempts_left -= 1
			_solo_round_had_miss = true
			(_active_board as CollocationsBoard).mark_wrong_choice(guess)
			_refresh_hud_counters()
			if _solo_attempts_left > 0:
				_solo_timer_paused = true
				if is_instance_valid(_remediation_overlay):
					_remediation_overlay.show_single_remediation(_current_entry, guess, SOLO_REMEDIATION_COOLDOWN_SEC)
				return
			(_active_board as CollocationsBoard).set_eliminated()
			_finish_solo_turn(false, "Missed Twice — Review Second Example", 0)
			return
		_lockout_left = LOCKOUT_SECONDS
		check_button.disabled = true
		if gid == "pattern_spark" and is_instance_valid(_active_board):
			_active_board.clear_input()
		var reason_txt := str(vres.get("reason", "Not quite!"))
		status_banner_label.text = "%s Wait %.1fs..." % [reason_txt, LOCKOUT_SECONDS]
		status_banner_label.show()
		_focus_word_forge_input()


func _on_solo_remediation_dismissed() -> void:
	if not _round_active:
		return
	_solo_timer_paused = false
	_update_hint_button_state()
	status_banner_label.text = "Attempt 2 of 2 — try the natural partner now!"
	status_banner_label.show()


func _handle_grid_hunt_claim(path_csv: String) -> void:
	if MatchSession.is_mp_active:
		MatchSession.send_game_action({"kind": "grid_claim", "payload": path_csv})
		if is_instance_valid(_active_board):
			_active_board.clear_input()
		return
	var path := GridHuntLogic.parse_path_csv(path_csv)
	var grid_raw: Variant = _current_entry.get("grid", [])
	var grid: Array = grid_raw if grid_raw is Array else []
	var vres := GridHuntLogic.validate_path(grid, path)
	if not bool(vres["ok"]):
		Platform.trigger_haptic(&"error")
		_play_sfx(&"wrong")
		status_banner_label.text = str(vres["reason"])
		status_banner_label.show()
		return
	var word_up := str(vres["word"]).to_upper()
	if _solo_claimed_words.has(word_up):
		Platform.trigger_haptic(&"error")
		status_banner_label.text = "'%s' already claimed!" % word_up
		status_banner_label.show()
		return
	_solo_claimed_words[word_up] = true
	var hit_bonus := GridHuntLogic.path_hits_bonus(path, int(_current_entry.get("bonus_idx", -1)))
	var pts := GridHuntLogic.score_word(word_up.length(), hit_bonus)
	_solo_grid_board_words.append(word_up)
	_solo_grid_board_pts += pts
	_solo_grid_total_words += 1
	_score += pts
	_streak += 1
	_best_streak = maxi(_best_streak, _streak)
	_refresh_hud_counters()
	Platform.trigger_haptic(&"success")
	_play_sfx(&"hint", 0.05)
	if is_instance_valid(_active_board) and _active_board is GridHuntBoard:
		(_active_board as GridHuntBoard).record_claimed_word(word_up, "You", pts)
		_active_board.clear_input()
	status_banner_label.text = "✔ Claimed %s (+%d pts)!" % [word_up, pts]
	status_banner_label.show()


func _finish_solo_turn(won: bool, headline: String, pts: int) -> void:
	_round_active = false
	_solo_timer_paused = false
	if word_forge_input != null:
		word_forge_input.editable = false
	if is_instance_valid(_active_board):
		_active_board.on_round_finished(won, _current_entry)
	Platform.record_word_result(str(_current_entry.get("id", "")), won and not _solo_round_had_miss)
	var cur_gid := _get_current_game_id({}, _current_entry)
	var b_stats := {}
	if cur_gid == "grid_hunt":
		b_stats = {1: {"name": "You", "words": _solo_grid_board_words.duplicate(), "points": _solo_grid_board_pts}}
	_session_history.append({
		"word": str(_current_entry.get("word", "")).to_upper(),
		"definition": get_entry_summary_desc(_current_entry),
		"cefr": str(_current_entry.get("cefr", "")),
		"solved": won,
		"points": _solo_grid_board_pts if cur_gid == "grid_hunt" else (pts if won else 0),
		"winner_name": "",
		"round_game_id": cur_gid,
		"round_index": _session_history.size() + 1,
		"board_words": _solo_grid_board_words.duplicate(),
		"board_points": _solo_grid_board_pts,
		"board_stats": b_stats,
	})
	if won:
		_play_fireworks()
	else:
		_streak = 0
	_refresh_hud_counters()
	_update_quit_button_state()
	_show_turn_feedback(headline, _current_entry, false, won)


func _show_turn_feedback(headline: String, entry: Dictionary, is_mp: bool, celebrate: bool = false) -> void:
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
	var gid := _get_current_game_id({}, entry)
	var is_word := GameRegistry.is_word_game(gid)
	if is_instance_valid(feedback_audio_button):
		feedback_audio_button.visible = is_word
	var word_up := str(entry.get("word", "")).to_upper()
	var ipa := str(entry.get("ipa", ""))
	if gid == "math_forge":
		word_info_label.text = "TARGET: %s" % str(entry.get("target", 24))
		example_rich_label.text = "Solution: [b][color=#FFD166]%s[/color][/b]" % str(entry.get("solution", ""))
	elif gid == "pattern_spark":
		word_info_label.text = "Sequence (%d steps)" % (entry.get("sequence", []) as Array).size()
		var seq_bb := str(entry.get("sequence_bbcode", ""))
		if seq_bb.is_empty():
			seq_bb = PatternSparkLogic.format_sequence_bbcode(PatternSparkLogic.expected_sequence(entry))
		example_rich_label.text = "Pattern: %s" % seq_bb
	elif gid == "grid_hunt":
		word_info_label.text = "Sprint Top Words"
		var s_arr: Variant = entry.get("sample_solutions", [])
		example_rich_label.text = "Examples: [b][color=#FFD166]%s[/color][/b]" % (", ".join(s_arr as Array) if s_arr is Array else "")
	elif gid == "collocations":
		word_info_label.text = str(entry.get("phrase", word_up))
		var ex1_filled := CollocationsLogic.format_filled_sentence(str(entry.get("sentence", "")), str(entry.get("word", "")), true)
		var ex2_filled := CollocationsLogic.format_second_example_bbcode(entry)
		var note_col := str(entry.get("note", "")).strip_edges()
		var lines_col: Array[String] = []
		lines_col.append(ex1_filled)
		lines_col.append("[b]2nd Example:[/b] %s" % ex2_filled)
		if not note_col.is_empty():
			lines_col.append("[color=#B8E994]Tip: %s[/color]" % note_col)
		var alts_col: Variant = entry.get("alt_answers", [])
		if alts_col is Array and not (alts_col as Array).is_empty():
			var alt_p: PackedStringArray = []
			for av: Variant in (alts_col as Array):
				alt_p.append(str(av))
			lines_col.append("[color=#A5F3FC]Also natural: %s[/color]" % ", ".join(alt_p))
		if bool(entry.get("repeat_scheduled", false)):
			lines_col.append("[color=#FDE047]🔁 Nobody solved — queued for Repeat Spotlight![/color]")
		example_rich_label.text = "\n".join(lines_col)
	else:
		word_info_label.text = "%s  %s" % [word_up, ipa]
		var sentence_raw := str(entry.get("sentence", ""))
		var grammar_note := str(entry.get("grammar_note", ""))
		if not sentence_raw.is_empty():
			var filled := sentence_raw.replace("______", "[b][color=#FFD166]%s[/color][/b]" % str(entry.get("word", "")))
			if not grammar_note.is_empty():
				example_rich_label.text = "%s\n[color=#B8E994]%s[/color]" % [filled, grammar_note]
			else:
				example_rich_label.text = filled
		else:
			var example := str(entry.get("example", ""))
			var lower_ex := example.to_lower()
			var lower_w := word_up.to_lower()
			var pos := lower_ex.find(lower_w)
			if pos != -1:
				var matched := example.substr(pos, lower_w.length())
				var highlighted := "%s[b][color=#FFD166]%s[/color][/b]%s" % [
					example.substr(0, pos),
					matched,
					example.substr(pos + lower_w.length()),
				]
				example_rich_label.text = "Example: %s" % highlighted
			else:
				example_rich_label.text = "Example: %s" % example

	var top_gid := str(_active_settings.get("game_type", gid))
	var next_base := GameRegistry.get_next_label("family_medley") if GameRegistry.is_medley_mode(top_gid) else GameRegistry.get_next_label(gid)
	if is_mp:
		var is_host := MatchSession.is_authority_host()
		next_word_button.text = "%s Now →" % next_base if is_host else "%s Starting Soon..." % next_base
		next_word_button.disabled = not is_host
	else:
		var is_last := (not _is_endless_mode) and (_current_word_idx >= _session_words.size() - 1)
		next_word_button.text = "See Summary →" if is_last else "%s →" % next_base
		next_word_button.disabled = false
	if not next_word_button.disabled:
		next_word_button.grab_focus()


func _on_next_word_pressed() -> void:
	if MatchSession.is_mp_active:
		MatchSession.request_next_round()
	else:
		_advance_solo_word()


func _show_solo_summary() -> void:
	_round_active = false
	var played_count := _session_history.size() if _is_endless_mode else _session_words.size()
	var top_gid := str(_active_settings.get("game_type", "anagram"))
	var topic_list := _normalize_filter_list(_active_settings.get("topic", "All"))
	var topic_used := topic_list[0] if topic_list.size() == 1 else "All"
	var unlocked := Platform.record_session_summary(_score, _best_streak, _solved_count, maxi(1, played_count), topic_used, _solved_boss, _solved_cefrs)
	_stats = Platform.load_stats()
	relay_url_edit.text = Platform.get_saved_relay_url()
	_refresh_best_stats_label()

	summary_title_label.text = "Endless Run Complete!" if _is_endless_mode else "Session Complete!"
	final_score_label.text = "Final Score: %d pts" % _score
	best_streak_label.text = "Best Streak: 🔥 %d" % _best_streak
	if top_gid == "grid_hunt":
		accuracy_label.text = "Words Found: %d across %d Board%s" % [_solo_grid_total_words, played_count, "" if played_count == 1 else "s"]
	elif GameRegistry.is_word_game(top_gid):
		accuracy_label.text = "Words Solved: %d / %d" % [_solved_count, played_count]
	else:
		accuracy_label.text = "Rounds Won: %d / %d" % [_solved_count, played_count]

	var reward_parts: Array[String] = []
	if topic_used != "All" and topic_used != "Review Missed":
		var stars := int((_stats.get("topic_stars", {}) as Dictionary).get(topic_used, 0))
		if stars > 0:
			reward_parts.append("%s Stars: %s" % [topic_used, "⭐".repeat(stars)])
	for bid: String in unlocked:
		reward_parts.append("🏅 Unlocked: %s" % str(Platform.BADGE_NAMES.get(bid, bid)))
	if reward_parts.is_empty():
		rewards_label.hide()
	else:
		rewards_label.text = "  •  ".join(reward_parts)
		rewards_label.show()

	mp_standings_label.hide()
	_populate_summary_words()
	play_again_button.show()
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


static func format_grid_board_summary(board_item: Dictionary, board_num: int, final_players: Dictionary = {}) -> Dictionary:
	var b_stats: Variant = board_item.get("board_stats", {})
	var lines: Array[String] = []
	var total_words := 0
	var total_pts := 0
	if b_stats is Dictionary and not (b_stats as Dictionary).is_empty():
		var rows: Array[Dictionary] = []
		for pid_v: Variant in (b_stats as Dictionary).keys():
			var rec: Dictionary = ((b_stats as Dictionary)[pid_v] as Dictionary)
			var w_raw: Variant = rec.get("words", [])
			var w_list: Array[String] = []
			if w_raw is Array:
				for w: Variant in (w_raw as Array):
					w_list.append(str(w))
			var pts := int(rec.get("points", 0))
			var pid_int := int(pid_v)
			var p_info: Variant = final_players.get(pid_int, final_players.get(str(pid_int), {}))
			var left_tag := " (Left)" if (p_info is Dictionary and bool((p_info as Dictionary).get("left", false))) else ""
			var pname := str(rec.get("name", "Player")) + left_tag
			total_words += w_list.size()
			total_pts += pts
			rows.append({"name": pname, "words": w_list, "points": pts})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["points"]) > int(b["points"])
		)
		for row: Dictionary in rows:
			var wl: Array = row["words"]
			var wtxt := ", ".join(wl) if not wl.is_empty() else "None"
			lines.append("%s: %d word%s (+%d pts) — %s" % [str(row["name"]), wl.size(), "" if wl.size() == 1 else "s", int(row["points"]), wtxt])
	else:
		var bw_raw: Variant = board_item.get("board_words", [])
		var bw_list: Array[String] = []
		if bw_raw is Array:
			for w: Variant in (bw_raw as Array):
				bw_list.append(str(w))
		total_words = bw_list.size()
		total_pts = int(board_item.get("board_points", board_item.get("points", 0)))
		var wtxt := ", ".join(bw_list) if not bw_list.is_empty() else "None"
		lines.append("Found %d word%s (+%d pts) — %s" % [total_words, "" if total_words == 1 else "s", total_pts, wtxt])
	return {
		"header": "🔎 Board %d • %d word%s • +%d pts" % [board_num, total_words, "" if total_words == 1 else "s", total_pts],
		"body": "\n".join(lines),
		"any_solved": total_words > 0,
	}


func _populate_summary_words(final_players: Dictionary = {}) -> void:
	for child: Node in summary_words_vbox.get_children():
		child.queue_free()

	var top_gid := str(_active_settings.get("game_type", "anagram"))
	var preserve_order := (top_gid == "grid_hunt" or GameRegistry.is_medley_mode(top_gid))
	var ordered: Array[Dictionary] = _session_history.duplicate(true) if preserve_order else sort_summary_words(_session_history)
	summary_words_title.visible = not ordered.is_empty()
	summary_words_vbox.visible = not ordered.is_empty()

	var board_counter := 0
	for i: int in range(ordered.size()):
		var item: Dictionary = ordered[i]
		var rgid := str(item.get("round_game_id", top_gid))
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

		if rgid == "grid_hunt":
			board_counter += 1
			var bnum := int(item.get("round_index", board_counter)) if top_gid != "grid_hunt" else board_counter
			var gsum := format_grid_board_summary(item, bnum, final_players)
			var any_ok := bool(gsum["any_solved"])
			header.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68) if any_ok else Color(1.0, 0.44, 0.44))
			header.text = str(gsum["header"])
			def_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED if any_ok else Color(1.0, 0.72, 0.72))
			def_lbl.text = str(gsum["body"])
		else:
			var word_up := str(item.get("word", "")).to_upper()
			var cefr := str(item.get("cefr", ""))
			var pts := int(item.get("points", 0))
			var solved := bool(item.get("solved", false))
			var solver := str(item.get("winner_name", ""))
			var def_text := str(item.get("definition", ""))
			var spec := GameRegistry.get_spec(rgid)
			var prefix_icon := "%s " % str(spec.get("icon", "")) if GameRegistry.is_medley_mode(top_gid) else ""
			var tag_info := cefr if not cefr.is_empty() else str(spec.get("title", ""))
			if not solved:
				header.add_theme_color_override("font_color", Color(1.0, 0.44, 0.44))
				header.text = "✘ %s%s (%s • 0 pts)" % [prefix_icon, word_up, tag_info]
			else:
				header.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
				var by_str := " • %s" % solver if not solver.is_empty() else ""
				header.text = "✔ %s%s (%s • +%d pts%s)" % [prefix_icon, word_up, tag_info, pts, by_str]
			def_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.72) if not solved else GameUITheme.COL_TEXT_MUTED)
			def_lbl.text = def_text

		vb.add_child(header)
		vb.add_child(def_lbl)
		summary_words_vbox.add_child(card)


func _record_best_stats(session_score: int, session_streak: int) -> void:
	Platform.record_session_summary(session_score, session_streak, _solved_count, maxi(1, _session_history.size()), "All", _solved_boss, _solved_cefrs)
	_stats = Platform.load_stats()
	relay_url_edit.text = Platform.get_saved_relay_url()
	_refresh_best_stats_label()


func _refresh_best_stats_label() -> void:
	var mastered := Platform.get_mastered_count()
	best_stats_label.text = "Best: %d pts | 🔥 %d | ⭐ %d" % [int(_stats.get("best_score", 0)), int(_stats.get("best_streak", 0)), mastered]


func _refresh_hud_counters() -> void:
	streak_label.text = "🔥 %d" % _streak
	score_label.text = "Score: %d" % _score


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
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	quit_confirm_overlay.show()
	cancel_quit_btn.grab_focus()


func _on_cancel_quit_pressed() -> void:
	quit_confirm_overlay.hide()
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	quit_match_button.grab_focus()


func _on_confirm_quit_pressed() -> void:
	quit_confirm_overlay.hide()
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_round_active = false
	_lockout_left = 0.0
	if not MatchSession.is_mp_active and _is_endless_mode:
		_show_solo_summary()
		return
	_is_endless_mode = false
	if MatchSession.is_mp_active:
		MatchSession.leave_room()
	_set_play_mode(PlayMode.SOLO)
	_show_screen(&"setup")


func _on_help_pressed(source_btn: Button = null, game_id_override: String = "") -> void:
	_help_return_btn = source_btn
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var guide_id := game_id_override if not game_id_override.is_empty() else game_type_to_id(_game_type)
	how_to_play_panel.call("open_guide", guide_id)


func _on_help_closed() -> void:
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	if game_view.visible and _round_active:
		if _is_word_formation_active():
			_focus_word_forge_input()
			return
		for tile_item: Dictionary in _tiles:
			if not bool(tile_item["used"]):
				(tile_item["btn"] as Button).grab_focus()
				return
	if is_instance_valid(_help_return_btn) and _help_return_btn.is_visible_in_tree():
		_help_return_btn.grab_focus()
	elif setup_view.visible and is_instance_valid(setup_help_btn):
		setup_help_btn.grab_focus()
	elif game_view.visible and is_instance_valid(game_help_btn):
		game_help_btn.grab_focus()


func _on_word_book_pressed() -> void:
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	word_book_panel.call("open_book", _word_bank, Platform.get_word_mastery_map())


func _on_settings_pressed() -> void:
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	settings_panel.call("open_with_settings", Platform.get_settings())


func _on_modal_closed(restore_btn: Button) -> void:
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	if is_instance_valid(restore_btn):
		restore_btn.grab_focus()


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
			safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
			safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
			rematch_notice_title.text = "Inviting Players..."
			rematch_notice_body.text = "Asking connected players to play again..."
			rematch_notice_ok_btn.hide()
			rematch_notice_overlay.show()
			MatchSession.request_rematch(_gather_settings())
		else:
			_show_screen(&"setup")
	else:
		_start_solo_session()


func _on_mp_rematch_requested(host_name: String, inv_settings: Dictionary) -> void:
	if _remediation_overlay != null and _remediation_overlay.visible:
		_queued_rematch_invite = {"host_name": host_name, "settings": inv_settings.duplicate(true)}
		return
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	rematch_invite_body.text = "%s wants to play again!\nRules: %s" % [host_name, MatchSession.format_settings_summary(inv_settings)]
	rematch_confirm_overlay.show()
	accept_rematch_btn.grab_focus()


func _on_accept_rematch_pressed() -> void:
	rematch_confirm_overlay.hide()
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	summary_title_label.text = "Accepted! Waiting for Host to start..."
	play_again_button.hide()
	MatchSession.respond_rematch(true)


func _on_decline_rematch_pressed() -> void:
	rematch_confirm_overlay.hide()
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_pending_decline_exit = true
	MatchSession.respond_rematch(false)
	if is_inside_tree():
		var self_ref: WeakRef = weakref(self)
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			var inst: Variant = self_ref.get_ref()
			if inst is Node and is_instance_valid(inst) and inst._pending_decline_exit and (inst as Node).is_inside_tree():
				inst._pending_decline_exit = false
				if MatchSession.is_mp_active:
					MatchSession.leave_room()
				inst._on_mp_session_aborted("You exited the multiplayer rematch.")
		)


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
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	var queue := _build_queue_for_settings(settings, int(settings.get("session_length", 5)), false, 0)
	MatchSession.start_match(queue, settings)


func _on_mp_rematch_cancelled(reason: String) -> void:
	_rematch_cancelled_exit = true
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	rematch_notice_title.text = "Rematch Ended"
	rematch_notice_body.text = reason
	rematch_notice_ok_btn.show()
	rematch_notice_overlay.show()
	rematch_notice_ok_btn.grab_focus()


func _on_rematch_notice_ok_pressed() -> void:
	rematch_notice_overlay.hide()
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	if _rematch_cancelled_exit:
		_rematch_cancelled_exit = false
		var reason := rematch_notice_body.text
		if MatchSession.is_mp_active:
			MatchSession.leave_room()
		_set_play_mode(PlayMode.SOLO)
		lobby_status_label.text = reason
		_show_screen(&"setup")


func _on_change_filters_pressed() -> void:
	if MatchSession.is_mp_active:
		MatchSession.leave_room()
		_set_play_mode(PlayMode.SOLO)
	_show_screen(&"setup")


# --- Multiplayer event handlers ---

func _on_mp_round_started(round_idx: int, total_rounds: int, word_entry: Dictionary, scrambled: Array, is_boss: bool, settings: Dictionary) -> void:
	_is_endless_mode = false
	_mp_pending_choice = ""
	_mp_round_missed_choice = ""
	if round_idx == 0:
		_solo_grid_total_words = 0
		_is_mp_reconnecting = false
		_session_history.clear()
		_mp_personal_missed.clear()
		_mp_post_match_pending_summary.clear()
		_queued_rematch_invite.clear()
		if is_instance_valid(_remediation_overlay):
			_remediation_overlay.hide()
		_clear_summary_cards()
		_score = 0
		_streak = 0
		_best_streak = 0
		_solved_count = 0
		_solved_boss = false
		_solved_cefrs.clear()
		var wid := str(word_entry.get("id", ""))
		if not wid.is_empty():
			_recent_word_ids.erase(wid)
			_recent_word_ids.append(wid)
	_show_screen(&"game")
	mp_score_strip.show()
	_refresh_mp_strip()
	_begin_turn_ui(round_idx, total_rounds, word_entry, scrambled, is_boss, settings)
	if round_idx == 0 and not _last_rematch_notice.is_empty():
		status_banner_label.text = _last_rematch_notice
		status_banner_label.show()
		_last_rematch_notice = ""


func _on_mp_timer_synced(time_left: float, total_time: float) -> void:
	_total_time = total_time
	_time_left = time_left
	_update_timer_ui()
	_update_quit_button_state()


func _on_mp_auto_assist(slot_index: int, _letter: String) -> void:
	if not _round_active:
		return
	_auto_hints_used += 1
	if _is_word_formation_active():
		_apply_wf_hint_tier(slot_index)
		_play_sfx(&"hint", 0.02)
		return
	var show_anim := not _hint_anim_shown
	_hint_anim_shown = true
	_reveal_letter_at(slot_index, show_anim)
	_play_sfx(&"hint", 0.02)


func _on_mp_player_penalized(peer_id: int, attempts_or_hearts: int, lockout_sec: float) -> void:
	var my_id := MatchSession.get_local_peer_id()
	if peer_id == my_id:
		_streak = 0
		_refresh_hud_counters()
		Platform.trigger_haptic(&"error")
		_play_sfx(&"wrong")
		_lockout_left = lockout_sec if lockout_sec > 0.0 else LOCKOUT_SECONDS
		if _get_current_game_id() == "collocations" and is_instance_valid(_active_board) and _active_board is CollocationsBoard:
			var cb := _active_board as CollocationsBoard
			if not _mp_pending_choice.is_empty():
				cb.mark_wrong_choice(_mp_pending_choice)
				_mp_round_missed_choice = _mp_pending_choice
				_mp_pending_choice = ""
			if attempts_or_hearts <= 0:
				cb.set_eliminated()
				status_banner_label.text = "Wrong twice — watching others finish this round!"
			else:
				cb.set_locked_out(_lockout_left)
				status_banner_label.text = "Wrong! Locked %.1fs (1 try left)" % _lockout_left
			status_banner_label.show()
		else:
			check_button.disabled = true
			status_banner_label.text = "Wrong! Wait %.1fs..." % _lockout_left
			status_banner_label.show()
	_refresh_mp_strip()


func _on_mp_game_event_received(event: Dictionary) -> void:
	if is_instance_valid(_active_board):
		_active_board.on_server_event(event)
	var kind := str(event.get("kind", ""))
	if kind == "grid_claim":
		_refresh_mp_strip()
		if int(event.get("owner_id", 0)) == MatchSession.get_local_peer_id():
			Platform.trigger_haptic(&"success")
			_play_sfx(&"hint", 0.05)
			status_banner_label.text = "✔ You claimed %s (+%d pts)!" % [str(event.get("word", "")), int(event.get("points", 0))]
			status_banner_label.show()
	elif kind == "grid_rejected":
		if int(event.get("peer_id", 0)) == MatchSession.get_local_peer_id():
			Platform.trigger_haptic(&"error")
			_play_sfx(&"wrong")
			status_banner_label.text = str(event.get("reason", "Invalid claim!"))
			status_banner_label.show()


func _on_mp_round_finished(winner_id: int, winner_name: String, points_awarded: int, reason: String, scores: Dictionary, streaks: Dictionary, _hearts: Dictionary, word_entry: Dictionary) -> void:
	_round_active = false
	_solo_timer_paused = false
	if word_forge_input != null:
		word_forge_input.editable = false
	if is_instance_valid(_active_board):
		_active_board.on_round_finished(winner_id == MatchSession.get_local_peer_id(), word_entry)
	var my_id := MatchSession.get_local_peer_id()
	_score = int(scores.get(my_id, _score))
	_streak = int(streaks.get(my_id, 0))
	_best_streak = maxi(_best_streak, _streak)
	var i_won := (winner_id == my_id)
	var i_missed := not _mp_round_missed_choice.is_empty()
	Platform.record_word_result(str(word_entry.get("id", "")), i_won and not i_missed)
	var rgid := _get_current_game_id({}, word_entry)
	if rgid == "collocations" and i_missed and winner_id > 0 and not i_won and not bool(word_entry.get("repeat_scheduled", false)):
		var miss_copy := word_entry.duplicate(true)
		miss_copy["chosen_wrong"] = _mp_round_missed_choice
		_mp_personal_missed.append(miss_copy)
	_mp_round_missed_choice = ""
	_mp_pending_choice = ""
	if rgid == "grid_hunt":
		_solo_grid_total_words += _solo_grid_board_words.size()
	_session_history.append({
		"word": str(word_entry.get("word", "")).to_upper(),
		"definition": get_entry_summary_desc(word_entry),
		"cefr": str(word_entry.get("cefr", "")),
		"solved": winner_id > 0,
		"points": points_awarded if winner_id > 0 else 0,
		"winner_name": winner_name if winner_id > 0 else "",
		"round_game_id": rgid,
		"round_index": _session_history.size() + 1,
		"board_stats": word_entry.get("board_stats", {}),
	})
	if i_won:
		_solved_count += 1
		if _is_boss_round:
			_solved_boss = true
		var cefr_val := str(word_entry.get("cefr", ""))
		if not cefr_val.is_empty() and not _solved_cefrs.has(cefr_val):
			_solved_cefrs.append(cefr_val)
		Platform.trigger_haptic(&"success")
		_play_fireworks()

	_refresh_hud_counters()
	_refresh_mp_strip()
	_update_quit_button_state()

	var headline := ""
	if winner_id == my_id:
		headline = "You finished first! +%d pts" % points_awarded
	elif winner_id > 0:
		headline = "%s won the round! (+%d pts)" % [winner_name, points_awarded]
	elif reason == "timeout":
		headline = "Time's Up! (0 pts)"
	else:
		headline = "Round Ended (%s)" % reason
	_show_turn_feedback(headline, word_entry, true, i_won)


func _on_mp_match_ended(scores: Dictionary, streaks: Dictionary, _final_hearts: Dictionary, final_players: Dictionary, reason: String) -> void:
	if _round_active and not _current_entry.is_empty():
		var cur_word := str(_current_entry.get("word", "")).to_upper()
		var already := false
		for h_item: Dictionary in _session_history:
			if str(h_item.get("word", "")) == cur_word:
				already = true
				break
		if not already:
			var end_gid := _get_current_game_id({}, _current_entry)
			_session_history.append({
				"word": cur_word,
				"definition": get_entry_summary_desc(_current_entry),
				"cefr": str(_current_entry.get("cefr", "")),
				"solved": false,
				"points": 0,
				"winner_name": "",
				"round_game_id": end_gid,
				"round_index": _session_history.size() + 1,
				"board_stats": _current_entry.get("board_stats", {}),
			})
	_round_active = false
	var my_id := MatchSession.get_local_peer_id()
	_score = int(scores.get(my_id, _score))
	_best_streak = maxi(_best_streak, int(streaks.get(my_id, _best_streak)))
	_record_best_stats(_score, _best_streak)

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

	var top_gid := str(_active_settings.get("game_type", "anagram"))
	var stat_verb := "Found" if top_gid == "grid_hunt" else "Solved"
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

	var winner_label := str(final_players.get(best_pid, {}).get("name", "Winner"))
	summary_title_label.text = "%s Wins! (%s)" % [winner_label, reason]
	final_score_label.text = "Your Final Score: %d pts" % _score
	best_streak_label.text = "Your Best Streak: 🔥 %d" % _best_streak
	var my_sw_raw: Variant = final_players.get(my_id, final_players.get(str(my_id), {})).get("solved_words", [])
	var my_sw_count := (my_sw_raw as Array).size() if my_sw_raw is Array else _solo_grid_total_words
	if top_gid == "grid_hunt":
		accuracy_label.text = "Boards Played: %d  •  Words You Found: %d" % [maxi(1, _session_history.size()), my_sw_count]
	else:
		accuracy_label.text = "Rounds You Won: %d" % _solved_count
	mp_standings_label.text = "Standings:\n" + "\n".join(lines)
	mp_standings_label.show()
	rewards_label.hide()
	_populate_summary_words(final_players)
	play_again_button.visible = MatchSession.is_authority_host()
	if not _mp_personal_missed.is_empty() and is_instance_valid(_remediation_overlay):
		_mp_post_match_pending_summary = final_players.duplicate(true)
		_remediation_overlay.show_post_match_queue(_mp_personal_missed, MP_POST_MATCH_REMEDIATION_COOLDOWN_SEC)
		return
	_show_screen(&"summary")


func _on_mp_remediation_queue_finished() -> void:
	_mp_personal_missed.clear()
	_mp_post_match_pending_summary.clear()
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
	_mp_personal_missed.clear()
	_mp_post_match_pending_summary.clear()
	_queued_rematch_invite.clear()
	if is_instance_valid(_remediation_overlay):
		_remediation_overlay.hide()
	_clear_fireworks()
	rematch_confirm_overlay.hide()
	rematch_notice_overlay.hide()
	safe_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	safe_margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_round_active = false
	_set_play_mode(PlayMode.SOLO)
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
