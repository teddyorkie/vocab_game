class_name WordStackBoard
extends ArcadeBoardBase
## Interactive WordStack Arena board: 8-row falling well, 6-word Smart Word Bank,
## tap-only Word Forge & Anagram Power Blocks (0.5× Slow-Mo), 1.5s drop-freeze lockout,
## leader-targeted pending-garbage batching, Rival Mini-Wells, and Solo AI / Survival.

const STACK_SEP_PX := 3.0
const STACK_BOTTOM_PAD_PX := 4.0
const DEFAULT_WELL_HEIGHT_PX := 320.0

var _arena_split: BoxContainer
var _left_col: VBoxContainer
var _right_col: VBoxContainer
var _status_strip: VBoxContainer
var _survival_hud: HBoxContainer
var _rivals_box: BoxContainer
var _hearts_lbl: Label
var _speed_lbl: Label
var _pending_panel: PanelContainer
var _pending_lbl: Label
var _pending_bar: ProgressBar
var _well_frame: Panel
var _danger_line: ColorRect
var _slowmo_badge: Label
var _falling_panel: PanelContainer
var _falling_tag: Label
var _falling_prompt: Label
var _stack_box: VBoxContainer
var _clue_panel: PanelContainer
var _clue_badge_lbl: Label
var _next_lbl: Label
var _clue_anchor_lbl: Label
var _wf_sent_lbl: RichTextLabel
var _ana_clue_box: VBoxContainer
var _ana_hint_lbl: Label
var _ana_built_lbl: Label
var _deck_col: VBoxContainer
var _deck_title: Label
var _bank_grid: GridContainer
var _wf_box: VBoxContainer
var _wf_grid: GridContainer
var _ana_box: VBoxContainer
var _ana_flow: HFlowContainer
var _ana_clear_btn: Button
var _skip_btn: Button
var _ko_lbl: Label

var _blocks: Array[Dictionary] = []
var _anchor_index: Dictionary = {}
var _all_targets: Array[String] = []
var _block_cursor := 0
var _active_block: Dictionary = {}
var _next_block: Dictionary = {}
var _block_progress := 0.0
var _base_drop_sec := WordStackLogic.BASE_DROP_SEC
var _elapsed := 0.0
var _is_survival := false
var _mode_id := "ai_normal"
var _hearts := WordStackLogic.SURVIVAL_HEARTS
var _alive := true
var _ko_timer_paused := false
var _lockout_left := 0.0
var _streak := 0
var _pending_garbage := 0
var _pending_warning_elapsed := 0.0
var _stack_rows: Array[Dictionary] = [] # [{kind: "col"|"garbage", label: String}]
var _bank: Array[String] = []
var _bank_ages: Array[int] = []
var _age_tick := 0
var _crossed_slots: Dictionary = {}
var _wf_options: Array[String] = []
var _ana_tiles: Array[String] = []
var _ana_used: Array[bool] = []
var _ana_picked: Array[int] = []
var _wells_remote: Dictionary = {}
var _solo_ai: Dictionary = {}
var _is_solo_mode := true
var _is_compact := false
var _local_peer_id := 1
var _rng := RandomNumberGenerator.new()


func set_session_context(is_solo: bool, local_peer_id: int) -> void:
	_is_solo_mode = is_solo
	_local_peer_id = local_peer_id


