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
		"test_match_transport_and_unified_session",
		"test_profile_store_and_play_games_port",
		"test_game_module_and_all_arcade_boards",
		"test_word_bank_and_modal_focus",
		"test_collocations_module_and_compact_hub_cards",
		"test_wordstack_arena_module_and_multiplayer",
		"test_mp_version_guard_and_lag_sync",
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
	var words: Array[Dictionary] = WordBank.load_words_from_file("res://data/words.json")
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
	var words: Array[Dictionary] = WordBank.load_words_from_file("res://data/words.json")
	var five: Array[Dictionary] = WordBank.select_session_words(words, "All", "All", 5)
	assert_eq(five.size(), 5, "select_session_words returns 5 words")
	assert_true(bool(five[4].get("boss_eligible", false)), "5th word is boss_eligible")
	var ten: Array[Dictionary] = WordBank.select_session_words(words, "B2", "All", 10)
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
	assert_eq(platform.profile.save_stats(stats), OK, "atomic save to user://")
	var loaded: Dictionary = platform.profile.load_stats()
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
	scene.set_play_mode(scene.PlayMode.HOST_MP)
	scene.join_code_edit.text = "7F000001-1B58"
	scene.set_play_mode(scene.PlayMode.JOIN_MP)
	assert_eq(scene.join_code_edit.text, "", "Join Room clears room code input")

	# Timed game disables Quit button while timer is running; Clue/Penalty/Countdown/Diamond controls removed
	assert_true(scene.get_node_or_null("%ClueOption") == null, "ClueOption removed")
	assert_true(scene.get_node_or_null("%WrongPenaltyOption") == null, "WrongPenaltyOption removed")
	assert_true(scene.get_node_or_null("%TimerEnabledCheck") == null, "TimerEnabledCheck removed")
	assert_true(scene.get_node_or_null("%LivesHBox") == null, "LivesHBox / Diamonds removed")
	assert_eq((scene.get_node("%TimerDurationLabel") as Label).text, "Game Mode", "TimerDurationLabel renamed to Game Mode")

	scene.set_play_mode(scene.PlayMode.SOLO)
	scene.set_cefr_selection("B2")
	scene.timer_duration_option.select(0)  # 10s
	scene.start_session()
	await process_frame
	# Ensure a >=7-letter word so 2 auto-assists + 1 manual hint stays < 50%
	var long_entry: Dictionary = {}
	for w: Dictionary in scene.get_word_bank().get_anagram_bank():
		if str(w.get("word", "")).length() >= 7:
			long_entry = w
			break
	if not long_entry.is_empty():
		var mp_session: Node = root.get_node("MatchSession")
		var long_q: Array[Dictionary] = [long_entry, long_entry, long_entry, long_entry, long_entry]
		mp_session.call("start_solo_match", long_q, scene.gather_settings())
		await process_frame

	assert_eq(scene.timer_duration_option.get_item_id(0), 10, "timer option 0 is 10s")
	assert_eq(scene.timer_duration_option.get_item_id(1), 20, "timer option 1 is 20s")
	assert_eq(scene.timer_duration_option.get_item_id(2), 30, "timer option 2 is 30s")
	assert_true(scene.definition_label.visible and scene.secondary_clue_label.visible, "Both clues shown automatically")
	assert_true(scene.get_node_or_null("%QuickTypeHBox") == null, "QuickTypeHBox removed")
	assert_eq(scene.clear_button.get_parent(), scene.action_hbox, "Clear button moved outside Answer Row")
	assert_true(scene.quit_match_button.disabled, "Quit button disabled while timer is running")

	# Keyboard typing selects even the 1st focused tile and removes its letter from tilebank
	var ana_board := scene.get_active_board() as AnagramBoard
	assert_true(ana_board != null, "Word Anagram mounts AnagramBoard inside MiniGameMount")
	var first_tile_btn: Button = ana_board.get_tile_state(0)["btn"] as Button
	assert_true(first_tile_btn.has_focus(), "1st tile starts with focus")
	var tile0_letter: String = str(ana_board.get_tile_state(0)["letter"])
	var tile0_ev := InputEventKey.new()
	tile0_ev.pressed = true
	tile0_ev.unicode = tile0_letter.unicode_at(0)
	scene._unhandled_input(tile0_ev)
	assert_true(bool(ana_board.get_tile_state(0)["used"]), "Keyboard typing marks 1st tile used")
	assert_true(first_tile_btn.disabled, "1st tile disabled after keyboard select")
	assert_eq(first_tile_btn.text, "", "1st tile letter removed from tilebank")
	assert_true(not first_tile_btn.has_focus(), "Focus cleared from used 1st tile")

	var bs_ev := InputEventKey.new()
	bs_ev.pressed = true
	bs_ev.keycode = KEY_BACKSPACE
	scene._unhandled_input(bs_ev)
	assert_eq(ana_board.get_submission_payload(), "", "Backspace removes last typed letter")
	assert_eq(first_tile_btn.text, tile0_letter, "Backspace restores 1st tile letter to tilebank")

	scene._unhandled_input(tile0_ev)
	var del_ev := InputEventKey.new()
	del_ev.pressed = true
	del_ev.keycode = KEY_DELETE
	scene._unhandled_input(del_ev)
	assert_eq(ana_board.get_submission_payload(), "", "Delete removes last typed letter")

	# 1st auto-assist reveals with circle animation; 2nd auto-assist does NOT animate; manual Hint DOES animate
	var mp_s: Node = root.get_node("MatchSession")
	mp_s.call("tick", 3.4)
	assert_true(ana_board.get_hint_row_visible(), "Hint row with 'Hint:' prefix shown on auto-assist")
	assert_eq(ana_board.get_submission_payload(), "", "Auto-assist does not insert letter into answer slots")
	var rings_after_first := ana_board.get_hint_ring_count()
	assert_eq(rings_after_first, 1, "1st revealed letter spawns circle animation")

	mp_s.call("tick", 3.4)
	var rings_after_second := ana_board.get_hint_ring_count()
	assert_eq(rings_after_second, 1, "2nd auto-assist letter does not spawn extra circle animation")

	scene.trigger_hint()
	var rings_after_manual := ana_board.get_hint_ring_count()
	assert_eq(rings_after_manual, 2, "Manual Hint click always spawns circle animation")

	# Wrong check triggers 2.0s lockout; skipping enables Quit -> Setup; Endless Finish opens Summary
	var target_w: String = str(scene.get_current_entry().get("word", "")).to_upper()
	for k: int in range(target_w.length()):
		var reverse_ch: String = target_w.substr(target_w.length() - 1 - k, 1)
		var t_idx: int = ana_board.find_unused_tile_for(reverse_ch)
		if t_idx != -1:
			ana_board.click_tile(t_idx)
	if ana_board.get_submission_payload() == target_w and ana_board.get_slot_count() >= 2:
		ana_board.click_slot(0)
		ana_board.click_tile(ana_board.find_unused_tile_for(target_w.substr(0, 1)))
	if ana_board.get_submission_payload() != target_w:
		scene.submit_answer()
		assert_true(is_equal_approx(scene.get_lockout_left(), 2.0), "Wrong check enforces 2.0s lockout")
		assert_true(scene.check_button.disabled, "Check button disabled during 2.0s lockout")

	scene.skip_round()
	await process_frame
	assert_true(not scene.quit_match_button.disabled, "Quit button enabled after turn ends")
	scene.quit_match_button.pressed.emit()
	assert_true(scene.quit_confirm_overlay.visible, "Quit confirmation dialog opens")
	scene.confirm_quit_btn.pressed.emit()
	await process_frame
	assert_true(scene.setup_view.visible, "Confirming quit returns to SetupView")

	scene.select_session_length(0)  # Endless
	scene.start_session()
	await process_frame
	assert_eq(scene.progress_label.text, "Word 1 (Endless)", "Endless mode displays Endless progress label")
	assert_true(not scene.quit_match_button.disabled, "Endless Finish button stays enabled while timer runs")
	scene.skip_round()
	await process_frame
	scene.quit_match_button.pressed.emit()
	scene.confirm_quit_btn.pressed.emit()
	await process_frame
	assert_true(scene.summary_view.visible, "Confirming Finish in Endless opens SummaryView")
	assert_eq(scene.summary_title_label.text, "Endless Run Complete!", "Endless summary shows Endless Run Complete!")

	scene.queue_free()
	await process_frame
	return true



func test_five_word_solo_loop() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	var mp_s: Node = root.get_node("MatchSession")
	root.add_child(scene)
	await process_frame

	# Verify Setup -> 5-Word Loop -> Merged CluePanel Feedback -> Summary
	scene.timer_duration_option.select(0)  # 10 Seconds
	scene.length_option.select(0)          # 5 Words (Test)
	assert_true(scene.music_player.playing, "Chill BGM plays in Setup/Settings scene")
	scene.start_session()
	await process_frame

	assert_true(not scene.music_player.playing, "Setup BGM stops when entering GameView")
	assert_true(scene.game_view.visible, "GameView shown on start")
	assert_eq(scene.progress_label.text, "Word 1 / 5", "starts at Word 1 / 5")
	assert_true(scene.timer_hbox.visible, "Timer box always visible")

	# Solve all 5 words by clicking matching tiles in order
	for round_i: int in range(5):
		var target: String = str(scene.get_current_entry().get("word", "")).to_upper()
		var ana_b := scene.get_active_board() as AnagramBoard
		for k: int in range(target.length()):
			var needed: String = target.substr(k, 1)
			if ana_b.get_slot_letter(k) == needed:
				continue
			var tile_idx: int = ana_b.find_unused_tile_for(needed)
			if tile_idx != -1:
				ana_b.click_tile(tile_idx)
		scene.submit_answer()
		assert_true(scene.feedback_side.visible, "Merged FeedbackSide in CluePanel visible after solving word %d" % (round_i + 1))
		assert_true(scene.next_word_button.visible, "NextWordButton visible below tiles after solving word %d" % (round_i + 1))
		assert_eq(scene.next_word_button.get_parent(), scene.game_view, "NextWordButton placed directly under GameView below tile bank")
		assert_eq(scene.feedback_audio_button.text, "🔊", "Audio button shows speaker icon only")
		assert_true(scene.fireworks_layer.get_child_count() >= 1, "Fireworks burst spawned on solve %d" % (round_i + 1))
		var ex_col: Color = scene.example_rich_label.get_theme_color("default_color")
		assert_true(ex_col.g > ex_col.r and ex_col.g > ex_col.b, "Example sentence uses green color")
		scene.feedback_audio_button.pressed.emit()
		assert_true(scene.get_node_or_null("%AudioButton") == null, "Top AudioButton removed")
		assert_true(scene.get_node_or_null("%AudioStatusLabel") == null, "AudioStatusLabel removed")
		scene.next_word_button.pressed.emit()
		await process_frame

	assert_true(scene.summary_view.visible, "SummaryView shown after 5 words")
	assert_eq(scene.summary_words_vbox.get_child_count(), 5, "SummaryView lists all 5 words played")
	assert_true(int(mp_s.call("get_local_score")) > 0, "Final score > 0 after solving 5 words")
	scene.queue_free()
	await process_frame
	return true



func test_expanded_word_bank_and_review() -> bool:
	var words: Array[Dictionary] = WordBank.load_words_from_file("res://data/words.json")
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

	# Review Missed prioritizes missed words (including boss_eligible) ahead of non-missed filler words
	var missed_id1 := str(words[0]["id"])
	var missed_boss_id := ""
	for w: Dictionary in words:
		if bool(w.get("boss_eligible", false)) and str(w.get("id", "")) != missed_id1:
			missed_boss_id = str(w["id"])
			break
	var mastery_mock := {
		missed_id1: {"seen": 2, "solved": 0, "missed": 2},
		missed_boss_id: {"seen": 3, "solved": 1, "missed": 2},
	}
	var review_q: Array[Dictionary] = WordBank.select_session_words(words, "All", "Review Missed", 5, mastery_mock)
	assert_eq(review_q.size(), 5, "Review Missed returns requested 5 words")
	var first_two_ids := [str(review_q[0]["id"]), str(review_q[1]["id"])]
	assert_true(first_two_ids.has(missed_id1) and first_two_ids.has(missed_boss_id), "Review Missed keeps missed boss_eligible words at front ahead of filler")
	return true


func test_v2_save_migration_and_mastery() -> bool:
	var platform: Node = root.get_node("Platform")
	var v1_raw := {
		"version": 1,
		"best_score": 450,
		"best_streak": 7,
		"sessions_played": 3,
	}
	var migrated: Dictionary = ProfileStore.migrate_save_data(v1_raw)
	assert_eq(int(migrated.get("version", 0)), 2, "v1 save migrates to version 2")
	assert_eq(int(migrated.get("best_score", 0)), 450, "v1 best_score preserved")
	assert_eq(int(migrated.get("best_streak", 0)), 7, "v1 best_streak preserved")
	assert_eq(int(migrated.get("sessions_played", 0)), 3, "v1 sessions_played preserved")
	assert_true(migrated.get("word_mastery") is Dictionary, "v2 adds word_mastery dict")
	assert_true(migrated.get("topic_stars") is Dictionary, "v2 adds topic_stars dict")
	assert_true(migrated.get("badges") is Array, "v2 adds badges array")
	assert_true(migrated.get("settings") is Dictionary, "v2 adds settings dict")

	# Record word mastery & session summary (restoring prior stats afterward)
	var prev_stats: Dictionary = platform.profile.load_stats().duplicate(true)
	platform.profile.record_word_result("a1_apple", true)
	var m_map: Dictionary = platform.profile.get_word_mastery_map()
	var a1_rec: Dictionary = m_map.get("a1_apple", {})
	assert_true(int(a1_rec.get("solved", 0)) >= 1, "record_word_result tracks solved count")
	var cefrs: Array[String] = ["A1", "C1"]
	platform.profile.record_session_summary(320, 5, 5, 5, "Everyday", true, cefrs)
	var updated_stats: Dictionary = platform.profile.load_stats()
	var topic_stars: Dictionary = updated_stats.get("topic_stars", {})
	assert_eq(int(topic_stars.get("Everyday", 0)), 3, "5/5 on topic earns 3 stars")
	var badges: Array = updated_stats.get("badges", [])
	assert_true(badges.has("first_win") and badges.has("perfect_run") and badges.has("boss_slayer") and badges.has("streak_5"), "Session summary unlocks expected badges")
	platform.profile.save_stats(prev_stats)
	return true


func test_word_book_and_settings_panels() -> bool:
	var platform: Node = root.get_node("Platform")
	var prev_settings: Dictionary = platform.profile.get_settings().duplicate(true)
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# Open Word Book (unified catalog across Word Anagram, Word Forge & Collocations; chunked pagination: 40 per page)
	scene.word_book_btn.pressed.emit()
	await process_frame
	assert_true(scene.word_book_panel.visible, "WordBookPanel opens")
	assert_true(scene.word_book_panel.count_label.text.find("1322") != -1, "WordBookPanel reports 1322 deduplicated words across all 3 rich games")
	assert_eq(scene.word_book_panel.list_vbox.get_child_count(), 40, "WordBookPanel loads first 40 words initially")
	assert_true(scene.word_book_panel.load_more_btn.visible, "WordBookPanel shows Load More button")
	scene.word_book_panel.load_more_btn.pressed.emit()
	await process_frame
	assert_eq(scene.word_book_panel.list_vbox.get_child_count(), 80, "Load More appends next 40 words")

	# Filter by game: Word Forge & Collocations
	scene.word_book_panel.select_game_filter("word_formation")
	await process_frame
	assert_true(scene.word_book_panel.count_label.text.find("554 matching") != -1, "Word Forge filter reports 554 matching items")
	scene.word_book_panel.select_game_filter("collocations")
	await process_frame
	assert_true(scene.word_book_panel.count_label.text.find("280 matching") != -1, "Collocations filter reports 280 matching partnerships")

	# Search & merged multi-game card check (no mastery/status text)
	scene.word_book_panel.search_edit.text = "make a mistake"
	scene.word_book_panel.search_edit.text_changed.emit("make a mistake")
	await process_frame
	assert_eq(scene.word_book_panel.list_vbox.get_child_count(), 1, "Search narrows Collocations to 'make a mistake'")
	var col_card_txt := _collect_label_text(scene.word_book_panel.list_vbox)
	assert_true(col_card_txt.find("MAKE A MISTAKE") != -1, "Collocations card displays full phrase headword")
	assert_true(col_card_txt.find("Solved") == -1, "Word Book card omits Solved/mastery counter")

	scene.word_book_panel.select_game_filter("all")
	scene.word_book_panel.search_edit.text = "resilience"
	scene.word_book_panel.search_edit.text_changed.emit("resilience")
	await process_frame
	assert_eq(scene.word_book_panel.list_vbox.get_child_count(), 1, "Overlapping word 'resilience' deduplicated into 1 merged card")
	var merged_txt := _collect_label_text(scene.word_book_panel.list_vbox)
	assert_true(merged_txt.find("Word Anagram") != -1 and merged_txt.find("Word Forge") != -1, "Merged card shows both Word Anagram and Word Forge badges")
	assert_true(merged_txt.find("[RESILIENT]") != -1, "Merged card includes Word Forge stem details")

	scene.word_book_panel.close_btn.pressed.emit()
	await process_frame
	assert_true(not scene.word_book_panel.visible, "WordBookPanel closes")

	# Open Settings, toggle sliders & accessibility
	scene.settings_btn.pressed.emit()
	await process_frame
	assert_true(scene.settings_panel.visible, "SettingsPanel opens")
	var exp_ver := "v%s (Build %d)" % [str(ProjectSettings.get_setting("application/config/version", "1.0.0")), int(ProjectSettings.get_setting("application/config/build_number", 1))]
	assert_true(scene.settings_panel.version_label.visible and scene.settings_panel.version_label.text.contains(exp_ver), "SettingsPanel displays app version and build number")
	scene.settings_panel.music_slider.value = 0.0
	scene.settings_panel.reduce_motion_check.button_pressed = true
	scene.settings_panel.large_text_check.button_pressed = true
	await process_frame
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")), "Music bus mutes at slider 0")
	assert_true(scene.is_reduce_motion_enabled(), "Reduce Motion flag propagates to main")
	scene.settings_panel.close_btn.pressed.emit()
	await process_frame
	assert_true(not scene.settings_panel.visible, "SettingsPanel closes")

	platform.profile.update_settings(prev_settings)
	scene.queue_free()
	await process_frame
	return true



