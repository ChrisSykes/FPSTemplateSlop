class_name WeaponController extends Node

@export var player: PlayerController
@export var camera : Camera3D
@export var audio_player: AudioStreamPlayer

@export var weapon_model_parent: Node3D
@export var weapon_state_chart: StateChart
@export var bullet_hole_scene : PackedScene

@export_group("Visual Juice")
@export var ide_sway : bool = true 
@export var look_sway : bool = true 

@export_group("Idle sway")
@export var idle_sway_frequency: float = 0.8
@export var idle_sway_amplitude: Vector2 = Vector2(0.003, 0.002)
@export var idle_sway_stiffness: float = 40.
@export var idle_sway_damping: float = 6.0

@export_group("Look Sway")
@export var look_lag_divisor: float = 10.0
@export var look_lag_rotation_max: float = 5.0
@export var look_lag_position_scale: float = 0.006

@export_group("Strafe tilt")
@export var strafe_tilt_scale: float = 0.3
@export var strafe_tilt_max: float = 0.08
@export var strafe_tilt_stiffness: float = 80.0
@export var strafe_tilt_damping: float = 10.0

var current_weapon: Weapon
var current_weapon_model: Node3D
var can_fire_next: bool = true
var fire_rate_timer: float = 0.0

var base_weapon_position: Vector3
var base_weapon_rotation: Vector3

#Idle Sway:
var idle_time: float = 0.0
var _idle_x: float = 0.0 
var _idle_y: float = 0.0 
var _idle_x_velocity: float = 0.0
var _idle_y_velocity: float = 0.0

# Look sway: 
var _previous_camera_rotation: Vector3 = Vector3.ZERO
var _camera_rotation_rate: Vector3 = Vector3.ZERO

# Strafe tilt
var _strafe_tilt: float = 0.0
var _strafe_tilt_velocity: float = 0.0

func _ready() -> void: 
	if current_weapon:
		spawn_weapon_model()
		
func _process(delta: float) -> void: 
	if fire_rate_timer > 0:
		fire_rate_timer -= delta
		if fire_rate_timer <= 0: 
			can_fire_next = true
	
	apply_offsets(delta)
	#_update_idle_sway(delta)
		
func spawn_weapon_model():
	if current_weapon_model:
		current_weapon_model.queue_free()
		 
	if current_weapon.weapon_model:
		current_weapon_model = current_weapon.weapon_model.instantiate()
		weapon_model_parent.add_child(current_weapon_model)
		
		#Store the rotation the scene was authored with
		base_weapon_rotation = current_weapon_model.rotation
		current_weapon_model.position = current_weapon.weapon_position
		
		#Store base position for offset calculations
		base_weapon_position = current_weapon.weapon_position
		#base_weapon_rotation = Vector3.ZERO

func can_fire () -> bool: 
	var weapon_data = Managers.weapon_manager.weapons[Managers.weapon_manager.current_slot]
	return weapon_data.ammo > 0 and can_fire_next

func fire_weapon() -> void: 
	if can_fire(): 
		Managers.weapon_manager.use_ammo(Managers.weapon_manager.current_slot)
		_play_sound(current_weapon.fire_sound)
		_play_weapon_animation(current_weapon.fire_animation)

		#fire cooldown
		can_fire_next = false
		fire_rate_timer = 1.0 / current_weapon.fire_rate

		if current_weapon.is_hitscan:
			_perform_hitscan()
		else: 
			_spawn_projectile()
	#elif not has_ammo():
		#_play_sound(current_weapon.empty_sound)

func _perform_hitscan() -> void: 
	if not camera: 
		print("No Camera assigned")
		return
	
	var space_state = camera.get_world_3d().direct_space_state
	var from = camera.global_position
	var accuracy_spread = (100 - current_weapon.accuracy) / 1000.0
	
	for i in current_weapon.pellet_count:

		var forward = -camera.global_transform.basis.z

		#add rng accuracy
		var accuracy_x = randf_range(-accuracy_spread, accuracy_spread)
		var accuracy_y = randf_range(-accuracy_spread, accuracy_spread)
		var direction = forward + Vector3(accuracy_x, accuracy_y, 0) * camera.global_transform.basis
		
		if current_weapon.pellet_count > 1:
			var spread_x = randf_range(-current_weapon.spread_angle, current_weapon.spread_angle)
			var spread_y = randf_range(-current_weapon.spread_angle, current_weapon.spread_angle)
			direction += Vector3(spread_x, spread_y, 0) * camera.global_transform.basis
			
			
		var to = from + direction * current_weapon.range	
		var query = PhysicsRayQueryParameters3D.create(from, to)
		query.collide_with_areas = true
		var result = space_state.intersect_ray(query)	
		if result: 
			print("RAY HIT: ", result.collider.name, 
			" | class: ", result.collider.get_class(), 
			" | is Hitbox: ", 
			result.collider is Hitbox
			)
			#print("Hit: ", result.collider.name, " at ", result.position)
			_spawn_impact_marker(result.position)
			_apply_damage_to_target(result.collider)
			
