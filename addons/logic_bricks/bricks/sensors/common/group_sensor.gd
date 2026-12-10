@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Group Trigger - Is this node (or another one) in a group? Did it just join
## or leave it? How many nodes are in the group?
## The partner of the Group action. Made for RTS selection ("am I selected?",
## "how many units are selected?"), but works with any group: teams, "burning",
## "carrying_flag"...


func get_brick_info() -> Dictionary:
	return {
		"class": "GroupSensor",
		"name": "Group",
		"type": "sensor",
		"domain": "common",
		"description": "Is a node in a group, did it just join or leave, or how many nodes are in a group.",
		"menu_order": 250,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Group"


func _initialize_properties() -> void:
	properties = {
		"check": "in_group",        # in_group, not_in_group, just_joined, just_left, count
		"target_node": "",          # blank = self
		"group_name": "",
		"evaluation_type": "greater_than",  # count: equal, not_equal, greater_than, less_than, greater_or_equal, less_or_equal
		"value": "0",
		"store_count_in": "",       # optional int variable
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "check",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "In Group:in_group,Not In Group:not_in_group,Just Joined:just_joined,Just Left:just_left,Count:count",
			"default": "in_group",
		},
		{
			"name": "target_node",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "Blank = Self",
			"node_reference": true,
			"node_picker_scope": "scene",
			"visible_if": {"check": ["in_group", "not_in_group", "just_joined", "just_left"]},
		},
		{
			"name": "group_name",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "e.g. selected",
			"group_picker": true,
			"required": true,
			"required_label": "a group name",
		},
		{
			"name": "evaluation_type",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Equal,Not Equal,Greater Than,Less Than,Greater or Equal,Less or Equal",
			"default": "greater_than",
			"visible_if": {"check": "count"},
		},
		{
			"name": "value",
			"type": TYPE_STRING,
			"default": "0",
			"placeholder": "a number or variable",
			"visible_if": {"check": "count"},
		},
		{
			"name": "store_count_in",
			"type": TYPE_STRING,
			"default": "",
			"variable_picker": true,
			"variable_types": ["int"],
			"placeholder": "optional int variable",
			"visible_if": {"check": "count"},
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Checks group membership. The partner of the Group action.\nRTS: Group (In Group: selected) -> Highlight (While Active) outlines selected units.\nGroup (Count: selected, Greater Than 0) -> show the command panel.",
		"check": "In Group: every frame while the node is in the group.\nNot In Group: every frame while it isn't.\nJust Joined: once, the frame the node is added to the group.\nJust Left: once, the frame it is removed.\nCount: compares how many nodes are in the group.",
		"target_node": "The node to check. Blank = this node.",
		"group_name": "The group to check, e.g. selected, units, enemies.",
		"evaluation_type": "How to compare the number of nodes in the group with Value.",
		"value": "The number to compare with. Accepts numbers, variables, or math.",
		"store_count_in": "Optional int variable that gets the number of nodes in the group every frame (e.g. to show \"3 selected\" in a Label).",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var check := str(properties.get("check", "in_group")).to_lower().replace(" ", "_")
	var group := _gd_string(str(properties.get("group_name", "")).strip_edges())
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = []
	var code_lines: Array[String] = ["# Group trigger", "var sensor_active = false"]
	if group.is_empty():
		code_lines.append("push_warning(\"Group trigger: no group name set\")")
		return {"sensor_code": "\n".join(code_lines)}

	if check == "count":
		var op := ">"
		match str(properties.get("evaluation_type", "greater_than")).to_lower().replace(" ", "_"):
			"equal": op = "=="
			"not_equal": op = "!="
			"less_than": op = "<"
			"greater_or_equal": op = ">="
			"less_or_equal": op = "<="
		code_lines.append("var _group_count: int = get_tree().get_nodes_in_group(\"%s\").size()" % group)
		code_lines.append("sensor_active = _group_count %s %s" % [op, _int_num("value", 0)])
		var store := str(properties.get("store_count_in", "")).strip_edges()
		if not store.is_empty():
			var problem := _destination_identifier_problem(store)
			if problem.is_empty():
				code_lines.append("%s = _group_count" % store)
			else:
				code_lines.append("push_warning(\"Group trigger: Store Count In %s\")" % _gd_string(problem))
		return {"sensor_code": "\n".join(code_lines)}

	# The node to check: self, or a named node (looked up once, again if it goes away).
	var target := str(properties.get("target_node", "")).strip_edges()
	if target.is_empty() or target.to_lower() == "self":
		code_lines.append("var _group_target: Node = self")
	else:
		var target_var := "_lb_group_target_%s" % label
		member_vars.append("var %s: Node = null" % target_var)
		code_lines.append("%s = _lb_find_target(\"%s\")" % [target_var, _gd_string(target)])
		code_lines.append("var _group_target: Node = %s" % target_var)
	code_lines.append("var _in_group: bool = is_instance_valid(_group_target) and _group_target.is_in_group(\"%s\")" % group)

	match check:
		"not_in_group":
			code_lines.append("sensor_active = not _in_group")
		"just_joined", "just_left":
			# -1 = not looked yet: the first look only remembers, so a node that
			# starts in the group (or a state change) doesn't fire.
			var was_var := "_lb_group_was_%s" % label
			member_vars.append("var %s: int = -1" % was_var)
			if check == "just_joined":
				code_lines.append("sensor_active = %s == 0 and _in_group" % was_var)
			else:
				code_lines.append("sensor_active = %s == 1 and not _in_group" % was_var)
			code_lines.append("%s = 1 if _in_group else 0" % was_var)
		_:
			code_lines.append("sensor_active = _in_group")

	var result := {"sensor_code": "\n".join(code_lines)}
	if not member_vars.is_empty():
		result["member_vars"] = member_vars
	return result
