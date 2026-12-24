# res://tests/test_runner.gd
# Run: godot --headless --path . --script res://tests/test_runner.gd
extends SceneTree

const GpgsBridgeScript = preload("res://platform/gpgs_service.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	await process_frame
	for t: String in [
		"test_words_schema",
		"test_session_selection",
		"test_scoring_and_boss",
		"test_semi_order_auto_assist",
		"test_room_code_codec",
		"test_platform_safe_area_and_save",
		"test_sound_bank_and_mute",
		"test_hint_quit_and_join_clear",
		"test_five_word_solo_loop",
		"test_expanded_word_bank_and_review",
		"test_v2_save_migration_and_mastery",
		"test_word_book_and_settings_panels",
		"test_deep_link_parser",
		"test_mp_ui_constraints",
		"test_summary_order_filters_font_and_mp_leaver",
		"test_how_to_play_modal",
		"test_multi_filters_lengths_and_rng",
		"test_solo_hint_fifty_percent_cap",
		"test_mobile_keyboard_and_rematch_flow",
		"test_store_release_readiness",
		"test_gpgs_integration",
		"test_word_formation_hub_mode",
		"test_dry_registry_and_shared_widgets",
		"test_math_forge_solver_and_game",
		"test_pattern_spark_sequence_and_game",
		"test_grid_hunt_board_and_multi_claim",
		"test_polish_kb_and_family_medley",
		"test_reconnect_and_deferred_save",
		"test_collocations_game_and_remediation",
	]:
		var ok: Variant = await call(t)
		if ok != true:
			failed += 1
			push_error("FAIL %s: did not finish cleanly" % t)
	await process_frame
	await process_frame
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), 0, "Zero orphan nodes remain before test exit")
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, str(expected), str(actual)])


func test_words_schema() -> bool:
	var main_script: Script = load("res://main.gd")
	var words: Array[Dictionary] = main_script.load_words_from_file("res://data/words.json")
	assert_true(words.size() >= 15, "words.json has >= 15 entries")
	var valid := true
	for w: Dictionary in words:
		for req: String in ["id", "word", "cefr", "topic", "ipa", "definition", "synonym_hint", "example", "distractors"]:
			if not w.has(req):
				valid = false
				push_error("Missing key %s in word %s" % [req, str(w.get("id", "?"))])
	assert_true(valid, "all word entries contain required schema keys")
	return true


func test_session_selection() -> bool:
	var main_script: Script = load("res://main.gd")
	var words: Array[Dictionary] = main_script.load_words_from_file("res://data/words.json")
	var five: Array[Dictionary] = main_script.select_session_words(words, "All", "All", 5)
	assert_eq(five.size(), 5, "select_session_words returns 5 words")
	assert_true(bool(five[4].get("boss_eligible", false)), "5th word is boss_eligible")
	var ten: Array[Dictionary] = main_script.select_session_words(words, "B2", "All", 10)
	assert_eq(ten.size(), 10, "select_session_words falls back cleanly to fill 10 words")
	return true


func test_scoring_and_boss() -> bool:
	var mp_session: Node = root.get_node("MatchSession")
	var s_normal: int = mp_session.call("compute_turn_score", "B1", true, 10.0, 2, 3, 1, false)
	# 100 + 50 + 50 - 0 (manual hints free) - 10 = 190
	assert_eq(s_normal, 190, "normal score formula (hints subtract 0 pts)")
	var s_untimed: int = mp_session.call("compute_turn_score", "B1", false, 10.0, 1, 2, 0, false)
	# 100 + 0 + 25 = 125
	assert_eq(s_untimed, 125, "untimed score excludes time bonus and hint penalty")
	var s_boss: int = mp_session.call("compute_turn_score", "C2", true, 0.0, 1, 10, 25, true)
	# floored to 25 * 2 = 50
	assert_eq(s_boss, 50, "boss floor and 2x multiplier")
	return true


func test_semi_order_auto_assist() -> bool:
	var mp_session: Node = root.get_node("MatchSession")
	var revealed: Array[bool] = [false, false, false, false, false]
	# Start at cursor 3 -> reveals 3, next_cursor 4; then 4 -> next_cursor 5 (out of bounds);
	# next call must pick a random unrevealed index from {0, 1, 2}.
	var r1: Dictionary = mp_session.call("pick_next_reveal_index", "semi_order", revealed, 3)
	assert_eq(int(r1["index"]), 3, "semi_order uses cursor 3")
	revealed[3] = true
	var r2: Dictionary = mp_session.call("pick_next_reveal_index", "semi_order", revealed, int(r1["next_cursor"]))
	assert_eq(int(r2["index"]), 4, "semi_order advances in order to 4")
	revealed[4] = true
	var r3: Dictionary = mp_session.call("pick_next_reveal_index", "semi_order", revealed, int(r2["next_cursor"]))
	var idx3: int = int(r3["index"])
	assert_true(idx3 >= 0 and idx3 <= 2, "semi_order wraps to another random unrevealed position when out of positions")
	return true


func test_room_code_codec() -> bool:
	var mp_session: Node = root.get_node("MatchSession")
	var code: String = mp_session.call("encode_room_code", "127.0.0.1", 7000)
	var decoded: Dictionary = mp_session.call("decode_room_code", code)
	assert_eq(str(decoded.get("ip", "")), "127.0.0.1", "room code ip roundtrip")
	assert_eq(int(decoded.get("port", 0)), 7000, "room code port roundtrip")
	var direct: Dictionary = mp_session.call("decode_room_code", "192.168.1.42:7123")
	assert_eq(str(direct.get("ip", "")), "192.168.1.42", "direct ip:port decode")
	assert_eq(int(direct.get("port", 0)), 7123, "direct port decode")
	return true


func test_platform_safe_area_and_save() -> bool:
	var platform: Node = root.get_node("Platform")
	platform.call("set_simulated_safe_area", {"left": 10, "top": 44, "right": 10, "bottom": 34})
	var m: Dictionary = platform.call("get_safe_area_margins")
	assert_eq(int(m.get("top", 0)), 44, "simulated top safe area inset")
	platform.call("set_simulated_safe_area", {})

	var stats := {"best_score": 420, "best_streak": 4, "sessions_played": 2}
	assert_eq(platform.call("save_stats", stats), OK, "atomic save to user://")
	var loaded: Dictionary = platform.call("load_stats")
	assert_eq(int(loaded.get("best_score", 0)), 420, "loaded best_score matches")
	assert_eq(int(loaded.get("best_streak", 0)), 4, "loaded best_streak matches")
	return true


func test_sound_bank_and_mute() -> bool:
	var sb_script: Script = load("res://audio/sound_bank.gd")
	var bank: Dictionary = sb_script.build_all()
	for sfx_name: StringName in [&"tap", &"undo", &"hint", &"wrong", &"boss", &"win_fanfare", &"firework_pop", &"voice_cue", &"chill_bgm"]:
		assert_true(bank.has(sfx_name) and bank[sfx_name] is AudioStreamWAV, "SoundBank includes %s" % sfx_name)
		var wav_item := bank[sfx_name] as AudioStreamWAV
		assert_true(wav_item.data.size() > 32 and wav_item.data.size() % 2 == 0, "%s PCM size valid & aligned" % sfx_name)
	var bgm: AudioStreamWAV = bank[&"chill_bgm"] as AudioStreamWAV
	var bgm_frames: int = bgm.data.size() / 2
	assert_eq(bgm.loop_mode, AudioStreamWAV.LOOP_FORWARD, "chill_bgm loops forward")
	assert_true(bgm.loop_begin >= 0 and bgm.loop_end <= bgm_frames - 8, "chill_bgm loop_end (%d) keeps >= 8 guard frames inside buffer (%d)" % [bgm.loop_end, bgm_frames])

	var theme_script: Script = load("res://ui/ui_theme.gd")
	var built_theme: Theme = theme_script.build_theme(1.0)
	var vbar_sb := built_theme.get_stylebox("scroll", "VScrollBar")
	assert_true(vbar_sb != null and (vbar_sb.content_margin_left + vbar_sb.content_margin_right) >= 24.0, "VScrollBar width >= 24px for mobile")
	var platform: Node = root.get_node("Platform")
	platform.call("set_sound_muted", true)
	assert_true(bool(platform.call("is_sound_muted")), "Master bus mutes")
	platform.call("set_sound_muted", false)
	assert_true(not bool(platform.call("is_sound_muted")), "Master bus unmutes")
	return true


func test_hint_quit_and_join_clear() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# Join Room should clear any leftover code after Host mode
	scene._set_play_mode(scene.PlayMode.HOST_MP)
	scene.join_code_edit.text = "7F000001-1B58"
	scene._set_play_mode(scene.PlayMode.JOIN_MP)
	assert_eq(scene.join_code_edit.text, "", "Join Room clears room code input")

	# Timed game disables Quit button while timer is running; Clue/Penalty/Countdown/Diamond controls removed
	assert_true(scene.get_node_or_null("%ClueOption") == null, "ClueOption removed")
	assert_true(scene.get_node_or_null("%WrongPenaltyOption") == null, "WrongPenaltyOption removed")
	assert_true(scene.get_node_or_null("%TimerEnabledCheck") == null, "TimerEnabledCheck removed")
	assert_true(scene.get_node_or_null("%LivesHBox") == null, "LivesHBox / Diamonds removed")
	assert_eq((scene.get_node("%TimerDurationLabel") as Label).text, "Game Mode", "TimerDurationLabel renamed to Game Mode")

	scene._set_play_mode(scene.PlayMode.SOLO)
	scene.set_cefr_selection("B2")
	scene.timer_duration_option.select(0)  # 10s
	scene._on_start_pressed()
	await process_frame
	# Ensure a >=7-letter word so 2 auto-assists + 1 manual hint stays < 50%
	var long_entry: Dictionary = {}
	for w: Dictionary in scene._word_bank:
		if str(w.get("word", "")).length() >= 7:
			long_entry = w
			break
	if not long_entry.is_empty():
		var mp_session: Node = root.get_node("MatchSession")
		var long_word := str(long_entry.get("word", "")).to_upper()
		var long_scram: Array = mp_session.call("build_scrambled_letters", long_word, [], false)
		scene._begin_turn_ui(0, 5, long_entry, long_scram, false, scene._gather_settings())
		await process_frame

	assert_eq(scene.timer_duration_option.get_item_id(0), 10, "timer option 0 is 10s")
	assert_eq(scene.timer_duration_option.get_item_id(1), 20, "timer option 1 is 20s")
	assert_eq(scene.timer_duration_option.get_item_id(2), 30, "timer option 2 is 30s")
	assert_true(scene.definition_label.visible and scene.secondary_clue_label.visible, "Both clues shown automatically")
	assert_true(scene.get_node_or_null("%QuickTypeHBox") == null, "QuickTypeHBox removed")
	assert_eq(scene.clear_button.get_parent(), scene.action_hbox, "Clear button moved outside Answer Row")
	assert_true(scene.quit_match_button.disabled, "Quit button disabled while timer is running")

	# Keyboard typing selects even the 1st focused tile and removes its letter from tilebank
	var first_tile_btn: Button = scene._tiles[0]["btn"] as Button
	assert_true(first_tile_btn.has_focus(), "1st tile starts with focus")
	var tile0_letter: String = str(scene._tiles[0]["letter"])
	var tile0_ev := InputEventKey.new()
	tile0_ev.pressed = true
	tile0_ev.unicode = tile0_letter.unicode_at(0)
	scene._unhandled_input(tile0_ev)
	assert_true(bool(scene._tiles[0]["used"]), "Keyboard typing marks 1st tile used")
	assert_true(first_tile_btn.disabled, "1st tile disabled after keyboard select")
	assert_eq(first_tile_btn.text, "", "1st tile letter removed from tilebank")
	assert_true(not first_tile_btn.has_focus(), "Focus cleared from used 1st tile")

	var bs_ev := InputEventKey.new()
	bs_ev.pressed = true
	bs_ev.keycode = KEY_BACKSPACE
	scene._unhandled_input(bs_ev)
	assert_eq(scene._current_guess(), "", "Backspace removes last typed letter")
	assert_eq(first_tile_btn.text, tile0_letter, "Backspace restores 1st tile letter to tilebank")

	scene._unhandled_input(tile0_ev)
	var del_ev := InputEventKey.new()
	del_ev.pressed = true
	del_ev.keycode = KEY_DELETE
	scene._unhandled_input(del_ev)
	assert_eq(scene._current_guess(), "", "Delete removes last typed letter")

	# 1st auto-assist reveals with circle animation; 2nd auto-assist does NOT animate; manual Hint DOES animate
	scene._trigger_solo_auto_assist()
	assert_true(scene.hint_row.visible, "Hint row with 'Hint:' prefix shown on auto-assist")
	assert_eq(scene._current_guess(), "", "Auto-assist does not insert letter into answer slots")
	var rings_after_first := _count_hint_rings(scene.hint_letters_flow)
	assert_eq(rings_after_first, 1, "1st revealed letter spawns circle animation")

	scene._trigger_solo_auto_assist()
	var rings_after_second := _count_hint_rings(scene.hint_letters_flow)
	assert_eq(rings_after_second, 1, "2nd auto-assist letter does not spawn extra circle animation")

	scene._on_hint_pressed()
	var rings_after_manual := _count_hint_rings(scene.hint_letters_flow)
	assert_eq(rings_after_manual, 2, "Manual Hint click always spawns circle animation")

	# Wrong check triggers 2.0s lockout; skipping enables Quit -> Setup; Endless Finish opens Summary
	var target_w: String = scene._target_word
	for k: int in range(target_w.length()):
		var reverse_ch: String = target_w.substr(target_w.length() - 1 - k, 1)
		var t_idx: int = scene._find_unused_tile_for(reverse_ch)
		if t_idx != -1:
			scene._on_tile_clicked(t_idx)
	if scene._current_guess() == target_w and scene._slots.size() >= 2:
		scene._on_slot_clicked(0)
		scene._on_tile_clicked(scene._find_unused_tile_for(target_w.substr(0, 1)))
	if scene._current_guess() != target_w:
		scene._on_check_pressed()
		assert_true(is_equal_approx(float(scene._lockout_left), 2.0), "Wrong check enforces 2.0s lockout")
		assert_true(scene.check_button.disabled, "Check button disabled during 2.0s lockout")

	scene._on_skip_pressed()
	await process_frame
	assert_true(not scene.quit_match_button.disabled, "Quit button enabled after turn ends")
	scene._on_quit_match_pressed()
	assert_true(scene.quit_confirm_overlay.visible, "Quit confirmation dialog opens")
	scene._on_confirm_quit_pressed()
	await process_frame
	assert_true(scene.setup_view.visible, "Confirming quit returns to SetupView")

	scene._select_option_by_id(scene.length_option, 0)  # Endless
	scene._on_start_pressed()
	await process_frame
	assert_eq(scene.progress_label.text, "Word 1 (Endless)", "Endless mode displays Endless progress label")
	assert_true(not scene.quit_match_button.disabled, "Endless Finish button stays enabled while timer runs")
	scene._on_skip_pressed()
	await process_frame
	scene._on_quit_match_pressed()
	scene._on_confirm_quit_pressed()
	await process_frame
	assert_true(scene.summary_view.visible, "Confirming Finish in Endless opens SummaryView")
	assert_eq(scene.summary_title_label.text, "Endless Run Complete!", "Endless summary shows Endless Run Complete!")

	scene.queue_free()
	await process_frame
	return true



