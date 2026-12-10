@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Waypoint Path Actuator - Moves a node through a series of waypoints.
## Waypoints are placed visually in the 3D viewport and can be dragged.
## Supports Loop, Ping Pong, Once, and commanded Move to Point modes.


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Path Follow"


func _initialize_properties() -> void:
	properties = {
		"path_source": "node_positions", # "node_positions" or "path3d"
		"point_index": "0",
		"waypoints": [],          # Array of "x,y,z" strings
		"loop_mode": "loop",      # loop, ping_pong, once, move_to_point
		"path_mode": "sequential", # "sequential" or "random" for Node3D Positions
		"avoid_immediate_repeat": true,
		"random_neighbor_count": 0, # 0 = any waypoint; otherwise nearest N candidates
		"speed": "5.0",
		"arrival_distance": "0.5",
		"face_direction": false,
		"follow_curve_tilt": false,
		"use_navigation": false,   # Route between waypoints with a NavigationAgent3D
		"navigation_agent_node_name": "NavigationAgent3D",
		# Path3D + Vehicle Physics: steer the vehicle along the line (AI drivers)
		"drive_vehicle": false,
		"path_node": "",
		"look_ahead": "6.0",
		"lane_offset": "0.0",
		"max_steer_angle": "35.0",
		"corner_slowdown": "0.4",
		"speed_variation": "0.1",
		"rubber_band": false,
		"rubber_band_strength": "0.15",
		"racer_group": "racers",
		"player_group": "player",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "path_source",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Node3D Positions:node_positions,Path3D:path3d",
			"default": "node_positions"
		},
		{
			"name": "waypoints", "required": true, "required_label": "at least one waypoint", "required_if": {"path_source": "node_positions"},
			"type": TYPE_ARRAY,
			"item_hint": PROPERTY_HINT_NONE,
			"item_hint_string": "",
			"item_label": "Waypoint",
			"default": []
		},
		{
			"name": "loop_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Loop:loop,Ping Pong:ping_pong,Once:once,Move to Point:move_to_point",
			"default": "loop"
		},
		{
			"name": "point_index",
			"type": TYPE_STRING,
			"default": "0",
			"placeholder": "point number or variable"
		},
		{
			"name": "path_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Sequential,Random",
			"default": "sequential"
		},
		{
			"name": "avoid_immediate_repeat",
			"type": TYPE_BOOL,
			"default": true
		},
		{
			"name": "random_neighbor_count",
			"type": TYPE_INT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0,32,1",
			"default": 0
		},
		{
			"name": "speed",
			"type": TYPE_STRING,
			"default": "5.0",
			"placeholder": "number, variable, or expression"
		},
		{
			"name": "arrival_distance",
			"type": TYPE_STRING,
			"default": "0.5",
			"placeholder": "number, variable, or expression"
		},
		{
			"name": "face_direction",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "follow_curve_tilt",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "use_navigation",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "navigation_agent_node_name", "required": true, "required_label": "a NavigationAgent3D node name", "required_if": {"use_navigation": true},
			"type": TYPE_STRING,
			"default": "NavigationAgent3D",
			"placeholder": "NavigationAgent3D node name"
		},
		{"name": "vehicle_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Drive Vehicle Physics", "collapsed": true, "visible_if": {"path_source": "path3d"}},
		{"name": "drive_vehicle", "type": TYPE_BOOL, "default": false, "visible_if": {"path_source": "path3d"}},
		{"name": "path_node", "type": TYPE_STRING, "default": "", "placeholder": "blank = this node's WaypointPath3D", "node_reference": true, "accepted_node_types": ["Path3D"], "visible_if": {"path_source": "path3d", "drive_vehicle": true}},
		{"name": "look_ahead", "type": TYPE_STRING, "default": "6.0", "visible_if": {"path_source": "path3d", "drive_vehicle": true}},
		{"name": "lane_offset", "type": TYPE_STRING, "default": "0.0", "visible_if": {"path_source": "path3d", "drive_vehicle": true}},
		{"name": "max_steer_angle", "type": TYPE_STRING, "default": "35.0", "visible_if": {"path_source": "path3d", "drive_vehicle": true}},
		{"name": "corner_slowdown", "type": TYPE_STRING, "default": "0.4", "visible_if": {"path_source": "path3d", "drive_vehicle": true}},
		{"name": "speed_variation", "type": TYPE_STRING, "default": "0.1", "visible_if": {"path_source": "path3d", "drive_vehicle": true}},
		{"name": "rubber_band", "type": TYPE_BOOL, "default": false, "visible_if": {"path_source": "path3d", "drive_vehicle": true}},
		{"name": "rubber_band_strength", "type": TYPE_STRING, "default": "0.15", "visible_if": {"path_source": "path3d", "drive_vehicle": true, "rubber_band": true}},
		{"name": "racer_group", "type": TYPE_STRING, "default": "racers", "group_picker": true, "visible_if": {"path_source": "path3d", "drive_vehicle": true, "rubber_band": true}},
		{"name": "player_group", "type": TYPE_STRING, "default": "player", "group_picker": true, "visible_if": {"path_source": "path3d", "drive_vehicle": true, "rubber_band": true}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Moves this node through a series of waypoints or along an editable Path3D curve.",
		"path_source": "Choose Node3D Positions for the original pos_# waypoint nodes, or Path3D for a smooth editable curve.",
		"waypoints": "List of waypoint positions (X,Y,Z).\nAdd with + then drag the handles in the viewport to place them.",
		"loop_mode": "Sequential mode only. Loop repeats from the first waypoint, Ping Pong reverses at each end, and Once stops at the last waypoint. Move to Point travels to the specified point on activation, then waits. A new destination redirects movement from the current position.",
		"point_index": "Zero-based destination: 0 = pos_0, 1 = pos_1, etc. Accepts a number, variable, or expression. Path3D uses curve control-point indices. Out-of-range indices are clamped. The destination is captured when activated.",
		"path_mode": "Node3D Positions only. Sequential follows waypoint order. Random chooses a different waypoint each time one is reached.",
		"avoid_immediate_repeat": "Random mode only. Prevents immediately returning to the waypoint the object just came from when another choice is available.",
		"random_neighbor_count": "Random mode only. 0 allows any waypoint. A value above 0 limits choices to that many physically nearest waypoint candidates, which creates more local wandering.",
		"speed": "Movement speed in units per second. Accepts a number, variable name, or expression, like the Position actuator fields.",
		"arrival_distance": "How close the node must get to count as having reached a waypoint. Accepts a number, variable name, or expression.",
		"face_direction": "Rotate the node to face the direction of movement.",
		"follow_curve_tilt": "Path3D only. Rotate the node using the Path3D curve's baked rotation and tilt values, similar to PathFollow3D tilt behavior.",
		"use_navigation": "Node3D Positions only. Walk between waypoints with a NavigationAgent3D so the node goes around walls and obstacles instead of straight at the next waypoint.\nNeeds a NavigationRegion3D with a baked navmesh in the level.\nWhen this state is entered again (for example after a Chase state), the node heads to the nearest waypoint instead of restarting at pos_0.",
		"drive_vehicle": "Path3D only. For a node with Vehicle Physics: instead of moving the node, steer and press the gas along the line, so AI vehicles drive by the same rules as the player (speed, grip, boosts, grass). Loop, Speed and the other path settings are not used.",
		"path_node": "The Path3D line to follow. Blank = this node's WaypointPath3D. Type a name (e.g. RacingLine) so every AI vehicle can share one line drawn around the track.",
		"look_ahead": "How far ahead on the line it aims (units). Bigger = smoother, cuts corners; smaller = follows the line tightly.",
		"lane_offset": "Drive this far to the right of the line (negative = left), so AI vehicles don't all drive in one file.",
		"max_steer_angle": "Degrees off the line at which it steers all the way. Smaller = turns harder.",
		"corner_slowdown": "How much it lets off the gas in sharp turns (0 = never, 1 = a lot).",
		"speed_variation": "Each AI vehicle gets a random top speed up to this much faster or slower (0.1 = 10%).",
		"rubber_band": "Vehicles behind the player go a little faster and vehicles ahead a little slower, keeping a race close. Needs a Checkpoint trigger on every racer.",
		"rubber_band_strength": "Most extra (or less) top speed: 0.15 = 15%, reached 3 places away from the player.",
		"racer_group": "Group of every racer, ranked by checkpoint progress.",
		"player_group": "Group of the human player(s) the AI compares itself to.",
		"navigation_agent_node_name": "Name of the NavigationAgent3D child on this node. It is searched for under this node first, so every enemy uses its own agent.",
	}


