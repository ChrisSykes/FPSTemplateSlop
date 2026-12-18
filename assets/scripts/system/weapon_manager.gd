class_name WeaponManager extends Node

@export var weapons: Dictionary[int, weaponData] = {}
@export var player: PlayerController

signal ammo_changed(slot: int, mag: int, reserve: int)
#signal weapon_changed(weapon_name: String)

var current_slot: int = 1 
 
func _ready() -> void:
	Managers.weapon_manager = self	
	add_to_group("weapon_manager")
	
	for i in range(1,10):
		var action_name = "weapon_" + str(i)
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
			var event = InputEventKey.new()
			event.keycode = KEY_1 + (i - 1)
			InputMap.action_add_event(action_name, event)
			
	call_deferred("initialize_starting_weapon")
	#call_deferred("_connect_weapon_manager")
	
func _unhandled_input(event: InputEvent) -> void:
	for i in range(1, 10):
		if event.is_action_pressed("weapon_" + str(i)):
			switch_to_slot(i)

func switch_to_slot(slot: int) -> void:
	var weapon_data = weapons.get(slot)	
	if weapon_data and weapon_data.unlocked: 
		current_slot = slot
		player.weapon_controller.switch_weapon(weapon_data)
		#weapon_changeweapon_data.emit(weapon_data.weapon.weapon_name)
		_emit_ammo(slot)
		
func _init_ammo(data: weaponData) -> void:
	if data.ammo_initialized or not data.weapon:
		return
	data.ammo = data.weapon.max_ammo
	data.reserve_ammo = data.weapon.starting_reserve_ammo
	data.ammo_initialized = true

func use_ammo(slot: int, amount: int = 1) -> void:
	if slot in weapons:
		weapons[slot].ammo = max(0, weapons[slot].ammo - amount)
		if slot == current_slot:
			_emit_ammo(slot)

func add_ammo(slot: int, amount: int) -> void:   # for pickups and reload
	if slot in weapons:
		var max_ammo: int = weapons[slot].weapon.max_ammo
		weapons[slot].ammo = min(max_ammo, weapons[slot].ammo + amount)
		if slot == current_slot:
			_emit_ammo(slot)
			
func get_current_ammo() -> int:
	return weapons[current_slot].ammo

func get_reserve_ammo() -> int:
	return weapons[current_slot].reserve_ammo

	
func get_current_max_ammo() -> int:
	return weapons[current_slot].weapon.max_ammo
	
func can_reload(slot: int = current_slot) -> bool:
	var weapon_data: weaponData = weapons.get(slot)
	if not weapon_data or not weapon_data.weapon:
		return false
	return weapon_data.ammo < weapon_data.weapon.max_ammo and weapon_data.reserve_ammo > 0

## CoD-style: top the mag up to full from reserve (partial if reserve is short).
func finish_reload(slot: int = current_slot) -> void:
	var weapon_data: weaponData = weapons.get(slot)
	if not weapon_data or not weapon_data.weapon:
		return
	var needed := weapon_data.weapon.max_ammo - weapon_data.ammo
	var taken := mini(needed, weapon_data.reserve_ammo)
	weapon_data.ammo += taken
	weapon_data.reserve_ammo -= taken
	_emit_ammo(slot)

## For pickups. Returns how much was actually addeweapon_data.
func add_reserve_ammo(slot: int, amount: int) -> int:
	var weapon_data: weaponData = weapons.get(slot)
	if not weapon_data or not weapon_data.weapon:
		return 0
	var before := weapon_data.reserve_ammo
	weapon_data.reserve_ammo = mini(weapon_data.reserve_ammo + amount, weapon_data.weapon.max_reserve_ammo)
	_emit_ammo(slot)
	return weapon_data.reserve_ammo - before

func _emit_ammo(slot: int) -> void:
	var weapon_data: weaponData = weapons.get(slot)
	if weapon_data:
		ammo_changed.emit(slot, weapon_data.ammo, weapon_data.reserve_ammo)

func initialize_starting_weapon() -> void:
	for slot in weapons:
		_init_ammo(weapons[slot])
	for slot in range(1, 10):
		if weapons.has(slot) and weapons[slot].unlocked:
			switch_to_slot(slot)
			return

func unlock_weapon(slot: int, weapon: Weapon) -> void:
	var weapon_data: weaponData = weapons[slot]
	weapon_data.weapon = weapon
	weapon_data.unlocked = true
	weapon_data.ammo_initialized = false
	_init_ammo(weapon_data)
	_emit_ammo(slot)
	
