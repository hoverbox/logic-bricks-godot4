@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Teleport Actuator - Instantly sets position to a target node or coordinates
## Useful for respawning, portals, checkpoints, and warping
## The target node is found by typed node name
## Scene Entry Point mode moves to the node named by the Scene action's Entry Point,
## once, when the scene starts (see runtime/world_state.gd).

const RUNTIME_CONST := "const LBWorld = preload(\"res://addons/logic_bricks/runtime/world_state.gd\")"
const CHECKPOINTS_CONST := "const LBCheckpoints = preload(\"res://addons/logic_bricks/runtime/checkpoints.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Teleport"


func _initialize_properties() -> void:
	properties = {
		"target_node_name": "Target",
		"mode": "target_node",     # target_node, coordinates, vector_variable, scene_entry_point
		"x": 0.0,
		"y": 0.0,
		"z": 0.0,
		"vector_variable": "",
		"copy_rotation": false,    # Also copy the target's rotation (target_node mode)
		"move_camera": true,       # Shift a separate follow camera by the same amount
		"facing_node": "",         # Mesh that turns to face the way the target faces
		"forward_axis": "-z",
		"checkpoints_node": "",    # Last Checkpoint: blank = the race's checkpoints
	}


## Teleport bricks saved before Move Camera existed keep their old behavior
## (the camera is not moved); new bricks start with it on.
func deserialize(data: Dictionary) -> void:
	super.deserialize(data)
	var saved = data.get("properties", {})
	if saved is Dictionary and not saved.has("move_camera"):
		properties["move_camera"] = false


