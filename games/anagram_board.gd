class_name AnagramBoard
extends ArcadeBoardBase
## Touch and keyboard letter-tile board for Word Anagram with hint reveal ring.

var _hint_row: HBoxContainer
var _hint_prefix_label: Label
var _hint_letters_flow: HFlowContainer
var _answer_slots_flow: HFlowContainer
var _tile_bank_frame: MarginContainer
var _tile_bank_flow: HFlowContainer

var _tile_styles: Array[StyleBoxFlat] = []
var _tile_hover_styles: Array[StyleBoxFlat] = []
var _slot_style: StyleBoxFlat
var _slot_hover_style: StyleBoxFlat

var _target_word := ""
var _hint_anim_shown := false
var _hint_letter_cells: Array[Control] = []
var _slots: Array[Dictionary] = []
var _tiles: Array[Dictionary] = []


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	for i: int in range(GameUITheme.TILE_PALETTE.size()):
		_tile_styles.append(GameUITheme.make_letter_tile_style(i))
		_tile_hover_styles.append(GameUITheme.make_letter_tile_hover_style(i))
	_slot_style = GameUITheme.make_answer_slot_style()
	_slot_hover_style = GameUITheme.make_answer_slot_hover_style()

	_hint_row = HBoxContainer.new()
	_hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_hint_row.add_theme_constant_override("separation", 10)
	_hint_row.visible = false
	add_child(_hint_row)

	_hint_prefix_label = Label.new()
	_hint_prefix_label.text = "Hint:"
	_hint_prefix_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	_hint_prefix_label.add_theme_font_size_override("font_size", 22)
	_hint_row.add_child(_hint_prefix_label)

	_hint_letters_flow = make_centered_flow(6, 6)
	_hint_row.add_child(_hint_letters_flow)

	_answer_slots_flow = make_centered_flow(8, 8)
	add_child(_answer_slots_flow)

	_tile_bank_frame = DottedFrame.new()
	_tile_bank_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_tile_bank_frame)

	_tile_bank_flow = make_centered_flow(8, 8)
	_tile_bank_frame.add_child(_tile_bank_flow)


func _on_setup_round() -> void:
	_target_word = str(_entry.get("word", "")).to_upper()
	_hint_anim_shown = false
	_hint_row.visible = false

	var raw_scrambled: Variant = _entry.get("scrambled", [])
	var scrambled: Array = raw_scrambled if raw_scrambled is Array else []
	if scrambled.is_empty() and not _target_word.is_empty():
		scrambled = build_scrambled_letters(_target_word, _entry.get("distractors", []), _is_boss)

	for child: Node in _hint_letters_flow.get_children():
		child.queue_free()
	for child: Node in _answer_slots_flow.get_children():
		child.queue_free()
	for child: Node in _tile_bank_flow.get_children():
		child.queue_free()
	_hint_letter_cells.clear()
	_slots.clear()
	_tiles.clear()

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
		_hint_letters_flow.add_child(cell)
		_hint_letter_cells.append(cell)

		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = _tile_size
		slot_btn.text = "_"
		slot_btn.add_theme_font_size_override("font_size", _tile_font_size)
		slot_btn.add_theme_stylebox_override("normal", _slot_style)
		slot_btn.add_theme_stylebox_override("hover", _slot_hover_style)
		slot_btn.pressed.connect(click_slot.bind(i))
		_answer_slots_flow.add_child(slot_btn)
		_slots.append({"letter": "", "tile_idx": -1, "btn": slot_btn})

	for j: int in range(scrambled.size()):
		var letter := str(scrambled[j]).to_upper()
		var tile_btn := Button.new()
		tile_btn.custom_minimum_size = _tile_size
		tile_btn.text = letter
		var style_idx := posmod(j, _tile_styles.size())
		tile_btn.add_theme_font_size_override("font_size", _tile_font_size)
		tile_btn.add_theme_stylebox_override("normal", _tile_styles[style_idx])
		tile_btn.add_theme_stylebox_override("hover", _tile_hover_styles[style_idx])
		tile_btn.pressed.connect(click_tile.bind(j))
		_tile_bank_flow.add_child(tile_btn)
		_tiles.append({"letter": letter, "used": false, "btn": tile_btn})


func focus_initial_control() -> void:
	if _round_finished or _tiles.is_empty():
		return
	for t: Dictionary in _tiles:
		if not bool(t["used"]):
			var btn := t["btn"] as Button
			if is_instance_valid(btn) and btn.is_visible_in_tree():
				btn.grab_focus()
			return


func clear_input() -> void:
	if _round_finished:
		return
	for i: int in range(_slots.size()):
		_release_slot(i)


func can_use_solo_hint() -> bool:
	return not _round_finished


func handle_key_input(key_ev: InputEventKey) -> bool:
	if _round_finished or key_ev.ctrl_pressed or key_ev.alt_pressed or key_ev.meta_pressed:
		return false
	var kc := key_ev.keycode
	if kc == KEY_BACKSPACE or kc == KEY_DELETE:
		_clear_tile_focus()
		if _remove_last_filled_slot():
			sfx_requested.emit(&"undo", 0.04)
		return true
	var uc := key_ev.unicode
	if (uc >= 65 and uc <= 90) or (uc >= 97 and uc <= 122):
		_clear_tile_focus()
		var ch := String.chr(uc).to_upper()
		var t_idx := find_unused_tile_for(ch)
		if t_idx != -1:
			click_tile(t_idx)
		return true
	return false


