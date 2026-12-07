class_name RespawnManager
extends Node

 
@export var enabled : bool = true : set = set_enabled
@export var delay_override : float = -1.0 
 
var spots : Array[RespawnSpot] = []
 
func _ready() -> void:
	for child in get_children():
		if child is RespawnSpot:
			spots.append(child)
			if delay_override >= 0.0:
				child.respawn_delay = delay_override
	set_enabled(enabled)
 
 
func set_enabled(value: bool) -> void:
	enabled = value
	for spot in spots:
		spot.enabled = value
 
func respawn_all() -> void:
	for spot in spots:
		spot.respawn_all()

func fill_empty_spots() -> void:
	for spot in spots:
		spot.fill_empty()
 
