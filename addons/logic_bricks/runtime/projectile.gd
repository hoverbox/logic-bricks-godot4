extends Node

## Projectile movement for Edit Object > Add Object: bullets, fireballs,
## arrows, thrown items, dropped traps.
##
## Edit Object adds one of these to the object it spawned (as a child named
## LBProjectile). It moves the object forward (or toward a target), can home
## in, bounce off walls and stay on the ground, and when the object touches a
## node in Hit Group it sends that node Hit Signal (with the spawner as the
## sender) and can end the object.
##
## Generated scripts use this file as:
##     const LBProjectile = preload("res://addons/logic_bricks/runtime/projectile.gd")
##     LBProjectile.launch(self, _scene, {"speed": 30.0, "aim": "forward", ...})

const LBSignals = preload("res://addons/logic_bricks/runtime/signals.gd")
const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")

var spawner: Node3D
var direction := Vector3.ZERO
var speed := 0.0
var target: Node3D
var homing := false
var bounces := 0
var follow_ground := false
var hit_group := ""
var hit_radius := 1.0
var hit_signal := ""
var end_on_hit := true
var spawner_grace := 0.5
var return_to_thrower := false   # boomerang: fly back to the spawner
var return_distance := 8.0       # how far it goes before turning back (0 = no limit)
var return_variable := ""        # bool variable on the spawner (or global): true = come back
var return_speed := 15.0         # how fast it flies back to the thrower
var _start_pos := Vector3.ZERO
var _returning := false
var _waiting := false            # with Return When True: stopped, waiting to be called back
var _traveled := 0.0
var _height := 0.0               # flight height above the spawner's origin
var _age := 0.0
var _already_hit: Array = []  # with End On Hit off, each node is hit once


## Where Edit Object puts a new object: at the spawner, or Distance in front of
## or behind it (along Forward Axis).
static func placement(spawner_node: Node3D, where: String, distance: float, forward_axis: String) -> Vector3:
	var pos := spawner_node.global_position
	match where:
		"in_front":
			return pos + forward_of(spawner_node, forward_axis) * distance
		"behind":
			return pos - forward_of(spawner_node, forward_axis) * distance
	return pos


static func forward_of(node: Node3D, forward_axis: String) -> Vector3:
	var b := node.global_basis
	var dir := -b.z
	match forward_axis.to_lower().replace(" ", "_").split("_")[0].strip_edges():
		"+z":
			dir = b.z
		"+x":
			dir = b.x
		"-x":
			dir = -b.x
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD


## Start moving a spawned object. cfg: speed, aim ("forward", "lock_on_target",
## "nearest_in_group"), aim_group, homing, bounces, follow_ground, hit_group,
## hit_radius, hit_signal, end_on_hit, forward_axis.
static func launch(spawner_node: Node3D, object: Node, cfg: Dictionary) -> Node:
	if not object is Node3D:
		return null
	var item := object as Node3D
	var mover = load("res://addons/logic_bricks/runtime/projectile.gd").new()
	mover.name = "LBProjectile"
	mover.spawner = spawner_node
	mover.speed = maxf(0.0, float(cfg.get("speed", 0.0)))
	mover.homing = bool(cfg.get("homing", false))
	mover.bounces = int(cfg.get("bounces", 0))
	mover.follow_ground = bool(cfg.get("follow_ground", false))
	mover.hit_group = str(cfg.get("hit_group", ""))
	mover.hit_radius = float(cfg.get("hit_radius", 1.0))
	mover.hit_signal = str(cfg.get("hit_signal", ""))
	mover.end_on_hit = bool(cfg.get("end_on_hit", true))
	mover.return_to_thrower = bool(cfg.get("return", false))
	mover.return_distance = maxf(0.0, float(cfg.get("return_distance", 8.0)))
	mover.return_variable = str(cfg.get("return_variable", "")).strip_edges()
	mover.return_speed = maxf(0.1, float(cfg.get("return_speed", 15.0)))
	mover._start_pos = item.global_position
	if mover.return_to_thrower:
		_set_flag(spawner_node, mover.return_variable, false)  # a fresh throw starts going out
	mover._height = item.global_position.y - spawner_node.global_position.y
	# Fly the way the Spawn Point faces when there is one (e.g. a marker on a
	# character's turning mesh), otherwise the way the spawner faces.
	var facing = cfg.get("facing_node", null)
	if not (facing is Node3D and is_instance_valid(facing)):
		facing = spawner_node
	var dir := forward_of(facing, str(cfg.get("forward_axis", "-z")))
	match str(cfg.get("aim", "forward")):
		"lock_on_target":
			mover.target = LBLockOn.target(spawner_node)
		"nearest_in_group":
			mover.target = _nearest(spawner_node, str(cfg.get("aim_group", "")), item.global_position)
	if is_instance_valid(mover.target):
		var to_target: Vector3 = mover.target.global_position - item.global_position
		to_target.y = 0.0
		if to_target.length() > 0.01:
			dir = to_target.normalized()
	mover.direction = dir
	if mover.speed > 0.0:
		item.look_at(item.global_position + dir, Vector3.UP)
		if item is RigidBody3D:
			(item as RigidBody3D).freeze = true  # the projectile moves it, not physics
	item.add_child(mover)
	return mover


