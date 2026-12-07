class_name UIManager extends Node


@onready var hp_bar: ProgressBar = %HPBar
@onready var ammo_bar: ProgressBar = %AmmoBar
@onready var ammo_label: Label = $CanvasLayer/AmmoBar/AmmoLabel
@onready var hp_label: Label = $CanvasLayer/HPBar/HPLabel

func _ready() -> void:
	_style_bar(hp_bar, Color.RED, Color(0.15, 0.0, 0.0, 0.8))
	_style_bar(ammo_bar, Color.ORANGE, Color(0.15, 0.1, 0.0, 0.8))
	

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


func bind_health(health: HealthComponent) -> void:
	health.health_changed.connect(_on_health_changed)
	_on_health_changed(health.current_health, health.max_health)


func bind_weapons(manager: WeaponManager) -> void:
	manager.ammo_changed.connect(_on_ammo_changed)
	
	if manager.weapons.has(manager.current_slot) and manager.weapons[manager.current_slot].unlocked:
		_on_ammo_changed(manager.get_current_ammo(), manager.get_current_max_ammo())


func _on_health_changed(current: float, max_value: float) -> void:
	
	hp_bar.max_value = max_value
	hp_bar.value = current


func _on_ammo_changed(current: int, max_value: int) -> void:
	
	ammo_label.text = "%d / %d" % [current, max_value]
	
	ammo_bar.max_value = max_value
	ammo_bar.value = current
