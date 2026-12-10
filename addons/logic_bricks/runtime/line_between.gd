extends RefCounted

## Line Between: keeps a line the student made stretched between two points,
## every frame. A hookshot chain, a rope, a laser beam, a tether, a leash.
##
## 3D: the line is any Node3D, usually a MeshInstance3D with a thin
## CylinderMesh or BoxMesh. It is moved to the midpoint, turned so its Length
## Axis points from one end to the other, and stretched along that axis to the
## distance. Its other axes keep their scale.
## 2D: a Line2D gets its two points set; any other Node2D (a Sprite2D...) is
## moved, rotated and stretched along X.
## When an end is missing (the hookshot tip is gone), the line can be hidden.
##
## Sag: given a rope length longer than the distance, the line droops.
## 3D: the student's line mesh is copied into a chain of segments (siblings of
## the line, named <line>_Seg<i>) laid along the curve; the line itself is
## hidden while they draw. 2D: a Line2D gets the curve's points (a Sprite2D
## line stays straight).
##
## Rope (optional): with Constrain on, the line also holds the brick's own node
## (the From end moves with it) within a length of the To end, which is a fixed
## anchor. Rope = slack inside the length, taut at it. Rod = always that length.
## Stiffness 100 is a hard limit; lower values stretch like a bungee.
## While a taut rope holds a character off the ground it swings: the rope keeps
## the swing's speed (Character Physics friction and movement bricks don't wipe
## it) and movement input pushes the swing. Let go mid-swing and the character
## keeps that speed until it lands.
## With Character Physics the rope is applied around its move_and_slide()
## (before_move / after_move). Without it, rope() applies it to the body at once:
## CharacterBody velocity + position, RigidBody velocity, other nodes position.
##
## Generated scripts use this file as:
##     const LBLine = preload("res://addons/logic_bricks/runtime/line_between.gd")
##     LBLine.update(self, "Chain", "Hand", "last_spawned", "", "y", true)
##     LBLine.rope(self, _delta, "Rope", "", "node_name", "Hook", "y", true, {"length_mode": "when_attached", ...})

const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")
const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")
const BASE_META := "_lb_line_base"        # on the line: [length at scale 1, original scale]
const SPAWNED_META := "_lb_last_spawned"  # set by Edit Object > Add Object
const ROPE_META := "_lb_rope"             # on the held node: rope state (see rope())
const MIN_LENGTH := 0.05
const SLACK_EPSILON := 0.001
const SEGMENTS_META := "_lb_line_segments"  # on the line: its sag segment copies (3D)


## sag_length > 0 and sag_segments > 1: the line droops when the ends are
## closer than sag_length (a slack rope). Otherwise it is straight.
static func update(caller: Node, line_name: String, from_name: String, to_mode: String, to_name: String,
		length_axis: String = "y", hide_when_missing: bool = true, sag_length: float = -1.0, sag_segments: int = 0) -> void:
	var line := _find(caller, line_name)
	if line == null:
		return
	var from := caller if from_name.strip_edges().is_empty() else _find(caller, from_name)
	var to := _target(caller, to_mode, to_name)
	var ends_ok := _usable(from) and _usable(to) and from != to
	if not ends_ok:
		if hide_when_missing and "visible" in line:
			line.visible = false
			_show_segments(line, false)
		return
	if hide_when_missing and "visible" in line:
		line.visible = true
	var sag := sag_length > 0.0 and sag_segments > 1
	if line is Node3D and from is Node3D and to is Node3D:
		var a3 := (from as Node3D).global_position
		var b3 := (to as Node3D).global_position
		if sag:
			_sag_3d(line, a3, b3, length_axis, sag_length, sag_segments, caller)
		else:
			_show_segments(line, false)
			_stretch_3d(line, a3, b3, length_axis)
	elif line is Line2D and from is Node2D and to is Node2D:
		var l := line as Line2D
		var a2 := (from as Node2D).global_position
		var b2 := (to as Node2D).global_position
		var pts := PackedVector2Array()
		if sag:
			for p in _curve(a2, b2, sag_length, sag_segments, Vector2.DOWN):
				pts.append(l.to_local(p))
		else:
			pts = PackedVector2Array([l.to_local(a2), l.to_local(b2)])
		l.points = pts
	elif line is Node2D and from is Node2D and to is Node2D:
		_stretch_2d(line, (from as Node2D).global_position, (to as Node2D).global_position)


