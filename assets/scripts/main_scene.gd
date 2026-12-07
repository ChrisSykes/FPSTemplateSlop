extends Node

@onready var ui: UIManager = $Managers/GUIManager
@onready var player := $PlayerController

func _ready() -> void:	
	await get_tree().process_frame
	
	ui.bind_health(player.get_node("HealthComponent"))
	ui.bind_weapons(Managers.weapon_manager)
