extends RefCounted

## Point-and-click helpers used by:
##   Mouse action ...... Move To Mouse Click (walk where the player clicks)
##   Arrived trigger ... fires when that walk ends
##   Mouse trigger ..... Ignore Clicks On UI, and Hover Object over Area3D hotspots
##   RTS orders ........ Move To Mouse Click > Selected Units Only: only units in
##                       the selected group answer a click, and they spread out
##                       in a grid around the clicked point (formation_goal()).
##
## A walk is kept as metadata on the node that walks (usually the player), so
## an Arrived trigger on any object (a door, an NPC) can ask about it.
##
## Generated scripts use this file as:
##     const LBPointClick = preload("res://addons/logic_bricks/runtime/point_click.gd")
##     LBPointClick.click_move(self, mover, "walk_0", options, delta)   # every frame
##     LBPointClick.mouse_over_ui(get_viewport())

const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")

const WALK_META := "_lb_point_click"
const PICK_DISTANCE := 10000.0
const STUCK_SECONDS := 1.0
const ORDERS_META := "_lb_point_click_orders"


## True when the mouse is over a piece of UI that should get the click instead
## of the world: a button, a panel, an inventory slot, a dialog box...
## An invisible layout node (a plain Control, VBox, Grid, Margin...) that covers
## most of the screen doesn't count, because UI scenes often have a full-screen
## root like that over the whole game.
static func mouse_over_ui(viewport: Viewport) -> bool:
	if viewport == null:
		return false
	var hovered := viewport.gui_get_hovered_control()
	if hovered == null or not hovered.is_visible_in_tree():
		return false
	if _is_layout_only(hovered):
		var screen := viewport.get_visible_rect().size
		var rect := hovered.get_global_rect()
		if rect.size.x * rect.size.y >= screen.x * screen.y * 0.5:
			return false  # a full-screen root, not a piece of UI
	return true


const LAYOUT_ONLY := ["Control", "BoxContainer", "HBoxContainer", "VBoxContainer", "GridContainer",
	"MarginContainer", "CenterContainer", "AspectRatioContainer", "FlowContainer", "HFlowContainer", "VFlowContainer"]


## Draws nothing by itself (only arranges its children).
static func _is_layout_only(control: Control) -> bool:
	return control.get_class() in LAYOUT_ONLY


## What is under the mouse in 3D: {"position", "collider", "normal"}, or {} if
## nothing. Area3D hotspots are found too, but an area never hides what is
## behind it unless it is the thing you asked for. exclude = nodes to ignore
## (with everything inside them), e.g. the player itself.
static func pick_3d(viewport: Viewport, world: World3D, exclude: Array = []) -> Dictionary:
	var camera := viewport.get_camera_3d() if viewport else null
	if camera == null or world == null:
		return {}
	var mouse := viewport.get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * PICK_DISTANCE)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var excluded: Array[RID] = []
	for node in exclude:
		_collect_rids(node, excluded)
	query.exclude = excluded
	var first_area := {}
	for _i in 16:
		var hit := world.direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		if hit.collider is Area3D:
			if first_area.is_empty():
				first_area = hit
			excluded.append(hit.rid)
			query.exclude = excluded
			continue
		# A solid body: an area in front of it counts as the hotspot.
		if not first_area.is_empty():
			var result: Dictionary = hit.duplicate()
			result["collider"] = first_area.collider
			return result
		return hit
	return first_area


## Hover Object in 3D: is target (or something inside it) the thing under the
## mouse? Area3D hotspots count; other areas don't hide solid objects.
static func is_hovering_3d(viewport: Viewport, world: World3D, target: Node, ignore_ui: bool = false) -> bool:
	if target == null or (ignore_ui and mouse_over_ui(viewport)):
		return false
	var camera := viewport.get_camera_3d() if viewport else null
	if camera == null or world == null:
		return false
	var mouse := viewport.get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(mouse) * PICK_DISTANCE)
	query.collide_with_areas = true
	var excluded: Array[RID] = []
	for _i in 16:
		var hit := world.direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return false
		var collider: Object = hit.collider
		if collider == target or (collider is Node and target.is_ancestor_of(collider)):
			return true
		if not collider is Area3D:
			return false  # a solid object is in front
		excluded.append(hit.rid)
		query.exclude = excluded
	return false


