class_name WeaponController extends Node

@export var player: PlayerController
@export var camera : Camera3D
@export var audio_player: AudioStreamPlayer
@export var tracer_scene: PackedScene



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

var _anim_player: AnimationPlayer
var _idle_delay_timer: float = -1.0   # -1 = nothing pending

var current_weapon: Weapon
var current_weapon_model: Node3D
var muzzle: Node3D
var _shots_fired: int = 0
var can_fire_next: bool = true
var fire_rate_timer: float = 0.0

var base_weapon_position: Vector3
var base_weapon_rotation: Vector3

var is_reloading: bool = false
var _reload_timer: float = 0.0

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
	
	if _idle_delay_timer > 0.0:
		_idle_delay_timer -= delta
		if _idle_delay_timer <= 0.0:
			_idle_delay_timer = -1.0
			play_idle()
	
	apply_offsets(delta)
	_update_idle_sway(delta)
		
		
		
func _find_muzzle(model: Node) -> Node3D:
	for muzzle_name in ["Muzzle", "MuzzlePoint"]:
		var found := model.find_child(muzzle_name, true, false) as Node3D
		if found:
			return found
	return null

func spawn_weapon_model():
	if current_weapon_model:
		current_weapon_model.queue_free()
		muzzle = null
		
	if current_weapon.weapon_model:
		current_weapon_model = current_weapon.weapon_model.instantiate()
		weapon_model_parent.add_child(current_weapon_model)

		
		muzzle = _find_muzzle(current_weapon_model)
		print("muzzle lookup: ", muzzle)
		if muzzle == null:
			push_warning("%s: no node named 'Muzzle' in weapon model" % current_weapon.weapon_name)

		base_weapon_rotation = current_weapon_model.rotation
		current_weapon_model.position = current_weapon.weapon_position
		base_weapon_position = current_weapon.weapon_position
		_setup_animation_player()
		queue_idle()

func can_fire () -> bool: 
	var weapon_data = Managers.weapon_manager.weapons[Managers.weapon_manager.current_slot]
	return weapon_data.ammo > 0 and can_fire_next and not is_reloading

func fire_weapon() -> void: 
	if can_fire(): 
		Managers.weapon_manager.use_ammo(Managers.weapon_manager.current_slot)
		_play_sound(current_weapon.fire_sound)
		var interval := 1.0 / current_weapon.fire_rate
		var played: bool
		if current_weapon.fit_fire_animation:
			# only speed up: a short fire animation shouldn't be stretched slow
			played = play_animation_fit(current_weapon.fire_animation, interval, false)
		else:
			played = play_animation(current_weapon.fire_animation)
		if not played:
			queue_idle()

		#fire cooldown
		can_fire_next = false
		fire_rate_timer = 1.0 / current_weapon.fire_rate

		if current_weapon.is_hitscan:
			_perform_hitscan()
		else: 
			_spawn_projectile()
	elif not has_ammo():
		_play_sound(current_weapon.empty_sound)

func _perform_hitscan() -> void:
	if not camera:
		print("No Camera assigned")
		return

	var space_state = camera.get_world_3d().direct_space_state
	var from = camera.global_position

	var pellet_spread := 0.0
	if current_weapon.pellet_count > 1:
		pellet_spread = current_weapon.spread_angle

	for i in current_weapon.pellet_count:
		var direction = _get_spread_direction(pellet_spread)
		var to = from + direction * current_weapon.range

		var query = PhysicsRayQueryParameters3D.create(from, to)
		query.collide_with_areas = true
		var result = space_state.intersect_ray(query)
		
		var end_point: Vector3 = to
		if result:
			end_point = result.position
			_spawn_impact_marker(result.position, result.normal)
			_apply_damage_to_target(result.collider)
		_spawn_tracer(end_point)
		
func _spawn_tracer(end_point: Vector3) -> void:
	if not current_weapon.tracer_enabled:
		return
		
	if tracer_scene == null:
		return

	var start: Vector3 = muzzle.global_position if is_instance_valid(muzzle) else camera.global_position
	var tracer := tracer_scene.instantiate() as Node3D
	get_tree().current_scene.add_child(tracer)  # add to tree first
	tracer.setup(start, end_point)
	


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

func _spawn_impact_marker(position: Vector3, normal: Vector3) -> void:	
	
	var bullet_hole : Decal = bullet_hole_scene.instantiate()
	get_tree().current_scene.add_child(bullet_hole)
	ImpactEffect.spawn(get_tree().current_scene, position, normal)
	bullet_hole.global_position = position	
	get_tree().create_timer(2.0).timeout.connect(bullet_hole.queue_free)