static func _target(caller: Node, to_mode: String, to_name: String) -> Node:
	match to_mode:
		"last_spawned":
			var spawned = caller.get_meta(SPAWNED_META) if caller.has_meta(SPAWNED_META) else null
			return spawned if is_instance_valid(spawned) else null
		"lock_on_target":
			return LBLockOn.target(caller) if caller is Node3D else null
		_:
			return _find(caller, to_name)


static func _usable(node) -> bool:
	return node != null and is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion()


static func _find(caller: Node, node_name: String) -> Node:
	if node_name.strip_edges().is_empty():
		return null
	return LBTargets.search(caller, node_name)


static func _stretch_3d(line: Node3D, a: Vector3, b: Vector3, axis: String) -> void:
	var base := _base_3d(line, axis)
	var length_at_one: float = base[0]
	var original_scale: Vector3 = base[1]
	var dir := b - a
	var length := dir.length()
	var scale := original_scale
	var stretch := length / maxf(length_at_one, 0.0001)
	match axis:
		"x": scale.x = stretch
		"z": scale.z = stretch
		_: scale.y = stretch
	var rot := Quaternion.IDENTITY
	if length >= 0.0001:
		var n := dir / length
		match axis:
			"x": rot = Quaternion(Vector3.RIGHT, n)
			"z": rot = Quaternion(Vector3.BACK, n)
			_: rot = Quaternion(Vector3.UP, n)
	# Stretch along the line's own axis (a zero scale would break the basis).
	scale = scale.max(Vector3.ONE * 0.0001)
	line.global_transform = Transform3D(Basis(rot) * Basis.from_scale(scale), (a + b) * 0.5)


## Length of the line along its axis at scale 1 (from its mesh), and its scale
## before the first stretch. Measured once.
static func _base_3d(line: Node3D, axis: String) -> Array:
	if line.has_meta(BASE_META):
		return line.get_meta(BASE_META)
	var length := 1.0
	if line is VisualInstance3D:
		var box: AABB = (line as VisualInstance3D).get_aabb()
		var size: float = box.size.x if axis == "x" else (box.size.z if axis == "z" else box.size.y)
		if size > 0.0001:
			length = size
	var base := [length, line.scale]
	line.set_meta(BASE_META, base)
	return base


static func _stretch_2d(line: Node2D, a: Vector2, b: Vector2) -> void:
	if not line.has_meta(BASE_META):
		var length := 1.0
		if line.has_method("get_rect"):
			var r: Rect2 = line.call("get_rect")
			if r.size.x > 0.0001:
				length = r.size.x
		line.set_meta(BASE_META, [length, line.scale])
	var base: Array = line.get_meta(BASE_META)
	var dir := b - a
	line.global_position = (a + b) * 0.5
	line.global_rotation = dir.angle()
	line.scale = Vector2(dir.length() / maxf(float(base[0]), 0.0001), (base[1] as Vector2).y)


# ---------------------------------------------------------------------------
# Rope
# ---------------------------------------------------------------------------

## Called every physics frame by the Line Between action with Constrain on.
## settings: length_mode ("when_attached" / "fixed"), length, rope_type
## ("rope" / "rod"), stiffness (0-100), swing_control (input push while swinging).
static func rope(caller: Node, delta: float, line_name: String, from_name: String, to_mode: String,
		to_name: String, length_axis: String, hide_when_missing: bool, settings: Dictionary) -> void:
	var from := caller if from_name.strip_edges().is_empty() else _find(caller, from_name)
	var to := _target(caller, to_mode, to_name)
	var frame := Engine.get_physics_frames()
	var ok := _usable(from) and _usable(to) and from != to and _same_space(caller, from) and _same_space(from, to)
	if not ok:
		# Nothing to hold on to: the rope lets go (a swing keeps its speed, see
		# before_move) and the line hides like it always did.
		update(caller, line_name, from_name, to_mode, to_name, length_axis, hide_when_missing)
		return
	var state: Dictionary = caller.get_meta(ROPE_META, {})
	var held_last_frame: bool = int(state.get("frame", -10)) == frame - 1 \
			and state.get("anchor") == to and state.get("from") == from
	if not held_last_frame or not state.has("attached_length"):
		# Just grabbed (or grabbed something new): "length when attached" is the distance now.
		state["attached_length"] = _pos(from).distance_to(_pos(to))
		state["momentum"] = false
	state["frame"] = frame
	state["from"] = from
	state["anchor"] = to
	state["settings"] = settings
	state["line"] = [line_name, from_name, to_mode, to_name, length_axis, hide_when_missing]
	caller.set_meta(ROPE_META, state)
	# Character Physics applies the rope around its own move_and_slide() and
	# draws the line after it. If its hooks stopped running (its chain is off),
	# fall back to applying the rope here.
	var physics_brick := caller.has_meta("_lb_character_3d_physics") or caller.has_meta("_lb_character_2d_physics")
	if physics_brick and _is_character(caller) and int(state.get("hook_frame", frame - 1)) >= frame - 1:
		return
	_apply_direct(caller, state, delta)
	_draw_rope(caller, state)


