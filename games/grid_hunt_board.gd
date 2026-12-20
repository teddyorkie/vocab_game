class_name GridHuntBoard
extends ArcadeBoardBase
## Touch-first 4x4 Boggle sprint board with live multi-claim lockout feed.

var _trail_panel: PanelContainer
var _trail_lbl: Label
var _undo_btn: Button
var _grid_box: GridContainer
var _feed_lbl: Label

var _cell_btns: Array[Button] = []
var _grid_letters: Array[String] = []
var _path: Array[int] = []
var _bonus_idx := -1
var _claimed_feed: Array[String] = []


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	var top_row := HBoxContainer.new()
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_theme_constant_override("separation", 8)
	add_child(top_row)

	var trail_strip := make_pill_strip("Tap connected letters (3+)", 54, Color(0.42, 0.82, 1.0))
	_trail_panel = trail_strip["panel"] as PanelContainer
	_trail_lbl = trail_strip["label"] as Label
	_trail_lbl.add_theme_font_size_override("font_size", 24)
	top_row.add_child(_trail_panel)

	_undo_btn = make_chunky_tile("⌫", 3, Vector2(54, 54), 22, GameUITheme.make_skip_button_style())
	_undo_btn.pressed.connect(_on_undo_pressed)
	top_row.add_child(_undo_btn)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(center)

	_grid_box = GridContainer.new()
	_grid_box.columns = 4
	_grid_box.add_theme_constant_override("h_separation", 8)
	_grid_box.add_theme_constant_override("v_separation", 8)
	center.add_child(_grid_box)

	_feed_lbl = Label.new()
	_feed_lbl.text = "Claimed this sprint: None yet"
	_feed_lbl.custom_minimum_size = Vector2(180, 0)
	_feed_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feed_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feed_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	add_child(_feed_lbl)


func _on_setup_round() -> void:
	_path.clear()
	_cell_btns.clear()
	_grid_letters.clear()
	_claimed_feed.clear()
	for c: Node in _grid_box.get_children():
		c.queue_free()

	var raw_grid: Variant = _entry.get("grid", [])
	if raw_grid is Array:
		for ch: Variant in (raw_grid as Array):
			_grid_letters.append(str(ch).to_upper())
	while _grid_letters.size() < 16:
		_grid_letters.append("E")

	_bonus_idx = int(_entry.get("bonus_idx", -1))
	for i: int in range(16):
		var letter := _grid_letters[i]
		var is_gold := (i == _bonus_idx)
		var label_txt := "%s★" % letter if is_gold else letter
		var norm_sb := GameUITheme.make_answer_slot_style() if is_gold else GameUITheme.make_letter_tile_style(i % 4)
		var hov_sb := GameUITheme.make_answer_slot_hover_style() if is_gold else GameUITheme.make_letter_tile_hover_style(i % 4)
		var btn := make_chunky_tile(label_txt, i % 4, Vector2(64, 60), 24, norm_sb, hov_sb)
		btn.pressed.connect(_on_cell_pressed.bind(i))
		_grid_box.add_child(btn)
		_cell_btns.append(btn)

	_refresh_grid_visuals()


func _on_cell_pressed(idx: int) -> void:
	if _round_finished or idx < 0 or idx >= 16:
		return
	if not _path.is_empty() and _path[_path.size() - 1] == idx:
		_path.pop_back()
		sfx_requested.emit(&"undo", 0.04)
		_refresh_grid_visuals()
		return
	if _path.has(idx):
		banner_requested.emit("Tile already in path! Tap the last tile to step back.")
		return
	if not _path.is_empty() and not GridHuntLogic.is_adjacent(_path[_path.size() - 1], idx):
		# Start a clean new word at the tapped cell
		_path = [idx]
	else:
		_path.append(idx)
	sfx_requested.emit(&"tap", 0.05)
	_refresh_grid_visuals()


func _on_undo_pressed() -> void:
	if _round_finished or _path.is_empty():
		return
	_path.pop_back()
	sfx_requested.emit(&"undo", 0.04)
	_refresh_grid_visuals()


func clear_input() -> void:
	_path.clear()
	_refresh_grid_visuals()


func handle_key_input(key_ev: InputEventKey) -> bool:
	if _round_finished or key_ev.ctrl_pressed or key_ev.alt_pressed or key_ev.meta_pressed:
		return false
	var kc := key_ev.keycode
	if kc == KEY_BACKSPACE or kc == KEY_DELETE:
		_on_undo_pressed()
		return true
	if kc == KEY_ENTER or kc == KEY_KP_ENTER:
		return false
	if kc >= KEY_A and kc <= KEY_Z:
		var ch := char(int(kc) - int(KEY_A) + 65)
		_handle_letter_key(ch)
		return true
	return false


func _current_path_word() -> String:
	var w := ""
	for idx: int in _path:
		w += _grid_letters[idx]
	return w


