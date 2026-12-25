class_name GameUITheme
extends RefCounted
## Builds a playful, high-contrast (>4.5:1) kid-friendly colorful Theme.

const COL_BG := Color(0.11, 0.22, 0.44)
const COL_PANEL := Color(0.16, 0.30, 0.56)
const COL_PANEL_BORDER := Color(0.44, 0.82, 1.0)
const COL_TEXT := Color(0.99, 0.99, 0.97)
const COL_TEXT_MUTED := Color(0.84, 0.92, 1.0)
const COL_PRIMARY := Color(0.11, 0.72, 0.44)
const COL_PRIMARY_BORDER := Color(0.45, 0.96, 0.70)
const COL_BTN := Color(0.24, 0.42, 0.74)
const COL_BTN_HOVER := Color(0.31, 0.52, 0.86)
const COL_BTN_DISABLED := Color(0.14, 0.22, 0.38)
const COL_FOCUS := Color(1.0, 0.84, 0.20)
const COL_BOSS := Color(0.84, 0.20, 0.52)

const TILE_PALETTE: Array[Array] = [
	[Color(0.16, 0.54, 0.92), Color(0.58, 0.88, 1.0)],  # Sky Blue
	[Color(0.56, 0.34, 0.88), Color(0.82, 0.68, 1.0)],  # Grape Purple
	[Color(0.14, 0.68, 0.62), Color(0.52, 0.96, 0.88)], # Mint Teal
	[Color(0.90, 0.44, 0.20), Color(1.0, 0.78, 0.48)],  # Tangerine
]


