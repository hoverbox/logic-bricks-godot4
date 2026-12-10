@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Collision Sensor - Detects collisions via an Area3D node
## The Area3D must be this node or a direct child of the node using Logic Bricks
## Supports body_entered, body_exited, and continuous overlap detection


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Collision"


func _initialize_properties() -> void:
	properties = {
		"area_node_name":  "",
		"detection_mode": "entered",
		"detect_bodies":  true,
		"detect_areas":   false,
		"filter_type":    "any",
		"filter_value":   "",
		"invert":         false
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "area_node_name",
			"type": TYPE_STRING,
			"default": "",
			"node_reference": true,
			"accepted_node_types": ["Area3D"]
		},
		{
			"name": "detection_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Entered,Exited,Overlapping",
			"default": "entered"
		},
		{
			"name": "detect_bodies",
			"type": TYPE_BOOL,
			"default": true
		},
		{
			"name": "detect_areas",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "filter_type",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Any,Group,Name",
			"default": "any"
		},
		{
			"name": "filter_value", "required": true, "required_label": "a group or node name to filter", "required_if": {"filter_type": ["group", "name"]}, "group_picker": true, "group_picker_if": {"filter_type": "group"},
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "invert",
			"type": TYPE_BOOL,
			"default": false
		}
	]


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings = super.get_configuration_warnings(node)
	var area_node_name = str(properties.get("area_node_name", "")).strip_edges()
	if node is Area3D:
		return warnings
	if area_node_name.is_empty():
		warnings.append("Choose a child Area3D for this Collision trigger.")
		return warnings
	var matching_child: Area3D = null
	if node != null:
		for child in node.get_children():
			if child is Area3D and str(child.name) == area_node_name:
				matching_child = child as Area3D
				break
	if matching_child == null:
		warnings.append("The selected Area3D must be a direct child of the node using Logic Bricks.")
	return warnings


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Detects collisions using this Area3D or an Area3D that is a direct child of the node using Logic Bricks.",
		"area_node_name": "Choose a child Area3D of the node using Logic Bricks. If Logic Bricks are directly on an Area3D, Self is used automatically.",
		"detection_mode": "Entered: fires once when something enters.\nExited: fires once when something leaves.\nOverlapping: active every frame while overlapping.",
		"detect_bodies":  "Detect physics bodies (CharacterBody3D, RigidBody3D, etc.).",
		"detect_areas":   "Detect other Area3D nodes.",
		"filter_type":    "Any: detect everything.\nGroup: only detect nodes in a specific group.\nName: only detect a node with a specific name.",
		"filter_value":   "Group name or node name to filter by.",
		"invert":         "Invert the result.",
	}


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var filter_type = properties.get("filter_type", "any")

	# Normalize
	if typeof(filter_type) == TYPE_STRING:
		filter_type = filter_type.to_lower()

	# Show filter_value only when filtering by group or name
	for child in _get_field_names():
		if true:
			var prop_name = child
			if prop_name == "filter_value":
				shown[child] = (filter_type in ["group", "name"])
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var area_node_name = str(properties.get("area_node_name", "")).strip_edges()
	# When Logic Bricks live directly on an Area3D, always bind this sensor to
	# this instance. A typed root name is ambiguous across duplicated scenes.
	if node is Area3D:
		area_node_name = ""
	var detection_mode = properties.get("detection_mode", "entered")
	var detect_bodies  = properties.get("detect_bodies", true)
	var detect_areas   = properties.get("detect_areas", false)
	var filter_type    = properties.get("filter_type", "any")
	var filter_value   = properties.get("filter_value", "")
	var invert         = properties.get("invert", false)

	# Normalize
	if typeof(detection_mode) == TYPE_STRING:
		detection_mode = detection_mode.to_lower()
	if typeof(filter_type) == TYPE_STRING:
		filter_type = filter_type.to_lower()

	# Build a unique area variable name scoped to this chain so multiple
	# collision sensors never collide with each other at script scope.
	var area_var     = "_col_area_%s" % chain_name
	var flag_var     = "_collision_%s_%s" % [detection_mode, chain_name]
	var collided_var = "_collided_with_%s" % chain_name

	var code_lines:  Array[String] = []
	var member_vars: Array[String] = []
	var ready_lines: Array[String] = []

	# Runtime Area3D reference — resolved by searching the whole scene tree (like Text Actuator)
	member_vars.append("var %s: Area3D = null" % area_var)
	_append_find_node_helpers(member_vars)

	# _ready(): locate the Area3D by name. Prefer this script's node/subtree first.
	# This matters for instanced scenes: a global name search can grab another
	# Area3D with the same name elsewhere in the level, causing this sensor to
	# fire from the wrong coin/trigger.
	var quoted_name = "\"%s\"" % _gd_string(str(area_node_name))
	ready_lines.append("# Collision Sensor (%s): locate this Area3D or a direct child Area3D" % chain_name)
	ready_lines.append("%s = _lb_find_collision_area_for_sensor(self, %s)" % [area_var, quoted_name])
	ready_lines.append("if not %s:" % area_var)
	ready_lines.append("\tpush_warning(\"Collision Sensor [%s]: could not find child Area3D named '%s' on this node\")" % [area_var, _gd_string(str(area_node_name))])

	# Name of the per-chain setup helper — called from both _ready() and
	# _on_logic_brick_state_enter() so signal connections survive state resets.
	var setup_func = "_setup_collision_sensor_%s" % chain_name

	match detection_mode:
		"entered", "exited":
			var result = _generate_signal_code(
				detection_mode, area_var, flag_var, collided_var,
				detect_bodies, detect_areas, filter_type, filter_value, chain_name, invert
			)
			member_vars.append_array(result["member_vars"])

			# Wrap the find_child + signal-connect block in a helper func so it
			# can be re-called after a state transition without nulling the ref.
			member_vars.append("")
			member_vars.append("func %s() -> void:" % setup_func)
			for line in ready_lines:
				member_vars.append("\t" + line)
			for line in result["ready_lines"]:
				member_vars.append("\t" + line)

			# Call the helper from _ready() via ready_code
			ready_lines = ["%s()" % setup_func]

			code_lines.append_array(result["sensor_lines"])

		"overlapping":
			# Overlapping mode polls each frame — no signal connections needed,
			# so the find_child lines in ready_lines are fine as-is.
			code_lines.append_array(
				_generate_overlapping_code(
					area_var, detect_bodies, detect_areas, filter_type, filter_value, invert
				)
			)

	var result = {
		"sensor_code": "\n".join(code_lines),
		"member_vars": member_vars
	}

	if ready_lines.size() > 0:
		result["ready_code"] = ready_lines

	return result


