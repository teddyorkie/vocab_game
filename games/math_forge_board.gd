class_name MathForgeBoard
extends ArcadeBoardBase
## Touch-first expression builder board for Math Forge (Countdown & 24).

const OP_CHIPS: Array[Dictionary] = [
	{"token": "+", "label": "+", "palette": 0},
	{"token": "-", "label": "−", "palette": 0},
	{"token": "*", "label": "×", "palette": 1},
	{"token": "/", "label": "÷", "palette": 1},
	{"token": "(", "label": "(", "palette": 2},
	{"token": ")", "label": ")", "palette": 2},
]

var _target := 24
var _tokens: Array[Dictionary] = []  # {"text": String, "tile_idx": int}
var _num_tiles: Array[Dictionary] = []  # {"val": int, "used": bool, "btn": Button}
var _op_btns: Array[Button] = []

var _target_lbl: Label
var _expr_panel: PanelContainer
var _expr_lbl: Label
var _preview_lbl: Label
var _num_flow: HFlowContainer
var _op_flow: HFlowContainer


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	var tgt_strip := make_pill_strip("TARGET: 24", 54, Color(1.0, 0.84, 0.28))
	_target_lbl = tgt_strip["label"] as Label
	_target_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	_target_lbl.add_theme_font_size_override("font_size", 28)
	add_child(tgt_strip["panel"] as PanelContainer)

	var expr_strip := make_pill_strip("Tap numbers & operators below", 58, Color(0.42, 0.82, 1.0))
	_expr_panel = expr_strip["panel"] as PanelContainer
	_expr_lbl = expr_strip["label"] as Label
	_expr_lbl.add_theme_font_size_override("font_size", 24)
	add_child(_expr_panel)

	_preview_lbl = Label.new()
	_preview_lbl.text = "Result: —"
	_preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_lbl.custom_minimum_size = Vector2(180, 0)
	_preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
	add_child(_preview_lbl)

	_num_flow = make_centered_flow(10, 8)
	add_child(_num_flow)

	_op_flow = make_centered_flow(8, 8)
	add_child(_op_flow)


func _on_setup_round() -> void:
	_tokens.clear()
	_num_tiles.clear()
	_op_btns.clear()
	for c: Node in _num_flow.get_children():
		c.queue_free()
	for c: Node in _op_flow.get_children():
		c.queue_free()

	_target = int(_entry.get("target", 24))
	var min_tiles := int(_entry.get("min_tiles", 2))
	var boss_note := "  (Use ≥%d tiles)" % min_tiles if _is_boss else ""
	_target_lbl.text = "TARGET: %d%s" % [_target, boss_note]

	var raw_nums: Variant = _entry.get("numbers", [])
	var nums: Array = raw_nums if raw_nums is Array else []
	for i: int in range(nums.size()):
		var v := int(nums[i])
		var btn := make_chunky_tile(str(v), i, Vector2(maxf(62.0, _tile_size.x), maxf(58.0, _tile_size.y)), _tile_font_size)
		btn.pressed.connect(_on_number_tile_pressed.bind(i))
		_num_flow.add_child(btn)
		_num_tiles.append({"val": v, "used": false, "btn": btn})

	for chip: Dictionary in OP_CHIPS:
		var obtn := make_chunky_tile(str(chip["label"]), int(chip["palette"]), Vector2(54, 52), maxi(22, _tile_font_size - 2))
		obtn.pressed.connect(_on_op_pressed.bind(str(chip["token"]), str(chip["label"])))
		_op_flow.add_child(obtn)
		_op_btns.append(obtn)

	if bool(_entry.get("allow_square", false)):
		var sq_btn := make_chunky_tile("x²", 3, Vector2(58, 52), maxi(20, _tile_font_size - 4))
		sq_btn.pressed.connect(_on_op_pressed.bind("^2", "^2"))
		_op_flow.add_child(sq_btn)
		_op_btns.append(sq_btn)

	var undo_btn := make_chunky_tile("⌫", 3, Vector2(58, 52), maxi(22, _tile_font_size - 2), GameUITheme.make_skip_button_style())
	undo_btn.pressed.connect(_on_undo_pressed)
	_op_flow.add_child(undo_btn)
	_op_btns.append(undo_btn)

	_refresh_expression_ui()


