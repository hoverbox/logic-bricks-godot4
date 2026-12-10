extends RefCounted

## Knockback helpers used by the Knockback action (3D and 2D).
##
## start() pushes a node in a direction; step() moves it a little every physics
## frame while the push slows down to nothing over the duration. The push moves
## the body with move_and_collide(), on top of whatever velocity the movement
## actions set, so it works with Character Physics and stops at walls.
## A RigidBody gets one impulse instead.
##
## Generated scripts use this file as:
##     const LBKnockback = preload("res://addons/logic_bricks/runtime/knockback.gd")
##     LBKnockback.start(self, LBKnockback.away_from(self, LBSignals.last_collided(self)), 8.0, 0.25, 3.0)
##     LBKnockback.step(self, delta)     # every physics frame

const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")
const VELOCITY_META := "_lb_knockback_velocity"
const TIME_META := "_lb_knockback_time"
const DURATION_META := "_lb_knockback_duration"


## Direction from source to node, flat on the ground in 3D. If there is no
## source (or it is in the same spot) the node is pushed backward.
static func away_from(node: Node, source: Node):
	if node is Node3D:
		var direction := Vector3.ZERO
		if source is Node3D:
			direction = node.global_position - source.global_position
			direction.y = 0.0
		if direction.length() < 0.001:
			direction = node.global_transform.basis.z
			direction.y = 0.0
		return direction.normalized() if direction.length() > 0.001 else Vector3.BACK
	if node is Node2D:
		var direction_2d := Vector2.ZERO
		if source is Node2D:
			direction_2d = node.global_position - source.global_position
		if direction_2d.length() < 0.001:
			direction_2d = -node.global_transform.x
		return direction_2d.normalized()
	return Vector3.ZERO


## The nearest node in a group (for "Away From Group").
static func nearest_in_group(node: Node, group_name: String) -> Node:
	var best: Node = null
	var best_distance := INF
	for other in node.get_tree().get_nodes_in_group(group_name):
		if other == node or not (other is Node3D or other is Node2D):
			continue
		var distance: float = node.global_position.distance_squared_to(other.global_position)
		if distance < best_distance:
			best_distance = distance
			best = other
	return best


static func find_in_scene(node: Node, node_name: String) -> Node:
	return LBTargets.search(node, node_name)


## Start a knockback. strength is the starting speed (units per second);
## lift is an upward speed (a little hop), 0 for none. Applies to characters and rigid bodies in 2D and 3D.
static func start(node: Node, direction, strength: float, duration: float, lift: float = 0.0) -> void:
	if node is RigidBody3D:
		node.apply_central_impulse(direction * strength * node.mass + Vector3.UP * lift * node.mass)
		return
	if node is RigidBody2D:
		node.apply_central_impulse(direction * strength * node.mass + Vector2.UP * lift * node.mass)
		return
	node.set_meta(VELOCITY_META, direction * strength)
	node.set_meta(DURATION_META, maxf(duration, 0.01))
	node.set_meta(TIME_META, 0.0)
	if lift > 0.0 and node is CharacterBody3D:
		node.velocity.y = lift
	elif lift > 0.0 and node is CharacterBody2D:
		node.velocity.y = -lift


static func is_active(node: Node) -> bool:
	return node.has_meta(VELOCITY_META)


## Move the node for one frame of knockback. Safe to call every frame.
static func step(node: Node, delta: float) -> void:
	if not node.has_meta(VELOCITY_META):
		return
	var time: float = node.get_meta(TIME_META) + delta
	var duration: float = node.get_meta(DURATION_META)
	if time >= duration:
		stop(node)
		return
	node.set_meta(TIME_META, time)
	# Slow down evenly to zero by the end.
	var motion = node.get_meta(VELOCITY_META) * (1.0 - time / duration) * delta
	if node is CharacterBody3D or node is CharacterBody2D:
		var hit = node.move_and_collide(motion)
		if hit:
			# Slide along the wall or ramp instead of stopping dead.
			node.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	elif node is Node3D or node is Node2D:
		node.global_position += motion


static func stop(node: Node) -> void:
	for key in [VELOCITY_META, TIME_META, DURATION_META]:
		if node.has_meta(key):
			node.remove_meta(key)