## Generate signal-based detection code (entered / exited)
func _generate_signal_code(detection_mode: String, area_var: String,
							flag_var: String, collided_var: String,
							detect_bodies: bool, detect_areas: bool,
							filter_type: String, filter_value: String, chain_name: String,
							invert: bool = false) -> Dictionary:
	var member_vars: Array[String] = []
	var ready_lines: Array[String] = []
	var sensor_lines: Array[String] = []

	var body_signal   = "body_entered" if detection_mode == "entered" else "body_exited"
	var area_signal   = "area_entered" if detection_mode == "entered" else "area_exited"
	var body_callback = "_on_collision_%s_%s_body" % [chain_name, detection_mode]
	var area_callback = "_on_collision_%s_%s_area" % [chain_name, detection_mode]
	var active_contacts = "_collision_active_contacts_%s" % chain_name

	# State tracking vars
	member_vars.append("var %s: bool = false" % flag_var)
	member_vars.append("var %s = null" % collided_var)
	if detection_mode == "entered":
		member_vars.append("var %s: Dictionary = {}" % active_contacts)

	# Entered mode is contact-latched: one logical scene instance can only fire
	# once until all of its body/area overlaps have exited. This prevents an
	# enemy with both a physics body and child hitbox Areas from dealing damage
	# multiple times for the same touch.
	if detection_mode == "entered":
		if detect_bodies:
			var body_exit_callback = "_on_collision_%s_contact_exit_body" % chain_name
			member_vars.append("")
			member_vars.append("func %s(body) -> void:" % body_callback)
			_append_contact_enter_lines(member_vars, "body", active_contacts, flag_var, collided_var, filter_type, filter_value)
			member_vars.append("")
			member_vars.append("func %s(body) -> void:" % body_exit_callback)
			_append_contact_exit_lines(member_vars, "body", active_contacts, filter_type, filter_value)
		if detect_areas:
			var area_exit_callback = "_on_collision_%s_contact_exit_area" % chain_name
			member_vars.append("")
			member_vars.append("func %s(area) -> void:" % area_callback)
			_append_contact_enter_lines(member_vars, "area", active_contacts, flag_var, collided_var, filter_type, filter_value)
			member_vars.append("")
			member_vars.append("func %s(area) -> void:" % area_exit_callback)
			_append_contact_exit_lines(member_vars, "area", active_contacts, filter_type, filter_value)
		if detect_bodies or detect_areas:
			_append_contact_key_helper(member_vars)
	else:
		# Exited: filter in the callback, before storing, so an unrelated object
		# leaving in the same tick can't overwrite a matching exit.
		if detect_bodies:
			member_vars.append("")
			member_vars.append("func %s(body) -> void:" % body_callback)
			_append_self_exclusion_lines(member_vars, "body")
			_append_exit_filter_lines(member_vars, "body", filter_type, filter_value)
			member_vars.append("\t%s = true" % flag_var)
			member_vars.append("\t%s = body" % collided_var)
		if detect_areas:
			member_vars.append("")
			member_vars.append("func %s(area) -> void:" % area_callback)
			_append_self_exclusion_lines(member_vars, "area")
			_append_exit_filter_lines(member_vars, "area", filter_type, filter_value)
			member_vars.append("\t%s = true" % flag_var)
			member_vars.append("\t%s = area" % collided_var)

	# _ready(): connect signals on the located Area3D reference
	ready_lines.append("if %s:" % area_var)
	if not detect_bodies and not detect_areas:
		# Nothing to connect: keep the block valid and tell the student why it never fires.
		ready_lines.append("\tpush_warning(\"Collision trigger: tick Detect Bodies or Detect Areas, or it can never fire\")")
	if detect_bodies:
		ready_lines.append("\tif not %s.%s.is_connected(%s):" % [area_var, body_signal, body_callback])
		ready_lines.append("\t\t%s.%s.connect(%s)" % [area_var, body_signal, body_callback])
		if detection_mode == "entered":
			var body_exit_callback = "_on_collision_%s_contact_exit_body" % chain_name
			ready_lines.append("\tif not %s.body_exited.is_connected(%s):" % [area_var, body_exit_callback])
			ready_lines.append("\t\t%s.body_exited.connect(%s)" % [area_var, body_exit_callback])
	if detect_areas:
		ready_lines.append("\tif not %s.%s.is_connected(%s):" % [area_var, area_signal, area_callback])
		ready_lines.append("\t\t%s.%s.connect(%s)" % [area_var, area_signal, area_callback])
		if detection_mode == "entered":
			var area_exit_callback = "_on_collision_%s_contact_exit_area" % chain_name
			ready_lines.append("\tif not %s.area_exited.is_connected(%s):" % [area_var, area_exit_callback])
			ready_lines.append("\t\t%s.area_exited.connect(%s)" % [area_var, area_exit_callback])

	# Sensor evaluation code (runs each frame)
	sensor_lines.append("var sensor_active = (func():")
	sensor_lines.append("\tif not %s:" % flag_var)
	sensor_lines.append("\t\treturn %s" % ("true" if invert else "false"))

	if filter_type != "any" and not filter_value.is_empty():
		sensor_lines.append("\tif %s:" % collided_var)
		if filter_type == "group":
			sensor_lines.append("\t\tif %s.is_in_group(\"%s\"):" % [collided_var, _gd_string(str(filter_value))])
		elif filter_type == "name":
			sensor_lines.append("\t\tif %s.name == \"%s\":" % [collided_var, _gd_string(str(filter_value))])
		sensor_lines.append("\t\t\t%s = false" % flag_var)
		if not invert:
			sensor_lines.append("\t\t\tset_meta(\"_lb_last_collided\", %s)  # for Signal Send / Knockback: Last Collided Object" % collided_var)
		sensor_lines.append("\t\t\treturn %s" % ("false" if invert else "true"))
		sensor_lines.append("\t%s = false  # Didn't match filter" % flag_var)
		sensor_lines.append("\treturn %s" % ("true" if invert else "false"))
	else:
		sensor_lines.append("\t%s = false" % flag_var)
		if not invert:
			sensor_lines.append("\tset_meta(\"_lb_last_collided\", %s)  # for Signal Send / Knockback: Last Collided Object" % collided_var)
		sensor_lines.append("\treturn %s" % ("false" if invert else "true"))

	sensor_lines.append(").call()")

	return {
		"member_vars": member_vars,
		"ready_lines": ready_lines,
		"sensor_lines": sensor_lines
	}


