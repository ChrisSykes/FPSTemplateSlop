class_name Projectile
extends Area3D

@export var lifetime : float = 3.0
@export var impact_impulse : float = 4.0

var velocity : Vector3
var damage : float
var shooter : Node3D

var _hit : bool = false
var _hit_normal : Vector3 = Vector3.UP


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

	var query := PhysicsRayQueryParameters3D.create(start_pos, end_pos)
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

		# Non-hitbox areas never block the projectile
		if c is Area3D:
			exclude.append(c.get_rid())
			result = {}
			continue

		# Characters take damage through their Hitboxes, so the ray passes their body.
		# StaticBody3D / RigidBody3D with a HealthComponent are hit normally.
		if c is CharacterBody3D and c.get_node_or_null("HealthComponent") != null:
			exclude.append(c.get_rid())
			result = {}
			continue

		break   # solid geometry, or a prop/turret with health

	if not result.is_empty():
		global_position = result.position
		_hit_normal = result.normal
		if _hit_normal == Vector3.ZERO:   # area hits (hitboxes) have no normal
			_hit_normal = -velocity.normalized()
		_on_hit(result.collider)
		return

	global_position = end_pos


func _on_hit(collider: Object) -> void:
	_hit = true
	var damaged : bool = _apply_damage_to_target(collider)
	_push_body(collider)

	if damaged:
		ImpactEffect.spawn(get_tree().current_scene, global_position, _hit_normal,
				Color(0.8, 0.05, 0.05), 8)
	else:
		ImpactEffect.spawn(get_tree().current_scene, global_position, _hit_normal)
	queue_free()


func _apply_damage_to_target(target: Object) -> bool:
	if target is Hitbox:
		var zone = target.take_hit(damage, shooter)
		_notify_crosshair(zone == Hitbox.Zone.HEAD)
		return true

	# Anything else with a health component (props, turrets, ...)
	var health_component = target.get_node_or_null("HealthComponent")
	if health_component and health_component.has_method("take_damage"):
		health_component.take_damage(damage, shooter)
		_notify_crosshair(false)
		return true
	return false


func _push_body(collider: Object) -> void:
	var body := collider as RigidBody3D
	if body == null:
		return
	body.apply_impulse(velocity.normalized() * impact_impulse,
			global_position - body.global_position)


func _notify_crosshair(is_headshot: bool) -> void:
	# add your crosshair Control to a group named "crosshair"
	get_tree().call_group("crosshair", "show_hit_marker", is_headshot)
