@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Variable Sensor - Check variable values
## Compares a logic brick variable against a value
## Works with local, exported, and global variables
## Automatically checks GlobalVars autoload if variable isn't found locally


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Compare Variable"


func _initialize_properties() -> void:
	properties = {
		"variable_name": "",           # Name of the variable to check
		"evaluation_type": "equal",    # How to compare
		"value": "",                   # Value to compare against
		"min_value": "",               # Minimum value for interval mode
		"max_value": "",               # Maximum value for interval mode
		"item_type": "String",          # Array item comparison type
		"just_became_true": false       # Fire one frame when the comparison turns true
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "variable_name",
			"required": true,
			"required_label": "a variable name",
			"type": TYPE_STRING,
			"variable_picker": true,
			"default": ""
		},
		{
			"name": "evaluation_type",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Equal,Not Equal,Interval,Changed,Greater Than,Less Than,Greater or Equal,Less or Equal",
			"default": "equal"
		},
		{
			"name": "value", "required": true, "required_label": "a comparison value", "required_if": {"evaluation_type": ["equal", "not_equal", "greater_than", "less_than", "greater_or_equal", "less_or_equal"]},
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "min_value", "required": true, "required_label": "a minimum value", "required_if": {"evaluation_type": "interval"},
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "max_value", "required": true, "required_label": "a maximum value", "required_if": {"evaluation_type": "interval"},
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "item_type",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "bool,int,float,String,Vector2,Vector3",
			"default": "String"
		},
		{
			"name": "just_became_true",
			"type": TYPE_BOOL,
			"default": false
		}
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Compares a variable's value.\nWorks with local, exported, and global variables.\nAutomatically checks GlobalVars if not found locally.",
		"variable_name": "Name of the variable to check.\nType a name or choose an existing local/global variable from the dropdown.",
		"evaluation_type": "How to compare the variable.",
		"value": "Value to compare against.\nAccepts numbers, booleans, text, or variable names.\nA plain word uses the variable with that name if one exists, otherwise the word as text.\nPut text in quotes (\"idle\") to always compare as text.",
		"min_value": "Minimum value (for Interval mode).",
		"max_value": "Maximum value (for Interval mode).",
		"just_became_true": "Off: fires every frame while the comparison is true.\nOn: fires only on the frame it becomes true (health drops to 0, score reaches 100). It can fire again after it was false.\nUse it for things that should happen once, such as dropping loot or playing a sound.",
	}


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var eval_type = properties.get("evaluation_type", "equal")
	# Normalize to lowercase
	if typeof(eval_type) == TYPE_STRING:
		eval_type = eval_type.to_lower().replace(" ", "_")

	# Show/hide fields based on evaluation type
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"value":
					shown[child] = (eval_type in ["equal", "not_equal", "greater_than", "less_than", "greater_or_equal", "less_or_equal", "contains", "does_not_contain", "size_equals", "size_greater_than", "size_less_than"])
				"min_value", "max_value":
					shown[child] = (eval_type == "interval")
				"item_type":
					shown[child] = (eval_type in ["contains", "does_not_contain"])
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var var_name = properties.get("variable_name", "")
	var eval_type = properties.get("evaluation_type", "equal")
	var value = properties.get("value", "")
	var min_val = properties.get("min_value", "")
	var max_val = properties.get("max_value", "")
	var item_type = str(properties.get("item_type", "String"))

	# Normalize evaluation type
	if typeof(eval_type) == TYPE_STRING:
		eval_type = eval_type.to_lower().replace(" ", "_")

	if var_name.is_empty():
		return {"sensor_code": "var sensor_active = false\npush_warning(\"Compare Variable: No variable name set — open the brick and enter a variable name\")"}

	# Sanitize variable name
	var sanitized_name = var_name.strip_edges().replace(" ", "_")
	var regex = RegEx.new()
	regex.compile("[^a-zA-Z0-9_]")
	sanitized_name = regex.sub(sanitized_name, "", true)

	var code_lines: Array[String] = []
	var member_vars: Array[String] = []

	# Generate a helper to get the variable value
	# Checks local first (covers both local vars and global proxies), then GlobalVars fallback
	var val_expr = "_vs_%s" % sanitized_name
	code_lines.append("# Get variable '%s' (local or global)" % _gd_string(str(sanitized_name)))
	code_lines.append("var %s" % val_expr)
	code_lines.append("if \"%s\" in self:" % _gd_string(str(sanitized_name)))
	code_lines.append("\t%s = self.get(\"%s\")" % [val_expr, _gd_string(str(sanitized_name))])
	code_lines.append("elif Engine.has_singleton(\"GlobalVars\") or get_node_or_null(\"/root/GlobalVars\"):")
	code_lines.append("\tvar _gv = get_node_or_null(\"/root/GlobalVars\")")
	code_lines.append("\tif _gv and \"%s\" in _gv:" % _gd_string(str(sanitized_name)))
	code_lines.append("\t\t%s = _gv.get(\"%s\")" % [val_expr, _gd_string(str(sanitized_name))])
	code_lines.append("\telse:")
	code_lines.append("\t\t%s = null" % val_expr)
	code_lines.append("else:")
	code_lines.append("\t%s = null" % val_expr)

	match eval_type:
		"equal":
			if value.is_empty():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: No comparison value set for '%s' — open the brick and enter a value\")" % _gd_string(str(sanitized_name)))
			else:
				var compare_value = _parse_value(value)
				code_lines.append("var sensor_active = (%s != null and %s == %s)" % [val_expr, val_expr, compare_value])

		"not_equal":
			if value.is_empty():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: No comparison value set for '%s' — open the brick and enter a value\")" % _gd_string(str(sanitized_name)))
			else:
				var compare_value = _parse_value(value)
				code_lines.append("var sensor_active = (%s != null and %s != %s)" % [val_expr, val_expr, compare_value])

		"greater_than", "greater":
			if value.is_empty():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: No comparison value set for '%s' — open the brick and enter a value\")" % _gd_string(str(sanitized_name)))
			else:
				var compare_value = _parse_value(value)
				code_lines.append("var sensor_active = (%s != null and %s > %s)" % [val_expr, val_expr, compare_value])

		"less_than", "less":
			if value.is_empty():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: No comparison value set for '%s' — open the brick and enter a value\")" % _gd_string(str(sanitized_name)))
			else:
				var compare_value = _parse_value(value)
				code_lines.append("var sensor_active = (%s != null and %s < %s)" % [val_expr, val_expr, compare_value])

		"greater_or_equal", "greater_equal":
			if value.is_empty():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: No comparison value set for '%s' — open the brick and enter a value\")" % _gd_string(str(sanitized_name)))
			else:
				var compare_value = _parse_value(value)
				code_lines.append("var sensor_active = (%s != null and %s >= %s)" % [val_expr, val_expr, compare_value])

		"less_or_equal", "less_equal":
			if value.is_empty():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: No comparison value set for '%s' — open the brick and enter a value\")" % _gd_string(str(sanitized_name)))
			else:
				var compare_value = _parse_value(value)
				code_lines.append("var sensor_active = (%s != null and %s <= %s)" % [val_expr, val_expr, compare_value])

		"interval":
			if min_val.is_empty() or max_val.is_empty():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: Min/Max values not set for '%s' — open the brick and set interval values\")" % _gd_string(str(sanitized_name)))
			else:
				var min_compare = _parse_value(min_val)
				var max_compare = _parse_value(max_val)
				code_lines.append("var sensor_active = (%s != null and %s >= %s and %s <= %s)" % [val_expr, val_expr, min_compare, val_expr, max_compare])

		"contains", "does_not_contain":
			if value.is_empty():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: No array item value set for '%s'\")" % _gd_string(str(sanitized_name)))
			else:
				var compare_value = _parse_typed_value(value, item_type)
				var contains_expr = "(%s is Array and %s.has(%s))" % [val_expr, val_expr, compare_value]
				if eval_type == "does_not_contain":
					code_lines.append("var sensor_active = (%s is Array and not %s.has(%s))" % [val_expr, val_expr, compare_value])
				else:
					code_lines.append("var sensor_active = %s" % contains_expr)

		"is_empty":
			code_lines.append("var sensor_active = (%s is Array and %s.is_empty())" % [val_expr, val_expr])

		"is_not_empty":
			code_lines.append("var sensor_active = (%s is Array and not %s.is_empty())" % [val_expr, val_expr])

		"size_equals", "size_greater_than", "size_less_than":
			var size_value = value.strip_edges()
			if not size_value.is_valid_int():
				code_lines.append("var sensor_active = false")
				code_lines.append("push_warning(\"Compare Variable: Array size comparison requires an integer\")")
			else:
				var op = "==" if eval_type == "size_equals" else (">" if eval_type == "size_greater_than" else "<")
				code_lines.append("var sensor_active = (%s is Array and %s.size() %s %s)" % [val_expr, val_expr, op, size_value])

		"changed":
			var prev_var_name = "_prev_%s_%s" % [sanitized_name, chain_name]
			member_vars.append("var %s = null" % prev_var_name)
			code_lines.append("var _changed = (%s != %s)" % [prev_var_name, val_expr])
			code_lines.append("%s = %s.duplicate(true) if %s is Array else %s" % [prev_var_name, val_expr, val_expr, val_expr])
			code_lines.append("var sensor_active = _changed")

		_:
			code_lines.append("var sensor_active = false  # Unknown evaluation type")

	if bool(properties.get("just_became_true", false)) and eval_type != "changed":
		var was_var = "_vs_was_true_%s_%s" % [sanitized_name, _unique_label(chain_name)]
		member_vars.append("var %s: bool = false" % was_var)
		code_lines.append("# Just Became True: fire only on the frame the comparison turns true")
		code_lines.append("var _vs_now_true = sensor_active")
		code_lines.append("sensor_active = _vs_now_true and not %s" % was_var)
		code_lines.append("%s = _vs_now_true" % was_var)

	var result = {
		"sensor_code": "\n".join(code_lines)
	}

	if member_vars.size() > 0:
		result["member_vars"] = member_vars

	return result


