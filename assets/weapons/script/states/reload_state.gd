# weapon_reload_state.gd
extends WeaponState

func _on_reload_state_state_entered() -> void:

	weapon_controller.begin_reload()

func _on_reload_state_state_processing(delta: float) -> void:

	if weapon_controller.update_reload(delta):

		weapon_controller.weapon_state_chart.send_event("onIdle")

func _on_reload_state_state_exited() -> void:

	weapon_controller.cancel_reload()