static func _collect_rids(node, into: Array[RID]) -> void:
	if not is_instance_valid(node) or not node is Node:
		return
	if node is CollisionObject3D:
		into.append(node.get_rid())
	for child in node.get_children():
		_collect_rids(child, into)


# ---------------------------------------------------------------- walking ---

## The walk state of a node moved by Move To Mouse Click.
static func state(mover: Node) -> Dictionary:
	if mover == null:
		return {}
	if not mover.has_meta(WALK_META):
		mover.set_meta(WALK_META, {
			"walking": false, "goal": Vector3.ZERO, "object": "", "object_ref": null,
			"marker_ref": null, "arrivals": 0, "arrived_object": "", "arrived_ref": null, "stuck": 0.0,
			"pressed": {}, "nav_warned": false, "cancels": 0,
		})
	return mover.get_meta(WALK_META)


static func is_walking(mover: Node) -> bool:
	return mover != null and mover.has_meta(WALK_META) and bool(state(mover).get("walking", false))


## How many walks this mover has finished (goes up by one on every arrival).
static func arrival_count(mover: Node) -> int:
	return int(state(mover).get("arrivals", 0)) if mover else 0


## Name of the object the last finished walk was going to ("" for none).
static func arrived_object(mover: Node) -> String:
	return str(state(mover).get("arrived_object", "")) if mover else ""


## Did the last finished walk go to target (the clicked object was target or
## something inside it, or target's WalkTo marker)?
static func arrived_at(mover: Node, target: Node) -> bool:
	if mover == null or target == null:
		return false
	var ref = state(mover).get("arrived_ref")
	var object = ref.get_ref() if ref else null
	return object is Node and (object == target or target.is_ancestor_of(object))


## Is the current walk going to target?
static func walking_to(mover: Node, target: Node) -> bool:
	if not is_walking(mover) or target == null:
		return false
	var ref = state(mover).get("object_ref")
	var object = ref.get_ref() if ref else null
	return object is Node and (object == target or target.is_ancestor_of(object))


## Name of the object the current (or last) walk is going to.
static func walk_object(mover: Node) -> String:
	return str(state(mover).get("object", "")) if mover else ""


## Stop walking without arriving.
static func stop(mover: Node) -> void:
	if mover == null:
		return
	var s := state(mover)
	if s.walking:
		s.walking = false
		s.cancels = int(s.cancels) + 1
	_set_velocity(mover, Vector3.ZERO, true)


## Start a walk to a world point (used by clicks, and handy for scripts).
static func walk_to(mover: Node3D, goal: Vector3, object: Node = null, marker: Node3D = null, opts: Dictionary = {}) -> void:
	var s := state(mover)
	s.goal = goal
	s.object = str(hotspot_owner(object).name) if object else ""
	s.object_ref = weakref(object) if object else null
	s.marker_ref = weakref(marker) if marker else null
	s.walking = true
	s.stuck = 0.0
	if bool(opts.get("use_navmesh", false)):
		var agent := find_agent(mover, str(opts.get("agent_name", "NavigationAgent3D")))
		if agent:
			agent.target_desired_distance = maxf(0.05, float(opts.get("arrival", 0.1)))
			agent.target_position = goal


## Every frame while the chain is active: start a walk on a new click and keep
## walking toward the goal. key = a name unique to the brick (keeps its own
## "was the button down last frame").
static func click_move(owner: Node, mover: Node, key: String, opts: Dictionary, delta: float) -> void:
	if not mover is Node3D or not mover.is_inside_tree():
		return
	var s := state(mover)
	var button: int = int(opts.get("button", MOUSE_BUTTON_LEFT))
	var down := Input.is_mouse_button_pressed(button)
	var was_down := bool(s.pressed.get(key, false))
	s.pressed[key] = down
	if down and not was_down:
		_on_click(owner, mover, opts)
	if s.walking:
		_step(mover, opts, delta)


