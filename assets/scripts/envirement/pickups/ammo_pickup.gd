class_name AmmoPickup extends BasePickup

@export var weapon_slot :  int
@export var ammo_ammount: int = 10 


func can_pickup(player: PlayerController) -> bool:	
	var weapon_data = Managers.weapon_manager.weapons[weapon_slot]		
	if weapon_slot not in Managers.weapon_manager.weapons:
		print("Weapon not unlocked")
		return false 	
	return weapon_data.unlocked and weapon_data.ammo < weapon_data.weapon.max_ammo

func apply_pickup(player: PlayerController) -> void:	
	
	var weapon_data = Managers.weapon_manager.weapons[weapon_slot]		
	var space_aviable: int = weapon_data.weapon.max_ammo - weapon_data.ammo	
	var ammo_to_add: int = min(ammo_ammount, space_aviable)
	
	Managers.weapon_manager.add_ammo(weapon_slot, ammo_to_add)
	
	print("Picked up ", ammo_to_add, " ammo for", weapon_data.weapon.weapon_name)