func _init() -> void:
	_rng.randomize()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	resized.connect(_refresh_layout)

	_arena_split = BoxContainer.new()
	_arena_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_arena_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena_split.add_theme_constant_override("separation", 12)
	add_child(_arena_split)

	# Left column (50% on desktop): Falling well + Rival / Survival status strip
	_left_col = VBoxContainer.new()
	_left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_col.size_flags_stretch_ratio = 1.0
	_left_col.add_theme_constant_override("separation", 8)
	_arena_split.add_child(_left_col)

	# 8-row falling well
	_well_frame = Panel.new()
	_well_frame.custom_minimum_size = Vector2(240, 320)
	_well_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_well_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_well_frame.clip_contents = true
	_well_frame.add_theme_stylebox_override("panel", GameUITheme._make_box(Color(0.07, 0.14, 0.28), Color(0.38, 0.72, 0.96), 2, 12, 0))
	_well_frame.resized.connect(_on_well_resized)
	_left_col.add_child(_well_frame)

	_danger_line = ColorRect.new()
	_danger_line.color = Color(1.0, 0.34, 0.42, 0.65)
	_danger_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_line.anchor_left = 0.0
	_danger_line.anchor_right = 1.0
	_danger_line.anchor_top = 0.125
	_danger_line.anchor_bottom = 0.125
	_danger_line.offset_bottom = 2.0
	_well_frame.add_child(_danger_line)

	_pending_panel = PanelContainer.new()
	_pending_panel.visible = false
	_pending_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pending_panel.anchor_left = 0.04
	_pending_panel.anchor_right = 0.96
	_pending_panel.anchor_top = 0.0
	_pending_panel.offset_top = 6.0
	_pending_panel.offset_bottom = 34.0
	_pending_panel.add_theme_stylebox_override("panel", GameUITheme._make_box(Color(0.28, 0.08, 0.11, 0.92), Color(1.0, 0.40, 0.44), 1, 8, 4))
	_well_frame.add_child(_pending_panel)

	var pend_hb := HBoxContainer.new()
	pend_hb.add_theme_constant_override("separation", 8)
	_pending_panel.add_child(pend_hb)

	_pending_lbl = Label.new()
	_pending_lbl.text = ""
	_pending_lbl.add_theme_font_size_override("font_size", 13)
	_pending_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.56))
	pend_hb.add_child(_pending_lbl)

	_pending_bar = ProgressBar.new()
	_pending_bar.max_value = WordStackLogic.GARBAGE_MIN_WARNING_SEC
	_pending_bar.value = 0.0
	_pending_bar.show_percentage = false
	_pending_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pending_bar.custom_minimum_size = Vector2(60, 10)
	_pending_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pend_hb.add_child(_pending_bar)

	_slowmo_badge = Label.new()
	_slowmo_badge.text = "SLOW-MO 0.5×"
	_slowmo_badge.visible = false
	_slowmo_badge.position = Vector2(10, 8)
	_slowmo_badge.add_theme_font_size_override("font_size", 13)
	_slowmo_badge.add_theme_color_override("font_color", Color(1.0, 0.88, 0.30))
	_well_frame.add_child(_slowmo_badge)

	_stack_box = VBoxContainer.new()
	_stack_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack_box.anchor_left = 0.03
	_stack_box.anchor_right = 0.97
	_stack_box.anchor_top = 0.0
	_stack_box.anchor_bottom = 1.0
	_stack_box.offset_bottom = -STACK_BOTTOM_PAD_PX
	_stack_box.alignment = BoxContainer.ALIGNMENT_END
	_stack_box.add_theme_constant_override("separation", int(STACK_SEP_PX))
	_stack_box.sort_children.connect(_update_falling_block_pos)
	_well_frame.add_child(_stack_box)

	_falling_panel = PanelContainer.new()
	_falling_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_falling_panel.anchor_left = 0.05
	_falling_panel.anchor_right = 0.95
	_falling_panel.visible = false
	_well_frame.add_child(_falling_panel)

	var f_vb := VBoxContainer.new()
	f_vb.add_theme_constant_override("separation", 1)
	_falling_panel.add_child(f_vb)

	_falling_tag = Label.new()
	_falling_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_falling_tag.add_theme_font_size_override("font_size", 12)
	_falling_tag.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
	f_vb.add_child(_falling_tag)

	_falling_prompt = Label.new()
	_falling_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_falling_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_falling_prompt.add_theme_font_size_override("font_size", 20)
	f_vb.add_child(_falling_prompt)

	_ko_lbl = Label.new()
	_ko_lbl.text = "KO — Spectating survivors!"
	_ko_lbl.visible = false
	_ko_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ko_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ko_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ko_lbl.add_theme_font_size_override("font_size", 20)
	_ko_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.50))
	_well_frame.add_child(_ko_lbl)

	# Status strip (Rival Mini-Wells or Survival Hearts/Speed): bottom of left column on desktop, top on portrait
	_status_strip = VBoxContainer.new()
	_status_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_strip.add_theme_constant_override("separation", 6)
	_left_col.add_child(_status_strip)

	_survival_hud = HBoxContainer.new()
	_survival_hud.visible = false
	_survival_hud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_survival_hud.add_theme_constant_override("separation", 14)
	_status_strip.add_child(_survival_hud)

	_hearts_lbl = Label.new()
	_hearts_lbl.text = "♥♥♥"
	_hearts_lbl.add_theme_font_size_override("font_size", 18)
	_hearts_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.56))
	_survival_hud.add_child(_hearts_lbl)

	_speed_lbl = Label.new()
	_speed_lbl.text = "Speed: 1.0×"
	_speed_lbl.add_theme_font_size_override("font_size", 16)
	_speed_lbl.add_theme_color_override("font_color", Color(0.72, 0.90, 1.0))
	_survival_hud.add_child(_speed_lbl)

	_rivals_box = BoxContainer.new()
	_rivals_box.vertical = false
	_rivals_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rivals_box.add_theme_constant_override("separation", 6)
	_status_strip.add_child(_rivals_box)

	# Right column (50% on desktop): Clue Panel + Word Bank / Power Deck + Skip Button
	_right_col = VBoxContainer.new()
	_right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_col.size_flags_stretch_ratio = 1.0
	_right_col.add_theme_constant_override("separation", 10)
	_arena_split.add_child(_right_col)

	_clue_panel = PanelContainer.new()
	_clue_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clue_panel.add_theme_stylebox_override("panel", GameUITheme._make_box(Color(0.08, 0.16, 0.32), Color(0.35, 0.62, 0.92), 2, 12, 12))
	_right_col.add_child(_clue_panel)

	var clue_vb := VBoxContainer.new()
	clue_vb.add_theme_constant_override("separation", 6)
	_clue_panel.add_child(clue_vb)

	var clue_hdr := HBoxContainer.new()
	clue_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_hdr.add_theme_constant_override("separation", 8)
	clue_vb.add_child(clue_hdr)

	_clue_badge_lbl = Label.new()
	_clue_badge_lbl.text = "COLLOCATION"
	_clue_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clue_badge_lbl.add_theme_font_size_override("font_size", 13)
	_clue_badge_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
	clue_hdr.add_child(_clue_badge_lbl)

	_next_lbl = Label.new()
	_next_lbl.text = "NEXT: —"
	_next_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_lbl.add_theme_font_size_override("font_size", 13)
	_next_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
	clue_hdr.add_child(_next_lbl)

	_clue_anchor_lbl = Label.new()
	_clue_anchor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clue_anchor_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue_anchor_lbl.add_theme_font_size_override("font_size", 24)
	_clue_anchor_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.68))
	clue_vb.add_child(_clue_anchor_lbl)

	_wf_sent_lbl = RichTextLabel.new()
	_wf_sent_lbl.bbcode_enabled = true
	_wf_sent_lbl.fit_content = true
	_wf_sent_lbl.scroll_active = false
	_wf_sent_lbl.visible = false
	_wf_sent_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_vb.add_child(_wf_sent_lbl)

	_ana_clue_box = VBoxContainer.new()
	_ana_clue_box.visible = false
	_ana_clue_box.add_theme_constant_override("separation", 6)
	clue_vb.add_child(_ana_clue_box)

	_ana_hint_lbl = Label.new()
	_ana_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ana_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ana_hint_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
	_ana_clue_box.add_child(_ana_hint_lbl)

	var ana_strip := make_pill_strip("", 42, Color(0.32, 0.88, 1.0))
	_ana_built_lbl = ana_strip["label"] as Label
	_ana_built_lbl.add_theme_font_size_override("font_size", 20)
	_ana_clue_box.add_child(ana_strip["panel"] as PanelContainer)

	# Contextual control deck (Smart Word Bank / WF 4-Choice / Anagram tiles)
	_deck_col = VBoxContainer.new()
	_deck_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck_col.add_theme_constant_override("separation", 8)
	_right_col.add_child(_deck_col)

	_deck_title = Label.new()
	_deck_title.text = "Smart Word Bank (1–6)"
	_deck_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_deck_title.custom_minimum_size = Vector2(160, 0)
	_deck_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deck_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	_deck_col.add_child(_deck_title)

	_bank_grid = GridContainer.new()
	_bank_grid.columns = 2
	_bank_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bank_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bank_grid.add_theme_constant_override("h_separation", 8)
	_bank_grid.add_theme_constant_override("v_separation", 8)
	_deck_col.add_child(_bank_grid)

	# Word Forge 4-choice deck
	_wf_box = VBoxContainer.new()
	_wf_box.visible = false
	_wf_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wf_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wf_box.add_theme_constant_override("separation", 8)
	_deck_col.add_child(_wf_box)

	_wf_grid = GridContainer.new()
	_wf_grid.columns = 2
	_wf_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wf_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wf_grid.add_theme_constant_override("h_separation", 8)
	_wf_grid.add_theme_constant_override("v_separation", 8)
	_wf_box.add_child(_wf_grid)

	# Anagram tile deck
	_ana_box = VBoxContainer.new()
	_ana_box.visible = false
	_ana_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ana_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ana_box.add_theme_constant_override("separation", 8)
	_deck_col.add_child(_ana_box)

	_ana_flow = make_centered_flow(6, 6)
	_ana_box.add_child(_ana_flow)

	_ana_clear_btn = make_chunky_tile("Clear", 3, Vector2(96, 40), 16, GameUITheme.make_skip_button_style())
	_ana_clear_btn.pressed.connect(_on_ana_clear_pressed)
	_ana_box.add_child(_ana_clear_btn)

	_skip_btn = Button.new()
	_skip_btn.text = "⏭ Skip"
	_skip_btn.custom_minimum_size = Vector2(120, 46)
	_skip_btn.add_theme_font_size_override("font_size", 18)
	_skip_btn.add_theme_stylebox_override("normal", GameUITheme.make_skip_button_style())
	_skip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skip_btn.pressed.connect(_on_skip_pressed)
	_right_col.add_child(_skip_btn)


