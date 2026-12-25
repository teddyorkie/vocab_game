extends Control
## Modal "Word Book" dictionary browser across Word Anagram, Word Forge, and Collocations.

signal closed

const PAGE_SIZE := 40

const GAME_FILTERS: Array[Dictionary] = [
	{"id": "all", "label": "All Games"},
	{"id": "anagram", "label": "Word Anagram"},
	{"id": "word_formation", "label": "Word Forge"},
	{"id": "collocations", "label": "Collocations"},
]

@onready var cefr_filter: OptionButton = %BookCefrOption
@onready var game_filter: OptionButton = %BookGameOption
@onready var search_edit: LineEdit = %BookSearchEdit
@onready var count_label: Label = %BookCountLabel
@onready var list_vbox: VBoxContainer = %BookListVBox
@onready var load_more_btn: Button = %BookLoadMoreBtn
@onready var close_btn: Button = %BookCloseBtn

var _word_bank_store := WordBank.new()
var _display_limit: int = PAGE_SIZE


func _ready() -> void:
	cefr_filter.clear()
	for lvl: String in ["All", "A1", "A2", "B1", "B2", "C1", "C2"]:
		cefr_filter.add_item(lvl)

	game_filter.clear()
	for i: int in range(GAME_FILTERS.size()):
		game_filter.add_item(str(GAME_FILTERS[i]["label"]), i)

	cefr_filter.item_selected.connect(_on_filter_changed)
	game_filter.item_selected.connect(_on_filter_changed)
	search_edit.text_changed.connect(_on_search_changed)
	load_more_btn.pressed.connect(_on_load_more_pressed)
	close_btn.pressed.connect(_on_close_pressed)


func open_book(word_bank: Variant) -> void:
	if word_bank is WordBank:
		_word_bank_store = word_bank as WordBank
	elif word_bank is Array:
		_word_bank_store = WordBank.new()
		_word_bank_store.set_anagram_bank(WordBank.to_typed_entries(word_bank as Array))
	cefr_filter.select(0)
	game_filter.select(0)
	search_edit.text = ""
	_display_limit = PAGE_SIZE
	_rebuild_list()
	show()
	close_btn.grab_focus()


func get_selected_game_id() -> String:
	var idx := game_filter.selected
	if idx >= 0 and idx < GAME_FILTERS.size():
		return str(GAME_FILTERS[idx]["id"])
	return "all"


func select_game_filter(game_id: String) -> void:
	for i: int in range(GAME_FILTERS.size()):
		if str(GAME_FILTERS[i]["id"]) == game_id:
			game_filter.select(i)
			_on_filter_changed(i)
			return


func _on_filter_changed(_idx: int) -> void:
	_display_limit = PAGE_SIZE
	_rebuild_list()


func _on_search_changed(_new_text: String) -> void:
	_display_limit = PAGE_SIZE
	_rebuild_list()


func _on_load_more_pressed() -> void:
	_display_limit += PAGE_SIZE
	_rebuild_list()


func _rebuild_list() -> void:
	for c: Node in list_vbox.get_children():
		c.queue_free()

	var target_cefr := cefr_filter.get_item_text(cefr_filter.selected)
	var target_game := get_selected_game_id()
	var search_query := search_edit.text.strip_edges()
	var matched: Array[Dictionary] = _word_bank_store.filter_word_book_entries(target_cefr, target_game, search_query)
	var total_words := _word_bank_store.get_word_book_total_count()

	var visible_count := mini(matched.size(), _display_limit)
	for i: int in range(visible_count):
		list_vbox.add_child(_make_word_row(matched[i], target_game))

	if matched.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No matching words found. Try clearing your search or switching filters."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.custom_minimum_size = Vector2(180, 0)
		empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_lbl.add_theme_color_override("font_color", GameUITheme.COL_TEXT_MUTED)
		list_vbox.add_child(empty_lbl)

	var remaining := matched.size() - visible_count
	load_more_btn.visible = remaining > 0
	if remaining > 0:
		load_more_btn.text = "Load More (+%d • %d left)" % [mini(PAGE_SIZE, remaining), remaining]

	if matched.size() == total_words:
		count_label.text = "Showing %d of %d words" % [visible_count, total_words]
	else:
		count_label.text = "Showing %d of %d matching (%d total)" % [visible_count, matched.size(), total_words]


