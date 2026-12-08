class_name ImpactEffect extends Node3D

## Spawns an impact burst at `pos`, facing along `normal` (the surface normal).
static func spawn(parent: Node, pos: Vector3, normal: Vector3,
		color: Color = Color(1.0, 0.75, 0.3), amount: int = 14) -> void:
	var fx := ImpactEffect.new()
	parent.add_child(fx)
	fx.global_position = pos
	var up := Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	fx.look_at(pos + normal, up)   # local -Z now points along the normal
	fx._build(color, amount)

func _build(color: Color, amount: int) -> void:
	# --- sparks ---
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.45
	p.local_coords = false
	p.direction = Vector3(0, 0, -1)
	p.spread = 55.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.5
	p.gravity = Vector3(0, -9.8, 0)

	var box := BoxMesh.new()
	box.size = Vector3(0.025, 0.025, 0.07)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	box.material = mat
	p.mesh = box

	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve

	add_child(p)
	p.emitting = true

	# --- flash ---
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 3.0
	light.light_energy = 3.0
	light.position = Vector3(0, 0, -0.1)
	add_child(light)
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.12)

	get_tree().create_timer(1.0).timeout.connect(queue_free)
