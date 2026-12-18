class_name Weapon extends Resource


@export var weapon_name: String = ""

@export_group("Ammo")
@export var max_ammo: int = 12
@export var max_reserve_ammo: int = 96
@export var starting_reserve_ammo: int = 48
@export var reload_time: float = 1.5
@export var auto_reload: bool = true 


@export_group("Combat")
@export var damage: float = 25
@export var fire_rate: float = 2.0
@export var is_automatic: bool = false
@export var range : float = 25

@export_range(0, 100) var accuracy: int = 100


@export var projectile_speed: float = 50.0 
@export var is_hitscan: bool = true
@export var weapon_model: PackedScene
@export var projectile_scene: PackedScene
@export var tracer_enabled: bool = true
@export var pellet_count: int = 0
@export var spread_angle: float = 0.0 

@export var weapon_position: Vector3 = Vector3(0.2, -0.2, -0.3)
@export_group("Recoil")
@export var recoil_profile: RecoilProfile
@export_group("ADS")
@export var can_ads: bool = true       
@export var ads_position: Vector3
@export var ads_sight_distance: float = 0.3
@export var ads_fov_delta: float = 20.0
@export var ads_speed: float = 12.0
@export var ads_spread_multiplier: float = 0.4

@export_group("Audio")
@export var fire_sound: AudioStream
@export var empty_sound: AudioStream
@export var switching_sound: AudioStream
@export var reload_sound: AudioStream

@export_group("Animation")
@export var fit_fire_animation: bool = true     # fire anim is sped up to fit 1 / fire_rate
@export var fit_reload_animation: bool = true   # reload anim is stretched to reload_time
@export_range(0.05, 2.0, 0.05) var idle_animation_speed: float = 0.5
@export var idle_animation_delay: float = 4.0 
@export var fire_animation: StringName = &"Animations/fire"
@export var reload_animation: StringName = &"Animations/reload"
@export var idle_animation: StringName = &"Animations/idle"
