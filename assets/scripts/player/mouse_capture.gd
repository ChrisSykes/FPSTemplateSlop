class_name MouseCaptureComponent extends Node

@export var debug : bool = false 
@export_category("Mouse Capture Settings")
@export var current_mouse_mode : Input.MouseMode = Input.MOUSE_MODE_CAPTURED
@export var mouse_sensitivity : float = 0.005
#var _capture_mouse: bool = Input.MOUSE_MODE_CAPTURED
var _mouse_input : Vector2

func _unhandled_input(event: InputEvent) -> void:	
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_input.x += -event.screen_relative.x * mouse_sensitivity
		_mouse_input.y += -event.screen_relative.y * mouse_sensitivity

func _ready() -> void:	
	Input.mouse_mode = current_mouse_mode
	

func _process(_delta: float):
	_mouse_input = Vector2.ZERO
