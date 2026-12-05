@tool
class_name CSGOCrosshair
extends Control

@export_group("Shape")
@export var line_length : float = 6.0 : set = _set_line_length
@export var thickness : float = 2.0 : set = _set_thickness
@export var gap : float = 4.0 : set = _set_gap          ## distance from center to start of each line
@export var t_style : bool = false : set = _set_t_style   ## hides the top line

@export_group("Center dot")
@export var show_dot : bool = false : set = _set_show_dot
@export var dot_size : float = 2.0 : set = _set_dot_size

@export_group("Color")
@export var color : Color = Color(0.0, 1.0, 0.0, 1.0) : set = _set_color
@export var show_outline : bool = true : set = _set_show_outline
@export var outline_thickness : float = 1.0 : set = _set_outline_thickness
@export var outline_color : Color = Color(0, 0, 0, 1) : set = _set_outline_color


func _draw() -> void:
	var half := thickness * 0.5
	var rects : Array[Rect2] = []

	rects.append(Rect2(gap, -half, line_length, thickness))                # right
	rects.append(Rect2(-gap - line_length, -half, line_length, thickness)) # left
	rects.append(Rect2(-half, gap, thickness, line_length))                # bottom
	if not t_style:
		rects.append(Rect2(-half, -gap - line_length, thickness, line_length)) # top

	var dot := Rect2(Vector2.ONE * -dot_size * 0.5, Vector2.ONE * dot_size)

	# Outline (behind)
	if show_outline:
		for r in rects:
			draw_rect(r.grow(outline_thickness), outline_color, true)
		if show_dot:
			draw_rect(dot.grow(outline_thickness), outline_color, true)

	# Lines
	for r in rects:
		draw_rect(r, color, true)

	# Dot
	if show_dot:
		draw_rect(dot, color, true)


# --- setters (live update in the editor) ---
func _set_line_length(v: float) -> void: line_length = v; queue_redraw()
func _set_thickness(v: float) -> void: thickness = v; queue_redraw()
func _set_gap(v: float) -> void: gap = v; queue_redraw()
func _set_t_style(v: bool) -> void: t_style = v; queue_redraw()
func _set_show_dot(v: bool) -> void: show_dot = v; queue_redraw()
func _set_dot_size(v: float) -> void: dot_size = v; queue_redraw()
func _set_color(v: Color) -> void: color = v; queue_redraw()
func _set_show_outline(v: bool) -> void: show_outline = v; queue_redraw()
func _set_outline_thickness(v: float) -> void: outline_thickness = v; queue_redraw()
func _set_outline_color(v: Color) -> void: outline_color = v; queue_redraw()