func test_deep_link_parser() -> bool:
	var platform: Node = root.get_node("Platform")
	var mp_s: Node = root.get_node("MatchSession")
	assert_eq(str(platform.call("parse_join_code_from_url", "vocabgame://join?code=k9x4m2")), "K9X4M2", "parses basic deep link code")
	assert_eq(str(platform.call("parse_join_code_from_url", "vocabgame://join?mode=relay&code=ab12cd&v=2")), "AB12CD", "parses deep link code with multiple params")
	assert_eq(str(platform.call("parse_join_code_from_url", "vocabgame://home")), "", "empty when deep link lacks code")
	var dl_parsed: Dictionary = RelayDirectory.parse_join_target("vocabgame://join?code=k9x4m2")
	assert_true(bool(dl_parsed.get("was_deep_link", false)) and bool(dl_parsed.get("is_relay_code", false)), "parse_join_target detects deep-linked relay code")
	assert_eq(str(dl_parsed.get("target", "")), "K9X4M2", "parse_join_target extracts uppercase target code")
	var lan_parsed: Dictionary = RelayDirectory.parse_join_target("192.168.1.50:7000")
	assert_true(not bool(lan_parsed.get("is_relay_code", true)) and bool(lan_parsed.get("is_lan_target", false)), "parse_join_target distinguishes LAN IP:port from relay code")
	return true


func test_mp_ui_constraints() -> bool:
	var platform: Node = root.get_node("Platform")
	var prev_settings: Dictionary = platform.profile.get_settings().duplicate(true)
	var mp_session: Node = root.get_node("MatchSession")
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# 0. Relay URL normalization, legacy localhost save migration, & collapsible Advanced UI
	assert_eq(RelayWakeHelper.normalize_relay_url("https://vocab-game-relay-server.onrender.com/"), "wss://vocab-game-relay-server.onrender.com", "Normalizes https Render URL to wss without trailing slash")
	assert_eq(RelayWakeHelper.normalize_relay_url("http://127.0.0.1:8765/"), "ws://127.0.0.1:8765", "Normalizes http localhost URL to ws")
	assert_eq(RelayWakeHelper.to_http_health_url("wss://vocab-game-relay-server.onrender.com"), "https://vocab-game-relay-server.onrender.com/", "Builds Render HTTP health-check URL cleanly")
	assert_true(RelayWakeHelper.is_local_url("ws://127.0.0.1:59999"), "Detects local relay URLs")
	assert_true(not RelayWakeHelper.is_local_url("wss://vocab-game-relay-server.onrender.com"), "Detects remote Render URL as non-local")

	var migrated_legacy: Dictionary = ProfileStore.migrate_save_data({"version": 2, "settings": {"relay_url": "ws://127.0.0.1:8765"}})
	assert_eq(str((migrated_legacy.get("settings", {}) as Dictionary).get("relay_url", "")), "wss://vocab-game-relay-server.onrender.com", "Upgrades legacy localhost relay default to Render")
	var migrated_custom: Dictionary = ProfileStore.migrate_save_data({"version": 2, "settings": {"relay_url": "wss://custom.example.com"}})
	assert_eq(str((migrated_custom.get("settings", {}) as Dictionary).get("relay_url", "")), "wss://custom.example.com", "Preserves custom user relay URL during migration")

	platform.profile.set_saved_relay_url("ws://192.168.1.50:8765")
	platform.profile.update_settings({"reduce_motion": false})
	assert_eq(platform.profile.get_saved_relay_url(), "ws://192.168.1.50:8765", "saved relay URL preserved across settings update")

	# Collapsible Advanced Server UI starts collapsed and Reset restores Render default
	assert_true(not scene.advanced_server_box.visible, "Advanced Server panel starts collapsed")
	scene.advanced_server_btn.button_pressed = true
	await process_frame
	assert_true(scene.advanced_server_box.visible, "Advanced Server panel expands on toggle")
	scene.reset_relay_url_btn.pressed.emit()
	assert_eq(scene.relay_url_edit.text, "wss://vocab-game-relay-server.onrender.com", "Reset restores Render default relay URL")
	platform.profile.update_settings(prev_settings)

	# 1. Email invite UI removed; Create Room button visible
	assert_true(scene.get_node_or_null("%EmailInviteEdit") == null, "EmailInviteEdit removed")
	assert_true(scene.get_node_or_null("%EmailInviteBtn") == null, "EmailInviteBtn removed")
	assert_true(scene.create_room_btn.visible and scene.create_room_btn.text == "Create Room", "Create Room button visible with label 'Create Room'")

	# 2. In-process FakeRelaySocket adapter exercises RelayDirectory availability, room_info, and cold-start waking
	var dir_events := {"avail_ok": false, "avail_msg": "", "room_info": {}, "woke_msg": ""}
	var on_avail := func(ok: bool, msg: String) -> void:
		dir_events["avail_ok"] = ok
		dir_events["avail_msg"] = msg
	var on_rinfo := func(info: Dictionary) -> void:
		dir_events["room_info"] = info
	var on_conn_status := func(msg: String, _is_conn: bool) -> void:
		if msg.contains("waking up"):
			dir_events["woke_msg"] = msg
	mp_session.relay_availability_checked.connect(on_avail)
	mp_session.room_info_received.connect(on_rinfo)
	mp_session.connection_status_changed.connect(on_conn_status)

	var fake_mode := {"behavior": "found"}
	mp_session.set_relay_socket_factory(func() -> Variant:
		return FakeRelayDirectorySocket.new(fake_mode)
	)
	mp_session.check_relay_availability("ws://127.0.0.1:8765")
	await process_frame
	await process_frame
	assert_true(bool(dir_events["avail_ok"]), "FakeRelaySocket verifies relay availability without live port")

	mp_session.query_room_info("K9X4M2", "ws://127.0.0.1:8765")
	await process_frame
	await process_frame
	assert_true(bool((dir_events["room_info"] as Dictionary).get("found", false)), "FakeRelaySocket verifies room_info found")
	assert_eq(str((dir_events["room_info"] as Dictionary).get("host_name", "")), "Dad", "FakeRelaySocket returns host metadata")

	fake_mode["behavior"] = "not_found"
	dir_events["room_info"] = {}
	mp_session.query_room_info("ZZZZ99", "ws://127.0.0.1:8765")
	await process_frame
	await process_frame
	assert_true(not bool((dir_events["room_info"] as Dictionary).get("found", true)), "FakeRelaySocket verifies room_info not found")

	fake_mode["behavior"] = "closed_immediate"
	dir_events["avail_ok"] = true
	mp_session.check_relay_availability("wss://coldstart.example.com")
	await process_frame
	assert_true(str(dir_events["woke_msg"]).contains("waking up"), "Remote cold-start failure emits waking status")

	# Advancing past 35s cold-start window triggers unreachable timeout on both probe_relay and query_room_info
	var relay_dir := mp_session.get_node("RelayDirectory") as RelayDirectory
	for _step: int in range(25):
		relay_dir._process(3.5)
	assert_true(not bool(dir_events["avail_ok"]), "Remote probe_relay unreachable timeout emits available=false")
	dir_events["room_info"] = {"found": true}
	mp_session.query_room_info("UNRCH1", "wss://coldstart.example.com")
	for _step2: int in range(25):
		relay_dir._process(3.5)
	assert_true(not bool((dir_events["room_info"] as Dictionary).get("found", true)), "Remote query_room_info unreachable timeout emits found=false")

	mp_session.leave_room()
	mp_session.relay_availability_checked.disconnect(on_avail)
	mp_session.room_info_received.disconnect(on_rinfo)
	mp_session.connection_status_changed.disconnect(on_conn_status)
	mp_session.set_relay_socket_factory(Callable())

	# Entering Host Match probes relay server without auto-creating a room (immediate connect failure / closed)
	mp_session.set_relay_socket_factory(func() -> Variant:
		return FakeRelayDirectorySocket.new({"behavior": "closed_immediate"})
	)
	scene.relay_url_edit.text = "ws://127.0.0.1:59999"
	scene.set_play_mode(scene.PlayMode.HOST_MP)
	assert_true(scene.filters_grid.visible, "Filter grid stays visible in Host Match")
	await process_frame
	await process_frame
	mp_session.set_relay_socket_factory(Callable())
	assert_true(not bool(mp_session.get("is_mp_active")), "Host probe does not start active session on failure")
	assert_eq(scene.room_code_label.text, "Code: Unavailable", "Host room code marks Unavailable on failure")
	assert_true(scene.create_room_btn.disabled, "Create Room disabled when relay is unavailable")
	assert_true(scene.copy_code_btn.disabled, "Copy code disabled when relay is unavailable")
	assert_true(scene.start_button.disabled, "Start Match disabled when relay is unavailable")
	assert_true(scene.lobby_status_label.text.find("Relay server not available") != -1, "Lobby status warns relay server not available")

	# 3. Join Room hides Filter Grid and shows Multiplayer Panel + multi-value format_settings_summary
	scene.set_play_mode(scene.PlayMode.JOIN_MP)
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
	var lb_ui := LoopbackMatchTransport.new()
	root.add_child(lb_ui)
	var sample_entry: Dictionary = scene.get_word_bank().get_anagram_bank()[0]
	var ui_settings: Dictionary = scene.gather_settings()
	mp_session.call("host_with_transport", lb_ui, "Host", ui_settings, "UIHINT")
	var sample_q: Array[Dictionary] = [sample_entry]
	mp_session.call("start_match", sample_q, ui_settings)
	await process_frame
	assert_true(scene.hint_button.disabled, "Hint button disabled in multiplayer mode")
	scene.trigger_hint()
	assert_eq(int(mp_session.call("get_revealed_count")), 0, "Hint press ignored in multiplayer mode")
	var mp_board := scene.get_active_board() as AnagramBoard
	assert_true(mp_board != null and not mp_board.get_hint_row_visible(), "Hint row not triggered in multiplayer mode")

	mp_session.call("leave_room")
	lb_ui.queue_free()
	scene.queue_free()
	await process_frame
	return true



func test_summary_order_filters_font_and_mp_leaver() -> bool:
	var platform: Node = root.get_node("Platform")
	var mp_session: Node = root.get_node("MatchSession")
	var main_script: Script = load("res://main.gd")
	var prev_settings: Dictionary = platform.profile.get_settings().duplicate(true)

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
	platform.profile.update_settings({"large_text": true})
	await process_frame
	assert_true(scene.get_effective_font_scale_value() > 1.35, "Large Text Mode is bigger than 1.35")

	# 3. Unsolved summary word card uses red color & MP preserves leaving player's score + solved words
	scene.show_summary({"history": sample_history.duplicate(true), "commit_profile": false})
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
	var lb_sum := LoopbackMatchTransport.new()
	root.add_child(lb_sum)
	mp_session.call("host_with_transport", lb_sum, "Alice", scene.gather_settings(), "SUM001")
	lb_sum.simulate_peer_joined(2, "Bob")
	lb_sum.broadcast_from_host({
		"op": "match_ended",
		"scores": {1: 220, 2: 80},
		"streaks": {1: 1, 2: 1},
		"hearts": {1: 3, 2: 3},
		"players": fake_players,
		"reason": "Opponent disconnected.",
	}, true)
	await process_frame
	assert_true(scene.mp_standings_label.text.find("Bob (Left): 80 pts") != -1, "Standings keep leaving player's name, (Left) tag, and score")
	assert_true(scene.mp_standings_label.text.find("Solved (1): CAT") != -1, "Standings show words solved by leaving player")
	assert_true(scene.mp_standings_label.text.find("Solved (1): UBIQUITOUS") != -1, "Standings show words solved by staying player")
	mp_session.call("leave_room")
	lb_sum.queue_free()

	# 4. Verify MatchSession roster archives midgame leaver via LoopbackMatchTransport
	var lb_leaver := LoopbackMatchTransport.new()
	root.add_child(lb_leaver)
	var ended_holder := {"snap": {}}
	var on_ended_snap := func(_sc: Dictionary, _st: Dictionary, _ht: Dictionary, final_p: Dictionary, _r: String) -> void:
		ended_holder["snap"] = final_p
	mp_session.match_ended.connect(on_ended_snap)
	var leaver_settings := {"game_type": "anagram", "session_length": 2, "timer_enabled": true, "timer_seconds": 20}
	mp_session.call("host_with_transport", lb_leaver, "HostA", leaver_settings, "LEAVE1")
	lb_leaver.simulate_peer_joined(2, "GuestB")
	var leave_q: Array[Dictionary] = [
		{"id": "lv1", "word": "APPLE", "cefr": "A1", "topic": "Food", "definition": "Fruit."},
		{"id": "lv2", "word": "BERRY", "cefr": "A1", "topic": "Food", "definition": "Small fruit."},
	]
	mp_session.call("start_match", leave_q, leaver_settings)
	lb_leaver.inject_from_peer(2, {"op": "submit_answer", "guess": "APPLE"})
	var bob_score := int((mp_session.get("players") as Dictionary)[2]["score"])
	lb_leaver.simulate_peer_left(2)
	var ended_snap: Dictionary = ended_holder["snap"] as Dictionary
	assert_true(ended_snap.has(2) and bool(ended_snap[2]["left"]) and int(ended_snap[2]["score"]) == bob_score and bob_score > 0, "MatchSession archives leaver score and left flag")
	assert_eq((ended_snap[2]["solved_words"] as Array).size(), 1, "MatchSession archives leaver solved_words")

	mp_session.match_ended.disconnect(on_ended_snap)
	mp_session.call("leave_room")
	lb_leaver.queue_free()
	platform.profile.update_settings(prev_settings)
	scene.queue_free()
	await process_frame
	return true



