class_name WeaponPickup extends BasePickup

@export var weapon_slot : int
@export var weapon_resource : Weapon
## Reserve ammo given when you already own the weapon. 0 = one magazine's worth.
@export var ammo_amount : int = 0

func can_pickup(player: PlayerController) -> bool:
		# Safety check: bad setup shouldn't crash the game
	if weapon_resource == null or not Managers.weapon_manager.weapons.has(weapon_slot):
		return false
	var weapon_data = Managers.weapon_manager.weapons[weapon_slot]

	# Always pick up if not owned, otherwise only if reserve isn't full
	return not weapon_data.unlocked or weapon_data.reserve_ammo < weapon_resource.max_reserve_ammo

func apply_pickup(player: PlayerController) -> void:
	var weapon_data = Managers.weapon_manager.weapons[weapon_slot]

	if weapon_data.unlocked:
		var amount := ammo_amount if ammo_amount > 0 else weapon_resource.max_ammo
		var added = Managers.weapon_manager.add_reserve_ammo(weapon_slot, amount)
		print("Ammo picked up: ", weapon_resource.weapon_name, " +", added)
	else:
		Managers.weapon_manager.unlock_weapon(weapon_slot, weapon_resource)
		Managers.weapon_manager.switch_to_slot(weapon_slot)
		print("Weapon Unlocked: ", weapon_resource.weapon_name)
		
