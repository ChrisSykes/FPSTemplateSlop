class_name BaseEnemy 
extends CharacterBody3D


@export var enemy_group : Array[String] = [] 

func _ready() -> void:
	for group in enemy_group:
		add_to_group(group)
		print(group)

func on_triggered() -> void:
	#Override in child classes
	pass
