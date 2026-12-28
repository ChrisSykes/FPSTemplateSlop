extends WeaponState


func _on_empty_state_state_entered() -> void:
	print("Weapon empty!")

func _on_empty_state_state_processing(_delta: float) -> void:	
	if weapon_controller.can_reload():
		var auto: bool = weapon_controller.current_weapon.auto_reload
		if auto or Input.is_action_just_pressed("reload"):
			weapon_controller.weapon_state_chart.send_event("onReload")
			return
	if Input.is_action_just_pressed("lmb"):
		weapon_controller.play_dry_fire()