static func _on_click(owner: Node, mover: Node3D, opts: Dictionary) -> void:
	var viewport := mover.get_viewport()
	if bool(opts.get("ignore_ui", false)) and mouse_over_ui(viewport):
		return
	# RTS orders: only selected units answer, and the click looks through them
	# (right-clicking the ground under your own army still orders it there).
	var selected_group := str(opts.get("selected_group", ""))
	var exclude: Array = [mover, owner]
	if not selected_group.is_empty():
		if not mover.is_in_group(selected_group):
			return
		exclude.append_array(mover.get_tree().get_nodes_in_group(selected_group))
	var hit := pick_3d(viewport, mover.get_world_3d(), exclude)
	var goal: Vector3
	var object: Node = null
	var marker: Node3D = null
	if hit.is_empty():
		var plane := Plane(Vector3.UP, mover.global_position.y)
		var camera := viewport.get_camera_3d()
		if camera == null:
			return
		var mouse := viewport.get_mouse_position()
		var on_plane = plane.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
		if on_plane == null:
			return
		goal = on_plane
	else:
		goal = hit.position
		object = hit.collider as Node
		var marker_name := str(opts.get("marker_name", "")).strip_edges()
		if object and bool(opts.get("walk_to_markers", false)) and not marker_name.is_empty():
			var found := find_marker(object, marker_name)
			if found:
				marker = found
				goal = found.global_position
				object = found.get_parent()
	if not selected_group.is_empty() and marker == null:
		goal = formation_goal(mover, selected_group, goal, float(opts.get("spread", 0.0)), str(opts.get("button", 0)))
	if bool(opts.get("use_navmesh", false)):
		var agent := find_agent(mover, str(opts.get("agent_name", "NavigationAgent3D")))
		var map := agent.get_navigation_map() if agent else RID()
		if map.is_valid() and not NavigationServer3D.map_get_regions(map).is_empty() and NavigationServer3D.map_get_iteration_id(map) > 0:
			goal = NavigationServer3D.map_get_closest_point(map, goal)
	walk_to(mover, goal, object, marker, opts)


## The WalkTo marker of a clicked object: a child of the clicked collider, or
## of one of its parents (stops at the scene root).
static func find_marker(clicked: Node, marker_name: String) -> Node3D:
	var node := clicked
	var scene_root := clicked.get_tree().current_scene if clicked.is_inside_tree() else null
	while node != null and node != scene_root:
		var found := node.get_node_or_null(NodePath(marker_name))
		if found is Node3D:
			return found
		node = node.get_parent()
	return null


## The name to report for a clicked object. A click on a door's StaticBody3D
## child reports "Door" when the body is just a collision helper: walks up past
## nodes named like "StaticBody3D", "Area3D", "Collision...", "Hotspot", "Body".
static func hotspot_owner(collider: Node) -> Node:
	var node := collider
	var scene_root := collider.get_tree().current_scene if collider.is_inside_tree() else null
	while node != null and node.get_parent() != null and node.get_parent() != scene_root:
		var lower := str(node.name).to_lower()
		var generic := lower.begins_with("staticbody") or lower.begins_with("area3d") or lower.begins_with("collision") or lower.begins_with("hotspot") or lower.begins_with("clickarea") or lower == "body" or lower.begins_with("rigidbody") or lower.begins_with("animatablebody")
		if not generic:
			break
		node = node.get_parent()
	return node


static func find_agent(mover: Node, agent_name: String) -> NavigationAgent3D:
	var found: Node = null
	if not agent_name.is_empty():
		found = mover.get_node_or_null(NodePath(agent_name))
		if found == null:
			found = mover.find_child(agent_name, true, false)
	if not found is NavigationAgent3D:
		for child in mover.get_children():
			if child is NavigationAgent3D:
				return child
		# None yet: add one so a navmesh walk works without extra setup.
		var agent := NavigationAgent3D.new()
		agent.name = agent_name if not agent_name.is_empty() else "NavigationAgent3D"
		agent.path_desired_distance = 0.4
		mover.add_child(agent)
		return agent
	return found


