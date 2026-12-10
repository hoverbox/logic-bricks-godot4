extends RefCounted

## Lock-On ("Z-targeting") helpers used by the Lock-On action and trigger.
##
## The locked target is kept as metadata on the node that locked on (usually the
## player), so other bricks can use it: Signal Send > Lock-On Target, Rotate
## Towards > Lock-On Target, and the cameras' lock-on framing.
##
## Generated scripts use this file as:
##     const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")
##     LBLockOn.toggle(self, "enemies", 12.0, "Body", "-z")
##     LBLockOn.update(self, delta, 18.0, "Body", "-z", 10.0, "LockMarker", 2.2)   # every frame
##
## Turning: only the Facing Node (the mesh) is turned, never the physics body, so
## movement keys keep moving the same way. Forward Axis uses the same settings and
## math as Look At Input, so both agree on which way the mesh faces. While locked,
## Look At Input stops turning the mesh (its Pause While Locked On option).

const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")
const TARGET_META := "_lb_lock_target"


## Y rotation offset for a Forward Axis setting, the same as Look At Input uses:
## with rotation.y = atan2(-d.x, -d.z) + offset, the chosen axis points along d.
static func axis_offset(forward_axis: String) -> float:
	match forward_axis.to_lower().replace(" ", "_").split("_")[0].strip_edges():
		"+z":
			return PI
		"+x":
			return PI / 2.0
		"-x":
			return -PI / 2.0
	return 0.0


## The world direction a facing node looks along (flat), Look At Input convention.
static func facing_direction(facing: Node3D, forward_axis: String) -> Vector3:
	var angle := facing.global_rotation.y - axis_offset(forward_axis)
	# -Z of a node turned by `angle` around Y
	return Vector3(-sin(angle), 0.0, -cos(angle))


## Turn the facing node toward a world point (Look At Input convention).
static func turn_toward(facing: Node3D, point: Vector3, forward_axis: String, weight: float) -> void:
	var offset := point - facing.global_position
	offset.y = 0.0
	if offset.length() < 0.01:
		return
	var wanted := atan2(-offset.x, -offset.z) + axis_offset(forward_axis)
	facing.global_rotation.y = lerp_angle(facing.global_rotation.y, wanted, weight)


static func target(node: Node) -> Node3D:
	var locked = node.get_meta(TARGET_META) if node.has_meta(TARGET_META) else null
	return locked if is_instance_valid(locked) and locked is Node3D and locked.is_inside_tree() else null


static func is_locked(node: Node) -> bool:
	return target(node) != null


## Candidates in range, nearest first. Targets in front of the facing node come
## before targets behind it, so the first lock is the enemy you are looking at.
static func _candidates(node: Node3D, group_name: String, max_range: float, facing: Node3D, forward_axis: String = "-z") -> Array:
	var forward := facing_direction(facing, forward_axis) if facing else Vector3.ZERO
	var scored: Array = []
	for other in node.get_tree().get_nodes_in_group(group_name):
		if other == node or not (other is Node3D) or not other.is_visible_in_tree():
			continue
		var offset: Vector3 = other.global_position - node.global_position
		var distance := offset.length()
		if distance > max_range:
			continue
		offset.y = 0.0
		var in_front := forward.length() < 0.001 or offset.length() < 0.001 or forward.normalized().dot(offset.normalized()) > 0.0
		scored.append([distance + (0.0 if in_front else max_range), other])
	scored.sort_custom(func(a, b): return a[0] < b[0])
	return scored.map(func(entry): return entry[1])


static func lock_nearest(node: Node3D, group_name: String, max_range: float, facing_name: String = "", forward_axis: String = "-z") -> bool:
	var found := _candidates(node, group_name, max_range, find_facing(node, facing_name), forward_axis)
	if found.is_empty():
		release(node)
		return false
	node.set_meta(TARGET_META, found[0])
	return true


## Switch to the next target in range (by distance), wrapping around.
static func next_target(node: Node3D, group_name: String, max_range: float, _facing_name: String = "", _forward_axis: String = "-z") -> bool:
	var found := _candidates(node, group_name, max_range, null)
	if found.is_empty():
		release(node)
		return false
	found.sort_custom(func(a, b): return a.global_position.distance_squared_to(node.global_position) < b.global_position.distance_squared_to(node.global_position))
	var current := target(node)
	var index := found.find(current)
	node.set_meta(TARGET_META, found[(index + 1) % found.size()])
	return true


## Lock on if not locked, otherwise let go (one button, like Z-targeting).
static func toggle(node: Node3D, group_name: String, max_range: float, facing_name: String = "", forward_axis: String = "-z") -> bool:
	if is_locked(node):
		release(node)
		return false
	return lock_nearest(node, group_name, max_range, facing_name, forward_axis)


static func release(node: Node) -> void:
	if node.has_meta(TARGET_META):
		node.remove_meta(TARGET_META)


## The facing node (the mesh) inside node; never node itself. null when blank.
static func find_facing(node: Node, facing_name: String) -> Node3D:
	if facing_name.is_empty():
		return null
	var found := node.find_child(facing_name, true, false)
	return found if found is Node3D else null


static func find_in_scene(node: Node, node_name: String) -> Node:
	if node_name.is_empty():
		return null
	return LBTargets.search(node, node_name)


## Every frame: let go of a target that was removed or went too far away, turn
## the facing node (the mesh) toward the target, and keep the marker over it.
## facing_name "" or turn_speed 0 = don't turn; marker_name "" = no marker.
static func update(node: Node3D, delta: float, release_distance: float, facing_name: String, forward_axis: String, turn_speed: float, marker_name: String, marker_height: float) -> void:
	var locked := target(node)
	if node.has_meta(TARGET_META) and (locked == null or (release_distance > 0.0 and locked.global_position.distance_to(node.global_position) > release_distance)):
		release(node)
		locked = null
	if locked and turn_speed > 0.0:
		var facing := find_facing(node, facing_name)
		if facing:
			turn_toward(facing, locked.global_position, forward_axis, 1.0 - exp(-turn_speed * delta))
	if not marker_name.is_empty():
		var marker := find_in_scene(node, marker_name)
		if marker is Node3D:
			marker.visible = locked != null
			if locked:
				marker.global_position = locked.global_position + Vector3.UP * marker_height