func _make_word_row(entry: Dictionary, active_game_filter: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var games: Array = entry.get("games", []) as Array
	var variants: Dictionary = entry.get("variants", {}) as Dictionary
	var headword := str(entry.get("headword", ""))
	var primary_meta := _format_header_meta(entry, variants, active_game_filter)
	var ipa := _resolve_ipa(variants)
	var audio_path := _resolve_audio_path(variants)

	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 10)
	top.add_theme_constant_override("v_separation", 6)
	vb.add_child(top)

	var head_col := VBoxContainer.new()
	head_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_col.custom_minimum_size = Vector2(180, 0)
	head_col.add_theme_constant_override("separation", 4)
	top.add_child(head_col)

	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 21)
	title.text = "%s  (%s)%s" % [
		headword.to_upper(),
		primary_meta,
		("  %s" % ipa) if not ipa.is_empty() else "",
	]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(180, 0)
	head_col.add_child(title)

	var badge_flow := HFlowContainer.new()
	badge_flow.add_theme_constant_override("h_separation", 6)
	badge_flow.add_theme_constant_override("v_separation", 4)
	for gid_v: Variant in games:
		badge_flow.add_child(_make_game_badge(str(gid_v)))
	head_col.add_child(badge_flow)

	var speak_btn := Button.new()
	speak_btn.custom_minimum_size = Vector2(110, 40)
	speak_btn.text = "🔊 Say"
	speak_btn.pressed.connect(func() -> void:
		Platform.play_pronunciation(headword, ipa, audio_path)
	)
	top.add_child(speak_btn)

	if variants.has("anagram"):
		var ana: Dictionary = variants["anagram"] as Dictionary
		var def_txt := str(ana.get("definition", "")).strip_edges()
		if not def_txt.is_empty():
			vb.add_child(_make_body_label(def_txt, GameUITheme.COL_TEXT))
		var ex_txt := str(ana.get("example", "")).strip_edges()
		if not ex_txt.is_empty():
			vb.add_child(_make_body_label("Example: %s" % ex_txt, Color(0.50, 0.96, 0.64)))

	if variants.has("word_formation"):
		var wf: Dictionary = variants["word_formation"] as Dictionary
		var stem := str(wf.get("stem", "")).strip_edges().to_upper()
		var pos := str(wf.get("target_pos", "")).strip_edges()
		var wf_cefr := str(wf.get("cefr", "")).strip_edges()
		var wf_meta_parts: PackedStringArray = []
		if not stem.is_empty():
			wf_meta_parts.append("[%s]" % stem)
		if not pos.is_empty():
			wf_meta_parts.append(pos)
		if games.size() > 1 and not wf_cefr.is_empty():
			wf_meta_parts.append("Word Forge CEFR %s" % wf_cefr)
		if not wf_meta_parts.is_empty():
			vb.add_child(_make_body_label("Word Forge: %s" % " • ".join(wf_meta_parts), Color(0.58, 0.88, 1.0)))
		var wf_sent := CollocationsLogic.format_filled_sentence(str(wf.get("sentence", "")), str(wf.get("word", headword)), false).strip_edges()
		if not wf_sent.is_empty():
			vb.add_child(_make_body_label("Sentence: %s" % wf_sent, Color(0.50, 0.96, 0.64)))
		var g_note := str(wf.get("grammar_note", "")).strip_edges()
		if not g_note.is_empty():
			vb.add_child(_make_body_label("Grammar: %s" % g_note, Color(1.0, 0.88, 0.48)))

	if variants.has("collocations"):
		var col: Dictionary = variants["collocations"] as Dictionary
		var target_w := str(col.get("word", "")).strip_edges()
		var ex1 := CollocationsLogic.format_filled_sentence(str(col.get("sentence", "")), target_w, false).strip_edges()
		if not ex1.is_empty():
			vb.add_child(_make_body_label("Example 1: %s" % ex1, GameUITheme.COL_TEXT))
		var raw_ex2 := str(col.get("second_example", "")).strip_edges()
		if not raw_ex2.is_empty():
			var ex2 := CollocationsLogic.format_filled_sentence(raw_ex2, target_w, false).strip_edges()
			vb.add_child(_make_body_label("Example 2: %s" % ex2, Color(0.50, 0.96, 0.64)))
		var tip := str(col.get("note", "")).strip_edges()
		if not tip.is_empty():
			vb.add_child(_make_body_label("Tip: %s" % tip, Color(1.0, 0.88, 0.48)))
		var alts_v: Variant = col.get("alt_answers", [])
		if alts_v is Array and not (alts_v as Array).is_empty():
			var alt_parts: PackedStringArray = []
			for av: Variant in (alts_v as Array):
				alt_parts.append(str(av))
			vb.add_child(_make_body_label("Also natural: %s" % ", ".join(alt_parts), Color(0.65, 0.95, 0.99)))

	return card


func _format_header_meta(entry: Dictionary, variants: Dictionary, active_game_filter: String) -> String:
	var cefr_txt := "/".join(entry.get("cefrs", []) as Array)
	var topic_txt := ""
	if active_game_filter != "all" and variants.has(active_game_filter):
		var chosen: Dictionary = variants[active_game_filter] as Dictionary
		cefr_txt = str(chosen.get("cefr", cefr_txt))
		topic_txt = str(chosen.get("type_label", chosen.get("topic", ""))).strip_edges()
	else:
		for gid: String in WordBank.WORD_BOOK_GAME_ORDER:
			if variants.has(gid):
				var v: Dictionary = variants[gid] as Dictionary
				topic_txt = str(v.get("type_label", v.get("topic", ""))).strip_edges()
				if not topic_txt.is_empty():
					break
	if not cefr_txt.is_empty() and not topic_txt.is_empty():
		return "%s • %s" % [cefr_txt, topic_txt]
	return cefr_txt if not cefr_txt.is_empty() else topic_txt


func _resolve_ipa(variants: Dictionary) -> String:
	for gid: String in ["anagram", "word_formation"]:
		if variants.has(gid):
			var ipa := str((variants[gid] as Dictionary).get("ipa", "")).strip_edges()
			if not ipa.is_empty():
				return ipa
	return ""


func _resolve_audio_path(variants: Dictionary) -> String:
	for gid: String in WordBank.WORD_BOOK_GAME_ORDER:
		if variants.has(gid):
			var ap := str((variants[gid] as Dictionary).get("audio_path", "")).strip_edges()
			if not ap.is_empty():
				return ap
	return ""


func _make_game_badge(game_id: String) -> PanelContainer:
	var spec := GameRegistry.get_spec(game_id)
	var accent: Color = spec.get("accent", GameUITheme.COL_PANEL_BORDER) as Color
	var title := str(spec.get("title", game_id))
	var badge := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.26, 0.92)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	badge.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	badge.add_child(lbl)
	return badge


func _make_body_label(text_val: String, color_val: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_color_override("font_color", color_val)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(180, 0)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lbl


func _on_close_pressed() -> void:
	hide()
	closed.emit()
