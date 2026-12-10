@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Progress Bar Actuator - Control a Range node found by name anywhere in the scene

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Progress Bar"

func _initialize_properties() -> void:
	properties = {
		"target_node_name": "ProgressBar",
		"node_name_source": "literal",
		"export_node_name": false,
		"set_value": true,
		"value": "100.0",
		"set_min": false,
		"min_value": "0.0",
		"set_max": false,
		"max_value": "100.0",
		"transition": false,
		"transition_speed": "5.0",
		"store_value": false,
		"store_as": "",
	}

func get_property_definitions() -> Array:
	return [
		{"name": "target_node_name", "required": true, "required_label": "a ProgressBar node or String variable name", "type": TYPE_STRING, "default": "ProgressBar"},
		{"name": "node_name_source", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Literal Node Name,String Variable", "default": "literal"},
		{"name": "export_node_name", "type": TYPE_BOOL, "default": false},
		{"name": "set_value", "type": TYPE_BOOL, "default": true},
		{"name": "value", "type": TYPE_STRING, "default": "100.0"},
		{"name": "set_min", "type": TYPE_BOOL, "default": false},
		{"name": "min_value", "type": TYPE_STRING, "default": "0.0"},
		{"name": "set_max", "type": TYPE_BOOL, "default": false},
		{"name": "max_value", "type": TYPE_STRING, "default": "100.0"},
		{"name": "transition", "type": TYPE_BOOL, "default": false},
		{"name": "transition_speed", "type": TYPE_STRING, "default": "5.0"},
		{"name": "store_value", "type": TYPE_BOOL, "default": false},
		{"name": "store_as", "required": true, "required_label": "a variable to store the value in", "required_if": {"store_value": true}, "type": TYPE_STRING, "default": "", "variable_picker": true, "visible_if": {"store_value": true}},
	]

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Sets the value, min, or max of a ProgressBar, HSlider, VSlider, or any Range node found by name anywhere in the current scene tree, and can store its current value in a variable.",
		"target_node_name": "Literal Node Name: use self for this node, or type the Range node name (ProgressBar, Slider...).\nString Variable: type the name of a String variable that stores the node name.",
		"node_name_source": "Literal Node Name: use Target Node Name directly.\nString Variable: treat Target Node Name as a variable name and read that String at runtime.",
		"export_node_name": "Literal mode only. Adds an @export String to the generated script so the node name can be edited in the Inspector without exposing a node reference.",
		"set_value": "Enable to set the current value.",
		"value": "The value to set. Accepts a number or variable name.",
		"set_min": "Enable to set the minimum value.",
		"min_value": "Minimum value. Accepts a number or variable name.",
		"set_max": "Enable to set the maximum value.",
		"max_value": "Maximum value. Accepts a number or variable name.",
		"transition": "Smoothly lerp the value to the target each frame. Only applies to value, not min/max.",
		"transition_speed": "Lerp speed. Higher = faster. Accepts a number or variable.",
		"store_value": "Enable to read the bar's current value into a variable every time this action runs (after any Set Value / Min / Max above). Turn the Set options off to only read the bar.",
		"store_as": "Variable that receives the bar's current value (a float). Created on this script if it doesn't exist; a global variable not used in this script is written straight to GlobalVars.",
	}

## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var set_value = properties.get("set_value", true)
	var set_min = properties.get("set_min", false)
	var set_max = properties.get("set_max", false)
	var transition = properties.get("transition", false)
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"value":
					shown[child] = set_value
				"min_value":
					shown[child] = set_min
				"max_value":
					shown[child] = set_max
				"transition_speed":
					shown[child] = transition and set_value
				"store_as":
					shown[child] = bool(properties.get("store_value", false))
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var target_node_name = str(properties.get("target_node_name", "ProgressBar")).strip_edges()
	var node_name_source = str(properties.get("node_name_source", "literal")).to_lower().replace(" ", "_")
	var export_node_name = properties.get("export_node_name", false)
	var set_value = properties.get("set_value", true)
	var value = _expr(properties.get("value", "100.0"))
	var set_min = properties.get("set_min", false)
	var min_value = _expr(properties.get("min_value", "0.0"))
	var set_max = properties.get("set_max", false)
	var max_value = _expr(properties.get("max_value", "100.0"))
	var transition = properties.get("transition", false)
	var speed = _expr(properties.get("transition_speed", "5.0"))
	var store_value := bool(properties.get("store_value", false))
	var store_as := str(properties.get("store_as", "")).strip_edges()
	if store_value:
		var store_problem := _destination_identifier_problem(store_as)
		if not store_problem.is_empty():
			return {"actuator_code": "push_warning(\"Progress Bar: Store As %s.\")" % _gd_string(store_problem)}

	var label = _unique_label(chain_name)
	var bar_var = "_%s" % label
	var node_name_var = "_%s_node_name" % label
	var member_vars: Array[String] = []
	var code_lines: Array[String] = []
	member_vars.append("var %s: Range = null" % bar_var)
	# Store As can name a global: if this script doesn't tick it "Use in this
	# script", write to GlobalVars instead of shadowing it with a local copy.
	var store_line := ""
	if store_value:
		var store_in_globals := _is_project_global_variable(store_as) and not _node_has_logic_variable(node, store_as)
		if store_in_globals:
			store_line = "get_node(\"/root/GlobalVars\").set(\"%s\", %s.value)" % [_gd_string(store_as), bar_var]
		else:
			store_line = "%s = %s.value" % [store_as, bar_var]
			if not _node_has_logic_variable(node, store_as):
				member_vars.append("var %s: float = 0.0" % store_as)
	if export_node_name and node_name_source != "string_variable":
		member_vars.append("@export var %s: String = \"%s\"" % [node_name_var, _gd_string(target_node_name)])
	_append_local_first_find_helper(member_vars)

	var name_expr = "\"%s\"" % _gd_string(target_node_name)
	if node_name_source == "string_variable" and not target_node_name.is_empty():
		name_expr = "str(%s)" % target_node_name
	elif export_node_name and node_name_source != "string_variable":
		name_expr = node_name_var

	code_lines.append("# Progress Bar Actuator")
	code_lines.append("var _target_name_%s = %s" % [label, name_expr])
	code_lines.append("if not is_instance_valid(%s) or %s.name != _target_name_%s:" % [bar_var, bar_var, label])
	code_lines.append("\t%s = null  # cleared first so a failed lookup never keeps a stale target" % bar_var)
	code_lines.append("\tvar _found_%s = self if str(_target_name_%s).strip_edges().to_lower() == \"self\" else _lb_find_target(_target_name_%s)" % [label, label, label])
	code_lines.append("\tif _found_%s is Range:" % label)
	code_lines.append("\t\t%s = _found_%s" % [bar_var, label])
	code_lines.append("\telse:")
	code_lines.append("\t\t%s = null" % bar_var)
	code_lines.append("if %s:" % bar_var)
	if set_min and set_max:
		# Both bounds: order them (min <= max) and widen first so Range never
		# clamps one new bound against the other's old value.
		code_lines.append("\tvar _bar_lo_%s = minf(float(%s), float(%s))" % [label, min_value, max_value])
		code_lines.append("\tvar _bar_hi_%s = maxf(float(%s), float(%s))" % [label, min_value, max_value])
		code_lines.append("\t%s.max_value = maxf(%s.max_value, _bar_hi_%s)" % [bar_var, bar_var, label])
		code_lines.append("\t%s.min_value = _bar_lo_%s" % [bar_var, label])
		code_lines.append("\t%s.max_value = _bar_hi_%s" % [bar_var, label])
	elif set_min:
		code_lines.append("\t%s.min_value = %s" % [bar_var, min_value])
	elif set_max:
		code_lines.append("\t%s.max_value = %s" % [bar_var, max_value])
	if set_value:
		if transition:
			code_lines.append("\t%s.value = lerpf(%s.value, %s, clampf(%s * _delta, 0.0, 1.0))" % [bar_var, bar_var, value, speed])
		else:
			code_lines.append("\t%s.value = %s" % [bar_var, value])
	if store_value:
		code_lines.append("\t" + store_line)
	if not set_value and not set_min and not set_max and not store_value:
		code_lines.append("\tpass  # Progress Bar: Set Value, Set Min, Set Max and Store Value are all off")
	code_lines.append("else:")
	code_lines.append("\tpush_warning(\"Progress Bar Actuator: could not find Range node named '\" + str(_target_name_%s) + \"'\")" % label)
	return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}