func test_five_word_solo_loop() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# Verify Setup -> 5-Word Loop -> Merged CluePanel Feedback -> Summary
	scene.timer_duration_option.select(0)  # 10 Seconds
	scene.length_option.select(0)          # 5 Words (Test)
	assert_true(scene.music_player.playing, "Chill BGM plays in Setup/Settings scene")
	scene._on_start_pressed()
	await process_frame

	assert_true(not scene.music_player.playing, "Setup BGM stops when entering GameView")
	assert_true(scene.game_view.visible, "GameView shown on start")
	assert_eq(scene.progress_label.text, "Word 1 / 5", "starts at Word 1 / 5")
	assert_true(scene.timer_hbox.visible, "Timer box always visible")

	# Solve all 5 words by clicking matching tiles in order
	for round_i: int in range(5):
		var target: String = scene._target_word
		for k: int in range(target.length()):
			var needed: String = target.substr(k, 1)
			if str(scene._slots[k]["letter"]) == needed:
				continue
			var tile_idx: int = scene._find_unused_tile_for(needed)
			if tile_idx != -1:
				scene._on_tile_clicked(tile_idx)
		scene._on_check_pressed()
		assert_true(scene.feedback_side.visible, "Merged FeedbackSide in CluePanel visible after solving word %d" % (round_i + 1))
		assert_true(scene.next_word_button.visible, "NextWordButton visible below tiles after solving word %d" % (round_i + 1))
		assert_eq(scene.next_word_button.get_parent(), scene.game_view, "NextWordButton placed directly under GameView below tile bank")
		assert_eq(scene.feedback_audio_button.text, "🔊", "Audio button shows speaker icon only")
		assert_true(scene.fireworks_layer.get_child_count() >= 1, "Fireworks burst spawned on solve %d" % (round_i + 1))
		var ex_col: Color = scene.example_rich_label.get_theme_color("default_color")
		assert_true(ex_col.g > ex_col.r and ex_col.g > ex_col.b, "Example sentence uses green color")
		scene._on_audio_pressed()
		assert_true(scene.get_node_or_null("%AudioButton") == null, "Top AudioButton removed")
		assert_true(scene.get_node_or_null("%AudioStatusLabel") == null, "AudioStatusLabel removed")
		scene._on_next_word_pressed()
		await process_frame

	assert_true(scene.summary_view.visible, "SummaryView shown after 5 words")
	assert_eq(scene.summary_words_vbox.get_child_count(), 5, "SummaryView lists all 5 words played")
	assert_true(scene._score > 0, "Final score > 0 after solving 5 words")
	scene.queue_free()
	await process_frame
	return true



func test_expanded_word_bank_and_review() -> bool:
	var main_script: Script = load("res://main.gd")
	var words: Array[Dictionary] = main_script.load_words_from_file("res://data/words.json")
	assert_eq(words.size(), 500, "expanded words.json has 500 entries")

	var counts := {"A1": 0, "A2": 0, "B1": 0, "B2": 0, "C1": 0, "C2": 0}
	var seen_ids := {}
	var dup_ids := 0
	for w: Dictionary in words:
		var wid := str(w.get("id", ""))
		if seen_ids.has(wid):
			dup_ids += 1
		seen_ids[wid] = true
		var lvl := str(w.get("cefr", ""))
		if counts.has(lvl):
			counts[lvl] = int(counts[lvl]) + 1

	assert_eq(dup_ids, 0, "all 500 word IDs are unique")
	for lvl: String in ["A1", "A2", "B1", "B2", "C1", "C2"]:
		assert_true(int(counts[lvl]) > 0, "CEFR %s has words" % lvl)
	var b1_c1 := int(counts["B1"]) + int(counts["B2"]) + int(counts["C1"])
	assert_true(b1_c1 >= 400, "B1-C1 has 400 words")
	var upper_count := b1_c1 + int(counts["C2"])
	var lower_count := int(counts["A1"]) + int(counts["A2"])
	assert_true(upper_count > lower_count, "B1-C2 has more words than A1-A2")

	# Review Missed prioritizes missed words first
	var missed_id1 := str(words[0]["id"])
	var missed_id2 := str(words[1]["id"])
	var mastery_mock := {
		missed_id1: {"seen": 2, "solved": 0, "missed": 2},
		missed_id2: {"seen": 3, "solved": 1, "missed": 2},
	}
	var review_q: Array[Dictionary] = main_script.select_session_words(words, "All", "Review Missed", 5, mastery_mock)
	assert_eq(review_q.size(), 5, "Review Missed returns requested 5 words")
	var first_two_ids := [str(review_q[0]["id"]), str(review_q[1]["id"])]
	assert_true(first_two_ids.has(missed_id1) and first_two_ids.has(missed_id2), "Review Missed puts missed words at front")
	return true


func test_v2_save_migration_and_mastery() -> bool:
	var platform: Node = root.get_node("Platform")
	var v1_raw := {
		"version": 1,
		"best_score": 450,
		"best_streak": 7,
		"sessions_played": 3,
	}
	var migrated: Dictionary = platform.call("migrate_save_data", v1_raw)
	assert_eq(int(migrated.get("version", 0)), 2, "v1 save migrates to version 2")
	assert_eq(int(migrated.get("best_score", 0)), 450, "v1 best_score preserved")
	assert_eq(int(migrated.get("best_streak", 0)), 7, "v1 best_streak preserved")
	assert_eq(int(migrated.get("sessions_played", 0)), 3, "v1 sessions_played preserved")
	assert_true(migrated.get("word_mastery") is Dictionary, "v2 adds word_mastery dict")
	assert_true(migrated.get("topic_stars") is Dictionary, "v2 adds topic_stars dict")
	assert_true(migrated.get("badges") is Array, "v2 adds badges array")
	assert_true(migrated.get("settings") is Dictionary, "v2 adds settings dict")

	# Record word mastery & session summary (restoring prior stats afterward)
	var prev_stats: Dictionary = (platform.call("load_stats") as Dictionary).duplicate(true)
	platform.call("record_word_result", "a1_apple", true)
	var m_map: Dictionary = platform.call("get_word_mastery_map")
	var a1_rec: Dictionary = m_map.get("a1_apple", {})
	assert_true(int(a1_rec.get("solved", 0)) >= 1, "record_word_result tracks solved count")
	var cefrs: Array[String] = ["A1", "C1"]
	platform.call("record_session_summary", 320, 5, 5, 5, "Everyday", true, cefrs)
	var updated_stats: Dictionary = platform.call("load_stats")
	var topic_stars: Dictionary = updated_stats.get("topic_stars", {})
	assert_eq(int(topic_stars.get("Everyday", 0)), 3, "5/5 on topic earns 3 stars")
	var badges: Array = updated_stats.get("badges", [])
	assert_true(badges.has("first_win") and badges.has("perfect_run") and badges.has("boss_slayer") and badges.has("streak_5"), "Session summary unlocks expected badges")
	platform.call("save_stats", prev_stats)
	return true


func test_word_book_and_settings_panels() -> bool:
	var platform: Node = root.get_node("Platform")
	var prev_settings: Dictionary = (platform.call("get_settings") as Dictionary).duplicate(true)
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# Open My Word Book (chunked pagination: 40 per page)
	scene._on_word_book_pressed()
	await process_frame
	assert_true(scene.word_book_panel.visible, "WordBookPanel opens")
	assert_true(scene.word_book_panel.count_label.text.find("500") != -1, "WordBookPanel reports 500 total words")
	assert_eq(scene.word_book_panel.list_vbox.get_child_count(), 40, "WordBookPanel loads first 40 words initially")
	assert_true(scene.word_book_panel.load_more_btn.visible, "WordBookPanel shows Load More button")
	scene.word_book_panel.load_more_btn.pressed.emit()
	await process_frame
	assert_eq(scene.word_book_panel.list_vbox.get_child_count(), 80, "Load More appends next 40 words")
	scene.word_book_panel.close_btn.pressed.emit()
	await process_frame
	assert_true(not scene.word_book_panel.visible, "WordBookPanel closes")

	# Open Settings, toggle sliders & accessibility
	scene._on_settings_pressed()
	await process_frame
	assert_true(scene.settings_panel.visible, "SettingsPanel opens")
	var exp_ver := "v%s (Build %d)" % [str(ProjectSettings.get_setting("application/config/version", "1.0.0")), int(ProjectSettings.get_setting("application/config/build_number", 1))]
	assert_true(scene.settings_panel.version_label.visible and scene.settings_panel.version_label.text.contains(exp_ver), "SettingsPanel displays app version and build number")
	scene.settings_panel.music_slider.value = 0.0
	scene.settings_panel.reduce_motion_check.button_pressed = true
	scene.settings_panel.large_text_check.button_pressed = true
	await process_frame
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")), "Music bus mutes at slider 0")
	assert_true(bool(scene._reduce_motion), "Reduce Motion flag propagates to main")
	scene.settings_panel.close_btn.pressed.emit()
	await process_frame
	assert_true(not scene.settings_panel.visible, "SettingsPanel closes")

	platform.call("update_settings", prev_settings)
	scene.queue_free()
	await process_frame
	return true



func test_deep_link_parser() -> bool:
	var platform: Node = root.get_node("Platform")
	assert_eq(str(platform.call("parse_join_code_from_url", "vocabgame://join?code=k9x4m2")), "K9X4M2", "parses basic deep link code")
	assert_eq(str(platform.call("parse_join_code_from_url", "vocabgame://join?mode=relay&code=ab12cd&v=2")), "AB12CD", "parses deep link code with multiple params")
	assert_eq(str(platform.call("parse_join_code_from_url", "vocabgame://home")), "", "empty when deep link lacks code")
	return true


