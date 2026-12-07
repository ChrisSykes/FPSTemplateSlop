class_name RespawnSpot
extends Marker3D

signal spawned(node: Node)
signal despawned()
 
@export var enabled : bool = true
@export var respawn_delay : float = 5.0
@export var max_respawns : int = -1
 
class Slot extends RefCounted:
	var template : Node 
	var is_3d : bool = false
	var local_transform : Transform3D
	var node : Node
	var watcher : Callable
	var respawn_count : int = 0
 
var _slots : Array[Slot] = []
var _registered : bool = false
 
 
func _enter_tree() -> void:
	if _registered:
		return
	_registered = true
	for child in get_children():
		var slot := Slot.new()
		slot.template = child.duplicate()
		if child is Node3D:
			slot.is_3d = true
			slot.local_transform = child.transform
		_slots.append(slot)
		_track(slot, child)
 
 
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for slot in _slots:
			if is_instance_valid(slot.template):
				slot.template.free()
 
func respawn_all() -> void:
	for slot in _slots:
		_untrack(slot)
		if is_instance_valid(slot.node):
			slot.node.queue_free()
		slot.node = null
		_spawn(slot)
 
func fill_empty() -> void:
	for slot in _slots:
		_spawn(slot)
 
 
func _spawn(slot: Slot) -> void:
	if is_instance_valid(slot.node):
		return
	var instance : Node = slot.template.duplicate()
	add_child(instance)
	if slot.is_3d:
		(instance as Node3D).transform = slot.local_transform
	_track(slot, instance)
	spawned.emit(instance)
 
 
func _track(slot: Slot, node: Node) -> void:
	slot.node = node
	slot.watcher = _on_node_gone.bind(slot, node)
	node.tree_exited.connect(slot.watcher)
 
 
func _untrack(slot: Slot) -> void:
	if is_instance_valid(slot.node) and slot.node.tree_exited.is_connected(slot.watcher):
		slot.node.tree_exited.disconnect(slot.watcher)
 
 
func _on_node_gone(slot: Slot, node: Node) -> void:
	if is_instance_valid(node) and not node.is_queued_for_deletion():
		return
 
	slot.node = null
	if not is_inside_tree():
		return
 
	despawned.emit()
 
	if not enabled:
		return
	if max_respawns >= 0 and slot.respawn_count >= max_respawns:
		return 
	await get_tree().create_timer(respawn_delay).timeout 
	if not is_inside_tree() or not enabled:
		return 
	slot.respawn_count += 1
	_spawn(slot)
 
