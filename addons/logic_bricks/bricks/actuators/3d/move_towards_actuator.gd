@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Steering actuator - reusable steering behaviors for game AI and movement.
## Internal file/class identifiers retain MoveTowards for backward compatibility.


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Steering"


func _initialize_properties() -> void:
	properties = {
		"navigation_agent_node_name": "NavigationAgent3D",
		"behavior": "seek",                    # seek, flee, arrive, wander, maintain_distance, orbit, path_follow (shown as "NavMesh")
		"target_mode": "group",                # "group", "node_name", "vector_variable"
		"target_name": "",                     # Group name or node name of target
		"target_variable": "",     # Vector3 variable target
		"arrival_distance": "1.0",               # Distance at which target is considered reached
		"slowing_distance": "5.0",               # Arrive: start slowing inside this distance
		"desired_distance": "5.0",               # Maintain Distance: preferred range
		"distance_tolerance": "0.5",             # Maintain Distance: no-move band
		"orbit_distance": "5.0",                 # Orbit: preferred radius
		"orbit_direction": "clockwise",          # clockwise / counterclockwise
		"wander_amount": "45.0",                 # Wander: max heading change in degrees
		"wander_frequency": "1.5",               # Wander: seconds between heading changes
		"velocity": "5.0",                       # Movement speed; accepts numbers, variables, or expressions
		"acceleration": "0.0",                   # Acceleration (0 = instant, >0 = gradual); accepts expressions
		"turn_speed": "0.0",                     # Turn speed in degrees/sec (0 = instant rotation); accepts expressions
		"face_target": false,                  # Whether to rotate toward target
		"facing_axis": "+z",                   # Which axis points toward target
		"use_navmesh_normal": false,           # Use navmesh surface normal for up direction
		"corner_clearance": "0.3",             # NavMesh: how wide to swing around path corners
		"self_terminate": false,               # Stop executing when target reached
		"lock_y_velocity": true                # Lock Y axis velocity — keep true when paired with Character Actuator so jumps aren't cancelled
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "navigation_agent_node_name",
			"type": TYPE_STRING,
			"default": "NavigationAgent3D",
			"placeholder": "NavigationAgent3D node name"
		},
		{
			"name": "behavior",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Seek,Flee,Arrive,Wander,Maintain Distance,Orbit,NavMesh:path_follow",
			"default": "seek"
		},
		{
			"name": "target_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Group,Node Name,Vector Variable",
			"default": "group"
		},
		{
			"name": "target_name", "required": true, "required_label": "a target group or node name", "required_if": {"target_mode": ["group", "node_name"]}, "required_unless": {"behavior": "wander"}, "group_picker": true, "group_picker_if": {"target_mode": "group"},
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "target_variable", "required": true, "required_label": "a Vector3 target variable", "required_if": {"target_mode": "vector_variable"}, "required_unless": {"behavior": "wander"},
			"type": TYPE_STRING,
			"default": "",
			"visible_if": {"target_mode": "vector_variable"}
		},
		{
			"name": "arrival_distance",
			"type": TYPE_STRING,
			"default": "1.0"
		},
		{
			"name": "slowing_distance",
			"type": TYPE_STRING,
			"default": "5.0"
		},
		{
			"name": "desired_distance",
			"type": TYPE_STRING,
			"default": "5.0"
		},
		{
			"name": "distance_tolerance",
			"type": TYPE_STRING,
			"default": "0.5"
		},
		{
			"name": "orbit_distance",
			"type": TYPE_STRING,
			"default": "5.0"
		},
		{
			"name": "orbit_direction",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Clockwise,Counterclockwise",
			"default": "clockwise"
		},
		{
			"name": "wander_amount",
			"type": TYPE_STRING,
			"default": "45.0"
		},
		{
			"name": "wander_frequency",
			"type": TYPE_STRING,
			"default": "1.5"
		},
		{
			"name": "velocity",
			"type": TYPE_STRING,
			"default": "5.0"
		},
		{
			"name": "acceleration",
			"type": TYPE_STRING,
			"default": "0.0"
		},
		{
			"name": "turn_speed",
			"type": TYPE_STRING,
			"default": "0.0"
		},
		{
			"name": "face_target",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "facing_axis",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "+X,-X,+Y,-Y,+Z,-Z",
			"default": "+z"
		},
		{
			"name": "corner_clearance",
			"type": TYPE_STRING,
			"default": "0.3"
		},
		{
			"name": "use_navmesh_normal",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "self_terminate",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "lock_y_velocity",
			"type": TYPE_BOOL,
			"default": true
		}
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Steers a node using reusable movement behaviors.\nSeek: move toward a target\nFlee: move away\nArrive: slow as the target is reached\nWander: move with changing randomized headings\nMaintain Distance: approach or retreat to hold a range\nOrbit: circle a target\nNavMesh: use NavigationAgent3D for obstacle-aware movement.",
		"behavior": "Seek: move directly toward the target.\nFlee: move directly away.\nArrive: approach and smoothly slow near the target.\nWander: move without a target using randomized heading changes.\nMaintain Distance: move closer or farther to stay near a desired range.\nOrbit: circle the target while correcting toward an orbit radius.\nNavMesh: use NavigationAgent3D to navigate around obstacles.",
		"target_mode": "How to find the target:\nGroup: find the nearest node in the named group\nNode Name: find a node anywhere in the scene tree by name",
		"target_name": "Group name or node name to target.\nFor Group: the nearest node in this group will be used.\nFor Node Name: finds a node anywhere in the scene tree.",
		"target_variable": "Name of a local or GlobalVars Vector3 variable containing the destination position.",
		"arrival_distance": "Distance at which the target is considered reached. Accepts numbers, variable names, or math expressions.",
		"slowing_distance": "Arrive only. Begin reducing speed when inside this distance.",
		"desired_distance": "Maintain Distance only. Preferred distance from the target.",
		"distance_tolerance": "Maintain Distance only. Allowed distance above or below the preferred range before movement begins.",
		"orbit_distance": "Orbit only. Preferred radius around the target.",
		"orbit_direction": "Orbit only. Choose clockwise or counterclockwise movement.",
		"wander_amount": "Wander only. Maximum heading change, in degrees, each time a new wander direction is chosen.",
		"wander_frequency": "Wander only. Seconds between randomized heading changes.",
		"velocity": "Movement speed. Accepts numbers, variable names, or math expressions.",
		"acceleration": "Acceleration rate. 0 = instant full speed. Accepts numbers, variable names, or math expressions.",
		"turn_speed": "Rotation speed in degrees/sec. 0 = instant. Accepts numbers, variable names, or math expressions.",
		"face_target": "Rotate the node to face the target.",
		"facing_axis": "Which local axis points toward the target.",
		"use_navmesh_normal": "Align to navmesh surface normal (NavMesh only).",
		"corner_clearance": "NavMesh only. How far (in meters) to swing wide of each corner on the path so the body does not clip it. 0 = hug corners exactly. Accepts numbers, variable names, or math expressions.",
		"self_terminate": "Stop executing the rest of this chain once the target is reached (Arrive, NavMesh, and Seek toward a Vector Variable). Seek toward a Group or Node Name always stops at the Arrival Distance, so it doesn't need this.",
		"lock_y_velocity": "Lock vertical (Y) velocity to zero when calculating movement direction.\nKeep ON (default) when paired with a Character Actuator — otherwise the target's height difference can bleed into the direction vector and fight gravity / jump velocity.\nTurn OFF only if you want the enemy to fly directly toward an airborne target.",
	}


