extends WeaponState

func _on_empty_state_state_entered() -> void:
	print("Weapon empty!")


#func _on_empty_state_state_processing(delta: float) -> void:
	#if Input.is_action_just_pressed("jump") and weapon_controller.current_ammo <= 0:
		#print("Reload the weapon!")
		#weapon_controller.reload_weapon()
		#weapon_controller.weapon_state_chart.send_event("onIdle")
		#print("Weapon reloaded!")
