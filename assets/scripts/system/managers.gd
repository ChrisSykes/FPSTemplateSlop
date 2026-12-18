extends Node

var weapon_manager: WeaponManager
var experience: ExperienceComponent

func _ready() -> void:
	call_deferred("find_managers")
	
func find_managers() -> void: 
	weapon_manager = get_tree().get_first_node_in_group("weapon_manager")
	experience = get_tree().get_first_node_in_group("experience")
	
func get_experience() -> ExperienceComponent:
	if not is_instance_valid(experience):
		experience = get_tree().get_first_node_in_group("experience")
	return experience