## Convert a value to a code expression.
## If it's a number (or string of a number), returns the numeric literal.
## Otherwise returns it as-is (a variable name or expression).
## True only when the user entered a literal numeric value greater than zero.
## Variable/expression values are treated as potentially non-zero so generated code preserves them.

## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var behavior = str(properties.get("behavior", "seek")).to_lower().replace(" ", "_")
	var needs_target = behavior != "wander"
	var target_mode = str(properties.get("target_mode", "group")).to_lower().replace(" ", "_")
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"navigation_agent_node_name", "use_navmesh_normal", "corner_clearance":
					shown[child] = (behavior == "path_follow")
				"target_mode":
					shown[child] = needs_target
				"target_name":
					shown[child] = needs_target and target_mode != "vector_variable"
				"target_variable":
					shown[child] = needs_target and target_mode == "vector_variable"
				"arrival_distance":
					shown[child] = behavior in ["seek", "flee", "arrive", "path_follow"]
				"slowing_distance":
					shown[child] = (behavior == "arrive")
				"desired_distance", "distance_tolerance":
					shown[child] = (behavior == "maintain_distance")
				"orbit_distance", "orbit_direction":
					shown[child] = (behavior == "orbit")
				"wander_amount", "wander_frequency":
					shown[child] = (behavior == "wander")
				"self_terminate":
					shown[child] = behavior in ["seek", "flee", "arrive", "path_follow"]
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var navigation_agent_node_name = str(properties.get("navigation_agent_node_name", "NavigationAgent3D")).strip_edges()
	var behavior = properties.get("behavior", "seek")
	var target_mode = properties.get("target_mode", "group")
	var target_name = properties.get("target_name", properties.get("target_group", ""))  # fallback for legacy
	var target_variable = _sanitize_identifier(str(properties.get("target_variable", "")))
	var arrival_distance = properties.get("arrival_distance", "1.0")
	var slowing_distance = properties.get("slowing_distance", "5.0")
	var desired_distance = properties.get("desired_distance", "5.0")
	var distance_tolerance = properties.get("distance_tolerance", "0.5")
	var orbit_distance = properties.get("orbit_distance", "5.0")
	var orbit_direction = properties.get("orbit_direction", "clockwise")
	var wander_amount = properties.get("wander_amount", "45.0")
	var wander_frequency = properties.get("wander_frequency", "1.5")
	var vel = properties.get("velocity", "5.0")
	var acceleration = properties.get("acceleration", "0.0")
	var turn_speed = properties.get("turn_speed", "0.0")
	var face_target = properties.get("face_target", false)
	var facing_axis = properties.get("facing_axis", "+z")
	var use_navmesh_normal = properties.get("use_navmesh_normal", false)
	var corner_clearance = properties.get("corner_clearance", "0.3")
	var self_terminate = properties.get("self_terminate", false)
	var lock_y_velocity = properties.get("lock_y_velocity", true)

	# Normalize enums
	if typeof(behavior) == TYPE_STRING:
		behavior = behavior.to_lower().replace(" ", "_")
	if typeof(facing_axis) == TYPE_STRING:
		facing_axis = facing_axis.to_lower()
	if typeof(target_mode) == TYPE_STRING:
		target_mode = target_mode.to_lower().replace(" ", "_")
	if typeof(orbit_direction) == TYPE_STRING:
		orbit_direction = orbit_direction.to_lower().replace(" ", "_")

	var code_lines: Array[String] = []
	var member_vars: Array[String] = []

	# Early exit if the selected target source is empty
	if behavior != "wander":
		if target_mode == "vector_variable" and target_variable.is_empty():
			code_lines.append("push_warning(\"Steering Actuator: Vector Variable target mode requires a Vector3 variable name in this actuator.\")")
			return {"actuator_code": "\n".join(code_lines)}
		if target_mode != "vector_variable" and str(target_name).is_empty():
			code_lines.append("pass  # Steering: no target name set")
			return {"actuator_code": "\n".join(code_lines)}

	# For path_follow, cache the NavigationAgent3D and keep the path solver's state
	var nav_var = "_nav_agent_%s" % chain_name
	if behavior == "path_follow":
		member_vars.append("var %s: NavigationAgent3D = null" % nav_var)
		_append_find_node_helpers(member_vars)
		member_vars.append_array(_path_follow_member_vars(chain_name))

	# Wander keeps its heading between physics frames.
	if behavior == "wander":
		member_vars.append("var _steer_wander_dir_%s: Vector3 = Vector3.ZERO" % chain_name)
		member_vars.append("var _steer_wander_timer_%s: float = 0.0" % chain_name)

	match behavior:
		"seek", "flee":
			if target_mode == "vector_variable":
				code_lines.append(_generate_vector_direct_movement(behavior, target_variable, arrival_distance, vel, acceleration, turn_speed, face_target, facing_axis, lock_y_velocity, self_terminate))
			else:
				code_lines.append(_generate_direct_movement(behavior, target_mode, target_name, arrival_distance, vel, acceleration, turn_speed, face_target, facing_axis, lock_y_velocity, self_terminate))

		"arrive", "maintain_distance", "orbit":
			if target_mode == "vector_variable":
				code_lines.append(_generate_vector_advanced_movement(behavior, target_variable, arrival_distance, slowing_distance, desired_distance, distance_tolerance, orbit_distance, orbit_direction, vel, acceleration, turn_speed, face_target, facing_axis, lock_y_velocity, self_terminate))
			else:
				code_lines.append(_generate_advanced_movement(behavior, target_mode, target_name, arrival_distance, slowing_distance, desired_distance, distance_tolerance, orbit_distance, orbit_direction, vel, acceleration, turn_speed, face_target, facing_axis, lock_y_velocity, self_terminate))

		"wander":
			code_lines.append(_generate_wander_movement(chain_name, wander_amount, wander_frequency, vel, acceleration, turn_speed, face_target, facing_axis, lock_y_velocity))

		"path_follow":
			if target_mode == "vector_variable":
				code_lines.append(_generate_vector_pathfinding_movement(chain_name, target_variable, nav_var, navigation_agent_node_name, arrival_distance, vel, acceleration, turn_speed, face_target, facing_axis, use_navmesh_normal, lock_y_velocity, self_terminate, corner_clearance))
			else:
				code_lines.append(_generate_pathfinding_movement(chain_name, target_mode, target_name, nav_var, navigation_agent_node_name, arrival_distance, vel, acceleration, turn_speed, face_target, facing_axis, use_navmesh_normal, lock_y_velocity, self_terminate, corner_clearance))

		_:
			code_lines.append("pass  # Unknown behavior")

	var result = {
		"actuator_code": "\n".join(code_lines)
	}
	if member_vars.size() > 0:
		result["member_vars"] = member_vars
	return result