func _handle_letter_key(ch: String) -> void:
	var target_word := _current_path_word() + ch
	var matched := _find_best_path(target_word)
	if not matched.is_empty():
		_path = matched
		sfx_requested.emit(&"tap", 0.05)
		_refresh_grid_visuals()
		return
	if _path.is_empty():
		banner_requested.emit("No '%s' tile on this board!" % ch)
	else:
		banner_requested.emit("No adjacent '%s' tile from %s!" % [ch, _current_path_word()])
	sfx_requested.emit(&"wrong", 0.03)


func _find_best_path(target_word: String) -> Array[int]:
	if target_word.is_empty():
		return []
	var best_path: Array[int] = []
	var best_score := -1
	var first_ch := target_word.substr(0, 1)
	for start_idx: int in range(16):
		if _grid_letters[start_idx] != first_ch:
			continue
		var cur: Array[int] = [start_idx]
		var res := _dfs_match_path(target_word, 1, cur, best_path, best_score)
		if int(res["score"]) > best_score:
			best_score = int(res["score"])
			best_path = res["path"] as Array[int]
	return best_path


func _dfs_match_path(target_word: String, depth: int, cur: Array[int], best_path: Array[int], best_score: int) -> Dictionary:
	if depth >= target_word.length():
		var sc := 0
		if GridHuntLogic.path_hits_bonus(cur, _bonus_idx):
			sc += 100
		if not _path.is_empty() and cur.size() >= _path.size():
			var same_prefix := true
			for k: int in range(_path.size()):
				if cur[k] != _path[k]:
					same_prefix = false
					break
			if same_prefix:
				sc += 10
		if sc > best_score:
			return {"score": sc, "path": cur.duplicate()}
		return {"score": best_score, "path": best_path}

	var want_ch := target_word.substr(depth, 1)
	var last_cell := cur[cur.size() - 1]
	var out_best := best_path
	var out_score := best_score
	for nxt: int in range(16):
		if _grid_letters[nxt] != want_ch or cur.has(nxt) or not GridHuntLogic.is_adjacent(last_cell, nxt):
			continue
		cur.append(nxt)
		var sub := _dfs_match_path(target_word, depth + 1, cur, out_best, out_score)
		if int(sub["score"]) > out_score:
			out_score = int(sub["score"])
			out_best = sub["path"] as Array[int]
		cur.pop_back()
	return {"score": out_score, "path": out_best}


func get_submission_payload() -> String:
	return GridHuntLogic.path_to_csv(_path)


func record_claimed_word(word: String, owner_name: String, points: int) -> void:
	_claimed_feed.insert(0, "%s: %s (+%d)" % [owner_name, word.to_upper(), points])
	if _claimed_feed.size() > 6:
		_claimed_feed.resize(6)
	_feed_lbl.text = "Claimed: " + "  •  ".join(_claimed_feed)


func on_server_event(event: Dictionary) -> void:
	if str(event.get("kind", "")) == "grid_claim":
		record_claimed_word(str(event.get("word", "")), str(event.get("owner_name", "Player")), int(event.get("points", 0)))


func _refresh_grid_visuals() -> void:
	var word := ""
	for idx: int in _path:
		word += _grid_letters[idx]

	if word.is_empty():
		_trail_lbl.text = "Tap connected letters (3+)"
	elif word.length() < 3:
		_trail_lbl.text = "%s  (need %d more)" % [word, 3 - word.length()]
	else:
		var hit_bonus := GridHuntLogic.path_hits_bonus(_path, _bonus_idx)
		var est := GridHuntLogic.score_word(word.length(), hit_bonus)
		var dict_ok := GridHuntLogic.has_word(word)
		var tag := "+%d%s" % [est, " (2×!)" if hit_bonus else ""]
		_trail_lbl.text = "%s  (%s%s)" % [word, tag, "" if dict_ok else " • ?"]

	var last_idx := _path[_path.size() - 1] if not _path.is_empty() else -1
	for i: int in range(_cell_btns.size()):
		var btn := _cell_btns[i]
		if _path.has(i):
			btn.modulate = Color(1.0, 0.92, 0.45, 1.0)
			btn.scale = Vector2(1.05, 1.05)
		elif last_idx != -1 and GridHuntLogic.is_adjacent(last_idx, i):
			btn.modulate = Color(0.86, 1.0, 0.90, 1.0)
			btn.scale = Vector2(1.0, 1.0)
		elif last_idx != -1:
			btn.modulate = Color(0.75, 0.80, 0.90, 0.65)
			btn.scale = Vector2(1.0, 1.0)
		else:
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
			btn.scale = Vector2(1.0, 1.0)


func _on_apply_responsive_scale() -> void:
	for btn: Button in _cell_btns:
		if is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(clampf(_tile_size.x, 58.0, 74.0), clampf(_tile_size.y - 4.0, 54.0, 70.0))
			btn.add_theme_font_size_override("font_size", clampi(_tile_font_size - 2, 22, 32))
