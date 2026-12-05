class_name Projectile
extends Area3D
 
@export var lifetime : float = 3.0
 
var velocity : Vector3
var damage : float
var shooter : Node3D
 
var _hit : bool = false
 
func _ready() -> void:
	get_tree().create_timer(lifetime).timeout.connect(queue_free)
 
func setup(vel: Vector3, dmg: float, source: Node3D = null) -> void:
	velocity = vel
	damage = dmg
	shooter = source
 
func _physics_process(delta: float) -> void:
	if _hit:
		return
 
	var start_pos := global_position
	var end_pos := global_position + velocity * delta
 
	var query := PhysicsRayQueryParameters3D.create(start_pos, end_pos,)
	query.collide_with_areas = true
	query.collide_with_bodies = true
 
	# never hit ourselves or the shooter
	var exclude : Array[RID] = [get_rid()]
	if shooter is CollisionObject3D:
		exclude.append(shooter.get_rid())
 
	var space_state := get_world_3d().direct_space_state
	var result := {}
 
	for attempt in 8:
		query.exclude = exclude
		result = space_state.intersect_ray(query)
		if result.is_empty():
			break
 
		var c = result.collider
		if c is Hitbox:
			break
 
		if c is Area3D or c.get_node_or_null("HealthComponent") != null:
			exclude.append(c.get_rid())
			result = {}
			continue
 
		break   # solid world geometry
 
	if not result.is_empty():
		global_position = result.position
		_on_hit(result.collider)
		return
 
	global_position = end_pos
 
 
func _on_hit(collider: Object) -> void:
	_hit = true
	print("Projectile hit: ", collider.name, " at ", global_position)
	_spawn_impact_marker(global_position)
	_apply_damage_to_target(collider)
	queue_free()
 
 
func _apply_damage_to_target(target: Object) -> void:
	if target is Hitbox:
		var zone = target.take_hit(damage, shooter)
		_notify_crosshair(zone == Hitbox.Zone.HEAD)
		return
 
	# Anything else with a health component (props, turrets, ...)
	var health_component = target.get_node_or_null("HealthComponent")
	if health_component and health_component.has_method("take_damage"):
		health_component.take_damage(damage, shooter)
		_notify_crosshair(false)
 
 
func _notify_crosshair(is_headshot: bool) -> void:
	# add your crosshair Control to a group named "crosshair"
	get_tree().call_group("crosshair", "show_hit_marker", is_headshot)
 
 
func _spawn_impact_marker(pos: Vector3) -> void:
	var marker = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(0.1, 0.1, 0.1)
	marker.mesh = box
 
	var material = StandardMaterial3D.new()
	material.albedo_color = Color.RED
	marker.set_surface_override_material(0, material)
 
	get_tree().current_scene.add_child(marker)
	marker.global_position = pos
 
	get_tree().create_timer(2.0).timeout.connect(marker.queue_free)
 
