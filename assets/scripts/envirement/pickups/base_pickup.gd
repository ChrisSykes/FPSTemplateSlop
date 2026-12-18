class_name BasePickup extends Area3D

@export var rotation_speed : float = 60.0
@export var float_height : float = 0.1 
@export var float_speed : float = 2.0

@export var auto_settle: bool = true
@export var hover_height: float = 0.5
@export_flags_3d_physics var Envirement: int = 1

var start_y : float = NAN
var time : float = 0.0

@onready var visual: Node3D = get_node_or_null("Visual")

func _ready() -> void:
	body_entered.connect(_on_pickup)
	
	start_y = position.y
	
func _settle() -> void:
	if not is_inside_tree():
		return
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 1.5,
		global_position + Vector3.DOWN * 10.0,
		Envirement
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		global_position = hit.position + Vector3.UP * hover_height
		
func _process(delta: float) -> void:
	time += delta
	var target: Node3D = visual if visual else null
	if target == null:
		return
	target.position.y = sin(time * float_speed) * float_height
	target.rotate_y(deg_to_rad(rotation_speed) * delta)

	#if is_nan(start_y):
		#start_y = position.y
	#time += delta 
	#position.y = start_y + sin(time * float_speed) * float_height
	#rotate_y(deg_to_rad(rotation_speed) * delta)

func _on_pickup(body: Node3D) -> void: 
	if not body is PlayerController:
		return
	if can_pickup(body):
		apply_pickup(body)
		queue_free()

func can_pickup(player: PlayerController) -> bool: 
	return true

func apply_pickup(player: PlayerController) -> void:
	pass