func test_mp_ui_constraints() -> bool:
	var platform: Node = root.get_node("Platform")
	var prev_settings: Dictionary = (platform.call("get_settings") as Dictionary).duplicate(true)
	var mp_session: Node = root.get_node("MatchSession")
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# 0. Relay URL normalization, legacy localhost save migration, & collapsible Advanced UI
	var ws_cls: Script = load("res://network/ws_relay_transport.gd")
	assert_eq(str(ws_cls.normalize_relay_url("https://vocab-game-relay-server.onrender.com/")), "wss://vocab-game-relay-server.onrender.com", "Normalizes https Render URL to wss without trailing slash")
	assert_eq(str(ws_cls.normalize_relay_url("http://127.0.0.1:8765/")), "ws://127.0.0.1:8765", "Normalizes http localhost URL to ws")
	assert_eq(str(ws_cls.to_http_health_url("wss://vocab-game-relay-server.onrender.com")), "https://vocab-game-relay-server.onrender.com/", "Builds Render HTTP health-check URL cleanly")
	assert_true(bool(ws_cls.is_local_url("ws://127.0.0.1:59999")), "Detects local relay URLs")
	assert_true(not bool(ws_cls.is_local_url("wss://vocab-game-relay-server.onrender.com")), "Detects remote Render URL as non-local")

	var migrated_legacy: Dictionary = platform.call("migrate_save_data", {"version": 2, "settings": {"relay_url": "ws://127.0.0.1:8765"}})
	assert_eq(str((migrated_legacy.get("settings", {}) as Dictionary).get("relay_url", "")), "wss://vocab-game-relay-server.onrender.com", "Upgrades legacy localhost relay default to Render")
	var migrated_custom: Dictionary = platform.call("migrate_save_data", {"version": 2, "settings": {"relay_url": "wss://custom.example.com"}})
	assert_eq(str((migrated_custom.get("settings", {}) as Dictionary).get("relay_url", "")), "wss://custom.example.com", "Preserves custom user relay URL during migration")

	platform.call("set_saved_relay_url", "ws://192.168.1.50:8765")
	platform.call("update_settings", {"reduce_motion": false})
	assert_eq(str(platform.call("get_saved_relay_url")), "ws://192.168.1.50:8765", "saved relay URL preserved across settings update")

	# Collapsible Advanced Server UI starts collapsed and Reset restores Render default
	assert_true(not scene.advanced_server_box.visible, "Advanced Server panel starts collapsed")
	scene.advanced_server_btn.button_pressed = true
	await process_frame
	assert_true(scene.advanced_server_box.visible, "Advanced Server panel expands on toggle")
	scene._on_reset_relay_url_pressed()
	assert_eq(scene.relay_url_edit.text, "wss://vocab-game-relay-server.onrender.com", "Reset restores Render default relay URL")
	platform.call("update_settings", prev_settings)

	# 1. Email invite UI removed; Create Room button visible
	assert_true(scene.get_node_or_null("%EmailInviteEdit") == null, "EmailInviteEdit removed")
	assert_true(scene.get_node_or_null("%EmailInviteBtn") == null, "EmailInviteBtn removed")
	assert_true(scene.create_room_btn.visible and scene.create_room_btn.text == "Create Room", "Create Room button visible with label 'Create Room'")

	# 2. Entering Host Match probes relay server without auto-creating a room
	scene.relay_url_edit.text = "ws://127.0.0.1:59999"
	scene._set_play_mode(scene.PlayMode.HOST_MP)
	assert_true(scene.filters_grid.visible, "Filter grid stays visible in Host Match")
	var elapsed := 0.0
	while scene.room_code_label.text == "Code: Not created" and elapsed < 4.0:
		await create_timer(0.1).timeout
		elapsed += 0.1
	assert_true(not bool(mp_session.get("is_mp_active")), "Host probe does not start active session on failure")
	assert_eq(scene.room_code_label.text, "Code: Unavailable", "Host room code marks Unavailable on failure")
	assert_true(scene.create_room_btn.disabled, "Create Room disabled when relay is unavailable")
	assert_true(scene.copy_code_btn.disabled, "Copy code disabled when relay is unavailable")
	assert_true(scene.start_button.disabled, "Start Match disabled when relay is unavailable")
	assert_true(scene.lobby_status_label.text.find("Relay server not available") != -1, "Lobby status warns relay server not available")

	# 3. Join Room hides Filter Grid and shows Multiplayer Panel + multi-value format_settings_summary
	scene._set_play_mode(scene.PlayMode.JOIN_MP)
	assert_true(not scene.filters_grid.visible, "Filter grid hidden in Join Room")
	assert_true(scene.mp_lobby_panel.visible, "Multiplayer panel shown in Join Room")
	var summary_text: String = mp_session.call("format_settings_summary", {
		"cefr": ["B1", "B2"],
		"topic": ["Food", "Technology"],
		"session_length": 25,
		"timer_seconds": 30,
	})
	assert_true(summary_text.find("B1, B2") != -1 and summary_text.find("Food, Technology") != -1 and summary_text.find("25 Words") != -1, "format_settings_summary formats multi-select filters & 25 words")

	# 4. Hint button is disabled in multiplayer turns
	mp_session.set("is_mp_active", true)
	var sample_entry: Dictionary = scene._word_bank[0]
	var scram: Array = mp_session.call("build_scrambled_letters", str(sample_entry["word"]).to_upper(), [], false)
	scene._begin_turn_ui(0, 5, sample_entry, scram, false, scene._gather_settings())
	assert_true(scene.hint_button.disabled, "Hint button disabled in multiplayer mode")
	scene._on_hint_pressed()
	assert_eq(int(scene._manual_hints_used), 0, "Hint press ignored in multiplayer mode")
	assert_true(not scene.hint_row.visible, "Hint row not triggered in multiplayer mode")

	mp_session.call("leave_room")
	scene.queue_free()
	await process_frame
	return true



func test_summary_order_filters_font_and_mp_leaver() -> bool:
	var platform: Node = root.get_node("Platform")
	var mp_session: Node = root.get_node("MatchSession")
	var main_script: Script = load("res://main.gd")
	var prev_settings: Dictionary = (platform.call("get_settings") as Dictionary).duplicate(true)

	# 1. Summary word sorting: unsolved first, then shorter -> longer (more points) later
	var sample_history: Array[Dictionary] = [
		{"word": "UBIQUITOUS", "definition": "Everywhere", "cefr": "C2", "solved": true, "points": 220, "winner_name": "Host"},
		{"word": "CAT", "definition": "Small pet", "cefr": "A1", "solved": true, "points": 80, "winner_name": "Guest"},
		{"word": "RESILIENT", "definition": "Bounces back", "cefr": "B2", "solved": false, "points": 0, "winner_name": ""},
		{"word": "ECHO", "definition": "Repeated sound", "cefr": "A2", "solved": false, "points": 0, "winner_name": ""},
	]
	var sorted: Array[Dictionary] = main_script.sort_summary_words(sample_history)
	assert_eq(str(sorted[0]["word"]), "ECHO", "Shorter unsolved word comes first")
	assert_eq(str(sorted[1]["word"]), "RESILIENT", "Longer unsolved word comes second")
	assert_eq(str(sorted[2]["word"]), "CAT", "Shorter solved word comes after unsolved")
	assert_eq(str(sorted[3]["word"]), "UBIQUITOUS", "Longest solved word (more points) comes last")

	# 2. 2-column filters, ModeFrame DottedFrame, and default/large font scales
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert_eq(scene.filters_grid.columns, 2, "FiltersGrid uses 2 columns of options")
	assert_true(scene.solo_mode_btn.get_parent().get_parent() is DottedFrame, "3 mode buttons wrapped in DottedFrame")
	assert_true(is_equal_approx(float(main_script.get_font_scale_for(false, false)), 1.18), "Desktop default scale is 1.18")
	assert_true(is_equal_approx(float(main_script.get_font_scale_for(true, false)), 1.35), "Mobile default scale equals prior Large Text Mode (1.35)")
	assert_true(float(main_script.get_font_scale_for(true, true)) > 1.35, "Mobile Large Text Mode is even bigger than mobile default (1.55)")
	platform.call("update_settings", {"large_text": true})
	await process_frame
	assert_true(float(scene._last_font_scale) > 1.35, "Large Text Mode is bigger than 1.35")

	# 3. Unsolved summary word card uses red color & MP preserves leaving player's score + solved words
	scene._session_history = sample_history.duplicate(true)
	scene._populate_summary_words()
	await process_frame
	assert_eq(scene.summary_words_vbox.get_child_count(), 4, "Summary words VBox renders all 4 entries")
	var first_card := scene.summary_words_vbox.get_child(0) as PanelContainer
	var first_hdr := first_card.get_child(0).get_child(0) as Label
	var hdr_col := first_hdr.get_theme_color("font_color")
	assert_true(hdr_col.r > hdr_col.g and hdr_col.r > hdr_col.b, "Unsolved summary word shown in red")

	var fake_players := {
		1: {"name": "Alice", "score": 220, "best_streak": 1, "hearts": 3, "left": false, "solved_words": ["UBIQUITOUS"]},
		2: {"name": "Bob", "score": 80, "best_streak": 1, "hearts": 3, "left": true, "solved_words": ["CAT"]},
	}
	mp_session.set("is_mp_active", true)
	scene._on_mp_match_ended({1: 220, 2: 80}, {1: 1, 2: 1}, {1: 3, 2: 3}, fake_players, "Opponent disconnected.")
	await process_frame
	assert_true(scene.mp_standings_label.text.find("Bob (Left): 80 pts") != -1, "Standings keep leaving player's name, (Left) tag, and score")
	assert_true(scene.mp_standings_label.text.find("Solved (1): CAT") != -1, "Standings show words solved by leaving player")
	assert_true(scene.mp_standings_label.text.find("Solved (1): UBIQUITOUS") != -1, "Standings show words solved by staying player")

	# 4. Verify MatchSession roster archives midgame leaver directly
	mp_session.call("leave_room")
	var p_map := {
		1: mp_session.call("_make_player_record", "HostA"),
		2: mp_session.call("_make_player_record", "GuestB"),
	}
	mp_session.set("players", p_map)
	mp_session.set("_match_in_progress", true)
	mp_session.set("_match_roster", p_map.duplicate(true))
	p_map[2]["score"] = 140
	(p_map[2]["solved_words"] as Array).append("APPLE")
	mp_session.call("_archive_leaver_if_needed", 2)
	p_map.erase(2)
	var snap: Dictionary = mp_session.call("_build_final_players_snapshot")
	assert_true(snap.has(2) and bool(snap[2]["left"]) and int(snap[2]["score"]) == 140, "MatchSession archives leaver score and left flag")
	assert_eq((snap[2]["solved_words"] as Array).size(), 1, "MatchSession archives leaver solved_words")

	mp_session.call("leave_room")
	platform.call("update_settings", prev_settings)
	scene.queue_free()
	await process_frame
	return true



func test_how_to_play_modal() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# 1. Opens on HubView; selecting Word Anagram navigates to SetupView with ? left of TitleLabel
	assert_true(scene.hub_view.visible and not scene.setup_view.visible, "App starts on initial Game Select HubView")
	scene._select_game_from_hub("anagram")
	await process_frame
	assert_true(scene.get_node_or_null("%GlobalTopBar") == null, "Standalone GlobalTopBar removed")
	assert_true(scene.setup_help_btn.is_visible_in_tree() and scene.setup_help_btn.text == "?", "SetupHelpBtn visible on SetupView")
	var title_lbl := scene.setup_help_btn.get_parent().get_node_or_null("TitleLabel") as Label
	assert_true(title_lbl != null and scene.setup_help_btn.get_index() < title_lbl.get_index(), "SetupHelpBtn placed to the left of TitleLabel")

	# 2. Word Anagram 1-page annotated guide: Boss decoys kept, Audio & Completed Review removed
	scene.setup_help_btn.pressed.emit()
	await process_frame
	var panel: Control = scene.how_to_play_panel
	assert_true(panel.visible, "HowToPlayPanel opens from SetupHelpBtn")
	assert_eq(int(panel.call("get_page_count")), 1, "HowToPlayPanel shrunk to 1 single annotated page")
	assert_eq(str(panel.call("get_active_game_id")), "anagram", "Opens Word Anagram guide by default")

	var extra_tags := 0
	var guide_texts: Array[String] = []
	for n: Node in panel.guide_content.find_children("*", "Label", true, false):
		var txt := (n as Label).text
		guide_texts.append(txt)
		if txt == "Extra":
			extra_tags += 1
	var joined_anagram := "\n".join(guide_texts)
	assert_eq(extra_tags, 2, "Anagram guide explains 2 Extra decoy tiles on Boss Round")
	assert_true(joined_anagram.contains("BONUS ROUND"), "Anagram guide retains Boss Round explanation")
	assert_true(not joined_anagram.contains("Completed Word Review") and not joined_anagram.contains("Audio"), "Removed Completed Word Review and Audio section from Anagram guide")

	panel.close_btn.pressed.emit()
	await process_frame
	assert_true(not panel.visible, "HowToPlayPanel closes cleanly")

	# 3. Switching to Word Forge shows matching 1-page annotated Word Forge guide
	scene._on_back_to_hub_pressed()
	await process_frame
	assert_true(scene.hub_view.visible, "Back to Games returns cleanly to HubView")
	scene._select_game_from_hub("word_formation")
	await process_frame
	scene.setup_help_btn.pressed.emit()
	await process_frame
	assert_eq(str(panel.call("get_active_game_id")), "word_formation", "Setup ? opens Word Forge guide when Word Forge is active")
	var wf_texts: Array[String] = []
	for n: Node in panel.guide_content.find_children("*", "Label", true, false):
		wf_texts.append((n as Label).text)
	for n: Node in panel.guide_content.find_children("*", "RichTextLabel", true, false):
		wf_texts.append((n as RichTextLabel).text)
	var joined_wf := "\n".join(wf_texts)
	assert_true(joined_wf.contains("[COMFORT]") and joined_wf.contains("Type exact word form...") and joined_wf.contains("Progressive Hints"), "Word Forge 1-page guide explains bracket stem, typing prompt, and progressive hints")
	panel.close_btn.pressed.emit()
	await process_frame

	# 4. GameHelpBtn inside GameView reuses the same 1-page guide; verify all 5 registered games
	scene._on_start_pressed()
	await process_frame
	assert_true(scene.game_help_btn.is_visible_in_tree() and scene.game_help_btn.text == "?", "GameHelpBtn visible in GameView")
	scene.game_help_btn.pressed.emit()
	await process_frame
	assert_true(panel.visible and str(panel.call("get_active_game_id")) == "word_formation", "GameHelpBtn opens matching active game guide")
	panel.close_btn.pressed.emit()
	await process_frame

	for gid: String in GameRegistry.get_all_ids():
		panel.call("open_guide", gid)
		await process_frame
		assert_eq(str(panel.call("get_active_game_id")), gid, "1-page guide renders %s via DRY schema" % gid)
		assert_true(panel.guide_content.get_child_count() >= 2, "%s guide shows snapshot card and legend" % gid)
		panel.close_btn.pressed.emit()
		await process_frame

	scene.queue_free()
	await process_frame
	return true