func get_kept_member_vars() -> PackedStringArray:
	# A commanded trip and its captured path survive logic-state changes.
	return PackedStringArray(["_wp_command_*"]) if str(properties.get("loop_mode", "")).to_lower().replace(" ", "_") == "move_to_point" else PackedStringArray()


## Parse a "x,y,z" string into a Vector3. Returns Vector3.ZERO on failure.
static func parse_waypoint(s: String) -> Vector3:
	var parts = s.strip_edges().split(",")
	if parts.size() == 3:
		return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))
	return Vector3.ZERO


## Serialize a Vector3 to "x,y,z" string with 3 decimal places.
static func serialize_waypoint(v: Vector3) -> String:
	return "%.3f,%.3f,%.3f" % [v.x, v.y, v.z]


## Sync Node3D children to match the waypoints array on owner_node.
## - Adds missing pos_# nodes (placed at the node's current position)
## - Removes extra pos_# nodes if waypoints were deleted
## - Reads back existing pos_# positions into the waypoints array
## Call this after any add/remove of a waypoint entry.
static func sync_waypoint_nodes(owner_node: Node3D, brick_instance) -> void:
	var waypoints: Array = brick_instance.get_property("waypoints")
	if typeof(waypoints) != TYPE_ARRAY:
		waypoints = []

	# Read current child positions back into the array first (handles moves)
	for i in waypoints.size():
		var child_name = "pos_%d" % i
		var existing = owner_node.get_node_or_null(child_name)
		if existing is Node3D:
			waypoints[i] = serialize_waypoint(existing.global_position)

	# Remove Node3D children beyond the current waypoint count
	for child in owner_node.get_children():
		if child.name.begins_with("pos_"):
			var idx_str = child.name.substr(4)
			if idx_str.is_valid_int():
				if int(idx_str) >= waypoints.size():
					child.queue_free()

	# Add missing Node3D children
	for i in waypoints.size():
		var child_name = "pos_%d" % i
		if not owner_node.has_node(child_name):
			var wp_node = Node3D.new()
			wp_node.name = child_name
			# Place at stored position, or default to owner position offset slightly
			var stored = parse_waypoint(str(waypoints[i]))
			if stored == Vector3.ZERO and i == 0:
				stored = Vector3.ZERO  # leave at origin-relative
			owner_node.add_child(wp_node)
			wp_node.global_position = stored
			wp_node.owner = owner_node.get_tree().edited_scene_root if owner_node.get_tree() else owner_node

	brick_instance.set_property("waypoints", waypoints)


