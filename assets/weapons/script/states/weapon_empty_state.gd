extends WeaponState

func _on_empty_state_state_entered() -> void:
	print("Weapon empty!")

func _on_empty_state_state_processing(delta: float) -> void:
	var weapon_controller := weapon_controller
	if weapon_controller.can_reload():
		var auto: bool = weapon_controller.current_weapon.auto_reload
		if auto or Input.is_action_just_pressed("reload") or Input.is_action_just_pressed("lmb"):
			weapon_controller.weapon_state_chart.send_event("onReload")
			return
	# No reserve: stay empty (play dry-fire click on lmb here if you like)
