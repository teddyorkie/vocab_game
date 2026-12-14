extends Control
## Modal "My Word Book" dictionary browser showing mastery progress & pronunciation.

signal closed

const PAGE_SIZE := 40

@onready var cefr_filter: OptionButton = %BookCefrOption
@onready var status_filter: OptionButton = %BookStatusOption
@onready var count_label: Label = %BookCountLabel
@onready var list_vbox: VBoxContainer = %BookListVBox
@onready var load_more_btn: Button = %BookLoadMoreBtn
@onready var close_btn: Button = %BookCloseBtn

var _word_bank: Array[Dictionary] = []
var _mastery_map: Dictionary = {}
var _display_limit: int = PAGE_SIZE


func _ready() -> void:
	cefr_filter.clear()
	for lvl: String in ["All", "A1", "A2", "B1", "B2", "C1", "C2"]:
		cefr_filter.add_item(lvl)
	status_filter.clear()
	status_filter.add_item("All Words", 0)
	status_filter.add_item("Mastered ⭐", 1)
	status_filter.add_item("Needs Practice", 2)
	status_filter.add_item("Unseen", 3)

	cefr_filter.item_selected.connect(_on_filter_changed)
	status_filter.item_selected.connect(_on_filter_changed)
	load_more_btn.pressed.connect(_on_load_more_pressed)
	close_btn.pressed.connect(_on_close_pressed)


func open_book(word_bank: Array[Dictionary], mastery_map: Dictionary) -> void:
	_word_bank = word_bank
	_mastery_map = mastery_map
	_display_limit = PAGE_SIZE
	_rebuild_list()
	show()
	close_btn.grab_focus()


func _on_filter_changed(_idx: int) -> void:
	_display_limit = PAGE_SIZE
	_rebuild_list()


func _on_load_more_pressed() -> void:
	_display_limit += PAGE_SIZE
	_rebuild_list()


func _rebuild_list() -> void:
	for c: Node in list_vbox.get_children():
		c.queue_free()

	var target_cefr := cefr_filter.get_item_text(cefr_filter.selected)
	var target_status := status_filter.get_item_id(status_filter.selected)
	var matched: Array[Dictionary] = []

	for entry: Dictionary in _word_bank:
		var wid := str(entry.get("id", ""))
		var cefr := str(entry.get("cefr", ""))
		if target_cefr != "All" and cefr != target_cefr:
			continue

		var rec: Dictionary = _mastery_map.get(wid, {})
		var seen := int(rec.get("seen", 0))
		var solved := int(rec.get("solved", 0))
		var missed := int(rec.get("missed", 0))
		var is_mastered := solved > 0 and solved >= missed

		if target_status == 1 and not is_mastered:
			continue
		if target_status == 2 and not (seen > 0 and missed > solved):
			continue
		if target_status == 3 and seen > 0:
			continue

		matched.append(entry)

	var visible_count := mini(matched.size(), _display_limit)
	for i: int in range(visible_count):
		var entry: Dictionary = matched[i]
		var wid := str(entry.get("id", ""))
		var rec: Dictionary = _mastery_map.get(wid, {})
		var seen := int(rec.get("seen", 0))
		var solved := int(rec.get("solved", 0))
		var missed := int(rec.get("missed", 0))
		var is_mastered := solved > 0 and solved >= missed
		list_vbox.add_child(_make_word_row(entry, seen, solved, is_mastered))

	var remaining := matched.size() - visible_count
	load_more_btn.visible = remaining > 0
	if remaining > 0:
		load_more_btn.text = "Load More (+%d) — %d remaining" % [mini(PAGE_SIZE, remaining), remaining]

	if matched.size() == _word_bank.size():
		count_label.text = "Showing %d of %d words" % [visible_count, _word_bank.size()]
	else:
		count_label.text = "Showing %d of %d matching (%d total)" % [visible_count, matched.size(), _word_bank.size()]


func _make_word_row(entry: Dictionary, seen: int, solved: int, is_mastered: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 10)
	vb.add_child(top)

	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 21)
	var badge := "⭐ " if is_mastered else ""
	title.text = "%s%s  (%s • %s)  %s" % [
		badge,
		str(entry.get("word", "")).to_upper(),
		str(entry.get("cefr", "")),
		str(entry.get("topic", "")),
		str(entry.get("ipa", "")),
	]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(180, 0)
	top.add_child(title)

	var speak_btn := Button.new()
	speak_btn.custom_minimum_size = Vector2(110, 40)
	speak_btn.text = "🔊 Say"
	speak_btn.pressed.connect(func() -> void:
		Platform.play_pronunciation(str(entry.get("word", "")), str(entry.get("ipa", "")), str(entry.get("audio_path", "")))
	)
	top.add_child(speak_btn)

	var def_lbl := Label.new()
	def_lbl.text = str(entry.get("definition", ""))
	def_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	def_lbl.custom_minimum_size = Vector2(180, 0)
	def_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(def_lbl)

	var ex_lbl := Label.new()
	ex_lbl.text = "Example: %s  [Solved %d/%d]" % [str(entry.get("example", "")), solved, seen]
	ex_lbl.add_theme_color_override("font_color", Color(0.50, 0.96, 0.64))
	ex_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ex_lbl.custom_minimum_size = Vector2(180, 0)
	ex_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(ex_lbl)

	return card


func _on_close_pressed() -> void:
	hide()
	closed.emit()