func _on_setup_round() -> void:
	_blocks.clear()
	var raw_blocks: Variant = _entry.get("blocks", [])
	if raw_blocks is Array:
		for bv: Variant in (raw_blocks as Array):
			if bv is Dictionary:
				_blocks.append((bv as Dictionary).duplicate(true))
	_anchor_index = (_entry.get("anchor_index", {}) as Dictionary).duplicate(true)
	_all_targets.clear()
	var raw_t: Variant = _entry.get("all_targets", [])
	if raw_t is Array:
		for tv: Variant in (raw_t as Array):
			_all_targets.append(str(tv))

	_base_drop_sec = float(_entry.get("drop_sec", WordStackLogic.BASE_DROP_SEC))
	_mode_id = str(_entry.get("mode", "ai_normal"))
	_is_survival = bool(_entry.get("is_survival", false)) or _mode_id == "survival"
	_elapsed = 0.0
	_hearts = WordStackLogic.SURVIVAL_HEARTS
	_alive = true
	if _ko_timer_paused:
		_ko_timer_paused = false
		timer_pause_changed.emit(false)
	_lockout_left = 0.0
	_streak = 0
	_pending_garbage = 0
	_pending_warning_elapsed = 0.0
	_stack_rows.clear()
	_crossed_slots.clear()
	_wells_remote.clear()
	_block_cursor = 0
	_age_tick = 0
	_bank.clear()
	_bank_ages.clear()
	for _i: int in range(WordStackLogic.BANK_SIZE):
		_bank.append("")
		_bank_ages.append(0)

	_survival_hud.visible = _is_survival
	_hearts_lbl.visible = _is_survival
	_speed_lbl.visible = _is_survival
	_ko_lbl.visible = false
	_skip_btn.disabled = false

	_solo_ai.clear()
	if _is_solo_mode and not _is_survival:
		var prof := WordStackLogic.get_ai_profile(_mode_id)
		_solo_ai = {
			"name": str(prof["name"]),
			"interval": float(prof["interval"]),
			"accuracy": float(prof["accuracy"]),
			"cd": float(prof["interval"]),
			"score": 0,
			"streak": 0,
			"cleared_count": 0,
			"stack_height": 0,
			"pending_garbage": 0,
			"alive": true,
		}

	_advance_block()
	_refresh_layout()
	_refresh_rivals_ui()
	_refresh_stack_ui()
	_refresh_hud_line()


func _process(delta: float) -> void:
	if _round_finished or _blocks.is_empty():
		return
	step_simulation(delta)


func step_simulation(delta: float) -> void:
	if _round_finished:
		return
	if _is_solo_mode and not _alive:
		return
	_elapsed += delta
	if _pending_garbage > 0:
		_pending_warning_elapsed += delta

	# Solo AI rival ticks continuously
	if _is_solo_mode and not _is_survival and not _solo_ai.is_empty():
		_tick_solo_ai(delta)

	if not _alive:
		return

	# FREEZE falling block during 1.5s lockout (Round 1 grill-me decision)
	if _lockout_left > 0.0:
		_lockout_left = maxf(0.0, _lockout_left - delta)
		if _lockout_left <= 0.0:
			_refresh_deck_ui()
			banner_requested.emit("Unlocked — keep pairing!")
		return

	var b_kind := str(_active_block.get("kind", "col"))
	var is_power := (b_kind == "power_wf" or b_kind == "power_ana")
	var speed_mult := minf(WordStackLogic.SURVIVAL_MAX_SPEED, 1.0 + _elapsed / 90.0) if _is_survival else 1.0
	var eff_factor := (WordStackLogic.SLOW_MO_FACTOR if is_power else 1.0) * speed_mult
	var eff_drop_sec := maxf(WordStackLogic.MIN_DROP_SEC, _base_drop_sec / eff_factor)

	_block_progress += delta / eff_drop_sec
	_update_falling_block_pos()
	_refresh_hud_line()

	if _block_progress >= 1.0:
		_handle_block_landed()


