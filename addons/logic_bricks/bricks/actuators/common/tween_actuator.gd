@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Tween Actuator - Animate any property on self or a node found by name

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Tween"

func _initialize_properties() -> void:
	properties = {
		"target_mode": "self",
		"target_node_name": "",
		"node_name_source": "literal",
		"export_node_name": false,
		"property": "position:y",
		"target_value": "0.0",
		"duration": "0.5",
		"trans_type": "linear",
		"ease_type": "in_out",
		"loop": false,
	}

func get_property_definitions() -> Array:
	return [
		{"name": "target_mode", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Self,Node", "default": "self"},
		{"name": "target_node_name", "required": true, "required_label": "a target node name", "required_if": {"target_mode": "node"}, "type": TYPE_STRING, "default": ""},
		{"name": "node_name_source", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Literal Node Name,String Variable", "default": "literal"},
		{"name": "export_node_name", "type": TYPE_BOOL, "default": false},
		{"name": "property", "type": TYPE_STRING, "default": "position:y"},
		{"name": "target_value", "type": TYPE_STRING, "default": "0.0"},
		{"name": "duration", "type": TYPE_STRING, "default": "0.5"},
		{"name": "trans_type", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Linear,Sine,Quint,Quart,Quad,Expo,Elastic,Bounce,Back,Spring,Circular,Cubic", "default": "linear"},
		{"name": "ease_type", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "In,Out,In Out,Out In", "default": "in_out"},
		{"name": "loop", "type": TYPE_BOOL, "default": false},
	]

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Animates any property on self or on a node found by name anywhere in the current scene tree.",
		"target_mode": "Self: tween a property on this node.\nNode: find a node by name and tween a property on it.",
		"target_node_name": "Node mode only. Literal Node Name: type the target node name. String Variable: type the name of a String variable that stores the node name.",
		"node_name_source": "Literal Node Name: use Target Node Name directly.\nString Variable: treat Target Node Name as a variable name and read that String at runtime.",
		"export_node_name": "Literal mode only. Adds an @export String to the generated script so the node name can be edited in the Inspector without exposing a node reference.",
		"property": "Property path to animate. Examples: position:y, rotation_degrees:y, scale, light_energy.",
		"target_value": "End value. Accepts a number, Vector2(...), Vector3(...), Color(...), or variable.",
		"duration": "Animation duration in seconds. Accepts a number or variable.",
		"trans_type": "Easing curve shape.",
		"ease_type": "Which part of the curve to apply easing to.",
		"loop": "Repeat the tween indefinitely, jumping back to the starting value at the start of each loop.",
	}

func generate_code(node: Node, chain_name: String) -> Dictionary:
	var target_mode = properties.get("target_mode", "self")
	var target_node_name = str(properties.get("target_node_name", "")).strip_edges()
	var node_name_source = str(properties.get("node_name_source", "literal")).to_lower().replace(" ", "_")
	var export_node_name = properties.get("export_node_name", false)
	var property = properties.get("property", "position:y")
	var target_value = _expr(properties.get("target_value", "0.0"))
	var duration = _expr(properties.get("duration", "0.5"))
	var trans_type = properties.get("trans_type", "linear")
	var ease_type = properties.get("ease_type", "in_out")
	var loop = properties.get("loop", false)
	if typeof(target_mode) == TYPE_STRING:
		target_mode = target_mode.to_lower()
	if typeof(trans_type) == TYPE_STRING:
		trans_type = trans_type.to_lower().replace(" ", "_")
	if typeof(ease_type) == TYPE_STRING:
		ease_type = ease_type.to_lower().replace(" ", "_")

	var trans_const = _tween_trans_constant(trans_type)
	var ease_const = _tween_ease_constant(ease_type)
	var member_vars: Array[String] = []
	var code_lines: Array[String] = []
	var label = _unique_label(chain_name)
	var tween_var = "_tween_%s" % label

	if target_mode == "node":
		var node_var = "_%s" % label
		var node_name_var = "_%s_node_name" % label
		member_vars.append("var %s: Node = null" % node_var)
		if export_node_name and node_name_source != "string_variable":
			member_vars.append("@export var %s: String = \"%s\"" % [node_name_var, _gd_string(target_node_name)])
		_append_local_first_find_helper(member_vars)
		var name_expr = "\"%s\"" % _gd_string(target_node_name)
		if node_name_source == "string_variable" and not target_node_name.is_empty():
			name_expr = "str(%s)" % target_node_name
		elif export_node_name and node_name_source != "string_variable":
			name_expr = node_name_var
		code_lines.append("# Tween Actuator")
		code_lines.append("var _target_name_%s = %s" % [label, name_expr])
		code_lines.append("if not is_instance_valid(%s) or %s.name != _target_name_%s:" % [node_var, node_var, label])
		code_lines.append("\t%s = null  # cleared first so a failed lookup never keeps a stale target" % node_var)
		code_lines.append("\t%s = _lb_find_target(_target_name_%s)" % [node_var, label])
		code_lines.append("if %s:" % node_var)
		for tl in _tween_start_lines(node_var, tween_var, label, property, target_value, duration, loop, trans_const, ease_const):
			code_lines.append("\t" + tl)
		code_lines.append("else:")
		code_lines.append("\tpush_warning(\"Tween Actuator: could not find node named '\" + str(_target_name_%s) + \"'\")" % label)
	else:
		code_lines.append("# Tween Actuator")
		for tl in _tween_start_lines("self", tween_var, label, property, target_value, duration, loop, trans_const, ease_const):
			code_lines.append(tl)
	var result = {"actuator_code": "\n".join(code_lines)}
	if member_vars.size() > 0:
		result["member_vars"] = member_vars
	return result


## One running tween per target property. While this action's own tween is
## still running, a held trigger leaves it alone (no pile-up of tweens, and a
## looping tween is started once). A different Tween action on the same
## property replaces the running tween instead of fighting it. The handle is
## kept on the target node, so it survives logic state changes.
func _tween_start_lines(target_expr: String, tween_var: String, label: String, property, target_value: String, duration: String, loop, trans_const: String, ease_const: String) -> Array[String]:
	var key := "_lb_tween_" + _sanitize_identifier(str(property).replace(":", "_"))
	var lines: Array[String] = []
	# A property the target doesn't have (e.g. modulate:a on a 3D node) warns once
	# instead of logging Tween errors every frame.
	lines.append("if %s.get_indexed(NodePath(\"%s\")) == null:" % [target_expr, _gd_string(str(property))])
	lines.append("\tif not has_meta(\"_lb_tween_warned_%s\"):" % label)
	lines.append("\t\tset_meta(\"_lb_tween_warned_%s\", true)" % label)
	lines.append("\t\tpush_warning(\"Tween: '%%s' has no property '%s'\" %% %s.name)" % [_gd_string(str(property)), target_expr])
	lines.append("else:")
	var start_lines: Array[String] = []
	start_lines.append("var _tw_old_%s = %s.get_meta(\"%s\") if %s.has_meta(\"%s\") else null" % [label, target_expr, key, target_expr, key])
	start_lines.append("if _tw_old_%s is Tween and _tw_old_%s.is_valid() and _tw_old_%s.is_running() and str(%s.get_meta(\"%s_owner\", \"\")) == \"%s\":" % [label, label, label, target_expr, key, label])
	start_lines.append("\tpass  # this action's tween is still running")
	start_lines.append("else:")
	start_lines.append("\tif _tw_old_%s is Tween and _tw_old_%s.is_valid():" % [label, label])
	start_lines.append("\t\t_tw_old_%s.kill()" % label)
	start_lines.append("\tvar %s = create_tween()" % tween_var)
	if loop:
		start_lines.append("\t%s.set_loops()" % tween_var)
	start_lines.append("\t%s.set_trans(%s)" % [tween_var, trans_const])
	start_lines.append("\t%s.set_ease(%s)" % [tween_var, ease_const])
	if loop:
		# A looping tween_property re-reads its start value on every loop, and after the
		# first pass that is the target value, so later loops would not move. Pin the
		# start value captured now.
		start_lines.append("\tvar _tw_from_%s = %s.get_indexed(NodePath(\"%s\"))" % [label, target_expr, _gd_string(str(property))])
		start_lines.append("\t%s.tween_property(%s, \"%s\", %s, %s).from(_tw_from_%s)" % [tween_var, target_expr, _gd_string(str(property)), target_value, duration, label])
	else:
		start_lines.append("\t%s.tween_property(%s, \"%s\", %s, %s)" % [tween_var, target_expr, _gd_string(str(property)), target_value, duration])
	start_lines.append("\t%s.set_meta(\"%s\", %s)" % [target_expr, key, tween_var])
	start_lines.append("\t%s.set_meta(\"%s_owner\", \"%s\")" % [target_expr, key, label])
	for sl in start_lines:
		lines.append("\t" + sl)
	return lines