func _append_contact_enter_lines(lines: Array[String], obj_name: String, active_contacts: String, flag_var: String, collided_var: String, filter_type: String, filter_value: String) -> void:
	_append_self_exclusion_lines(lines, obj_name)
	lines.append("\tvar _contact_key: Node = _lb_collision_contact_key(%s)" % obj_name)
	lines.append("\tvar _contact_target: Node = %s" % obj_name)
	_append_contact_filter_lines(lines, obj_name, filter_type, filter_value, true)
	lines.append("\tvar _contact_count: int = int(%s.get(_contact_key, 0))" % active_contacts)
	lines.append("\t%s[_contact_key] = _contact_count + 1" % active_contacts)
	lines.append("\tif _contact_count == 0:")
	lines.append("\t\t%s = true" % flag_var)
	lines.append("\t\t%s = _contact_target" % collided_var)


func _append_contact_exit_lines(lines: Array[String], obj_name: String, active_contacts: String, filter_type: String = "any", filter_value: String = "") -> void:
	_append_self_exclusion_lines(lines, obj_name)
	lines.append("\tvar _contact_key: Node = _lb_collision_contact_key(%s)" % obj_name)
	# Same filter as enter, so objects that never counted can't un-count others.
	_append_contact_filter_lines(lines, obj_name, filter_type, filter_value, false)
	lines.append("\tif not %s.has(_contact_key):" % active_contacts)
	lines.append("\t\treturn")
	lines.append("\tvar _contact_count: int = int(%s[_contact_key]) - 1" % active_contacts)
	lines.append("\tif _contact_count <= 0:")
	lines.append("\t\t%s.erase(_contact_key)" % active_contacts)
	lines.append("\telse:")
	lines.append("\t\t%s[_contact_key] = _contact_count" % active_contacts)