func _advance_block() -> void:
	if _blocks.is_empty():
		return
	_active_block = _blocks[_block_cursor % _blocks.size()].duplicate(true)
	_block_cursor += 1
	_next_block = _blocks[_block_cursor % _blocks.size()].duplicate(true)
	_block_progress = 0.0
	_crossed_slots.clear()

	var b_kind := str(_active_block.get("kind", "col"))
	if b_kind == "power_wf":
		_wf_options.clear()
		var raw_c: Variant = _active_block.get("choices", [])
		if raw_c is Array:
			for cv: Variant in (raw_c as Array):
				_wf_options.append(str(cv))
	elif b_kind == "power_ana":
		_ana_tiles.clear()
		_ana_used.clear()
		_ana_picked.clear()
		var raw_s: Variant = _active_block.get("scrambled", [])
		if raw_s is Array:
			for lv: Variant in (raw_s as Array):
				_ana_tiles.append(str(lv))
				_ana_used.append(false)
	else:
		var enforced := WordStackLogic.enforce_smart_bank(_bank, _bank_ages, _age_tick, _active_block, _anchor_index, _all_targets, _rng)
		_bank = enforced["bank"] as Array[String]
		_bank_ages = enforced["ages"] as Array[int]
		_age_tick = int(enforced["age_tick"])

	_refresh_falling_block_visuals()
	_refresh_deck_ui()
	_refresh_hud_line()


func _apply_ready_pending_garbage() -> int:
	if _pending_garbage > 0 and _pending_warning_elapsed >= WordStackLogic.GARBAGE_MIN_WARNING_SEC:
		var count := _pending_garbage
		_pending_garbage = 0
		_pending_warning_elapsed = 0.0
		for _i: int in range(count):
			_stack_rows.push_front({"kind": "garbage", "label": "▓▓ GARBAGE ▓▓"})
		return count
	return 0


func _clear_rows(count: int, garbage_only: bool = false) -> int:
	var removed := 0
	for _i: int in range(count):
		var g_idx := -1
		for idx: int in range(_stack_rows.size()):
			if str(_stack_rows[idx].get("kind", "")) == "garbage":
				g_idx = idx
				break
		if g_idx >= 0:
			_stack_rows.remove_at(g_idx)
			removed += 1
		elif not garbage_only and not _stack_rows.is_empty():
			_stack_rows.pop_back()
			removed += 1
	return removed


func _enter_ko_state(is_hearts_out: bool = false) -> void:
	_alive = false
	_pending_garbage = 0
	_pending_warning_elapsed = 0.0
	if _is_solo_mode:
		_ko_lbl.text = "Out of Hearts — Press Skip to continue!" if is_hearts_out else "KO — Press Skip to continue!"
		if not _ko_timer_paused:
			_ko_timer_paused = true
			timer_pause_changed.emit(true)
	else:
		_ko_lbl.text = "KO — Spectating survivors!"
	_ko_lbl.visible = true
	_falling_panel.visible = false
	_refresh_deck_ui()
	_refresh_hud_line()


func _handle_overflow_if_needed() -> bool:
	if _stack_rows.size() < WordStackLogic.MAX_STACK_ROWS:
		return false
	if _is_survival:
		_hearts -= 1
		if _hearts <= 0:
			_enter_ko_state(true)
			action_requested.emit({"kind": WordStackLogic.ACT_KO})
			return true
		for _r: int in range(mini(WordStackLogic.SURVIVAL_RECOVER_CLEAR, _stack_rows.size())):
			_stack_rows.pop_back()
		banner_requested.emit("Heart lost! Cleared 4 rows (%d♥ left)" % _hearts)
		return false
	_enter_ko_state(false)
	return true


func _handle_block_landed() -> void:
	_streak = 0
	var lbl := str(_active_block.get("anchor", _active_block.get("word", "BLOCK")))
	if WordStackLogic.is_power_block(_active_block):
		lbl = str(_active_block.get("word", "POWER"))
	_stack_rows.append({"kind": "col", "label": lbl})
	var garb_applied := _apply_ready_pending_garbage()
	sfx_requested.emit(&"wrong", 0.05)

	var is_ko := _handle_overflow_if_needed()
	if not is_ko or not _is_survival:
		action_requested.emit({
			"kind": WordStackLogic.ACT_LANDED,
			"uid": int(_active_block.get("uid", -1)),
			"stack_height": _stack_rows.size(),
			"garbage_applied": garb_applied,
		})

	_refresh_stack_ui()
	_refresh_hud_line()
	if _alive:
		_advance_block()


func _on_bank_slot_pressed(slot_idx: int) -> void:
	if _round_finished or not _alive or _lockout_left > 0.0:
		return
	if slot_idx < 0 or slot_idx >= _bank.size() or _crossed_slots.has(slot_idx):
		return
	var chosen := _bank[slot_idx]
	var ok := WordStackLogic.validate_block_submission(_active_block, chosen, _anchor_index)
	if ok:
		_handle_valid_match(slot_idx, chosen)
	else:
		_handle_wrong_choice(slot_idx, chosen)


func _on_wf_choice_pressed(idx: int) -> void:
	if _round_finished or not _alive or _lockout_left > 0.0:
		return
	if idx < 0 or idx >= _wf_options.size() or _crossed_slots.has(idx):
		return
	var chosen := _wf_options[idx]
	if WordStackLogic.validate_block_submission(_active_block, chosen, _anchor_index):
		_handle_valid_match(-1, chosen)
	else:
		_handle_wrong_choice(idx, chosen)


func _on_ana_tile_pressed(idx: int) -> void:
	if _round_finished or not _alive or _lockout_left > 0.0:
		return
	if idx < 0 or idx >= _ana_tiles.size() or _ana_used[idx]:
		return
	_ana_used[idx] = true
	_ana_picked.append(idx)
	sfx_requested.emit(&"tap", 0.05)
	if _ana_picked.size() == _ana_tiles.size():
		var built := ""
		for p: int in _ana_picked:
			built += _ana_tiles[p]
		if WordStackLogic.validate_block_submission(_active_block, built, _anchor_index):
			_handle_valid_match(-1, built)
		else:
			_handle_wrong_choice(-1, built)
			for i: int in range(_ana_used.size()):
				_ana_used[i] = false
			_ana_picked.clear()
	_refresh_deck_ui()


func _on_ana_clear_pressed() -> void:
	if _round_finished or not _alive:
		return
	for i: int in range(_ana_used.size()):
		_ana_used[i] = false
	_ana_picked.clear()
	_refresh_deck_ui()


