
class_name StepHandlerComponent extends Node

@export_category("References")
@export var player: PlayerController

@export_category("Step Settings")
@export var surface_threshold: float = 0.3
@export var step_height: float = 0.5

@export_category("Vault Settings")
@export var vault_height: float = 1.5
@export var vault_duration: float = 0.4
@export var vault_forward_distance: float = 0.5

var step_status: String

var is_vaulting: bool = false
var vault_timer: float = 0.0
var vault_start_position: Vector3
var vault_target_position: Vector3

const FEET_ADJUSTED_HEIGHT: float = 0.05
const MIN_STEP_HEIGHT: float = 0.1
const MIN_MOVEMENT_LENGTH: float = 0.1
const MIN_DOT_VALUE: float = 0.5


func handle_step_climbing(delta: float = 0.0) -> void:

	if is_vaulting:
		_update_vault(delta)
		return

	step_status = "No Vertical Collisions Detected."

	for i in player.get_slide_collision_count():

		var collision = player.get_slide_collision(i)

		if _is_vertical_surface(collision):

			var measured_height = _measure_step_height(collision)

			if measured_height > MIN_STEP_HEIGHT:

				if measured_height <= step_height:
					_perform_step(measured_height)
					break

				elif measured_height <= vault_height:
					if Input.is_action_pressed("jump"):
						if _is_valid_step_direction(collision):
							_start_vault(collision)
							break

				step_status = "Obstacle Too High: " + str(measured_height)

			break


func _perform_step(height: float) -> void:

	player.global_position.y += height
	player.velocity = player.previous_velocity
	player.camera.smooth_step(height)

	step_status = "Step Found! Height: " + str(height)


func _start_vault(collision: KinematicCollision3D) -> void:

	var direction = _get_movement_direction()

	if direction.length() < MIN_MOVEMENT_LENGTH:
		return

	direction = direction.normalized()

	var obstacle_height = _measure_step_height(collision)

	var target = player.global_position
	target.y += obstacle_height
	target += direction * vault_forward_distance

	# Verify that the destination has enough clearance.
	if not _is_vault_destination_clear(target):
		step_status = "Vault Blocked!"
		return

	is_vaulting = true
	vault_timer = 0.0

	vault_start_position = player.global_position
	vault_target_position = target

	player.velocity = Vector3.ZERO

	step_status = "Vault Started!"


func _update_vault(delta: float) -> void:

	vault_timer += delta

	var progress = clampf(vault_timer / vault_duration, 0.0, 1.0)

	# Smooth interpolation.
	var smooth_progress = progress * progress * (3.0 - 2.0 * progress)

	var new_position = vault_start_position.lerp(
		vault_target_position,
		smooth_progress
	)

	# Add an arc to the vault movement.
	new_position.y += sin(progress * PI) * 0.25

	player.global_position = new_position

	if progress >= 1.0:
		is_vaulting = false
		player.velocity = Vector3.ZERO
		step_status = "Vault Completed!"


func _is_vault_destination_clear(target: Vector3) -> bool:

	var space_state = player.get_world_3d().direct_space_state

	var query = PhysicsRayQueryParameters3D.create(
		target + Vector3.UP * 0.1,
		target + Vector3.UP * 1.5
	)

	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]

	return not space_state.intersect_ray(query)


func _get_movement_direction() -> Vector3:

	var input_dir = player._input_dir

	return player.transform.basis * Vector3(
		input_dir.x,
		0,
		input_dir.y
	)


func _is_vertical_surface(collision: KinematicCollision3D) -> bool:

	var normal = collision.get_normal()

	if abs(normal.y) <= surface_threshold:
		step_status = "CollisionShape: Vertical Collision Found! " + str(normal)
		return true

	return _check_collision_surface(collision)


func _check_collision_surface(collision: KinematicCollision3D) -> bool:

	var space_state = player.get_world_3d().direct_space_state
	var collision_point = collision.get_position()

	var player_feet = _get_player_feet_position()
	collision_point.y = player_feet.y

	var query = PhysicsRayQueryParameters3D.create(
		player_feet,
		collision_point
	)

	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]

	var result = space_state.intersect_ray(query)

	if result and abs(result.normal.y) <= surface_threshold:
		step_status = "Raycast: Vertical Collision Found! " + str(result.normal)
		return true

	return false


func _get_player_feet_position() -> Vector3:

	var feet_pos = player.global_position
	feet_pos.y -= player.standing_collision.shape.height / 2
	feet_pos.y += FEET_ADJUSTED_HEIGHT

	return feet_pos


func _measure_step_height(collision: KinematicCollision3D) -> float:

	var space_state = player.get_world_3d().direct_space_state
	var collision_point = collision.get_position()

	var player_feet = _get_player_feet_position()
	var player_head_y = player.global_position.y + (
		player.standing_collision.shape.height / 2
	)

	var ray_start = Vector3(
		collision_point.x,
		player_head_y,
		collision_point.z
	)

	var ray_end = Vector3(
		collision_point.x,
		player_feet.y,
		collision_point.z
	)

	var query = PhysicsRayQueryParameters3D.create(
		ray_start,
		ray_end
	)

	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]

	var result = space_state.intersect_ray(query)

	if result:
		return result.position.y - player_feet.y

	return 0.0


func _is_valid_step_direction(collision: KinematicCollision3D) -> bool:

	var collision_normal = collision.get_normal()
	var movement_direction = _get_movement_direction()

	if movement_direction.length() > MIN_MOVEMENT_LENGTH:

		movement_direction = movement_direction.normalized()

		var dot_product = movement_direction.dot(-collision_normal)

		return dot_product > MIN_DOT_VALUE

	return false
