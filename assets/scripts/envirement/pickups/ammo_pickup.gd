class_name AmmoPickup extends BasePickup

@export var weapon_slot : int = 2
@export var ammo_ammount: int = 10   # reserve ammo added (name kept so your scenes don't break)

func can_pickup(player: PlayerController) -> bool:
	var weaponmanager = Managers.weapon_manager
	if not weaponmanager.weapons.has(weapon_slot):
		return false

	var weapon_data: weaponData = weaponmanager.weapons[weapon_slot]
	if not weapon_data.unlocked or weapon_data.weapon == null:
		print("Weapon not unlocked")
		return false

	# Only pick up if reserve isn't already full
	return weapon_data.reserve_ammo < weapon_data.weapon.max_reserve_ammo

func apply_pickup(player: PlayerController) -> void:
	var weaponmanager = Managers.weapon_manager
	var weapon_data: weaponData = weaponmanager.weapons[weapon_slot]

	var added: int = weaponmanager.add_reserve_ammo(weapon_slot, ammo_ammount)

	print("Picked up ", added, " ammo for ", weapon_data.weapon.weapon_name)

func interact(player: Node) -> void:
	if can_pickup(player):
		apply_pickup(player)
		queue_free()
