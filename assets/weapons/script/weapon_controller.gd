class_name WeaponController extends Node

@export var player: PlayerController
@export var camera : Camera3D
@export var audio_player: AudioStreamPlayer
@export var tracer_scene: PackedScene

@export var weapon_model_parent: Node3D
@export var weapon_state_chart: StateChart
@export var bullet_hole_scene : PackedScene

@export var recoil: RecoilController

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

signal aiming_changed(aiming: bool)
@export_range(0.0, 1.0, 0.01) var gun_volume: float = 0.3

@export_group("ADS")
@export var hold_to_aim: bool = true
@export var action_ads: StringName = &"rmb"
@export_range(0.0, 1.0) var ads_sway_multiplier: float = 0.25


var is_aiming: bool = false
var _ads_blend: float = 0.0
var _hip_fov: float
var _ads_point: Node3D
var _sight_offset: Vector3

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

const SFX_POOL_SIZE := 50

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index := 0
var volume_db: float = -15.0
var _base_volume_db := -15.0


func _ready() -> void: 
	_build_sfx_pool()
	if current_weapon:
		spawn_weapon_model()
	
	if camera:
		_hip_fov = camera.fov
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
	
	_update_ads(delta)
	apply_offsets(delta)
	#_update_idle_sway(delta)
	
func can_aim() -> bool:
	return current_weapon != null and current_weapon.can_ads and not is_reloading

func set_aiming(value: bool) -> void:
	if value and not can_aim():
		return
	if is_aiming == value:
		return
	is_aiming = value
	aiming_changed.emit(is_aiming)
	get_tree().call_group("crosshair", "set_aiming", is_aiming)
	_update_idle_animation_for_ads()
	
func _update_idle_animation_for_ads() -> void:
	if not _anim_player or not current_weapon:
		return
	var idle := current_weapon.idle_animation
	if is_aiming:
		_idle_delay_timer = -1.0
		if _anim_player.current_animation == idle:
			_anim_player.seek(0.0, true)
			_anim_player.pause()
	else:
		if not _anim_player.is_playing() or _anim_player.current_animation == idle:
			queue_idle()
func _unhandled_input(event: InputEvent) -> void:
	if not hold_to_aim and event.is_action_pressed(action_ads):
		set_aiming(not is_aiming)

func _update_ads(delta: float) -> void:
	if hold_to_aim:
		set_aiming(Input.is_action_pressed(action_ads))
	if is_aiming and not can_aim():
		set_aiming(false)

	var target := 1.0 if is_aiming else 0.0
	var speed := current_weapon.ads_speed if current_weapon else 12.0
	_ads_blend = lerpf(_ads_blend, target, 1.0 - exp(-speed * delta))
	if absf(_ads_blend - target) < 0.001:
		_ads_blend = target

	if camera and current_weapon:
		camera.fov = lerpf(_hip_fov, _hip_fov - current_weapon.ads_fov_delta, _ads_blend)
		
func _get_ads_position() -> Vector3:
	if not is_instance_valid(_ads_point) or not camera:
		return current_weapon.ads_position
	var target_global: Vector3 = camera.global_position - camera.global_transform.basis.z * current_weapon.ads_sight_distance
	return weapon_model_parent.to_local(target_global) - _sight_offset
		
func _find_muzzle(model: Node) -> Node3D:
	for muzzle_name in ["Muzzle", "MuzzlePoint"]:
		var found := model.find_child(muzzle_name, true, false) as Node3D
		if found:
			return found
	return null

func spawn_weapon_model():
	if current_weapon_model:
		current_weapon_model.queue_free()
		current_weapon_model = null   # important, see below
		muzzle = null
		_ads_point = null

	if current_weapon and current_weapon.weapon_model:
		current_weapon_model = current_weapon.weapon_model.instantiate()
		weapon_model_parent.add_child(current_weapon_model)

		muzzle = _find_muzzle(current_weapon_model)
		if muzzle == null:
			push_warning("%s: no node named 'Muzzle' in weapon model" % current_weapon.weapon_name)

		base_weapon_rotation = current_weapon_model.rotation
		current_weapon_model.position = current_weapon.weapon_position
		base_weapon_position = current_weapon.weapon_position

		_ads_point = current_weapon_model.find_child("ADSPoint", true, false) as Node3D
		if _ads_point:
			print("ADSPoint path: ", current_weapon_model.get_path_to(_ads_point))
			print("ADSPoint local pos: ", _ads_point.position)
			print("ADSPoint parent: ", _ads_point.get_parent().name, " scale: ", _ads_point.get_parent().scale)
			var sight_in_parent: Vector3 = weapon_model_parent.to_local(_ads_point.global_position)
			_sight_offset = sight_in_parent - current_weapon_model.position
		else:
			push_warning("%s: no 'ADSPoint' marker, using ads_position" % current_weapon.weapon_name)

		_setup_animation_player()
		queue_idle()
		