## Character Physics, just before move_and_slide(): swing speed, input push,
## and taking out the speed that would stretch the rope.
static func before_move(body: Node, delta: float) -> void:
	var state: Dictionary = body.get_meta(ROPE_META, {})
	state["hook_frame"] = Engine.get_physics_frames()
	var grounded := _grounded(body)
	if not _active(state):
		if bool(state.get("momentum", false)) and not grounded:
			_keep_swing_speed(body, state, delta)  # let go mid-swing: fly on until landing
		else:
			body.remove_meta(ROPE_META)
		return
	var geo := _geometry(state)
	var n = geo[0]
	var dist: float = geo[1]
	var length: float = geo[2]
	var rod := _is_rod(state)
	var taut := rod or dist >= length - SLACK_EPSILON
	# Once the rope has gone taut in the air, keep the swing's speed until
	# landing, also when the rope goes slack at the top of a swing.
	var swinging := (taut or bool(state.get("momentum", false))) and not grounded and not _top_down(body)
	if swinging:
		_keep_swing_speed(body, state, delta)
	body.velocity = _constrain_velocity(body.velocity, state, n, dist, length, delta)
	state["swinging"] = swinging


## Character Physics, just after move_and_slide(): pull the body back onto the
## rope's length, remember the swing speed, and draw the line where it ended up.
static func after_move(body: Node) -> void:
	if not body.has_meta(ROPE_META):
		return
	var state: Dictionary = body.get_meta(ROPE_META)
	state["hook_frame"] = Engine.get_physics_frames()
	if not _active(state):
		state["vel"] = body.velocity
		if _grounded(body):
			body.remove_meta(ROPE_META)
		return
	if _stiffness(state) >= 100.0:
		_hard_correct(body, state)
	state["vel"] = body.velocity
	state["momentum"] = bool(state.get("swinging", false))
	_draw_rope(body, state)


## Without Character Physics: apply the rope to whatever the body is.
static func _apply_direct(body: Node, state: Dictionary, delta: float) -> void:
	var geo := _geometry(state)
	var n = geo[0]
	var dist: float = geo[1]
	var length: float = geo[2]
	var stretch := dist - length
	var rod := _is_rod(state)
	if body is RigidBody3D or body is RigidBody2D:
		var v = _constrain_velocity(body.linear_velocity, state, n, dist, length, delta)
		if _stiffness(state) >= 100.0 and (rod or stretch > 0.0):
			v -= n * stretch * 0.5 / maxf(delta, 0.0001)  # steer back onto the length (no teleporting physics bodies)
		body.linear_velocity = v
		if body.sleeping:
			body.sleeping = false
	elif _is_character(body):
		body.velocity = _constrain_velocity(body.velocity, state, n, dist, length, delta)
		if _stiffness(state) >= 100.0:
			_hard_correct(body, state)
	elif body is Node3D or body is Node2D:
		if rod or stretch > 0.0:
			if _stiffness(state) >= 100.0:
				body.global_position -= n * stretch
			else:
				body.global_position -= n * stretch * clampf(_spring_k(state) * delta * delta * 4.0, 0.0, 1.0)


## Takes the rope's pull into a velocity (Vector3 or Vector2).
static func _constrain_velocity(v, state: Dictionary, n, dist: float, length: float, delta: float):
	var rod := _is_rod(state)
	var stretch := dist - length
	var radial: float = v.dot(n)  # + = moving away from the anchor
	if _stiffness(state) >= 100.0:
		if rod or (stretch >= -SLACK_EPSILON and radial > 0.0):
			v -= n * radial  # keep only the sideways part: that's the swing
	elif rod or stretch > 0.0:
		var k := _spring_k(state)
		v -= n * stretch * k * delta
		v -= n * radial * clampf(0.5 * sqrt(k) * delta, 0.0, 1.0)  # damping along the rope only
	return v