static func build_theme(font_scale: float = 1.18) -> Theme:
	var theme := Theme.new()
	var s := clampf(font_scale, 0.9, 1.75)

	theme.default_font_size = roundi(19.0 * s)
	theme.set_color("font_color", "Label", COL_TEXT)
	theme.set_font_size("font_size", "Label", roundi(19.0 * s))

	theme.set_color("default_color", "RichTextLabel", COL_TEXT)
	theme.set_font_size("normal_font_size", "RichTextLabel", roundi(20.0 * s))
	theme.set_font_size("bold_font_size", "RichTextLabel", roundi(20.0 * s))

	var panel_pad := roundi(16.0 * maxf(1.0, s * 0.85))
	var panel_sb := _make_box(COL_PANEL, COL_PANEL_BORDER, 3, 18, panel_pad)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	var btn_pad := roundi(11.0 * maxf(1.0, s * 0.92))
	var btn_normal := _make_chunky_box(COL_BTN, COL_PANEL_BORDER, 2, 5, 14, btn_pad)
	var btn_hover := _make_chunky_box(COL_BTN_HOVER, COL_FOCUS, 2, 5, 14, btn_pad)
	var btn_pressed := _make_chunky_box(COL_PRIMARY, COL_PRIMARY_BORDER, 2, 3, 14, btn_pad)
	var btn_disabled := _make_box(COL_BTN_DISABLED, Color(0.24, 0.34, 0.52), 1, 14, btn_pad)
	var btn_focus := _make_chunky_box(COL_BTN_HOVER, COL_FOCUS, 3, 5, 14, btn_pad)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_stylebox("focus", "Button", btn_focus)
	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_hover_color", "Button", COL_TEXT)
	theme.set_color("font_pressed_color", "Button", COL_TEXT)
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.64, 0.78))
	theme.set_font_size("font_size", "Button", roundi(19.0 * s))

	theme.set_font_size("font_size", "CheckButton", roundi(18.0 * s))
	theme.set_color("font_color", "CheckButton", COL_TEXT)
	theme.set_color("font_hover_color", "CheckButton", COL_TEXT)
	theme.set_color("font_pressed_color", "CheckButton", COL_TEXT)

	theme.set_stylebox("normal", "OptionButton", btn_normal)
	theme.set_stylebox("hover", "OptionButton", btn_hover)
	theme.set_stylebox("pressed", "OptionButton", btn_pressed)
	theme.set_stylebox("focus", "OptionButton", btn_focus)
	theme.set_color("font_color", "OptionButton", COL_TEXT)
	theme.set_font_size("font_size", "OptionButton", roundi(18.0 * s))

	theme.set_stylebox("normal", "MenuButton", btn_normal)
	theme.set_stylebox("hover", "MenuButton", btn_hover)
	theme.set_stylebox("pressed", "MenuButton", btn_pressed)
	theme.set_stylebox("focus", "MenuButton", btn_focus)
	theme.set_stylebox("disabled", "MenuButton", btn_disabled)
	theme.set_color("font_color", "MenuButton", COL_TEXT)
	theme.set_font_size("font_size", "MenuButton", roundi(18.0 * s))

	var popup_sb := _make_box(COL_PANEL, COL_PANEL_BORDER, 2, 10, 8)
	var popup_hover_sb := _make_box(COL_BTN_HOVER, COL_FOCUS, 1, 8, 6)
	theme.set_stylebox("panel", "PopupMenu", popup_sb)
	theme.set_stylebox("hover", "PopupMenu", popup_hover_sb)
	theme.set_color("font_color", "PopupMenu", COL_TEXT)
	theme.set_color("font_hover_color", "PopupMenu", COL_TEXT)
	theme.set_font_size("font_size", "PopupMenu", roundi(18.0 * s))
	theme.set_constant("v_separation", "PopupMenu", 8)

	var edit_sb := _make_box(Color(0.10, 0.19, 0.38), COL_PANEL_BORDER, 2, 12, 10)
	var edit_focus := _make_box(Color(0.12, 0.23, 0.45), COL_FOCUS, 3, 12, 10)
	theme.set_stylebox("normal", "LineEdit", edit_sb)
	theme.set_stylebox("focus", "LineEdit", edit_focus)
	theme.set_color("font_color", "LineEdit", COL_TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", COL_TEXT_MUTED)
	theme.set_color("caret_color", "LineEdit", COL_FOCUS)
	theme.set_font_size("font_size", "LineEdit", roundi(18.0 * s))

	var bar_bg := _make_box(Color(0.10, 0.18, 0.36), COL_PANEL_BORDER, 2, 12, 2)
	var bar_fill := _make_box(Color(0.20, 0.84, 0.56), Color(0.58, 0.98, 0.78), 0, 10, 2)
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)

	# Touch-friendly mobile scrollbars (26px track/grabber)
	var vscroll_bg := _make_scrollbar_box(Color(0.08, 0.16, 0.34, 0.88), Color(0.28, 0.52, 0.82), 1, 13, 13.0, 6.0)
	var vscroll_grab := _make_scrollbar_box(Color(0.36, 0.78, 0.98), Color(0.78, 0.96, 1.0), 2, 13, 13.0, 12.0)
	var vscroll_hover := _make_scrollbar_box(COL_FOCUS, Color(1.0, 0.95, 0.68), 2, 13, 13.0, 12.0)
	var vscroll_press := _make_scrollbar_box(COL_PRIMARY, COL_PRIMARY_BORDER, 2, 13, 13.0, 12.0)
	theme.set_stylebox("scroll", "VScrollBar", vscroll_bg)
	theme.set_stylebox("scroll_focus", "VScrollBar", vscroll_bg)
	theme.set_stylebox("grabber", "VScrollBar", vscroll_grab)
	theme.set_stylebox("grabber_highlight", "VScrollBar", vscroll_hover)
	theme.set_stylebox("grabber_pressed", "VScrollBar", vscroll_press)

	var hscroll_bg := _make_scrollbar_box(Color(0.08, 0.16, 0.34, 0.88), Color(0.28, 0.52, 0.82), 1, 13, 6.0, 13.0)
	var hscroll_grab := _make_scrollbar_box(Color(0.36, 0.78, 0.98), Color(0.78, 0.96, 1.0), 2, 13, 12.0, 13.0)
	theme.set_stylebox("scroll", "HScrollBar", hscroll_bg)
	theme.set_stylebox("scroll_focus", "HScrollBar", hscroll_bg)
	theme.set_stylebox("grabber", "HScrollBar", hscroll_grab)
	theme.set_stylebox("grabber_highlight", "HScrollBar", vscroll_hover)
	theme.set_stylebox("grabber_pressed", "HScrollBar", vscroll_press)

	return theme