func _generate_direct_movement(behavior: String, target_mode: String, target_name: String, arrival_dist, vel, accel, turn, face: bool, axis: String, lock_y: bool, terminate: bool) -> String:
	var lines: Array[String] = []
	var escaped = _gd_string(target_name)

	# Find target based on mode (only Node3D targets, never this node itself)
	if target_mode == "node_name":
		lines.append("var _nearest_target = _lb_find_target(\"%s\")" % escaped)
		lines.append("if not (_nearest_target is Node3D) or _nearest_target == self:")
		lines.append("\t_nearest_target = null")
		lines.append("var _nearest_dist = global_position.distance_to(_nearest_target.global_position) if _nearest_target else INF")
	else:
		# Group mode — find nearest Node3D in group, excluding self
		lines.append("var _nearest_target = null")
		lines.append("var _nearest_dist = INF")
		lines.append("for _t in get_tree().get_nodes_in_group(\"%s\"):" % escaped)
		lines.append("\tif _t is Node3D and _t != self:")
		lines.append("\t\tvar _dist = global_position.distance_to(_t.global_position)")
		lines.append("\t\tif _dist < _nearest_dist:")
		lines.append("\t\t\t_nearest_dist = _dist")
		lines.append("\t\t\t_nearest_target = _t")
	lines.append("if _nearest_target:")

	var indent = "\t"

	var arrival_expr = _numeric_expr(arrival_dist)
	var vel_expr = _numeric_expr(vel)
	var accel_expr = _numeric_expr(accel)

	# Calculate movement direction. Seeking stops inside the arrival distance
	# (velocity goes to zero) instead of returning early, which skipped the
	# rest of the chain and left the old velocity running.
	lines.append("%svar _to_target = _nearest_target.global_position - global_position" % indent)

	if behavior == "flee":
		lines.append("%svar _move_dir = -_to_target.normalized()" % indent)
	else:
		lines.append("%svar _move_dir = _to_target.normalized() if _nearest_dist > (%s) else Vector3.ZERO" % [indent, arrival_expr])

	# Lock Y if needed
	if lock_y:
		lines.append("%s_move_dir.y = 0.0" % indent)
		lines.append("%s_move_dir = _move_dir.normalized()" % indent)

	# Apply velocity
	if _literal_gt_zero(accel):
		lines.append("%svar _target_vel = _move_dir * (%s)" % [indent, vel_expr])
		lines.append("%svar _current_vel = Vector3.ZERO" % indent)
		lines.append("%svar _cb3d = (self as Node) as CharacterBody3D" % indent)
		lines.append("%svar _rb3d = (self as Node) as RigidBody3D" % indent)
		lines.append("%sif _cb3d:" % indent)
		lines.append("%s\t_current_vel = Vector3(_cb3d.velocity.x, 0.0, _cb3d.velocity.z)" % indent)
		lines.append("%selif _rb3d:" % indent)
		lines.append("%s\t_current_vel = Vector3(_rb3d.linear_velocity.x, 0.0, _rb3d.linear_velocity.z)" % indent)
		lines.append("%svar _new_vel = _current_vel.move_toward(_target_vel, (%s) * _delta)" % [indent, accel_expr])
	else:
		lines.append("%svar _new_vel = _move_dir * (%s)" % [indent, vel_expr])

	# Face target if enabled
	if face:
		var face_target_pos = "_nearest_target.global_position" if behavior == "seek" else "global_position - _to_target"
		var face_code = _generate_look_at_code(face_target_pos, axis, turn)
		for line in face_code.split("\n"):
			lines.append(indent + line)

	# Apply movement
	if not _literal_gt_zero(accel):
		lines.append("%svar _cb3d = (self as Node) as CharacterBody3D" % indent)
		lines.append("%svar _rb3d = (self as Node) as RigidBody3D" % indent)
	lines.append("%sif _cb3d:" % indent)
	lines.append("%s\t_cb3d.velocity.x = _new_vel.x" % indent)
	lines.append("%s\t_cb3d.velocity.z = _new_vel.z" % indent)
	if not lock_y:
		lines.append("%s\t_cb3d.velocity.y = _new_vel.y" % indent)
	lines.append("%selif _rb3d:" % indent)
	if lock_y:
		lines.append("%s\t_rb3d.linear_velocity = Vector3(_new_vel.x, _rb3d.linear_velocity.y, _new_vel.z)" % indent)
	else:
		lines.append("%s\t_rb3d.linear_velocity = _new_vel" % indent)
	lines.append("%selse:" % indent)
	lines.append("%s\tglobal_position += _new_vel * _delta" % indent)
	# Target gone: stop the steering velocity instead of drifting on.
	lines.append("else:")
	lines.append("\tvar _stop_cb3d = (self as Node) as CharacterBody3D")
	lines.append("\tif _stop_cb3d:")
	lines.append("\t\t_stop_cb3d.velocity.x = 0.0")
	lines.append("\t\t_stop_cb3d.velocity.z = 0.0")

	return "\n".join(lines)