func test_multi_filters_lengths_and_rng() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# 1. Session lengths include 5, 10, 25, 40 and Endless (0) in Solo, without Endless in Host MP
	var length_ids: Array[int] = []
	for i: int in range(scene.length_option.item_count):
		length_ids.append(scene.length_option.get_item_id(i))
	assert_eq(length_ids, [5, 10, 25, 40, 0], "Solo session lengths include 5, 10, 25, 40, and Endless (0)")
	scene._set_play_mode(scene.PlayMode.HOST_MP)
	var mp_length_ids: Array[int] = []
	for i: int in range(scene.length_option.item_count):
		mp_length_ids.append(scene.length_option.get_item_id(i))
	assert_eq(mp_length_ids, [5, 10, 25, 40], "Host MP session lengths exclude Endless")
	scene._set_play_mode(scene.PlayMode.SOLO)

	# 2. Multi-select CEFR displays all selected levels & mutual exclusion with All
	assert_eq(scene.get_cefr_selection(), ["All"], "CEFR starts at All")
	scene.toggle_filter_option(scene.cefr_option, 3)  # B1
	scene.toggle_filter_option(scene.cefr_option, 4)  # B2
	scene.toggle_filter_option(scene.cefr_option, 5)  # C1
	assert_eq(scene.get_cefr_selection(), ["B1", "B2", "C1"], "Selecting B1, B2, C1 unchecks All")
	assert_eq(scene.cefr_option.text, "B1, B2, C1", "CEFR filter displays all selected levels instead of +N truncation")
	assert_true(not scene.cefr_option.get_popup().is_item_checked(0), "All item unchecked when B1/B2/C1 picked")
	scene.toggle_filter_option(scene.cefr_option, 0)  # All
	assert_eq(scene.get_cefr_selection(), ["All"], "Checking All unchecks B1, B2, C1")

	# Multi-select Topics + Review Missed mutual exclusion
	scene.toggle_filter_option(scene.topic_option, 2)
	scene.toggle_filter_option(scene.topic_option, 3)
	assert_eq(scene.get_topic_selection().size(), 2, "Multiple topics can be checked together")
	scene.toggle_filter_option(scene.topic_option, 1)  # Review Missed
	assert_eq(scene.get_topic_selection(), ["Review Missed"], "Review Missed unchecks other topics")
	scene.toggle_filter_option(scene.topic_option, 0)  # All
	assert_eq(scene.get_topic_selection(), ["All"], "All unchecks Review Missed")

	# 3. select_session_words supports multi-CEFR/Topic & prioritizes non-recent words
	var main_script: Script = load("res://main.gd")
	var sub_q: Array[Dictionary] = main_script.select_session_words(scene._word_bank, ["B1", "B2"], ["Food", "Technology"], 10)
	assert_eq(sub_q.size(), 10, "Multi-filter selects 10 words cleanly")
	for item: Dictionary in sub_q:
		assert_true(str(item.get("cefr", "")) in ["B1", "B2"] and str(item.get("topic", "")) in ["Food", "Technology"], "Picked word matches multi-select filters")

	var first_ids: Array[String] = []
	for item: Dictionary in sub_q:
		first_ids.append(str(item.get("id", "")))
	var second_q: Array[Dictionary] = main_script.select_session_words(scene._word_bank, ["B1", "B2"], ["Food", "Technology"], 10, {}, first_ids)
	var overlap := 0
	for item: Dictionary in second_q:
		if first_ids.has(str(item.get("id", ""))):
			overlap += 1
	assert_eq(overlap, 0, "Recent words excluded while sufficient fresh words remain")

	scene.queue_free()
	await process_frame
	return true



func test_solo_hint_fifty_percent_cap() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# 4-letter word -> capped after 2 reveals (2/4 == 50%)
	var w4 := {"id": "test_four", "word": "quiz", "cefr": "B1", "topic": "School", "definition": "Short test", "synonym_hint": "test", "example": "Pop quiz!", "distractors": ["r", "n"], "boss_eligible": false}
	scene._begin_turn_ui(0, 5, w4, ["Q", "U", "I", "Z"], false, scene._gather_settings())
	assert_true(not scene.hint_button.disabled, "4-letter word starts with Hint enabled")
	scene._on_hint_pressed()
	assert_eq(scene._revealed_count(), 1, "1st Hint reveals 1 letter (1/4)")
	assert_true(not scene.hint_button.disabled, "Still < 50% (1/4) keeps Hint enabled")
	scene._on_hint_pressed()
	assert_eq(scene._revealed_count(), 2, "2nd Hint reveals 2nd letter (2/4)")
	assert_true(scene.hint_button.disabled, "Hint disabled once 50% (2/4) revealed")
	scene._on_hint_pressed()
	assert_eq(scene._revealed_count(), 2, "Extra Hint click ignored when capped")

	# 5-letter word with auto-assist -> disables Hint automatically at 3/5 (>= 50%)
	var w5 := {"id": "test_five", "word": "apple", "cefr": "A1", "topic": "Food", "definition": "Crisp fruit", "synonym_hint": "fruit", "example": "Red apple", "distractors": ["m", "t"], "boss_eligible": false}
	scene._begin_turn_ui(0, 5, w5, ["A", "P", "P", "L", "E"], false, scene._gather_settings())
	scene._trigger_solo_auto_assist()
	scene._trigger_solo_auto_assist()
	assert_true(not scene.hint_button.disabled, "2/5 revealed (<50%) still allows 1 Hint")
	scene._trigger_solo_auto_assist()
	assert_eq(scene._revealed_count(), 3, "3rd auto-assist brings revealed to 3/5")
	assert_true(scene.hint_button.disabled, "Auto-assist crossing 50% disables Hint button")

	scene.queue_free()
	await process_frame
	return true



func test_mobile_keyboard_and_rematch_flow() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	var mp_session: Node = root.get_node("MatchSession")
	root.add_child(scene)
	await process_frame

	# 1. Mobile keyboard lift expands SafeMargin bottom padding & collapses back to 20
	assert_eq(int(scene.safe_margin.get_theme_constant("margin_bottom")), 20, "Baseline bottom safe margin is 20px")
	scene._set_play_mode(scene.PlayMode.JOIN_MP)
	scene.join_code_edit.grab_focus()
	scene._virtual_keyboard_override_px = 300
	scene._poll_virtual_keyboard()
	await process_frame
	assert_true(int(scene.safe_margin.get_theme_constant("margin_bottom")) >= 320, "Virtual keyboard adds dynamic bottom inset to SafeMargin")
	scene._virtual_keyboard_override_px = 0
	scene._poll_virtual_keyboard()
	await process_frame
	assert_eq(int(scene.safe_margin.get_theme_constant("margin_bottom")), 20, "Bottom safe margin resets when keyboard closes")
	scene._virtual_keyboard_override_px = -1

	# 2. Rematch protocol: partial decline continues with remaining players
	mp_session.call("leave_room")
	mp_session.set("is_mp_active", true)
	mp_session.set("transport_mode", mp_session.TransportMode.ONLINE_RELAY)
	mp_session._ws_transport.set("_is_host", true)
	mp_session.set("host_settings", scene._gather_settings())
	mp_session.set("players", {
		1: mp_session.call("_make_player_record", "Host"),
		2: mp_session.call("_make_player_record", "Alice"),
		3: mp_session.call("_make_player_record", "Bob"),
	})
	var notice_holder := {"declined": PackedStringArray(), "remaining": -1, "ready_count": 0, "cancelled": ""}
	var on_declined := func(names: PackedStringArray, rem: int) -> void:
		notice_holder["declined"] = names
		notice_holder["remaining"] = rem
	var on_ready := func(_s: Dictionary) -> void:
		notice_holder["ready_count"] = int(notice_holder["ready_count"]) + 1
	var on_cancelled := func(r: String) -> void:
		notice_holder["cancelled"] = r

	mp_session.rematch_declined_notice.connect(on_declined)
	mp_session.rematch_ready.connect(on_ready)
	mp_session.rematch_cancelled.connect(on_cancelled)

	mp_session.call("request_rematch", {})
	mp_session.call("_server_handle_rematch_reply", 2, true)
	mp_session.call("_server_handle_rematch_reply", 3, false)
	assert_eq(Array(notice_holder["declined"]), ["Bob"], "Decliner Bob recorded in notice")
	assert_eq(int(notice_holder["remaining"]), 1, "1 remaining accepted player triggers rematch_ready")
	assert_eq(int(notice_holder["ready_count"]), 1, "Rematch proceeds with remaining accepted players")
	assert_true(not (mp_session.get("players") as Dictionary).has(3), "Decliner removed from room players")

	# 3. Full decline cancels rematch cleanly & OK returns Host to Setup
	notice_holder["cancelled"] = ""
	mp_session.call("request_rematch", {})
	mp_session.call("_server_handle_rematch_reply", 2, false)
	assert_true(str(notice_holder["cancelled"]).find("Alice") != -1, "All-declined triggers rematch_cancelled")
	scene._on_mp_rematch_cancelled(str(notice_holder["cancelled"]))
	assert_true(scene.rematch_notice_overlay.visible, "Host sees RematchNoticeOverlay on full decline")
	scene._on_rematch_notice_ok_pressed()
	await process_frame
	assert_true(scene.setup_view.visible and not scene.rematch_notice_overlay.visible, "Confirming rematch notice returns Host to Setup")

	mp_session.rematch_declined_notice.disconnect(on_declined)
	mp_session.rematch_ready.disconnect(on_ready)
	mp_session.rematch_cancelled.disconnect(on_cancelled)
	mp_session.call("leave_room")
	scene.queue_free()
	await process_frame
	return true



func test_store_release_readiness() -> bool:
	var cfg := ConfigFile.new()
	var err := cfg.load("res://export_presets.cfg")
	assert_eq(err, OK, "export_presets.cfg loads cleanly as ConfigFile")
	assert_eq(str(cfg.get_value("preset.1.options", "package/unique_name", "")), "com.teddyorkie.wordsparkesl", "Android package ID locked to com.teddyorkie.wordsparkesl")
	assert_true(bool(cfg.get_value("preset.1.options", "permissions/internet", false)), "Android preset enables INTERNET permission")
	assert_true(bool(cfg.get_value("preset.1.options", "permissions/vibrate", false)), "Android preset enables VIBRATE permission")
	assert_true(str(cfg.get_value("preset.0", "include_filter", "")).contains("data/*.txt"), "Windows preset bundles data/*.txt for SparkGrid")
	assert_true(str(cfg.get_value("preset.1", "include_filter", "")).contains("data/*.txt"), "Android preset bundles data/*.txt for SparkGrid")
	assert_true(str(cfg.get_value("preset.1", "exclude_filter", "")).contains("store_assets/*"), "Android preset excludes store_assets/* from bundle")

	assert_true(FileAccess.file_exists("res://docs/PRIVACY_POLICY.md"), "Privacy Policy markdown exists")
	var policy_txt := FileAccess.get_file_as_string("res://docs/PRIVACY_POLICY.md")
	assert_true(policy_txt.find("com.teddyorkie.wordsparkesl") != -1 and policy_txt.find("player_stats.json") != -1, "Privacy Policy cites final package ID and local-only storage")

	var icon_img := Image.new()
	assert_eq(icon_img.load(ProjectSettings.globalize_path("res://store_assets/icon_512.png")), OK, "store_assets/icon_512.png loads")
	assert_eq(icon_img.get_width(), 512, "Store icon width is 512px")
	assert_eq(icon_img.get_height(), 512, "Store icon height is 512px")

	var feat_img := Image.new()
	assert_eq(feat_img.load(ProjectSettings.globalize_path("res://store_assets/feature_graphic_1024x500.png")), OK, "store_assets/feature_graphic_1024x500.png loads")
	assert_eq(feat_img.get_width(), 1024, "Feature graphic width is 1024px")
	assert_eq(feat_img.get_height(), 500, "Feature graphic height is 500px")
	return true


