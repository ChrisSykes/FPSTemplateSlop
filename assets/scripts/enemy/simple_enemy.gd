class_name PatrolEnemy
extends BaseEnemy

@export var attack_damage: float = 10.0
@export var hit_delay: float = 0.4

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


var is_attacking = false 
var _attack_id : int = 0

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
	
	if is_attacking:
		velocity.x = 0.0
		velocity.z = 0.0
		
	move_and_slide()
	update_movement_blends()
	#update_attack_blends()
	
func on_triggered() -> void: 
	state_chart.send_event("toChase")



func _on_chase_state_physics_processing(delta: float) -> void:	
	
	if not _target_alive():
		nav_agent.velocity = Vector3.ZERO
		velocity.x = 0.0
		velocity.z = 0.0
		if animation_tree_state.get_current_node() != "Idle":
			animation_tree_state.travel("Idle")
		return
	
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
	
#old implementation
#func attack() -> void: 		
	#while is_attacking and target:
		#velocity = Vector3.ZERO
		#nav_agent.velocity = Vector3.ZERO
#
		#var direction = (target.global_position - global_position).normalized()
		#rotation.y = atan2(direction.x, direction.z)
		#animation_tree_state.start("Attack")   # start() restarts it every time
#
		#await get_tree().create_timer(attack_duration).timeout
		#if not is_attacking:
			#return
		#if global_position.distance_to(target.global_position) > melee_range:
			#state_chart.send_event("toChase")
			#return
func attack() -> void:
	_attack_id += 1
	var id := _attack_id

	while is_attacking and id == _attack_id and is_instance_valid(target):
		if not _target_alive():
			state_chart.send_event("toChase")   # chase handler idles when the target is dead
			return

		velocity = Vector3.ZERO
		nav_agent.velocity = Vector3.ZERO
		_face_target()
		animation_tree_state.start("Attack")   # restarts the swing every time

		# wait for the hit frame, then deal damage
		await get_tree().create_timer(hit_delay).timeout
		if not is_attacking or id != _attack_id or not is_inside_tree():
			return
		_deal_damage()

		# wait for the rest of the swing
		await get_tree().create_timer(maxf(attack_duration - hit_delay, 0.0)).timeout
		if not is_attacking or id != _attack_id or not is_inside_tree():
			return

		if not is_instance_valid(target) or global_position.distance_to(target.global_position) > melee_range * 1.2:
			state_chart.send_event("toChase")
			return

func _face_target() -> void:
	if not is_instance_valid(target):
		return
	var direction := (target.global_position - global_position)
	direction.y = 0.0
	if direction.length() > 0.01:
		rotation.y = atan2(direction.x, direction.z)


func _target_alive() -> bool:
	if not is_instance_valid(target):
		return false
	var hc := target.get_node_or_null("HealthComponent") as HealthComponent
	return hc == null or hc.is_alive


func _deal_damage() -> void:
	if not is_instance_valid(target):
		return
	# the player may have stepped away during the wind-up: the swing misses
	if global_position.distance_to(target.global_position) > melee_range * 1.3:
		return
	var hc := target.get_node_or_null("HealthComponent") as HealthComponent
	if hc:
		hc.take_damage(attack_damage, self)


func _on_died() -> void:
	is_attacking = false
	_attack_id += 1
	queue_free()

func _on_attack_state_state_entered() -> void:
	is_attacking = true 
	attack()

func _on_attack_state_state_exited() -> void:
	is_attacking = false
	_attack_id += 1
