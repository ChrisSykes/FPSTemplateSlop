class_name DamageFeedback extends CanvasLayer

@export var health_component : HealthComponent   # empty = taken from the "player" group

@export_group("Enable")
@export var enable_blood_overlay : bool = true : set = _set_blood_overlay
@export var enable_direction_indicators : bool = true : set = _set_indicators

@export_group("Blood: timing")
@export var hit_base_intensity : float = 0.35
@export var hit_intensity_per_health : float = 1.5
@export var fade_delay : float = 2.5
@export var fade_duration : float = 1.0
@export var blood_color : Color = Color(0.672, 0.0, 0.0, 1.0)
@export_range(0.0, 1.0) var low_hp_threshold : float = 0.3

@export_group("Direction indicators")
@export var indicator_color : Color = Color(0.672, 0.0, 0.0, 1.0)
@export var indicator_duration : float = 1.5
@export var indicator_radius : float = 170.0
@export var indicator_thickness : float = 38.0
@export var indicator_arc_degrees : float = 50.0

@export_group("Blood: coverage (0 = nothing, 1 = centre)")
@export_range(0.0, 1.0) var max_coverage : float = 1.0          # global cap on how far it can ever reach
@export_range(0.0, 1.0) var hit_coverage_full_hp : float = 0.5  # how far a hit reaches at full HP
@export_range(0.0, 1.0) var hit_coverage_zero_hp : float = 1.0  # how far a hit reaches near death
@export var health_curve : float = 1.5                          # 1 = linear, 2+ = stays mild until HP gets low
@export_range(0.0, 1.0) var low_hp_min_intensity : float = 0.35 # permanent coverage at the low-HP threshold
@export_range(0.0, 1.0) var low_hp_max_intensity : float = 0.8  # permanent coverage at 0 HP
@export var low_hp_pulse : float = 0.15

@export_group("Blood: opacity and shape")
@export_range(0.0, 1.0) var opacity_full_hp : float = 0.55
@export_range(0.0, 1.0) var opacity_zero_hp : float = 0.95
@export var edge_softness : float = 0.28
@export var edge_ragged : float = 0.35



const BLOOD_SHADER := """
shader_type canvas_item;

uniform vec4 blood_color : source_color = vec4(0.1, 0.5, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;   // screen coverage
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
uniform float ragged = 0.35;
uniform float noise_scale = 3.5;
uniform float softness = 0.28;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.0;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	float d = length(c);
	float n = fbm(UV * noise_scale + vec2(0.0, TIME * 0.03));
	float edge_d = d + (n - 0.5) * ragged;

	float inner = mix(0.78, 0.12, intensity);
	float a = smoothstep(inner, inner + softness, edge_d);

	float clot = smoothstep(0.45, 0.75, fbm(UV * noise_scale * 2.3 + 7.0));
	vec3 col = blood_color.rgb * mix(1.0, 0.45, clot);

	a *= smoothstep(0.0, 0.08, intensity);
	COLOR = vec4(col, clamp(a, 0.0, 1.0) * opacity * blood_color.a);
}
"""

var _root : Control
var _blood : ColorRect
var _blood_mat : ShaderMaterial
var _indicator_root : Control
var _indicators : Dictionary = {}

var _hit_intensity : float = 0.0
var _hold_timer : float = 0.0
var _health_ratio : float = 1.0
var _max_health : float = 100.0
var _pulse_time : float = 0.0
var _dead : bool = false


func _ready() -> void:
	layer = 0   # above the 3D view, below your HUD (layer 1)
	_build_ui()
	call_deferred("_bind")


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var shader := Shader.new()
	shader.code = BLOOD_SHADER
	_blood_mat = ShaderMaterial.new()
	_blood_mat.shader = shader
	_blood_mat.set_shader_parameter("blood_color", blood_color)

	_blood = ColorRect.new()
	_blood.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blood.material = _blood_mat
	_blood.visible = enable_blood_overlay
	_root.add_child(_blood)

	_indicator_root = Control.new()
	_indicator_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_indicator_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_indicator_root.visible = enable_direction_indicators
	_root.add_child(_indicator_root)


func _bind() -> void:
	if health_component == null:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			health_component = player.get_node_or_null("HealthComponent")
	if health_component == null:
		push_warning("DamageFeedback: no HealthComponent found")
		return
	health_component.damage_taken.connect(_on_damage_taken)
	health_component.health_changed.connect(_on_health_changed)
	health_component.died.connect(_on_died)
	_on_health_changed(health_component.current_health, health_component.max_health)


func _set_blood_color(c: Color) -> void:
	blood_color = c
	if _blood_mat:
		_blood_mat.set_shader_parameter("blood_color", c)

func _set_indicator_color(c: Color) -> void:
	indicator_color = c
	for ind in _indicators.values():
		if is_instance_valid(ind):
			ind.color = c
			ind.queue_redraw()

## One call to recolour both, e.g. from game code for different enemy types.
func set_colors(blood: Color, indicator: Color) -> void:
	blood_color = blood
	indicator_color = indicator

# ---------- toggles ----------

func _set_blood_overlay(v: bool) -> void:
	enable_blood_overlay = v
	if _blood:
		_blood.visible = v

