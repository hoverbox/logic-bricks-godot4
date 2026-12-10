extends RefCounted

## Carrying for the Parent action: pick up an apple, a pot or a box, and drop
## or throw it again.
##
## hold(): physics and collisions off while the object is held, so it rides on
## the HoldPoint and doesn't push the player around. The old settings are kept
## on the object.
## release(): puts them back and, for a throw, gives it a velocity.
##
## Generated scripts use this file as:
##     const LBCarry = preload("res://addons/logic_bricks/runtime/carry.gd")
##     LBCarry.hold(self)
##     LBCarry.release(self, Vector3(0, 3, -6))

const HELD_META := "_lb_carry_held"


static func hold(node: Node) -> void:
	if node.has_meta(HELD_META):
		return
	var saved := {}
	if node is CollisionObject3D:
		saved["layer"] = node.collision_layer
		saved["mask"] = node.collision_mask
		node.collision_layer = 0
		node.collision_mask = 0
	if node is RigidBody3D:
		saved["freeze"] = node.freeze
		node.freeze = true
		node.linear_velocity = Vector3.ZERO
		node.angular_velocity = Vector3.ZERO
	elif node is CharacterBody3D:
		node.velocity = Vector3.ZERO
	node.set_meta(HELD_META, saved)


static func is_held(node: Node) -> bool:
	return node.has_meta(HELD_META)


static func release(node: Node, throw_velocity: Vector3 = Vector3.ZERO) -> void:
	if node.has_meta(HELD_META):
		var saved: Dictionary = node.get_meta(HELD_META)
		node.remove_meta(HELD_META)
		if node is CollisionObject3D:
			node.collision_layer = int(saved.get("layer", node.collision_layer))
			node.collision_mask = int(saved.get("mask", node.collision_mask))
		if node is RigidBody3D:
			node.freeze = bool(saved.get("freeze", false))
	if throw_velocity == Vector3.ZERO:
		return
	if node is RigidBody3D:
		if node.freeze:
			push_warning("Parent: '%s' is a frozen RigidBody3D, so it can't be thrown. Turn off Freeze, or use Hold Still when picking it up." % node.name)
		node.linear_velocity = throw_velocity
	elif node is CharacterBody3D:
		node.velocity = throw_velocity  # Character Physics adds gravity from here
	else:
		push_warning("Parent: '%s' can only be thrown if it is a RigidBody3D or a CharacterBody3D." % node.name)