func _generate_pathfinding_movement(chain_name: String, target_mode: String, target_name: String, nav_var: String, nav_node_name: String, arrival_dist, vel, accel, turn, face: bool, axis: String, use_normal: bool, lock_y: bool, terminate: bool, corner_clearance = "0.3") -> String:
	var lines: Array[String] = []
	var escaped = _gd_string(target_name)

	# Resolve NavigationAgent3D by typed node name
	lines.append("var _nav_name_%s = \"%s\"" % [chain_name, _gd_string(nav_node_name)])
	lines.append("if _nav_name_%s.is_empty():" % chain_name)
	lines.append("\tpush_warning(\"Steering: No NavigationAgent3D node name set\")")
	lines.append("elif not is_instance_valid(" + nav_var + ") or " + nav_var + ".name != _nav_name_%s:" % chain_name)
	lines.append("\t" + nav_var + " = null  # cleared first so a failed lookup never keeps a stale target")
	lines.append("\tvar _found_nav_%s = _lb_find_target(_nav_name_%s, \"NavigationAgent3D\")" % [chain_name, chain_name])
	lines.append("\tif _found_nav_%s is NavigationAgent3D:" % chain_name)
	lines.append("\t\t" + nav_var + " = _found_nav_%s" % chain_name)
	lines.append("\telif _found_nav_%s:" % chain_name)
	lines.append("\t\tpush_warning(\"Steering: node '\" + str(_nav_name_%s) + \"' is not a NavigationAgent3D\")" % chain_name)

	lines.append("if not %s:" % nav_var)
	lines.append("\tpush_warning(\"Steering: No NavigationAgent3D found for '%s'\")" % nav_var)
	lines.append("else:")

	# Find target based on mode
	if target_mode == "node_name":
		lines.append("\tvar _nearest_target = _lb_find_target(\"%s\")" % escaped)
		lines.append("\tif _nearest_target and _nearest_target is Node3D:")
		lines.append("\t\tvar _nearest_dist = global_position.distance_to(_nearest_target.global_position)")
	else:
		# Group mode — find nearest in group
		lines.append("\tvar _targets = get_tree().get_nodes_in_group(\"%s\")" % escaped)
		lines.append("\tif _targets.size() > 0:")
		lines.append("\t\tvar _nearest_target = null")
		lines.append("\t\tvar _nearest_dist = INF")
		lines.append("\t\tfor _t in _targets:")
		lines.append("\t\t\tif not (_t is Node3D) or _t == self:")
		lines.append("\t\t\t\tcontinue  # only other Node3D members can be followed")
		lines.append("\t\t\tvar _dist = global_position.distance_to(_t.global_position)")
		lines.append("\t\t\tif _dist < _nearest_dist:")
		lines.append("\t\t\t\t_nearest_dist = _dist")
		lines.append("\t\t\t\t_nearest_target = _t")
		lines.append("\t\t")
		lines.append("\t\tif _nearest_target:")

	var indent = "\t\t" if target_mode == "node_name" else "\t\t\t"
	var arrival_expr = _numeric_expr(arrival_dist)

	# Arrival check
	if terminate:
		lines.append("%sif _nearest_dist <= (%s):" % [indent, arrival_expr])
		lines.append("%s\treturn  # Target reached, self-terminate" % indent)

	_append_path_follow_solver(lines, indent, chain_name, nav_var, "_nearest_target.global_position", vel, accel, turn, face, axis, lock_y, corner_clearance)
	return "\n".join(lines)


