class_name UIManager extends Node

@export var damage_feedback : DamageFeedback
@onready var hp_bar: ProgressBar = %HPBar
@onready var ammo_label: Label = $GeneralUI/AmmoLabel
@onready var hp_label: Label = $GeneralUI/HPLabel

var _weapon_manager: WeaponManager

func _ready() -> void:
	_style_bar(hp_bar, Color.RED, Color(0.15, 0.0, 0.0, 0.8))
	_bind_when_available()
	_bind_health_when_available()

func _bind_health_when_available() -> void:
	var tries := 0
	var health: HealthComponent = null
	while health == null:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			health = player.find_child("HealthComponent", true, false) as HealthComponent
		if health:
			break
		tries += 1
		if tries > 300:
			push_error("UIManager: player HealthComponent not found (is the player in group 'player'?)")
			return
		await get_tree().process_frame
	bind_health(health)

func _style_bar(bar: ProgressBar, fill_color: Color, bg_color: Color) -> void:
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(250, 28)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(6)

	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.set_corner_radius_all(6)
	bg.set_border_width_all(2)
	bg.border_color = Color.BLACK

	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)

func _bind_when_available() -> void:
	var tries := 0
	while Managers.weapon_manager == null:
		tries += 1
		if tries > 300:
			push_error("UIManager: Managers.weapon_manager was never assigned")
			return
		await get_tree().process_frame
	bind_weapons(Managers.weapon_manager)

func bind_weapons(manager: WeaponManager) -> void:
	if manager == null or _weapon_manager == manager:
		return
	_weapon_manager = manager

	if not manager.ammo_changed.is_connected(_on_ammo_changed):
		manager.ammo_changed.connect(_on_ammo_changed)

	var slot := manager.current_slot
	var d: weaponData = manager.weapons.get(slot)
	if d and d.unlocked and d.weapon:
		_on_ammo_changed(slot, d.ammo, d.reserve_ammo)

func _on_ammo_changed(slot: int, mag: int, reserve: int) -> void:
	if _weapon_manager and slot != _weapon_manager.current_slot:
		return
	ammo_label.text = "%d / %d" % [mag, reserve]

func bind_health(health: HealthComponent) -> void:
	if not health.health_changed.is_connected(_on_health_changed):
		health.health_changed.connect(_on_health_changed)
	_on_health_changed(health.current_health, health.max_health)

func _on_health_changed(current: float, max_value: float) -> void:
	hp_bar.max_value = max_value
	hp_bar.value = current
	hp_label.text = "%d / %d" % [current, max_value]
	
	print("UI health changed: ", current, " / ", max_value)