func _handle_valid_match(bank_slot_to_clear: int, chosen: String) -> void:
	var b_kind := str(_active_block.get("kind", WordStackLogic.KIND_COL))
	var is_power := WordStackLogic.is_power_kind(b_kind)
	_streak += 1
	var outcome := WordStackLogic.compute_match_outcome(b_kind, _streak, _pending_garbage)
	var rows_cleared := int(outcome["rows_cleared"])
	var garbage_only := bool(outcome["garbage_only_clear"])
	var canceled := int(outcome["canceled"])
	var outgoing := int(outcome["outgoing"])

	sfx_requested.emit(&"firework_pop" if is_power else &"hint", 0.04)
	if is_power:
		spawn_pulse_ring(_well_frame, Color(1.0, 0.88, 0.25))
	if rows_cleared > 0:
		_clear_rows(rows_cleared, garbage_only)

	if canceled > 0:
		_pending_garbage -= canceled
		if _pending_garbage <= 0:
			_pending_garbage = 0
			_pending_warning_elapsed = 0.0

	var garb_applied := _apply_ready_pending_garbage()

	# Solo AI rival garbage attack
	if _is_solo_mode and not _is_survival and not _solo_ai.is_empty():
		if outgoing > 0 and bool(_solo_ai.get("alive", true)):
			_solo_ai["pending_garbage"] = int(_solo_ai.get("pending_garbage", 0)) + outgoing
			banner_requested.emit("⚡ Sent +%d Garbage to %s!" % [outgoing, str(_solo_ai["name"])])

	action_requested.emit({
		"kind": WordStackLogic.ACT_MATCH,
		"uid": int(_active_block.get("uid", -1)),
		"chosen": chosen,
		"garbage_applied": garb_applied,
	})

	if garb_applied > 0 and _handle_overflow_if_needed():
		if not _is_survival:
			action_requested.emit({"kind": WordStackLogic.ACT_KO})

	if bank_slot_to_clear >= 0 and bank_slot_to_clear < _bank.size():
		_bank[bank_slot_to_clear] = ""
		_age_tick += 1

	_refresh_stack_ui()
	_refresh_rivals_ui()
	_refresh_hud_line()
	if _alive:
		_advance_block()


func _handle_wrong_choice(slot_idx: int, chosen: String) -> void:
	_streak = 0
	_lockout_left = WordStackLogic.LOCKOUT_SEC
	if slot_idx >= 0:
		_crossed_slots[slot_idx] = true
	sfx_requested.emit(&"wrong", 0.02)
	banner_requested.emit("Wrong choice! Paused %.1fs" % _lockout_left)
	action_requested.emit({
		"kind": WordStackLogic.ACT_MISS,
		"uid": int(_active_block.get("uid", -1)),
		"chosen": chosen,
	})
	_refresh_deck_ui()
	_refresh_hud_line()


func _tick_solo_ai(delta: float) -> void:
	if _round_finished or (_is_solo_mode and not _alive) or not bool(_solo_ai.get("alive", true)):
		return
	var cd := float(_solo_ai.get("cd", 3.5)) - delta
	if cd > 0.0:
		_solo_ai["cd"] = cd
		return
	var base_int := float(_solo_ai.get("interval", 3.6))
	_solo_ai["cd"] = base_int * _rng.randf_range(0.85, 1.2)
	if _rng.randf() < float(_solo_ai.get("accuracy", 0.88)):
		var next_st := int(_solo_ai.get("streak", 0)) + 1
		_solo_ai["streak"] = next_st
		_solo_ai["cleared_count"] = int(_solo_ai.get("cleared_count", 0)) + 1
		_solo_ai["score"] = int(_solo_ai.get("score", 0)) + 100 + mini(next_st, 5) * 15
		if int(_solo_ai.get("pending_garbage", 0)) > 0:
			_solo_ai["pending_garbage"] = int(_solo_ai.get("pending_garbage", 0)) - 1
		elif next_st % WordStackLogic.STREAK_GARBAGE_AT == 0:
			_pending_garbage += 1
			_pending_warning_elapsed = 0.0
			banner_requested.emit("⚠️ %s sent +1 Garbage!" % str(_solo_ai["name"]))
	else:
		_solo_ai["streak"] = 0
		_solo_ai["stack_height"] = int(_solo_ai.get("stack_height", 0)) + 1
	if int(_solo_ai.get("pending_garbage", 0)) > 0 and _rng.randf() < 0.35:
		_solo_ai["stack_height"] = int(_solo_ai.get("stack_height", 0)) + int(_solo_ai.get("pending_garbage", 0))
		_solo_ai["pending_garbage"] = 0
	if int(_solo_ai.get("stack_height", 0)) >= WordStackLogic.MAX_STACK_ROWS:
		_solo_ai["alive"] = false
		_solo_ai["stack_height"] = WordStackLogic.MAX_STACK_ROWS
		banner_requested.emit("🎉 %s topped out — you win!" % str(_solo_ai["name"]))
	action_requested.emit({
		"kind": WordStackLogic.ACT_AI_SYNC,
		"score": int(_solo_ai.get("score", 0)),
		"streak": int(_solo_ai.get("streak", 0)),
		"cleared_count": int(_solo_ai.get("cleared_count", 0)),
		"stack_height": int(_solo_ai.get("stack_height", 0)),
		"alive": bool(_solo_ai.get("alive", true)),
	})
	_refresh_rivals_ui()


func _on_skip_pressed() -> void:
	if _round_finished:
		return
	skip_requested.emit()


func set_round_skipped() -> void:
	_skip_btn.disabled = true


func on_server_event(event: Dictionary) -> void:
	if _round_finished:
		return
	if str(event.get("kind", "")) != "ws_state":
		return
	var w_map: Variant = event.get("wells", {})
	if w_map is Dictionary:
		_wells_remote = (w_map as Dictionary).duplicate(true)
	var my_id := _local_peer_id
	if _wells_remote.has(my_id):
		var mine: Dictionary = _wells_remote[my_id] as Dictionary
		var srv_pending := int(mine.get("pending_garbage", 0))
		if _alive and srv_pending > _pending_garbage:
			_pending_garbage = srv_pending
			_pending_warning_elapsed = 0.0
			banner_requested.emit("⚠️ Incoming +%d Garbage!" % srv_pending)
		if not bool(mine.get("alive", true)) and _alive:
			_enter_ko_state(false)
	if int(event.get("peer_id", 0)) == my_id and int(event.get("outgoing", 0)) > 0:
		var t_id := int(event.get("target_id", 0))
		var t_name := str((_wells_remote.get(t_id, {}) as Dictionary).get("name", "leader"))
		banner_requested.emit("⚡ Sent +%d Garbage to %s!" % [int(event.get("outgoing", 0)), t_name])
	_refresh_rivals_ui()
	_refresh_hud_line()