func test_gpgs_integration() -> bool:
	var platform: Node = root.get_node("Platform")
	var bridge: GpgsBridgeScript = platform.call("get_gpgs_bridge")
	assert_true(bridge != null, "Platform mounts GpgsBridge")

	# 1. Config JSON maps every local badge in BADGE_NAMES and leaderboards
	var cfg: Dictionary = bridge.get_ids_config()
	var ach: Dictionary = cfg.get("achievements", {}) as Dictionary
	var badge_names: Dictionary = platform.get("BADGE_NAMES")
	for bid_var: Variant in badge_names.keys():
		var bid := str(bid_var)
		assert_true(ach.has(bid), "gpgs_ids.json maps badge %s" % bid)
	var lbs: Dictionary = cfg.get("leaderboards", {}) as Dictionary
	assert_true(lbs.has("high_score") and lbs.has("best_streak"), "gpgs_ids.json includes high_score and best_streak leaderboards")

	# 2. Placeholder filter prevents accidental API calls on unconfigured IDs
	assert_true(not GpgsBridgeScript.is_valid_play_id("CgkI_ACH_FIRST_WIN"), "Rejects placeholder achievement ID")
	assert_true(not GpgsBridgeScript.is_valid_play_id("CgkI_HIGH_SCORE_PLACEHOLDER"), "Rejects placeholder leaderboard ID")
	assert_true(GpgsBridgeScript.is_valid_play_id("CgkIq8W5mPoQEAIQAQ"), "Accepts real Play Console ID")

	# 3. Desktop default hides Android-only Play Games buttons
	platform.call("set_gpgs_override", -1)
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if not OS.has_feature("android"):
		assert_true(not bool(platform.call("is_gpgs_available")), "GPGS unavailable on Desktop by default")
		assert_true(not scene.achievements_btn.visible and not scene.leaderboards_btn.visible, "Setup Play Games buttons hidden on Desktop")
		assert_true(not scene.settings_panel.pgs_section.visible, "Settings PgsSection hidden on Desktop")

	# 4. Simulated Android shows UI and dispatches sign-in, UI views, achievements & leaderboards
	platform.call("set_gpgs_override", 1)
	await process_frame
	assert_true(scene.achievements_btn.visible and scene.leaderboards_btn.visible, "Setup Play Games buttons visible on simulated Android")
	scene._on_settings_pressed()
	await process_frame
	assert_true(scene.settings_panel.pgs_section.visible, "Settings PgsSection visible on simulated Android")
	assert_true(not scene.settings_panel.pgs_sign_in_btn.disabled, "Sign In enabled before authentication")

	bridge.mock_log.clear()
	bridge._is_signed_in = false
	scene.achievements_btn.pressed.emit()
	await process_frame
	var pending_ops := []
	for entry: Dictionary in bridge.mock_log:
		pending_ops.append(str(entry.get("op", "")))
	assert_true(pending_ops.has("sign_in") and pending_ops.has("show_achievements"), "Clicking Achievements while signed out signs in and opens Achievements")

	bridge._is_signed_in = false
	bridge._signing_in = true
	bridge._sign_in_attempt_id = 77
	bridge._pending_action = &"leaderboards"
	bridge._set_status("Play Games: Signing in...")
	bridge._on_sign_in_timeout(77)
	assert_true(not bridge.is_signing_in(), "Timeout clears signing_in state")
	assert_eq(bridge._pending_action, &"", "Timeout clears pending action")
	assert_true(bridge.get_status_text().find("timed out") != -1, "Timeout reports diagnostic message instead of hanging")

	bridge.mock_log.clear()
	bridge._is_signed_in = false
	scene.settings_panel.pgs_sign_in_btn.pressed.emit()
	await process_frame
	assert_true(bool(platform.call("is_gpgs_signed_in")), "Simulated sign-in marks player signed in")
	assert_true(scene.settings_panel.pgs_sign_in_btn.disabled, "Sign In disabled after authentication")
	scene.settings_panel.pgs_achievements_btn.pressed.emit()
	scene.settings_panel.pgs_leaderboards_btn.pressed.emit()
	var ui_ops := []
	for entry: Dictionary in bridge.mock_log:
		ui_ops.append(str(entry.get("op", "")))
	assert_true(ui_ops.has("sign_in") and ui_ops.has("show_achievements") and ui_ops.has("show_leaderboards"), "All Play Games UI actions dispatch cleanly")

	# 5. Diagnostic distinction between passive auth failure vs manual rejection
	bridge._is_signed_in = false
	bridge._manual_sign_in_attempted = false
	bridge._on_user_authenticated(false)
	assert_eq(bridge.get_status_text(), "Play Games: Not signed in", "Passive auth false reports neutral status")
	bridge._ids_config = {"app_id": "12345678901"}
	bridge._manual_sign_in_attempted = true
	bridge._on_user_authenticated(false)
	assert_true(bridge.get_status_text().find("Sign-in failed") != -1, "Manual auth false reports actionable rejection hint")
	assert_true(bridge.get_status_text().find("id=...8901") != -1, "Manual auth rejection includes masked app_id suffix")

	# 6. Standard badges skip incremental IDs; incremental sync dispatches positive delta steps cleanly
	bridge.mock_log.clear()
	bridge._is_signed_in = true
	bridge._ids_config = {
		"achievements": {
			"first_win": "CgkI12345Real",
			"word_collector_15": "CgkI15IncrReal",
			"word_collector_50": "CgkI50IncrReal",
		},
		"leaderboards": {"high_score": "CgkI99999High", "best_streak": "CgkI88888Streak"},
	}
	bridge.sync_unlocked_achievements(["first_win", "word_collector_15", "word_collector_50"])
	var std_badges := []
	for entry: Dictionary in bridge.mock_log:
		if str(entry.get("op", "")) == "unlock_achievement":
			std_badges.append(str(entry.get("badge", "")))
	assert_true(std_badges.has("first_win"), "Standard badge unlocks via unlock_achievement")
	assert_true(not std_badges.has("word_collector_15") and not std_badges.has("word_collector_50"), "Incremental achievements never call unlock_achievement")

	bridge.mock_log.clear()
	var synced := bridge.sync_incremental_achievements(6, {})
	assert_eq(int(synced.get("word_collector_15", 0)), 6, "First incremental sync stores high-water 6 for 15-word badge")
	assert_eq(int(synced.get("word_collector_50", 0)), 6, "First incremental sync stores high-water 6 for 50-word badge")
	assert_eq(bridge.mock_log.size(), 2, "Dispatches 2 incremental updates on initial sync")
	assert_eq(int(bridge.mock_log[0].get("steps", 0)), 6, "Initial incremental delta equals 6")

	bridge.mock_log.clear()
	synced = bridge.sync_incremental_achievements(20, synced)
	assert_eq(int(synced.get("word_collector_15", 0)), 15, "15-word badge caps at max_steps=15")
	assert_eq(int(synced.get("word_collector_50", 0)), 20, "50-word badge advances to 20")
	var deltas := {}
	for entry: Dictionary in bridge.mock_log:
		deltas[str(entry.get("badge", ""))] = int(entry.get("steps", 0))
	assert_eq(int(deltas.get("word_collector_15", -1)), 9, "15-word delta applies 15 - 6 = 9 steps")
	assert_eq(int(deltas.get("word_collector_50", -1)), 14, "50-word delta applies 20 - 6 = 14 steps")

	bridge.mock_log.clear()
	var monotonic := bridge.sync_incremental_achievements(18, synced)
	assert_eq(bridge.mock_log.size(), 0, "Repeating or slightly lower mastered count triggers zero duplicate increments")
	assert_eq(int(monotonic.get("word_collector_50", 0)), 20, "High-water step count remains monotonic")

	bridge.submit_scores(350, 6)
	var ops := []
	for entry: Dictionary in bridge.mock_log:
		ops.append(str(entry.get("op", "")))
	assert_true(ops.has("submit_score"), "Scores dispatch cleanly")

	scene.settings_panel.close_btn.pressed.emit()
	await process_frame
	bridge.load_ids_config()
	bridge._is_signed_in = false
	platform.call("set_gpgs_override", -1)
	scene.queue_free()
	await process_frame
	return true



func test_word_formation_hub_mode() -> bool:
	var main_script: Script = load("res://main.gd")
	var wf_bank: Array[Dictionary] = main_script.load_word_formation_from_file("res://data/word_formation.json")
	assert_true(wf_bank.size() >= 120, "Word Forge bank has at least 120 items")
	var wf_counts := {"B1": 0, "B2": 0, "C1": 0, "C2": 0}
	var bad_schema := 0
	for item: Dictionary in wf_bank:
		var lvl := str(item.get("cefr", ""))
		if not wf_counts.has(lvl):
			bad_schema += 1
		else:
			wf_counts[lvl] = int(wf_counts[lvl]) + 1
		var acc: Variant = item.get("accepted", [])
		if str(item.get("stem", "")).is_empty() or str(item.get("word", "")).is_empty() or str(item.get("target_pos", "")).is_empty() or not str(item.get("sentence", "")).contains("______") or not (acc is Array) or (acc as Array).is_empty():
			bad_schema += 1
	assert_eq(bad_schema, 0, "All Word Forge entries satisfy schema and B1-C2 restriction")

	var scene: Control = load("res://main.tscn").instantiate()
	var mp_session: Node = root.get_node("MatchSession")
	root.add_child(scene)
	await process_frame

	# 0. Player name persists across Host/Join and scene reloads
	var platform: Node = root.get_node("Platform")
	var prev_saved_name := str(platform.call("get_saved_player_name"))
	scene.player_name_edit.text = "DadChamp"
	scene._on_player_name_focus_exited()
	assert_eq(str(platform.call("get_saved_player_name")), "DadChamp", "Player name saved cleanly on focus exit")
	var reloaded_scene: Control = load("res://main.tscn").instantiate()
	root.add_child(reloaded_scene)
	await process_frame
	assert_eq(reloaded_scene.player_name_edit.text, "DadChamp", "Saved player name pre-populates Host/Join input on launch")
	reloaded_scene.queue_free()
	await process_frame
	platform.call("update_settings", {"player_name": prev_saved_name})
	scene.player_name_edit.text = prev_saved_name

	# 1. Hub renders all game cards from GameRegistry + Join button; selecting Word Forge updates CEFR to B1..C2 & timers to 30/45/60s, hiding Auto Assist
	assert_true(scene.hub_view.visible and scene.game_cards_grid.get_child_count() == GameRegistry.SPECS.size(), "HubView renders all game cards from GameRegistry")
	scene.hub_join_btn.pressed.emit()
	await process_frame
	assert_true(scene.setup_view.visible and scene._play_mode == scene.PlayMode.JOIN_MP, "Hub Join button opens SetupView in JOIN_MP")
	scene.back_to_hub_btn.pressed.emit()
	await process_frame
	assert_true(scene.hub_view.visible and scene._play_mode == scene.PlayMode.SOLO, "Back button returns to HubView and resets to Solo")

	(scene._hub_play_buttons["anagram"] as Button).pressed.emit()
	await process_frame
	assert_true(scene.auto_assist_cell.visible, "Anagram keeps Auto-Assist Letters filter visible")
	scene.toggle_filter_option(scene.cefr_option, 1)  # select A1 in Anagram first
	assert_true(scene.get_cefr_selection().has("A1"), "Anagram starts allowing A1")
	scene.back_to_hub_btn.pressed.emit()
	await process_frame
	(scene._hub_play_buttons["word_formation"] as Button).pressed.emit()
	await process_frame
	assert_eq(scene._game_type, scene.GameType.WORD_FORMATION, "Word Forge hub card selects WORD_FORMATION")
	assert_true(not scene.auto_assist_cell.visible, "Word Forge hides Auto-Assist Letters setup filter")
	assert_eq(scene._cefr_items, ["All", "B1", "B2", "C1", "C2"], "Word Forge CEFR menu excludes A1/A2")
	assert_true(not scene.get_cefr_selection().has("A1"), "Switching to Word Forge strips A1 from selection")

	var wf_timer_ids: Array[int] = []
	for i: int in range(scene.timer_duration_option.item_count):
		wf_timer_ids.append(scene.timer_duration_option.get_item_id(i))
	assert_eq(wf_timer_ids, [30, 45, 60], "Word Forge offers 30s, 45s, 60s timers")
	assert_eq(scene.timer_duration_option.get_item_id(scene.timer_duration_option.selected), 45, "Word Forge defaults to 45s timer")
	var match_script: Script = load("res://network/match_session.gd")
	var wf_settings: Dictionary = scene._gather_settings()
	assert_eq(str(wf_settings.get("game_type", "")), "word_formation", "Settings serialize game_type word_formation")
	assert_true(mp_session.format_settings_summary(wf_settings).begins_with("Word Forge"), "Settings summary identifies Word Forge")

	# 2. Start Solo Word Forge round: prominent cursor, yellow [STEM] beside ______, prompt text above box
	scene._on_start_pressed()
	await process_frame
	assert_true(scene.word_forge_box.visible and not scene.tile_bank_frame.visible, "Word Forge shows typed box and hides tile bank")
	assert_true(not scene.answer_slots_flow.visible and not scene.hint_row.visible, "Word Forge hides Anagram slot and hint letter rows")
	assert_true(not scene.secondary_clue_label.visible and not scene.word_forge_hint_label.visible, "POS stays hidden initially before hint or 25% time")
	assert_true(scene.sentence_clue_rich.visible and not scene.definition_label.visible, "Word Forge renders sentence clue via RichTextLabel")
	var cur_stem_up := str(scene._current_entry.get("stem", "")).to_upper()
	assert_true(scene.sentence_clue_rich.text.contains("______ [b][color=#FFD166][%s][/color][/b]" % cur_stem_up), "Sentence shows uppercase yellow bracketed root word beside blank")
	assert_eq(scene.word_forge_input.placeholder_text, "", "Typing box clears placeholder so blinking caret is immediately visible")
	assert_true(scene.word_forge_input.caret_blink and scene.word_forge_input.caret_force_displayed, "Word Forge input enables prominent blinking cursor")
	assert_true(scene.word_forge_input.custom_minimum_size.y >= 72.0, "Word Forge input uses larger hero minimum height")
	assert_true(scene.word_forge_input.has_focus(), "Word Forge input grabs focus cleanly at turn start")

	# 3. Solo Hint clickable ONCE for Part of Speech only; timed hints reveal Affix (50%) & Pattern (75%)
	assert_true(not scene.hint_button.disabled, "Solo Hint starts enabled in Word Forge")
	scene._on_hint_pressed()
	assert_eq(scene._wf_hint_tier, 1, "Single Solo Hint unlocks Tier 1 Part of Speech")
	assert_true(scene.word_forge_hint_label.visible and scene.word_forge_hint_label.text.contains("Part of speech:"), "Tier 1 displays target Part of Speech")
	assert_true(scene.hint_button.disabled, "Solo Hint disables immediately after showing Part of Speech (1 click max)")
	scene._on_hint_pressed()
	assert_eq(scene._wf_hint_tier, 1, "Extra Solo Hint click ignored once POS is shown")
	assert_true(scene.word_forge_input.has_focus(), "Focus returns to Word Forge input after clicking Hint")

	scene._time_left = scene._total_time * 0.49
	scene._process(0.02)
	assert_eq(scene._wf_hint_tier, 2, "Crossing 50% elapsed auto-unlocks Tier 2 Affix hint")
	assert_true(scene.word_forge_hint_label.text.contains("Affix:"), "Tier 2 displays Affix hint")

	scene._time_left = scene._total_time * 0.24
	scene._process(0.02)
	assert_eq(scene._wf_hint_tier, 3, "Crossing 75% elapsed auto-unlocks Tier 3 Pattern hint")
	assert_true(scene.word_forge_hint_label.text.contains("Pattern:"), "Tier 3 displays Pattern hint")

	# 4. Alias matching & wrong guess 2.0s lockout
	var alias_entry := {
		"id": "wf_alias_test",
		"stem": "HUMOR",
		"word": "humorous",
		"accepted": ["humorous", "humourous"],
		"cefr": "B2",
		"topic": "Mindset",
		"target_pos": "adjective",
		"prefix_hint": "",
		"suffix_hint": "-ous",
		"sentence": "Her ______ speech cheered everyone up.",
		"grammar_note": "Drop final inflection and add -ous.",
		"ipa": "/ˈhjuːmərəs/",
		"boss_eligible": false,
	}
	assert_true(match_script.is_word_formation_guess_correct(alias_entry, "  HUMOUROUS "), "Accepts case-insensitive accepted variant")
	assert_true(not match_script.is_word_formation_guess_correct(alias_entry, "humor"), "Rejects unformed root stem")

	scene._begin_turn_ui(0, 5, alias_entry, [], false, wf_settings)
	scene.word_forge_input.text = "humorless"
	scene._on_check_pressed()
	assert_true(scene._lockout_left > 0.0 and scene.check_button.disabled, "Wrong Word Forge answer triggers 2s lockout")
	scene._lockout_left = 0.0
	scene.check_button.disabled = false
	scene.word_forge_input.text = "Humourous"
	scene._on_check_pressed()
	assert_true(not scene._round_active and scene._score > 0 and scene.feedback_side.visible, "Correct Word Forge answer scores points and shows feedback")
	assert_true(scene.example_rich_label.text.contains("Drop final inflection"), "Feedback shows grammar note")

	# 5. MatchSession server validation supports Word Forge variant guesses
	mp_session.call("leave_room")
	mp_session.set("is_mp_active", true)
	mp_session.set("_round_active", true)
	mp_session.set("_round_resolved", false)
	mp_session.set("_active_word_entry", alias_entry)
	mp_session.set("host_settings", wf_settings)
	mp_session.set("_round_time_left", 30.0)
	mp_session.set("players", {1: mp_session.call("_make_player_record", "Host")})
	mp_session.call("_server_handle_submit_answer", 1, "humourous")
	assert_true(mp_session.get("_round_active") == false and int((mp_session.get("players") as Dictionary)[1]["score"]) > 0, "MatchSession accepts Word Forge accepted variant in MP")
	mp_session.call("leave_room")

	scene.queue_free()
	await process_frame
	return true



