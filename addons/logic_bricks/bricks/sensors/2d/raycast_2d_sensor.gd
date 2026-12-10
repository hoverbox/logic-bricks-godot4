@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Raycast Sensor - Detects objects along a ray from this node
## Type the RayCast2D node name
## Supports group filtering — only detect objects in specific groups
## The RayCast2D's direction and length are configured in the inspector


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Raycast Hit"


func _initialize_properties() -> void:
	properties = {
		"raycast_node_name": "RayCast2D",
		"detect_mode": "any",       # any, group, nothing
		"group_filter": "",         # Comma-separated groups (group mode)
		"invert": false,            # Optional final invert
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "raycast_node_name", "required": true, "required_label": "a RayCast2D node name",
			"type": TYPE_STRING,
			"default": "RayCast2D",
			"placeholder": "RayCast2D node name"
		},
		{
			"name": "detect_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Any,Group,Nothing",
			"default": "any"
		},
		{
			"name": "group_filter", "required": true, "required_label": "a group name", "required_if": {"detect_mode": "group"}, "group_picker": true, "group_picker_if": {"detect_mode": "group"}, "group_picker_multi": true,
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "invert",
			"type": TYPE_BOOL,
			"default": false
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Detects along a RayCast2D. This can be used for objects, groups, walls, ground, or ledges.\nThe RayCast2D's direction, length, and collision mask are set on the RayCast2D node itself.",
		"detect_mode": "Any: active when the ray hits anything on its collision mask. Use this for walls, ground, obstacles, etc.\nGroup: active when the ray hits an object in the specified group(s).\nNothing: active when the ray hits nothing. Use this for ledge / cliff detection.",
		"group_filter": "Comma-separated list of group names to filter by.\nExample: 'enemy, obstacle'\nOnly used in Group mode.",
		"invert": "Optional final invert. Usually leave this off now that Nothing mode exists.",
	}


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var raycast_node_name = str(properties.get("raycast_node_name", "RayCast2D")).strip_edges()
	var detect_mode = properties.get("detect_mode", "any")
	var group_filter = properties.get("group_filter", "")
	var invert = properties.get("invert", false)

	if typeof(detect_mode) == TYPE_STRING:
		detect_mode = detect_mode.to_lower()

	# Parse groups
	var groups: Array[String] = []
	if typeof(group_filter) == TYPE_STRING and not group_filter.strip_edges().is_empty():
		for g in group_filter.split(","):
			var trimmed = g.strip_edges()
			if not trimmed.is_empty():
				groups.append(trimmed)

	var raycast_var = "_raycast_%s" % chain_name
	var member_vars: Array[String] = []
	var code_lines: Array[String] = []

	member_vars.append("var %s: RayCast2D = null" % raycast_var)
	_append_local_first_find_helper(member_vars)

	code_lines.append("# Raycast sensor")
	code_lines.append("var sensor_active = false")
	code_lines.append("var _node_name_%s = \"%s\"" % [chain_name, _gd_string(raycast_node_name)])
	code_lines.append("if _node_name_%s.is_empty():" % chain_name)
	code_lines.append("\tpush_warning(\"Raycast Sensor: No node name set\")")
	code_lines.append("\t" + raycast_var + " = null")
	code_lines.append("elif not is_instance_valid(" + raycast_var + ") or " + raycast_var + ".name != _node_name_%s.get_file().trim_prefix(\"%%\"):" % chain_name)
	code_lines.append("\tvar _found_node_%s = _lb_find_target(_node_name_%s)" % [chain_name, chain_name])
	code_lines.append("\tif _found_node_%s is RayCast2D:" % chain_name)
	code_lines.append("\t\t" + raycast_var + " = _found_node_%s" % chain_name)
	code_lines.append("\telif _found_node_%s:" % chain_name)
	code_lines.append("\t\tpush_warning(\"Raycast Sensor: node '\" + str(_node_name_%s) + \"' is not a RayCast2D\")" % chain_name)
	code_lines.append("if %s:" % raycast_var)
	code_lines.append("\t%s.force_raycast_update()" % raycast_var)

	match detect_mode:
		"nothing":
			code_lines.append("\tsensor_active = not %s.is_colliding()" % raycast_var)

		"group":
			if groups.size() > 0:
				code_lines.append("\tif %s.is_colliding():" % raycast_var)
				code_lines.append("\t\tvar _ray_collider = %s.get_collider()" % raycast_var)

				var group_checks: Array[String] = []
				for g in groups:
					group_checks.append("_ray_collider.is_in_group(\"%s\")" % _gd_string(str(g)))
				var condition = " or ".join(group_checks)

				code_lines.append("\t\tsensor_active = %s" % condition)
				code_lines.append("\telse:")
				code_lines.append("\t\tsensor_active = false")
			else:
				# Group mode with no groups specified — always false
				code_lines.append("\tsensor_active = false")

		_:  # "any"
			code_lines.append("\tsensor_active = %s.is_colliding()" % raycast_var)

	if invert:
		code_lines.append("\tsensor_active = not sensor_active")

	code_lines.append("else:")
	code_lines.append("\tsensor_active = false")
	code_lines.append("\tpush_warning(\"Raycast Sensor: No RayCast2D assigned to '%s'\")" % raycast_var)

	return {
		"sensor_code": "\n".join(code_lines),
		"member_vars": member_vars
	}


func get_brick_info() -> Dictionary:
	return {"class":"Raycast2DSensor","name":"Raycast Hit 2D","type":"sensor","category":"","domain":"2d","menu_order":90}
