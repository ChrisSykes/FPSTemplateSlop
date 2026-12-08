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
			
	#if not InputMap.has_action("reload"):
		#InputMap.add_action("reload")
		#var r = InputEventKey.new()
		#r.keycode = KEY_R
		#InputMap.action_add_event("reload", r)
			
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
		#weapon_changed.emit(weapon_data.weapon.weapon_name)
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
	var d: weaponData = weapons.get(slot)
	if not d or not d.weapon:
		return false
	return d.ammo < d.weapon.max_ammo and d.reserve_ammo > 0

## CoD-style: top the mag up to full from reserve (partial if reserve is short).
func finish_reload(slot: int = current_slot) -> void:
	var d: weaponData = weapons.get(slot)
	if not d or not d.weapon:
		return
	var needed := d.weapon.max_ammo - d.ammo
	var taken := mini(needed, d.reserve_ammo)
	d.ammo += taken
	d.reserve_ammo -= taken
	_emit_ammo(slot)

## For pickups. Returns how much was actually added.
func add_reserve_ammo(slot: int, amount: int) -> int:
	var d: weaponData = weapons.get(slot)
	if not d or not d.weapon:
		return 0
	var before := d.reserve_ammo
	d.reserve_ammo = mini(d.reserve_ammo + amount, d.weapon.max_reserve_ammo)
	_emit_ammo(slot)
	return d.reserve_ammo - before

func _emit_ammo(slot: int) -> void:
	var d: weaponData = weapons.get(slot)
	if d:
		ammo_changed.emit(slot, d.ammo, d.reserve_ammo)

func initialize_starting_weapon() -> void:
	for slot in weapons:
		_init_ammo(weapons[slot])
	for slot in range(1, 10):
		if weapons.has(slot) and weapons[slot].unlocked:
			switch_to_slot(slot)
			return
			
#func refill_ammo(slot: int) -> void:
	#if slot in weapons:
		#weapons[slot].ammo = weapons[slot].weapon.max_ammo
		#if slot == current_slot:
			#_emit_ammo(slot)

func unlock_weapon(slot: int, weapon: Weapon) -> void:
	var d: weaponData = weapons[slot]
	d.weapon = weapon
	d.unlocked = true
	d.ammo_initialized = false
	_init_ammo(d)
	_emit_ammo(slot)
	
