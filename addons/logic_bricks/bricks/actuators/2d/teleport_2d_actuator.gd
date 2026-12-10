@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Teleport 2D Actuator - Instantly sets position to a target node or coordinates
## Useful for respawning, portals, checkpoints, and warping
## The target node is found by typed node name
## Scene Entry Point mode moves to the node named by the Scene action's Entry Point,
## once, when the scene starts (see runtime/world_state.gd).

const RUNTIME_CONST := "const LBWorld = preload(\"res://addons/logic_bricks/runtime/world_state.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "Teleport2DActuator",
		"name": "Teleport 2D",
		"type": "actuator",
		"category": "Motion",
		"domain": "2d",
		"menu_order": 180
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Teleport 2D"


func _initialize_properties() -> void:
	properties = {
		"target_node_name": "Target",
		"mode": "target_node", # target_node, coordinates, vector_variable
		"x": 0.0,
		"y": 0.0,
		"vector_variable": "",
		"clear_velocity": true,
		"move_camera": true,
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "target_node_name", "required": true, "required_label": "a target node name", "required_if": {"mode": "target_node"},
			"type": TYPE_STRING,
			"default": "Target",
			"placeholder": "Target Node2D node name",
			"visible_if": {"mode": "target_node"}
		},
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Target Node,Coordinates,Vector Variable,Scene Entry Point",
			"default": "target_node"
		},
		{
			"name": "x",
			"type": TYPE_FLOAT,
			"default": 0.0,
			"visible_if": {"mode": "coordinates"}
		},
		{
			"name": "y",
			"type": TYPE_FLOAT,
			"default": 0.0,
			"visible_if": {"mode": "coordinates"}
		},
		{
			"name": "vector_variable", "required": true, "required_label": "a Vector2 variable", "required_if": {"mode": "vector_variable"},
			"type": TYPE_STRING,
			"default": "",
			"visible_if": {"mode": "vector_variable"}
		},
		{
			"name": "clear_velocity",
			"type": TYPE_BOOL,
			"default": true,
			"visible_if": {"mode": ["target_node", "coordinates", "vector_variable"]}
		},
		{
			"name": "move_camera",
			"type": TYPE_BOOL,
			"default": true,
			"visible_if": {"mode": "scene_entry_point"}
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Instantly sets position to a target Node2D or coordinates.\nUseful for respawning, portals, checkpoints, and spawn points.",
		"target_node_name": "The name of the Node2D to teleport to when using Target Node mode.",
		"mode": "Target Node: teleport to another Node2D's position\nCoordinates: teleport to specific X/Y values\nVector Variable: teleport to a Vector2 variable\nScene Entry Point: when the scene starts, move to the node named by the Scene action's Entry Point. Trigger it with Always; it only moves once. If the scene was started without an entry point, the node stays where it was placed.",
		"clear_velocity": "Clears velocity and linear_velocity after teleporting so the object does not carry momentum through the teleport.",
		"move_camera": "Also move the current Camera2D by the same distance and skip its smoothing, so it doesn't glide across the level.\nTurn off for fixed cameras that should stay where they are."
	}


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var target_node_name = str(properties.get("target_node_name", "Target")).strip_edges()
	var mode = properties.get("mode", "target_node")
	var vector_variable = _sanitize_identifier(str(properties.get("vector_variable", "")))
	var clear_velocity = properties.get("clear_velocity", true)

	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")

	# Instance name if set; otherwise unique per chain slot, so two unnamed
	# Teleport actions never share (and fight over) one cached target.
	var _export_label = _action_member_base("teleport_2d", chain_name)

	var teleport_target_var = "_%s" % _export_label
	var member_vars: Array[String] = []
	var code_lines: Array[String] = []

	match mode:
		"target_node":
			member_vars.append("var %s: Node2D = null" % teleport_target_var)
			_append_find_node_helpers(member_vars)

			code_lines.append("# Teleport 2D to target node")
			code_lines.append("var _node_name_%s = \"%s\"" % [chain_name, _gd_string(target_node_name)])
			code_lines.append("if _node_name_%s.is_empty():" % chain_name)
			code_lines.append("\tpush_warning(\"Teleport 2D Actuator: No node name set\")")
			code_lines.append("\t" + teleport_target_var + " = null")
			code_lines.append("elif not is_instance_valid(" + teleport_target_var + ") or " + teleport_target_var + ".name != _node_name_%s:" % chain_name)
			code_lines.append("\t" + teleport_target_var + " = null  # cleared first so a failed lookup never keeps a stale target")
			code_lines.append("\tvar _found_node_%s = _lb_find_target(_node_name_%s)" % [chain_name, chain_name])
			code_lines.append("\tif _found_node_%s is Node2D:" % chain_name)
			code_lines.append("\t\t" + teleport_target_var + " = _found_node_%s" % chain_name)
			code_lines.append("\telif _found_node_%s:" % chain_name)
			code_lines.append("\t\tpush_warning(\"Teleport 2D Actuator: node '\" + str(_node_name_%s) + \"' is not a Node2D\")" % chain_name)
			code_lines.append("if %s:" % teleport_target_var)
			code_lines.append("\tglobal_position = %s.global_position" % teleport_target_var)
			code_lines.append("\treset_physics_interpolation()  # draw the jump instantly, not as a streak")
			if clear_velocity:
				_append_clear_velocity_code(code_lines, "\t")
			code_lines.append("else:")
			code_lines.append("\tpush_warning(\"Teleport 2D Actuator: No target node found for '%s'\")" % teleport_target_var)

		"coordinates":
			code_lines.append("# Teleport 2D to coordinates")
			code_lines.append("global_position = Vector2(%s, %s)" % [_num("x"), _num("y")])
			code_lines.append("reset_physics_interpolation()  # draw the jump instantly, not as a streak")
			if clear_velocity:
				_append_clear_velocity_code(code_lines)

		"vector_variable":
			if vector_variable.is_empty():
				code_lines.append("push_warning(\"Teleport 2D Actuator: Vector Variable mode requires a Vector2 variable name in this actuator.\")")
				return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}
			code_lines.append("# Teleport 2D to a Vector2 variable")
			code_lines.append("var _teleport_value = null")
			code_lines.append("if \"%s\" in self:" % _gd_string(str(vector_variable)))
			code_lines.append("\t_teleport_value = get(\"%s\")" % _gd_string(str(vector_variable)))
			code_lines.append("else:")
			code_lines.append("\tvar _teleport_globals = get_node_or_null(\"/root/GlobalVars\")")
			code_lines.append("\tif _teleport_globals and \"%s\" in _teleport_globals:" % _gd_string(str(vector_variable)))
			code_lines.append("\t\t_teleport_value = _teleport_globals.get(\"%s\")" % _gd_string(str(vector_variable)))
			code_lines.append("if _teleport_value is Vector2:")
			code_lines.append("\tglobal_position = _teleport_value")
			code_lines.append("\treset_physics_interpolation()  # draw the jump instantly, not as a streak")
			if clear_velocity:
				_append_clear_velocity_code(code_lines, "\t")
			code_lines.append("else:")
			code_lines.append("\tpush_warning(\"Teleport 2D Actuator: variable '%s' was not found or is not a Vector2\")" % _gd_string(str(vector_variable)))

		"scene_entry_point":
			member_vars.append(RUNTIME_CONST)
			code_lines.append("# Move to the entry point chosen by the Scene action that loaded this scene.")
			code_lines.append("# Only happens once; with no entry point this node stays where it was placed.")
			code_lines.append("LBWorld.move_to_entry_point(self, false, %s)" % str(bool(properties.get("move_camera", true))).to_lower())

		_:
			code_lines.append("pass  # Unknown teleport 2D mode")

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars
	}


func _append_clear_velocity_code(code_lines: Array[String], indent: String = "") -> void:
	code_lines.append(indent + "if get(\"velocity\") is Vector2:")
	code_lines.append(indent + "\tset(\"velocity\", Vector2.ZERO)")
	code_lines.append(indent + "if get(\"linear_velocity\") is Vector2:")
	code_lines.append(indent + "\tset(\"linear_velocity\", Vector2.ZERO)")
	code_lines.append(indent + "\tset(\"angular_velocity\", 0.0)")