static func _nearest(from: Node3D, group: String, pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	if group.is_empty():
		return null
	for other in from.get_tree().get_nodes_in_group(group):
		if other == from or not other is Node3D:
			continue
		var d := (other as Node3D).global_position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = other
	return best


func _physics_process(delta: float) -> void:
	var item := get_parent() as Node3D
	if item == null:
		return
	_age += delta
	if speed > 0.0 or _returning:
		_move(item, delta)
		if not is_instance_valid(item) or item.is_queued_for_deletion():
			return
	elif return_to_thrower:
		# Speed 0: physics (or nothing) moves it on the way out, e.g. a thrown
		# RigidBody3D or a dropped trap. It still comes back when told to.
		if return_distance > 0.0 and item.global_position.distance_to(_start_pos) >= return_distance:
			_start_return()
		elif _get_flag(spawner, return_variable):
			_start_return()
	_check_hits(item)


func _move(item: Node3D, delta: float) -> void:
	if _returning:
		_move_back(item, delta)
		return
	if return_to_thrower and not return_variable.is_empty():
		# Called back only by the variable; until then it flies, or waits.
		if _get_flag(spawner, return_variable):
			_start_return()
			return
		if _waiting:
			return
	if homing and is_instance_valid(target) and target.is_inside_tree():
		var to_target := target.global_position - item.global_position
		to_target.y = 0.0
		if to_target.length() > 0.01:
			direction = direction.slerp(to_target.normalized(), clampf(6.0 * delta, 0.0, 1.0)).normalized()
	var step := direction * speed * delta
	var space := item.get_world_3d().direct_space_state
	var exclude := _exclusions(item)
	var from := item.global_position
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + step + direction * 0.3, 0xFFFFFFFF, exclude))
	var collided_target: Node = null if hit.is_empty() else _hit_group_node(hit["collider"])
	if collided_target:
		# Touching something in Hit Group is a hit, however tall it is or
		# wherever its origin is (an enemy's origin is usually at its feet).
		if _register_hit(item, collided_target):
			return
	elif not hit.is_empty():
		if bounces > 0:
			bounces -= 1
			var normal: Vector3 = hit["normal"]
			normal.y = 0.0
			direction = direction.bounce(normal.normalized()) if normal.length() > 0.001 else -direction
			direction.y = 0.0
			direction = direction.normalized()
			step = Vector3.ZERO
		elif return_to_thrower:
			# A boomerang comes back from a wall instead of breaking; one that
			# waits for Return When True stops at the wall.
			if return_variable.is_empty():
				_start_return()
			else:
				_waiting = true
			return
		else:
			item.queue_free()
			return
	item.global_position += step
	_traveled += step.length()
	# Return After Distance (return_distance > 0) is opt-in; otherwise it flies
	# on until called back (or it stops at a wall and waits).
	if return_to_thrower and return_distance > 0.0 and _traveled >= return_distance:
		_start_return()
	if follow_ground:
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(item.global_position + Vector3.UP, item.global_position + Vector3.DOWN * 3.0, 0xFFFFFFFF, exclude))
		if not ground.is_empty():
			item.global_position.y = (ground["position"] as Vector3).y + 0.3
	if direction.length() > 0.001:
		item.look_at(item.global_position + direction, Vector3.UP)


