extends RefCounted

## Camera rooms for Smooth Follow Camera's Room Group: a Zelda-style camera
## that follows the player but never shows past the edges of the room the
## player is in, and slides over when the player walks into the next room.
##
## A room is any node in the Room Group with a CollisionShape3D child that has
## a BoxShape3D (an Area3D is handy). The box is the room's floor area; the
## camera keeps everything it sees, on the followed node's floor height,
## inside that box. A room smaller than the view is centred instead.
## Between rooms (a doorway outside every box) the last room is kept.
##
## Generated scripts use this file as:
##     const LBCameraRooms = preload("res://addons/logic_bricks/runtime/camera_rooms.gd")
##     focus = LBCameraRooms.clamp_focus(camera, target.global_position, focus, offset, "camera_rooms")

const ROOM_META := "_lb_camera_room"


## The room's box in world space, or an empty AABB when it has no box shape.
static func room_box(room: Node) -> AABB:
	if room == null:
		return AABB()
	for child in room.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var xf: Transform3D = child.global_transform
			var size: Vector3 = (child.shape as BoxShape3D).size * xf.basis.get_scale().abs()
			return AABB(xf.origin - size * 0.5, size)
	return AABB()


## The room in group that contains point (remembered on the camera), or the
## last room when point is in none of them.
static func room_at(camera: Node, point: Vector3, group: String) -> Node:
	for room in camera.get_tree().get_nodes_in_group(group):
		var box := room_box(room)
		if box.size != Vector3.ZERO and box.grow(0.01).has_point(point):
			camera.set_meta(ROOM_META, room)
			return room
	var last = camera.get_meta(ROOM_META) if camera.has_meta(ROOM_META) else null
	return last if is_instance_valid(last) else null


## How far the camera's view reaches around the point it looks at, on that
## point's height: [min offset, max offset] as Vector2(x, z).
static func view_reach(camera: Camera3D, focus: Vector3, offset: Vector3) -> Array:
	var viewport := camera.get_viewport()
	if viewport == null:
		return [Vector2.ZERO, Vector2.ZERO]
	var size := viewport.get_visible_rect().size
	var cam_pos := focus + offset
	var lo := Vector2.ZERO
	var hi := Vector2.ZERO
	for corner in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
		var origin := camera.project_ray_origin(corner) - camera.global_position + cam_pos
		var dir := camera.project_ray_normal(corner)
		if dir.y > -0.001:
			continue  # this corner looks above the horizon
		var t := (focus.y - origin.y) / dir.y
		var hit := origin + dir * t - focus
		lo = Vector2(minf(lo.x, hit.x), minf(lo.y, hit.z))
		hi = Vector2(maxf(hi.x, hit.x), maxf(hi.y, hit.z))
	return [lo, hi]


## Moves focus (the point the camera follows) so the view stays inside the
## room that target_point is in.
static func clamp_focus(camera: Camera3D, target_point: Vector3, focus: Vector3, offset: Vector3, group: String) -> Vector3:
	if camera == null or group.is_empty():
		return focus
	var room := room_at(camera, target_point, group)
	var box := room_box(room)
	if box.size == Vector3.ZERO:
		return focus
	var reach := view_reach(camera, focus, offset)
	var lo: Vector2 = reach[0]
	var hi: Vector2 = reach[1]
	focus.x = _fit(focus.x, box.position.x - lo.x, box.end.x - hi.x)
	focus.z = _fit(focus.z, box.position.z - lo.y, box.end.z - hi.y)
	return focus


static func _fit(value: float, low: float, high: float) -> float:
	if low > high:
		return (low + high) * 0.5  # the room is smaller than the view: centre it
	return clampf(value, low, high)