func handle_key_input(key_ev: InputEventKey) -> bool:
	if _round_finished or not _alive or _lockout_left > 0.0:
		return false
	if key_ev.ctrl_pressed or key_ev.alt_pressed or key_ev.meta_pressed:
		return false
	var b_kind := str(_active_block.get("kind", "col"))
	var kc := key_ev.keycode
	if b_kind == "power_ana":
		if kc == KEY_BACKSPACE:
			if not _ana_picked.is_empty():
				var last: int = _ana_picked.pop_back()
				_ana_used[last] = false
				_refresh_deck_ui()
			return true
		if kc >= KEY_A and kc <= KEY_Z:
			var ch := char(int(kc) - int(KEY_A) + 65)
			for i: int in range(_ana_tiles.size()):
				if not _ana_used[i] and _ana_tiles[i] == ch:
					_on_ana_tile_pressed(i)
					return true
		return false

	var idx := -1
	if kc >= KEY_1 and kc <= KEY_6:
		idx = int(kc) - int(KEY_1)
	elif kc >= KEY_KP_1 and kc <= KEY_KP_6:
		idx = int(kc) - int(KEY_KP_1)
	if idx >= 0:
		if b_kind == "power_wf" and idx < 4:
			_on_wf_choice_pressed(idx)
			return true
		elif b_kind != "power_wf" and idx < WordStackLogic.BANK_SIZE:
			_on_bank_slot_pressed(idx)
			return true
	return false


func on_round_finished(_won: bool, _entry_data: Dictionary) -> void:
	_round_finished = true
	_skip_btn.disabled = true
	if _ko_timer_paused:
		_ko_timer_paused = false
		timer_pause_changed.emit(false)
	_refresh_deck_ui()


func get_active_block() -> Dictionary:
	return _active_block.duplicate(true)


func get_active_bank() -> Array[String]:
	return _bank.duplicate()


func get_lockout_left() -> float:
	return _lockout_left


func get_block_progress() -> float:
	return _block_progress


func is_alive() -> bool:
	return _alive


func get_ko_label_text() -> String:
	return _ko_lbl.text if _ko_lbl.visible else ""


func get_hearts_left() -> int:
	return _hearts


func get_stack_height() -> int:
	return _stack_rows.size()


func get_pending_garbage() -> int:
	return _pending_garbage


func is_vertical_layout() -> bool:
	return _arena_split.vertical


func get_well_rect() -> Rect2:
	return _well_frame.get_global_rect()


func get_skip_button() -> Button:
	return _skip_btn


func get_layout_rects() -> Dictionary:
	var well_rect := _well_frame.get_global_rect()
	var well_h := _get_well_height()
	var stack_top_local := _get_stack_top_y(well_h)
	var stack_rect := Rect2(
		well_rect.position.x,
		well_rect.position.y + stack_top_local,
		well_rect.size.x,
		maxf(0.0, well_h - STACK_BOTTOM_PAD_PX - stack_top_local)
	)
	return {
		"vertical": _arena_split.vertical,
		"left": _left_col.get_global_rect(),
		"right": _right_col.get_global_rect(),
		"status": _status_strip.get_global_rect(),
		"well": well_rect,
		"stack": stack_rect,
		"clue": _clue_panel.get_global_rect(),
		"deck": _deck_col.get_global_rect(),
		"skip": _skip_btn.get_global_rect(),
		"pending": _pending_panel.get_global_rect(),
		"slowmo": _slowmo_badge.get_global_rect(),
		"falling": _falling_panel.get_global_rect(),
		"pending_visible": _pending_panel.visible,
		"slowmo_visible": _slowmo_badge.visible,
	}


func get_stack_row_colors(idx: int) -> Dictionary:
	var live_chips := _get_live_stack_chips()
	if idx < 0 or idx >= live_chips.size():
		return {}
	var chip := live_chips[idx]
	var sb := chip.get_theme_stylebox("panel") as StyleBoxFlat
	var lbl := chip.get_child(0) as Label if chip.get_child_count() > 0 else null
	return {
		"bg": sb.bg_color if sb != null else Color.WHITE,
		"font": lbl.get_theme_color("font_color") if lbl != null else Color.WHITE,
	}


func _get_well_height() -> float:
	return _well_frame.size.y if _well_frame.size.y > 0.0 else DEFAULT_WELL_HEIGHT_PX


func _get_live_stack_chips() -> Array[PanelContainer]:
	var live_chips: Array[PanelContainer] = []
	for c: Node in _stack_box.get_children():
		if not c.is_queued_for_deletion() and c is PanelContainer:
			live_chips.append(c as PanelContainer)
	return live_chips


func _get_block_presentation(blk: Dictionary) -> Dictionary:
	var b_kind := str(blk.get("kind", WordStackLogic.KIND_COL))
	if b_kind == WordStackLogic.KIND_POWER_WF:
		return {
			"kind": b_kind,
			"color": Color(1.0, 0.84, 0.25),
			"badge": "⚡ WORD FORGE POWER",
			"prompt": "[%s]" % str(blk.get("stem", "")),
			"deck_title": "Word Forge Power Block (1–4)",
			"next_label": "NEXT: ⚡ Word Forge",
		}
	if b_kind == WordStackLogic.KIND_POWER_ANA:
		return {
			"kind": b_kind,
			"color": Color(0.32, 0.88, 1.0),
			"badge": "⚡ ANAGRAM POWER",
			"prompt": " ".join(_ana_tiles),
			"deck_title": "Anagram Power Block (Tap Tiles)",
			"next_label": "NEXT: ⚡ Anagram",
		}
	if b_kind == WordStackLogic.KIND_BOSS:
		return {
			"kind": b_kind,
			"color": GameUITheme.COL_BOSS,
			"badge": "★ BOSS • 2× PTS & -1 GARBAGE",
			"prompt": str(blk.get("anchor", "")),
			"deck_title": "★ Boss Block — 2× pts & -1 Garbage!",
			"next_label": "NEXT: ★ %s" % str(blk.get("anchor", "")),
		}
	return {
		"kind": b_kind,
		"color": Color(0.28, 0.90, 0.72),
		"badge": "COLLOCATION",
		"prompt": str(blk.get("anchor", "—")),
		"deck_title": "Smart Word Bank (1–6)",
		"next_label": "NEXT: %s" % str(blk.get("anchor", "—")),
	}


