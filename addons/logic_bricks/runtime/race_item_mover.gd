extends Node

## Added by Spawn Item to a thrown or dropped item (runtime/race_items.gd).
## Moves its parent along the ground, homes in on a target, bounces off walls,
## and when it touches a racer sends that racer the hit signal (e.g. spin_out)
## and removes the item.

const LBSignals = preload("res://addons/logic_bricks/runtime/signals.gd")

var owner_racer: Node3D
var direction := Vector3.ZERO
var speed := 0.0
var target: Node3D
var lifetime := 10.0
var hit_group := "racers"
var hit_radius := 1.2
var hit_signal := "spin_out"
var bounces := 0
var owner_grace := 0.5
var _age := 0.0


func _physics_process(delta: float) -> void:
	var item := get_parent() as Node3D
	if item == null:
		return
	_age += delta
	if lifetime > 0.0 and _age >= lifetime:
		item.queue_free()
		return
	if speed > 0.0:
		if is_instance_valid(target) and target.is_inside_tree():
			var to_target := target.global_position - item.global_position
			to_target.y = 0.0
			if to_target.length() > 0.01:
				direction = direction.slerp(to_target.normalized(), clampf(6.0 * delta, 0.0, 1.0)).normalized()
		var step := direction * speed * delta
		var space := item.get_world_3d().direct_space_state
		var exclude: Array[RID] = []
		if is_instance_valid(owner_racer) and owner_racer is CollisionObject3D:
			exclude.append((owner_racer as CollisionObject3D).get_rid())
		for body in item.find_children("*", "CollisionObject3D", true, false):
			exclude.append(body.get_rid())
		if item is CollisionObject3D:
			exclude.append((item as CollisionObject3D).get_rid())
		var from := item.global_position
		var query := PhysicsRayQueryParameters3D.create(from, from + step + direction * 0.3, 0xFFFFFFFF, exclude)
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and not (hit["collider"] is Node and (hit["collider"] as Node).is_in_group(hit_group)):
			if bounces > 0:
				bounces -= 1
				var normal: Vector3 = hit["normal"]
				normal.y = 0.0
				direction = direction.bounce(normal.normalized()) if normal.length() > 0.001 else -direction
				direction.y = 0.0
				direction = direction.normalized()
				step = Vector3.ZERO
			else:
				item.queue_free()
				return
		item.global_position += step
		# Stay on the ground: follow the floor below (within 3 units).
		var down := PhysicsRayQueryParameters3D.create(item.global_position + Vector3.UP, item.global_position + Vector3.DOWN * 3.0, 0xFFFFFFFF, exclude)
		var ground := space.intersect_ray(down)
		if not ground.is_empty():
			item.global_position.y = (ground["position"] as Vector3).y + 0.3
		if direction.length() > 0.001:
			item.look_at(item.global_position + direction, Vector3.UP)
	_check_hits(item)


func _check_hits(item: Node3D) -> void:
	if hit_group.is_empty():
		return
	for racer in get_tree().get_nodes_in_group(hit_group):
		if not racer is Node3D or racer == item:
			continue
		if racer == owner_racer and _age < owner_grace:
			continue
		if (racer as Node3D).global_position.distance_to(item.global_position) <= hit_radius:
			if not hit_signal.is_empty():
				LBSignals.send(owner_racer if is_instance_valid(owner_racer) else item, hit_signal, "", racer)
			item.queue_free()
			return
