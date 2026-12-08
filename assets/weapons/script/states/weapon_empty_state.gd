extends WeaponState

func _on_empty_state_state_entered() -> void:
	print("Weapon empty!")

func _on_empty_state_state_processing(delta: float) -> void:
	var wc := weapon_controller
	if wc.can_reload():
		var auto: bool = wc.current_weapon.auto_reload
		if auto or Input.is_action_just_pressed("reload") or Input.is_action_just_pressed("lmb"):
			wc.weapon_state_chart.send_event("onReload")
			return
	# No reserve: stay empty (play dry-fire click on lmb here if you like)