func _set_indicators(v: bool) -> void:
	enable_direction_indicators = v
	if _indicator_root:
		_indicator_root.visible = v
		if not v:
			_clear_indicators()


# ---------- health events ----------

func _on_damage_taken(amount: float, source: Node3D) -> void:
	# blood
	var ratio := amount / maxf(_max_health, 1.0)
	_hit_intensity = clampf(_hit_intensity + hit_base_intensity + ratio * hit_intensity_per_health, 0.0, 1.0)
	_hold_timer = fade_delay
	# direction
	if enable_direction_indicators and source:
		_add_indicator(source)

func _on_health_changed(current: float, max_value: float) -> void:
	_max_health = max_value
	_health_ratio = current / maxf(max_value, 0.001)

func _on_died() -> void:
	_dead = true
	_clear_indicators()


# ---------- per frame ----------

func _process(delta: float) -> void:
	_update_blood(delta)
	_update_indicators(delta)

func _update_blood(delta: float) -> void:
	if _hold_timer > 0.0:
		_hold_timer -= delta
	else:
		_hit_intensity = move_toward(_hit_intensity, 0.0, delta / maxf(fade_duration, 0.01))

	# 0 at full HP, 1 at death; the curve shapes how fast it grows
	var danger := pow(1.0 - clampf(_health_ratio, 0.0, 1.0), health_curve)

	# a hit reaches less of the screen at high HP, and more near death
	var shown := _hit_intensity * lerpf(hit_coverage_full_hp, hit_coverage_zero_hp, danger)

	# permanent low-HP layer with heartbeat
	if _health_ratio < low_hp_threshold:
		var k := 1.0 - _health_ratio / maxf(low_hp_threshold, 0.001)
		var floor_i := lerpf(low_hp_min_intensity, low_hp_max_intensity, k)
		_pulse_time += delta
		floor_i *= 1.0 + low_hp_pulse * sin(_pulse_time * 3.0)
		shown = maxf(shown, floor_i)

	if _dead:
		shown = 1.0

	_blood_mat.set_shader_parameter("intensity", clampf(shown, 0.0, 1.0) * max_coverage)
	_blood_mat.set_shader_parameter("opacity", lerpf(opacity_full_hp, opacity_zero_hp, danger))
	_blood_mat.set_shader_parameter("softness", edge_softness)
	_blood_mat.set_shader_parameter("ragged", edge_ragged)

# ---------- direction indicators ----------

func _add_indicator(source: Node3D) -> void:
	var id := source.get_instance_id()
	var ind : DamageIndicator = _indicators.get(id)
	if ind == null:
		ind = DamageIndicator.new()
		ind.color = indicator_color
		ind.radius = indicator_radius
		ind.thickness = indicator_thickness
		ind.arc_degrees = indicator_arc_degrees
		ind.source = source
		_indicator_root.add_child(ind)
		_indicators[id] = ind
	ind.life = indicator_duration
	ind.last_pos = source.global_position

func _update_indicators(delta: float) -> void:
	if _indicators.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var center := get_viewport().get_visible_rect().size * 0.5

	for id in _indicators.keys():
		var ind : DamageIndicator = _indicators[id]
		ind.life -= delta
		if ind.life <= 0.0 or cam == null:
			ind.queue_free()
			_indicators.erase(id)
			continue

		if is_instance_valid(ind.source):
			ind.last_pos = ind.source.global_position

		# angle of the attacker relative to where the camera looks (0 = ahead, +90 = right)
		var to := ind.last_pos - cam.global_position
		to.y = 0.0
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		var right := cam.global_transform.basis.x
		right.y = 0.0
		if to.length() > 0.01 and fwd.length() > 0.01:
			ind.rotation = atan2(to.dot(right.normalized()), to.dot(fwd.normalized()))

		ind.position = center
		ind.modulate.a = clampf(ind.life / 0.6, 0.0, 1.0)

func _clear_indicators() -> void:
	for ind in _indicators.values():
		if is_instance_valid(ind):
			ind.queue_free()
	_indicators.clear()


# ---------- indicator control ----------

class DamageIndicator extends Control:
	var source : Node3D
	var last_pos : Vector3
	var life : float = 0.0
	var color : Color = Color(0.2, 0.6, 1.0, 0.9)
	var radius : float = 170.0
	var thickness : float = 38.0
	var arc_degrees : float = 50.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Draws an arc strip pointing "up"; the node's rotation aims it at the attacker.
	func _draw() -> void:
		var half := deg_to_rad(arc_degrees) * 0.5
		var steps := 12
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in steps + 1:                         # outer edge (bright)
			var t := float(i) / steps
			var a := lerpf(-half, half, t)
			var dir := Vector2(sin(a), -cos(a))
			pts.append(dir * (radius + thickness))
			var c := color
			c.a *= 1.0 - absf(t * 2.0 - 1.0) * 0.6
			cols.append(c)
		for i in range(steps, -1, -1):              # inner edge (transparent)
			var a := lerpf(-half, half, float(i) / steps)
			var dir := Vector2(sin(a), -cos(a))
			pts.append(dir * radius)
			var c := color
			c.a = 0.0
			cols.append(c)
		draw_polygon(pts, cols)