func _refresh_falling_block_visuals() -> void:
	var pres := _get_block_presentation(_active_block)
	var b_kind := str(pres["kind"])
	var border_col := pres["color"] as Color
	var badge_txt := str(pres["badge"])
	_slowmo_badge.visible = WordStackLogic.is_power_kind(b_kind)
	_falling_panel.visible = not _round_finished and _alive
	_falling_tag.text = badge_txt
	_falling_prompt.text = str(pres["prompt"])
	_clue_badge_lbl.text = badge_txt
	_clue_badge_lbl.add_theme_color_override("font_color", border_col)
	_clue_panel.add_theme_stylebox_override("panel", GameUITheme._make_box(Color(0.08, 0.16, 0.32), border_col, 2, 12, 8 if _is_compact else 12))
	_falling_panel.add_theme_stylebox_override("panel", GameUITheme._make_chunky_box(Color(0.11, 0.20, 0.40), border_col, 3, 4, 12, 8))
	_update_falling_block_pos()


func _on_well_resized() -> void:
	if not _stack_rows.is_empty():
		_refresh_stack_ui()
	_update_falling_block_pos()


func _compute_stack_chip_height(well_h: float) -> float:
	var playable_h := well_h * 0.82 - float(WordStackLogic.MAX_STACK_ROWS - 1) * STACK_SEP_PX
	return maxf(18.0, floorf(playable_h / float(WordStackLogic.MAX_STACK_ROWS)))


func _get_stack_top_y(well_h: float) -> float:
	var stack_bottom := well_h - STACK_BOTTOM_PAD_PX
	if _stack_rows.is_empty():
		return stack_bottom
	var chip_h := _compute_stack_chip_height(well_h)
	var live_chips := _get_live_stack_chips()
	var actual_stack_h := 0.0
	if live_chips.size() == _stack_rows.size():
		for i: int in range(live_chips.size()):
			actual_stack_h += maxf(chip_h, live_chips[i].size.y)
			if i > 0:
				actual_stack_h += STACK_SEP_PX
	else:
		actual_stack_h = float(_stack_rows.size()) * chip_h + float(maxi(0, _stack_rows.size() - 1)) * STACK_SEP_PX
	return stack_bottom - actual_stack_h


func _update_falling_block_pos() -> void:
	var well_h := _get_well_height()
	var stack_top_y := _get_stack_top_y(well_h)
	var blk_h := maxf(62.0, _falling_panel.get_combined_minimum_size().y)
	var top_pad := 8.0
	if _pending_garbage > 0:
		top_pad = 38.0
	if _slowmo_badge.visible:
		top_pad = _slowmo_badge.position.y + 22.0
	var travel := maxf(8.0, stack_top_y - blk_h - top_pad)
	_falling_panel.offset_top = top_pad + _block_progress * travel
	_falling_panel.offset_bottom = _falling_panel.offset_top + blk_h


func _refresh_stack_ui() -> void:
	for c: Node in _stack_box.get_children():
		c.queue_free()
	var well_h := _get_well_height()
	var chip_h := _compute_stack_chip_height(well_h)
	var pad_v := 1 if chip_h < 22.0 else 3
	var font_sz := 11 if chip_h < 22.0 else 13
	for i: int in range(_stack_rows.size() - 1, -1, -1):
		var row: Dictionary = _stack_rows[i]
		var is_garb := (str(row.get("kind", "")) == "garbage")
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(0, chip_h)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bg := Color(0.46, 0.14, 0.18) if is_garb else Color(0.05, 0.05, 0.07)
		var bd := Color(1.0, 0.36, 0.42) if is_garb else Color(0.16, 0.17, 0.21)
		chip.add_theme_stylebox_override("panel", GameUITheme._make_box(bg, bd, 1, 6, pad_v))
		var lbl := Label.new()
		lbl.text = str(row.get("label", ""))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", font_sz)
		if not is_garb:
			lbl.add_theme_color_override("font_color", Color(0.50, 0.53, 0.58))
		chip.add_child(lbl)
		_stack_box.add_child(chip)


func _refresh_deck_ui() -> void:
	var pres := _get_block_presentation(_active_block)
	var b_kind := str(pres["kind"])
	var is_wf := (b_kind == WordStackLogic.KIND_POWER_WF)
	var is_ana := (b_kind == WordStackLogic.KIND_POWER_ANA)
	var tile_h := 40.0 if _is_compact else 54.0
	_clue_anchor_lbl.visible = not is_wf and not is_ana
	_wf_sent_lbl.visible = is_wf
	_ana_clue_box.visible = is_ana
	_bank_grid.visible = not is_wf and not is_ana
	_wf_box.visible = is_wf
	_ana_box.visible = is_ana
	_deck_title.text = str(pres["deck_title"])

	if is_wf:
		var sent := str(_active_block.get("sentence", "")).replace("______", "[color=#FDE047][b]______[/b][/color]")
		_wf_sent_lbl.text = "[center]%s  [b][color=#FFD166][%s][/color][/b][/center]" % [sent, str(_active_block.get("stem", ""))]
		for c: Node in _wf_grid.get_children():
			c.queue_free()
		for i: int in range(_wf_options.size()):
			var bad := _crossed_slots.has(i)
			var btn := make_chunky_tile("%s%d. %s" % ["✕ " if bad else "", i + 1, _wf_options[i]], i, Vector2(100.0, tile_h), 18)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
			btn.disabled = _round_finished or not _alive or _lockout_left > 0.0 or bad
			btn.pressed.connect(_on_wf_choice_pressed.bind(i))
			_wf_grid.add_child(btn)
		return

	if is_ana:
		_ana_hint_lbl.text = "Clue: %s (%s)" % [str(_active_block.get("hint", "")), str(_active_block.get("cefr", ""))]
		var built := ""
		for p: int in _ana_picked:
			built += _ana_tiles[p] + " "
		for _j: int in range(_ana_tiles.size() - _ana_picked.size()):
			built += "_ "
		_ana_built_lbl.text = built.strip_edges()
		for c: Node in _ana_flow.get_children():
			c.queue_free()
		for i: int in range(_ana_tiles.size()):
			var used := _ana_used[i]
			var btn := make_chunky_tile(_ana_tiles[i], i % 4, Vector2(44, 44), 20)
			btn.disabled = _round_finished or not _alive or _lockout_left > 0.0 or used
			btn.modulate.a = 0.3 if used else 1.0
			btn.pressed.connect(_on_ana_tile_pressed.bind(i))
			_ana_flow.add_child(btn)
		return

	_clue_anchor_lbl.text = str(pres["prompt"])
	for c: Node in _bank_grid.get_children():
		c.queue_free()
	var bank_font := 24 if _is_compact else 29
	for i: int in range(_bank.size()):
		var bad := _crossed_slots.has(i)
		var btn := make_chunky_tile("%s%d. %s" % ["✕ " if bad else "", i + 1, _bank[i]], i % 4, Vector2(100.0, tile_h), bank_font)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.disabled = _round_finished or not _alive or _lockout_left > 0.0 or bad
		btn.pressed.connect(_on_bank_slot_pressed.bind(i))
		_bank_grid.add_child(btn)