## NavMesh solver shared by the target and Vector Variable modes.
## Appends generated code (at `indent`) that steers along the NavigationAgent3D path.
##  - Repaths only when the goal moves (setting target_position always forces a repath).
##  - Advances waypoints by flat XZ distance, so a body whose origin sits below or above
##    the navmesh surface still "reaches" a corner instead of grinding against it.
##  - Swings wide of path corners by Corner Clearance (clamped to the navmesh).
##  - Slides along walls it is touching instead of pushing into them.
##  - Detects real lack of progress and recovers (skip corner, sidestep along the wall, repath).
func _append_path_follow_solver(lines: Array[String], indent: String, chain_name: String, nav_var: String, goal_expr: String, vel, accel, turn, face: bool, axis: String, lock_y: bool, corner_clearance) -> void:
	var p := "_pf_%s" % chain_name
	var vel_expr = _numeric_expr(vel)
	var accel_expr = _numeric_expr(accel)
	var clearance_expr = _numeric_expr(corner_clearance)
	var I := indent
	lines.append("%svar _pf_goal: Vector3 = %s" % [I, goal_expr])
	lines.append("%svar _pf_cb = (self as Node) as CharacterBody3D" % I)
	lines.append("%svar _pf_rb = (self as Node) as RigidBody3D" % I)
	# Repath only when the goal really moved (or after a stuck recovery).
	lines.append("%s# Only ask for a new path when the goal has moved (every request recalculates it)" % I)
	lines.append("%sif not %s_has_goal or Vector2(_pf_goal.x - %s_goal.x, _pf_goal.z - %s_goal.z).length() > 0.25 or absf(_pf_goal.y - %s_goal.y) > 1.0:" % [I, p, p, p, p])
	lines.append("%s\t%s.target_position = _pf_goal" % [I, nav_var])
	lines.append("%s\t%s_goal = _pf_goal" % [I, p])
	lines.append("%s\t%s_has_goal = true" % [I, p])
	lines.append("%sif not %s.is_navigation_finished():" % [I, nav_var])
	var J := I + "\t"
	lines.append("%s%s.get_next_path_position()  # keeps the agent's path up to date" % [J, nav_var])
	lines.append("%svar _pf_path: PackedVector3Array = %s.get_current_navigation_path()" % [J, nav_var])
	lines.append("%sif _pf_path.size() > 0:" % J)
	var K := J + "\t"
	lines.append("%svar _pf_here = Vector2(global_position.x, global_position.z)" % K)
	lines.append("%svar _pf_reach = clampf(%s.path_desired_distance, 0.15, 0.5)" % [K, nav_var])
	lines.append("%svar _pf_i: int = clampi(%s.get_current_navigation_path_index(), 0, _pf_path.size() - 1)" % [K, nav_var])
	# Waypoint advancement on the ground plane: close enough, or already past the corner.
	lines.append("%s# Skip path corners we are on top of or already past (measured flat, ignoring height)" % K)
	lines.append("%swhile _pf_i < _pf_path.size() - 1:" % K)
	lines.append("%s\tvar _pf_wp = Vector2(_pf_path[_pf_i].x, _pf_path[_pf_i].z)" % K)
	lines.append("%s\tvar _pf_from = Vector2(_pf_path[_pf_i - 1].x, _pf_path[_pf_i - 1].z) if _pf_i > 0 else _pf_here" % K)
	lines.append("%s\tvar _pf_in = _pf_wp - _pf_from" % K)
	lines.append("%s\tif _pf_here.distance_to(_pf_wp) <= _pf_reach or (_pf_i > 0 and _pf_in.length_squared() > 0.0001 and _pf_in.dot(_pf_here - _pf_wp) > 0.0):" % K)
	lines.append("%s\t\t_pf_i += 1" % K)
	lines.append("%s\telse:" % K)
	lines.append("%s\t\tbreak" % K)
	lines.append("%svar _pf_aim: Vector3 = _pf_path[_pf_i]" % K)
	# Corner clearance: push the aim point to the outside of the turn.
	lines.append("%s# Swing wide of the corner so the body does not clip it" % K)
	lines.append("%svar _pf_clear = maxf(0.0, float(%s))" % [K, clearance_expr])
	lines.append("%sif _pf_clear > 0.0 and _pf_i < _pf_path.size() - 1:" % K)
	lines.append("%s\tvar _pf_d_in = Vector2(_pf_aim.x, _pf_aim.z) - (Vector2(_pf_path[_pf_i - 1].x, _pf_path[_pf_i - 1].z) if _pf_i > 0 else _pf_here)" % K)
	lines.append("%s\tvar _pf_d_out = Vector2(_pf_path[_pf_i + 1].x, _pf_path[_pf_i + 1].z) - Vector2(_pf_aim.x, _pf_aim.z)" % K)
	lines.append("%s\tif _pf_d_in.length_squared() > 0.0001 and _pf_d_out.length_squared() > 0.0001:" % K)
	lines.append("%s\t\tvar _pf_out = _pf_d_in.normalized() - _pf_d_out.normalized()" % K)
	lines.append("%s\t\tif _pf_out.length_squared() > 0.0001:" % K)
	lines.append("%s\t\t\t_pf_out = _pf_out.normalized() * _pf_clear" % K)
	lines.append("%s\t\t\t_pf_aim = NavigationServer3D.map_get_closest_point(%s.get_navigation_map(), _pf_aim + Vector3(_pf_out.x, 0.0, _pf_out.y))" % [K, nav_var])
	lines.append("%svar _pf_dir: Vector3 = _pf_aim - global_position" % K)
	if lock_y:
		lines.append("%s_pf_dir.y = 0.0" % K)
	lines.append("%s_pf_dir = _pf_dir.normalized()" % K)
	# Wall sliding: drop the part of the heading that pushes into a wall we touched last frame.
	lines.append("%s# Touching a wall? Slide along it instead of pushing into it" % K)
	lines.append("%svar _pf_wall := Vector3.ZERO" % K)
	lines.append("%sif _pf_cb:" % K)
	lines.append("%s\tfor _pf_c in _pf_cb.get_slide_collision_count():" % K)
	lines.append("%s\t\tvar _pf_n: Vector3 = _pf_cb.get_slide_collision(_pf_c).get_normal()" % K)
	lines.append("%s\t\tif _pf_n.dot(_pf_cb.up_direction) < 0.7:" % K)
	lines.append("%s\t\t\t_pf_n.y = 0.0" % K)
	lines.append("%s\t\t\tif _pf_n.length_squared() > 0.0001:" % K)
	lines.append("%s\t\t\t\t_pf_n = _pf_n.normalized()" % K)
	lines.append("%s\t\t\t\t_pf_wall += _pf_n" % K)
	lines.append("%s\t\t\t\tvar _pf_into = _pf_dir.dot(_pf_n)" % K)
	lines.append("%s\t\t\t\tif _pf_into < 0.0:" % K)
	lines.append("%s\t\t\t\t\t_pf_dir -= _pf_n * _pf_into" % K)
	lines.append("%s\t\t\t\t\t_pf_dir += _pf_n * 0.2" % K)
	lines.append("%s\tif _pf_dir.length_squared() > 0.0001:" % K)
	lines.append("%s\t\t_pf_dir = _pf_dir.normalized()" % K)
	# Stuck recovery: moving much slower than asked for a moment.
	lines.append("%s# Stuck? Sidestep along the wall for a moment, then ask for a fresh path" % K)
	lines.append("%sif %s_unstick > 0.0:" % [K, p])
	lines.append("%s\t%s_unstick -= _delta" % [K, p])
	lines.append("%s\t_pf_dir = %s_unstick_dir" % [K, p])
	lines.append("%svar _pf_moved := -1.0" % K)
	lines.append("%sif _pf_cb:" % K)
	lines.append("%s\t_pf_moved = Vector2(_pf_cb.get_real_velocity().x, _pf_cb.get_real_velocity().z).length()" % K)
	lines.append("%selif _pf_rb:" % K)
	lines.append("%s\t_pf_moved = Vector2(_pf_rb.linear_velocity.x, _pf_rb.linear_velocity.z).length()" % K)
	lines.append("%sif _pf_moved >= 0.0 and %s_unstick <= 0.0 and %s_asked > 0.2 and _pf_moved < %s_asked * 0.25:" % [K, p, p, p])
	lines.append("%s\t%s_stuck += _delta" % [K, p])
	lines.append("%selse:" % K)
	lines.append("%s\t%s_stuck = maxf(0.0, %s_stuck - _delta)" % [K, p, p])
	lines.append("%sif %s_stuck > 0.3:" % [K, p])
	lines.append("%s\t%s_stuck = 0.0" % [K, p])
	lines.append("%s\t%s_has_goal = false  # repath next frame" % [K, p])
	lines.append("%s\tvar _pf_side = Vector3(_pf_dir.z, 0.0, -_pf_dir.x)" % K)
	lines.append("%s\tif _pf_wall.length_squared() > 0.0001:" % K)
	lines.append("%s\t\t_pf_wall = _pf_wall.normalized()" % K)
	lines.append("%s\t\t_pf_side = Vector3(_pf_wall.z, 0.0, -_pf_wall.x)" % K)
	lines.append("%s\tvar _pf_toward: Vector3 = _pf_path[mini(_pf_i + 1, _pf_path.size() - 1)] - global_position" % K)
	lines.append("%s\tif _pf_side.dot(_pf_toward) < 0.0 or (absf(_pf_side.dot(_pf_toward)) < 0.01 and randf() < 0.5):" % K)
	lines.append("%s\t\t_pf_side = -_pf_side" % K)
	lines.append("%s\t%s_unstick_dir = (_pf_side + _pf_wall * 0.5).normalized()" % [K, p])
	lines.append("%s\t%s_unstick = 0.35" % [K, p])
	lines.append("%s\t_pf_dir = %s_unstick_dir" % [K, p])
	# Velocity
	if _literal_gt_zero(accel):
		lines.append("%svar _pf_target_vel = _pf_dir * (%s)" % [K, vel_expr])
		lines.append("%svar _pf_cur := Vector3.ZERO" % K)
		lines.append("%sif _pf_cb:" % K)
		lines.append("%s\t_pf_cur = Vector3(_pf_cb.velocity.x, 0.0, _pf_cb.velocity.z)" % K)
		lines.append("%selif _pf_rb:" % K)
		lines.append("%s\t_pf_cur = Vector3(_pf_rb.linear_velocity.x, 0.0, _pf_rb.linear_velocity.z)" % K)
		lines.append("%svar _new_vel = _pf_cur.move_toward(_pf_target_vel, (%s) * _delta)" % [K, accel_expr])
	else:
		lines.append("%svar _new_vel = _pf_dir * (%s)" % [K, vel_expr])
	lines.append("%s%s_asked = Vector2(_new_vel.x, _new_vel.z).length()" % [K, p])
	if face:
		for line in _generate_look_at_code("(global_position + Vector3(_pf_dir.x, 0.0, _pf_dir.z))", axis, turn).split("\n"):
			lines.append(K + line)
	lines.append("%sif _pf_cb:" % K)
	lines.append("%s\t_pf_cb.velocity.x = _new_vel.x" % K)
	lines.append("%s\t_pf_cb.velocity.z = _new_vel.z" % K)
	lines.append("%selif _pf_rb:" % K)
	if lock_y:
		lines.append("%s\t_pf_rb.linear_velocity = Vector3(_new_vel.x, _pf_rb.linear_velocity.y, _new_vel.z)" % K)
	else:
		lines.append("%s\t_pf_rb.linear_velocity = _new_vel" % K)
	lines.append("%selse:" % K)
	lines.append("%s\tglobal_position += _new_vel * _delta" % K)
	lines.append("%selse:" % I)
	lines.append("%s\t%s_stuck = 0.0" % [I, p])
	lines.append("%s\t%s_unstick = 0.0" % [I, p])
	lines.append("%s\t%s_asked = 0.0" % [I, p])