func test_how_to_play_modal() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# 1. Opens on HubView; selecting Word Anagram navigates to SetupView with ? left of TitleLabel
	assert_true(scene.hub_view.visible and not scene.setup_view.visible, "App starts on initial Game Select HubView")
	scene.select_game("anagram")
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
	scene.back_to_hub_btn.pressed.emit()
	await process_frame
	assert_true(scene.hub_view.visible, "Back to Games returns cleanly to HubView")
	scene.select_game("word_formation")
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
	scene.start_session()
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
	scene.set_play_mode(scene.PlayMode.HOST_MP)
	var mp_length_ids: Array[int] = []
	for i: int in range(scene.length_option.item_count):
		mp_length_ids.append(scene.length_option.get_item_id(i))
	assert_eq(mp_length_ids, [5, 10, 25, 40], "Host MP session lengths exclude Endless")
	scene.set_play_mode(scene.PlayMode.SOLO)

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
	var ana_bank: Array[Dictionary] = scene.get_word_bank().get_anagram_bank()
	var sub_q: Array[Dictionary] = WordBank.select_session_words(ana_bank, ["B1", "B2"], ["Food", "Technology"], 10)
	assert_eq(sub_q.size(), 10, "Multi-filter selects 10 words cleanly")
	for item: Dictionary in sub_q:
		assert_true(str(item.get("cefr", "")) in ["B1", "B2"] and str(item.get("topic", "")) in ["Food", "Technology"], "Picked word matches multi-select filters")

	var first_ids: Array[String] = []
	for item: Dictionary in sub_q:
		first_ids.append(str(item.get("id", "")))
	var second_q: Array[Dictionary] = WordBank.select_session_words(ana_bank, ["B1", "B2"], ["Food", "Technology"], 10, {}, first_ids)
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
	var mp_session: Node = root.get_node("MatchSession")
	root.add_child(scene)
	await process_frame

	# 4-letter word -> capped after 2 reveals (2/4 == 50%)
	var w4 := {"id": "test_four", "word": "quiz", "cefr": "B1", "topic": "School", "definition": "Short test", "synonym_hint": "test", "example": "Pop quiz!", "distractors": ["r", "n"], "boss_eligible": false}
	var q4: Array[Dictionary] = [w4]
	mp_session.call("start_solo_match", q4, scene.gather_settings())
	assert_true(not scene.hint_button.disabled, "4-letter word starts with Hint enabled")
	scene.trigger_hint()
	assert_eq(int(mp_session.call("get_revealed_count")), 1, "1st Hint reveals 1 letter (1/4)")
	assert_true(not scene.hint_button.disabled, "Still < 50% (1/4) keeps Hint enabled")
	scene.trigger_hint()
	assert_eq(int(mp_session.call("get_revealed_count")), 2, "2nd Hint reveals 2nd letter (2/4)")
	assert_true(scene.hint_button.disabled, "Hint disabled once 50% (2/4) revealed")
	scene.trigger_hint()
	assert_eq(int(mp_session.call("get_revealed_count")), 2, "Extra Hint click ignored when capped")

	# 5-letter word with auto-assist -> disables Hint automatically at 3/5 (>= 50%)
	var w5 := {"id": "test_five", "word": "apple", "cefr": "A1", "topic": "Food", "definition": "Crisp fruit", "synonym_hint": "fruit", "example": "Red apple", "distractors": ["m", "t"], "boss_eligible": false}
	var q5: Array[Dictionary] = [w5]
	mp_session.call("start_solo_match", q5, scene.gather_settings())
	mp_session.call("tick", 4.1)
	mp_session.call("tick", 4.1)
	assert_true(not scene.hint_button.disabled, "2/5 revealed (<50%) still allows 1 Hint")
	mp_session.call("tick", 4.1)
	assert_eq(int(mp_session.call("get_revealed_count")), 3, "3rd auto-assist brings revealed to 3/5")
	assert_true(scene.hint_button.disabled, "Auto-assist crossing 50% disables Hint button")

	mp_session.call("leave_room")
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
	scene.set_play_mode(scene.PlayMode.JOIN_MP)
	scene.join_code_edit.grab_focus()
	scene.set_virtual_keyboard_height_px(300)
	await process_frame
	assert_true(int(scene.safe_margin.get_theme_constant("margin_bottom")) >= 320, "Virtual keyboard adds dynamic bottom inset to SafeMargin")
	scene.set_virtual_keyboard_height_px(0)
	await process_frame
	assert_eq(int(scene.safe_margin.get_theme_constant("margin_bottom")), 20, "Bottom safe margin resets when keyboard closes")
	scene.set_virtual_keyboard_height_px(-1)

	# 2. Rematch protocol: partial decline continues with remaining players
	var lb_rem := LoopbackMatchTransport.new()
	root.add_child(lb_rem)
	mp_session.call("host_with_transport", lb_rem, "Host", scene.gather_settings(), "REMATC")
	lb_rem.simulate_peer_joined(2, "Alice")
	lb_rem.simulate_peer_joined(3, "Bob")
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
	lb_rem.inject_from_peer(2, {"op": "rematch_reply", "accepted": true})
	lb_rem.inject_from_peer(3, {"op": "rematch_reply", "accepted": false})
	assert_eq(Array(notice_holder["declined"]), ["Bob"], "Decliner Bob recorded in notice")
	assert_eq(int(notice_holder["remaining"]), 1, "1 remaining accepted player triggers rematch_ready")
	assert_eq(int(notice_holder["ready_count"]), 1, "Rematch proceeds with remaining accepted players")
	assert_true(not (mp_session.get("players") as Dictionary).has(3), "Decliner removed from room players")

	# 3. Full decline cancels rematch cleanly & OK returns Host to Setup
	notice_holder["cancelled"] = ""
	mp_session.call("request_rematch", {})
	lb_rem.inject_from_peer(2, {"op": "rematch_reply", "accepted": false})
	assert_true(str(notice_holder["cancelled"]).find("Alice") != -1, "All-declined triggers rematch_cancelled")
	mp_session.rematch_cancelled.emit(str(notice_holder["cancelled"]))
	assert_true(scene.rematch_notice_overlay.visible, "Host sees RematchNoticeOverlay on full decline")
	scene.rematch_notice_ok_btn.pressed.emit()
	await process_frame
	assert_true(scene.setup_view.visible and not scene.rematch_notice_overlay.visible, "Confirming rematch notice returns Host to Setup")

	mp_session.rematch_declined_notice.disconnect(on_declined)
	mp_session.rematch_ready.disconnect(on_ready)
	mp_session.rematch_cancelled.disconnect(on_cancelled)
	mp_session.call("leave_room")
	lb_rem.queue_free()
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
	var bridge: GpgsBridgeScript = platform.gpgs
	assert_true(bridge != null, "Platform mounts GpgsBridge")

	# 1. Config JSON maps every local badge in ProfileStore.BADGE_NAMES and leaderboards
	var cfg: Dictionary = bridge.get_ids_config()
	var ach: Dictionary = cfg.get("achievements", {}) as Dictionary
	for bid_var: Variant in ProfileStore.BADGE_NAMES.keys():
		var bid := str(bid_var)
		assert_true(ach.has(bid), "gpgs_ids.json maps badge %s" % bid)
	var lbs: Dictionary = cfg.get("leaderboards", {}) as Dictionary
	assert_true(lbs.has("high_score") and lbs.has("best_streak"), "gpgs_ids.json includes high_score and best_streak leaderboards")

	# 2. Placeholder filter prevents accidental API calls on unconfigured IDs
	assert_true(not GpgsBridgeScript.is_valid_play_id("CgkI_ACH_FIRST_WIN"), "Rejects placeholder achievement ID")
	assert_true(not GpgsBridgeScript.is_valid_play_id("CgkI_HIGH_SCORE_PLACEHOLDER"), "Rejects placeholder leaderboard ID")
	assert_true(GpgsBridgeScript.is_valid_play_id("CgkIq8W5mPoQEAIQAQ"), "Accepts real Play Console ID")

	# 3. Desktop default hides Android-only Play Games buttons
	bridge.reset_default_adapter()
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if not OS.has_feature("android"):
		assert_true(not bridge.is_available(), "GPGS unavailable on Desktop by default")
		assert_true(not scene.achievements_btn.visible and not scene.leaderboards_btn.visible, "Setup Play Games buttons hidden on Desktop")
		assert_true(not scene.settings_panel.pgs_section.visible, "Settings PgsSection hidden on Desktop")

	# 4. Injected PlayGamesPort adapter shows UI and dispatches sign-in, timeouts, UI views, achievements & leaderboards
	var fake := FakePlayGamesAdapter.new()
	bridge.use_adapter(fake, {"app_id": "12345678901"})
	await process_frame
	assert_true(scene.achievements_btn.visible and scene.leaderboards_btn.visible, "Setup Play Games buttons visible when PlayGamesPort available")
	scene.settings_btn.pressed.emit()
	await process_frame
	assert_true(scene.settings_panel.pgs_section.visible, "Settings PgsSection visible when PlayGamesPort available")
	assert_true(not scene.settings_panel.pgs_sign_in_btn.disabled, "Sign In enabled before authentication")

	fake.call_log.clear()
	scene.achievements_btn.pressed.emit()
	await process_frame
	var pending_ops := []
	for entry: Dictionary in fake.call_log:
		pending_ops.append(str(entry.get("op", "")))
	assert_true(pending_ops.has("sign_in") and pending_ops.has("show_achievements"), "Clicking Achievements while signed out signs in and opens Achievements")

	fake.auto_complete_sign_in = false
	fake.initial_authenticated = false
	bridge.use_adapter(fake, {"app_id": "12345678901"})
	bridge.sign_in_timeout_sec = 0.05
	bridge.show_leaderboards()
	assert_true(bridge.is_signing_in(), "Pending leaderboards enters signing_in while auth deferred")
	assert_eq(bridge.get_pending_action(), &"leaderboards", "Pending action tracks leaderboards request")
	await create_timer(0.08).timeout
	assert_true(not bridge.is_signing_in(), "Timeout clears signing_in state")
	assert_eq(bridge.get_pending_action(), &"", "Timeout clears pending action")
	assert_true(bridge.get_status_text().find("timed out") != -1, "Timeout reports diagnostic message instead of hanging")

	fake.auto_complete_sign_in = true
	fake.call_log.clear()
	scene.settings_panel.pgs_sign_in_btn.pressed.emit()
	await process_frame
	assert_true(bridge.is_signed_in(), "Simulated sign-in marks player signed in")
	assert_true(scene.settings_panel.pgs_sign_in_btn.disabled, "Sign In disabled after authentication")
	scene.settings_panel.pgs_achievements_btn.pressed.emit()
	scene.settings_panel.pgs_leaderboards_btn.pressed.emit()
	var ui_ops := []
	for entry: Dictionary in fake.call_log:
		ui_ops.append(str(entry.get("op", "")))
	assert_true(ui_ops.has("sign_in") and ui_ops.has("show_achievements") and ui_ops.has("show_leaderboards"), "All Play Games UI actions dispatch cleanly")

	# 5. Diagnostic distinction between passive auth failure vs manual rejection
	fake.auto_complete_sign_in = false
	fake.initial_authenticated = false
	bridge.use_adapter(fake, {"app_id": "12345678901"})
	assert_eq(bridge.get_status_text(), "Play Games: Not signed in", "Passive auth false reports neutral status")
	bridge.sign_in()
	fake.emit_authenticated(false)
	assert_true(bridge.get_status_text().find("Sign-in failed") != -1, "Manual auth false reports actionable rejection hint")
	assert_true(bridge.get_status_text().find("id=...8901") != -1, "Manual auth rejection includes masked app_id suffix")

	# 6. Standard badges skip incremental IDs; incremental sync dispatches positive delta steps cleanly
	fake.initial_authenticated = true
	fake.auto_complete_sign_in = true
	bridge.use_adapter(fake, {
		"achievements": {
			"first_win": "CgkI12345Real",
			"word_collector_15": "CgkI15IncrReal",
			"word_collector_50": "CgkI50IncrReal",
		},
		"leaderboards": {"high_score": "CgkI99999High", "best_streak": "CgkI88888Streak"},
	})
	fake.call_log.clear()
	bridge.sync_unlocked_achievements(["first_win", "word_collector_15", "word_collector_50"])
	var std_badges := []
	for entry: Dictionary in fake.call_log:
		if str(entry.get("op", "")) == "unlock_achievement":
			std_badges.append(str(entry.get("badge", "")))
	assert_true(std_badges.has("first_win"), "Standard badge unlocks via unlock_achievement")
	assert_true(not std_badges.has("word_collector_15") and not std_badges.has("word_collector_50"), "Incremental achievements never call unlock_achievement")

	fake.call_log.clear()
	var synced := bridge.sync_incremental_achievements(6, {})
	assert_eq(int(synced.get("word_collector_15", 0)), 6, "First incremental sync stores high-water 6 for 15-word badge")
	assert_eq(int(synced.get("word_collector_50", 0)), 6, "First incremental sync stores high-water 6 for 50-word badge")
	assert_eq(fake.call_log.size(), 2, "Dispatches 2 incremental updates on initial sync")
	assert_eq(int(fake.call_log[0].get("steps", 0)), 6, "Initial incremental delta equals 6")

	fake.call_log.clear()
	synced = bridge.sync_incremental_achievements(20, synced)
	assert_eq(int(synced.get("word_collector_15", 0)), 15, "15-word badge caps at max_steps=15")
	assert_eq(int(synced.get("word_collector_50", 0)), 20, "50-word badge advances to 20")
	var deltas := {}
	for entry: Dictionary in fake.call_log:
		deltas[str(entry.get("badge", ""))] = int(entry.get("steps", 0))
	assert_eq(int(deltas.get("word_collector_15", -1)), 9, "15-word delta applies 15 - 6 = 9 steps")
	assert_eq(int(deltas.get("word_collector_50", -1)), 14, "50-word delta applies 20 - 6 = 14 steps")

	fake.call_log.clear()
	var monotonic := bridge.sync_incremental_achievements(18, synced)
	assert_eq(fake.call_log.size(), 0, "Repeating or slightly lower mastered count triggers zero duplicate increments")
	assert_eq(int(monotonic.get("word_collector_50", 0)), 20, "High-water step count remains monotonic")

	bridge.submit_scores(350, 6)
	var ops := []
	for entry: Dictionary in fake.call_log:
		ops.append(str(entry.get("op", "")))
	assert_true(ops.has("submit_score"), "Scores dispatch cleanly")

	scene.settings_panel.close_btn.pressed.emit()
	await process_frame
	bridge.sign_in_timeout_sec = GpgsBridgeScript.SIGN_IN_TIMEOUT_SEC
	bridge.reset_default_adapter()
	scene.queue_free()
	await process_frame
	return true



func test_word_formation_hub_mode() -> bool:
	var wf_bank: Array[Dictionary] = WordBank.load_word_formation_from_file("res://data/word_formation.json")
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
	var prev_saved_name: String = str(platform.profile.get_saved_player_name())
	scene.player_name_edit.text = "DadChamp"
	scene.player_name_edit.focus_exited.emit()
	assert_eq(platform.profile.get_saved_player_name(), "DadChamp", "Player name saved cleanly on focus exit")
	var reloaded_scene: Control = load("res://main.tscn").instantiate()
	root.add_child(reloaded_scene)
	await process_frame
	assert_eq(reloaded_scene.player_name_edit.text, "DadChamp", "Saved player name pre-populates Host/Join input on launch")
	reloaded_scene.queue_free()
	await process_frame
	platform.profile.update_settings({"player_name": prev_saved_name})
	scene.player_name_edit.text = prev_saved_name

	# 1. Hub renders all game cards from GameRegistry + Join button; selecting Word Forge updates CEFR to B1..C2 & timers to 30/45/60s, hiding Auto Assist
	assert_true(scene.hub_view.visible and scene.game_cards_grid.get_child_count() == GameRegistry.SPECS.size(), "HubView renders all game cards from GameRegistry")
	scene.hub_join_btn.pressed.emit()
	await process_frame
	assert_true(scene.setup_view.visible and scene.get_play_mode() == scene.PlayMode.JOIN_MP, "Hub Join button opens SetupView in JOIN_MP")
	scene.back_to_hub_btn.pressed.emit()
	await process_frame
	assert_true(scene.hub_view.visible and scene.get_play_mode() == scene.PlayMode.SOLO, "Back button returns to HubView and resets to Solo")

	scene.get_hub_play_button("anagram").pressed.emit()
	await process_frame
	assert_true(scene.auto_assist_cell.visible, "Anagram keeps Auto-Assist Letters filter visible")
	scene.toggle_filter_option(scene.cefr_option, 1)  # select A1 in Anagram first
	assert_true(scene.get_cefr_selection().has("A1"), "Anagram starts allowing A1")
	scene.back_to_hub_btn.pressed.emit()
	await process_frame
	scene.get_hub_play_button("word_formation").pressed.emit()
	await process_frame
	assert_eq(scene.get_active_game_id(), "word_formation", "Word Forge hub card selects word_formation module")
	assert_true(not scene.auto_assist_cell.visible, "Word Forge hides Auto-Assist Letters setup filter")
	assert_eq(scene.get_cefr_items(), ["All", "B1", "B2", "C1", "C2"], "Word Forge CEFR menu excludes A1/A2")
	assert_true(not scene.get_cefr_selection().has("A1"), "Switching to Word Forge strips A1 from selection")

	var wf_timer_ids: Array[int] = []
	for i: int in range(scene.timer_duration_option.item_count):
		wf_timer_ids.append(scene.timer_duration_option.get_item_id(i))
	assert_eq(wf_timer_ids, [30, 45, 60], "Word Forge offers 30s, 45s, 60s timers")
	assert_eq(scene.timer_duration_option.get_item_id(scene.timer_duration_option.selected), 45, "Word Forge defaults to 45s timer")
	var wf_settings: Dictionary = scene.gather_settings()
	assert_eq(str(wf_settings.get("game_type", "")), "word_formation", "Settings serialize game_type word_formation")
	assert_true(mp_session.format_settings_summary(wf_settings).begins_with("Word Forge"), "Settings summary identifies Word Forge")

	# 2. Start Solo Word Forge round: prominent cursor, yellow [STEM] beside ______, prompt text above box
	scene.start_session()
	await process_frame
	var wf_board := scene.get_active_board() as WordForgeBoard
	assert_true(scene.mini_game_mount.visible and wf_board != null, "Word Forge mounts WordForgeBoard inside MiniGameMount")
	var wf_input: LineEdit = wf_board.get_input_line_edit()
	assert_true(not scene.secondary_clue_label.visible and not wf_board.is_hint_visible(), "POS stays hidden initially before hint or 25% time")
	assert_true(scene.sentence_clue_rich.visible and not scene.definition_label.visible, "Word Forge renders sentence clue via RichTextLabel")
	var cur_stem_up := str(scene.get_current_entry().get("stem", "")).to_upper()
	assert_true(scene.sentence_clue_rich.text.contains("______ [b][color=#FFD166][%s][/color][/b]" % cur_stem_up), "Sentence shows uppercase yellow bracketed root word beside blank")
	assert_eq(wf_input.placeholder_text, "", "Typing box clears placeholder so blinking caret is immediately visible")
	assert_true(wf_input.caret_blink and wf_input.caret_force_displayed, "Word Forge input enables prominent blinking cursor")
	assert_true(wf_input.custom_minimum_size.y >= 72.0, "Word Forge input uses larger hero minimum height")
	assert_true(wf_input.has_focus(), "Word Forge input grabs focus cleanly at turn start")

	# 3. Solo Hint clickable ONCE for Part of Speech only; timed hints reveal Affix (50%) & Pattern (75%)
	assert_true(not scene.hint_button.disabled, "Solo Hint starts enabled in Word Forge")
	scene.trigger_hint()
	assert_eq(int(mp_session.call("get_wf_hint_tier")), 1, "Single Solo Hint unlocks Tier 1 Part of Speech")
	assert_true(wf_board.is_hint_visible() and wf_board.get_hint_text().contains("Part of speech:"), "Tier 1 displays target Part of Speech")
	assert_true(scene.hint_button.disabled, "Solo Hint disables immediately after showing Part of Speech (1 click max)")
	scene.trigger_hint()
	assert_eq(int(mp_session.call("get_wf_hint_tier")), 1, "Extra Solo Hint click ignored once POS is shown")
	assert_true(wf_input.has_focus(), "Focus returns to Word Forge input after clicking Hint")

	var wf_total := float(mp_session.call("get_round_total_time"))
	mp_session.call("tick", wf_total * 0.52)
	assert_eq(int(mp_session.call("get_wf_hint_tier")), 2, "Crossing 50% elapsed auto-unlocks Tier 2 Affix hint")
	assert_true(wf_board.get_hint_text().contains("Affix:"), "Tier 2 displays Affix hint")

	mp_session.call("tick", wf_total * 0.26)
	assert_eq(int(mp_session.call("get_wf_hint_tier")), 3, "Crossing 75% elapsed auto-unlocks Tier 3 Pattern hint")
	assert_true(wf_board.get_hint_text().contains("Pattern:"), "Tier 3 displays Pattern hint")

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
	assert_true(bool(GameRegistry.validate_submission("word_formation", alias_entry, "  HUMOUROUS ")["ok"]), "Accepts case-insensitive accepted variant")
	assert_true(not bool(GameRegistry.validate_submission("word_formation", alias_entry, "humor")["ok"]), "Rejects unformed root stem")

	var alias_q: Array[Dictionary] = [alias_entry]
	mp_session.call("start_solo_match", alias_q, wf_settings)
	wf_board = scene.get_active_board() as WordForgeBoard
	wf_input = wf_board.get_input_line_edit()
	wf_input.text = "humorless"
	scene.submit_answer()
	assert_true(scene.get_lockout_left() > 0.0 and scene.check_button.disabled, "Wrong Word Forge answer triggers 2s lockout")
	# Lockout blocks premature submission cleanly inside MatchSession
	mp_session.call("submit_guess", "Humourous")
	assert_true(bool(mp_session.call("is_round_active")), "MatchSession rejects submission during active lockout")
	mp_session.call("tick", 2.1)
	scene._process(2.1)
	assert_true(not scene.check_button.disabled, "Lockout clears automatically after 2.1s")
	wf_input.text = "Humourous"
	scene.submit_answer()
	assert_true(not scene.is_round_active() and int(mp_session.call("get_local_score")) > 0 and scene.feedback_side.visible, "Correct Word Forge answer scores points and shows feedback")
	assert_true(scene.example_rich_label.text.contains("Drop final inflection"), "Feedback shows grammar note")

	# 5. MatchSession server validation supports Word Forge variant guesses
	var lb_wf := LoopbackMatchTransport.new()
	root.add_child(lb_wf)
	mp_session.call("host_with_transport", lb_wf, "Host", wf_settings, "WFMP01")
	mp_session.call("start_match", alias_q, wf_settings)
	mp_session.call("submit_guess", "humourous")
	assert_true(not bool(mp_session.call("is_round_active")) and int((mp_session.get("players") as Dictionary)[1]["score"]) > 0, "MatchSession accepts Word Forge accepted variant in MP")
	mp_session.call("leave_room")
	lb_wf.queue_free()

	scene.queue_free()
	await process_frame
	return true



