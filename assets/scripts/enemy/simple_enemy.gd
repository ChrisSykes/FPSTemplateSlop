class_name PatrolEnemy
extends BaseEnemy

@export var chase_speed : float = 3.0 
@export var acceleration : float = 3.0
@export var deceleration : float = 1.0 
@export var debug_nav_position: bool 
@export var attack_duration : float = 1.0

@onready var nav_agent : NavigationAgent3D = $NavigationAgent3D
@onready var state_chart : StateChart = $StateChart
@onready var health_component : HealthComponent = $HealthComponent
@export var melee_range : float = 1.0
@onready var animation_player: AnimationPlayer = $"simple-enemy-model/AnimationPlayer"
@onready var animation_tree: AnimationTree = $AnimationTree


var is_attacking = true 
var target: Node3D
# Allows control of AnimationTree state machines created with AnimationNodeStateMachine. Retrieve with $AnimationTree.get("parameters/playback").
var animation_tree_state: AnimationNodeStateMachinePlayback

func _ready() -> void:
	#not overide _ready from BaseEnemy but use what is in base enemy and use everything before:
	super._ready()
	print("simple enemy health: ", health_component.current_health)
	health_component.current_health = health_component.max_health
	
	target = get_tree().get_first_node_in_group("player")
	
	health_component.died.connect(_on_died)
	nav_agent.velocity_computed.connect(_on_velocity_computed)
	
	animation_tree_state = animation_tree["parameters/playback"]
	await get_tree().process_frame
	animation_tree["parameters/Idle/TimeSeek/seek_request"] = randf_range(0.0, 1.0)
	
func _physics_process(delta: float) -> void:
	#gravity
	if not is_on_floor():
		velocity.y -= 20.0 * delta
		
	move_and_slide()
	update_movement_blends()
	#update_attack_blends()
	
func on_triggered() -> void: 
	state_chart.send_event("toChase")

func _on_died() -> void:
	queue_free()	


func _on_chase_state_physics_processing(delta: float) -> void:	
	
	if animation_tree_state.get_current_node() != "Chase":
		animation_tree_state.travel("Chase")
		
	if debug_nav_position:
		print("Target: ", target)
		print("Navigation finished: ", nav_agent.is_navigation_finished())
		print("Next position: ", nav_agent.get_next_path_position())
		print("Navigation map: ", nav_agent.get_navigation_map())
	
	if not target:
		return 

	nav_agent.target_position = target.global_position
	
	#check if in melee range: 
	var distance = global_position.distance_to(target.global_position)
	if distance <= melee_range:
		state_chart.send_event("toAttack")
		return
		
	if nav_agent.is_navigation_finished():
		nav_agent.velocity = Vector3.ZERO
		if animation_player and animation_player.current_animation != "Fighting_Idle":
			animation_player.play("Fighting_Idle")
		return
		
	var next_pos = nav_agent.get_next_path_position()
	var direction = (next_pos - global_position).normalized()
	
	nav_agent.velocity = direction * chase_speed
	
	if not nav_agent.avoidance_enabled:
		var target_velocity_x = direction.x * chase_speed
		var target_velocity_z = direction.z * chase_speed
		
		velocity.x = move_toward(velocity.x, target_velocity_x, acceleration * delta)
		velocity.z = move_toward(velocity.z, target_velocity_z, deceleration * delta)

	#if animation_player and animation_player.current_animation !="Walk":
		#animation_player.play("Walk")
	
	if direction.length() > 0.01:
		var target_rotation = atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, target_rotation, 5.0 * delta)

func _on_detection_area_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		on_triggered()
		
func update_movement_blends() -> void: 
	var move_amount = velocity.length()
	move_amount = remap(move_amount, 0.0, chase_speed, 0.0, 1.0)
	animation_tree["parameters/Chase/IdleChaseBlend/blend_position"] = move_amount

func update_attack_blends() -> void: 
	var move_amount = velocity.length()
	move_amount = remap(move_amount, 0.0, chase_speed, 0.0, 1.0)
	animation_tree["parameters/Attack/AttackBlend/blend_position"] = move_amount
		
func _on_velocity_computed(safe_velocity: Vector3) -> void:
	var target_velocity = Vector3(safe_velocity.x, safe_velocity.y, safe_velocity.z)
	var accel = acceleration if safe_velocity.length() > 0.01 else deceleration
	velocity.x = move_toward(velocity.x, target_velocity.x, accel * get_physics_process_delta_time())
	velocity.z = move_toward(velocity.z, target_velocity.z, accel * get_physics_process_delta_time())
	
func attack() -> void: 		
	while is_attacking and target:
		velocity = Vector3.ZERO
		nav_agent.velocity = Vector3.ZERO

		var direction = (target.global_position - global_position).normalized()
		rotation.y = atan2(direction.x, direction.z)
		animation_tree_state.start("Attack")   # start() restarts it every time

		await get_tree().create_timer(attack_duration).timeout
		if not is_attacking:
			return
		if global_position.distance_to(target.global_position) > melee_range:
			state_chart.send_event("toChase")
			return
			
	#old: stop movement
	#velocity = Vector3.ZERO
	#nav_agent.velocity = Vector3.ZERO
	#
	## Face the player
	#if target: 
		#var direction = (target.global_position - global_position).normalized()
		#var target_rotation = atan2(direction.x, direction.z)
		#rotation.y = target_rotation
		#
	##play attack animation 
	#if animation_tree_state.get_current_node() != "Attack":
		#animation_tree_state.travel("Attack")
	#else:
		#animation_tree_state.start("Attack")
	## wait for animation to finish
	##without this crash
	##await animation_tree.animation_finished
#
	#if target: 
		#var distance = global_position.distance_to(target.global_position)
		#if distance <= melee_range:
			##still in range, attack again
			#state_chart.send_event("toAttack")
		#else: 
			## out of range, chase again
			#state_chart.send_event("toChase")

func _on_attack_state_state_entered() -> void:
	is_attacking = true 
	attack()

func _on_attack_state_state_exited() -> void:
	is_attacking = false
