class_name DottedFrame
extends MarginContainer
## Draws a dotted rounded boundary box with ample inset around its child container.

@export var border_color: Color = Color(0.55, 0.88, 1.0, 0.85)
@export var fill_color: Color = Color(0.08, 0.16, 0.34, 0.55)
@export var dot_radius: float = 2.6
@export var dot_spacing: float = 12.0
@export var corner_radius: float = 18.0
@export var pad_x: int = 24
@export var pad_y: int = 22


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("margin_left", pad_x)
	add_theme_constant_override("margin_top", pad_y)
	add_theme_constant_override("margin_right", pad_x)
	add_theme_constant_override("margin_bottom", pad_y)


func _draw() -> void:
	var pad := 4.0
	var rect := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
	if rect.size.x <= corner_radius * 2.0 or rect.size.y <= corner_radius * 2.0:
		return

	var bg := StyleBoxFlat.new()
	bg.bg_color = fill_color
	bg.set_corner_radius_all(int(corner_radius))
	draw_style_box(bg, rect)

	var r := minf(corner_radius, minf(rect.size.x, rect.size.y) * 0.45)
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y

	# Straight edges
	_draw_dotted_segment(Vector2(x0 + r, y0), Vector2(x1 - r, y0))
	_draw_dotted_segment(Vector2(x1, y0 + r), Vector2(x1, y1 - r))
	_draw_dotted_segment(Vector2(x1 - r, y1), Vector2(x0 + r, y1))
	_draw_dotted_segment(Vector2(x0, y1 - r), Vector2(x0, y0 + r))

	# Rounded corners
	_draw_dotted_arc(Vector2(x0 + r, y0 + r), r, PI, PI * 1.5)
	_draw_dotted_arc(Vector2(x1 - r, y0 + r), r, -PI * 0.5, 0.0)
	_draw_dotted_arc(Vector2(x1 - r, y1 - r), r, 0.0, PI * 0.5)
	_draw_dotted_arc(Vector2(x0 + r, y1 - r), r, PI * 0.5, PI)


func _draw_dotted_segment(a: Vector2, b: Vector2) -> void:
	var dist := a.distance_to(b)
	if dist <= 1.0:
		return
	var steps := maxi(1, int(floor(dist / dot_spacing)))
	for i: int in range(steps + 1):
		var t := float(i) / float(steps)
		draw_circle(a.lerp(b, t), dot_radius, border_color)


func _draw_dotted_arc(center: Vector2, radius: float, start_angle: float, end_angle: float) -> void:
	var arc_len := absf(end_angle - start_angle) * radius
	var steps := maxi(2, int(round(arc_len / dot_spacing)))
	for i: int in range(1, steps):
		var ang := lerpf(start_angle, end_angle, float(i) / float(steps))
		var pt := center + Vector2(cos(ang), sin(ang)) * radius
		draw_circle(pt, dot_radius, border_color)
