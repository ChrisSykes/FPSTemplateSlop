extends WeaponState

func _on_empty_state_state_entered() -> void:
	print("Weapon empty!")
	

func _on_empty_state_state_processing(delta: float) -> void:
	if Input.is_action_just_pressed("lmb") and weapon_controller.can_fire():
		weapon_controller.weapon_state_chart.send_event("onFiring")
		
