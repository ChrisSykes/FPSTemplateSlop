extends WeaponState

func _on_idle_state_state_processing(_delta: float) -> void:
	if not weapon_controller:
		return

	if Input.is_action_just_pressed("reload") and weapon_controller.can_reload():
		weapon_controller.weapon_state_chart.send_event("onReload")
		return

	if Input.is_action_just_pressed("lmb") and weapon_controller.can_fire():
		weapon_controller.weapon_state_chart.send_event("onFiring")

	if not weapon_controller.has_ammo():
		weapon_controller.weapon_state_chart.send_event("onEmpty")
