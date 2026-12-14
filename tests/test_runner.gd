# res://tests/test_runner.gd
# Run: godot --headless --path . --script res://tests/test_runner.gd
extends SceneTree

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
	]:
		var ok: Variant = await call(t)
		if ok != true:
			failed += 1
			push_error("FAIL %s: did not finish cleanly" % t)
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
	var bgm: AudioStreamWAV = bank[&"chill_bgm"] as AudioStreamWAV
	assert_eq(bgm.loop_mode, AudioStreamWAV.LOOP_FORWARD, "chill_bgm loops forward")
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

	# Timed game disables Quit button while timer is running; Hint does not fill/lock answer box
	scene._set_play_mode(scene.PlayMode.SOLO)
	scene.timer_enabled_check.button_pressed = true
	scene.timer_duration_option.select(0)  # 10s
	scene._on_start_pressed()
	await process_frame

	assert_eq(scene.timer_duration_option.get_item_id(0), 10, "timer option 0 is 10s")
	assert_eq(scene.timer_duration_option.get_item_id(1), 20, "timer option 1 is 20s")
	assert_eq(scene.timer_duration_option.get_item_id(2), 30, "timer option 2 is 30s")
	var filled_diamonds := 0
	for child: Node in scene.lives_hbox.get_children():
		if child is DiamondIcon and (child as DiamondIcon).filled:
			filled_diamonds += 1
	assert_eq(filled_diamonds, 3, "lives displayed as 3 filled DiamondIcons")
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

	# Untimed game enables Quit button and confirmation returns to Setup
	scene.timer_enabled_check.button_pressed = false
	scene._on_start_pressed()
	await process_frame
	assert_true(not scene.quit_match_button.disabled, "Quit button enabled when timer is OFF")
	scene._on_quit_match_pressed()
	assert_true(scene.quit_confirm_overlay.visible, "Quit confirmation dialog opens")
	scene._on_confirm_quit_pressed()
	await process_frame
	assert_true(scene.setup_view.visible, "Confirming quit returns to SetupView")

	scene.queue_free()
	await process_frame
	return true


func test_five_word_solo_loop() -> bool:
	var scene: Control = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame

	# Configure Timer ON (5s) and verify Setup -> 5-Word Loop -> Summary
	scene.timer_enabled_check.button_pressed = true
	scene.timer_duration_option.select(0)  # 5 Seconds
	scene.length_option.select(0)          # 5 Words (Test)
	assert_true(scene.music_player.playing, "Chill BGM plays in Setup/Settings scene")
	scene._on_start_pressed()
	await process_frame

	assert_true(not scene.music_player.playing, "Setup BGM stops when entering GameView")
	assert_true(scene.game_view.visible, "GameView shown on start")
	assert_eq(scene.progress_label.text, "Word 1 / 5", "starts at Word 1 / 5")
	assert_true(scene.timer_hbox.visible, "Timer box visible when Timer ON")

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
		assert_true(scene.feedback_panel.visible, "Feedback panel visible after solving word %d" % (round_i + 1))
		assert_true(scene.fireworks_layer.get_child_count() >= 1, "Fireworks burst spawned on solve %d" % (round_i + 1))
		var ex_col: Color = scene.example_rich_label.get_theme_color("default_color")
		assert_true(ex_col.g > ex_col.r and ex_col.g > ex_col.b, "Example sentence uses green color")
		scene._on_audio_pressed()
		assert_true(scene.get_node_or_null("%AudioButton") == null, "Top AudioButton removed")
		assert_true(scene.get_node_or_null("%AudioStatusLabel") == null, "AudioStatusLabel removed")
		scene._on_next_word_pressed()
		await process_frame

	assert_true(scene.summary_view.visible, "SummaryView shown after 5 words")
	assert_true(scene._score > 0, "Final score > 0 after solving 5 words")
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