func test_dry_registry_and_shared_widgets() -> bool:
	var ids := GameRegistry.get_all_ids()
	assert_eq(ids, ["anagram", "word_formation", "math_forge", "pattern_spark", "grid_hunt", "collocations", "wordstack", "family_medley"], "GameRegistry exposes all 8 hub cards including Collocations, WordStack Arena, and Family Medley")
	assert_eq(GameRegistry.get_difficulty_label("math_forge", "countdown_junior"), "Junior Archer (10–99)", "Math Forge junior tier renamed to Junior Archer")
	assert_eq(GameRegistry.get_difficulty_label("math_forge", "countdown_pro"), "Pro Shooter (100–999)", "Math Forge pro tier renamed to Pro Shooter")
	assert_eq(GameRegistry.get_next_label("math_forge"), "Next Target", "Math Forge uses Next Target")
	assert_eq(GameRegistry.get_next_label("pattern_spark"), "Next Pattern", "Pattern Spark uses Next Pattern")
	assert_eq(GameRegistry.get_next_label("grid_hunt"), "Next Board", "SparkGrid uses Next Board")
	for gid: String in ids:
		var spec := GameRegistry.get_spec(gid)
		assert_true(not str(spec.get("title", "")).is_empty(), "%s spec has non-empty title" % gid)
		var logo_path := str(spec.get("logo", ""))
		assert_true(not logo_path.is_empty() and ResourceLoader.exists(logo_path), "%s defines existing custom logo texture" % gid)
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
	scene.get_hub_play_button("math_forge").pressed.emit()
	await process_frame
	assert_true(scene.difficulty_cell.visible and not scene.cefr_cell.visible and not scene.auto_assist_cell.visible, "Math Forge setup shows Difficulty and hides CEFR/Topic/AutoAssist")
	scene.start_session()
	await process_frame
	assert_true(scene.mini_game_mount.visible and scene.get_active_board() is MathForgeBoard, "Math Forge mounts MathForgeBoard inside MiniGameMount")

	var mf_q: Array[Dictionary] = [cd_entry]
	var mp_session_mf: Node = root.get_node("MatchSession")
	mp_session_mf.call("start_solo_match", mf_q, scene.gather_settings())
	var board := scene.get_active_board() as MathForgeBoard
	assert_eq(board.get_number_tile_count(), 5, "MathForgeBoard renders all 5 number chips")
	board.press_number_tile(0) # 25
	board.press_operator("*", "×")
	board.press_number_tile(1) # 4
	board.press_operator("*", "×")
	board.press_number_tile(3) # 3
	assert_eq(board.get_submission_payload(), "25 * 4 * 3", "MathForgeBoard builds exact spaced expression")
	scene.trigger_hint()
	assert_true(scene.hint_button.disabled and scene.status_banner_label.visible, "Math Forge 1-click Solo Hint shows opening step and disables Hint")
	scene.submit_answer()
	assert_true(not scene.is_round_active() and int(mp_session_mf.call("get_local_score")) > 0 and scene.feedback_side.visible, "Correct Math Forge submission scores points and displays solution")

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
	scene.get_hub_play_button("pattern_spark").pressed.emit()
	await process_frame
	scene.start_session()
	await process_frame
	assert_true(scene.mini_game_mount.visible and scene.get_active_board() is PatternSparkBoard, "Pattern Spark mounts PatternSparkBoard")

	var ps_q: Array[Dictionary] = [boss_ps]
	var mp_session_ps: Node = root.get_node("MatchSession")
	mp_session_ps.call("start_solo_match", ps_q, scene.gather_settings())
	var pboard := scene.get_active_board() as PatternSparkBoard
	pboard.skip_watch_phase_for_test()
	var t_before_ps := float(mp_session_ps.call("get_round_time_left"))
	mp_session_ps.call("tick", 0.5)
	assert_true(float(mp_session_ps.call("get_round_time_left")) < t_before_ps, "Finishing watch phase unpauses sprint countdown")
	scene.trigger_hint()
	assert_true(scene.hint_button.disabled and scene.status_banner_label.text.contains("★"), "Pattern Spark Solo Hint highlights first expected Boss reverse pad (★)")
	for pad_i: int in [3, 1, 2, 0]:
		pboard.tap_pad(pad_i)
	assert_true(not scene.is_round_active() and int(mp_session_ps.call("get_local_score")) > 0 and scene.feedback_side.visible, "Completing Pattern Spark taps auto-submits and scores Boss 2x")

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
	var lb_gh := LoopbackMatchTransport.new()
	root.add_child(lb_gh)
	var gh_settings := {"game_type": "grid_hunt", "timer_seconds": 45, "session_length": 3, "difficulty": "bonus_cell"}
	mp_session.call("host_with_transport", lb_gh, "Alice", gh_settings, "GRID01")
	lb_gh.simulate_peer_joined(2, "Bob")
	var gh_entry := {"id": "gh_t", "grid": sample_grid, "bonus_idx": 2, "word": "STAR", "sample_solutions": ["STAR", "PLAN"], "cefr": "B1", "definition": "Claim words!"}
	var gh_mp_q: Array[Dictionary] = [gh_entry]
	mp_session.call("start_match", gh_mp_q, gh_settings)
	var events: Array[Dictionary] = []
	var ev_fn := func(ev: Dictionary) -> void:
		events.append(ev)
	mp_session.game_event_received.connect(ev_fn)

	mp_session.call("send_game_action", {"kind": "grid_claim", "payload": "0,1,2,3"}) # STAR hitting bonus_idx=2 -> 70 * 2 = 140
	assert_true(bool(mp_session.call("is_round_active")), "SparkGrid keeps sprint active after valid claim")
	assert_eq(int((mp_session.get("players") as Dictionary)[1]["score"]), 140, "Boss Gold tile doubles STAR score (70 -> 140)")

	lb_gh.inject_from_peer(2, {"op": "game_action", "action": {"kind": "grid_claim", "payload": "0,1,2,3"}})
	assert_eq(int((mp_session.get("players") as Dictionary)[2]["score"]), 0, "Duplicate claim yields 0 points")
	assert_true(events.size() >= 2 and str(events[1].get("kind", "")) == "grid_rejected", "Duplicate claim emits grid_rejected event")

	mp_session.game_event_received.disconnect(ev_fn)
	mp_session.call("leave_room")
	lb_gh.queue_free()
	await process_frame
	return true


func test_polish_kb_and_family_medley() -> bool:
	# 1. Word Forge PDF expansion integrity check
	var wf_items: Array[Dictionary] = WordBank.load_word_formation_from_file("res://data/word_formation.json")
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
	var mp_s: Node = root.get_node("MatchSession")
	scene.select_game("math_forge")
	await process_frame
	var mf_entry := {"target": 100, "numbers": [2, 25, 4, 8], "difficulty": "countdown_pro", "allow_closest": true, "allow_square": false, "min_tiles": 2, "solution": "25 * 4"}
	var mf_pol_q: Array[Dictionary] = [mf_entry, mf_entry]
	mp_s.call("start_solo_match", mf_pol_q, {"game_type": "math_forge", "session_length": 5, "timer_seconds": 45})
	var mboard := scene.get_active_board() as MathForgeBoard
	for kev_info: Array in [[KEY_2, 50], [KEY_5, 53], [KEY_KP_MULTIPLY, 42], [KEY_4, 52]]:
		var ke := InputEventKey.new()
		ke.pressed = true
		ke.keycode = kev_info[0]
		ke.unicode = kev_info[1]
		assert_true(mboard.handle_key_input(ke), "MathForgeBoard handles keycode %d" % kev_info[0])
	assert_eq(mboard.get_submission_payload(), "25 * 4", "MathForge keyboard prefix buffer resolves 2 + 5 -> 25 * 4")
	assert_true(not mboard.get_preview_text().contains("Ready to Check"), "Math Forge preview no longer shows Ready to Check")
	scene.submit_answer()
	assert_eq(scene.next_word_button.text, "Next Target →", "Math Forge feedback button says Next Target")

	# Pattern Spark black ink, BBCode selected dots & colored sequence feedback
	scene.select_game("pattern_spark")
	await process_frame
	var ps_entry := PatternSparkLogic.generate_round(4, "quick", true)
	var ps_pol_q: Array[Dictionary] = [ps_entry, ps_entry]
	mp_s.call("start_solo_match", ps_pol_q, {"game_type": "pattern_spark", "session_length": 5, "timer_seconds": 15})
	var pboard := scene.get_active_board() as PatternSparkBoard
	pboard.skip_watch_phase_for_test()
	var exp_ps := PatternSparkLogic.expected_sequence(ps_entry)
	assert_eq(pboard.get_pad_buttons()[0].get_theme_color("font_color"), PatternSparkLogic.PAD_INK, "Pattern pads use crisp dark ink")
	pboard.tap_pad(exp_ps[0])
	assert_true(pboard.get_progress_text().contains("[color=#"), "Pattern selected dots match tile hex color")
	for idx_p: int in range(1, exp_ps.size()):
		pboard.tap_pad(exp_ps[idx_p])
	assert_true(scene.example_rich_label.text.contains("[color=#"), "Pattern feedback sequence renders in tile colors")
	assert_eq(scene.next_word_button.text, "Next Pattern →", "Pattern Spark feedback button says Next Pattern")

	# SparkGrid keyboard A-Z + Backspace + per-board Summary
	scene.select_game("grid_hunt")
	await process_frame
	var gh_grid := ["S", "T", "A", "R", "P", "L", "E", "N", "C", "O", "I", "D", "B", "A", "G", "S"]
	var gh_entry := {"id": "gh_kb", "grid": gh_grid, "bonus_idx": 2, "word": "STAR", "sample_solutions": ["STAR", "PLAN"], "cefr": "B1", "definition": "Claim words!"}
	var gh_pol_q: Array[Dictionary] = [gh_entry]
	mp_s.call("start_solo_match", gh_pol_q, {"game_type": "grid_hunt", "session_length": 1, "timer_seconds": 45})
	var gboard := scene.get_active_board() as GridHuntBoard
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
	scene.submit_answer()
	assert_true(int(mp_s.call("get_local_score")) == 140, "Claiming STAR via KB awards 2x points (140)")
	mp_s.call("tick", 46.0)
	assert_eq(scene.next_word_button.text, "See Summary →", "SparkGrid single-board final round button says See Summary")
	mp_s.call("request_next_round")
	assert_true(scene.accuracy_label.text.contains("Words Found: 1"), "SparkGrid Solo Summary shows total words found")
	var card_header_txt := ((scene.summary_words_vbox.get_child(0).get_child(0).get_child(0)) as Label).text
	assert_true(card_header_txt.contains("Board 1") and card_header_txt.contains("140 pts"), "SparkGrid Summary card lists Board 1 count & points")

	# 4. Family Medley Queue, Per-Round Timer Routing & How-To Guide
	scene.select_game("family_medley")
	await process_frame
	assert_true(scene.difficulty_cell.visible and not scene.timer_duration_cell.visible, "Family Medley shows Mix Filter and hides manual Timer")
	scene.start_session()
	await process_frame
	var medley_words: Array[Dictionary] = mp_s.call("get_word_queue")
	assert_eq(medley_words.size(), 5, "Family Medley builds 5-round playlist")
	var seen_medley_gids := {}
	for m_item: Dictionary in medley_words:
		seen_medley_gids[str(m_item.get("round_game_id", ""))] = true
		assert_true(int(m_item.get("round_timer", 0)) in [10, 15, 20, 45], "Medley round stamps auto per-game timer")
	assert_eq(seen_medley_gids.size(), 5, "5-round Medley rotates across distinct sub-games")
	var wb_inst: WordBank = scene.get_word_bank()
	var medley_six := GameRegistry.generate_medley_queue(6, "all_games", wb_inst.get_anagram_bank(), wb_inst.get_word_formation_bank(), {}, [], false, 0, wb_inst.get_collocations_bank())
	var seen_six := {}
	for m6: Dictionary in medley_six:
		seen_six[str(m6.get("round_game_id", ""))] = true
	assert_eq(seen_six.size(), 6, "All 6 Games Medley covers all 6 sub-games including Collocations")
	scene.setup_help_btn.pressed.emit()
	await process_frame
	assert_eq(scene.how_to_play_panel.get_active_game_id(), "family_medley", "HowToPlayPanel renders Family Medley 1-page guide")
	scene.how_to_play_panel.close_btn.pressed.emit()

	# 5. MP SparkGrid per-board summary with leaver & MP Medley per-round timer routing
	var mp_sum: Dictionary = GridHuntModule.format_grid_board_summary({
		"board_stats": {
			1: {"name": "Alice", "words": ["STAR", "PLAN"], "points": 180},
			2: {"name": "Bob", "words": ["CAT"], "points": 40},
		}
	}, 1, {1: {"name": "Alice", "score": 180, "left": false}, 2: {"name": "Bob", "score": 40, "left": true}})
	assert_true(str(mp_sum["header"]).contains("3 words") and str(mp_sum["header"]).contains("220 pts"), "MP Grid board summary aggregates board words and points")
	assert_true(str(mp_sum["body"]).contains("Alice: 2 words (+180 pts)") and str(mp_sum["body"]).contains("Bob (Left): 1 word (+40 pts)"), "MP Grid board summary keeps per-player breakdown including midgame leavers")

	var mp_session: Node = root.get_node("MatchSession")
	var lb_med := LoopbackMatchTransport.new()
	root.add_child(lb_med)
	var medley_settings := {"game_type": "family_medley", "session_length": 2, "difficulty": "all_games", "timer_enabled": true}
	mp_session.call("host_with_transport", lb_med, "Host", medley_settings, "MEDL01")
	var mf_r := MathForgeLogic.generate_round(0, "countdown_junior", false)
	mf_r["round_game_id"] = "math_forge"
	mf_r["round_timer"] = 45
	var ps_r := PatternSparkLogic.generate_round(1, "quick", false)
	ps_r["round_game_id"] = "pattern_spark"
	ps_r["round_timer"] = 15
	var medley_q: Array[Dictionary] = [mf_r, ps_r]
	mp_session.call("start_match", medley_q, medley_settings)
	assert_eq(int(roundi(float(mp_session.call("get_round_total_time")))), 45, "MP Medley round 1 uses Math Forge 45s timer")
	mp_session.call("advance_to_next_round")
	assert_eq(int(roundi(float(mp_session.call("get_round_total_time")))), 15, "MP Medley round 2 uses Pattern Spark 15s timer")
	mp_session.call("leave_room")
	lb_med.queue_free()

	scene.queue_free()
	await process_frame
	return true