func _path_follow_member_vars(chain_name: String) -> Array[String]:
	var p := "_pf_%s" % chain_name
	return [
		"var %s_goal: Vector3 = Vector3.ZERO" % p,
		"var %s_has_goal: bool = false" % p,
		"var %s_stuck: float = 0.0" % p,
		"var %s_unstick: float = 0.0" % p,
		"var %s_unstick_dir: Vector3 = Vector3.ZERO" % p,
		"var %s_asked: float = 0.0" % p,
	]






func _append_advanced_body(lines: Array[String], indent: String, behavior: String, target_expr: String, arrival_dist, slowing_dist, desired_dist, tolerance, orbit_dist, orbit_direction: String, vel, accel, turn, face: bool, axis: String, lock_y: bool, terminate: bool) -> void:
	var arrival_expr = _numeric_expr(arrival_dist)
	var slowing_expr = _numeric_expr(slowing_dist)
	var desired_expr = _numeric_expr(desired_dist)
	var tolerance_expr = _numeric_expr(tolerance)
	var orbit_expr = _numeric_expr(orbit_dist)
	var vel_expr = _numeric_expr(vel)
	var accel_expr = _numeric_expr(accel)
	lines.append("%svar _to_target = %s - global_position" % [indent, target_expr])
	if lock_y:
		lines.append("%s_to_target.y = 0.0" % indent)
	lines.append("%svar _nearest_dist = _to_target.length()" % indent)
	lines.append("%svar _move_dir = Vector3.ZERO" % indent)
	lines.append("%svar _steer_speed_factor = 1.0" % indent)
	match behavior:
		"arrive":
			lines.append("%sif _nearest_dist > (%s):" % [indent, arrival_expr])
			lines.append("%s\t_move_dir = _to_target.normalized()" % indent)
			lines.append("%s\tvar _slow_span = maxf((%s) - (%s), 0.001)" % [indent, slowing_expr, arrival_expr])
			lines.append("%s\t_steer_speed_factor = clampf((_nearest_dist - (%s)) / _slow_span, 0.0, 1.0)" % [indent, arrival_expr])
			if terminate:
				lines.append("%selif _nearest_dist <= (%s):" % [indent, arrival_expr])
				lines.append("%s\treturn" % indent)
		"maintain_distance":
			lines.append("%sif _nearest_dist > (%s) + (%s):" % [indent, desired_expr, tolerance_expr])
			lines.append("%s\t_move_dir = _to_target.normalized()" % indent)
			lines.append("%selif _nearest_dist < maxf((%s) - (%s), 0.0) and _nearest_dist > 0.001:" % [indent, desired_expr, tolerance_expr])
			lines.append("%s\t_move_dir = -_to_target.normalized()" % indent)
		"orbit":
			lines.append("%sif _nearest_dist > 0.001:" % indent)
			lines.append("%s\tvar _radial = _to_target.normalized()" % indent)
			var tangent_expr = "Vector3(-_radial.z, 0.0, _radial.x)" if orbit_direction == "clockwise" else "Vector3(_radial.z, 0.0, -_radial.x)"
			lines.append("%s\tvar _tangent = %s" % [indent, tangent_expr])
			lines.append("%s\tvar _radius_error = (_nearest_dist - (%s)) / maxf((%s), 0.001)" % [indent, orbit_expr, orbit_expr])
			lines.append("%s\t_move_dir = (_tangent + _radial * clampf(_radius_error, -1.0, 1.0)).normalized()" % indent)
	if lock_y:
		lines.append("%s_move_dir.y = 0.0" % indent)
		lines.append("%sif _move_dir.length_squared() > 0.000001:" % indent)
		lines.append("%s\t_move_dir = _move_dir.normalized()" % indent)
	if _literal_gt_zero(accel):
		lines.append("%svar _target_vel = _move_dir * (%s) * _steer_speed_factor" % [indent, vel_expr])
		lines.append("%svar _cb3d = (self as Node) as CharacterBody3D" % indent)
		lines.append("%svar _rb3d = (self as Node) as RigidBody3D" % indent)
		lines.append("%svar _current_vel = Vector3(_cb3d.velocity.x, 0.0, _cb3d.velocity.z) if _cb3d else (Vector3(_rb3d.linear_velocity.x, 0.0, _rb3d.linear_velocity.z) if _rb3d else Vector3.ZERO)" % indent)
		lines.append("%svar _new_vel = _current_vel.move_toward(_target_vel, (%s) * _delta)" % [indent, accel_expr])
	else:
		lines.append("%svar _new_vel = _move_dir * (%s) * _steer_speed_factor" % [indent, vel_expr])
		lines.append("%svar _cb3d = (self as Node) as CharacterBody3D" % indent)
		lines.append("%svar _rb3d = (self as Node) as RigidBody3D" % indent)
	if face:
		for line in _generate_look_at_code(target_expr, axis, turn).split("\n"):
			lines.append(indent + line)
	lines.append("%sif _cb3d:" % indent)
	lines.append("%s\t_cb3d.velocity.x = _new_vel.x" % indent)
	lines.append("%s\t_cb3d.velocity.z = _new_vel.z" % indent)
	lines.append("%selif _rb3d:" % indent)
	if lock_y:
		lines.append("%s\t_rb3d.linear_velocity = Vector3(_new_vel.x, _rb3d.linear_velocity.y, _new_vel.z)" % indent)
	else:
		lines.append("%s\t_rb3d.linear_velocity = _new_vel" % indent)
	lines.append("%selse:" % indent)
	lines.append("%s\tglobal_position += _new_vel * _delta" % indent)


