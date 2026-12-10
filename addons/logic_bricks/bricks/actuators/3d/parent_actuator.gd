@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Parent Actuator - Set or remove parent of this node
## Similar to UPBGE's Parent actuator

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Parent"


func _initialize_properties() -> void:
	properties = {
		"mode": "set_parent",       # set_parent, remove_parent
		"parent_target_mode": "node_name", # node_name, group
		"parent_node": "",          # Node name to search for as new parent
		"parent_group": "",         # Group to use as new parent
		"keep_transform": true,     # Keep global transform when reparenting
		# Carrying (pick up an apple, a pot, a box)
		"snap_to_parent": false,    # Set Parent: sit exactly on the parent (e.g. a HoldPoint)
		"hold_still": false,        # Set Parent: physics and collisions off while held
		"throw_x": "0.0",           # Remove Parent: throw velocity, relative to the
		"throw_y": "0.0",           # way the old parent faces (-Z is forward)
		"throw_z": "0.0",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Set Parent,Remove Parent",
			"default": "set_parent"
		},
		{
			"name": "parent_target_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Node Name,Group",
			"default": "node_name",
			"visible_if": {"mode": "set_parent"}
		},
		{
			"name": "parent_node", "required": true, "required_label": "a parent node", "required_if": {"mode": "set_parent", "parent_target_mode": "node_name"},
			"type": TYPE_STRING,
			"default": "",
			"visible_if": {"mode": "set_parent", "parent_target_mode": "node_name"},
			"node_reference": true,
			"accepted_node_types": ["Node"],
			"node_picker_scope": "scene"
		},
		{
			"name": "parent_group", "required": true, "required_label": "a parent group", "required_if": {"mode": "set_parent", "parent_target_mode": "group"},
			"type": TYPE_STRING,
			"default": "",
			"visible_if": {"mode": "set_parent", "parent_target_mode": "group"},
			"group_picker": true
		},
		{
			"name": "keep_transform",
			"type": TYPE_BOOL,
			"default": true
		},
		{"name": "snap_to_parent", "type": TYPE_BOOL, "default": false, "visible_if": {"mode": "set_parent"}},
		{"name": "hold_still", "type": TYPE_BOOL, "default": false, "visible_if": {"mode": "set_parent"}},
		{"name": "throw_x", "type": TYPE_STRING, "default": "0.0", "visible_if": {"mode": "remove_parent"}},
		{"name": "throw_y", "type": TYPE_STRING, "default": "0.0", "visible_if": {"mode": "remove_parent"}},
		{"name": "throw_z", "type": TYPE_STRING, "default": "0.0", "visible_if": {"mode": "remove_parent"}},
	]


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var mode = properties.get("mode", "set_parent")
	var target_mode = properties.get("parent_target_mode", "node_name")

	# Normalize modes
	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")
	if typeof(target_mode) == TYPE_STRING:
		target_mode = target_mode.to_lower().replace(" ", "_")

	# Only show the target field selected by Parent Target Mode.
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"parent_target_mode":
					shown[child] = (mode == "set_parent")
				"parent_node":
					shown[child] = (mode == "set_parent" and target_mode == "node_name")
				"parent_group":
					shown[child] = (mode == "set_parent" and target_mode == "group")
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var mode = properties.get("mode", "set_parent")
	var parent_target_mode = str(properties.get("parent_target_mode", "node_name")).to_lower().replace(" ", "_")
	var parent_node = str(properties.get("parent_node", "")).strip_edges()
	var parent_group = str(properties.get("parent_group", "")).strip_edges()
	var keep_transform = properties.get("keep_transform", true)

	# Normalize mode
	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")

	var code_lines: Array[String] = []

	match mode:
		"set_parent":
			var target_value = parent_group if parent_target_mode == "group" else parent_node
			if target_value.is_empty():
				code_lines.append("push_warning(\"Parent Actuator: No parent target specified\")")
			else:
				if parent_target_mode == "group":
					code_lines.append("# Use the first node in the selected parent group that can be a parent")
					code_lines.append("var _new_parent = null")
					code_lines.append("for _parent_candidate in get_tree().get_nodes_in_group(\"%s\"):" % parent_group.c_escape())
					code_lines.append("\tif _parent_candidate != self and not is_ancestor_of(_parent_candidate):")
					code_lines.append("\t\t_new_parent = _parent_candidate")
					code_lines.append("\t\tbreak")
				else:
					code_lines.append("# Find parent node: %s" % _gd_string(str(parent_node)))
					code_lines.append("var _new_parent = _lb_find_target(\"%s\")" % parent_node.c_escape())
				# reparent() keeps the global transform correctly for any parent type
				# (plain Node, scaled or zero-scale parents included).
				code_lines.append("if _new_parent == null:")
				code_lines.append("\tpush_warning(\"Parent Actuator: Parent target not found\")")
				code_lines.append("elif _new_parent == self or is_ancestor_of(_new_parent):")
				code_lines.append("\tpush_warning(\"Parent Actuator: a node cannot be parented to itself or to one of its own children\")")
				code_lines.append("elif _new_parent != get_parent():  # already the parent: nothing to do")
				code_lines.append("\treparent(_new_parent, %s)" % ("true" if keep_transform else "false"))
				if bool(properties.get("snap_to_parent", false)):
					code_lines.append("\t# Snap: sit exactly on the new parent, facing its way")
					code_lines.append("\tif self is Node3D:")
					code_lines.append("\t\tself.transform = Transform3D(Basis.from_scale(self.scale), Vector3.ZERO)")
				if bool(properties.get("hold_still", false)):
					code_lines.append("\t# Hold Still: physics and collisions off while held")
					code_lines.append("\tLBCarry.hold(self)")

		"remove_parent":
			# Reparent to the current scene (not SceneTree.root), so the node is
			# still freed by a normal scene change.
			code_lines.append("# Remove parent (reparent to the current scene root)")
			code_lines.append("var _scene_root = get_tree().current_scene")
			code_lines.append("if _scene_root == null or _scene_root == self:")
			code_lines.append("\tpush_warning(\"Parent Actuator: Node has no parent to remove\")")
			code_lines.append("elif get_parent() != _scene_root:")
			code_lines.append("\t# Throw direction follows the way the holder faces (-Z is forward)")
			code_lines.append("\tvar _holder = get_parent()")
			code_lines.append("\tvar _throw_basis = _holder.global_basis.orthonormalized() if _holder is Node3D else Basis.IDENTITY")
			code_lines.append("\treparent(_scene_root, %s)" % ("true" if keep_transform else "false"))
			code_lines.append("\t# Physics and collisions back on (if Hold Still turned them off), then throw")
			code_lines.append("\tLBCarry.release(self, _throw_basis * Vector3(%s, %s, %s))" % [_num("throw_x", 0.0), _num("throw_y", 0.0), _num("throw_z", 0.0)])

		_:
			code_lines.append("push_warning(\"Parent Actuator: Unknown mode '%s'\")" % _gd_string(str(mode)))

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": ["const LBCarry = preload(\"res://addons/logic_bricks/runtime/carry.gd\")"] as Array[String],
	}

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Changes the node\'s parent in the scene tree.\nUseful for attaching objects to characters or vehicles, and for carrying: put it on the apple, pot or box itself.\nPick up: Interact -> Parent (Set Parent: HoldPoint, Snap To Parent, Hold Still) + State Held.\nThrow or drop (Held state): Input -> Parent (Remove Parent, Throw Velocity) + State back.",
		"keep_transform": "On: the node stays where it is in the world when its parent changes. Off: it keeps its local position, so it jumps relative to the new parent.",
		"snap_to_parent": "Set Parent: put the node exactly on its new parent and face the same way, e.g. on a HoldPoint (a Marker3D in front of or above the player's hands).",
		"hold_still": "Set Parent: turn its physics and collisions off while it's held, so it rides along and doesn't push the player. Remove Parent turns them back on.",
		"throw_x": "Remove Parent: throw velocity sideways, relative to the way the holder faces. 0, 0, 0 just drops it. A number, variable or math.",
		"throw_y": "Remove Parent: throw velocity upward, for an arc (e.g. 3).",
		"throw_z": "Remove Parent: throw velocity forward/back relative to the holder. -Z is forward, so e.g. -6 throws it forward.",
	}