## Exited-mode filter: skip objects that don't match Group/Name.
func _append_exit_filter_lines(lines: Array[String], obj_name: String, filter_type: String, filter_value: String) -> void:
	if filter_value.is_empty() or not (filter_type in ["group", "name"]):
		return
	var v := _gd_string(str(filter_value))
	if filter_type == "group":
		lines.append("\tif not %s.is_in_group(\"%s\"):" % [obj_name, v])
	else:
		lines.append("\tif %s.name != \"%s\":" % [obj_name, v])
	lines.append("\t\treturn")


## Ignore the node running these Logic Bricks and anything under it, so an Area
## that is a child of the player's own body never detects the player itself.
func _append_self_exclusion_lines(lines: Array[String], obj_name: String) -> void:
	lines.append("\tif not is_instance_valid(%s) or %s == self or is_ancestor_of(%s):" % [obj_name, obj_name, obj_name])
	lines.append("\t\treturn")


## Group/Name filter. Matches the object itself, or the logical object it
## belongs to (e.g. a hitbox Area inside an enemy scene matches the enemy).
func _append_contact_filter_lines(lines: Array[String], obj_name: String, filter_type: String, filter_value: String, set_target: bool) -> void:
	if filter_value.is_empty() or not (filter_type in ["group", "name"]):
		return
	var v := _gd_string(str(filter_value))
	var obj_test: String
	var key_test: String
	if filter_type == "group":
		obj_test = "%s.is_in_group(\"%s\")" % [obj_name, v]
		key_test = "_contact_key.is_in_group(\"%s\")" % v
	else:
		obj_test = "%s.name == \"%s\"" % [obj_name, v]
		key_test = "_contact_key.name == \"%s\"" % v
	lines.append("\tif not %s:" % obj_test)
	lines.append("\t\tif _contact_key != %s and %s:" % [obj_name, key_test])
	lines.append("\t\t\t%s" % ("_contact_target = _contact_key" if set_target else "pass"))
	lines.append("\t\telse:")
	lines.append("\t\t\treturn")