func can_fire () -> bool: 
	var weapon_data = Managers.weapon_manager.weapons[Managers.weapon_manager.current_slot]
	return weapon_data.ammo > 0 and can_fire_next and not is_reloading

func fire_weapon() -> void: 
	if can_fire(): 
		Managers.weapon_manager.use_ammo(Managers.weapon_manager.current_slot)
		
		var interval := 1.0 / current_weapon.fire_rate
		var played: bool
		if current_weapon.fit_fire_animation:
			_play_sound(current_weapon.fire_sound, 0.0, 0.0, 0.0)
			# only speed up: a short fire animation shouldn't be stretched slow
			played = play_animation_fit(current_weapon.fire_animation, interval, false)
		else:
			played = play_animation(current_weapon.fire_animation)
		if not played:
			queue_idle()


		#fire cooldown
		can_fire_next = false
		fire_rate_timer = interval + clampf(fire_rate_timer, -interval, 0.0)

		if current_weapon.is_hitscan:
			_perform_hitscan()
		else: 
			_spawn_projectile()
		_apply_recoil()
		
func play_dry_fire() -> void:
	_play_sound(current_weapon.empty_sound, 0.0, 0.0, 0.0)
	
func _apply_recoil() -> void:
	print("apply_recoil | recoil: ", recoil, " | profile: ", current_weapon.recoil_profile)
	if recoil == null or current_weapon.recoil_profile == null:
		return
	# Optional: reduce recoil while aiming
	var ads_mult := lerpf(1.0, 0.6, _ads_blend)
	recoil.apply_kick(current_weapon.recoil_profile, ads_mult)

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
	var ads_mult := lerpf(1.0, current_weapon.ads_spread_multiplier, _ads_blend)

	var accuracy_spread = (100.0 - current_weapon.accuracy) / 1000.0
	pellet_spread *= ads_mult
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
	set_aiming(false)
	_ads_blend = 0.0
	if recoil:
		recoil.reset()
	if camera:
		camera.fov = _hip_fov
		
	current_weapon = weapon_data.weapon
	
	#if current_weapon_model:
		#current_weapon_model.queue_free()
	spawn_weapon_model()	
	weapon_state_chart.send_event("onIdle")
	
	#print(current_weapon.weapon_name)
	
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
	set_aiming(false)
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
			
func get_damage() -> float:
	return current_weapon.damage

func get_fire_rate() -> float:
	return current_weapon.fire_rate

func get_reload_time() -> float:
	return current_weapon.reload_time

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
	var cam_rotation: Vector3 = camera.global_rotation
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
	if not current_weapon_model:
		return

	var sway_scale := lerpf(1.0, ads_sway_multiplier, _ads_blend)
	var idle_offset := (_update_idle_sway(delta) if ide_sway else Vector3.ZERO) * sway_scale
	var look_offset := (_update_look_sway(delta) if look_sway else Vector3.ZERO) * sway_scale
	var strafe_tilt := Vector3(0.0, 0.0, _update_strafe_tilt(delta)) * sway_scale

	var pos: Vector3 = base_weapon_position.lerp(_get_ads_position(), _ads_blend)
	current_weapon_model.position = pos + idle_offset + look_offset
	current_weapon_model.rotation = base_weapon_rotation + strafe_tilt

func _build_sfx_pool() -> void:
	if audio_player:
		_base_volume_db = audio_player.volume_db
	for i in SFX_POOL_SIZE:
		var audioplayer := AudioStreamPlayer.new()
		if audio_player:
			audioplayer.bus = audio_player.bus
			audioplayer.volume_db = audio_player.volume_db
			audioplayer.max_polyphony = audio_player.max_polyphony
		add_child(audioplayer)
		_sfx_pool.append(audioplayer)
		
func _play_sound(audio_player: AudioStream, pitch_variation: float = 0.05, volume_db: float = 0.0, volume_variation_db: float = 0.0) -> void:
	if not audio_player or _sfx_pool.is_empty():
		return
	var audioplayer: AudioStreamPlayer = _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % SFX_POOL_SIZE
	audioplayer.stream = audio_player
	audioplayer.pitch_scale = randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
	audioplayer.volume_db = linear_to_db(gun_volume) + volume_db
	audioplayer.play()
	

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
	if not current_weapon or is_aiming:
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