## Ensure the Path3D helper node exists when this actuator is using Path3D mode.
## Called from Apply Code scene setup.
static func sync_path3d_node(owner_node: Node3D, brick_instance) -> void:
	if not owner_node:
		return
	var path_source = str(brick_instance.get_property("path_source", "node_positions")).to_lower()
	if path_source != "path3d":
		return
	if bool(brick_instance.get_property("drive_vehicle", false)) and not str(brick_instance.get_property("path_node", "")).strip_edges().is_empty():
		return  # follows a shared line elsewhere in the level

	var path_node = owner_node.get_node_or_null("WaypointPath3D")
	if not (path_node is Path3D):
		path_node = Path3D.new()
		path_node.name = "WaypointPath3D"
		path_node.curve = Curve3D.new()
		# Give the user an editable starter path instead of an empty curve.
		path_node.curve.add_point(Vector3.ZERO)
		path_node.curve.add_point(Vector3(0.0, 0.0, -5.0))
		owner_node.add_child(path_node)
		path_node.owner = owner_node.get_tree().edited_scene_root if owner_node.get_tree() else owner_node
	elif not path_node.curve:
		path_node.curve = Curve3D.new()
		path_node.curve.add_point(Vector3.ZERO)
		path_node.curve.add_point(Vector3(0.0, 0.0, -5.0))