func _generate_advanced_movement(behavior: String, target_mode: String, target_name: String, arrival_dist, slowing_dist, desired_dist, tolerance, orbit_dist, orbit_direction: String, vel, accel, turn, face: bool, axis: String, lock_y: bool, terminate: bool) -> String:
	var lines: Array[String] = []
	var escaped = _gd_string(target_name)
	if target_mode == "node_name":
		lines.append("var _nearest_target = _lb_find_target(\"%s\")" % escaped)
		lines.append("if _nearest_target and _nearest_target is Node3D:")
		_append_advanced_body(lines, "\t", behavior, "_nearest_target.global_position", arrival_dist, slowing_dist, desired_dist, tolerance, orbit_dist, orbit_direction, vel, accel, turn, face, axis, lock_y, terminate)
	else:
		lines.append("var _targets = get_tree().get_nodes_in_group(\"%s\")" % escaped)
		lines.append("if _targets.size() > 0:")
		lines.append("\tvar _nearest_target = null")
		lines.append("\tvar _nearest_dist_pick = INF")
		lines.append("\tfor _t in _targets:")
		lines.append("\t\tif _t is Node3D and _t != self:")
		lines.append("\t\t\tvar _dist_pick = global_position.distance_squared_to(_t.global_position)")
		lines.append("\t\t\tif _dist_pick < _nearest_dist_pick:")
		lines.append("\t\t\t\t_nearest_dist_pick = _dist_pick")
		lines.append("\t\t\t\t_nearest_target = _t")
		lines.append("\tif _nearest_target:")
		_append_advanced_body(lines, "\t\t", behavior, "_nearest_target.global_position", arrival_dist, slowing_dist, desired_dist, tolerance, orbit_dist, orbit_direction, vel, accel, turn, face, axis, lock_y, terminate)
	return "\n".join(lines)


func _generate_vector_advanced_movement(behavior: String, variable_name: String, arrival_dist, slowing_dist, desired_dist, tolerance, orbit_dist, orbit_direction: String, vel, accel, turn, face: bool, axis: String, lock_y: bool, terminate: bool) -> String:
	var lines := _generate_vector_resolve_lines(variable_name, "_target_position")
	lines.append("if _target_position is Vector3:")
	_append_advanced_body(lines, "\t", behavior, "_target_position", arrival_dist, slowing_dist, desired_dist, tolerance, orbit_dist, orbit_direction, vel, accel, turn, face, axis, lock_y, terminate)
	lines.append("else:")
	lines.append("\tpush_warning(\"Steering: variable '%s' was not found or is not a Vector3\")" % _gd_string(str(variable_name)))
	return "\n".join(lines)


func _generate_wander_movement(chain_name: String, amount, frequency, vel, accel, turn, face: bool, axis: String, lock_y: bool) -> String:
	var lines: Array[String] = []
	var amount_expr = _numeric_expr(amount)
	var frequency_expr = _numeric_expr(frequency)
	var vel_expr = _numeric_expr(vel)
	var accel_expr = _numeric_expr(accel)
	var dir_var = "_steer_wander_dir_%s" % chain_name
	var timer_var = "_steer_wander_timer_%s" % chain_name
	lines.append("%s -= _delta" % timer_var)
	lines.append("if %s.length_squared() < 0.000001:" % dir_var)
	lines.append("\tvar _wander_start_angle = randf_range(0.0, TAU)")
	lines.append("\t%s = Vector3(sin(_wander_start_angle), 0.0, cos(_wander_start_angle)).normalized()" % dir_var)
	lines.append("\t%s = 0.0" % timer_var)
	lines.append("if %s <= 0.0:" % timer_var)
	lines.append("\tvar _wander_turn = deg_to_rad(randf_range(-absf(float(%s)), absf(float(%s))))" % [amount_expr, amount_expr])
	lines.append("\t%s = %s.rotated(Vector3.UP, _wander_turn).normalized()" % [dir_var, dir_var])
	lines.append("\t%s = maxf(float(%s), 0.01)" % [timer_var, frequency_expr])
	# Test the body's collision shape before committing to this heading.
	# Reverse out of a blocked direction; ordinary wander turns resume afterward.
	lines.append("var _wander_body = (self as Node) as PhysicsBody3D")
	lines.append("if _wander_body:")
	lines.append("\tvar _wander_hit = KinematicCollision3D.new()")
	lines.append("\tvar _wander_motion = %s * float(%s) * _delta" % [dir_var, vel_expr])
	lines.append("\tif _wander_body.test_move(global_transform, _wander_motion, _wander_hit):")
	lines.append("\t\tvar _wander_normal = _wander_hit.get_normal()")
	lines.append("\t\tvar _wander_character = _wander_body as CharacterBody3D")
	lines.append("\t\tvar _wander_floor_angle = _wander_character.floor_max_angle if _wander_character else PI / 4.0")
	lines.append("\t\tif absf(_wander_normal.y) < cos(_wander_floor_angle) and _wander_motion.dot(_wander_normal) < -0.000001:")
	lines.append("\t\t\t%s = -%s" % [dir_var, dir_var])
	lines.append("\t\t\t%s = maxf(float(%s), 0.01)" % [timer_var, frequency_expr])
	lines.append("var _move_dir = %s" % dir_var)
	if lock_y:
		lines.append("_move_dir.y = 0.0")
		lines.append("_move_dir = _move_dir.normalized()")
	if _literal_gt_zero(accel):
		lines.append("var _target_vel = _move_dir * (%s)" % vel_expr)
		lines.append("var _cb3d = (self as Node) as CharacterBody3D")
		lines.append("var _rb3d = (self as Node) as RigidBody3D")
		lines.append("var _current_vel = Vector3(_cb3d.velocity.x, 0.0, _cb3d.velocity.z) if _cb3d else (Vector3(_rb3d.linear_velocity.x, 0.0, _rb3d.linear_velocity.z) if _rb3d else Vector3.ZERO)")
		lines.append("var _new_vel = _current_vel.move_toward(_target_vel, (%s) * _delta)" % accel_expr)
	else:
		lines.append("var _new_vel = _move_dir * (%s)" % vel_expr)
		lines.append("var _cb3d = (self as Node) as CharacterBody3D")
		lines.append("var _rb3d = (self as Node) as RigidBody3D")
	if face:
		for line in _generate_look_at_code("global_position + _move_dir", axis, turn).split("\n"):
			lines.append(line)
	lines.append("if _cb3d:")
	lines.append("\t_cb3d.velocity.x = _new_vel.x")
	lines.append("\t_cb3d.velocity.z = _new_vel.z")
	lines.append("elif _rb3d:")
	if lock_y:
		lines.append("\t_rb3d.linear_velocity = Vector3(_new_vel.x, _rb3d.linear_velocity.y, _new_vel.z)")
	else:
		lines.append("\t_rb3d.linear_velocity = _new_vel")
	lines.append("else:")
	lines.append("\tglobal_position += _new_vel * _delta")
	return "\n".join(lines)