func get_property_definitions() -> Array:
	return [
		{
			"name": "target_node_name", "required": true, "required_label": "a target node name", "required_if": {"mode": "target_node"},
			"type": TYPE_STRING,
			"default": "Target",
			"placeholder": "Target Node3D node name",
			"visible_if": {"mode": "target_node"}
		},
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Target Node,Coordinates,Vector Variable,Scene Entry Point,Last Checkpoint",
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
			"name": "z",
			"type": TYPE_FLOAT,
			"default": 0.0,
			"visible_if": {"mode": "coordinates"}
		},
		{
			"name": "vector_variable", "required": true, "required_label": "a Vector3 variable", "required_if": {"mode": "vector_variable"},
			"type": TYPE_STRING,
			"default": "",
			"visible_if": {"mode": "vector_variable"}
		},
		{
			"name": "copy_rotation",
			"type": TYPE_BOOL,
			"default": false,
			"visible_if": {"mode": ["target_node", "scene_entry_point"]}
		},
		{
			"name": "facing_node",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "the mesh, e.g. Body",
			"node_reference": true,
			"accepted_node_types": ["Node3D"],
			"visible_if": {"mode": ["target_node", "scene_entry_point", "last_checkpoint"]}
		},
		{
			"name": "forward_axis",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "-Z (Godot Default),+Z,+X,-X",
			"default": "-z",
			"visible_if": {"mode": ["target_node", "scene_entry_point", "last_checkpoint"]}
		},
		{
			"name": "checkpoints_node",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "blank = the race's checkpoints",
			"node_reference": true,
			"accepted_node_types": ["Node3D"],
			"visible_if": {"mode": "last_checkpoint"}
		},
		{
			"name": "move_camera",
			"type": TYPE_BOOL,
			"default": true
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Instantly sets position to a target node or coordinates.\nUseful for respawning, portals, checkpoints.\nTarget Node mode finds the destination by name anywhere in the current scene.",
		"mode": "Target Node: teleport to another node's position\nCoordinates: teleport to specific X/Y/Z values\nVector Variable: teleport to a Vector3 variable\nScene Entry Point: when the scene starts, move to the node named by the Scene action's Entry Point. Trigger it with Always; it only moves once. If the scene was started without an entry point, the node stays where it was placed.\nLast Checkpoint: back to the last checkpoint this node passed (Checkpoint trigger), facing the way the course goes (a Vehicle Physics kart turns and stops; anything else turns its Facing Node). For falling off a track or a ledge.",
		"checkpoints_node": "Last Checkpoint: the node whose children are the checkpoints. Blank = the ones this node's Checkpoint trigger uses.",
		"x": "X coordinate (for Coordinates mode).",
		"y": "Y coordinate (for Coordinates mode).",
		"z": "Z coordinate (for Coordinates mode).",
		"copy_rotation": "If true, also copy the target node's rotation to this whole node.\nFor a player whose mesh is turned by Look At Input, leave this off and use Facing Node instead: turning the body changes which way the movement keys go.",
		"facing_node": "The mesh inside this node (the one Look At Input turns, e.g. Body). After teleporting it turns to face the way the target faces (the target's -Z, Godot's forward), so rotate the marker to point into the room. Only the mesh turns.",
		"forward_axis": "Which way the mesh faces. Use the same setting as the Look At Input action that turns it.",
		"move_camera": "Also move the current camera by the same distance, so a Smooth Follow camera doesn't fly across the level.\nCameras inside this node move with it anyway.\nTurn off for fixed cameras that should stay where they are.",
	}


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var target_node_name = str(properties.get("target_node_name", "Target")).strip_edges()
	var mode = properties.get("mode", "target_node")
	var vector_variable = _sanitize_identifier(str(properties.get("vector_variable", "")))
	var copy_rotation = properties.get("copy_rotation", false)
	var move_camera = bool(properties.get("move_camera", true))
	var facing_node := _gd_string(str(properties.get("facing_node", "")).strip_edges().trim_prefix("%"))
	# The editor stores the dropdown label as "-z_(godot_default)"; keep just the axis.
	var forward_axis := _gd_string(str(properties.get("forward_axis", "-z")).to_lower().replace(" ", "_").split("_")[0].strip_edges())
	if forward_axis.is_empty():
		forward_axis = "-z"

	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")

	# Instance name if set; otherwise unique per chain slot, so two unnamed
	# Teleport actions never share (and fight over) one cached target.
	var _export_label = _action_member_base("teleport", chain_name)

	var teleport_target_var = "_%s" % _export_label
	var member_vars: Array[String] = []
	var code_lines: Array[String] = []

	match mode:
		"target_node":
			member_vars.append("var %s: Node3D = null" % teleport_target_var)
			_append_find_node_helpers(member_vars)

			code_lines.append("# Teleport to target node")
			code_lines.append("var _node_name_%s = \"%s\"" % [chain_name, _gd_string(target_node_name)])
			code_lines.append("if _node_name_%s.is_empty():" % chain_name)
			code_lines.append("\tpush_warning(\"Teleport Actuator: No node name set\")")
			code_lines.append("\t" + teleport_target_var + " = null")
			code_lines.append("elif not is_instance_valid(" + teleport_target_var + ") or " + teleport_target_var + ".name != _node_name_%s:" % chain_name)
			code_lines.append("\t" + teleport_target_var + " = null  # cleared first so a failed lookup never keeps a stale target")
			code_lines.append("\tvar _found_node_%s = _lb_find_target(_node_name_%s)" % [chain_name, chain_name])
			code_lines.append("\tif _found_node_%s is Node3D:" % chain_name)
			code_lines.append("\t\t" + teleport_target_var + " = _found_node_%s" % chain_name)
			code_lines.append("\telif _found_node_%s:" % chain_name)
			code_lines.append("\t\tpush_warning(\"Teleport Actuator: node '\" + str(_node_name_%s) + \"' is not a Node3D\")" % chain_name)
			code_lines.append("if %s:" % teleport_target_var)
			if move_camera:
				code_lines.append("\tvar _teleport_from = global_position")
			code_lines.append("\tglobal_position = %s.global_position" % teleport_target_var)
			if copy_rotation:
				code_lines.append("\tglobal_rotation = %s.global_rotation" % teleport_target_var)
			if move_camera:
				_append_camera_follow_lines(code_lines, "\t")
			if not facing_node.is_empty():
				member_vars.append(RUNTIME_CONST)
				code_lines.append("\t# Turn the mesh to face the way the target faces")
				code_lines.append("\tLBWorld.face_like(self, %s, \"%s\", \"%s\")" % [teleport_target_var, facing_node, forward_axis])
			# Reset velocity to prevent carrying momentum through teleport
			_append_clear_velocity_lines(code_lines, "\t")
			code_lines.append("else:")
			code_lines.append("\tpush_warning(\"Teleport Actuator: No target node assigned to '%s'\")" % teleport_target_var)

		"coordinates":
			code_lines.append("# Teleport to coordinates")
			if move_camera:
				code_lines.append("var _teleport_from = global_position")
			code_lines.append("global_position = Vector3(%s, %s, %s)" % [_num("x"), _num("y"), _num("z")])
			if move_camera:
				_append_camera_follow_lines(code_lines, "")
			# Reset velocity
			_append_clear_velocity_lines(code_lines, "")

		"vector_variable":
			if vector_variable.is_empty():
				code_lines.append("push_warning(\"Teleport Actuator: Vector Variable mode requires a Vector3 variable name in this actuator.\")")
				return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}
			code_lines.append("# Teleport to a Vector3 variable")
			code_lines.append("var _teleport_value = null")
			code_lines.append("if \"%s\" in self:" % _gd_string(str(vector_variable)))
			code_lines.append("\t_teleport_value = get(\"%s\")" % _gd_string(str(vector_variable)))
			code_lines.append("else:")
			code_lines.append("\tvar _teleport_globals = get_node_or_null(\"/root/GlobalVars\")")
			code_lines.append("\tif _teleport_globals and \"%s\" in _teleport_globals:" % _gd_string(str(vector_variable)))
			code_lines.append("\t\t_teleport_value = _teleport_globals.get(\"%s\")" % _gd_string(str(vector_variable)))
			code_lines.append("if _teleport_value is Vector3:")
			if move_camera:
				code_lines.append("\tvar _teleport_from = global_position")
			code_lines.append("\tglobal_position = _teleport_value")
			if move_camera:
				_append_camera_follow_lines(code_lines, "\t")
			_append_clear_velocity_lines(code_lines, "\t")
			code_lines.append("else:")
			code_lines.append("\tpush_warning(\"Teleport Actuator: variable '%s' was not found or is not a Vector3\")" % _gd_string(str(vector_variable)))

		"scene_entry_point":
			member_vars.append(RUNTIME_CONST)
			code_lines.append("# Move to the entry point chosen by the Scene action that loaded this scene.")
			code_lines.append("# Only happens once; with no entry point this node stays where it was placed.")
			if facing_node.is_empty():
				code_lines.append("LBWorld.move_to_entry_point(self, %s, %s)" % [str(bool(copy_rotation)).to_lower(), str(move_camera).to_lower()])
			else:
				code_lines.append("# %s turns to face the way the entry marker faces." % facing_node)
				code_lines.append("LBWorld.move_to_entry_point(self, %s, %s, \"%s\", \"%s\")" % [str(bool(copy_rotation)).to_lower(), str(move_camera).to_lower(), facing_node, forward_axis])

		"last_checkpoint":
			member_vars.append(CHECKPOINTS_CONST)
			code_lines.append("# Back to the last checkpoint passed, facing along the track")
			if move_camera:
				code_lines.append("var _teleport_from = global_position")
			code_lines.append("if LBCheckpoints.respawn(self, \"%s\", \"%s\", \"%s\"):" % [_gd_string(str(properties.get("checkpoints_node", "")).strip_edges().trim_prefix("%")), facing_node, forward_axis])
			if move_camera:
				_append_camera_follow_lines(code_lines, "\t")
			_append_clear_velocity_lines(code_lines, "\t")

		_:
			code_lines.append("pass  # Unknown teleport mode")

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars
	}


