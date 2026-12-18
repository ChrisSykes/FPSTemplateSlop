class_name PlayerController extends CharacterBody3D

@export var debug : bool = false 

@export_category("References")
@export var camera : CameraController
@export var camera_effects : CameraEffects
@export var weapon_controller: WeaponController
@export var state_chart : StateChart
@export var standing_collision : CollisionShape3D
@export var crouching_collision : CollisionShape3D
@export var crouch_check : ShapeCast3D
@export var interaction_raycast : RayCast3D
@export var step_handler: StepHandlerComponent
@export var health_component : HealthComponent

@export_category("Movement Settings")
@export_group("Erasing")

@export var acceleration : float = 0.2
@export var deceleration : float = 0.5

@export_group("Speed")
@export var default_speed : float = 7.0
@export var sprint_speed : float = 5.0
@export var crouch_speed : float = -5.0
@export_category("Jump Settings")
@export_range(0.0, 1.0) var air_control: float = 0.0
@export var jump_velocity : float = 7.0
@export var fall_velocity_threshold : float = -5.0

@export_category("Damage Feedback")

@export var damage_kick_pitch : float = 3.0
@export var damage_kick_roll : float = 5.0
@export var death_restart_delay : float = 2.5

var is_dead : bool = false

var _input_dir : Vector2 = Vector2.ZERO
var _movement_velocity : Vector3 = Vector3.ZERO
var sprint_modifier : float = 0.0
var _crouch_modifier : float = 0.0
var speed : float = 0.0
var current_fall_velocity : float 
var previous_velocity : Vector3

var aim_sens_multiplier: float = 1.0
var aim_speed_multiplier: float = 1.0

func _ready() -> void:
	self.get_tree().root.print_tree_pretty()
	
	add_to_group("player")   # enemies find the player through this group
	if health_component == null:
		health_component = get_node_or_null("HealthComponent")
	if health_component:
		health_component.damage_taken.connect(_on_damage_taken)
		health_component.died.connect(_on_died)
	else:
		push_warning("PlayerController: no HealthComponent found")
	
	weapon_controller.aiming_changed.connect(_on_aiming_changed)

func _physics_process(delta: float) -> void:
	
	previous_velocity = velocity
	
	if not is_on_floor():
		velocity += get_gravity() * delta
		
	var speed_modifier = sprint_modifier + _crouch_modifier
	speed = default_speed + speed_modifier

	_input_dir = Input.get_vector("move_left","move_right","move_forward","move_backward")
	#diagonal movement
	var direction = (transform.basis * Vector3(_input_dir.x, 0, _input_dir.y)).normalized()
	var current_velocity: Vector2
	if is_on_floor():
		current_velocity = Vector2(_movement_velocity.x, _movement_velocity.z)

		if direction:
				#make it even with lerp, to not speed at diagonal movement
			current_velocity = lerp(current_velocity, Vector2(direction.x, direction.z) * speed, acceleration)
		else: 
			var forward_back = transform.basis.z * _input_dir.y  # ignores _input_dir.x completely
			current_velocity = Vector2(forward_back.x, forward_back.z) * speed
	else:
		# In the air: keep the momentum we actually have (read from velocity,
		# so hitting a wall mid-air still slows us down correctly)
		current_velocity = Vector2(velocity.x, velocity.z)
		if air_control > 0.0 and direction:
			current_velocity = current_velocity.lerp(Vector2(direction.x, direction.z) * speed, air_control)

	_movement_velocity = Vector3(current_velocity.x, velocity.y, current_velocity.y)
	velocity = _movement_velocity
	move_and_slide()
	#
	#if is_on_floor():
		#step_handler.handle_step_climbing()
	step_handler.handle_step_climbing(delta)
func update_rotation(rotation_input) -> void: 
	global_transform.basis = Basis.from_euler(rotation_input)

func sprint() -> void: 
	#print("sprint()")
	sprint_modifier = sprint_speed
	
func walk() -> void: 
	#print("walk()")
	sprint_modifier = 0.0 
	
func stand() -> void: 
	_crouch_modifier = 0.0
	standing_collision.disabled = false 
	crouching_collision.disabled = true

func crouch() -> void: 
	_crouch_modifier = crouch_speed
	standing_collision.disabled = true 
	crouching_collision.disabled = false

func jump() -> void: 
	velocity.y =+ jump_velocity

func check_fall_speed() -> bool: 
	if current_fall_velocity < fall_velocity_threshold:
		current_fall_velocity = 0.0 
		return true
	else: 
		current_fall_velocity = 0.0
		return false
		
func _on_damage_taken(amount: float, source: Node3D) -> void:
	if camera_effects == null or is_dead:
		return
	# tilt the camera away from where the hit came from
	if source:
		camera_effects.add_damage_kick(damage_kick_pitch, damage_kick_roll, source.global_position)
	camera_effects.add_screen_shake(clampf(amount / 40.0, 0.15, 1.0), 0.25)


func _on_died() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector3.ZERO
	set_physics_process(false)                      # no more movement

	# stop shooting and the movement state chart
	if weapon_controller and weapon_controller.weapon_state_chart:
		weapon_controller.weapon_state_chart.process_mode = Node.PROCESS_MODE_DISABLED
	if state_chart:
		state_chart.process_mode = Node.PROCESS_MODE_DISABLED

	if camera_effects:
		camera_effects.add_screen_shake(1.0, 0.6)

	await get_tree().create_timer(death_restart_delay).timeout
	get_tree().reload_current_scene()
	
func _on_aiming_changed(aiming: bool) -> void:
	aim_sens_multiplier = 0.6 if aiming else 1.0
	aim_speed_multiplier = 0.7 if aiming else 1.0