func test_dry_registry_and_shared_widgets() -> bool:
	var ids := GameRegistry.get_all_ids()
	assert_eq(ids, ["anagram", "word_formation", "math_forge", "pattern_spark", "grid_hunt", "collocations", "family_medley"], "GameRegistry exposes all 7 hub cards including Collocations and Family Medley")
	assert_eq(GameRegistry.get_difficulty_label("math_forge", "countdown_junior"), "Junior Archer (10–99)", "Math Forge junior tier renamed to Junior Archer")
	assert_eq(GameRegistry.get_difficulty_label("math_forge", "countdown_pro"), "Pro Shooter (100–999)", "Math Forge pro tier renamed to Pro Shooter")
	assert_eq(GameRegistry.get_next_label("math_forge"), "Next Target", "Math Forge uses Next Target")
	assert_eq(GameRegistry.get_next_label("pattern_spark"), "Next Pattern", "Pattern Spark uses Next Pattern")
	assert_eq(GameRegistry.get_next_label("grid_hunt"), "Next Board", "SparkGrid uses Next Board")
	for gid: String in ids:
		var spec := GameRegistry.get_spec(gid)
		assert_true(not str(spec.get("title", "")).is_empty(), "%s spec has non-empty title" % gid)
		var fmt := GameRegistry.format_settings_summary({"game_type": gid, "session_length": 5, "timer_seconds": int(spec.get("default_timer", 20)), "difficulty": str(spec.get("default_difficulty", ""))})
		assert_true(fmt.begins_with(str(spec.get("title", ""))), "Shared summary formatter formats %s" % gid)

	var tile := ArcadeBoardBase.make_chunky_tile("42", 0)
	var strip := ArcadeBoardBase.make_pill_strip("Test Strip")
	assert_true(tile is Button and tile.text == "42", "ArcadeBoardBase builds reusable chunky tile button")
	assert_true(strip["panel"] is PanelContainer and (strip["label"] as Label).text == "Test Strip", "ArcadeBoardBase builds reusable pill strip")
	tile.queue_free()
	(strip["panel"] as PanelContainer).queue_free()

	var notes := SoundBank.build_pad_note_streams()
	assert_eq(notes.size(), 6, "SoundBank builds 6 musical pad WAV streams for Pattern Spark")
	await process_frame
	return true


func test_math_forge_solver_and_game() -> bool:
	# 1. Evaluator rules: exact math, no int division truncation, strict multiset tile ownership, Boss ^2 & min_tiles
	var r_ok := MathForgeLogic.evaluate_expression("(8 - 3) * 5 - 1", [8, 3, 5, 1], false)
	assert_true(bool(r_ok["ok"]) and int(r_ok["value"]) == 24 and int(r_ok["used_count"]) == 4, "Evaluates exact expression and tracks 4 tiles")

	var r_trunc := MathForgeLogic.evaluate_expression("5 / 2", [5, 2, 1, 1], false)
	assert_true(not bool(r_trunc["ok"]), "Rejects non-integer division 5 / 2")

	var r_cheat := MathForgeLogic.evaluate_expression("6 + 6 + 6 + 6", [2, 3, 4, 6], false)
	assert_true(not bool(r_cheat["ok"]), "Rejects duplicate use of a single 6 tile")

	var r_sq := MathForgeLogic.evaluate_expression("(2 + 3)^2 - 1", [2, 3, 1, 8], true)
	assert_true(bool(r_sq["ok"]) and int(r_sq["value"]) == 24 and int(r_sq["used_count"]) == 3, "Boss square ^2 evaluates cleanly without consuming a 2 tile")

	var boss_entry := {"target": 24, "numbers": [24, 1, 2, 3], "allow_square": true, "min_tiles": 3, "allow_closest": false}
	var v_short := MathForgeLogic.validate_submission(boss_entry, "24")
	assert_true(not bool(v_short["ok"]), "Boss Math Forge enforces >= 3 tiles")

	# 2. Generator guarantees solvable puzzles across Classic 24, Countdown Junior, Countdown Pro
	for tier: String in ["classic_24", "countdown_junior", "countdown_pro"]:
		var q := MathForgeLogic.generate_queue(6, tier)
		assert_eq(q.size(), 6, "Generates 6 %s puzzles" % tier)
		for item: Dictionary in q:
			var v := MathForgeLogic.validate_submission(item, str(item.get("solution", "")))
			assert_true(bool(v["ok"]), "%s puzzle includes verified exact solution (%s)" % [tier, str(item.get("id", ""))])

	# 3. Countdown +/- 10 closest fallback awards partial score
	var cd_entry := {"target": 300, "numbers": [25, 4, 8, 3, 2], "difficulty": "countdown_pro", "allow_closest": true, "allow_square": false, "min_tiles": 2, "solution": "25 * 4 * 3"}
	var close_win := GameRegistry.resolve_timeout("math_forge", cd_entry, {1: "25 * (8 + 4) - 2"}, false)
	assert_eq(int(close_win.get("peer_id", 0)), 1, "Countdown +/- 10 timeout awards closest valid candidate (diff 2 -> 298)")
	assert_true(int(close_win.get("points", 0)) >= 25, "Countdown closest fallback awards positive partial points")
	var far_miss := GameRegistry.resolve_timeout("math_forge", cd_entry, {1: "25 * 4"}, false)
	assert_true(far_miss.is_empty(), "Countdown diff > 10 yields 0 points")

	# 4. Interactive Board UI + Solo gameplay
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	(scene._hub_play_buttons["math_forge"] as Button).pressed.emit()
	await process_frame
	assert_true(scene.difficulty_cell.visible and not scene.cefr_cell.visible and not scene.auto_assist_cell.visible, "Math Forge setup shows Difficulty and hides CEFR/Topic/AutoAssist")
	scene._on_start_pressed()
	await process_frame
	assert_true(scene.mini_game_mount.visible and scene._active_board is MathForgeBoard, "Math Forge mounts MathForgeBoard inside MiniGameMount")

	scene._begin_turn_ui(0, 5, cd_entry, [], false, scene._gather_settings())
	var board := scene._active_board as MathForgeBoard
	assert_eq(board._num_tiles.size(), 5, "MathForgeBoard renders all 5 number chips")
	board._on_number_tile_pressed(0) # 25
	board._on_op_pressed("*", "×")
	board._on_number_tile_pressed(1) # 4
	board._on_op_pressed("*", "×")
	board._on_number_tile_pressed(3) # 3
	assert_eq(board.get_submission_payload(), "25 * 4 * 3", "MathForgeBoard builds exact spaced expression")
	scene._on_hint_pressed()
	assert_true(scene.hint_button.disabled and scene.status_banner_label.visible, "Math Forge 1-click Solo Hint shows opening step and disables Hint")
	scene._on_check_pressed()
	assert_true(not scene._round_active and scene._score > 0 and scene.feedback_side.visible, "Correct Math Forge submission scores points and displays solution")

	scene.queue_free()
	await process_frame
	return true



func test_pattern_spark_sequence_and_game() -> bool:
	var q_quick := PatternSparkLogic.generate_queue(5, "quick")
	var q_chal := PatternSparkLogic.generate_queue(5, "challenge")
	assert_eq(q_quick.size(), 5, "Quick queue generates 5 rounds")
	assert_true(bool(q_chal[4].get("reverse_required", false)), "Boss final round sets reverse_required=true")

	var boss_ps := {"id": "ps_t", "sequence": [0, 2, 1, 3], "pad_count": 4, "reverse_required": true, "watch_step_sec": 0.25, "word": "★G4 → ▲D4 → ■E4 → ●C4", "cefr": "C1"}
	assert_true(bool(PatternSparkLogic.validate_submission(boss_ps, "3,1,2,0")["ok"]), "Boss Reverse sequence validates reversed taps")
	assert_true(not bool(PatternSparkLogic.validate_submission(boss_ps, "0,2,1,3")["ok"]), "Boss Reverse rejects forward taps")

	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	(scene._hub_play_buttons["pattern_spark"] as Button).pressed.emit()
	await process_frame
	scene._on_start_pressed()
	await process_frame
	assert_true(scene.mini_game_mount.visible and scene._active_board is PatternSparkBoard, "Pattern Spark mounts PatternSparkBoard")

	scene._begin_turn_ui(0, 5, boss_ps, [], true, scene._gather_settings())
	var pboard := scene._active_board as PatternSparkBoard
	pboard._finish_watch_phase(pboard._watch_token)
	assert_true(not scene._solo_timer_paused, "Finishing watch phase unpauses sprint countdown")
	scene._on_hint_pressed()
	assert_true(scene.hint_button.disabled and scene.status_banner_label.text.contains("★"), "Pattern Spark Solo Hint highlights first expected Boss reverse pad (★)")
	for pad_i: int in [3, 1, 2, 0]:
		pboard._on_pad_pressed(pad_i)
	assert_true(not scene._round_active and scene._score > 0 and scene.feedback_side.visible, "Completing Pattern Spark taps auto-submits and scores Boss 2x")

	scene.queue_free()
	await process_frame
	return true



func test_grid_hunt_board_and_multi_claim() -> bool:
	assert_true(GridHuntLogic.dictionary_size() >= 5500, "Offline SparkGrid dictionary loads >= 5500 common words")
	assert_true(GridHuntLogic.is_adjacent(0, 5) and not GridHuntLogic.is_adjacent(0, 2), "4x4 adjacency allows diagonals and blocks non-adjacent jumps")

	var sample_grid := ["S", "T", "A", "R", "P", "L", "E", "N", "C", "O", "I", "D", "B", "A", "G", "S"]
	var v_star := GridHuntLogic.validate_path(sample_grid, [0, 1, 2, 3])
	assert_true(bool(v_star["ok"]) and str(v_star["word"]) == "STAR", "Validates horizontal word STAR on 4x4 grid")
	var v_reuse := GridHuntLogic.validate_path(sample_grid, [0, 1, 0, 2])
	assert_true(not bool(v_reuse["ok"]), "Rejects reusing a tile inside same path")
	var v_jump := GridHuntLogic.validate_path(sample_grid, [0, 3, 15])
	assert_true(not bool(v_jump["ok"]), "Rejects non-adjacent cell jump")

	var gh_q := GridHuntLogic.generate_queue(5, "bonus_cell")
	assert_eq(gh_q.size(), 5, "Generates 5 SparkGrid sprints")
	for item: Dictionary in gh_q:
		assert_true(int(item.get("total_found", 0)) >= GridHuntLogic.MIN_WORDS_REQUIRED, "Every generated SparkGrid board contains >= 14 valid words")

	# Multi-claim MP sprint: peer 1 claims STAR, peer 2 gets rejected on duplicate STAR while sprint remains active
	var mp_session: Node = root.get_node("MatchSession")
	mp_session.call("leave_room")
	mp_session.set("is_mp_active", true)
	mp_session.set("_round_active", true)
	mp_session.set("_round_resolved", false)
	mp_session.set("_claimed_grid_words", {})
	var gh_entry := {"id": "gh_t", "grid": sample_grid, "bonus_idx": 2, "word": "STAR", "sample_solutions": ["STAR", "PLAN"], "cefr": "B1", "definition": "Claim words!"}
	mp_session.set("_active_word_entry", gh_entry)
	mp_session.set("host_settings", {"game_type": "grid_hunt", "timer_seconds": 45, "session_length": 3, "difficulty": "bonus_cell"})
	mp_session.set("players", {
		1: mp_session.call("_make_player_record", "Alice"),
		2: mp_session.call("_make_player_record", "Bob"),
	})
	var events: Array[Dictionary] = []
	var ev_fn := func(ev: Dictionary) -> void:
		events.append(ev)
	mp_session.game_event_received.connect(ev_fn)

	mp_session.call("_server_handle_grid_claim", 1, "0,1,2,3") # STAR hitting bonus_idx=2 -> 70 * 2 = 140
	assert_true(bool(mp_session.get("_round_active")), "SparkGrid keeps sprint active after valid claim")
	assert_eq(int((mp_session.get("players") as Dictionary)[1]["score"]), 140, "Boss Gold tile doubles STAR score (70 -> 140)")

	mp_session.call("_server_handle_grid_claim", 2, "0,1,2,3")
	assert_eq(int((mp_session.get("players") as Dictionary)[2]["score"]), 0, "Duplicate claim yields 0 points")
	assert_true(events.size() >= 2 and str(events[1].get("kind", "")) == "grid_rejected", "Duplicate claim emits grid_rejected event")

	mp_session.game_event_received.disconnect(ev_fn)
	mp_session.call("leave_room")
	await process_frame
	return true