## Hard rope / rod: put the body back on the length after it moved.
static func _hard_correct(body: Node, state: Dictionary) -> void:
	var geo := _geometry(state)
	var n = geo[0]
	var stretch: float = geo[1] - geo[2]
	var rod := _is_rod(state)
	if not rod and stretch <= 0.0005:
		return
	if rod and absf(stretch) <= 0.0005:
		return
	if _is_character(body):
		body.move_and_collide(-n * stretch)  # stops at walls instead of passing through them
	else:
		body.global_position -= n * stretch
	var radial: float = body.velocity.dot(n)
	if rod or radial > 0.0:
		body.velocity -= n * radial


## While swinging (or flying after letting go), Character Physics friction and
## the movement bricks would replace the sideways speed every frame. Put the
## swing's speed back and let movement input push it instead.
static func _keep_swing_speed(body: Node, state: Dictionary, delta: float) -> void:
	if not state.has("vel"):
		return
	var base = state["vel"]
	var settings: Dictionary = state.get("settings", {})
	var control := float(settings.get("swing_control", 1.0))
	if body is CharacterBody3D:
		var push := _requested_3d(body) * control * delta
		body.velocity = Vector3(base.x + push.x, body.velocity.y, base.z + push.z)
	elif body is CharacterBody2D:
		var push_x := _requested_2d(body).x * control * delta
		body.velocity = Vector2(base.x + push_x, body.velocity.y)


## The walking speed the movement bricks asked for this frame (3D).
static func _requested_3d(body: Node) -> Vector3:
	if not bool(body.get("_logic_brick_character_motion_active")):
		return Vector3.ZERO
	if bool(body.get("_logic_brick_character_use_acceleration")):
		var t = body.get("_logic_brick_character_target_velocity")
		if t is Vector3:
			return Vector3(t.x, 0.0, t.z)
	return Vector3(body.velocity.x, 0.0, body.velocity.z)


## The walking speed Motion 2D asked for this frame (2D).
static func _requested_2d(body: Node) -> Vector2:
	if not bool(body.get("_logic_brick_character_2d_motion_active")):
		return Vector2.ZERO
	var t = body.get("_logic_brick_character_2d_target_velocity")
	return t if t is Vector2 else Vector2.ZERO


## [direction from anchor to the From end, distance, rope length]
static func _geometry(state: Dictionary) -> Array:
	var p = _pos(state["from"])
	var a = _pos(state["anchor"])
	var d = p - a
	var dist: float = d.length()
	var n = d / dist if dist > 0.00001 else (Vector3.DOWN if d is Vector3 else Vector2.DOWN)
	return [n, dist, _length(state)]


static func _length(state: Dictionary) -> float:
	var settings: Dictionary = state.get("settings", {})
	var length := float(state.get("attached_length", 1.0))
	if str(settings.get("length_mode", "when_attached")) == "fixed":
		length = float(settings.get("length", 1.0))
	return maxf(length, MIN_LENGTH)


static func _stiffness(state: Dictionary) -> float:
	return clampf(float(state.get("settings", {}).get("stiffness", 100.0)), 0.0, 100.0)


## Stiffness 0-99 as a spring strength (speed change per second per unit of stretch).
static func _spring_k(state: Dictionary) -> float:
	var s := _stiffness(state) / 100.0
	return 2.0 + 300.0 * s * s


static func _is_rod(state: Dictionary) -> bool:
	return str(state.get("settings", {}).get("rope_type", "rope")) == "rod"


static func _active(state: Dictionary) -> bool:
	return int(state.get("frame", -10)) == Engine.get_physics_frames() \
			and _usable(state.get("from")) and _usable(state.get("anchor"))


static func _grounded(body: Node) -> bool:
	if "_on_ground" in body:
		return bool(body.get("_on_ground"))
	if _is_character(body):
		return body.is_on_floor()
	return false


## Top-down characters (Floating motion mode) never swing: there's no "down".
static func _top_down(body: Node) -> bool:
	return "motion_mode" in body and int(body.get("motion_mode")) == 1


static func _is_character(node: Node) -> bool:
	return node is CharacterBody3D or node is CharacterBody2D


static func _same_space(a: Node, b: Node) -> bool:
	return (a is Node3D and b is Node3D) or (a is Node2D and b is Node2D)


static func _pos(node: Node):
	return node.global_position


## Draw the rope's line, drooping when slack (a Rod never droops).
static func _draw_rope(caller: Node, state: Dictionary) -> void:
	var a: Array = state.get("line", [])
	if a.size() != 6:
		return
	var settings: Dictionary = state.get("settings", {})
	var sag_length := -1.0
	var segments := 0
	if bool(settings.get("sag", false)) and not _is_rod(state):
		sag_length = _length(state)
		segments = clampi(int(settings.get("sag_segments", 12)), 2, 64)
	update(caller, a[0], a[1], a[2], a[3], a[4], a[5], sag_length, segments)


