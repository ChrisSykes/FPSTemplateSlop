extends PlayerState

func _on_sprinting_state_processing(delta: float) -> void:
	if not Input.is_action_pressed("sprint"):
		player_controller.state_chart.send_event("onWalking")

func _on_sprinting_state_entered() -> void:
	#print("sprint_modifier", player_controller.sprint_modifier)
	#print("sprint_speed", player_controller.sprint_speed)
	player_controller.sprint()