func test_polish_kb_and_family_medley() -> bool:
	var main_script: GDScript = load("res://main.gd")

	# 1. Word Forge PDF expansion integrity check
	var wf_items: Array[Dictionary] = main_script.load_word_formation_from_file("res://data/word_formation.json")
	assert_eq(wf_items.size(), 554, "Word Forge bank expanded with 410 unique PDF items (144 -> 554)")
	var seen_wf_words := {}
	var bad_blanks := 0
	var bad_cefr := 0
	for wf_e: Dictionary in wf_items:
		var wlow := str(wf_e.get("word", "")).strip_edges().to_lower()
		if seen_wf_words.has(wlow):
			assert_true(false, "Duplicate target word in word_formation.json: %s" % wlow)
		seen_wf_words[wlow] = true
		if not str(wf_e.get("sentence", "")).contains("______"):
			bad_blanks += 1
		if not (str(wf_e.get("cefr", "")) in ["B1", "B2", "C1", "C2"]):
			bad_cefr += 1
	assert_eq(bad_blanks, 0, "All 554 Word Forge sentences contain standard ______ blank")
	assert_eq(bad_cefr, 0, "All 554 Word Forge items use valid B1-C2 CEFR tags")

	# 2. Pattern Spark Boss reverse keeps minimum step count in chosen range & bright tile colors
	for i: int in range(2):
		var q_boss := PatternSparkLogic.generate_round(4, "quick", true)
		var q_chal_boss := PatternSparkLogic.generate_round(4, "challenge", true)
		assert_eq((q_boss.get("sequence", []) as Array).size(), 4, "Quick Boss Pattern round uses minimum 4 steps (%d)" % i)
		assert_eq((q_chal_boss.get("sequence", []) as Array).size(), 5, "Challenge Boss Pattern round uses minimum 5 steps (%d)" % i)
		assert_true(bool(q_boss.get("reverse_required", false)), "Pattern Boss round keeps reverse_required=true")

	# 3. Interactive UI checks for Math Forge KB, Pattern Spark Ink/BBCode, SparkGrid KB + Summary
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# Math Forge keyboard entry with ambiguous 2 vs 25 buffer
	scene._select_game_from_hub("math_forge")
	await process_frame
	scene._on_start_pressed()
	await process_frame
	var mf_entry := {"target": 100, "numbers": [2, 25, 4, 8], "difficulty": "countdown_pro", "allow_closest": true, "allow_square": false, "min_tiles": 2, "solution": "25 * 4"}
	scene._begin_turn_ui(0, 5, mf_entry, [], false, {"game_type": "math_forge", "session_length": 5, "timer_seconds": 45})
	var mboard := scene._active_board as MathForgeBoard
	for kev_info: Array in [[KEY_2, 50], [KEY_5, 53], [KEY_KP_MULTIPLY, 42], [KEY_4, 52]]:
		var ke := InputEventKey.new()
		ke.pressed = true
		ke.keycode = kev_info[0]
		ke.unicode = kev_info[1]
		assert_true(mboard.handle_key_input(ke), "MathForgeBoard handles keycode %d" % kev_info[0])
	assert_eq(mboard.get_submission_payload(), "25 * 4", "MathForge keyboard prefix buffer resolves 2 + 5 -> 25 * 4")
	assert_true(not mboard._preview_lbl.text.contains("Ready to Check"), "Math Forge preview no longer shows Ready to Check")
	scene._on_check_pressed()
	assert_eq(scene.next_word_button.text, "Next Target →", "Math Forge feedback button says Next Target")

	# Pattern Spark black ink, BBCode selected dots & colored sequence feedback
	scene._select_game_from_hub("pattern_spark")
	await process_frame
	scene._on_start_pressed()
	await process_frame
	var ps_entry := PatternSparkLogic.generate_round(4, "quick", true)
	scene._begin_turn_ui(0, 5, ps_entry, [], true, {"game_type": "pattern_spark", "session_length": 5, "timer_seconds": 15})
	var pboard := scene._active_board as PatternSparkBoard
	pboard._finish_watch_phase(pboard._watch_token)
	var exp_ps := PatternSparkLogic.expected_sequence(ps_entry)
	assert_eq(pboard._pad_btns[0].get_theme_color("font_color"), PatternSparkLogic.PAD_INK, "Pattern pads use crisp dark ink")
	pboard._on_pad_pressed(exp_ps[0])
	assert_true(pboard._progress_lbl.text.contains("[color=#"), "Pattern selected dots match tile hex color")
	for idx_p: int in range(1, exp_ps.size()):
		pboard._on_pad_pressed(exp_ps[idx_p])
	assert_true(scene.example_rich_label.text.contains("[color=#"), "Pattern feedback sequence renders in tile colors")
	assert_eq(scene.next_word_button.text, "Next Pattern →", "Pattern Spark feedback button says Next Pattern")

	# SparkGrid keyboard A-Z + Backspace + per-board Summary
	scene._select_game_from_hub("grid_hunt")
	await process_frame
	scene._on_start_pressed()
	await process_frame
	var gh_grid := ["S", "T", "A", "R", "P", "L", "E", "N", "C", "O", "I", "D", "B", "A", "G", "S"]
	var gh_entry := {"id": "gh_kb", "grid": gh_grid, "bonus_idx": 2, "word": "STAR", "sample_solutions": ["STAR", "PLAN"], "cefr": "B1", "definition": "Claim words!"}
	scene._begin_turn_ui(0, 3, gh_entry, [], false, {"game_type": "grid_hunt", "session_length": 3, "timer_seconds": 45})
	var gboard := scene._active_board as GridHuntBoard
	for letter_kc: Key in [KEY_S, KEY_T, KEY_A, KEY_R]:
		var gke := InputEventKey.new()
		gke.pressed = true
		gke.keycode = letter_kc
		assert_true(gboard.handle_key_input(gke), "GridHuntBoard handles keyboard letter %d" % letter_kc)
	assert_eq(gboard.get_submission_payload(), "0,1,2,3", "GridHunt keyboard selects valid path STAR")
	var bk := InputEventKey.new()
	bk.pressed = true
	bk.keycode = KEY_BACKSPACE
	assert_true(gboard.handle_key_input(bk), "GridHunt handles Backspace")
	assert_eq(gboard.get_submission_payload(), "0,1,2", "Backspace trims path back to 0,1,2")
	var r_key := InputEventKey.new()
	r_key.pressed = true
	r_key.keycode = KEY_R
	gboard.handle_key_input(r_key)
	scene._on_check_pressed()
	assert_true(scene._solo_grid_board_words.has("STAR") and scene._solo_grid_board_pts == 140, "Claiming STAR via KB records board word and 2x points")
	scene._handle_solo_timeout()
	assert_eq(scene.next_word_button.text, "Next Board →", "SparkGrid feedback button says Next Board")
	scene._show_solo_summary()
	assert_true(scene.accuracy_label.text.contains("Words Found: 1"), "SparkGrid Solo Summary shows total words found")
	var card_header_txt := ((scene.summary_words_vbox.get_child(0).get_child(0).get_child(0)) as Label).text
	assert_true(card_header_txt.contains("Board 1") and card_header_txt.contains("140 pts"), "SparkGrid Summary card lists Board 1 count & points")

	# 4. Family Medley Queue, Per-Round Timer Routing & How-To Guide
	scene._select_game_from_hub("family_medley")
	await process_frame
	assert_true(scene.difficulty_cell.visible and not scene.timer_duration_cell.visible, "Family Medley shows Mix Filter and hides manual Timer")
	scene._on_start_pressed()
	await process_frame
	assert_eq(scene._session_words.size(), 5, "Family Medley builds 5-round playlist")
	var seen_medley_gids := {}
	for m_item: Dictionary in scene._session_words:
		seen_medley_gids[str(m_item.get("round_game_id", ""))] = true
		assert_true(int(m_item.get("round_timer", 0)) in [10, 15, 20, 45], "Medley round stamps auto per-game timer")
	assert_eq(seen_medley_gids.size(), 5, "5-round Medley rotates without duplicate sub-games")
	var six_medley := GameRegistry.generate_medley_queue(6, "all_games", scene._word_bank, scene._word_formation_bank, {}, [], Callable(main_script, "select_session_words"), false, 0, scene._collocations_bank)
	var seen_six := {}
	for m6: Dictionary in six_medley:
		seen_six[str(m6.get("round_game_id", ""))] = true
	assert_eq(seen_six.size(), 6, "All 6 Games Medley covers all 6 sub-games including Collocations")
	scene._on_help_pressed(scene.setup_help_btn, "family_medley")
	await process_frame
	assert_eq(scene.how_to_play_panel.get_active_game_id(), "family_medley", "HowToPlayPanel renders Family Medley 1-page guide")
	scene.how_to_play_panel.close_btn.pressed.emit()

	# 5. MP SparkGrid per-board summary with leaver & MP Medley per-round timer routing
	var mp_sum: Dictionary = main_script.format_grid_board_summary({
		"board_stats": {
			1: {"name": "Alice", "words": ["STAR", "PLAN"], "points": 180},
			2: {"name": "Bob", "words": ["CAT"], "points": 40},
		}
	}, 1, {1: {"name": "Alice", "score": 180, "left": false}, 2: {"name": "Bob", "score": 40, "left": true}})
	assert_true(str(mp_sum["header"]).contains("3 words") and str(mp_sum["header"]).contains("220 pts"), "MP Grid board summary aggregates board words and points")
	assert_true(str(mp_sum["body"]).contains("Alice: 2 words (+180 pts)") and str(mp_sum["body"]).contains("Bob (Left): 1 word (+40 pts)"), "MP Grid board summary keeps per-player breakdown including midgame leavers")

	var mp_session: Node = root.get_node("MatchSession")
	mp_session.call("leave_room")
	mp_session.transport_mode = mp_session.TransportMode.ONLINE_RELAY
	mp_session._ws_transport.set("_is_host", true)
	mp_session.set("is_mp_active", true)
	mp_session.set("players", {1: mp_session.call("_make_player_record", "Host")})
	var mf_r := MathForgeLogic.generate_round(0, "countdown_junior", false)
	mf_r["round_game_id"] = "math_forge"
	mf_r["round_timer"] = 45
	var ps_r := PatternSparkLogic.generate_round(1, "quick", false)
	ps_r["round_game_id"] = "pattern_spark"
	ps_r["round_timer"] = 15
	var medley_q: Array[Dictionary] = [mf_r, ps_r]
	mp_session.call("start_match", medley_q, {"game_type": "family_medley", "session_length": 2, "difficulty": "all_games", "timer_enabled": true})
	assert_eq(int(roundi(float(mp_session.get("_round_total_time")))), 45, "MP Medley round 1 uses Math Forge 45s timer")
	mp_session.call("advance_to_next_round")
	assert_eq(int(roundi(float(mp_session.get("_round_total_time")))), 15, "MP Medley round 2 uses Pattern Spark 15s timer")
	mp_session.call("leave_room")

	scene.queue_free()
	await process_frame
	return true



func test_reconnect_and_deferred_save() -> bool:
	var platform: Node = root.get_node("Platform")
	var flush_before := int(platform.get("_save_flush_count"))
	platform.call("record_word_result", "stress_w_1", true)
	platform.call("record_word_result", "stress_w_2", false)
	assert_eq(int(platform.get("_save_flush_count")), flush_before, "record_word_result defers synchronous disk writes mid-match")
	platform.call("flush_stats")
	assert_eq(int(platform.get("_save_flush_count")), flush_before + 1, "flush_stats writes buffered mastery once")

	var mp_session: Node = root.get_node("MatchSession")
	assert_eq(float(mp_session.TIMER_SYNC_INTERVAL), 1.0, "MatchSession reduces timer sync rate to 1.0s")
	mp_session.call("leave_room")
	mp_session.transport_mode = mp_session.TransportMode.ONLINE_RELAY
	mp_session._ws_transport.set("_is_host", true)
	mp_session.set("is_mp_active", true)
	var p1: Dictionary = mp_session.call("_make_player_record", "Host")
	var p2: Dictionary = mp_session.call("_make_player_record", "FastKid")
	var p3: Dictionary = mp_session.call("_make_player_record", "WeakWifiKid")
	mp_session.set("players", {1: p1, 2: p2, 3: p3})
	var q_item := {"id": "rec_w1", "word": "STAR", "cefr": "A1", "topic": "Daily Life", "definition": "Shines."}
	var rec_q: Array[Dictionary] = [q_item]
	mp_session.call("start_match", rec_q, {"game_type": "anagram", "session_length": 1, "timer_enabled": true, "timer_seconds": 20})
	(mp_session.get("players") as Dictionary)[3]["score"] = 250

	mp_session.call("_on_ws_peer_reconnecting", 3, "WeakWifiKid")
	assert_true(bool((mp_session.get("players") as Dictionary)[3].get("reconnecting", false)), "peer_reconnecting preserves peer slot and flags reconnecting")
	assert_true(bool(mp_session.get("_round_active")), "3-player round continues uninterrupted while 1 peer reconnects")

	# Remaining 2 active players skipping resolves the round even while peer 3 is reconnecting
	mp_session.call("_server_handle_skip", 1)
	assert_true(bool(mp_session.get("_round_active")), "Round still active until second active player skips")
	mp_session.call("_server_handle_skip", 2)
	assert_true(not bool(mp_session.get("_round_active")), "Active peers complete round without hanging on reconnecting peer")

	mp_session.call("_on_ws_peer_rejoined", 3, "WeakWifiKid")
	assert_true(not bool((mp_session.get("players") as Dictionary)[3].get("reconnecting", true)), "peer_rejoined clears reconnecting flag")
	assert_eq(int((mp_session.get("players") as Dictionary)[3]["score"]), 250, "peer_rejoined restores preserved score")

	# Guest-side auto-reconnect stays active until leave_gracefully()
	var ws_t: Node = mp_session._ws_transport
	ws_t.set("_is_host", false)
	ws_t.set("_allow_reconnect", true)
	ws_t.set("_local_peer_id", 3)
	ws_t.set("_room_code", "ABC123")
	ws_t.set("_active_url", "ws://127.0.0.1:8765")
	ws_t.set("_active", true)
	ws_t.call("_schedule_guest_reconnect")
	assert_true(bool(ws_t.get("_reconnecting")), "Guest drop enters non-kicking reconnect loop")
	ws_t.call("leave_gracefully")
	assert_true(not bool(ws_t.get("_reconnecting")) and not bool(ws_t.get("_allow_reconnect")), "Confirmed leave stops reconnect loop cleanly")

	mp_session.call("leave_room")
	await process_frame
	return true