## Convert a value to a code expression.
## If it is a number (or string of a number), returns a float literal.
## Otherwise returns it as-is, allowing variable names or expressions.
## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var path_source = str(properties.get("path_source", "node_positions")).to_lower()
	var path_mode = str(properties.get("path_mode", "sequential")).to_lower().replace(" ", "_")
	var node_points = (path_source != "path3d")
	var move_to_point = str(properties.get("loop_mode", "")).to_lower().replace(" ", "_") == "move_to_point"
	var random_mode = node_points and path_mode == "random" and not move_to_point
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"point_index":
					shown[child] = move_to_point
				"waypoints":
					shown[child] = node_points
				"path_mode":
					shown[child] = node_points and not move_to_point
				"loop_mode":
					shown[child] = not random_mode
				"avoid_immediate_repeat", "random_neighbor_count":
					shown[child] = random_mode
				"follow_curve_tilt":
					shown[child] = (path_source == "path3d")
				"use_navigation":
					shown[child] = node_points
				"navigation_agent_node_name":
					shown[child] = node_points and bool(properties.get("use_navigation", false))
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var path_source = str(properties.get("path_source", "node_positions")).to_lower()
	if path_source == "path3d" and bool(properties.get("drive_vehicle", false)):
		return _generate_vehicle_code()

	# Sync positions from Node3D children into the waypoints array before generating.
	# pos_# nodes are children so child.global_position gives correct world coords.
	var waypoints: Array = properties.get("waypoints", [])
	if path_source != "path3d":
		for i in waypoints.size():
			var child = node.get_node_or_null("pos_%d" % i)
			if child is Node3D:
				waypoints[i] = serialize_waypoint(child.global_position)
		properties["waypoints"] = waypoints

	var loop_mode = properties.get("loop_mode", "loop")
	var path_mode = properties.get("path_mode", "sequential")
	var avoid_immediate_repeat = bool(properties.get("avoid_immediate_repeat", true))
	var random_neighbor_count = int(_literal_number("random_neighbor_count", 0.0)) if not _is_number_expression("random_neighbor_count") else 0
	var speed_expr = _numeric_expr(properties.get("speed", "5.0"))
	var arrival_dist_expr = _numeric_expr(properties.get("arrival_distance", "0.5"))
	var face_dir = properties.get("face_direction", false)
	var follow_curve_tilt = properties.get("follow_curve_tilt", false)

	if typeof(loop_mode) == TYPE_STRING:
		loop_mode = loop_mode.to_lower().replace(" ", "_")
	if typeof(path_mode) == TYPE_STRING:
		path_mode = path_mode.to_lower().replace(" ", "_")
	if path_source == "path3d":
		path_mode = "sequential"

	# Navigation routing only applies to discrete waypoints; a Path3D curve is
	# already the route.
	var use_nav: bool = path_source != "path3d" and bool(properties.get("use_navigation", false))
	var nav_node_name = str(properties.get("navigation_agent_node_name", "NavigationAgent3D")).strip_edges()
	if nav_node_name.is_empty():
		nav_node_name = "NavigationAgent3D"

	if path_source != "path3d" and waypoints.is_empty():
		return {"actuator_code": "pass  # Waypoint Path: no waypoints set"}

	var move_to_point: bool = loop_mode == "move_to_point"
	if move_to_point:
		speed_expr = "absf(float(%s))" % speed_expr
	var cn = chain_name
	var idx_var  = "_wp_idx_%s"  % cn
	var prev_idx_var = "_wp_prev_idx_%s" % cn
	var dir_var  = "_wp_dir_%s"  % cn
	var done_var = "_wp_done_%s" % cn

	var points_var = "_wp_points_%s" % cn
	var init_func = "_wp_init_points_%s" % cn

	# Build waypoints array literal. These are only a fallback. At runtime,
	# pos_# child Node3Ds are read first so instanced scenes can be moved and
	# their editable waypoint children can be repositioned per level instance.
	var wp_literals: Array[String] = []
	for wp in waypoints:
		var v = parse_waypoint(str(wp))
		wp_literals.append("Vector3(%.3f, %.3f, %.3f)" % [v.x - node.global_position.x, v.y - node.global_position.y, v.z - node.global_position.z])
	var wp_array = "[%s]" % ", ".join(wp_literals)

	var member_vars: Array[String] = [
		"var %s: int = 0"       % idx_var,
		"var %s: int = -1"      % prev_idx_var,
		"var %s: int = %d"      % [dir_var, 1],
		"var %s: bool = %s"     % [done_var, "true" if move_to_point else "false"],
	]

	var path_offset_var = "_wp_path_offset_%s" % cn
	var path_length_var = "_wp_path_length_%s" % cn
	var path_xform_var = "_wp_path_xform_%s" % cn
	var path_curve_var = "_wp_path_curve_%s" % cn

	if path_source == "path3d":
		member_vars.append_array([
			"var %s: float = 0.0" % path_offset_var,
			"var %s: float = 0.0" % path_length_var,
			"var %s: Transform3D = Transform3D.IDENTITY" % path_xform_var,
			"var %s: Curve3D = null" % path_curve_var,
			"",
			"func %s() -> void:" % init_func,
			"\tvar _wp_path = get_node_or_null(\"WaypointPath3D\")",
			"\t%s = null" % path_curve_var,
			"\t%s = 0.0" % path_length_var,
			"\tif _wp_path is Path3D and _wp_path.curve:",
			"\t\t%s = _wp_path.curve" % path_curve_var,
			"\t\t%s = _wp_path.global_transform" % path_xform_var,
			"\t\t%s = %s.get_baked_length()" % [path_length_var, path_curve_var],
			"\t\t%s = clampf(%s, 0.0, %s)" % [path_offset_var, path_offset_var, path_length_var],
		])
	else:
		member_vars.append_array([
			"var %s: Array = []" % points_var,
			"",
			"func %s() -> void:" % init_func,
			"\t%s = []" % points_var,
			"\tfor _wp_offset in %s:" % wp_array,
			"\t\t%s.append(global_position + _wp_offset)" % points_var,
			"\tfor _wp_i in range(%s.size()):" % points_var,
			"\t\tvar _wp_child = get_node_or_null(\"pos_%d\" % _wp_i)",
			"\t\tif _wp_child is Node3D:",
			"\t\t\t%s[_wp_i] = _wp_child.global_position" % points_var,
		])

	var nav_var = "_wp_nav_%s" % cn
	var nav_warned_var = "_wp_nav_warned_%s" % cn
	var pick_nearest_var = "_wp_pick_nearest_%s" % cn
	if use_nav:
		# These reset on state entry, so returning to this state re-finds the
		# agent and re-picks the nearest waypoint.
		member_vars.append_array([
			"var %s: NavigationAgent3D = null" % nav_var,
			"var %s: bool = false" % nav_warned_var,
			"var %s: bool = true" % pick_nearest_var,
		])
		_append_find_node_helpers(member_vars)

	var ready_code: Array[String] = [
		"%s()" % init_func,
	]

	var lines: Array[String] = []

	if path_source == "path3d":
		# Path3D mode follows the curve by baked distance instead of jumping between baked points.
		# This keeps curved motion smooth and avoids jitter from uneven point spacing.
		if loop_mode in ["once", "move_to_point"]:
			lines.append("if %s:" % done_var)
			lines.append("\treturn")

		lines.append("if %s == null or %s <= 0.001:" % [path_curve_var, path_length_var])
		lines.append("\t%s()" % init_func)
		lines.append("\tif %s == null or %s <= 0.001:" % [path_curve_var, path_length_var])
		lines.append("\t\treturn")

		lines.append("var _wp_self: Variant = self")
		lines.append("var _wp_speed = float(%s)" % speed_expr)
		lines.append("var _wp_step = _wp_speed * _delta * float(%s)" % dir_var)

		match loop_mode:
			"loop":
				lines.append("%s = fposmod(%s + _wp_step, %s)" % [path_offset_var, path_offset_var, path_length_var])
			"ping_pong":
				lines.append("%s += _wp_step" % path_offset_var)
				lines.append("if %s >= %s:" % [path_offset_var, path_length_var])
				lines.append("\t%s = %s" % [path_offset_var, path_length_var])
				lines.append("\t%s = -1" % dir_var)
				lines.append("elif %s <= 0.0:" % path_offset_var)
				lines.append("\t%s = 0.0" % path_offset_var)
				lines.append("\t%s = 1" % dir_var)
			"move_to_point":
				lines.append("%s = move_toward(%s, _wp_destination_offset_%s, absf(_wp_step))" % [path_offset_var, path_offset_var, cn])
				lines.append("%s = is_equal_approx(%s, _wp_destination_offset_%s)" % [done_var, path_offset_var, cn])
			"once":
				lines.append("%s += abs(_wp_step)" % path_offset_var)
				lines.append("if %s >= %s:" % [path_offset_var, path_length_var])
				lines.append("\t%s = %s" % [path_offset_var, path_length_var])
				lines.append("\t%s = true" % done_var)

		if follow_curve_tilt:
			lines.append("var _wp_local_transform: Transform3D = %s.sample_baked_with_rotation(%s, true, true)" % [path_curve_var, path_offset_var])
			lines.append("var _wp_target: Vector3 = %s * _wp_local_transform.origin" % path_xform_var)
		else:
			lines.append("var _wp_local_target: Vector3 = %s.sample_baked(%s, true)" % [path_curve_var, path_offset_var])
			lines.append("var _wp_target: Vector3 = %s * _wp_local_target" % path_xform_var)
		lines.append("var _wp_delta_pos: Vector3 = _wp_target - global_position")
		lines.append("var _wp_move_dir: Vector3 = _wp_delta_pos.normalized() if _wp_delta_pos.length_squared() > 0.000001 else Vector3.ZERO")
		lines.append("if _wp_self is CharacterBody3D:")
		lines.append("\tif _delta > 0.0:")
		lines.append("\t\t(_wp_self as CharacterBody3D).velocity = _wp_delta_pos / _delta")
		lines.append("\tif \"_logic_brick_character_motion_active\" in self:")
		lines.append("\t\tself.set(\"_logic_brick_character_motion_active\", true)")
		lines.append("\t\tself.set(\"_logic_brick_character_target_velocity\", (_wp_self as CharacterBody3D).velocity)")
		lines.append("\telse:")
		lines.append("\t\t(_wp_self as CharacterBody3D).move_and_slide()")
		lines.append("else:")
		lines.append("\tglobal_position = _wp_target")

		if follow_curve_tilt:
			lines.append("var _wp_curve_global_basis: Basis = (%s.basis * _wp_local_transform.basis).orthonormalized()" % path_xform_var)
			lines.append("var _wp_existing_global_scale: Vector3 = global_transform.basis.get_scale()")
			lines.append("var _wp_new_global_basis: Basis = global_transform.basis.orthonormalized().slerp(_wp_curve_global_basis, clampf(10.0 * _delta, 0.0, 1.0))")
			lines.append("global_transform.basis = _wp_new_global_basis.scaled(_wp_existing_global_scale)")
		elif face_dir:
			lines.append("if _wp_move_dir.length_squared() > 0.001:")
			lines.append("\tvar _wp_look = Vector3(_wp_move_dir.x, 0.0, _wp_move_dir.z)")
			lines.append("\tif _wp_look.length_squared() > 0.001:")
			lines.append("\t\tvar _wp_basis = Basis.looking_at(_wp_look.normalized(), Vector3.UP)")
			lines.append("\t\tvar _wp_existing_scale: Vector3 = basis.get_scale()")
			lines.append("\t\tvar _wp_new_basis: Basis = basis.orthonormalized().slerp(_wp_basis, clampf(10.0 * _delta, 0.0, 1.0))")
			lines.append("\t\tbasis = _wp_new_basis.scaled(_wp_existing_scale)")
	else:
		# Once mode — stop if done
		if loop_mode in ["once", "move_to_point"]:
			lines.append("if %s:" % done_var)
			lines.append("\treturn")

		lines.append("if %s.is_empty():" % points_var)
		lines.append("\t%s()" % init_func)
		lines.append("\tif %s.is_empty():" % points_var)
		lines.append("\t\treturn")

		if use_nav and not move_to_point:
			# Resume patrol at the closest waypoint (first run and every state re-entry).
			lines.append("if %s:" % pick_nearest_var)
			lines.append("\t%s = false" % pick_nearest_var)
			lines.append("\tvar _wp_best_dist = INF")
			lines.append("\tfor _wp_near_i in range(%s.size()):" % points_var)
			lines.append("\t\tvar _wp_near_d = global_position.distance_squared_to(%s[_wp_near_i])" % points_var)
			lines.append("\t\tif _wp_near_d < _wp_best_dist:")
			lines.append("\t\t\t_wp_best_dist = _wp_near_d")
			lines.append("\t\t\t%s = _wp_near_i" % idx_var)

		# Clamp index defensively
		lines.append("%s = clampi(%s, 0, %s.size() - 1)" % [idx_var, idx_var, points_var])

		# Target is a runtime-snapshotted world-space position
		lines.append("var _wp_target: Vector3 = %s[%s]" % [points_var, idx_var])
		# Where to head this frame: the waypoint itself, or the next navmesh corner.
		lines.append("var _wp_step_target: Vector3 = _wp_target")

		if use_nav:
			lines.append("if %s == null or not is_instance_valid(%s):" % [nav_var, nav_var])
			# Look under this node first so every enemy uses its own agent.
			lines.append("\tvar _wp_found_nav = _lb_find_target(\"%s\", \"NavigationAgent3D\")" % _gd_string(nav_node_name))
			lines.append("\tif _wp_found_nav is NavigationAgent3D:")
			lines.append("\t\t%s = _wp_found_nav" % nav_var)
			lines.append("\telif not %s:" % nav_warned_var)
			lines.append("\t\t%s = true" % nav_warned_var)
			lines.append("\t\tpush_warning(\"Path Follow: no NavigationAgent3D named '%s' found; moving straight to waypoints.\")" % _gd_string(nav_node_name))
			lines.append("if %s:" % nav_var)
			# Setting target_position forces a repath, so only do it when the waypoint changes.
			lines.append("\tif not %s.target_position.is_equal_approx(_wp_target):" % nav_var)
			lines.append("\t\t%s.target_position = _wp_target" % nav_var)
			lines.append("\tif not %s.is_navigation_finished():" % nav_var)
			lines.append("\t\tvar _wp_next = %s.get_next_path_position()" % nav_var)
			# Path not ready yet (first frame / navmesh not synced): fall back to straight line.
			lines.append("\t\tif Vector2(_wp_next.x - global_position.x, _wp_next.z - global_position.z).length_squared() > 0.0001:")
			lines.append("\t\t\t_wp_step_target = _wp_next")

		# Movement
		if use_nav:
			# Ground navigation: ignore height so waypoint markers placed at
			# floor level still count as reached by a taller body.
			lines.append("var _wp_dist = Vector2(_wp_target.x - global_position.x, _wp_target.z - global_position.z).length()")
		else:
			lines.append("var _wp_dist = global_position.distance_to(_wp_target)")
		lines.append("var _wp_move_dir = (_wp_step_target - global_position).normalized()")
		if use_nav:
			# A CharacterBody only gets x/z velocity here; keep full speed on slopes.
			lines.append("if (self as Object) is CharacterBody3D:")
			lines.append("\t_wp_move_dir = Vector3(_wp_move_dir.x, 0.0, _wp_move_dir.z).normalized()")
		lines.append("var _wp_self: Variant = self")
		lines.append("var _wp_speed = float(%s)" % speed_expr)
		lines.append("var _wp_arrival_distance = float(%s)" % arrival_dist_expr)
		lines.append("if _wp_dist > _wp_arrival_distance:")
		lines.append("\tif _wp_self is CharacterBody3D:")
		if move_to_point:
			lines.append("\t\t(_wp_self as CharacterBody3D).velocity = (_wp_step_target - global_position).limit_length(_wp_speed * _delta) / _delta if _delta > 0.0 else Vector3.ZERO")
		else:
			# Never step past the waypoint in one tick (overshoot/oscillation at high
			# speed with a small arrival distance).
			lines.append("\t\tvar _wp_step_speed = minf(_wp_speed, _wp_dist / _delta) if _delta > 0.0 else _wp_speed")
			lines.append("\t\t(_wp_self as CharacterBody3D).velocity.x = _wp_move_dir.x * _wp_step_speed")
			lines.append("\t\t(_wp_self as CharacterBody3D).velocity.z = _wp_move_dir.z * _wp_step_speed")
		lines.append("\t\tif \"_logic_brick_character_motion_active\" in self:")
		lines.append("\t\t\tself.set(\"_logic_brick_character_motion_active\", true)")
		# With acceleration on, Character Physics eases toward this target velocity
		# (its default zero target would brake the path motion).
		lines.append("\t\t\tself.set(\"_logic_brick_character_target_velocity\", (_wp_self as CharacterBody3D).velocity)")
		lines.append("\t\telse:")
		lines.append("\t\t\t(_wp_self as CharacterBody3D).move_and_slide()")
		lines.append("\telse:")
		lines.append("\t\tglobal_position = global_position.move_toward(_wp_step_target, _wp_speed * _delta)")

		if face_dir:
			lines.append("\tvar _wp_look = Vector3(_wp_move_dir.x, 0.0, _wp_move_dir.z)")
			lines.append("\tif _wp_look.length_squared() > 0.001:")
			lines.append("\t\tvar _wp_basis = Basis.looking_at(_wp_look.normalized(), Vector3.UP)")
			lines.append("\t\tvar _wp_existing_scale: Vector3 = basis.get_scale()")
			lines.append("\t\tvar _wp_new_basis: Basis = basis.orthonormalized().slerp(_wp_basis, clampf(10.0 * _delta, 0.0, 1.0))")
			lines.append("\t\tbasis = _wp_new_basis.scaled(_wp_existing_scale)")

		# Arrival — choose or advance the next waypoint.
		lines.append("else:")
		if path_mode == "random" and not move_to_point:
			lines.append("\tvar _wp_old_idx = %s" % idx_var)
			lines.append("\tvar _wp_candidates: Array[int] = []")
			lines.append("\tfor _wp_candidate_i in range(%s.size()):" % points_var)
			lines.append("\t\tif _wp_candidate_i == %s:" % idx_var)
			lines.append("\t\t\tcontinue")
			if avoid_immediate_repeat:
				lines.append("\t\tif _wp_candidate_i == %s and %s.size() > 2:" % [prev_idx_var, points_var])
				lines.append("\t\t\tcontinue")
			lines.append("\t\t_wp_candidates.append(_wp_candidate_i)")
			if _is_number_expression("random_neighbor_count"):
				# Neighbor count is a variable/math: decide at runtime (0 or less = any waypoint).
				lines.append("\tvar _wp_neighbor_count: int = %s" % _int_num("random_neighbor_count"))
				lines.append("\tif _wp_neighbor_count > 0:")
				lines.append("\t\t_wp_candidates.sort_custom(func(a: int, b: int): return %s[%s].distance_squared_to(%s[a]) < %s[%s].distance_squared_to(%s[b]))" % [points_var, idx_var, points_var, points_var, idx_var, points_var])
				lines.append("\t\tif _wp_candidates.size() > _wp_neighbor_count:")
				lines.append("\t\t\t_wp_candidates.resize(_wp_neighbor_count)")
			elif random_neighbor_count > 0:
				lines.append("\t_wp_candidates.sort_custom(func(a: int, b: int): return %s[%s].distance_squared_to(%s[a]) < %s[%s].distance_squared_to(%s[b]))" % [points_var, idx_var, points_var, points_var, idx_var, points_var])
				lines.append("\tif _wp_candidates.size() > %d:" % random_neighbor_count)
				lines.append("\t\t_wp_candidates.resize(%d)" % random_neighbor_count)
			lines.append("\tif not _wp_candidates.is_empty():")
			lines.append("\t\t%s = _wp_candidates[randi() %% _wp_candidates.size()]" % idx_var)
			lines.append("\t%s = _wp_old_idx" % prev_idx_var)
		else:
			match loop_mode:
				"move_to_point":
					lines.append("\tif _wp_self is CharacterBody3D:")
					lines.append("\t\t(_wp_self as CharacterBody3D).velocity = Vector3.ZERO")
					lines.append("\telse:")
					lines.append("\t\tglobal_position = _wp_target")
					lines.append("\t%s = true" % done_var)
				"loop":
					lines.append("\t%s = (%s + 1) %% %s.size()" % [idx_var, idx_var, points_var])
				"ping_pong":
					lines.append("\t%s += %s" % [idx_var, dir_var])
					lines.append("\tif %s >= %s.size() or %s < 0:" % [idx_var, points_var, idx_var])
					lines.append("\t\t%s = clampi(%s, 0, %s.size() - 1)" % [idx_var, idx_var, points_var])
					lines.append("\t\t%s = -(%s)" % [dir_var, dir_var])
				"once":
					lines.append("\tif %s < %s.size() - 1:" % [idx_var, points_var])
					lines.append("\t\t%s += 1" % idx_var)
					lines.append("\telse:")
					lines.append("\t\t%s = true" % done_var)
					# Later ticks return early, so stop here or the body keeps moving.
					lines.append("\t\tif _wp_self is CharacterBody3D:")
					lines.append("\t\t\t(_wp_self as CharacterBody3D).velocity.x = 0.0")
					lines.append("\t\t\t(_wp_self as CharacterBody3D).velocity.z = 0.0")
	if move_to_point:
		var request_var = "_wp_request_%s" % cn
		var previous_var = "_wp_previous_request_%s" % cn
		var tick_func = "_wp_tick_%s" % cn
		member_vars.append("var %s: bool = false" % request_var)
		member_vars.append("var %s: bool = false" % previous_var)
		var requested_var = "_wp_requested_index_%s" % cn
		member_vars.append("var %s: int = 0" % requested_var)
		member_vars.append("var _wp_destination_offset_%s: float = 0.0" % cn)
		var tick_lines: Array[String] = [
			"func %s(_delta: float) -> void:" % tick_func,
			"\tif %s and (not %s or %s != %s):" % [request_var, previous_var, requested_var, idx_var],
			"\t\t%s = %s" % [idx_var, requested_var],
			"\t\t%s = false" % done_var,
		]
		if path_source == "path3d":
			tick_lines.append("\t\tif %s != null and %s.point_count > 0:" % [path_curve_var, path_curve_var])
			tick_lines.append("\t\t\t%s = clampi(%s, 0, %s.point_count - 1)" % [idx_var, idx_var, path_curve_var])
			tick_lines.append("\t\t\t_wp_destination_offset_%s = %s.get_closest_offset(%s.get_point_position(%s))" % [cn, path_curve_var, path_curve_var, idx_var])
			tick_lines.append("\t\telse:")
			tick_lines.append("\t\t\t%s = true" % done_var)
		else:
			tick_lines.append("\t\t%s = clampi(%s, 0, maxi(0, %s.size() - 1))" % [idx_var, idx_var, points_var])
		tick_lines.append("\t%s = %s" % [previous_var, request_var])
		for line in lines:
			tick_lines.append("\t" + line)
		# Dedicated names keep toggle state out of automatic state-entry resets.
		for i in range(member_vars.size()):
			member_vars[i] = member_vars[i].replace("_wp_", "_wp_command_")
		for i in range(ready_code.size()):
			ready_code[i] = ready_code[i].replace("_wp_", "_wp_command_")
		return {
			"actuator_code": ("%s = true\n%s = int(%s)" % [request_var, requested_var, _numeric_expr(properties.get("point_index", "0"))]).replace("_wp_", "_wp_command_"),
			"member_vars": member_vars,
			"ready_code": ready_code,
			"pre_process_code": [("%s = false" % request_var).replace("_wp_", "_wp_command_")],
			"post_process_code": [("%s(delta)" % tick_func).replace("_wp_", "_wp_command_")],
			"methods": ["\n".join(tick_lines).replace("_wp_", "_wp_command_")],
		}
	# The movement runs in its own method: its early `return`s (path done, no
	# points yet) then end only this action, not the rest of the chain.
	var run_func := "_wp_run_%s" % cn
	var run_lines: Array[String] = ["func %s(_delta: float) -> void:" % run_func]
	for line in lines:
		run_lines.append("\t" + line)
	return {
		"actuator_code": "%s(_delta)" % run_func,
		"member_vars": member_vars,
		"ready_code": ready_code,
		"methods": ["\n".join(run_lines)],
	}