## Return To Thrower: turn back toward the spawner.
func _start_return() -> void:
	_returning = true
	_waiting = false
	# Physics no longer moves it: it flies home.
	var item := get_parent()
	if item is RigidBody3D:
		(item as RigidBody3D).freeze = true


## Return When True: the bool variable on the thrower, or a global variable.
static func _flag_owner(node: Node, variable: String) -> Object:
	if variable.is_empty() or not is_instance_valid(node):
		return null
	if variable in node:
		return node
	var global_vars := node.get_tree().root.get_node_or_null("GlobalVars") if node.is_inside_tree() else null
	if global_vars and variable in global_vars:
		return global_vars
	return null


static func _get_flag(node: Node, variable: String) -> bool:
	var holder := _flag_owner(node, variable)
	return holder != null and bool(holder.get(variable))


static func _set_flag(node: Node, variable: String, value: bool) -> void:
	var holder := _flag_owner(node, variable)
	if holder:
		holder.set(variable, value)


## Flies straight back to the spawner over walls (so it can't get stuck), still
## hitting Hit Group things it hasn't hit yet, and ends when it is caught.
func _move_back(item: Node3D, delta: float) -> void:
	if not is_instance_valid(spawner) or not spawner.is_inside_tree():
		item.queue_free()
		return
	var home := spawner.global_position + Vector3(0, _height, 0)
	var to_home := home - item.global_position
	var step_length := return_speed * delta
	if to_home.length() <= maxf(step_length, 0.6):
		_set_flag(spawner, return_variable, false)  # ready for the next throw
		item.queue_free()  # caught
		set_physics_process(false)
		return
	direction = to_home.normalized()
	var step := direction * step_length
	var space := item.get_world_3d().direct_space_state
	var from := item.global_position
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + step + direction * 0.3, 0xFFFFFFFF, _exclusions(item)))
	var collided_target: Node = null if hit.is_empty() else _hit_group_node(hit["collider"])
	if collided_target and _register_hit(item, collided_target):
		return
	item.global_position += step
	item.look_at(item.global_position + direction, Vector3.UP)


func _exclusions(item: Node3D) -> Array[RID]:
	var exclude: Array[RID] = []
	if is_instance_valid(spawner) and spawner is CollisionObject3D:
		exclude.append((spawner as CollisionObject3D).get_rid())
	if item is CollisionObject3D:
		exclude.append((item as CollisionObject3D).get_rid())
	for body in item.find_children("*", "CollisionObject3D", true, false):
		exclude.append(body.get_rid())
	return exclude


func _check_hits(item: Node3D) -> void:
	if hit_group.is_empty():
		return
	for other in get_tree().get_nodes_in_group(hit_group):
		if not other is Node3D or other == item:
			continue
		if other == spawner and _age < spawner_grace:
			continue
		if _already_hit.has(other):
			continue
		if (other as Node3D).global_position.distance_to(item.global_position) <= hit_radius:
			if _register_hit(item, other):
				return


## The node in Hit Group that a collider belongs to: the collider itself, or
## the nearest parent in the group (a hurtbox under an enemy), or null.
func _hit_group_node(collider) -> Node:
	if hit_group.is_empty() or not (collider is Node):
		return null
	var node: Node = collider
	while node:
		if node.is_in_group(hit_group):
			return node
		node = node.get_parent()
	return null


## Sends Hit Signal to other (once). Returns true when the projectile ended.
func _register_hit(item: Node3D, other: Node) -> bool:
	if other == item or _already_hit.has(other):
		return false
	if other == spawner and (_age < spawner_grace or return_to_thrower):
		return false  # a returning projectile never hits its thrower
	if not hit_signal.is_empty():
		LBSignals.send(spawner if is_instance_valid(spawner) else item, hit_signal, "", other)
	if return_to_thrower:
		# A boomerang hits each thing once per throw and turns back on its first
		# hit, unless it waits for Return When True (then it keeps going).
		_already_hit.append(other)
		if return_variable.is_empty():
			_start_return()
		return false
	if end_on_hit:
		item.queue_free()
		set_physics_process(false)
		return true
	_already_hit.append(other)
	return false