func test_collocations_game_and_remediation() -> bool:
	var main_script: Script = load("res://main.gd")

	# 1. Schema, type distribution, alt/distractor safety
	var bank: Array[Dictionary] = CollocationsLogic.load_from_file("res://data/collocations.json")
	assert_eq(bank.size(), 280, "collocations.json loads 280 curated items")
	var by_type := {}
	var bad_alt := false
	for item: Dictionary in bank:
		var t_key := str(item.get("type", ""))
		by_type[t_key] = int(by_type.get(t_key, 0)) + 1
		assert_true(str(item.get("second_example", "")).contains("______"), "Collocation %s has blank in second_example" % str(item.get("id", "")))
		var tgt_low := str(item.get("word", "")).to_lower()
		var boss6: Array = item.get("boss_choices", []) as Array
		assert_eq(boss6.size(), 6, "Collocation %s has 6 boss choices" % str(item.get("id", "")))
		var alts: Array = item.get("alt_answers", []) as Array
		for c_v: Variant in boss6:
			var cl := str(c_v).to_lower()
			if cl != tgt_low:
				for a_v: Variant in alts:
					if str(a_v).to_lower() == cl:
						bad_alt = true
	assert_eq(int(by_type.get("verb_noun", 0)), 55, "55 verb_noun items")
	assert_eq(int(by_type.get("adj_noun", 0)), 55, "55 adj_noun items")
	assert_eq(int(by_type.get("adverbs", 0)), 55, "55 adverbs items")
	assert_eq(int(by_type.get("phrasal_verbs", 0)), 60, "60 phrasal_verbs items")
	assert_eq(int(by_type.get("fixed_phrases", 0)), 55, "55 fixed_phrases items")
	assert_true(not bad_alt, "No alt_answers collide with distractors")

	# 2. Selection, Partnership Type filter & mastery review priority
	var pv_sel := CollocationsLogic.select_entries(bank, 5, ["B2"], "phrasal_verbs", {"col_196": {"status": "missed", "wrong": 2, "correct": 0}}, [], false, 0)
	assert_eq(pv_sel.size(), 5, "Collocations selector fills 5 items")
	assert_eq(str(pv_sel[0].get("id", "")), "col_196", "Missed item promoted first in selection")
	assert_true(bool(pv_sel[4].get("is_boss", false)), "5th Collocations round is Boss")
	assert_eq((pv_sel[4].get("round_choices", []) as Array).size(), 6, "Boss Collocations round builds 6 choices")
	assert_eq((pv_sel[0].get("round_choices", []) as Array).size(), 4, "Normal Collocations round builds 4 choices")

	# 3. Solo UI, Choosing-Only, 50/50 Hint, 2-attempt & 3s Remediation Pause
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	scene._select_game_from_hub("collocations")
	await process_frame
	assert_true(scene.cefr_cell.visible and not scene.topic_cell.visible and not scene.auto_assist_cell.visible, "Collocations setup shows CEFR & Partnership Type, hides Topic/AutoAssist")
	var diff_lbl := scene.difficulty_cell.get_node_or_null("DifficultyLabel") as Label
	assert_eq(diff_lbl.text, "Partnership Type", "Collocations labels difficulty dropdown as Partnership Type")
	assert_eq(scene.timer_duration_option.get_item_id(scene.timer_duration_option.selected), 10, "Collocations default timer is 10s")

	scene._on_start_pressed()
	await process_frame
	assert_true(not scene.check_button.visible and not scene.clear_button.visible, "Collocations hides Check & Clear buttons (Choosing-Only)")
	assert_true(scene.hint_button.visible and scene.hint_button.text.contains("50/50"), "Collocations displays 50/50 Hint button in Solo")
	assert_true(scene._active_board is CollocationsBoard, "Mounts CollocationsBoard")

	var board := scene._active_board as CollocationsBoard
	var cur_target := str(scene._current_entry.get("word", ""))
	var wrong_choice := ""
	for c_opt: String in board.get_choice_texts():
		if c_opt.to_lower() != cur_target.to_lower():
			wrong_choice = c_opt
			break
	assert_true(not wrong_choice.is_empty(), "Finds wrong option on board")

	# Use Solo 50/50 Hint -> cuts 4 choices down to 2 active
	assert_eq(board.get_active_choice_count(), 4, "4 active options before 50/50")
	scene._on_hint_pressed()
	assert_eq(board.get_active_choice_count(), 2, "50/50 Hint disables 2 wrong choices")
	assert_true(not board.can_use_solo_hint(), "50/50 Hint usable once per round")

	# Miss #1 -> freezes timer, shows RemediationOverlay (3s cooldown), keeps round active
	board.submit_requested.emit(wrong_choice)
	scene._mp_pending_choice = ""
	# Actually submit_requested calls _on_check_pressed which uses get_submission_payload; mimic tapping button via _selected_choice
	board._selected_choice = wrong_choice
	scene._on_check_pressed()
	await process_frame
	assert_true(scene._round_active, "Miss #1 keeps Solo round active for 2nd attempt")
	assert_true(scene._solo_timer_paused, "Miss #1 pauses Solo timer")
	assert_true(scene._remediation_overlay.visible and scene._remediation_overlay.get_cooldown_left() > 0.0, "Miss #1 opens Remediation dialog with 3s read cooldown")
	assert_true(scene._remediation_overlay._example_rich.text.contains(cur_target), "Remediation shows filled Second Example")
	scene._remediation_overlay.skip_cooldown_for_test()
	scene._remediation_overlay._action_btn.pressed.emit()
	await process_frame
	assert_true(not scene._remediation_overlay.visible and not scene._solo_timer_paused, "Dismissing Remediation unpauses timer")

	# Miss #2 -> ends round, hides audio button
	var second_wrong := ""
	for c_opt: String in board.get_choice_texts():
		if c_opt.to_lower() != cur_target.to_lower() and not board._crossed.has(c_opt.to_lower()) and not board._eliminated_5050.has(c_opt.to_lower()):
			second_wrong = c_opt
			break
	if second_wrong.is_empty():
		second_wrong = wrong_choice
	board._selected_choice = second_wrong
	scene._on_check_pressed()
	await process_frame
	assert_true(not scene._round_active and scene.feedback_side.visible, "Miss #2 ends Solo round into feedback panel")
	assert_true(not scene.feedback_audio_button.visible, "Collocations hides audio/speaker button in feedback")

	# 4. MP 2-attempt elimination + 6.5s hold + Repeat Spotlight (ONLY when nobody solves)
	var mp_session: Node = root.get_node("MatchSession")
	mp_session.call("leave_room")
	mp_session.transport_mode = mp_session.TransportMode.LAN_ENET
	mp_session.set("is_mp_active", true)
	mp_session.set("players", {1: mp_session.call("_make_player_record", "Dad"), 2: mp_session.call("_make_player_record", "Kid")})
	var mp_q := CollocationsLogic.select_entries(bank, 5, "All", "all", {}, [], false, 0)
	mp_session.call("start_match", mp_q, {"game_type": "collocations", "difficulty": "all", "session_length": 5, "timer_enabled": true, "timer_seconds": 10})
	await process_frame

	var last_rf := {}
	var rf_cb := func(_wid: int, _wn: String, _pts: int, reason: String, _sc: Dictionary, _st: Dictionary, _ht: Dictionary, we: Dictionary) -> void:
		last_rf["reason"] = reason
		last_rf["entry"] = we
	mp_session.round_finished.connect(rf_cb)

	var r0 := mp_q[0]
	var r0_wrong := ""
	for c_opt: Variant in r0.get("round_choices", []):
		if str(c_opt).to_lower() != str(r0.get("word", "")).to_lower():
			r0_wrong = str(c_opt)
			break
	mp_session.call("_server_handle_submit_answer", 2, r0_wrong)
	assert_eq(int(mp_session.call("get_peer_attempts_left", 2)), 1, "MP miss #1 reduces Kid to 1 attempt")
	assert_true(bool(mp_session.get("_round_active")), "Round stays active while attempts remain")
	mp_session.call("_server_handle_submit_answer", 2, r0_wrong)
	assert_eq(int(mp_session.call("get_peer_attempts_left", 2)), 0, "MP miss #2 eliminates Kid")
	assert_true(bool(mp_session.get("_round_active")), "Round stays active for Dad until Dad misses twice or solves")
	mp_session.call("_server_handle_submit_answer", 1, r0_wrong)
	mp_session.call("_server_handle_submit_answer", 1, r0_wrong)
	assert_true(not bool(mp_session.get("_round_active")), "All players missing twice resolves round as all_missed")
	assert_eq(str(last_rf.get("reason", "")), "all_missed", "Reason is all_missed")
	assert_true(is_equal_approx(float(last_rf.get("entry", {}).get("feedback_hold_sec", 0.0)), 6.5), "Unsolved MP Collocations broadcasts 6.5s hold")
	assert_true(bool(last_rf.get("entry", {}).get("repeat_scheduled", false)), "Unsolved MP Collocations schedules Repeat Spotlight")
	var q_after: Array = mp_session.call("get_word_queue")
	assert_eq(q_after.size(), 6, "Repeat Spotlight dynamically extends MP queue from 5 to 6")
	assert_true(bool(q_after[4].get("is_repeat_spotlight", false)), "Repeat Spotlight placed 3 rounds later (index 4)")
	assert_eq(str(q_after[4].get("sentence", "")), str(r0.get("second_example", "")), "Repeat Spotlight prompts using Second Example")

	# Solved round with 1 player wrong does NOT schedule Repeat Spotlight
	mp_session.call("advance_to_next_round")
	var r1 := (mp_session.call("get_word_queue") as Array)[1] as Dictionary
	var r1_right := str(r1.get("word", ""))
	var r1_wrong := ""
	for c_opt: Variant in r1.get("round_choices", []):
		if str(c_opt).to_lower() != r1_right.to_lower():
			r1_wrong = str(c_opt)
			break
	mp_session.call("_server_handle_submit_answer", 2, r1_wrong)
	mp_session.call("_server_handle_submit_answer", 1, r1_right)
	assert_true(not bool(last_rf.get("entry", {}).get("repeat_scheduled", false)), "Solved round never triggers Repeat Spotlight")
	mp_session.round_finished.disconnect(rf_cb)
	mp_session.call("leave_room")

	# 5. Client-side Post-Match Personal Remediation (10s delay) & Queued Rematch
	scene._mp_personal_missed.assign([r1])
	scene._on_mp_match_ended({1: 150, 2: 0}, {1: 1, 2: 0}, {1: 3, 2: 3}, {1: {"name": "Dad", "score": 150, "best_streak": 1, "solved_words": [r1_right]}, 2: {"name": "Kid", "score": 0, "best_streak": 0, "solved_words": []}}, "Session complete!")
	await process_frame
	assert_true(scene._remediation_overlay.visible, "Player with personal MP miss enters Post-Match Remediation before Summary")
	assert_true(not scene.summary_view.visible, "Summary stays hidden while Post-Match Remediation active")
	assert_true(scene._remediation_overlay.get_cooldown_left() >= 9.0, "Post-Match card enforces 10s read delay")
	scene._on_mp_rematch_requested("Dad", {"game_type": "collocations", "session_length": 5, "timer_seconds": 10})
	await process_frame
	assert_true(not scene.rematch_confirm_overlay.visible, "Incoming rematch invite is queued while reading Post-Match Remediation")
	scene._remediation_overlay.skip_cooldown_for_test()
	scene._remediation_overlay._action_btn.pressed.emit()
	await process_frame
	assert_true(not scene._remediation_overlay.visible and scene.summary_view.visible, "Summary appears once Post-Match Remediation completes")
	assert_true(scene.rematch_confirm_overlay.visible, "Queued rematch popup appears cleanly once Post-Match Remediation finishes")

	scene.queue_free()
	await process_frame
	return true


func _count_hint_rings(flow: HFlowContainer) -> int:
	var rings := 0
	for cell: Node in flow.get_children():
		for child: Node in cell.get_children():
			if child is Panel:
				rings += 1
	return rings