func test_reconnect_and_deferred_save() -> bool:
	var platform: Node = root.get_node("Platform")
	var flush_before: int = int(platform.profile.get_flush_count())
	platform.profile.record_word_result("stress_w_1", true)
	platform.profile.record_word_result("stress_w_2", false)
	assert_eq(platform.profile.get_flush_count(), flush_before, "record_word_result defers synchronous disk writes mid-match")
	platform.profile.flush()
	assert_eq(platform.profile.get_flush_count(), flush_before + 1, "flush writes buffered mastery once")

	var mp_session: Node = root.get_node("MatchSession")
	assert_eq(float(mp_session.TIMER_SYNC_INTERVAL), 1.0, "MatchSession reduces timer sync rate to 1.0s")
	var lb_rec := LoopbackMatchTransport.new()
	root.add_child(lb_rec)
	var rec_settings := {"game_type": "anagram", "session_length": 1, "timer_enabled": true, "timer_seconds": 20}
	mp_session.call("host_with_transport", lb_rec, "Host", rec_settings, "RECON1")
	lb_rec.simulate_peer_joined(2, "FastKid")
	lb_rec.simulate_peer_joined(3, "WeakWifiKid")
	var q_item1 := {"id": "rec_w1", "word": "STAR", "cefr": "A1", "topic": "Daily Life", "definition": "Shines."}
	var q_item2 := {"id": "rec_w2", "word": "MOON", "cefr": "A1", "topic": "Daily Life", "definition": "Orbits Earth."}
	var rec_q: Array[Dictionary] = [q_item1, q_item2]
	mp_session.call("start_match", rec_q, rec_settings)
	lb_rec.inject_from_peer(3, {"op": "submit_answer", "guess": "STAR"})
	var p3_score := int((mp_session.get("players") as Dictionary)[3]["score"])
	assert_true(p3_score > 0, "WeakWifiKid scores via round submission before drop")
	mp_session.call("request_next_round")

	lb_rec.simulate_peer_reconnecting(3, "WeakWifiKid")
	assert_true(bool((mp_session.get("players") as Dictionary)[3].get("reconnecting", false)), "peer_reconnecting preserves peer slot and flags reconnecting")
	assert_true(bool(mp_session.call("is_round_active")), "3-player round continues uninterrupted while 1 peer reconnects")

	# Remaining 2 active players skipping resolves the round even while peer 3 is reconnecting
	mp_session.call("submit_skip")
	assert_true(bool(mp_session.call("is_round_active")), "Round still active until second active player skips")
	lb_rec.inject_from_peer(2, {"op": "skip_round"})
	assert_true(not bool(mp_session.call("is_round_active")), "Active peers complete round without hanging on reconnecting peer")

	lb_rec.simulate_peer_rejoined(3, "WeakWifiKid")
	assert_true(not bool((mp_session.get("players") as Dictionary)[3].get("reconnecting", true)), "peer_rejoined clears reconnecting flag")
	assert_eq(int((mp_session.get("players") as Dictionary)[3]["score"]), p3_score, "peer_rejoined restores preserved score")

	# Guest-side join + leave_gracefully() cleanly resets reconnect state through MatchTransport interface
	var ws_probe := WsRelayTransport.new()
	root.add_child(ws_probe)
	assert_eq(ws_probe.join_room("WeakWifiKid", "ABC123", {"relay_url": "ws://127.0.0.1:59999"}), OK, "WsRelayTransport enters join handshake cleanly")
	ws_probe.leave_gracefully()
	assert_true(not ws_probe.is_reconnecting() and not ws_probe.is_reconnect_allowed(), "Confirmed leave resets reconnect flags cleanly")
	ws_probe.queue_free()

	mp_session.call("leave_room")
	lb_rec.queue_free()
	await process_frame
	return true


func _count_hint_rings(flow: HFlowContainer) -> int:
	var rings := 0
	for cell: Node in flow.get_children():
		for child: Node in cell.get_children():
			if child is Panel:
				rings += 1
	return rings


func test_match_transport_and_unified_session() -> bool:
	var mp_session: Node = root.get_node("MatchSession")
	mp_session.call("leave_room")

	# 1. LoopbackMatchTransport satisfies MatchTransport seam without sockets
	var lb_script: Script = load("res://network/loopback_match_transport.gd")
	assert_true(lb_script != null, "LoopbackMatchTransport script loads")
	if lb_script == null:
		return false
	var lb: Node = lb_script.new()
	root.add_child(lb)
	var settings := {
		"game_type": "anagram",
		"cefr": "All",
		"topic": "All",
		"session_length": 2,
		"timer_enabled": true,
		"timer_seconds": 20,
		"auto_assist_mode": "random",
	}
	assert_eq(mp_session.call("host_with_transport", lb, "HostDad", settings, "LOOP01"), OK, "MatchSession hosts via injected MatchTransport")
	assert_eq(str(mp_session.get("current_room_code")), "LOOP01", "Room code populated from injected transport")
	lb.call("simulate_peer_joined", 2, "KidOne")
	assert_true((mp_session.get("players") as Dictionary).has(2), "Injected transport registers virtual peer 2")

	var ev := {"ended": false, "rounds": 0, "winner": 0}
	var on_rs := func(_idx: int, _tot: int, _entry: Dictionary, _scram: Array, _boss: bool, _set: Dictionary) -> void:
		ev["rounds"] = int(ev["rounds"]) + 1
	var on_rf := func(wid: int, _wname: String, _pts: int, _reason: String, _sc: Dictionary, _st: Dictionary, _h: Dictionary, _entry: Dictionary) -> void:
		ev["winner"] = wid
	var on_me := func(_sc: Dictionary, _st: Dictionary, _h: Dictionary, _p: Dictionary, _r: String) -> void:
		ev["ended"] = true
	mp_session.round_started.connect(on_rs)
	mp_session.round_finished.connect(on_rf)
	mp_session.match_ended.connect(on_me)

	var q: Array[Dictionary] = [
		{"id": "t1", "word": "CAT", "cefr": "A1", "topic": "Animals", "definition": "Feline."},
		{"id": "t2", "word": "DOG", "cefr": "A1", "topic": "Animals", "definition": "Canine."},
	]
	mp_session.call("start_match", q, settings)
	assert_eq(int(ev["rounds"]), 1, "Loopback match starts round 1")
	lb.call("inject_from_peer", 2, {"op": "submit_answer", "guess": "CAT"})
	assert_eq(int(ev["winner"]), 2, "Virtual peer 2 solves round 1 through transport packet")
	mp_session.call("request_next_round")
	assert_eq(int(ev["rounds"]), 2, "Advances to round 2")
	mp_session.call("submit_guess", "DOG")
	assert_eq(int(ev["winner"]), 1, "Host solves round 2 through MatchSession interface")
	mp_session.call("request_next_round")
	assert_true(bool(ev["ended"]), "Match ends after final round")

	# 2. Unified Solo session runs via MatchSession without touching main.gd
	mp_session.call("leave_room")
	ev["ended"] = false
	ev["rounds"] = 0
	ev["winner"] = 0
	var wf_q: Array[Dictionary] = [
		{"id": "s1", "word": "COMFORTABLE", "stem": "COMFORT", "cefr": "B1", "topic": "Daily", "sentence": "Very ___.", "target_pos": "adjective"},
	]
	var wf_settings := {"game_type": "word_formation", "session_length": 1, "timer_enabled": true, "timer_seconds": 30, "auto_assist_mode": "off"}
	mp_session.call("start_solo_match", wf_q, wf_settings)
	assert_eq(int(ev["rounds"]), 1, "Solo match emits round_started through unified engine")
	assert_true(bool(mp_session.call("request_hint")), "Solo WF manual hint reveals tier 1 cleanly")
	assert_true(not bool(mp_session.call("request_hint")), "Solo WF manual hint stops after 1 click")
	mp_session.call("submit_guess", "comfortable")
	assert_eq(int(ev["winner"]), 1, "Solo submission wins round via unified engine")
	mp_session.call("request_next_round")
	assert_true(bool(ev["ended"]), "Solo match ends after last round")

	mp_session.round_started.disconnect(on_rs)
	mp_session.round_finished.disconnect(on_rf)
	mp_session.match_ended.disconnect(on_me)
	mp_session.call("leave_room")
	lb.queue_free()
	await process_frame
	return true


func test_profile_store_and_play_games_port() -> bool:
	var store_script: Script = load("res://platform/profile_store.gd")
	assert_true(store_script != null, "ProfileStore script loads")
	var fake_script: Script = load("res://platform/fake_play_games_adapter.gd")
	assert_true(fake_script != null, "FakePlayGamesAdapter script loads")
	if store_script == null or fake_script == null:
		return false

	var tmp_path := OS.get_temp_dir().path_join("vocab_game_test_profile_%d.json" % Time.get_ticks_usec())
	var cleanup_files := func() -> void:
		for p: String in [tmp_path, tmp_path + ".bak", tmp_path + ".tmp"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
	cleanup_files.call()

	var store: Variant = store_script.new(tmp_path)
	store.record_word_result("w1", true)
	store.record_word_result("w2", false)
	assert_eq(int(store.get_flush_count()), 0, "Word result defers disk flush")
	var cefrs: Array[String] = ["B1", "C1"]
	var unlocked: Array[String] = store.record_session_summary(200, 5, 5, 5, "Travel", true, cefrs)
	assert_eq(int(store.get_flush_count()), 1, "Session summary flushes once")
	assert_true(unlocked.has("first_win") and unlocked.has("boss_slayer") and unlocked.has("advanced_scholar"), "ProfileStore unlocks expected badges")

	var reloaded: Variant = store_script.new(tmp_path)
	var loaded_data: Dictionary = reloaded.load_stats()
	assert_eq(int(loaded_data.get("best_score", 0)), 200, "ProfileStore reloads saved best_score")

	cleanup_files.call()

	var bridge := GpgsBridgeScript.new()
	root.add_child(bridge)
	var fake: Variant = fake_script.new()
	fake.auto_complete_sign_in = false
	bridge.use_adapter(fake, {"app_id": "12345678901", "achievements": {"first_win": "CgkIReal1"}, "leaderboards": {"high_score": "CgkILb1"}})
	assert_true(bridge.is_available(), "GpgsBridge reports available with PlayGamesPort adapter")
	bridge.sign_in_timeout_sec = 0.05
	bridge.show_achievements()
	assert_true(bridge.is_signing_in(), "Pending achievements enters signing_in while auth deferred")
	await create_timer(0.08).timeout
	assert_true(not bridge.is_signing_in() and bridge.get_status_text().contains("timed out"), "Real timer timeout resets signing_in via public interface")

	fake.auto_complete_sign_in = true
	bridge.show_leaderboards()
	assert_true(bridge.is_signed_in(), "FakePlayGamesAdapter completes pending leaderboard flow")
	assert_eq(str(fake.call_log[fake.call_log.size() - 1].get("op", "")), "show_leaderboards", "Pending action dispatches through PlayGamesPort")

	bridge.queue_free()
	await process_frame
	return true


func test_game_module_and_all_arcade_boards() -> bool:
	var mod_script: Variant = load("res://games/game_module.gd")
	var ana_board_script: Variant = load("res://games/anagram_board.gd")
	var wf_board_script: Variant = load("res://games/word_forge_board.gd")
	assert_true(mod_script != null, "GameModule script exists")
	assert_true(ana_board_script != null, "AnagramBoard script exists")
	assert_true(wf_board_script != null, "WordForgeBoard script exists")
	if mod_script == null or ana_board_script == null or wf_board_script == null:
		return false

	# All 7 modes resolve polymorphic GameModule instances
	var reg_script: Script = load("res://games/game_registry.gd")
	for gid: String in ["anagram", "word_formation", "math_forge", "pattern_spark", "grid_hunt", "collocations", "family_medley"]:
		var mod: Variant = reg_script.call("get_module", gid)
		assert_true(mod != null and str(mod.get_id()) == gid, "GameRegistry returns GameModule for %s" % gid)

	# Standalone AnagramBoard test (no main.tscn)
	var ana_board: ArcadeBoardBase = (ana_board_script as Script).new()
	root.add_child(ana_board)
	await process_frame
	var ana_entry := {
		"id": "t_star",
		"word": "STAR",
		"cefr": "A1",
		"topic": "Sky",
		"definition": "Bright night light",
		"example": "A bright star shines.",
		"scrambled": ["R", "A", "T", "S"],
	}
	ana_board.setup_round(ana_entry, false, {"game_type": "anagram"})
	var ev_s := InputEventKey.new()
	ev_s.pressed = true
	ev_s.unicode = "S".unicode_at(0)
	assert_true(ana_board.handle_key_input(ev_s), "AnagramBoard accepts keyboard letter input")
	ana_board.on_server_event({"kind": "reveal_letter", "slot_index": 2, "letter": "A", "animate": true})
	assert_true(ana_board.get_hint_row_visible(), "AnagramBoard reveals hint row via on_server_event")
	var bs := InputEventKey.new()
	bs.pressed = true
	bs.keycode = KEY_BACKSPACE
	assert_true(ana_board.handle_key_input(bs), "AnagramBoard removes last slot via Backspace")
	assert_eq(ana_board.get_submission_payload(), "", "Cleared slot produces empty payload")
	ana_board.queue_free()

	# Standalone WordForgeBoard test (no main.tscn)
	var wf_board: ArcadeBoardBase = (wf_board_script as Script).new()
	root.add_child(wf_board)
	await process_frame
	var wf_entry := {
		"id": "t_wf_comfort",
		"stem": "COMFORT",
		"word": "comfortable",
		"cefr": "B1",
		"topic": "Home",
		"target_pos": "adjective",
		"prefix_hint": "",
		"suffix_hint": "-able",
		"sentence": "This chair is very ______.",
		"grammar_note": "Add -able to form an adjective.",
	}
	wf_board.setup_round(wf_entry, false, {"game_type": "word_formation"})
	wf_board.on_server_event({"kind": "hint_tier", "tier": 1})
	assert_true(wf_board.get_hint_text().contains("Part of speech: adjective"), "WordForgeBoard displays tier 1 hint via on_server_event")
	wf_board.get_input_line_edit().text = "comfortable"
	assert_eq(wf_board.get_submission_payload(), "comfortable", "WordForgeBoard exposes trimmed submission payload")
	wf_board.queue_free()

	# Standalone module turn-rule & formatting verification (no main.tscn)
	var ana_mod := GameRegistry.get_module("anagram")
	var ana_hs := ana_mod.create_hint_state(ana_entry, true, 20.0, "random", true)
	var rev1 := ana_mod.request_manual_hint(ana_hs, ana_entry, 0)
	assert_true(bool(rev1["ok"]), "AnagramModule grants manual hint below 50% cap")
	var wf_mod := GameRegistry.get_module("word_formation")
	assert_true(wf_mod.format_summary_desc(wf_entry).contains("[COMFORT] Add -able"), "WordForgeModule formats non-Medley summary description cleanly")
	var mf_mod := GameRegistry.get_module("math_forge")
	assert_true(mf_mod.format_summary_desc({"target": 24, "numbers": [2, 3, 4, 6], "solution": "(6 - 2) * 3"}).contains("Solution:"), "MathForgeModule formats summary description cleanly")
	var gh_mod := GameRegistry.get_module("grid_hunt")
	var gh_entry := {"grid": ["S", "T", "A", "R", "P", "L", "E", "N", "C", "O", "I", "D", "B", "A", "G", "S"], "bonus_idx": 2}
	var gh_players := {1: {"name": "Alice", "score": 0, "streak": 0, "best_streak": 0, "solved_words": []}}
	var gh_state := gh_mod.create_round_state(gh_entry, gh_players, false)
	var claim_ok := gh_mod.handle_peer_action(1, {"kind": "grid_claim", "payload": "0,1,2,3"}, gh_entry, gh_state, gh_players, false)
	assert_true(bool(claim_ok.get("accepted", false)) and int(gh_players[1]["score"]) == 140, "GridHuntModule owns multi-claim validation & bonus scoring")
	var claim_dup := gh_mod.handle_peer_action(1, {"kind": "grid_claim", "payload": "0,1,2,3"}, gh_entry, gh_state, gh_players, false)
	assert_true(not bool(claim_dup.get("accepted", true)), "GridHuntModule rejects duplicate word claim")

	# PatternSparkBoard never consumes hint while watching
	var ps_board := PatternSparkBoard.new()
	root.add_child(ps_board)
	ps_board.setup_round({"sequence": [0, 1, 2, 3], "pad_count": 4, "watch_step_sec": 0.3}, false, {"game_type": "pattern_spark"})
	assert_true(not ps_board.can_use_solo_hint() and not ps_board.trigger_solo_hint(), "PatternSparkBoard blocks solo hint during Watch phase")
	ps_board.queue_free()

	# Deleted shallow glue checks
	var main_script: Script = load("res://main.gd")
	var match_script: Script = load("res://network/match_session.gd")
	assert_true(not ("GameType" in main_script.get_script_constant_map()), "enum GameType deleted from main.gd")
	assert_true(not main_script.has_method("game_type_to_id"), "game_type_to_id deleted from main.gd")
	assert_true(not match_script.has_method("is_word_formation_guess_correct"), "Duplicate is_word_formation_guess_correct deleted from MatchSession")
	await process_frame
	return true


func test_word_bank_and_modal_focus() -> bool:
	var wb_script: Variant = load("res://games/word_bank.gd")
	var mf_script: Variant = load("res://ui/modal_focus.gd")
	assert_true(wb_script != null, "WordBank script exists")
	assert_true(mf_script != null, "ModalFocus script exists")
	if wb_script == null or mf_script == null:
		return false

	# WordBank loads both JSON banks, filters, collects topics, and tracks anti-repeat recent IDs
	var bank: Variant = (wb_script as Script).new()
	bank.load_default_banks()
	assert_true((bank.get_anagram_bank() as Array).size() >= 500, "WordBank loads >= 500 anagram entries")
	assert_true((bank.get_word_formation_bank() as Array).size() >= 500, "WordBank loads >= 500 word formation entries")
	var picked: Variant = bank.select_words("anagram", 5, {"cefr": "All", "topic": "All"}, {}, false)
	assert_eq((picked as Array).size(), 5, "WordBank selects 5 anagram words")
	assert_true((bank.get_recent_ids() as Array).size() == 5, "WordBank tracks recent selected word IDs")
	assert_true((bank.get_topics() as Array).has("Review Missed"), "WordBank builds topic list with Review Missed")

	# Collocations selection uses WordBank seam + ProfileStore missed/solved mastery schema
	var col_bank := WordBank.new()
	col_bank.load_default_banks()
	var target_col_id := str(col_bank.get_collocations_bank()[0].get("id", ""))
	var tmp_profile := ProfileStore.new("user://test_col_mastery_seam.json")
	tmp_profile.record_word_result(target_col_id, false)
	var col_picked: Array[Dictionary] = col_bank.select_words("collocations", 1, {"cefr": "All", "difficulty": "all"}, tmp_profile.get_word_mastery_map(), false)
	assert_eq(col_picked.size(), 1, "WordBank selects Collocations entry")
	assert_eq(str(col_picked[0].get("id", "")), target_col_id, "WordBank prioritizes missed Collocations item via ProfileStore mastery schema")
	assert_true(col_bank.get_recent_ids().has(target_col_id), "WordBank tracks recent Collocations IDs")
	if FileAccess.file_exists("user://test_col_mastery_seam.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_col_mastery_seam.json"))

	# Nested modal focus restoration + WordBank unified WordBook filtering
	var book_bank := WordBank.new()
	book_bank.load_default_banks()
	assert_eq(book_bank.get_word_book_total_count(), 1322, "WordBank deduplicates 500 Anagram + 554 Word Forge + 280 Collocations into 1322 entries")
	assert_eq(book_bank.filter_word_book_entries("All", "anagram", "").size(), 500, "WordBank filters WordBook entries for Word Anagram (500)")
	assert_eq(book_bank.filter_word_book_entries("All", "word_formation", "").size(), 554, "WordBank filters WordBook entries for Word Forge (554)")
	assert_eq(book_bank.filter_word_book_entries("All", "collocations", "").size(), 280, "WordBank filters WordBook entries for Collocations (280)")
	assert_true(book_bank.filter_word_book_entries("B1", "all", "").size() > 0, "WordBank filters WordBook entries by CEFR")
	var wf_eloquent := book_bank.filter_word_book_entries("B1", "word_formation", "eloquent")
	assert_eq(wf_eloquent.size(), 2, "WordBank returns eloquent and eloquently for B1 Word Forge search 'eloquent'")
	assert_true(wf_eloquent.any(func(e: Dictionary) -> bool: return str(e.get("key", "")) == "eloquent"), "WordBank includes merged 'eloquent' under Word Forge B1")
	assert_eq(book_bank.filter_word_book_entries("B1", "anagram", "eloquent").size(), 0, "WordBank checks Word Anagram CEFR (C2, not B1) for merged word 'eloquent'")
	assert_eq(book_bank.filter_word_book_entries("C2", "anagram", "eloquent").size(), 1, "WordBank matches merged 'eloquent' under Word Anagram C2")
	assert_eq(book_bank.filter_word_book_entries("All", "all", "make a mistake").size(), 1, "WordBank searches Collocations by full phrase")

	var bg := Control.new()
	var opener_a := Button.new()
	var modal_btn := Button.new()
	var inner_btn := Button.new()
	root.add_child(bg)
	bg.add_child(opener_a)
	root.add_child(modal_btn)
	root.add_child(inner_btn)
	await process_frame
	var mf: Variant = (mf_script as Script).new(bg)
	assert_true(not bool(mf.is_locked()), "ModalFocus starts unlocked")
	mf.push(&"settings", modal_btn, opener_a)
	assert_true(bool(mf.is_locked()), "ModalFocus locks on first push")
	assert_true(modal_btn.has_focus(), "ModalFocus focuses outer modal button")
	assert_eq(bg.focus_behavior_recursive, Control.FOCUS_BEHAVIOR_DISABLED, "Background focus disabled while modal open")
	assert_eq(bg.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_DISABLED, "Background mouse disabled while modal open")
	mf.push(&"nested_help", inner_btn, modal_btn)
	assert_true(inner_btn.has_focus(), "ModalFocus focuses inner modal button")
	mf.pop(&"nested_help")
	assert_true(bool(mf.is_locked()), "Popping nested modal keeps background locked while outer modal open")
	assert_true(modal_btn.has_focus(), "Popping nested modal restores focus to outer modal")
	assert_eq(bg.focus_behavior_recursive, Control.FOCUS_BEHAVIOR_DISABLED, "Background remains disabled until outer modal closes")
	mf.pop(&"settings")
	assert_true(not bool(mf.is_locked()), "Popping outer modal unlocks ModalFocus")
	assert_true(opener_a.has_focus(), "Popping outer modal restores focus to opener")
	assert_eq(bg.focus_behavior_recursive, Control.FOCUS_BEHAVIOR_INHERITED, "Background focus restored when stack empty")
	assert_eq(bg.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_INHERITED, "Background mouse restored when stack empty")
	bg.queue_free()
	modal_btn.queue_free()
	inner_btn.queue_free()

	# main.gd no longer owns WordBank static helpers
	var main_script: Script = load("res://main.gd")
	assert_true(not main_script.has_method("load_words_from_file"), "load_words_from_file removed from main.gd")
	assert_true(not main_script.has_method("select_session_words"), "select_session_words removed from main.gd")
	await process_frame
	return true