static func make_letter_tile_style(palette_idx: int = 0) -> StyleBoxFlat:
	var pair: Array = TILE_PALETTE[posmod(palette_idx, TILE_PALETTE.size())]
	return _make_chunky_box(pair[0] as Color, pair[1] as Color, 3, 6, 14, 10)


static func make_letter_tile_hover_style(palette_idx: int = 0) -> StyleBoxFlat:
	var pair: Array = TILE_PALETTE[posmod(palette_idx, TILE_PALETTE.size())]
	var base := (pair[0] as Color).lightened(0.14)
	return _make_chunky_box(base, COL_FOCUS, 3, 6, 14, 10)


static func make_answer_slot_style() -> StyleBoxFlat:
	return _make_chunky_box(Color(0.14, 0.24, 0.48), Color(1.0, 0.82, 0.28), 3, 5, 14, 10)


static func make_answer_slot_hover_style() -> StyleBoxFlat:
	return _make_chunky_box(Color(0.20, 0.34, 0.62), Color(1.0, 0.92, 0.52), 3, 5, 14, 10)


static func make_primary_button_style() -> StyleBoxFlat:
	return _make_chunky_box(COL_PRIMARY, COL_PRIMARY_BORDER, 2, 5, 14, 12)


static func make_hint_button_style() -> StyleBoxFlat:
	return _make_chunky_box(Color(0.84, 0.54, 0.08), Color(1.0, 0.86, 0.34), 2, 5, 14, 12)


static func make_skip_button_style() -> StyleBoxFlat:
	return _make_chunky_box(Color(0.76, 0.24, 0.40), Color(1.0, 0.60, 0.72), 2, 5, 14, 12)


static func make_boss_badge_style() -> StyleBoxFlat:
	return _make_box(COL_BOSS, Color(1.0, 0.84, 0.25), 2, 10, 8)


static func make_word_forge_input_style(focused: bool = false) -> StyleBoxFlat:
	var bg := Color(0.08, 0.17, 0.38) if focused else Color(0.07, 0.14, 0.30)
	var border := COL_FOCUS if focused else Color(0.38, 0.86, 0.96)
	var sb := _make_box(bg, border, 4 if focused else 3, 16, 14)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	return sb


static func make_game_card_style(accent_border: Color) -> StyleBoxFlat:
	return _make_chunky_box(Color(0.13, 0.25, 0.48), accent_border, 3, 6, 18, 16)


static func make_compact_game_card_style(accent_border: Color) -> StyleBoxFlat:
	return _make_chunky_box(Color(0.13, 0.25, 0.48), accent_border, 2, 4, 14, 8)


static func make_pill_strip_style(border_col: Color = COL_PANEL_BORDER) -> StyleBoxFlat:
	var sb := _make_box(Color(0.08, 0.16, 0.34), border_col, 2, 14, 10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	return sb


static func make_pulse_ring_style(ring_color: Color = Color(1.0, 0.88, 0.25)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(ring_color.r, ring_color.g, ring_color.b, 0.18)
	sb.border_color = Color(ring_color.r, ring_color.g, ring_color.b, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(20)
	return sb


static func _make_box(bg: Color, border: Color, border_w: int, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


static func _make_chunky_box(bg: Color, border: Color, border_w: int, bottom_w: int, radius: int, pad: int) -> StyleBoxFlat:
	var sb := _make_box(bg, border, border_w, radius, pad)
	sb.border_width_bottom = bottom_w
	return sb


static func _make_scrollbar_box(bg: Color, border: Color, border_w: int, radius: int, pad_x: float, pad_y: float) -> StyleBoxFlat:
	var sb := _make_box(bg, border, border_w, radius, 0)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb
