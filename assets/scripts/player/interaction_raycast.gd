class_name InteractionRay extends RayCast3D

signal interactable_changed(interactable: Node)

@export var interactor: Node

var current_interactable: Node = null

func _ready() -> void:
	if interactor is CollisionObject3D:
		add_exception(interactor)

func _physics_process(_delta: float) -> void:
	#safeguard to not crash and have null 
	var hit: Object = get_collider() if is_colliding() else null
	#if hit:
		#print("Ray hits: ", hit.name, " | interact: ", hit.has_method("interact"))
	var new_target: Node = hit if (hit != null and hit.has_method("interact")) else null
	
	

	if new_target != current_interactable:
		current_interactable = new_target
		interactable_changed.emit(current_interactable)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		interact()

func interact() -> void:
	if current_interactable and is_instance_valid(current_interactable):
		current_interactable.interact(interactor)

#func get_prompt() -> String:
	#if current_interactable and is_instance_valid(current_interactable) and current_interactable.has_method("get_prompt"):
		#return current_interactable.get_prompt()
	#return ""