func _apply_hitscan_damage(collider: Object) -> void:
	if collider is Hitbox:
		var zone = collider.take_hit(current_weapon.damage)
		match zone:
			Hitbox.Zone.HEAD:
				print("Headshot!")
				# crosshair.show_hit_marker(true)
			Hitbox.Zone.TORSO:
				print("Torso hit")
				# crosshair.show_hit_marker()
	else:
		_apply_damage_to_target(collider) 
# old marker with mesh box 
#func _spawn_impact_marker(position: Vector3):
	#var marker = MeshInstance3D.new()
	#var box = BoxMesh.new()
	#box.size = Vector3(0.1, 0.1, 0.1)
	#marker.mesh = box
	#
	#var material = StandardMaterial3D.new()
	#material.albedo_color = Color.RED
	#marker.set_surface_override_material(0, material)
	#
	#get_tree().current_scene.add_child(marker)
	#marker.global_position = position
	#
	#get_tree().create_timer(2.0).timeout.connect(marker.queue_free)

func _spawn_impact_marker(position: Vector3):	
	
	var bullet_hole : Decal = bullet_hole_scene.instantiate()
	get_tree().current_scene.add_child(bullet_hole)
	bullet_hole.global_position = position
	
	get_tree().create_timer(2.0).timeout.connect(bullet_hole.queue_free)

func _spawn_projectile() -> void: 
	if not current_weapon.projectile_scene: 
		print("No Projectile Secene Assigned!")
		return
	
	if not camera: 
		print("No Camera Assigned!")
		return
		
	var projectile = current_weapon.projectile_scene.instantiate() as Projectile
	get_tree().current_scene.add_child(projectile)
	
	#where projectile spawn
	projectile.global_position = camera.global_position
	
	var accuracy_spread = (100 - current_weapon.accuracy) / 1000.0
	# Calculate dir and velo
	var forward = -camera.global_transform.basis.z
	
	#add rng accuracy
	var accuracy_x = randf_range(-accuracy_spread, accuracy_spread)
	var accuracy_y = randf_range(-accuracy_spread, accuracy_spread)
	var direction = forward + Vector3(accuracy_x, accuracy_y, 0) * camera.global_transform.basis
	
	var velocity = direction * current_weapon.projectile_speed
	projectile.look_at(projectile.global_position + forward, Vector3.UP)
	
	projectile.setup(velocity, current_weapon.damage)

func switch_weapon(weapon_data: weaponData) -> void: 
	current_weapon = weapon_data.weapon
	
	if current_weapon_model:
		current_weapon_model.queue_free()
	spawn_weapon_model()
	
	weapon_state_chart.send_event("onIdle")
	
	print(current_weapon.weapon_name)
	
func has_ammo() -> bool:
	var weapon_data = Managers.weapon_manager.weapons[Managers.weapon_manager.current_slot]
	return weapon_data.ammo > 0

func _apply_damage_to_target(target: Object) -> void:
	# Enemy body part: hitbox handles zone, multiplier and instant kill
	if target is Hitbox:
		var zone = target.take_hit(current_weapon.damage, owner)
		_on_hit_zone(zone)
		return

	# Anything else with a health component (props, turrets, etc.)
	var health_component = target.get_node_or_null("HealthComponent")
	if health_component and health_component.has_method("take_damage"):
		health_component.take_damage(current_weapon.damage, owner)
		_on_hit_zone(Hitbox.Zone.TORSO)
		
func _on_hit_zone(zone: Hitbox.Zone) -> void:
	match zone:
		Hitbox.Zone.HEAD:
			print("Headshot!")
			# crosshair.show_hit_marker(true)
		Hitbox.Zone.TORSO:
			print("TORSO!")
			# crosshair.show_hit_marker()
			pass
#old way: 	
#func _apply_damage_to_target(target: Node3D) -> void: 
	#var health_component = target.get_node_or_null("HealthComponent")
	#
	#if health_component and health_component.has_method("take_damage"):
		#
		#health_component.take_damage(current_weapon.damage, owner)
		