func _parse_value(value_str: String) -> String:
	value_str = value_str.strip_edges()

	# Boolean
	if value_str.to_lower() == "true":
		return "true"
	if value_str.to_lower() == "false":
		return "false"

	# Number
	if value_str.is_valid_float():
		return value_str

	# Vector2/Vector3
	if value_str.begins_with("Vector2(") or value_str.begins_with("Vector3("):
		return value_str

	# Array literal / expression
	if value_str.begins_with("[") and value_str.ends_with("]"):
		return value_str

	# Explicit string literal: "idle" or 'idle' — compare against the text itself.
	if value_str.length() >= 2:
		var first := value_str.substr(0, 1)
		var last := value_str.substr(value_str.length() - 1, 1)
		if (first == "\"" and last == "\"") or (first == "'" and last == "'"):
			return "\"%s\"" % _gd_string(value_str.substr(1, value_str.length() - 2))

	# Bare word: use it as a variable reference when a local or global variable
	# with that name exists at runtime, otherwise compare against the plain text.
	# Resolved at runtime so an unknown word never becomes an undeclared identifier.
	if value_str.is_valid_identifier():
		var lit := "\"%s\"" % _gd_string(value_str)
		return "(get(%s) if %s in self else (get_node(\"/root/GlobalVars\").get(%s) if get_node_or_null(\"/root/GlobalVars\") != null and %s in get_node(\"/root/GlobalVars\") else %s))" % [lit, lit, lit, lit, lit]

	# Default: treat as string
	return "\"%s\"" % _gd_string(value_str)