## Path3D + Drive Vehicle Physics: an AI driver (runtime/kart.gd follow_path).
func _generate_vehicle_code() -> Dictionary:
	var path_name := str(properties.get("path_node", "")).strip_edges().trim_prefix("%")
	if path_name.is_empty():
		path_name = "WaypointPath3D"
	var entries: Array[String] = [
		"\"path\": \"%s\"" % _gd_string(path_name),
		"\"look_ahead\": %s" % _num("look_ahead", 6.0),
		"\"lane_offset\": %s" % _num("lane_offset", 0.0),
		"\"max_steer_angle\": %s" % _num("max_steer_angle", 35.0),
		"\"corner_slowdown\": %s" % _num("corner_slowdown", 0.4),
		"\"speed_variation\": %s" % _num("speed_variation", 0.1),
		"\"rubber_band\": %s" % str(bool(properties.get("rubber_band", false))).to_lower(),
		"\"rubber_band_strength\": %s" % _num("rubber_band_strength", 0.15),
		"\"racer_group\": \"%s\"" % _gd_string(str(properties.get("racer_group", "racers")).strip_edges()),
		"\"player_group\": \"%s\"" % _gd_string(str(properties.get("player_group", "player")).strip_edges()),
	]
	return {
		"actuator_code": "# Path Follow: steer Vehicle Physics along the line\nLBKart.follow_path(self, {%s})" % ", ".join(entries),
		"member_vars": ["const LBKart = preload(\"res://addons/logic_bricks/runtime/kart.gd\")"] as Array[String],
	}