func _refresh_rivals_ui() -> void:
	for c: Node in _rivals_box.get_children():
		c.queue_free()
	var list: Array[Dictionary] = []
	if _is_solo_mode and not _is_survival and not _solo_ai.is_empty():
		list.append(_solo_ai)
	else:
		var my_id := _local_peer_id
		for pid_v: Variant in _wells_remote.keys():
			if int(pid_v) == my_id:
				continue
			list.append(_wells_remote[pid_v] as Dictionary)

	var show_rivals := not list.is_empty() or not _is_solo_mode
	_rivals_box.visible = show_rivals
	_status_strip.visible = _is_survival or show_rivals
	if list.is_empty() and not _is_solo_mode:
		var wait_card := PanelContainer.new()
		wait_card.custom_minimum_size = Vector2(0, 56)
		wait_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wait_card.add_theme_stylebox_override("panel", GameUITheme._make_box(Color(0.10, 0.19, 0.36), Color(0.42, 0.82, 1.0), 2, 10, 6))
		var wait_lbl := Label.new()
		wait_lbl.text = "Rivals ready — waiting for first move..."
		wait_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wait_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		wait_lbl.clip_text = true
		wait_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		wait_lbl.add_theme_font_size_override("font_size", 12)
		wait_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
		wait_card.add_child(wait_lbl)
		_rivals_box.add_child(wait_card)
		return
	for r: Dictionary in list:
		var alive_r := bool(r.get("alive", true))
		var st_h := int(r.get("stack_height", 0))
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0, 56)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd := Color(1.0, 0.36, 0.42) if st_h >= 6 else (Color(1.0, 0.80, 0.25) if st_h >= 4 else Color(0.42, 0.82, 1.0))
		card.add_theme_stylebox_override("panel", GameUITheme._make_box(Color(0.10, 0.19, 0.36), bd, 2, 10, 6))
		card.modulate.a = 1.0 if alive_r else 0.5
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		card.add_child(vb)
		var name_l := Label.new()
		var pend_r := int(r.get("pending_garbage", 0))
		name_l.text = "%s%s" % [str(r.get("name", "Rival")), (" ⚠️+%d" % pend_r) if pend_r > 0 else ""]
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_l.add_theme_font_size_override("font_size", 13)
		vb.add_child(name_l)
		var stat_l := Label.new()
		stat_l.text = "KO" if not alive_r else "%d pts • 🔥%d • %d/8" % [int(r.get("score", 0)), int(r.get("streak", 0)), st_h]
		stat_l.clip_text = true
		stat_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		stat_l.add_theme_font_size_override("font_size", 12)
		stat_l.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
		vb.add_child(stat_l)
		var bar := ProgressBar.new()
		bar.max_value = WordStackLogic.MAX_STACK_ROWS
		bar.value = st_h
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		vb.add_child(bar)
		_rivals_box.add_child(card)


func _refresh_hud_line() -> void:
	if _is_survival:
		_hearts_lbl.text = "♥".repeat(maxi(0, _hearts)) + "♡".repeat(maxi(0, WordStackLogic.SURVIVAL_HEARTS - _hearts))
		var spd := minf(WordStackLogic.SURVIVAL_MAX_SPEED, 1.0 + _elapsed / 90.0)
		_speed_lbl.text = "Speed: %.1f×" % spd
	_pending_panel.visible = _pending_garbage > 0
	_slowmo_badge.position = Vector2(10, 38 if _pending_garbage > 0 else 8)
	if _pending_garbage > 0:
		_pending_lbl.text = "⚠️ +%d Garbage" % _pending_garbage
		_pending_bar.max_value = WordStackLogic.GARBAGE_MIN_WARNING_SEC
		_pending_bar.value = clampf(_pending_warning_elapsed, 0.0, WordStackLogic.GARBAGE_MIN_WARNING_SEC)
	_next_lbl.text = str(_get_block_presentation(_next_block)["next_label"])
	_update_falling_block_pos()


func _on_apply_responsive_scale() -> void:
	_refresh_layout()


func _refresh_layout() -> void:
	var vp_sz := get_viewport_rect().size if is_inside_tree() else Vector2(1280.0, 720.0)
	var compact := vp_sz.x < 780.0 or vp_sz.y > vp_sz.x
	var compact_changed := (compact != _is_compact)
	_is_compact = compact
	_arena_split.vertical = compact
	_arena_split.add_theme_constant_override("separation", 6 if compact else 10)
	_right_col.add_theme_constant_override("separation", 6 if compact else 10)
	_rivals_box.vertical = false
	_left_col.move_child(_status_strip, 0 if compact else 1)
	var min_h := 160.0 if compact else (290.0 if vp_sz.y < 680.0 else 360.0)
	_well_frame.custom_minimum_size = Vector2(180.0 if compact else 240.0, min_h)
	_skip_btn.custom_minimum_size = Vector2(120, 40 if compact else 48)
	if compact_changed and not _active_block.is_empty():
		_refresh_falling_block_visuals()
		_refresh_deck_ui()
	_update_falling_block_pos()