func test_collocations_module_and_compact_hub_cards() -> bool:
	# 1. Polymorphic CollocationsModule & WordBank integration
	var col_mod := GameRegistry.get_module("collocations")
	assert_eq(col_mod.get_id(), "collocations", "GameRegistry resolves CollocationsModule")
	assert_true(not col_mod.shows_clear_button() and not col_mod.shows_submit_button(), "CollocationsModule hides Clear & Check (Choosing-Only)")
	assert_true(col_mod.preserves_hearts_on_penalty(), "CollocationsModule preserves hearts metadata on wrong attempts")
	assert_true(is_equal_approx(col_mod.get_round_feedback_hold_sec(0, "all_missed", {}), 6.5), "Unsolved MP Collocations feedback hold is 6.5s")
	assert_true(is_equal_approx(col_mod.get_round_feedback_hold_sec(1, "solved", {}), 3.5), "Solved Collocations feedback hold stays 3.5s")

	var wb := WordBank.new()
	wb.load_default_banks()
	assert_eq(wb.get_collocations_bank().size(), 280, "WordBank loads all 280 collocations entries")

	var by_type := {}
	var dup_word_re := RegEx.new()
	dup_word_re.compile("(?i)\\b([a-z']+)\\s+\\1\\b")
	var bad_col_entries := 0
	for item: Dictionary in wb.get_collocations_bank():
		var tk := str(item.get("type", ""))
		by_type[tk] = int(by_type.get(tk, 0)) + 1
		var w_low := str(item.get("word", "")).strip_edges().to_lower()
		var sent := str(item.get("sentence", ""))
		var sec := str(item.get("second_example", ""))
		var c_low: Array[String] = []
		for c_v: Variant in (item.get("choices", []) as Array):
			c_low.append(str(c_v).strip_edges().to_lower())
		var bc_low: Array[String] = []
		for bc_v: Variant in (item.get("boss_choices", []) as Array):
			bc_low.append(str(bc_v).strip_edges().to_lower())
		var filled_s := sent.replace("______", w_low)
		var filled_2 := sec.replace("______", w_low)
		if not c_low.has(w_low) or not bc_low.has(w_low) or not sent.contains("______") or not sec.contains("______") or dup_word_re.search(filled_s) != null or dup_word_re.search(filled_2) != null:
			bad_col_entries += 1
	assert_eq(bad_col_entries, 0, "All 280 collocations have valid blanks, matching choices, and no double-word fills")
	assert_eq(int(by_type.get("verb_noun", 0)), 55, "55 verb_noun")
	assert_eq(int(by_type.get("adj_noun", 0)), 55, "55 adj_noun")
	assert_eq(int(by_type.get("adverbs", 0)), 55, "55 adverbs")
	assert_eq(int(by_type.get("phrasal_verbs", 0)), 60, "60 phrasal_verbs")
	assert_eq(int(by_type.get("fixed_phrases", 0)), 55, "55 fixed_phrases")

	# 2. Compact 3-row 7-game Hub cards (512x512 logo >= 100px + 2x Title + Help only, zero scroll)
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	assert_eq(scene.game_cards_grid.get_child_count(), 8, "Hub displays all 8 game cards")
	assert_eq(scene.game_cards_grid.columns, 3, "Hub lays out 8 games into 3 rows (3 columns)")
	for card_idx: int in range(scene.game_cards_grid.get_child_count()):
		var card := scene.game_cards_grid.get_child(card_idx) as PanelContainer
		assert_true(card.size.y > 0.0 and card.size.y <= 150.0, "Hub card #%d compact 3-row height (actual %.1f)" % [card_idx, card.size.y])
		var box := card.get_child(0) as BoxContainer
		assert_eq(box.get_child_count(), 2, "Hub card #%d contains only Logo+Title play button and Help button" % card_idx)
		var play_btn := box.get_child(0) as Button
		var help_btn := box.get_child(1) as Button
		assert_true(play_btn.icon != null and play_btn.icon.get_width() >= 512, "Hub card #%d uses high-res 512x512 logo Texture2D" % card_idx)
		assert_true(play_btn.get_theme_constant("icon_max_width") >= 88, "Hub card #%d scales logo noticeably larger (>=88px)" % card_idx)
		assert_true(play_btn.get_theme_font_size("font_size") >= 30, "Hub card #%d doubles game title font size (>=30px)" % card_idx)
		assert_true(help_btn.text.begins_with("?"), "Hub card #%d keeps ? help button" % card_idx)

	# 3. Unified MatchSession Solo flow + 50/50 Hint + 3s Remediation Pause + 2nd attempt
	scene.select_game("collocations")
	await process_frame
	assert_true(scene.cefr_cell.visible and not scene.topic_cell.visible and not scene.auto_assist_cell.visible, "Collocations setup shows CEFR & Partnership Type")
	var diff_lbl := scene.difficulty_cell.get_node_or_null("DifficultyLabel") as Label
	assert_eq(diff_lbl.text, "Partnership Type", "Difficulty dropdown labeled Partnership Type")
	assert_eq(scene.timer_duration_option.get_item_id(scene.timer_duration_option.selected), 10, "Default Collocations timer is 10s")

	scene.start_session()
	await process_frame
	assert_true(not scene.check_button.visible and not scene.clear_button.visible, "Collocations hides Check & Clear in GameView")
	assert_true(scene.hint_button.visible and scene.hint_button.text.contains("50/50"), "Collocations displays 50/50 Hint in Solo")
	assert_true(scene.get_active_board() is CollocationsBoard, "Mounts CollocationsBoard")

	var board := scene.get_active_board() as CollocationsBoard
	var mp_s: Node = root.get_node("MatchSession")
	var target_w := str(scene.get_current_entry().get("word", ""))
	assert_eq(board.get_active_choice_count(), 4, "Starts with 4 choices")
	scene.trigger_hint()
	assert_eq(board.get_active_choice_count(), 2, "Solo 50/50 Hint removes 2 wrong choices")
	assert_true(scene.hint_button.disabled, "50/50 Hint disabled once used")

	var choices_1 := board.get_choice_texts()
	var right_idx := -1
	for ci: int in range(choices_1.size()):
		if choices_1[ci].to_lower() == target_w.to_lower():
			right_idx = ci
			break
	assert_true(right_idx >= 0, "Finds correct choice after 50/50 hint")
	board.get_choice_buttons()[right_idx].pressed.emit()
	await process_frame
	scene.next_word_button.pressed.emit()
	await process_frame

	var target_w2 := str(scene.get_current_entry().get("word", ""))
	var choices_2 := board.get_choice_texts()
	var wrong_idx := -1
	for ci: int in range(choices_2.size()):
		if choices_2[ci].to_lower() != target_w2.to_lower():
			wrong_idx = ci
			break
	assert_true(wrong_idx >= 0, "Finds wrong choice on CollocationsBoard")
	board.get_choice_buttons()[wrong_idx].pressed.emit()
	await process_frame
	assert_true(bool(mp_s.call("is_round_active")), "Solo Miss #1 keeps MatchSession round active")
	assert_true(bool(mp_s.call("is_solo_paused")), "Solo Miss #1 pauses MatchSession clock")
	var rem_overlay: RemediationOverlay = scene.get_remediation_overlay()
	assert_true(rem_overlay.visible and rem_overlay.get_cooldown_left() > 0.0, "Solo Miss #1 opens 3s Remediation Dialog")
	assert_true(scene.is_modal_focus_locked(), "ModalFocus locks background during Remediation Dialog")

	rem_overlay.skip_cooldown_for_test()
	rem_overlay.get_action_button().pressed.emit()
	await process_frame
	assert_true(not rem_overlay.visible and not bool(mp_s.call("is_solo_paused")), "Dismissing Remediation resumes Solo clock")

	# Miss #2 -> ends round cleanly into feedback with hidden audio button
	var wrong_idx2 := -1
	for ci: int in range(choices_2.size()):
		var c_opt := choices_2[ci]
		if c_opt.to_lower() != target_w2.to_lower() and not board.is_choice_crossed(c_opt) and not board.is_choice_eliminated_5050(c_opt):
			wrong_idx2 = ci
			break
	assert_true(wrong_idx2 >= 0, "Finds second wrong choice on CollocationsBoard")
	board.get_choice_buttons()[wrong_idx2].pressed.emit()
	await process_frame
	assert_true(not bool(mp_s.call("is_round_active")) and scene.feedback_side.visible, "Solo Miss #2 ends round into Feedback")
	assert_true(not scene.feedback_audio_button.visible, "Collocations feedback hides audio button")

	# 4. MP LoopbackMatchTransport: 2-attempt elimination, 6.5s hold & Repeat Spotlight
	var lb := LoopbackMatchTransport.new()
	root.add_child(lb)
	var col_settings := {"game_type": "collocations", "difficulty": "all", "session_length": 5, "timer_enabled": true, "timer_seconds": 10}
	mp_s.call("host_with_transport", lb, "Dad", col_settings, "COL123")
	lb.simulate_peer_joined(2, "Kid")
	var mp_q := col_mod.build_queue(5, col_settings, {"word_bank": wb})
	mp_s.call("start_match", mp_q, col_settings)
	await process_frame

	var last_rf := {}
	var rf_cb := func(_wid: int, _wn: String, _pts: int, reason: String, _sc: Dictionary, _st: Dictionary, _ht: Dictionary, we: Dictionary) -> void:
		last_rf["reason"] = reason
		last_rf["entry"] = we
	mp_s.round_finished.connect(rf_cb)

	var r0 := mp_q[0]
	var r0_wrong := ""
	for c_opt: Variant in r0.get("round_choices", []):
		if str(c_opt).to_lower() != str(r0.get("word", "")).to_lower():
			r0_wrong = str(c_opt)
			break
	lb.inject_from_peer(2, {"op": "submit_answer", "guess": r0_wrong})
	assert_eq(int(mp_s.call("get_peer_attempts_left", 2)), 1, "MP miss #1 drops Kid to 1 attempt")
	assert_true(bool(mp_s.call("is_round_active")), "MP round stays active")
	mp_s.call("tick", 2.1)
	lb.inject_from_peer(2, {"op": "submit_answer", "guess": r0_wrong})
	assert_eq(int(mp_s.call("get_peer_attempts_left", 2)), 0, "MP miss #2 eliminates Kid")
	mp_s.call("submit_guess", r0_wrong)
	mp_s.call("tick", 2.1)
	mp_s.call("submit_guess", r0_wrong)
	assert_true(not bool(mp_s.call("is_round_active")), "All players missing twice resolves round")
	assert_eq(str(last_rf.get("reason", "")), "all_missed", "Reason is all_missed")
	assert_true(is_equal_approx(float(last_rf.get("entry", {}).get("feedback_hold_sec", 0.0)), 6.5), "Unsolved MP Collocations broadcasts 6.5s hold")
	assert_true(bool(last_rf.get("entry", {}).get("repeat_scheduled", false)), "Unsolved MP Collocations schedules Repeat Spotlight")
	var q_after: Array = mp_s.call("get_word_queue")
	assert_eq(q_after.size(), 6, "Repeat Spotlight extends queue from 5 to 6")
	assert_true(bool(q_after[4].get("is_repeat_spotlight", false)), "Repeat Spotlight inserted 3 rounds ahead")
	assert_eq(str(q_after[4].get("sentence", "")), str(r0.get("second_example", "")), "Repeat Spotlight uses Second Example sentence")

	# Solved round where local Host (1) missed and Kid (2) solved -> NO Repeat Spotlight, tracked as personal miss
	mp_s.call("advance_to_next_round")
	var r1 := q_after[1] as Dictionary
	var r1_right := str(r1.get("word", ""))
	var r1_wrong := ""
	for c_opt: Variant in r1.get("round_choices", []):
		if str(c_opt).to_lower() != r1_right.to_lower():
			r1_wrong = str(c_opt)
			break
	mp_s.call("submit_guess", r1_wrong)
	lb.inject_from_peer(2, {"op": "submit_answer", "guess": r1_right})
	assert_true(not bool(last_rf.get("entry", {}).get("repeat_scheduled", false)), "Solved round never schedules Repeat Spotlight")
	mp_s.round_finished.disconnect(rf_cb)

	# 5. Complete remaining rounds so MatchSession dispatches authoritative personal_missed -> Post-Match Personal Remediation (10s delay) & Queued Rematch
	for ri: int in range(2, q_after.size()):
		mp_s.call("advance_to_next_round")
		lb.inject_from_peer(2, {"op": "submit_answer", "guess": str((q_after[ri] as Dictionary).get("word", ""))})
	mp_s.call("advance_to_next_round")
	await process_frame
	var personal_missed_arr: Array = mp_s.call("get_local_personal_missed")
	assert_eq(personal_missed_arr.size(), 1, "MatchSession records Host personal miss across solved round")
	assert_eq(str((personal_missed_arr[0] as Dictionary).get("chosen_wrong", "")), r1_wrong, "Personal miss preserves chosen_wrong for RemediationOverlay")
	assert_true(rem_overlay.visible, "Player with personal MP miss enters Post-Match Remediation before Summary")
	assert_true(_collect_label_text(rem_overlay).contains(r1_wrong), "Post-Match Remediation renders the player's wrong choice")
	assert_true(not scene.summary_view.visible, "Summary waits for Post-Match Remediation")
	assert_true(rem_overlay.get_cooldown_left() >= 4.0 and rem_overlay.get_cooldown_left() <= 5.1, "Post-Match card enforces 5s read delay")
	mp_s.rematch_requested.emit("Dad", col_settings)
	await process_frame
	assert_true(not scene.rematch_confirm_overlay.visible, "Rematch invite queued while reading Post-Match Remediation")
	rem_overlay.skip_cooldown_for_test()
	rem_overlay.get_action_button().pressed.emit()
	await process_frame
	assert_true(not rem_overlay.visible and scene.summary_view.visible, "Summary opens after Post-Match Remediation")
	assert_true(scene.rematch_confirm_overlay.visible, "Queued rematch popup appears cleanly after Post-Match Remediation")

	mp_s.call("leave_room")
	lb.queue_free()

	# 6. MP Guest MatchSession recomputes personal summary metrics from round_history instead of overwriting with Host stats
	var MatchSessionScript: GDScript = load("res://network/match_session.gd")
	var guest_s: Node = MatchSessionScript.new()
	root.add_child(guest_s)
	var guest_lb := LoopbackMatchTransport.new()
	root.add_child(guest_lb)
	guest_s.call("join_with_transport", guest_lb, "Kid", "GUEST1", {"peer_id": 2})
	guest_lb.packet_received.emit(1, {
		"op": "match_ended",
		"reason": "Session complete!",
		"scores": {1: 200, 2: 120},
		"streaks": {1: 1, 2: 1},
		"hearts": {1: 3, 2: 3},
		"players": {
			1: {"name": "Dad", "score": 200, "best_streak": 1, "solved_words": ["ALPHA"]},
			2: {"name": "Kid", "score": 120, "best_streak": 1, "solved_words": ["BETA"]},
		},
		"round_history": [
			{"word": "ALPHA", "cefr": "C1", "solved": true, "winner_id": 1, "is_boss": true, "round_game_id": "anagram"},
			{"word": "BETA", "cefr": "A1", "solved": true, "winner_id": 2, "is_boss": false, "round_game_id": "anagram"},
		],
		"solved_count": 1,
		"solved_boss": true,
		"solved_cefrs": ["C1"],
		"multi_claim_words": 0,
	})
	var g_sum: Dictionary = guest_s.call("get_session_summary")
	assert_eq(int(g_sum.get("solved_count", -1)), 1, "Guest summary computes own solved_count")
	assert_true(not bool(g_sum.get("solved_boss", true)), "Guest summary does not inherit Host solved_boss")
	assert_eq(g_sum.get("solved_cefrs", []), ["A1"], "Guest summary computes own solved_cefrs instead of Host's")
	guest_s.call("leave_room")
	guest_s.queue_free()
	guest_lb.queue_free()
	scene.queue_free()
	await process_frame
	return true