func _spawn_projectile() -> void:
	if not current_weapon.projectile_scene:
		print("No Projectile Scene Assigned!")
		return

	if not camera:
		print("No Camera Assigned!")
		return

	var pellet_spread := 0.0
	if current_weapon.pellet_count > 1:
		pellet_spread = current_weapon.spread_angle

	for i in current_weapon.pellet_count:
		var projectile = current_weapon.projectile_scene.instantiate() as Projectile
		get_tree().current_scene.add_child(projectile)

		projectile.global_position = camera.global_position

		var direction = _get_spread_direction(pellet_spread)
		var velocity = direction * current_weapon.projectile_speed

		#face the actual travel direction not the camera forward
		projectile.look_at(projectile.global_position + direction, Vector3.UP)
		projectile.setup(velocity, current_weapon.damage)
	
func _get_spread_direction(pellet_spread: float = 0.0) -> Vector3:
	var basis = camera.global_transform.basis
	var forward = -basis.z

	var accuracy_spread = (100.0 - current_weapon.accuracy) / 1000.0
	var total_spread_x = randf_range(-accuracy_spread, accuracy_spread)
	var total_spread_y = randf_range(-accuracy_spread, accuracy_spread)

	# Extra per-pellet spread (shotguns)
	if pellet_spread > 0.0:
		total_spread_x += randf_range(-pellet_spread, pellet_spread)
		total_spread_y += randf_range(-pellet_spread, pellet_spread)

	# basis.x = camera right, basis.y = camera up
	var direction = forward + basis.x * total_spread_x + basis.y * total_spread_y
	return direction.normalized()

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
	
func can_reload() -> bool:
	return not is_reloading and Managers.weapon_manager.can_reload()

func begin_reload() -> void:
	
	if not can_reload():
		weapon_state_chart.send_event("onIdle")
		return
	is_reloading = true
	_reload_timer = current_weapon.reload_time
	# TODO: play reload animation / current_weapon.reload_sound here
	if current_weapon.fit_reload_animation:
		play_animation_fit(current_weapon.reload_animation, current_weapon.reload_time)
	else:
		play_animation(current_weapon.reload_animation)
	_play_sound(current_weapon.reload_sound)

## Called every frame by ReloadState. Returns true when the reload completed.
func update_reload(delta: float) -> bool:
	if not is_reloading:
		return true
	_reload_timer -= delta
	if _reload_timer <= 0.0:
		Managers.weapon_manager.finish_reload()
		is_reloading = false
		queue_idle()
		return true
	return false

## Called when leaving ReloadState. No-op if the reload already finished.
func cancel_reload() -> void:
	if is_reloading:
		is_reloading = false
		_reload_timer = 0.0
		# TODO: stop reload animation / sound
		queue_idle()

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
	get_tree().call_group("crosshair", "show_hit_marker", zone == Hitbox.Zone.HEAD)
	match zone:
		Hitbox.Zone.HEAD:
			print("Headshot!")
			# crosshair.show_hit_marker(true)
		Hitbox.Zone.TORSO:
			print("TORSO!")
			# crosshair.show_hit_marker()
			pass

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
	

func _setup_animation_player() -> void:
	_anim_player = null
	if not current_weapon_model:
		return
	var players := current_weapon_model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	_anim_player = players[0]
	_anim_player.animation_finished.connect(_on_animation_finished)
## Plays an animation by name. Speed is reset every call so a stretched
## reload speed never leaks into idle.
func play_animation(anim: StringName, speed: float = 1.0) -> bool:
	if not _anim_player or anim == &"" or not _anim_player.has_animation(anim):
		return false
	_idle_delay_timer = -1.0              # something is playing, cancel pending idle
	var restart := _anim_player.current_animation == anim
	_anim_player.speed_scale = speed
	_anim_player.play(anim, 0.1)
	if restart:
		_anim_player.seek(0.0, true)
	return true
#tobe deleted: 
#func _play_weapon_animation(anim_name: StringName) -> void:
	#if not current_weapon_model:
		#return
	#var anim_player := current_weapon_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	#if anim_player and anim_player.has_animation(anim_name):
		#anim_player.play(anim_name)

func play_animation_fit(anim: StringName, duration: float, allow_slow: bool = true) -> bool:
	if not _anim_player or anim == &"" or not _anim_player.has_animation(anim):
		return false
	var length := _anim_player.get_animation(anim).length
	var speed := length / maxf(duration, 0.01)
	if not allow_slow:
		speed = maxf(speed, 1.0)
	return play_animation(anim, speed)

## Starts the idle animation immediately (called when the delay has elapsed).
func play_idle() -> void:
	if not current_weapon:
		return
	var anim := current_weapon.idle_animation
	if play_animation(anim, current_weapon.idle_animation_speed):
		_anim_player.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
		
func queue_idle() -> void:
	if not current_weapon:
		return
	var anim := current_weapon.idle_animation
	if _anim_player and anim != &"" and _anim_player.has_animation(anim):
		_anim_player.speed_scale = 1.0
		_anim_player.play(anim)
		_anim_player.seek(0.0, true)
		_anim_player.pause()
	_idle_delay_timer = current_weapon.idle_animation_delay
	
func _on_animation_finished(anim_name: StringName) -> void:
	# After any one-shot (fire, reload...) wait, then idle
	if current_weapon and anim_name != current_weapon.idle_animation and not is_reloading:
		queue_idle()
