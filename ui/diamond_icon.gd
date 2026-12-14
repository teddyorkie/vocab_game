class_name DiamondIcon
extends Control
## Draws a faceted cut-diamond life icon (emerald green when active, hollow cut-diamond when lost).

@export var filled: bool = true:
	set(value):
		if filled != value:
			filled = value
			queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(34, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 4.0 or h <= 4.0:
		return

	# Classic faceted cut-diamond silhouette (flat top crown + angled shoulders + pointed bottom)
	var top_y := h * 0.14
	var mid_y := h * 0.38
	var bot_y := h * 0.90
	var left_top := w * 0.26
	var right_top := w * 0.74
	var left_mid := w * 0.08
	var right_mid := w * 0.92
	var cx := w * 0.50

	var outer := PackedVector2Array([
		Vector2(left_top, top_y),
		Vector2(right_top, top_y),
		Vector2(right_mid, mid_y),
		Vector2(cx, bot_y),
		Vector2(left_mid, mid_y),
	])

	var inner_left := w * 0.34
	var inner_right := w * 0.66

	if filled:
		# Vibrant emerald-green facets so diamonds pop cleanly on the blue background
		var c_crown := Color(0.45, 0.98, 0.68)
		var c_left := Color(0.18, 0.86, 0.46)
		var c_right := Color(0.10, 0.70, 0.36)
		var c_center := Color(0.24, 0.94, 0.54)
		var c_outline := Color(0.90, 1.0, 0.94)

		draw_colored_polygon(PackedVector2Array([Vector2(left_top, top_y), Vector2(right_top, top_y), Vector2(inner_right, mid_y), Vector2(inner_left, mid_y)]), c_crown)
		draw_colored_polygon(PackedVector2Array([Vector2(left_top, top_y), Vector2(inner_left, mid_y), Vector2(left_mid, mid_y)]), c_left)
		draw_colored_polygon(PackedVector2Array([Vector2(right_top, top_y), Vector2(right_mid, mid_y), Vector2(inner_right, mid_y)]), c_right)
		draw_colored_polygon(PackedVector2Array([Vector2(left_mid, mid_y), Vector2(inner_left, mid_y), Vector2(cx, bot_y)]), c_left.darkened(0.12))
		draw_colored_polygon(PackedVector2Array([Vector2(inner_left, mid_y), Vector2(inner_right, mid_y), Vector2(cx, bot_y)]), c_center)
		draw_colored_polygon(PackedVector2Array([Vector2(inner_right, mid_y), Vector2(right_mid, mid_y), Vector2(cx, bot_y)]), c_right.darkened(0.12))

		var outline_pts := PackedVector2Array(outer)
		outline_pts.append(outer[0])
		draw_polyline(outline_pts, c_outline, 2.2, true)
		draw_line(Vector2(left_mid, mid_y), Vector2(right_mid, mid_y), Color(0.85, 1.0, 0.92, 0.75), 1.5)
	else:
		# Hollow cut-diamond outline with subtle internal facet lines (not a flat rhombus)
		draw_colored_polygon(outer, Color(0.07, 0.13, 0.26, 0.55))
		var muted := Color(0.52, 0.76, 0.66, 0.70)
		var outline_pts := PackedVector2Array(outer)
		outline_pts.append(outer[0])
		draw_polyline(outline_pts, muted, 2.0, true)
		draw_line(Vector2(left_mid, mid_y), Vector2(right_mid, mid_y), Color(0.52, 0.76, 0.66, 0.45), 1.4)
		draw_line(Vector2(left_top, top_y), Vector2(inner_left, mid_y), Color(0.52, 0.76, 0.66, 0.45), 1.3)
		draw_line(Vector2(right_top, top_y), Vector2(inner_right, mid_y), Color(0.52, 0.76, 0.66, 0.45), 1.3)
		draw_line(Vector2(inner_left, mid_y), Vector2(cx, bot_y), Color(0.52, 0.76, 0.66, 0.45), 1.3)
		draw_line(Vector2(inner_right, mid_y), Vector2(cx, bot_y), Color(0.52, 0.76, 0.66, 0.45), 1.3)