## Shared runtime helper (deduplicated by signature by the manager).
## Returns the "logical object" a touching body/area belongs to:
##   1. the nearest instanced-scene root (player.tscn, enemy.tscn, ...), so an
##      enemy's body and its hitbox Areas count as one touch;
##   2. otherwise the physics body itself (floor, walls placed in the level);
##   3. otherwise, for an Area, its nearest parent physics body.
## Never resolves to the current level root. The old get_owner() key did, which
## made every body in the level share a single key (floor latched it forever).
func _append_contact_key_helper(lines: Array[String]) -> void:
	lines.append("")
	lines.append("func _lb_collision_contact_key(obj: Node) -> Node:")
	lines.append("\tvar _scene_root: Node = get_tree().current_scene if is_inside_tree() else null")
	lines.append("\tvar _n: Node = obj")
	lines.append("\twhile _n and _n != _scene_root:")
	lines.append("\t\tif not _n.scene_file_path.is_empty():")
	lines.append("\t\t\treturn _n")
	lines.append("\t\t_n = _n.get_parent()")
	lines.append("\tif obj is PhysicsBody3D or obj is PhysicsBody2D:")
	lines.append("\t\treturn obj")
	lines.append("\t_n = obj.get_parent()")
	lines.append("\twhile _n and _n != _scene_root:")
	lines.append("\t\tif _n is PhysicsBody3D or _n is PhysicsBody2D:")
	lines.append("\t\t\treturn _n")
	lines.append("\t\t_n = _n.get_parent()")
	lines.append("\treturn obj")


## Generate overlap/polling detection code
func _generate_overlapping_code(area_var: String,
								detect_bodies: bool, detect_areas: bool,
								filter_type: String, filter_value: String,
								invert: bool = false) -> Array[String]:
	var lines: Array[String] = []

	lines.append("var sensor_active = (func():")
	lines.append("\tif not %s:" % area_var)
	lines.append("\t\tpush_warning(\"Collision Sensor: Area3D ref '%s' is null — check node name\")" % area_var)
	lines.append("\t\treturn false")
	lines.append("\tvar _detected = []")

	if detect_bodies:
		lines.append("\t_detected.append_array(%s.get_overlapping_bodies())" % area_var)
	if detect_areas:
		lines.append("\t_detected.append_array(%s.get_overlapping_areas())" % area_var)

	lines.append("\t_detected = _detected.filter(func(obj): return obj != self and not is_ancestor_of(obj))")
	_add_filter_code(lines, filter_type, filter_value, invert)
	lines.append(").call()")

	return lines


func _add_filter_code(lines: Array[String], filter_type: String, filter_value: String, invert: bool = false) -> void:
	if not invert:
		# Remember what was touched for Signal Send / Knockback (Last Collided Object).
		match filter_type:
			"group":
				if not filter_value.is_empty():
					lines.append("\t_detected = _detected.filter(func(obj): return obj.is_in_group(\"%s\"))" % _gd_string(str(filter_value)))
			"name":
				if not filter_value.is_empty():
					lines.append("\t_detected = _detected.filter(func(obj): return obj.name == \"%s\")" % _gd_string(str(filter_value)))
		lines.append("\tif not _detected.is_empty():")
		lines.append("\t\tset_meta(\"_lb_last_collided\", _detected[0])")
		lines.append("\treturn not _detected.is_empty()")
		return
	if filter_type == "any":
		lines.append("\treturn _detected.size() > 0" if not invert else "\treturn _detected.size() == 0")
	elif filter_type == "group" and not filter_value.is_empty():
		if invert:
			lines.append("\treturn not _detected.any(func(obj): return obj.is_in_group(\"%s\"))" % _gd_string(str(filter_value)))
		else:
			lines.append("\treturn _detected.any(func(obj): return obj.is_in_group(\"%s\"))" % _gd_string(str(filter_value)))
	elif filter_type == "name" and not filter_value.is_empty():
		if invert:
			lines.append("\treturn not _detected.any(func(obj): return obj.name == \"%s\")" % _gd_string(str(filter_value)))
		else:
			lines.append("\treturn _detected.any(func(obj): return obj.name == \"%s\")" % _gd_string(str(filter_value)))
	else:
		lines.append("\treturn %s" % ("false" if not invert else "true"))


func _append_find_node_helpers(member_vars: Array[String]) -> void:
	member_vars.append("")
	member_vars.append("func _lb_find_collision_area_for_sensor(owner_node: Node, target_name: String) -> Area3D:")
	member_vars.append("\tif owner_node is Area3D:")
	member_vars.append("\t\treturn owner_node as Area3D")
	member_vars.append("\tif target_name.is_empty():")
	member_vars.append("\t\treturn null")
	member_vars.append("\tfor child in owner_node.get_children():")
	member_vars.append("\t\tif child is Area3D and child.name == target_name:")
	member_vars.append("\t\t\treturn child as Area3D")
	member_vars.append("\treturn null")