# ---------------------------------------------------------------------------
# Sag
# ---------------------------------------------------------------------------

## count + 1 points from a to b, drooping toward down when the ends are closer
## than length. The droop is sideways to the line (a slack rope hanging
## straight down has nothing to droop into). The depth is a little under that
## of a V-shaped rope of that length, which reads as a natural curve.
static func _curve(a, b, length: float, count: int, down) -> Array:
	var d = b - a
	var dist: float = d.length()
	var depth := 0.0
	if length > dist:
		depth = 0.87 * 0.5 * sqrt(length * length - dist * dist)
	var perp = down
	if dist > 0.00001:
		var dir = d / dist
		perp = down - dir * down.dot(dir)
	var pts := []
	for i in count + 1:
		var t := float(i) / float(count)
		pts.append(a + d * t + perp * depth * 4.0 * t * (1.0 - t))
	return pts


## 3D: lay copies of the line mesh along the curve; hide the line itself.
static func _sag_3d(line: Node3D, a: Vector3, b: Vector3, axis: String, length: float, count: int, caller: Node = null) -> void:
	var segments := _segments_3d(line, axis, count)
	if segments.is_empty():
		_stretch_3d(line, a, b, axis)
		return
	line.visible = false
	var pts := _curve(a, b, length, count, Vector3.DOWN)
	_rest_on_ground(line, a, b, pts, count, caller)
	for i in count:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		# Overlap neighbours a little so the bends don't show gaps.
		var ext := (p1 - p0) * 0.04
		var seg: Node3D = segments[i]
		seg.visible = true
		_stretch_3d(seg, p0 - ext, p1 + ext, axis)


## A drooping rope lies on the floor instead of sinking through it: each
## point that dropped below the straight line is raised to whatever solid is
## under it (a ray from the straight line down to the point).
static func _rest_on_ground(line: Node3D, a: Vector3, b: Vector3, pts: Array, count: int, caller: Node) -> void:
	if not line.is_inside_tree():
		return
	var space := line.get_world_3d().direct_space_state
	if space == null:
		return
	var exclude: Array[RID] = []
	if caller is CollisionObject3D:
		exclude.append((caller as CollisionObject3D).get_rid())
	var thickness := 0.03
	for i in range(1, count):
		var p: Vector3 = pts[i]
		var top := a.lerp(b, float(i) / float(count))
		if top.y - p.y < 0.01:
			continue
		var query := PhysicsRayQueryParameters3D.create(top, p)
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			pts[i] = hit["position"] + Vector3.UP * thickness


## The line's segment copies, made (or topped up / trimmed) to count. They are
## siblings of the line, so the line's own stretch never distorts them, and
## they are freed with the line.
static func _segments_3d(line: Node3D, axis: String, count: int) -> Array:
	var segments: Array = line.get_meta(SEGMENTS_META, [])
	segments = segments.filter(func(s): return is_instance_valid(s) and s.is_inside_tree())
	var parent := line.get_parent()
	if parent == null:
		return []
	var base := _base_3d(line, axis)  # measured from the line before any stretch
	while segments.size() < count:
		var seg := line.duplicate(0) as Node3D  # no script, groups or signals
		if seg == null:
			return []
		for child in seg.get_children():
			child.free()  # just the mesh: no collision shapes or other children
		for key in seg.get_meta_list():
			seg.remove_meta(key)
		seg.name = "%s_Seg%d" % [line.name, segments.size()]
		seg.scale = base[1]
		seg.set_meta(BASE_META, base)
		parent.add_child(seg)
		segments.append(seg)
	while segments.size() > count:
		var extra = segments.pop_back()
		extra.queue_free()
	line.set_meta(SEGMENTS_META, segments)
	if not line.has_meta("_lb_line_segments_hooked"):
		line.set_meta("_lb_line_segments_hooked", true)
		line.tree_exiting.connect(func():
			for seg in line.get_meta(SEGMENTS_META, []):
				if is_instance_valid(seg):
					seg.queue_free()
		, CONNECT_ONE_SHOT)
	return segments


static func _show_segments(line: Node, shown: bool) -> void:
	if not line.has_meta(SEGMENTS_META):
		return
	for seg in line.get_meta(SEGMENTS_META):
		if is_instance_valid(seg):
			seg.visible = shown