func get_submission_payload() -> String:
	var out := ""
	for slot: Dictionary in _slots:
		out += str(slot["letter"])
	return out


func on_server_event(event: Dictionary) -> void:
	var kind := str(event.get("kind", ""))
	if kind == "auto_assist" or kind == "manual_hint" or kind == "reveal_letter":
		var slot_idx := int(event.get("slot_index", -1))
		var is_manual := (kind == "manual_hint")
		var anim := bool(event.get("animate", true if is_manual else not _hint_anim_shown))
		_hint_anim_shown = true
		_reveal_letter_at(slot_idx, anim)


func _on_apply_responsive_scale() -> void:
	if is_instance_valid(_hint_prefix_label):
		_hint_prefix_label.add_theme_font_size_override("font_size", maxi(18, _tile_font_size - 4))
	for s: Dictionary in _slots:
		var sbtn := s["btn"] as Button
		if is_instance_valid(sbtn):
			sbtn.custom_minimum_size = _tile_size
			sbtn.add_theme_font_size_override("font_size", _tile_font_size)
	for t: Dictionary in _tiles:
		var tbtn := t["btn"] as Button
		if is_instance_valid(tbtn):
			tbtn.custom_minimum_size = _tile_size
			tbtn.add_theme_font_size_override("font_size", _tile_font_size)


func click_tile(tile_idx: int) -> void:
	if _round_finished or tile_idx < 0 or tile_idx >= _tiles.size():
		return
	var tile: Dictionary = _tiles[tile_idx]
	if bool(tile["used"]):
		return
	var open_idx := _find_first_empty_slot()
	if open_idx == -1:
		return
	sfx_requested.emit(&"tap", 0.06)
	_assign_tile_to_slot(tile_idx, open_idx)


func click_slot(slot_idx: int) -> void:
	if _round_finished or slot_idx < 0 or slot_idx >= _slots.size():
		return
	var slot: Dictionary = _slots[slot_idx]
	if str(slot["letter"]).is_empty():
		return
	sfx_requested.emit(&"undo", 0.04)
	_release_slot(slot_idx)


func find_unused_tile_for(letter: String) -> int:
	for i: int in range(_tiles.size()):
		if not bool(_tiles[i]["used"]) and str(_tiles[i]["letter"]) == letter:
			return i
	return -1


func get_tile_count() -> int:
	return _tiles.size()


func get_slot_count() -> int:
	return _slots.size()


func get_tile_state(idx: int) -> Dictionary:
	if idx < 0 or idx >= _tiles.size():
		return {}
	return _tiles[idx]


func get_slot_letter(idx: int) -> String:
	if idx < 0 or idx >= _slots.size():
		return ""
	return str(_slots[idx]["letter"])


func get_hint_row_visible() -> bool:
	return _hint_row.visible


func get_hint_ring_count() -> int:
	var rings := 0
	for cell: Control in _hint_letter_cells:
		for child: Node in cell.get_children():
			if child.name != "Letter" and not child.is_queued_for_deletion():
				rings += 1
	return rings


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
	(slot["btn"] as Button).text = str(tile["letter"])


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
	if slot_idx < 0 or slot_idx >= _hint_letter_cells.size():
		return
	_hint_row.visible = true
	var cell: Control = _hint_letter_cells[slot_idx]
	var lbl := cell.get_node_or_null("Letter") as Label
	if lbl != null:
		lbl.text = _target_word.substr(slot_idx, 1)
	if animate:
		spawn_pulse_ring(cell)


func _clear_tile_focus() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var owner_ctrl := vp.gui_get_focus_owner()
	if owner_ctrl != null and owner_ctrl.get_parent() == _tile_bank_flow:
		owner_ctrl.release_focus()


func _remove_last_filled_slot() -> bool:
	for i: int in range(_slots.size() - 1, -1, -1):
		if not str(_slots[i]["letter"]).is_empty():
			_release_slot(i)
			return true
	return false


static func build_scrambled_letters(word: String, distractors_raw: Variant, is_boss: bool) -> Array[String]:
	var letters: Array[String] = []
	var upper := word.to_upper()
	for i: int in range(upper.length()):
		letters.append(upper.substr(i, 1))
	if is_boss and distractors_raw is Array:
		var distractors := distractors_raw as Array
		var extra_cap := mini(3, distractors.size())
		for i: int in range(extra_cap):
			letters.append(str(distractors[i]).to_upper())
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i: int in range(letters.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap_val: String = letters[i]
		letters[i] = letters[j]
		letters[j] = swap_val
	if letters.size() > 1:
		var joined := "".join(letters)
		if joined == upper:
			var tmp: String = letters[0]
			letters[0] = letters[letters.size() - 1]
			letters[letters.size() - 1] = tmp
	return letters


static func pick_next_reveal_index(mode: String, revealed: Array[bool], semi_cursor: int) -> Dictionary:
	var candidates: Array[int] = []
	for i: int in range(revealed.size()):
		if not revealed[i]:
			candidates.append(i)
	if candidates.is_empty():
		return {"index": -1, "next_cursor": -1}

	if mode == "semi_order":
		if semi_cursor >= 0 and semi_cursor < revealed.size() and not revealed[semi_cursor]:
			return {"index": semi_cursor, "next_cursor": semi_cursor + 1}
		var pick: int = candidates[randi() % candidates.size()]
		return {"index": pick, "next_cursor": pick + 1}

	var rand_pick: int = candidates[randi() % candidates.size()]
	return {"index": rand_pick, "next_cursor": -1}