func _on_number_tile_pressed(idx: int) -> void:
	if _round_finished or idx < 0 or idx >= _num_tiles.size():
		return
	var tile: Dictionary = _num_tiles[idx]
	if bool(tile["used"]):
		return
	if not _tokens.is_empty() and int(_tokens[_tokens.size() - 1]["tile_idx"]) >= 0:
		banner_requested.emit("Tap an operator (+ − × ÷) between numbers!")
		return
	tile["used"] = true
	var btn := tile["btn"] as Button
	btn.disabled = true
	btn.modulate = Color(1.0, 1.0, 1.0, 0.25)
	_tokens.append({"text": str(tile["val"]), "display": str(tile["val"]), "tile_idx": idx})
	sfx_requested.emit(&"tap", 0.05)
	_refresh_expression_ui()


func _on_op_pressed(token: String, display_tok: String) -> void:
	if _round_finished:
		return
	_tokens.append({"text": token, "display": display_tok, "tile_idx": -1})
	sfx_requested.emit(&"tap", 0.03)
	_refresh_expression_ui()


func _on_undo_pressed() -> void:
	if _round_finished or _tokens.is_empty():
		return
	var last: Dictionary = _tokens.pop_back()
	var tidx := int(last["tile_idx"])
	if tidx >= 0 and tidx < _num_tiles.size():
		_num_tiles[tidx]["used"] = false
		var btn := _num_tiles[tidx]["btn"] as Button
		btn.disabled = false
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
	sfx_requested.emit(&"undo", 0.04)
	_refresh_expression_ui()


func clear_input() -> void:
	_tokens.clear()
	for tile: Dictionary in _num_tiles:
		tile["used"] = false
		var btn := tile["btn"] as Button
		btn.disabled = false
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_refresh_expression_ui()


func get_submission_payload() -> String:
	var parts: PackedStringArray = []
	for tok: Dictionary in _tokens:
		parts.append(str(tok["text"]))
	return " ".join(parts)


func _get_display_expression() -> String:
	var parts: PackedStringArray = []
	for tok: Dictionary in _tokens:
		parts.append(str(tok["display"]))
	return " ".join(parts)


func _refresh_expression_ui() -> void:
	if _tokens.is_empty():
		_expr_lbl.text = "Tap numbers & operators below"
		_preview_lbl.text = "Result: —"
		return
	_expr_lbl.text = _get_display_expression()
	var expr := get_submission_payload()
	var raw_nums: Variant = _entry.get("numbers", [])
	var nums: Array = raw_nums if raw_nums is Array else []
	var res := MathForgeLogic.evaluate_expression(expr, nums, bool(_entry.get("allow_square", false)))
	if bool(res["ok"]):
		var v := int(res["value"])
		var used_n := int(res["used_count"])
		var min_tiles := int(_entry.get("min_tiles", 1))
		if v == _target and used_n >= min_tiles:
			_preview_lbl.text = "= %d  ✔ Ready to Check!" % v
		elif v == _target and used_n < min_tiles:
			_preview_lbl.text = "= %d  (Need ≥%d tiles!)" % [v, min_tiles]
		else:
			_preview_lbl.text = "= %d  (Diff: %d)" % [v, absi(v - _target)]
		if used_n >= min_tiles:
			best_attempt_updated.emit(expr)
	else:
		_preview_lbl.text = "= ..."


func _on_trigger_solo_hint() -> void:
	var msg := MathForgeLogic.get_first_step_hint(_entry)
	banner_requested.emit(msg)
	spawn_pulse_ring(_expr_panel)


func _on_apply_responsive_scale() -> void:
	for tile: Dictionary in _num_tiles:
		var btn := tile["btn"] as Button
		if is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(maxf(62.0, _tile_size.x), maxf(58.0, _tile_size.y))
			btn.add_theme_font_size_override("font_size", _tile_font_size)
	for obtn: Button in _op_btns:
		if is_instance_valid(obtn):
			obtn.add_theme_font_size_override("font_size", maxi(20, _tile_font_size - 2))