## Shift the current camera by the distance just teleported, unless the camera is
## inside this node (then it already moved). Expects _teleport_from in scope.
func _append_camera_follow_lines(code_lines: Array[String], indent: String) -> void:
	code_lines.append(indent + "# Move the camera along so it doesn't fly across the level")
	code_lines.append(indent + "var _teleport_camera = get_viewport().get_camera_3d()")
	code_lines.append(indent + "if _teleport_camera and _teleport_camera != self and not is_ancestor_of(_teleport_camera):")
	code_lines.append(indent + "\t_teleport_camera.global_position += global_position - _teleport_from")
	code_lines.append(indent + "\t_teleport_camera.reset_physics_interpolation()")
	code_lines.append(indent + "reset_physics_interpolation()")


## Clear momentum after a teleport: CharacterBody velocity, or a RigidBody's
## linear and angular velocity. Also resets physics interpolation so the
## instant move is not drawn as a streak.
func _append_clear_velocity_lines(code_lines: Array[String], indent: String) -> void:
	code_lines.append(indent + "if 'velocity' in self:")
	code_lines.append(indent + "\tset('velocity', Vector3.ZERO)")
	code_lines.append(indent + "if 'linear_velocity' in self:")
	code_lines.append(indent + "\tset('linear_velocity', Vector3.ZERO)")
	code_lines.append(indent + "\tset('angular_velocity', Vector3.ZERO)")
	code_lines.append(indent + "reset_physics_interpolation()")
