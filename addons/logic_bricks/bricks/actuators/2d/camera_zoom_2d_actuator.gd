@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Camera Zoom 2D Actuator
## Sets or smoothly transitions a Camera2D zoom value.

func get_brick_info() -> Dictionary:
	return {"class":"CameraZoom2DActuator","name":"Camera Zoom","type":"actuator","category":"Camera","domain":"2d","menu_order":310}

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Camera Zoom"

func _initialize_properties() -> void:
	properties = {
		"camera_node_name": "Camera2D",
		"zoom": "1.0",
		"transition": true,
		"transition_speed": "3.0",
	}

func get_property_definitions() -> Array:
	return [
		{"name":"camera_node_name", "required": true, "required_label": "a Camera2D node name","type":TYPE_STRING,"default":"Camera2D","placeholder":"Camera2D node name"},
		{"name":"zoom","type":TYPE_STRING,"default":"1.0"},
		{"name":"transition","type":TYPE_BOOL,"default":true},
		{"name":"transition_speed","type":TYPE_STRING,"default":"3.0"},
	]

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Changes Camera2D zoom. 1.0 = normal, 2.0 = zoomed in, 0.5 = zoomed out.",
		"zoom": "Target zoom multiplier. Accepts a number or variable.",
		"transition": "Smoothly lerp to the target zoom.",
		"transition_speed": "Lerp speed. Accepts a number or variable.",
	}

func generate_code(node: Node, chain_name: String) -> Dictionary:
	var camera_node_name = str(properties.get("camera_node_name", "Camera2D")).strip_edges()
	var zoom = _expr(properties.get("zoom", "1.0"))
	var transition = properties.get("transition", true)
	var speed = _expr(properties.get("transition_speed", "3.0"))
	var camera_var = _action_member_base("camera_zoom_2d", chain_name)
	var member_vars: Array[String] = []
	var code_lines: Array[String] = []
	member_vars.append("var %s: Camera2D = null" % camera_var)
	_append_find_node_helpers(member_vars)
	code_lines.append("var _node_name_%s = \"%s\"" % [chain_name, _gd_string(camera_node_name)])
	code_lines.append("if _node_name_%s.is_empty():" % chain_name)
	code_lines.append("\tpush_warning(\"Camera Zoom 2D Actuator: No node name set\")")
	code_lines.append("\t" + camera_var + " = null")
	code_lines.append("elif not is_instance_valid(" + camera_var + ") or " + camera_var + ".name != _node_name_%s:" % chain_name)
	code_lines.append("\t" + camera_var + " = null  # cleared first so a failed lookup never keeps a stale target")
	code_lines.append("\tvar _found_node_%s = _lb_find_target(_node_name_%s)" % [chain_name, chain_name])
	code_lines.append("\tif _found_node_%s is Camera2D:" % chain_name)
	code_lines.append("\t\t" + camera_var + " = _found_node_%s" % chain_name)
	code_lines.append("\telif _found_node_%s:" % chain_name)
	code_lines.append("\t\tpush_warning(\"Camera Zoom 2D Actuator: node '\" + str(_node_name_%s) + \"' is not a Camera2D\")" % chain_name)
	code_lines.append("# Camera Zoom 2D Actuator")
	code_lines.append("if %s:" % camera_var)
	if transition:
		code_lines.append("\t%s.zoom = %s.zoom.lerp(Vector2.ONE * maxf(0.01, float(%s)), clampf(%s * _delta, 0.0, 1.0))" % [camera_var, camera_var, zoom, speed])
	else:
		code_lines.append("\t%s.zoom = Vector2.ONE * maxf(0.01, float(%s))" % [camera_var, zoom])
	code_lines.append("else:")
	code_lines.append("\tpush_warning(\"Camera Zoom 2D Actuator: No Camera2D assigned to '%s'\")" % camera_var)
	return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}

