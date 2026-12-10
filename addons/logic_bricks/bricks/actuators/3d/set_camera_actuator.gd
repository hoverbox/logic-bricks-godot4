@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Set Camera Actuator
## Makes the assigned Camera3D the active camera for the current viewport.
## Type your Camera3D node name.


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Set Camera"


func _initialize_properties() -> void:
	properties = {
		"camera_node_name": "Camera3D",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "camera_node_name", "required": true, "required_label": "a Camera3D node name",
			"type": TYPE_STRING,
			"default": "Camera3D",
			"placeholder": "Camera3D node name",
			"node_reference": true,
			"accepted_node_types": ["Camera3D"],
			"node_picker_scope": "scene"
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Makes a Camera3D anywhere in the edited scene active.\nUse the dropdown to choose the camera. A one-shot sensor is usually best so make_current() is not called every frame.",
		"camera_node_name": "Camera3D to activate. The dropdown searches the full edited scene, not only children of this node.",
	}


func generate_code(node: Node, chain_name: String) -> Dictionary:
	# instance_name IS the variable name — falls back to "set_camera" when unnamed.
	var camera_node_name = str(properties.get("camera_node_name", "Camera3D")).strip_edges()
	var camera_var = _action_member_base("set_camera", chain_name)
	var member_vars: Array[String] = []
	var code_lines: Array[String] = []

	member_vars.append("var %s: Camera3D = null" % camera_var)
	_append_find_node_helpers(member_vars)

	code_lines.append("# Set camera as active")
	code_lines.append("var _node_name_%s = \"%s\"" % [chain_name, _gd_string(camera_node_name)])
	code_lines.append("if _node_name_%s.is_empty():" % chain_name)
	code_lines.append("\tpush_warning(\"Set Camera Actuator: No node name set\")")
	code_lines.append("\t" + camera_var + " = null")
	code_lines.append("elif not is_instance_valid(" + camera_var + ") or " + camera_var + ".name != _node_name_%s:" % chain_name)
	code_lines.append("\t" + camera_var + " = null  # cleared first so a failed lookup never keeps a stale target")
	code_lines.append("\tvar _found_node_%s = _lb_find_target(_node_name_%s)" % [chain_name, chain_name])
	code_lines.append("\tif _found_node_%s is Camera3D:" % chain_name)
	code_lines.append("\t\t" + camera_var + " = _found_node_%s" % chain_name)
	code_lines.append("\telif _found_node_%s:" % chain_name)
	code_lines.append("\t\tpush_warning(\"Set Camera Actuator: node '\" + str(_node_name_%s) + \"' is not a Camera3D\")" % chain_name)
	code_lines.append("if %s:" % camera_var)
	code_lines.append("\t%s.make_current()" % camera_var)
	code_lines.append("else:")
	code_lines.append("\tpush_warning(\"Set Camera Actuator: No Camera3D assigned to '%s' — drag one into the inspector\")" % camera_var)

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars
	}