func _update_idle_sway(delta: float) -> Vector3:  
	if not current_weapon_model:
		return Vector3.ZERO
		
	idle_time += delta
	
	var speed = Vector2(player.velocity.x, player.velocity.z).length()
	var target_x := 0.0
	var target_y := 0.0
	
	if speed < 0.1:	
		target_x = sin(idle_time * idle_sway_frequency) * idle_sway_amplitude.x
		target_y = sin(idle_time * idle_sway_frequency * 0.618) * idle_sway_amplitude.y
	
	var result_x = SpringUtil.apply(
		_idle_x,
		_idle_x_velocity,
		target_x,
		idle_sway_stiffness,
		idle_sway_damping,
		delta
	)
	_idle_x = result_x.x
	_idle_x_velocity = result_x.y
	
	var result_y = SpringUtil.apply(
		_idle_y,
		_idle_y_velocity,
		target_y,
		idle_sway_stiffness,
		idle_sway_damping,
		delta
	)
	_idle_y = result_y.x
	_idle_y_velocity = result_y.y
	
	var idle_offset = Vector3(_idle_x,_idle_y, 0.0)
	
	
	return idle_offset
	
func _update_look_sway(delta: float) -> Vector3: 
	if not camera:
		return Vector3.ZERO
	
	#get current camera rotation	
	var cam_rotation = camera.global_position
	var rotation_delta = cam_rotation - _previous_camera_rotation
	_previous_camera_rotation = cam_rotation
	
	var max_rad = deg_to_rad(look_lag_rotation_max)
	rotation_delta.x = clamp(rotation_delta.x, -max_rad, max_rad)
	rotation_delta.y = clamp(rotation_delta.y, -max_rad, max_rad)
	rotation_delta.z = 0.0
	
	#smooth the rotation rate (frame-rate independent)
	var interp_speed = (1.0 / delta ) / look_lag_divisor
	_camera_rotation_rate = _camera_rotation_rate.lerp(rotation_delta, clamp(interp_speed * delta, 0.0, 1.0))
	
	
	var norm_pitch = _camera_rotation_rate.x / max_rad if max_rad > 0.0 else 0.0
	var norm_yaw = _camera_rotation_rate.y / max_rad if max_rad > 0.0 else 0.0
	
	var look_position = Vector3(
		norm_yaw * look_lag_position_scale,
		norm_pitch * -look_lag_position_scale,
		0.0
	)
	return look_position
	
func _update_strafe_tilt(delta: float) -> float:
	if not player or not camera: 
		return 0.0 
	#convert player velocity to camera-local space 
	var local_velocity = camera.global_transform.basis.inverse() * player.velocity
	
	#get gorizontal movement (x and z in local space)
	var xz = Vector2(local_velocity.x, local_velocity.z)
	var xz_speed = xz.length()
	
	#calculate lateral fraction (how much is sideways vs forward)
	var lateral_fraction = abs(xz.x) / xz_speed if xz_speed > 0.1 else 0.0
	
	#calculate tilt target
	var tilt_target = clamp(
		-local_velocity.x * lateral_fraction * strafe_tilt_scale,
		-strafe_tilt_max,
		strafe_tilt_max
	)
	
	#apply spring
	var result = SpringUtil.apply(
		_strafe_tilt, 
		_strafe_tilt_velocity,
		tilt_target,
		strafe_tilt_stiffness,
		strafe_tilt_damping,
		delta
	)
	_strafe_tilt = result.x
	_strafe_tilt_velocity = result.y
	
	return _strafe_tilt
	
func apply_offsets(delta) -> void:
	var idle_offset = _update_idle_sway(delta) if ide_sway else Vector3.ZERO
	var look_offset = _update_look_sway(delta) if look_sway else Vector3.ZERO
	
	var strafe_tilt = Vector3(0.0, 0.0, _update_strafe_tilt(delta))
	
	current_weapon_model.position = base_weapon_position + idle_offset + look_offset
	current_weapon_model.rotation = base_weapon_rotation  + strafe_tilt

func _play_sound(stream: AudioStream, pitch_variation: float = 0.05) -> void:
	if not stream or not audio_player:
		return
	audio_player.stream = stream
	audio_player.pitch_scale = randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
	audio_player.play()
	
func _play_weapon_animation(anim_name: StringName) -> void:
	if not current_weapon_model:
		return
	var anim_player := current_weapon_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player and anim_player.has_animation(anim_name):
		anim_player.play(anim_name)
