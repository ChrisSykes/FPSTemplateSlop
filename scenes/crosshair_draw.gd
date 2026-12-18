@tool
class_name CSGOCrosshair
extends Control

@export_group("Hit marker")
@export var hit_color : Color = Color.WHITE
@export var headshot_color : Color = Color(1.0, 0.15, 0.15)
@export var hit_marker_length : float = 7.0
@export var hit_marker_gap : float = 4.0
@export var hit_marker_thickness : float = 2.0
@export var hit_marker_duration : float = 0.25

var _hit_alpha : float = 0.0 : set = _set_hit_alpha
var _hit_is_headshot : bool = false
var _hit_tween : Tween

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

func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("crosshair")

func show_hit_marker(is_headshot: bool = false) -> void:
	_hit_is_headshot = is_headshot
	if _hit_tween:
		_hit_tween.kill()
	_hit_alpha = 1.0
	_hit_tween = create_tween()
	_hit_tween.tween_property(self, "_hit_alpha", 0.0, hit_marker_duration)

func _set_hit_alpha(v: float) -> void:
	_hit_alpha = v
	queue_redraw()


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
		
	if _hit_alpha > 0.0:
		var c := headshot_color if _hit_is_headshot else hit_color
		c.a = _hit_alpha
		var outline := Color(0, 0, 0, _hit_alpha * 0.8)
		for dir in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var d: Vector2 = dir.normalized()
			var from := d * hit_marker_gap
			var to := d * (hit_marker_gap + hit_marker_length)
			draw_line(from, to, outline, hit_marker_thickness + 2.0, true)
			draw_line(from, to, c, hit_marker_thickness, true)
			
func set_aiming(aiming: bool) -> void:
	visible = not aiming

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
