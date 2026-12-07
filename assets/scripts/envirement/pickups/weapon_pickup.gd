class_name WeaponPickup extends BasePickup

@export var weapon_slot : int
@export var weapon_resource : Weapon

func can_pickup(player: PlayerController) -> bool:
	var weapon_data = Managers.weapon_manager.weapons[weapon_slot]
	
	return not weapon_data.unlocked or weapon_data.ammo < weapon_resource.max_ammo

func apply_pickup(player: PlayerController) -> void:
	
	var weapon_data = Managers.weapon_manager.weapons[weapon_slot]
	
	if weapon_data.unlocked:
		Managers.weapon_manager.refill_ammo(weapon_slot)
		#weapon_data.ammo = weapon_resource.max_ammo
		print("Ammo refilled: ", weapon_resource.weapon_name)
	else:
		Managers.weapon_manager.unlock_weapon(weapon_slot, weapon_resource)
		Managers.weapon_manager.switch_to_slot(weapon_slot)
		print("Weapon Unlocked: ", weapon_resource.weapon_name)