static func _step(mover: Node3D, opts: Dictionary, delta: float) -> void:
	var s := state(mover)
	var goal: Vector3 = s.goal
	var arrival := maxf(0.01, float(opts.get("arrival", 0.1)))
	var lock_y := bool(opts.get("lock_y", true))
	var speed := float(opts.get("speed", 5.0))
	var accel := float(opts.get("accel", 0.0))
	var to_goal := goal - mover.global_position
	if lock_y or bool(opts.get("use_navmesh", false)):
		to_goal.y = 0.0
	if to_goal.length() <= arrival:
		_arrive(mover, opts)
		return
	var aim := goal
	if bool(opts.get("use_navmesh", false)):
		var agent := find_agent(mover, str(opts.get("agent_name", "NavigationAgent3D")))
		var has_navmesh: bool = agent != null and agent.get_navigation_map().is_valid() and not NavigationServer3D.map_get_regions(agent.get_navigation_map()).is_empty()
		if has_navmesh:
			if agent.target_position.distance_to(goal) > 0.01:
				agent.target_position = goal
			if NavigationServer3D.map_get_iteration_id(agent.get_navigation_map()) == 0:
				_set_velocity(mover, Vector3.ZERO, lock_y)
				return  # the navmesh isn't ready on the very first frames
			agent.get_next_path_position()  # keeps the agent's path up to date
			var path := agent.get_current_navigation_path()
			if not path.is_empty():
				# Follow the path corners measured flat (the navmesh usually sits a
				# little above the floor, so 3D distances never get small enough).
				var here := Vector2(mover.global_position.x, mover.global_position.z)
				var reach := clampf(agent.path_desired_distance, 0.2, 0.5)
				# Our own corner index: never goes back (except for a new path), and
				# skips the first point, which is just where the walk started.
				if s.get("path_goal", Vector3.INF) != goal or int(s.get("path_size", -1)) != path.size():
					s.path_goal = goal
					s.path_size = path.size()
					s.path_i = 0
				var i := clampi(maxi(int(s.path_i), agent.get_current_navigation_path_index()), 0, path.size() - 1)
				if i == 0 and path.size() > 1:
					i = 1
				while i < path.size() - 1:
					var corner := Vector2(path[i].x, path[i].z)
					var from := Vector2(path[i - 1].x, path[i - 1].z) if i > 0 else here
					var incoming := corner - from
					if here.distance_to(corner) <= reach or (i > 0 and incoming.length_squared() > 0.0001 and incoming.dot(here - corner) > 0.0):
						i += 1
					else:
						break
				s.path_i = i
				var path_end := Vector2(path[-1].x, path[-1].z)
				if i == path.size() - 1 and here.distance_to(path_end) <= arrival:
					_arrive(mover, opts)  # as close as the navmesh lets us get
					return
				aim = path[i]
		elif not s.nav_warned:
			s.nav_warned = true
			push_warning("Mouse > Move To Mouse Click: Use NavMesh is on but there is no baked NavigationRegion3D in the level, so %s walks in a straight line." % mover.name)
	var direction := aim - mover.global_position
	if lock_y:
		direction.y = 0.0
	if direction.length() < 0.001:
		direction = to_goal
	direction = direction.normalized()
	var wanted := direction * speed
	var velocity := wanted
	if accel > 0.0 and mover is CharacterBody3D:
		var current: Vector3 = mover.velocity
		if lock_y:
			current.y = 0.0
		velocity = current.move_toward(wanted, accel * delta)
	# Never step past the goal in one frame.
	if velocity.length() * delta > to_goal.length() and not bool(opts.get("use_navmesh", false)):
		velocity = velocity.normalized() * (to_goal.length() / maxf(delta, 0.0001))
	_set_velocity(mover, velocity, lock_y)
	if not mover is CharacterBody3D:
		mover.global_position += velocity * delta
	# Stuck against something for a while: give up (no arrival).
	if mover is CharacterBody3D and mover.is_inside_tree():
		var moved := Vector2(mover.get_real_velocity().x, mover.get_real_velocity().z).length()
		if speed > 0.0 and moved < speed * 0.1 and mover.get_slide_collision_count() > 0:
			s.stuck = float(s.stuck) + delta
		else:
			s.stuck = maxf(0.0, float(s.stuck) - delta)
		if s.stuck > STUCK_SECONDS:
			stop(mover)