func _parse_typed_value(value_str: String, type_name: String) -> String:
	# Literal values are written as literals; anything else (a variable name or
	# math such as "score * 2") is used as code, like every other number field.
	var text := value_str.strip_edges()
	var lower := text.to_lower()
	match type_name:
		"bool":
			if lower in ["true", "1", "yes", "on"]: return "true"
			if lower in ["false", "0", "no", "off", ""]: return "false"
			return "bool(%s)" % text
		"int":
			if text.is_empty(): return "0"
			if text.is_valid_int(): return str(text.to_int())
			if text.is_valid_float(): return str(int(text.to_float()))
			return "int(%s)" % text
		"float":
			if text.is_empty(): return "0.0"
			if text.is_valid_float(): return text
			return "float(%s)" % text
		"Vector2", "Vector3":
			if text.is_empty(): return type_name + ".ZERO"
			if text.begins_with(type_name + "("): return text
			# "1, 2, 3" -> Vector3(1, 2, 3)
			var parts := text.trim_prefix("(").trim_suffix(")").split(",")
			var want := 2 if type_name == "Vector2" else 3
			if parts.size() == want and Array(parts).all(func(p): return str(p).strip_edges().is_valid_float()):
				return "%s(%s)" % [type_name, ", ".join(PackedStringArray(Array(parts).map(func(p): return str(p).strip_edges())))]
			return text
		_: return '"%s"' % _gd_string(text)
