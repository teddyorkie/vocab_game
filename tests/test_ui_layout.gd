# res://tests/test_ui_layout.gd
# Run: godot --headless --path . --script res://tests/test_ui_layout.gd
extends SceneTree

# Test desktop landscape, ultrawide, and mobile portrait (with notch safe-area simulation)
const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1536, 648),
	Vector2i(720, 1280),
	Vector2i(540, 960),
]


func _initialize() -> void:
	await process_frame
	var platform: Node = root.get_node("Platform")
	var failed := 0

	for size: Vector2i in SIZES:
		var is_portrait := size.y > size.x
		var is_phone_sim := is_portrait or size == Vector2i(1536, 648)
		if is_phone_sim:
			platform.call("set_touch_override", 1)
			platform.call("set_simulated_safe_area", {"left": 0, "top": 44, "right": 0, "bottom": 34} if is_portrait else {})
		else:
			platform.call("set_touch_override", 0)
			platform.call("set_simulated_safe_area", {})

		var vp := SubViewport.new()
		vp.size = size
		root.add_child(vp)

		var ui: Control = load("res://main.tscn").instantiate()
		vp.add_child(ui)
		await process_frame
		await process_frame
		if not ui.has_method("select_game"):
			push_error("main.gd script failed to load on main.tscn")
			vp.queue_free()
			quit(1)
			return

		if ui.scroll_wrap.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_RESERVE:
			failed += 1
			push_error("ScrollWrap must use SCROLL_MODE_RESERVE to prevent width-wrap oscillation at %s" % size)

		# Check HubView & SetupView bounds, focus & zero vertical scrollbar on Hub
		failed += _check_viewport_ui(vp, ui, size, "HubView")
		var hub_vbar: VScrollBar = (ui.scroll_wrap as ScrollContainer).get_v_scroll_bar()
		if hub_vbar != null and hub_vbar.max_value > hub_vbar.page + 2.0:
			failed += 1
			push_error("[HubView] needs scrolling at %s (max=%.1f > page=%.1f)" % [size, hub_vbar.max_value, hub_vbar.page])
		ui.select_game("anagram")
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "SetupView")

		# Check JoinRoom layout with room preview label visible
		ui.set_play_mode(ui.PlayMode.JOIN_MP)
		root.get_node("MatchSession").room_info_received.emit({
			"found": true,
			"code": "K9X4M2",
			"host_name": "HostPlayer",
			"player_count": 1,
			"max_players": 4,
			"metadata": {"cefr": "B1", "topic": "Technology", "session_length": 10, "timer_seconds": 20},
		})
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "JoinRoomView")
		ui.advanced_server_btn.button_pressed = true
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "JoinRoomAdvancedView")
		ui.advanced_server_btn.button_pressed = false
		ui.set_play_mode(ui.PlayMode.SOLO)
		await process_frame

		# Open & verify SettingsPanel bounds & focus (including Android Play Games + Large Text Mode)
		var fake_pgs := FakePlayGamesAdapter.new()
		platform.gpgs.use_adapter(fake_pgs)
		ui.settings_btn.pressed.emit()
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "SettingsPanel")
		platform.profile.update_settings({"large_text": true})
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "SettingsPanelLarge")
		platform.profile.update_settings({"large_text": false})
		ui.settings_panel.close_btn.pressed.emit()
		platform.gpgs.reset_default_adapter()
		await process_frame

		# Open & verify WordBookPanel bounds & focus across default, Word Forge & Collocations cards
		ui.word_book_btn.pressed.emit()
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "WordBookPanel")
		ui.word_book_panel.select_game_filter("word_formation")
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "WordBookWordForge")
		ui.word_book_panel.select_game_filter("collocations")
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "WordBookCollocations")
		ui.word_book_panel.close_btn.pressed.emit()
		await process_frame

		# Open & verify DRY 1-page HowToPlayPanel for Word Anagram and Word Forge
		ui.setup_help_btn.pressed.emit()
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "HowToPlayAnagram")
		ui.how_to_play_panel.close_btn.pressed.emit()
		await process_frame
		ui.select_game("word_formation")
		await process_frame
		ui.setup_help_btn.pressed.emit()
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "HowToPlayWordForge")
		ui.how_to_play_panel.close_btn.pressed.emit()
		await process_frame
		ui.select_game("anagram")
		await process_frame

		# Switch to GameView (mid-round and merged CluePanel post-round feedback)
		ui.start_session()
		await process_frame
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "GameView")
		ui.skip_round()
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "GameViewFeedback")

		# Switch to Word Forge hub mode & check active round + feedback bounds
		ui.select_game("word_formation")
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "WordForgeSetup")
		ui.start_session()
		await process_frame
		if ui.get_active_board() is WordForgeBoard:
			(ui.get_active_board() as WordForgeBoard).apply_hint_tier(2)
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "WordForgeView")
		ui.skip_round()
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "WordForgeFeedback")

		# Verify Math Forge, Pattern Spark, SparkGrid 4x4, Collocations, WordStack Arena, and Family Medley across Setup, Board, Feedback, and 1-page Guides
		for gid: String in ["math_forge", "pattern_spark", "grid_hunt", "collocations", "wordstack", "family_medley"]:
			ui.back_to_hub_btn.pressed.emit()
			ui.select_game(gid)
			await process_frame
			failed += _check_viewport_ui(vp, ui, size, "%sSetup" % gid)
			ui.setup_help_btn.pressed.emit()
			await process_frame
			failed += _check_viewport_ui(vp, ui, size, "%sGuide" % gid)
			ui.how_to_play_panel.close_btn.pressed.emit()
			await process_frame
			ui.start_session()
			await process_frame
			if ui.get_active_board() is PatternSparkBoard:
				var pboard := ui.get_active_board() as PatternSparkBoard
				pboard.skip_watch_phase_for_test()
				await process_frame
			if gid == "wordstack" and ui.get_active_board() is WordStackBoard:
				var wboard := ui.get_active_board() as WordStackBoard
				await process_frame
				var rects := wboard.get_layout_rects()
				wboard.banner_requested.emit("⚠️ Bot Sam sent +1 Garbage!")
				await process_frame
				var rects_banner := wboard.get_layout_rects()
				if not ui.status_banner_slot.visible or not ui.status_banner_label.visible:
					failed += 1
					push_error("[wordstackView] Top notification banner not visible at %s" % size)
				if ui.status_banner_slot.get_global_rect().position.y < ui.timer_hbox.get_global_rect().end.y - 1.0 or ui.status_banner_slot.get_global_rect().end.y > ui.mini_game_mount.get_global_rect().position.y + 1.0:
					failed += 1
					push_error("[wordstackView] StatusBannerSlot out of top band order at %s" % size)
				if absf((rects["well"] as Rect2).position.y - (rects_banner["well"] as Rect2).position.y) > 1.0 or absf((rects["deck"] as Rect2).position.y - (rects_banner["deck"] as Rect2).position.y) > 1.0:
					failed += 1
					push_error("[wordstackView] Top notification shifted well/deck at %s" % size)
				var ws_vbar: VScrollBar = (ui.scroll_wrap as ScrollContainer).get_v_scroll_bar()
				if ws_vbar != null and ws_vbar.max_value > ws_vbar.page + 2.0:
					failed += 1
					push_error("[wordstackView] needs vertical scrolling at %s (max=%.1f > page=%.1f)" % [size, ws_vbar.max_value, ws_vbar.page])
				var l_rect := rects["left"] as Rect2
				var r_rect := rects["right"] as Rect2
				var st_rect := rects["status"] as Rect2
				var w_rect := rects["well"] as Rect2
				var c_rect := rects["clue"] as Rect2
				var d_rect := rects["deck"] as Rect2
				var sk_rect := rects["skip"] as Rect2
				if is_portrait:
					if not bool(rects["vertical"]):
						failed += 1
						push_error("[wordstackView] Must stack vertically on mobile portrait %s" % size)
					if st_rect.end.y > w_rect.position.y + 1.0 or w_rect.end.y > c_rect.position.y + 1.0 or c_rect.end.y > d_rect.position.y + 1.0 or d_rect.end.y > sk_rect.position.y + 1.0:
						failed += 1
						push_error("[wordstackView] Portrait vertical order broken at %s" % size)
				else:
					if bool(rects["vertical"]):
						failed += 1
						push_error("[wordstackView] Must use 2-column layout on landscape %s" % size)
					if l_rect.end.x >= r_rect.position.x + 1.0 or absf(l_rect.size.x - r_rect.size.x) > 12.0:
						failed += 1
						push_error("[wordstackView] Columns must be 50/50 side-by-side at %s (left=%s right=%s)" % [size, l_rect, r_rect])
					if w_rect.size.x < float(size.x) * 0.42:
						failed += 1
						push_error("[wordstackView] Left well too narrow at %s: %s" % [size, w_rect])
					if size == Vector2i(1280, 720) and w_rect.size.y < 360.0:
						failed += 1
						push_error("[wordstackView] Left well too short at %s: %s" % [size, w_rect])
					if size == Vector2i(1280, 720):
						vp.size = Vector2i(540, 960)
						await process_frame
						if not wboard.is_vertical_layout():
							failed += 1
							push_error("[wordstackView] Live resize to portrait did not switch to vertical stack")
						vp.size = size
						await process_frame
						if wboard.is_vertical_layout():
							failed += 1
							push_error("[wordstackView] Live resize back to landscape did not restore 2 columns")
			failed += _check_viewport_ui(vp, ui, size, "%sView" % gid)
			if gid == "collocations" and ui.get_active_board() is CollocationsBoard:
				ui.get_remediation_overlay().show_single_remediation(ui.get_current_entry(), "wrong", 3.0)
				await process_frame
				failed += _check_viewport_ui(vp, ui, size, "CollocationsRemediation")
				ui.get_remediation_overlay().hide()
				await process_frame
			ui.skip_round()
			await process_frame
			if gid == "wordstack" and (ui.status_banner_label.visible or ui.status_banner_slot.visible):
				failed += 1
				push_error("[wordstackFeedback] Stale status banner stayed visible on FeedbackSide at %s" % size)
			failed += _check_viewport_ui(vp, ui, size, "%sFeedback" % gid)

		# Verify SummaryView with mixed solved/unsolved session words
		var sample_hist: Array[Dictionary] = [
			{"word": "RESILIENT", "definition": "Able to recover quickly from difficulties.", "cefr": "B2", "solved": false, "points": 0, "winner_name": ""},
			{"word": "APPLE", "definition": "A crisp sweet fruit.", "cefr": "A1", "solved": true, "points": 90, "winner_name": ""},
		]
		ui.show_summary({"history": sample_hist, "commit_profile": false, "solved_count": 1, "played_count": 2})
		await process_frame
		failed += _check_viewport_ui(vp, ui, size, "SummaryView")

		root.get_node("MatchSession").call("leave_room")
		vp.queue_free()
		await process_frame

	platform.call("set_touch_override", -1)
	platform.call("set_simulated_safe_area", {})
	await process_frame
	await process_frame
	if int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) > 0:
		failed += 1
		push_error("UI Layout leaked orphan nodes: %d" % int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	print("UI Layout Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func _check_viewport_ui(vp: SubViewport, ui: Control, size: Vector2i, stage: String) -> int:
	var errors := 0
	var screen := Rect2(Vector2.ZERO, Vector2(size))

	for node: Node in ui.find_children("*", "Control", true, false):
		var c := node as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var rect := c.get_global_rect()
		if _has_scroll_ancestor(c):
			if rect.position.x < -1.0 or rect.end.x > float(size.x) + 1.0:
				errors += 1
				push_error("[%s] %s overflows horizontally at %s: %s" % [stage, ui.get_path_to(c), size, rect])
		else:
			if not screen.encloses(rect):
				errors += 1
				push_error("[%s] %s off-screen at %s: %s" % [stage, ui.get_path_to(c), size, rect])

	if stage in ["HubView", "SetupView", "SettingsPanel", "WordBookPanel", "HowToPlayAnagram", "HowToPlayWordForge"] and vp.gui_get_focus_owner() == null:
		errors += 1
		push_error("[%s] nothing has focus at %s" % [stage, size])
	return errors


func _has_scroll_ancestor(node: Node) -> bool:
	var cur := node.get_parent()
	while cur != null:
		if cur is ScrollContainer:
			return true
		cur = cur.get_parent()
	return false