func _generate_look_at_code(target_pos: String, axis: String, turn_speed) -> String:
	var lines: Array[String] = []

	# Yaw that turns the chosen local axis toward the flat direction d.
	# A Y rotation of a turns -Z into (-sin a, 0, -cos a), so -Z faces d at
	# atan2(-d.x, -d.z); the other axes are fixed offsets from that. Instant and
	# smoothed turning use this same convention. (+Y/-Y cannot face a flat
	# direction by turning around Y, so they keep Godot's -Z.)
	var yaw_offset = "0.0"
	match axis:
		"+z": yaw_offset = "PI"
		"+x": yaw_offset = "PI / 2.0"
		"-x": yaw_offset = "-PI / 2.0"

	lines.append("var _look_dir = %s - global_position" % target_pos)
	lines.append("_look_dir.y = 0.0  # Only rotate around Y axis")
	lines.append("if _look_dir.length() > 0.001:")
	lines.append("\tvar _target_angle = atan2(-_look_dir.x, -_look_dir.z) + %s" % yaw_offset)

	if _literal_gt_zero(turn_speed):
		# Gradual rotation
		var turn_expr = _numeric_expr(turn_speed)
		lines.append("\trotation.y = lerp_angle(rotation.y, _target_angle, clampf(deg_to_rad(%s) * _delta, 0.0, 1.0))" % turn_expr)
	else:
		# Instant rotation
		lines.append("\trotation.y = _target_angle")

	return "\n".join(lines)


func _generate_vector_resolve_lines(variable_name: String, value_name: String, indent: String = "") -> Array[String]:
	var lines: Array[String] = []
	lines.append("%svar %s = null" % [indent, value_name])
	lines.append("%sif \"%s\" in self:" % [indent, _gd_string(str(variable_name))])
	lines.append("%s\t%s = get(\"%s\")" % [indent, value_name, _gd_string(str(variable_name))])
	lines.append("%selse:" % indent)
	lines.append("%s\tvar _move_globals = get_node_or_null(\"/root/GlobalVars\")" % indent)
	lines.append("%s\tif _move_globals and \"%s\" in _move_globals:" % [indent, _gd_string(str(variable_name))])
	lines.append("%s\t\t%s = _move_globals.get(\"%s\")" % [indent, value_name, _gd_string(str(variable_name))])
	return lines


func _generate_vector_direct_movement(behavior: String, variable_name: String, arrival_dist, vel, accel, turn, face: bool, axis: String, lock_y: bool, terminate: bool) -> String:
	var lines := _generate_vector_resolve_lines(variable_name, "_target_position")
	lines.append("if _target_position is Vector3:")
	var indent := "\t"
	var arrival_expr = _numeric_expr(arrival_dist)
	var vel_expr = _numeric_expr(vel)
	var accel_expr = _numeric_expr(accel)
	lines.append("%svar _nearest_dist = global_position.distance_to(_target_position)" % indent)
	if terminate:
		lines.append("%sif _nearest_dist <= (%s):" % [indent, arrival_expr])
		lines.append("%s\treturn" % indent)
	lines.append("%svar _to_target = _target_position - global_position" % indent)
	lines.append("%svar _move_dir = %s_to_target.normalized()" % [indent, "-" if behavior == "flee" else ""])
	if lock_y:
		lines.append("%s_move_dir.y = 0.0" % indent)
		lines.append("%s_move_dir = _move_dir.normalized()" % indent)
	if _literal_gt_zero(accel):
		lines.append("%svar _target_vel = _move_dir * (%s)" % [indent, vel_expr])
		lines.append("%svar _current_vel = Vector3.ZERO" % indent)
		lines.append("%svar _cb3d = (self as Node) as CharacterBody3D" % indent)
		lines.append("%svar _rb3d = (self as Node) as RigidBody3D" % indent)
		lines.append("%sif _cb3d:" % indent)
		lines.append("%s\t_current_vel = Vector3(_cb3d.velocity.x, 0.0, _cb3d.velocity.z)" % indent)
		lines.append("%selif _rb3d:" % indent)
		lines.append("%s\t_current_vel = Vector3(_rb3d.linear_velocity.x, 0.0, _rb3d.linear_velocity.z)" % indent)
		lines.append("%svar _new_vel = _current_vel.move_toward(_target_vel, (%s) * _delta)" % [indent, accel_expr])
	else:
		lines.append("%svar _new_vel = _move_dir * (%s)" % [indent, vel_expr])
	if face:
		var face_pos = "_target_position" if behavior == "seek" else "global_position - _to_target"
		for line in _generate_look_at_code(face_pos, axis, turn).split("\n"):
			lines.append(indent + line)
	if not _literal_gt_zero(accel):
		lines.append("%svar _cb3d = (self as Node) as CharacterBody3D" % indent)
		lines.append("%svar _rb3d = (self as Node) as RigidBody3D" % indent)
	lines.append("%sif _cb3d:" % indent)
	lines.append("%s\t_cb3d.velocity.x = _new_vel.x" % indent)
	lines.append("%s\t_cb3d.velocity.z = _new_vel.z" % indent)
	lines.append("%selif _rb3d:" % indent)
	if lock_y:
		lines.append("%s\t_rb3d.linear_velocity = Vector3(_new_vel.x, _rb3d.linear_velocity.y, _new_vel.z)" % indent)
	else:
		lines.append("%s\t_rb3d.linear_velocity = _new_vel" % indent)
	lines.append("%selse:" % indent)
	lines.append("%s\tglobal_position += _new_vel * _delta" % indent)
	lines.append("else:")
	lines.append("\tpush_warning(\"Steering: variable '%s' was not found or is not a Vector3\")" % _gd_string(str(variable_name)))
	return "\n".join(lines)


func _generate_vector_pathfinding_movement(chain_name: String, variable_name: String, nav_var: String, nav_node_name: String, arrival_dist, vel, accel, turn, face: bool, axis: String, use_normal: bool, lock_y: bool, terminate: bool, corner_clearance = "0.3") -> String:
	var lines: Array[String] = []
	lines.append("var _nav_name_%s = \"%s\"" % [chain_name, _gd_string(nav_node_name)])
	lines.append("if not is_instance_valid(%s) or %s.name != _nav_name_%s:" % [nav_var, nav_var, chain_name])
	lines.append("\t%s = null  # cleared first so a failed lookup never keeps a stale target" % nav_var)
	lines.append("\tvar _found_nav_%s = _lb_find_target(_nav_name_%s, \"NavigationAgent3D\")" % [chain_name, chain_name])
	lines.append("\tif _found_nav_%s is NavigationAgent3D:" % chain_name)
	lines.append("\t\t%s = _found_nav_%s" % [nav_var, chain_name])
	lines.append_array(_generate_vector_resolve_lines(variable_name, "_target_position"))
	lines.append("if %s and _target_position is Vector3:" % nav_var)
	var indent := "\t"
	var arrival_expr = _numeric_expr(arrival_dist)
	if terminate:
		lines.append("%sif global_position.distance_to(_target_position) <= (%s):" % [indent, arrival_expr])
		lines.append("%s\treturn" % indent)
	_append_path_follow_solver(lines, indent, chain_name, nav_var, "_target_position", vel, accel, turn, face, axis, lock_y, corner_clearance)
	lines.append("else:")
	lines.append("\tpush_warning(\"Steering: NavigationAgent3D or Vector3 variable '%s' is unavailable\")" % _gd_string(str(variable_name)))
	return "\n".join(lines)
