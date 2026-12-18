class_name HealthComponent extends Node

signal health_changed(new_health : float, max_health : float)
signal damage_taken(ammount : float, source : Node3D)
signal died()

@export var max_health : float = 100.0
@export var start_at_max: bool = true

var current_health : float 
var is_alive : bool = true


func _ready() -> void:
	current_health = max_health
	
func set_max_health(new_max: float, heal_amount: float = 0.0) -> void:
	if not is_alive:
		return
	max_health = maxf(new_max, 1.0)
	current_health = minf(current_health + heal_amount, max_health)
	health_changed.emit(current_health, max_health)

func take_damage(amount : float, source: Node3D = null) -> void: 
	if not is_alive:
		return 
	
	var actual_damage = max(0.0, amount)
	current_health = max(0.0, current_health - actual_damage)
	
	damage_taken.emit(actual_damage, source)
	health_changed.emit(current_health, max_health)
	
	print(get_parent().name, " took ", actual_damage, " damage. Health: ", current_health, "/", max_health)
	
	if current_health <= 0.0:
		_handle_death()
		
func heal(amount : float) -> void:
	if not is_alive:
		return
	
	var actual_heal = max(0.0, amount)
	current_health = min(max_health, current_health + actual_heal)
	health_changed.emit(current_health, max_health)

func _handle_death() -> void: 
	if not is_alive:
		return
		
	is_alive = false
	current_health = 0.0
	died.emit()
	print(get_parent().name, " died!")
	
