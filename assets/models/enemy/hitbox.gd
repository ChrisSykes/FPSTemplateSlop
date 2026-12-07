class_name Hitbox
extends Area3D

 
enum Zone { HEAD, TORSO}
 
@export var zone : Zone
@export var health_component : HealthComponent
 
@export_group("Damage")
@export var instant_kill : bool = true           
@export var damage_multiplier : float = 1.0
 

func take_hit(weapon_damage: float, source: Node3D = null) -> Zone:
	if health_component == null:
		push_warning("Hitbox '%s' has no health_component assigned" % name)
		return zone
 
	var final_damage := weapon_damage * damage_multiplier
	if instant_kill:
		final_damage = maxf(final_damage, health_component.current_health)
 
	health_component.take_damage(final_damage, source)
	return zone
 