static func _arrive(mover: Node3D, opts: Dictionary) -> void:
	var s := state(mover)
	s.walking = false
	s.arrivals = int(s.arrivals) + 1
	s.arrived_object = s.object
	s.arrived_ref = s.object_ref
	_set_velocity(mover, Vector3.ZERO, bool(opts.get("lock_y", true)))
	if bool(opts.get("face_on_arrival", false)):
		var facing_name := str(opts.get("facing_node", ""))
		var facing: Node3D = LBLockOn.find_facing(mover, facing_name) if not facing_name.is_empty() else mover
		var axis := str(opts.get("forward_axis", "-z"))
		var marker: Node3D = s.marker_ref.get_ref() if s.marker_ref else null
		var object = s.object_ref.get_ref() if s.object_ref else null
		if facing:
			if marker:
				var forward := -marker.global_basis.z
				forward.y = 0.0
				if forward.length() > 0.001:
					LBLockOn.turn_toward(facing, facing.global_position + forward, axis, 1.0)
			elif object is Node3D:
				LBLockOn.turn_toward(facing, object.global_position, axis, 1.0)


static func _set_velocity(mover: Node, velocity: Vector3, lock_y: bool) -> void:
	if mover is CharacterBody3D:
		mover.velocity.x = velocity.x
		mover.velocity.z = velocity.z
		if not lock_y:
			mover.velocity.y = velocity.y


# ----------------------------------------------------------- RTS orders ---

## Where one selected unit should go when the whole selection is ordered to
## goal: the units stand in a grid around goal, spacing apart, facing the way
## the group is travelling. Worked out once per order (the first unit to ask
## does it for everyone), so every unit gets its own spot and no two share.
## spacing <= 0 sends everyone to goal itself.
static func formation_goal(mover: Node3D, group: String, goal: Vector3, spacing: float, order_key: String) -> Vector3:
	if spacing <= 0.0 or group.is_empty() or not mover.is_inside_tree():
		return goal
	var tree := mover.get_tree()
	var orders: Dictionary = tree.root.get_meta(ORDERS_META, {})
	var key := "%s|%s|%d|%d" % [group, order_key, Engine.get_process_frames(), Engine.get_physics_frames()]
	if not orders.has(key):
		orders.clear()  # only the current order is kept
		orders[key] = _plan_formation(tree, group, goal, spacing)
		tree.root.set_meta(ORDERS_META, orders)
	var plan: Dictionary = orders[key]
	return plan.get(mover.get_instance_id(), goal)


static func _plan_formation(tree: SceneTree, group: String, goal: Vector3, spacing: float) -> Dictionary:
	var units: Array = []
	var center := Vector3.ZERO
	for member in tree.get_nodes_in_group(group):
		if member is Node3D and member.is_inside_tree():
			units.append(member)
			center += member.global_position
	var plan := {}
	if units.is_empty():
		return plan
	center /= units.size()
	# Face the way the group travels (or the camera's way when ordered on the spot).
	var forward := goal - center
	forward.y = 0.0
	if forward.length() < 0.5:
		var camera := tree.root.get_camera_3d()
		forward = -camera.global_basis.z if camera else Vector3.FORWARD
		forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.001 else Vector3.FORWARD
	var right := forward.cross(Vector3.UP).normalized()

	var count := units.size()
	var cols := int(ceil(sqrt(float(count))))
	var rows := int(ceil(float(count) / cols))
	# Front units take the front row, left units the left spots, so paths
	# don't cross much.
	units.sort_custom(func(a, b): return a.global_position.dot(forward) > b.global_position.dot(forward))
	for row in rows:
		var row_units: Array = units.slice(row * cols, mini((row + 1) * cols, count))
		row_units.sort_custom(func(a, b): return a.global_position.dot(right) < b.global_position.dot(right))
		var in_row := row_units.size()
		for col in in_row:
			var side := (col - (in_row - 1) / 2.0) * spacing
			var back := (row - (rows - 1) / 2.0) * spacing
			plan[row_units[col].get_instance_id()] = goal + right * side - forward * back
	return plan
