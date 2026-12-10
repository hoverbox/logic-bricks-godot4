@tool
extends RefCounted

## Shared code for the Inventory sensor and actuator.
## The inventory itself is handled at runtime by runtime/inventory.gd.

const RUNTIME_CONST := "const LBInventory = preload(\"res://addons/logic_bricks/runtime/inventory.gd\")"
const DEFAULT_ITEM_LIST := "res://item_list.tres"
const GLOBAL_VARS_SETTING := "logic_bricks/global_vars"


## The grid name as typed, without a leading % (UI Builder shows names as %Name).
static func clean_node_name(value) -> String:
	var text := str(value).strip_edges()
	while text.begins_with("%"):
		text = text.substr(1)
	return text


## Emits code that finds the grid and stores it in grid_var (null if missing).
## Needs the brick's _lb_find_target helper (_append_find_node_helpers) in member_vars.
static func append_grid_lookup(code_lines: Array[String], grid_var: String, grid_name: String) -> void:
	if grid_name.is_empty() or grid_name.to_lower() == "self":
		code_lines.append("var %s = self" % grid_var)
	else:
		code_lines.append("var %s = _lb_find_target(\"%s\")" % [grid_var, grid_name.c_escape()])


## Warnings for the inventory variable field, shown after Apply Code.
static func inventory_variable_warnings(node: Node, variable_name: String) -> Array[String]:
	var warnings: Array[String] = []
	if variable_name.is_empty():
		warnings.append("Choose the Array variable that holds the inventory (for example a global variable named inventory).")
		return warnings
	if not variable_name.is_valid_identifier():
		warnings.append("'%s' isn't a valid variable name." % variable_name)
		return warnings
	var found_type := _variable_type(node, variable_name)
	if found_type.is_empty():
		warnings.append("This node has no variable named '%s'. Add an Array variable with that name (or tick it in Global Variables)." % variable_name)
	elif found_type != "Array":
		warnings.append("The inventory variable '%s' is a %s; it must be an Array." % [variable_name, found_type])
	return warnings


## The type of a local variable, or of a global variable this node uses ("" if neither).
static func _variable_type(node: Node, variable_name: String) -> String:
	if node == null:
		return ""
	var local = node.get_meta("logic_bricks_variables", [])
	if local is Array:
		for entry in local:
			if entry is Dictionary and str(entry.get("name", "")).strip_edges() == variable_name and not bool(entry.get("global", false)):
				return str(entry.get("type", ""))
	var usage = node.get_meta("logic_bricks_global_usage", {})
	var globals = ProjectSettings.get_setting(GLOBAL_VARS_SETTING, [])
	if usage is Dictionary and globals is Array:
		for entry in globals:
			if entry is Dictionary and str(entry.get("name", "")).strip_edges() == variable_name and bool(usage.get(str(entry.get("id", "")), false)):
				return str(entry.get("type", ""))
	return ""