func test_wordstack_arena_module_and_multiplayer() -> bool:
	var wb := WordBank.new()
	wb.load_default_banks()
	var col_bank := wb.get_collocations_bank()
	var wf_bank := wb.get_word_formation_bank()
	var ana_bank := wb.get_anagram_bank()

	# 1. Word Forge offline choices present on all 554 entries with zero hyphen fragments
	var wf_with_choices := 0
	var wf_bad_frag := 0
	for it: Dictionary in wf_bank:
		var ch_v: Variant = it.get("choices", [])
		if ch_v is Array and (ch_v as Array).size() == 4:
			wf_with_choices += 1
			for cv: Variant in (ch_v as Array):
				var cs := str(cv)
				if cs.begins_with("-") or cs.ends_with("-") or cs.contains("--"):
					wf_bad_frag += 1
	assert_eq(wf_with_choices, wf_bank.size(), "All word_formation.json entries have 4 authored choices")
	assert_eq(wf_bad_frag, 0, "Zero leading/trailing hyphen fragments in authored choices")

	# 2. Bare-anchor index & Smart Word Bank single-valid-partner invariant
	var anchor_index := WordStackLogic.build_anchor_index(col_bank)
	var all_targets := WordStackLogic.collect_all_targets(col_bank)
	assert_true(anchor_index.has("___ up"), "Anchor index contains shared anchor ___ up")
	assert_true(anchor_index.has("___ cold"), "Anchor index contains shared anchor ___ cold")
	var cold_valid := anchor_index["___ cold"] as Array
	assert_true(cold_valid.has("bitter") and cold_valid.has("bitterly"), "___ cold accepts both bitter and bitterly")

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var bank_dirty: Array[String] = ["bitter", "bitterly", "freezing", "rain", "coffee", "notes"]
	var ages_dirty: Array[int] = [1, 2, 3, 4, 5, 6]
	var blk_cold := WordStackLogic.decompose_entry({"word": "bitter", "phrase": "bitter cold", "choices": ["bitter", "sour", "spicy", "sharp"]})
	var res_clean := WordStackLogic.enforce_smart_bank(bank_dirty, ages_dirty, 6, blk_cold, anchor_index, all_targets, rng)
	assert_eq(int(res_clean["valid_count"]), 1, "Smart Word Bank keeps EXACTLY 1 valid partner on shared anchor ___ cold")
	# Refilling a cleared slot mixes up the 6 choices and does not leave the new valid answer stuck in the same slot
	var sim_bank: Array[String] = ["", "", "", "", "", ""]
	var sim_ages: Array[int] = [0, 0, 0, 0, 0, 0]
	var sim_tick := 0
	var seen_slots: Dictionary = {}
	var find_valid_slot := func(blk: Dictionary, bank_arr: Array[String]) -> int:
		for si: int in range(bank_arr.size()):
			if WordStackLogic.validate_block_submission(blk, bank_arr[si], anchor_index):
				return si
		return -1
	for step_i: int in range(8):
		var blk_i := WordStackLogic.decompose_entry(col_bank[step_i % col_bank.size()])
		var enf := WordStackLogic.enforce_smart_bank(sim_bank, sim_ages, sim_tick, blk_i, anchor_index, all_targets, rng)
		sim_bank = enf["bank"] as Array[String]
		sim_ages = enf["ages"] as Array[int]
		sim_tick = int(enf["age_tick"])
		var valid_slot: int = find_valid_slot.call(blk_i, sim_bank)
		assert_true(valid_slot >= 0, "Refilled bank always contains valid partner")
		seen_slots[valid_slot] = true
		sim_bank[valid_slot] = ""
		var next_blk := WordStackLogic.decompose_entry(col_bank[(step_i + 1) % col_bank.size()])
		var enf_next := WordStackLogic.enforce_smart_bank(sim_bank, sim_ages, sim_tick, next_blk, anchor_index, all_targets, rng)
		var next_bank := enf_next["bank"] as Array[String]
		var next_valid: int = find_valid_slot.call(next_blk, next_bank)
		assert_true(next_valid != valid_slot, "Next valid partner does not repeat in the just-cleared slot")
	assert_true(seen_slots.size() >= 3, "Shuffling mixes valid partners across multiple bank slots")

	# 3. Deterministic deck rhythm: Power every 6th (6,12,18), Boss offset mid-cycle (9,15,21), zero collision
	var deck := WordStackLogic.build_deck(24, col_bank, wf_bank, ana_bank, "All", 12345)
	assert_eq(deck.size(), 24, "build_deck returns requested count")
	for slot: int in [6, 12, 18, 24]:
		var b_kind := str(deck[slot - 1].get("kind", ""))
		assert_true(WordStackLogic.is_power_kind(b_kind), "Slot %d is a Power Block (%s)" % [slot, b_kind])
	for slot: int in [9, 15, 21]:
		assert_eq(str(deck[slot - 1].get("kind", "")), WordStackLogic.KIND_BOSS, "Slot %d is a Boss Block" % slot)

	var a2_deck := WordStackLogic.build_deck(18, col_bank, wf_bank, ana_bank, "A2", 777)
	for slot: int in [6, 12, 18]:
		assert_eq(str(a2_deck[slot - 1].get("kind", "")), WordStackLogic.KIND_POWER_ANA, "A2-only slot %d uses Anagram Power Block" % slot)

	var c2_deck := WordStackLogic.build_deck(12, col_bank, wf_bank, ana_bank, "C2", 888)
	assert_eq(str(c2_deck[11].get("kind", "")), WordStackLogic.KIND_POWER_ANA, "C2 Power slot 12 falls back to C1/C2 Anagram pool")

	# 4. Shared match outcome rules (Power +2 outgoing regardless of canceled, Boss 1 garbage-only clear)
	var p_out := WordStackLogic.compute_match_outcome(WordStackLogic.KIND_POWER_WF, 4, 2)
	assert_eq(int(p_out["rows_cleared"]), 2, "Power Block clears 2 rows")
	assert_eq(int(p_out["canceled"]), 2, "Power Block cancels 2 pending garbage")
	assert_eq(int(p_out["outgoing"]), 2, "Power Block still sends 2 outgoing garbage")
	var b_out := WordStackLogic.compute_match_outcome(WordStackLogic.KIND_BOSS, 1, 0)
	assert_eq(int(b_out["rows_cleared"]), 1, "Boss Block clears 1 row")
	assert_true(bool(b_out["garbage_only_clear"]), "Boss Block clears garbage rows only")

	# 5. Excluded from Family Medley
	assert_true(not FamilyMedleyModule.get_medley_subgames("all_games").has("wordstack"), "WordStack Arena excluded from Family Medley")

	# 6. Setup UI: Arena Mode (Solo) <-> Speed Tier (MP), Best of 3 -> 45s, Boss Round hidden, lockout freezes drop, guide pacing synced
	var ws_guide := GameRegistry.get_module("wordstack").get_guide_spec()
	assert_true(str((ws_guide.get("callouts", [])[0] as Dictionary).get("label", "")).contains("%.1fs" % WordStackLogic.BASE_DROP_SEC), "WordStack guide label reflects WordStackLogic.BASE_DROP_SEC")
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.select_game("wordstack")
	await process_frame
	var diff_lbl := scene.difficulty_cell.get_node_or_null("DifficultyLabel") as Label
	assert_eq(diff_lbl.text, "Arena Mode", "Solo Setup shows Arena Mode")
	scene.length_option.select(1)
	scene.length_option.item_selected.emit(1) # Best of 3 (45s)
	assert_eq(scene.timer_duration_option.get_item_id(scene.timer_duration_option.selected), 45, "Selecting Best of 3 selects 45s timer")
	scene.length_option.select(0)
	scene.length_option.item_selected.emit(0) # 1 Match (90s)
	assert_eq(scene.timer_duration_option.get_item_id(scene.timer_duration_option.selected), 90, "Selecting 1 Match selects 90s timer")

	scene.set_play_mode(scene.PlayMode.HOST_MP)
	await process_frame
	assert_eq(diff_lbl.text, "Speed Tier", "MP Setup shows Speed Tier")
	scene.set_play_mode(scene.PlayMode.SOLO)
	await process_frame

	scene.start_session()
	await process_frame
	assert_true(scene.get_active_board() is WordStackBoard, "Mounts WordStackBoard")
	assert_true(not scene.clue_panel.visible, "WordStack Arena hides global CluePanel during play")
	assert_true(not scene.action_hbox.visible, "WordStack Arena hides global ActionHBox during play")
	assert_true(scene.timer_hbox.visible, "WordStack Arena keeps TimerHBox visible on timed matches")
	assert_true(not scene.hint_button.visible, "WordStack Arena hides Hint button")
	assert_true(not scene.boss_badge.visible, "WordStack Arena does not trigger Boss Round badge")
	var wsb := scene.get_active_board() as WordStackBoard
	var mp_s: Node = root.get_node("MatchSession")
	var active_blk := wsb.get_active_block()
	var wrong_slot := -1
	var bank_now := wsb.get_active_bank()
	for i: int in range(bank_now.size()):
		if not WordStackLogic.validate_block_submission(active_blk, bank_now[i], anchor_index):
			wrong_slot = i
			break
	assert_true(wrong_slot >= 0, "Finds a wrong bank slot for lockout test")
	var ev_wrong := InputEventKey.new()
	ev_wrong.pressed = true
	ev_wrong.keycode = KEY_1 + wrong_slot
	assert_true(wsb.handle_key_input(ev_wrong), "Number key triggers bank slot")
	assert_true(wsb.get_lockout_left() >= WordStackLogic.LOCKOUT_SEC - 0.1, "Wrong tap triggers lockout")
	var prog_before := wsb.get_block_progress()
	wsb.step_simulation(0.5)
	assert_true(is_equal_approx(wsb.get_block_progress(), prog_before), "Falling block freezes during lockout")
	# Top notification slot stays above well & deck with zero vertical shift
	await process_frame
	var rects_before_banner := wsb.get_layout_rects()
	wsb.banner_requested.emit("⚠️ Bot Sam sent +1 Garbage!")
	await process_frame
	var rects_after_banner := wsb.get_layout_rects()
	assert_true(scene.status_banner_slot.visible and scene.status_banner_label.visible, "Top notification banner shows in StatusBannerSlot")
	assert_true(scene.status_banner_slot.get_global_rect().position.y >= scene.timer_hbox.get_global_rect().end.y - 1.0, "StatusBannerSlot sits below TimerHBox")
	assert_true(scene.status_banner_slot.get_global_rect().end.y <= scene.mini_game_mount.get_global_rect().position.y + 1.0, "StatusBannerSlot sits above MiniGameMount")
	assert_true((rects_before_banner["well"] as Rect2).is_equal_approx(rects_after_banner["well"] as Rect2), "Garbage notification causes 0px shift on falling well")
	assert_true((rects_before_banner["deck"] as Rect2).is_equal_approx(rects_after_banner["deck"] as Rect2), "Garbage notification causes 0px shift on word bank")
	# Solo VS AI KO freezes timer & AI and waits for Skip, then clears banner on FeedbackSide
	var std_drop_step := WordStackLogic.BASE_DROP_SEC + 0.1
	for _ko_drop: int in range(20):
		if not wsb.is_alive():
			break
		wsb.step_simulation(WordStackLogic.LOCKOUT_SEC + 0.1)
		wsb.step_simulation(std_drop_step)
	await process_frame
	assert_true(not wsb.is_alive(), "Solo VS AI reaching 8/8 enters KO state")
	assert_true(wsb.get_ko_label_text().contains("Skip"), "Solo KO prompts player to press Skip")
	assert_true(bool(mp_s.call("is_solo_watch_paused")), "Solo KO pauses MatchSession countdown timer")
	assert_true(scene.is_round_active() and not scene.feedback_side.visible, "Solo KO waits for Skip before showing Results")
	wsb.step_simulation(6.0)
	assert_true(scene.is_round_active() and not scene.feedback_side.visible, "Solo AI simulation stays frozen after Solo KO")
	wsb.set_round_skipped()
	assert_true(wsb.get_skip_button().disabled, "set_round_skipped disables inline Skip button")
	assert_true(wsb.get_skip_button().get_theme_stylebox("disabled") != wsb.get_skip_button().get_theme_stylebox("normal"), "Disabled Skip button does not reuse bright active stylebox")
	wsb.get_skip_button().disabled = false
	wsb.get_skip_button().pressed.emit()
	await process_frame
	assert_true(scene.clue_panel.visible, "Global CluePanel restores for WordStack FeedbackSide")
	assert_true(scene.feedback_side.visible, "Inline Skip button skips Solo KO WordStack round to FeedbackSide")
	assert_true(not scene.status_banner_label.visible and not scene.status_banner_slot.visible, "Mid-round garbage banner clears before WordStack Results")

	# 7. Survival mode: no 90s timer, 5.0s drop / 3.5s min floor, 3-Heart -4 row recovery, black/grey missed rows, exact stack touch after >2 misses, 0-Heart Skip -> Summary
	scene.confirm_quit_btn.pressed.emit()
	await process_frame
	for idx: int in range(scene.difficulty_option.item_count):
		if str(scene.difficulty_option.get_item_metadata(idx)) == "survival":
			scene.difficulty_option.select(idx)
			break
	scene.start_session()
	await process_frame
	assert_true(not scene.timer_hbox.visible, "Survival hides countdown timer")
	assert_true(is_equal_approx(float(mp_s.call("get_round_total_time")), 0.0), "Survival has 0s countdown (endless until 3 Hearts lost)")
	var surv_wsb := scene.get_active_board() as WordStackBoard
	var drop_step := WordStackLogic.BASE_DROP_SEC + 0.1
	surv_wsb.step_simulation(drop_step)
	assert_eq(surv_wsb.get_stack_height(), 1, "Missed block stacks at bottom of well")
	var missed_colors := surv_wsb.get_stack_row_colors(0)
	var missed_bg := missed_colors.get("bg", Color.WHITE) as Color
	var missed_col := missed_colors.get("font", Color.WHITE) as Color
	assert_true(missed_bg.r < 0.1 and missed_bg.g < 0.1 and missed_bg.b < 0.1, "Missed block row uses black background")
	assert_true(missed_col.r < 0.65 and missed_col.g < 0.65 and missed_col.b < 0.65, "Missed block row uses greyed-out text")
	# Drop 2 more missed blocks (total 3 > 2), then step next block right up to landing (~0.99 progress) and verify visual contact with stack top
	surv_wsb.step_simulation(drop_step)
	surv_wsb.step_simulation(drop_step)
	assert_eq(surv_wsb.get_stack_height(), 3, "3 missed blocks stacked")
	surv_wsb.set_process(false)
	for _s: int in range(500):
		if surv_wsb.get_block_progress() >= 0.99:
			break
		surv_wsb.step_simulation(0.01)
	await process_frame
	assert_eq(surv_wsb.get_stack_height(), 3, "Block #4 has not landed yet before touching stack")
	assert_true(surv_wsb.get_block_progress() >= 0.99, "Block #4 progressed >=99% down the well")
	var touch_rects := surv_wsb.get_layout_rects()
	var fall_bot := (touch_rects["falling"] as Rect2).end.y
	var stack_top := (touch_rects["stack"] as Rect2).position.y
	surv_wsb.set_process(true)
	assert_true(absf(fall_bot - stack_top) < 12.0, "Falling block descends all the way down to touch >2 missed stack rows (bot=%.1f top=%.1f)" % [fall_bot, stack_top])
	# Finish dropping block #4 and #5 to reach block #6 (Power Block), then verify zero Power+Garbage overlap
	surv_wsb.step_simulation(1.0)
	surv_wsb.step_simulation(drop_step)
	surv_wsb.on_server_event({"kind": "ws_state", "wells": {1: {"pending_garbage": 2, "alive": true}}})
	await process_frame
	var pwr_rects := surv_wsb.get_layout_rects()
	assert_true(bool(pwr_rects["pending_visible"]) and bool(pwr_rects["slowmo_visible"]), "Pending garbage & Slow-Mo badge both visible on Power Block")
	assert_true((pwr_rects["pending"] as Rect2).end.y <= (pwr_rects["slowmo"] as Rect2).position.y + 1.0, "Pending garbage banner sits above Slow-Mo badge")
	assert_true((pwr_rects["slowmo"] as Rect2).end.y <= (pwr_rects["falling"] as Rect2).position.y + 1.0, "Slow-Mo badge sits above falling Power Block")
	for _drop: int in range(4):
		surv_wsb.step_simulation(drop_step * 2.0)
	assert_eq(surv_wsb.get_hearts_left(), 2, "Survival top-out costs 1 Heart")
	assert_true(surv_wsb.get_stack_height() < WordStackLogic.MAX_STACK_ROWS, "Survival recovery clears stacked rows below top-out")
	# Lose remaining 2 Hearts -> Survival freezes at 0 Hearts and waits for Skip before Remediation -> Summary
	for _ko_s: int in range(16):
		if not surv_wsb.is_alive():
			break
		surv_wsb.step_simulation(drop_step * 2.0)
	await process_frame
	assert_eq(surv_wsb.get_hearts_left(), 0, "Survival loses final Heart")
	assert_true(not surv_wsb.is_alive() and surv_wsb.get_ko_label_text().contains("Out of Hearts"), "Survival 0 Hearts shows Out of Hearts Skip prompt")
	assert_true(scene.is_round_active() and not surv_wsb.get_skip_button().disabled, "Survival KO waits for Skip before finishing")
	surv_wsb.get_skip_button().pressed.emit()
	await process_frame
	assert_true(scene.feedback_side.visible and not scene.status_banner_label.visible, "Survival Skip shows FeedbackSide with cleared status banner")
	scene.next_word_button.pressed.emit()
	await process_frame
	var rem_overlay: RemediationOverlay = scene.get_remediation_overlay()
	assert_true(rem_overlay.visible, "Survival missed collocations open post-match RemediationOverlay")
	var wrong_txt := rem_overlay.get_wrong_label_text()
	assert_true(wrong_txt.begins_with("You didn't answer ") and wrong_txt.contains("___") and not wrong_txt.contains(WordStackLogic.DROPPED_CHOICE_SENTINEL), "Dropped block remediation reads 'You didn't answer ___ ...' instead of (dropped)")
	assert_true(rem_overlay.get_cooldown_left() <= WordStackLogic.REMEDIATION_COOLDOWN_SEC + 0.1, "WordStack remediation uses 3.0s cooldown")
	var rem_steps := 0
	while rem_overlay.visible and rem_steps < 6:
		rem_overlay.skip_cooldown_for_test()
		rem_overlay.get_action_button().pressed.emit()
		await process_frame
		rem_steps += 1
	assert_true(rem_steps >= 1 and rem_steps <= 5, "WordStack remediation shows 1..5 deduplicated cards")
	assert_true(scene.summary_view.visible and not scene.status_banner_label.visible, "Solo Summary opens after WordStack remediation with no lingering status banner")
	rem_overlay.show_single_remediation({"word": "secretword", "phrase": ""}, WordStackLogic.DROPPED_CHOICE_SENTINEL, 0.0)
	assert_eq(rem_overlay.get_wrong_label_text(), "You didn't answer this word", "Dropped fallback never leaks target answer when anchor/phrase missing")
	rem_overlay.hide()

	# 8. Tie-breaker ordering
	var tied := {
		1: {"name": "A", "alive": true, "score": 300, "stack_height": 4, "cleared_count": 3},
		2: {"name": "B", "alive": true, "score": 300, "stack_height": 2, "cleared_count": 3},
	}
	assert_eq(int(WordStackLogic.resolve_winner(tied)["winner_id"]), 2, "Tie-break prefers lowest stack height")

	# 9. Deduplication & 5-card cap on remediation
	var dup_list: Array[Dictionary] = []
	for i: int in range(8):
		dup_list.append({"id": "col_00%d" % (i % 6 + 1), "word": "make", "phrase": "make a mistake"})
	assert_eq(WordStackLogic.dedupe_remediation_items(dup_list, 5).size(), 5, "Remediation caps at 5 deduplicated cards")

	# 10. 3-player LoopbackMatchTransport: uid replay protection, leader targeting, pending-garbage >=1.8s warning, KO spectating & early end_round
	var lb := LoopbackMatchTransport.new()
	root.add_child(lb)
	var ws_settings := {"game_type": "wordstack", "difficulty": "standard", "session_length": 1, "timer_enabled": true, "timer_seconds": 90}
	mp_s.call("host_with_transport", lb, "Host", ws_settings, "WSARNA")
	lb.simulate_peer_joined(2, "RivalA")
	lb.simulate_peer_joined(3, "RivalB")
	var ws_mod := GameRegistry.get_module("wordstack")
	var ws_q := ws_mod.build_queue(1, ws_settings, {"word_bank": wb})
	mp_s.call("start_match", ws_q, ws_settings)
	await process_frame

	var blk0: Dictionary = (ws_q[0]["blocks"] as Array)[0] as Dictionary
	var blk1: Dictionary = (ws_q[0]["blocks"] as Array)[1] as Dictionary
	var blk2: Dictionary = (ws_q[0]["blocks"] as Array)[2] as Dictionary

	# RivalA scores blk0 once, then replays blk0 (must be ignored!)
	lb.inject_from_peer(2, {"op": "game_action", "action": {"kind": WordStackLogic.ACT_MATCH, "uid": int(blk0["uid"]), "chosen": str(blk0["word"])}})
	var bcast_before := lb.outbound_broadcasts.size()
	lb.inject_from_peer(2, {"op": "game_action", "action": {"kind": WordStackLogic.ACT_MATCH, "uid": int(blk0["uid"]), "chosen": str(blk0["word"])}})
	assert_eq(lb.outbound_broadcasts.size(), bcast_before, "Replaying solved uid on ws_match is rejected")

	# Host gets 3-streak -> sends +1 garbage to leader (RivalA)
	mp_s.call("send_game_action", {"kind": WordStackLogic.ACT_MATCH, "uid": int(blk0["uid"]), "chosen": str(blk0["word"])})
	mp_s.call("send_game_action", {"kind": WordStackLogic.ACT_MATCH, "uid": int(blk1["uid"]), "chosen": str(blk1["word"])})
	mp_s.call("send_game_action", {"kind": WordStackLogic.ACT_MATCH, "uid": int(blk2["uid"]), "chosen": str(blk2["word"])})
	var last_ev: Dictionary = lb.outbound_broadcasts[lb.outbound_broadcasts.size() - 1]["payload"] as Dictionary
	var wells_ev: Dictionary = (last_ev.get("event", {}) as Dictionary).get("wells", {}) as Dictionary
	assert_eq(int((wells_ev[2] as Dictionary).get("pending_garbage", 0)), 1, "3-streak auto-targets leader with +1 pending garbage")

	# Pending garbage >= 1.8s warning on board before batch lands
	var mp_wsb := scene._active_board as WordStackBoard
	mp_wsb.on_server_event({"kind": "ws_state", "peer_id": 2, "wells": {1: {"pending_garbage": 2, "alive": true}}})
	assert_eq(mp_wsb.get_pending_garbage(), 2, "Board receives +2 pending garbage")
	mp_wsb.step_simulation(1.0) # < 1.8s warning -> must NOT land on match/drop yet
	assert_eq(mp_wsb.get_pending_garbage(), 2, "Pending garbage stays queued before 1.8s warning expires")

	# KO RivalA and RivalB -> ends round immediately with Host as survivor
	lb.inject_from_peer(2, {"op": "game_action", "action": {"kind": WordStackLogic.ACT_KO}})
	assert_true(bool(mp_s.call("is_round_active")), "2 survivors remain -> round stays active")
	lb.inject_from_peer(3, {"op": "game_action", "action": {"kind": WordStackLogic.ACT_KO}})
	assert_true(not bool(mp_s.call("is_round_active")), "1 survivor remains -> early end_round fires")

	mp_s.call("leave_room")
	lb.queue_free()
	scene.queue_free()
	await process_frame
	return true


