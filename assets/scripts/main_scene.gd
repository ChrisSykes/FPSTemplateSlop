extends Node

@onready var ui: UIManager = $Managers/GUIManager
@onready var player := $PlayerController

func _ready() -> void:
	await get_tree().process_frame

	var health = player.get_node_or_null("HealthComponent")
	if health:
		ui.bind_health(health)
	else:
		push_error("main_scene: PlayerController has no child named 'HealthComponent'")