func test_mp_version_guard_and_lag_sync() -> bool:
	var mp_s: Node = root.get_node("MatchSession")
	var main_packed := load("res://main.tscn") as PackedScene

	# 1. GameRegistry.has_module
	assert_true(GameRegistry.has_module("anagram"), "GameRegistry.has_module returns true for installed game")
	assert_true(not GameRegistry.has_module("future_game_xyz"), "GameRegistry.has_module returns false for unknown game")

	# 2. MatchSession.check_room_compatibility (supports both game_type and game_id)
	var missing_res: Dictionary = mp_s.call("check_room_compatibility", {"game_type": "future_game_xyz", "protocol_version": 2})
	assert_true(not bool(missing_res.get("ok", true)) and str(missing_res.get("reason", "")) == "missing_game", "check_room_compatibility detects missing_game from game_type")
	var proto_res: Dictionary = mp_s.call("check_room_compatibility", {"game_type": "anagram", "protocol_version": 99})
	assert_true(not bool(proto_res.get("ok", true)) and str(proto_res.get("reason", "")) == "protocol_mismatch", "check_room_compatibility detects protocol_mismatch")
	var ok_res: Dictionary = mp_s.call("check_room_compatibility", {"game_type": "anagram", "protocol_version": 2})
	assert_true(bool(ok_res.get("ok", false)), "check_room_compatibility accepts matching protocol and installed game")

	# 3. main.gd Update Required dialog on room_info and version_mismatch_detected + join_room_btn guard
	var scene := main_packed.instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_play_mode(scene.PlayMode.JOIN_MP)
	scene.join_code_edit.text = "ABC123"
	mp_s.room_info_received.emit({
		"found": true,
		"code": "ABC123",
		"host_name": "Dad",
		"player_count": 1,
		"max_players": 4,
		"metadata": {"game_type": "future_game_xyz", "protocol_version": 2, "app_version": "9.0.0"},
	})
	await process_frame
	assert_true(scene.rematch_notice_overlay.visible, "Incompatible room_info opens Update Required dialog")
	assert_eq(scene.rematch_notice_title.text, "Update Required", "Dialog title is Update Required")
	assert_true(scene.join_room_btn.disabled, "Incompatible room_info disables join_room_btn")
	scene.rematch_notice_ok_btn.pressed.emit()
	await process_frame
	assert_true(not scene.rematch_notice_overlay.visible, "OK button dismisses Update Required dialog")
	# Even if triggered via Join press, cached incompatible code pops Update Required instead of dialing
	scene.join_room_btn.disabled = false
	scene.join_room_btn.pressed.emit()
	await process_frame
	assert_true(scene.rematch_notice_overlay.visible and scene.rematch_notice_title.text == "Update Required", "Pressing Join on known incompatible code opens Update Required without dialing")
	assert_true(not mp_s.is_mp_active, "Incompatible Join press does not activate MatchSession")
	scene.rematch_notice_ok_btn.pressed.emit()
	await process_frame
	mp_s.version_mismatch_detected.emit({"reason": "protocol_mismatch", "host_app_version": "9.0.0", "local_app_version": "1.0.0"})
	await process_frame
	assert_true(scene.rematch_notice_overlay.visible and scene.rematch_notice_title.text == "Update Required", "version_mismatch_detected opens Update Required dialog")
	scene.rematch_notice_ok_btn.pressed.emit()
	scene.queue_free()
	await process_frame

	# 4. Max-1-round lag gate holds at round 2 until round_ack
	var lb := LoopbackMatchTransport.new()
	root.add_child(lb)
	var settings := {"game_type": "anagram", "cefr": "All", "session_length": 3, "timer_enabled": true, "timer_seconds": 20}
	mp_s.call("host_with_transport", lb, "Host", settings, "LAG001")
	lb.simulate_peer_joined(2, "Guest2")
	var words := WordBank.load_words_from_file("res://data/words.json")
	var q: Array[Dictionary] = [words[0].duplicate(true), words[1].duplicate(true), words[2].duplicate(true)]
	mp_s.call("start_match", q, settings)
	await process_frame
	assert_eq(int(mp_s.call("get_round_index")), 0, "Round 0 starts")
	lb.inject_from_peer(2, {"op": "round_ack", "round_idx": 0})
	mp_s.call("submit_guess", str(q[0]["word"]))
	mp_s.call("request_next_round")
	assert_eq(int(mp_s.call("get_round_index")), 1, "Round 1 starts within 1-round lag allowance")
	# Guest2 does NOT ack round 1 -> Round 2 must hold at ready gate
	mp_s.call("submit_guess", str(q[1]["word"]))
	mp_s.call("request_next_round")
	assert_eq(int(mp_s.call("get_round_index")), 1, "Host holds before Round 2 when Guest2 lags >1 round")
	assert_true(bool(mp_s.call("is_waiting_for_peers_ready")), "Host enters ready gate")
	lb.inject_from_peer(2, {"op": "round_ack", "round_idx": 1})
	assert_eq(int(mp_s.call("get_round_index")), 2, "Round 2 releases immediately once Guest2 sends round_ack(1)")

	# 5. 15s disconnect drop in 3P (continues) and 2P (ends match) via LoopbackMatchTransport seam
	lb.simulate_peer_joined(3, "Guest3")
	lb.inject_from_peer(3, {"op": "round_ack", "round_idx": 2})
	lb.simulate_peer_reconnecting(2, "Guest2")
	mp_s.call("tick", 10.0)
	assert_true(mp_s.players.has(2), "Peer is not dropped at 10s (waits 15s)")
	mp_s.call("tick", 5.5)
	assert_true(not mp_s.players.has(2), "Peer is dropped after 15s disconnect")
	assert_true(bool(mp_s.call("is_match_in_progress")), "3P match continues with Host + Guest3 after Guest2 dropped")

	lb.simulate_peer_reconnecting(3, "Guest3")
	mp_s.call("tick", 15.5)
	assert_true((not mp_s.players.has(3)) or bool((mp_s.players[3] as Dictionary).get("left", false)), "Final peer is dropped after 15s disconnect")
	assert_true(not bool(mp_s.call("is_match_in_progress")), "2P match ends when only Host remains")

	mp_s.call("leave_room")
	lb.queue_free()
	await process_frame
	return true


func _collect_label_text(root_node: Node) -> String:
	var parts: PackedStringArray = []
	for child: Node in root_node.find_children("*", "Label", true, false):
		var lbl := child as Label
		if lbl != null:
			parts.append(lbl.text)
	return "\n".join(parts)


class FakeRelayDirectorySocket:
	extends RefCounted
	var _cfg: Dictionary
	var _state := WebSocketPeer.STATE_CLOSED
	var _inbox: Array[String] = []

	func _init(cfg: Dictionary) -> void:
		_cfg = cfg

	func connect_to_url(_url: String) -> Error:
		var beh := str(_cfg.get("behavior", "found"))
		_state = WebSocketPeer.STATE_CLOSED if beh == "closed_immediate" else WebSocketPeer.STATE_OPEN
		return OK

	func poll() -> void:
		pass

	func get_ready_state() -> int:
		return _state

	func send_text(raw: String) -> void:
		var parsed: Variant = JSON.parse_string(raw)
		if not (parsed is Dictionary):
			return
		var msg := parsed as Dictionary
		if str(msg.get("type", "")) == "room_info":
			var beh := str(_cfg.get("behavior", "found"))
			var code := str(msg.get("code", ""))
			if beh == "found":
				_inbox.append(JSON.stringify({
					"type": "room_info",
					"found": true,
					"code": code,
					"host_name": "Dad",
					"player_count": 1,
					"max_players": 4,
					"metadata": {"game_type": "anagram", "cefr": "All"},
				}))
			else:
				_inbox.append(JSON.stringify({
					"type": "room_info",
					"found": false,
					"code": code,
					"message": "Room %s not found." % code,
				}))

	func get_available_packet_count() -> int:
		return _inbox.size()

	func get_packet() -> PackedByteArray:
		var s: String = _inbox.pop_front()
		return s.to_utf8_buffer()

	func close() -> void:
		_state = WebSocketPeer.STATE_CLOSED

	func get_close_code() -> int:
		return 1000

	func get_close_reason() -> String:
		return ""
