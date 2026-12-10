@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Save / Load Actuator - Saves or loads game state to/from a file
## Three scopes:
##   This Node   — saves position, rotation, and variables for the node this brick is on
##   Target Node — saves position, rotation, and variables for a specific named node
##   Group       — saves position, rotation, and variables for every node in a named group
##   Global Variables — saves every global variable, every Remember flag, the current
##                      scene and the last entry point (a whole "save game")
## No custom save()/load() methods required on any node.
## Pair with an InputMap Sensor or Collision Sensor to trigger

const RUNTIME_CONST := "const LBWorld = preload(\"res://addons/logic_bricks/runtime/world_state.gd\")"
const CHECKPOINTS_CONST := "const LBCheckpoints = preload(\"res://addons/logic_bricks/runtime/checkpoints.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Save / Load"


func _initialize_properties() -> void:
	properties = {
		"mode": "save",         # save, load
		"scope": "this_node",   # this_node, target_node, group
		"target_node_name": "", # Node to save/load (Target Node scope)
		"target_group": "",     # Group to save/load (Group scope; empty = "save")
		"slot": "slot1",        # Save slot name → user://saves/slot1.json
		"save_path": "",        # Custom path, overrides slot if set
		"save_position": true,
		"save_rotation": true,
		"save_variables": true,
		"go_to_saved_scene": true, # Global Variables + Load: change to the scene that was saved
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Save,Load",
			"default": "save"
		},
		{
			"name": "scope",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "This Node,Target Node,Group,Global Variables,Best Times",
			"default": "this_node"
		},
		{
			"name": "target_node_name",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "Node name",
			"visible_if": {"scope": "target_node"}
		},
		{
			"name": "target_group",
			"group_picker": true,
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "save",
			"visible_if": {"scope": "group"}
		},
		{
			"name": "slot",
			"type": TYPE_STRING,
			"default": "slot1"
		},
		{
			"name": "save_path",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "e.g. user://saves/mysave.json"
		},
		{
			"name": "save_position",
			"type": TYPE_BOOL,
			"default": true,
			"visible_if": {"scope": ["this_node", "target_node", "group"]}
		},
		{
			"name": "save_rotation",
			"type": TYPE_BOOL,
			"default": true,
			"visible_if": {"scope": ["this_node", "target_node", "group"]}
		},
		{
			"name": "save_variables",
			"type": TYPE_BOOL,
			"default": true,
			"visible_if": {"scope": ["this_node", "target_node", "group"]}
		},
		{
			"name": "go_to_saved_scene",
			"type": TYPE_BOOL,
			"default": true,
			"visible_if": {"scope": "global_variables", "mode": "load"}
		},
	]


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var mode = properties.get("mode", "save")
	var scope = properties.get("scope", "this_node")
	var scope_key := str(scope).to_lower().replace(" ", "_")
	var target = properties.get("target_group", "") if scope_key == "group" else properties.get("target_node_name", "")
	if str(target).strip_edges().is_empty():
		target = properties.get("target", "")  # data from before the split (templates, old copies)
	var slot = properties.get("slot", "slot1")
	var save_path = properties.get("save_path", "")
	var save_position = properties.get("save_position", true)
	var save_rotation = properties.get("save_rotation", true)
	var save_variables = properties.get("save_variables", true)

	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")
	if typeof(scope) == TYPE_STRING:
		scope = scope.to_lower().replace(" ", "_")
	if typeof(slot) == TYPE_STRING:
		slot = slot.strip_edges()
	if slot.is_empty():
		slot = "slot1"
	# Sanitize the slot name: allow only alphanumerics, hyphens, and underscores.
	# This prevents path traversal attacks (e.g. slot = "../../project/important").
	var slot_rx = RegEx.new()
	slot_rx.compile("[^A-Za-z0-9_\\-]")
	slot = slot_rx.sub(slot, "_", true)
	if slot.is_empty():
		slot = "slot1"
	if typeof(save_path) == TYPE_STRING:
		save_path = save_path.strip_edges()
	if typeof(target) == TYPE_STRING:
		target = target.strip_edges()

	# Resolve the final file path
	var resolved_path: String
	if not save_path.is_empty():
		# Block paths that could overwrite project source files. Only user:// is
		# safe for runtime writes in both editor and exported builds. res:// is
		# read-only in exports and could silently clobber project files in the editor.
		if not save_path.begins_with("user://"):
			var _err_msg = "Save/Load Actuator: 'Save Path' must start with 'user://' (got '%s'). Paths starting with 'res://' can overwrite project source files and are read-only in exported builds. Falling back to the slot-based path." % save_path
			push_error(_err_msg)
			resolved_path = "user://saves/%s.json" % slot
		else:
			resolved_path = save_path
	else:
		resolved_path = "user://saves/%s.json" % slot

	var code_lines: Array[String] = []

	if scope == "global_variables":
		return _generate_progress_code(mode, save_path, slot)
	if scope == "best_times":
		return _generate_best_times_code(mode, save_path, slot)

	# Ensure the folder of the file actually used exists before any file
	# operation. This used to always create user://saves, so a custom Save Path
	# in another folder (e.g. user://profiles/a.json) failed to open.
	code_lines.append("DirAccess.make_dir_recursive_absolute(\"%s\")" % _gd_string(resolved_path.get_base_dir()))

	# Build a helper that serializes a single node's state into a sub-dictionary
	# We inline this logic per-scope rather than emitting a helper function,
	# so the generated code stays self-contained.

	match scope:

		# ── This Node ──────────────────────────────────────────────────────────
		"this_node":
			match mode:
				"save":
					code_lines.append("# Save game state (this node)")
					code_lines.append("var _save_data: Dictionary = {}")
					_append_node_save_lines(code_lines, "self", save_position, save_rotation, save_variables, "")
					code_lines.append("var _file = FileAccess.open(\"%s\", FileAccess.WRITE)" % _gd_string(str(resolved_path)))
					code_lines.append("if _file:")
					code_lines.append("\t_file.store_string(JSON.stringify(_save_data))")
					code_lines.append("\t_file.close()")
					code_lines.append("else:")
					code_lines.append("\tpush_error(\"Save/Load Actuator: Failed to open save file: %s\")" % _gd_string(str(resolved_path)))

				"load":
					code_lines.append("# Load game state (this node)")
					code_lines.append("if FileAccess.file_exists(\"%s\"):" % _gd_string(str(resolved_path)))
					code_lines.append("\tvar _file = FileAccess.open(\"%s\", FileAccess.READ)" % _gd_string(str(resolved_path)))
					code_lines.append("\tif _file:")
					code_lines.append("\t\tvar _json = JSON.new()")
					code_lines.append("\t\tvar _err = _json.parse(_file.get_as_text())")
					code_lines.append("\t\t_file.close()")
					code_lines.append("\t\tif _err == OK and _json.data is Dictionary:")
					_append_node_load_lines(code_lines, "self", save_position, save_rotation, save_variables, "\t\t\t")
					code_lines.append("\t\telse:")
					code_lines.append("\t\t\tpush_error(\"Save/Load Actuator: Invalid or missing save file: %s\")" % _gd_string(str(resolved_path)))
					code_lines.append("\telse:")
					code_lines.append("\t\tpush_error(\"Save/Load Actuator: Failed to open save file: %s\")" % _gd_string(str(resolved_path)))
					code_lines.append("else:")
					code_lines.append("\tpush_warning(\"Save/Load Actuator: Save file not found: %s\")" % _gd_string(str(resolved_path)))

		# ── Target Node ────────────────────────────────────────────────────────
		"target_node":
			if target.is_empty():
				code_lines.append("push_warning(\"Save/Load Actuator: Target Node scope requires a node name in the Target Node Name field.\")")
			else:
				match mode:
					"save":
						code_lines.append("# Save game state (target node: %s)" % _gd_string(str(target)))
						code_lines.append("var _target_node = _lb_find_target(\"%s\")" % _gd_string(str(target)))
						code_lines.append("if _target_node:")
						code_lines.append("\tvar _save_data: Dictionary = {}")
						_append_node_save_lines(code_lines, "_target_node", save_position, save_rotation, save_variables, "\t")
						code_lines.append("\tvar _file = FileAccess.open(\"%s\", FileAccess.WRITE)" % _gd_string(str(resolved_path)))
						code_lines.append("\tif _file:")
						code_lines.append("\t\t_file.store_string(JSON.stringify(_save_data))")
						code_lines.append("\t\t_file.close()")
						code_lines.append("\telse:")
						code_lines.append("\t\tpush_error(\"Save/Load Actuator: Failed to open save file: %s\")" % _gd_string(str(resolved_path)))
						code_lines.append("else:")
						code_lines.append("\tpush_warning(\"Save/Load Actuator: Could not find node named '%s'.\")" % _gd_string(str(target)))

					"load":
						code_lines.append("# Load game state (target node: %s)" % _gd_string(str(target)))
						code_lines.append("var _target_node = _lb_find_target(\"%s\")" % _gd_string(str(target)))
						code_lines.append("if _target_node:")
						code_lines.append("\tif FileAccess.file_exists(\"%s\"):" % _gd_string(str(resolved_path)))
						code_lines.append("\t\tvar _file = FileAccess.open(\"%s\", FileAccess.READ)" % _gd_string(str(resolved_path)))
						code_lines.append("\t\tif _file:")
						code_lines.append("\t\t\tvar _json = JSON.new()")
						code_lines.append("\t\t\tvar _err = _json.parse(_file.get_as_text())")
						code_lines.append("\t\t\t_file.close()")
						code_lines.append("\t\t\tif _err == OK and _json.data is Dictionary:")
						_append_node_load_lines(code_lines, "_target_node", save_position, save_rotation, save_variables, "\t\t\t\t")
						code_lines.append("\t\t\telse:")
						code_lines.append("\t\t\t\tpush_error(\"Save/Load Actuator: Invalid save data: %s\")" % _gd_string(str(resolved_path)))
						code_lines.append("\t\telse:")
						code_lines.append("\t\t\tpush_error(\"Save/Load Actuator: Failed to open save file: %s\")" % _gd_string(str(resolved_path)))
						code_lines.append("\telse:")
						code_lines.append("\t\tpush_warning(\"Save/Load Actuator: Save file not found: %s\")" % _gd_string(str(resolved_path)))
						code_lines.append("else:")
						code_lines.append("\tpush_warning(\"Save/Load Actuator: Could not find node named '%s'.\")" % _gd_string(str(target)))

		# ── Group ──────────────────────────────────────────────────────────────
		"group":
			var group_name = target if not target.is_empty() else "save"
			match mode:
				"save":
					code_lines.append("# Save game state (group: %s)" % _gd_string(str(group_name)))
					code_lines.append("var _save_data: Dictionary = {}")
					code_lines.append("for _gnode in get_tree().get_nodes_in_group(\"%s\"):" % _gd_string(str(group_name)))
					code_lines.append("\tvar _ndata: Dictionary = {}")
					if save_position:
						code_lines.append("\tif _gnode.get(\"global_position\") != null:")
						code_lines.append("\t\t_ndata[\"position\"] = {\"x\": _gnode.global_position.x, \"y\": _gnode.global_position.y, \"z\": _gnode.global_position.z}")
					if save_rotation:
						code_lines.append("\tif _gnode.get(\"global_rotation\") != null:")
						code_lines.append("\t\t_ndata[\"rotation\"] = {\"x\": _gnode.global_rotation.x, \"y\": _gnode.global_rotation.y, \"z\": _gnode.global_rotation.z}")
					if save_variables:
						code_lines.append("\tif _gnode.get_script():")
						code_lines.append("\t\tvar _vars: Dictionary = {}")
						code_lines.append("\t\tfor _prop in _gnode.get_script().get_script_property_list():")
						code_lines.append("\t\t\tvar _pname = _prop[\"name\"]")
						code_lines.append("\t\t\tif _pname.begins_with(\"_\") or _pname.begins_with(\"@\"):")
						code_lines.append("\t\t\t\tcontinue")
						code_lines.append("\t\t\tvar _val = _gnode.get(_pname)")
						code_lines.append("\t\t\tif _val is int or _val is float or _val is bool or _val is String or _val is Array or _val is Dictionary:")
						code_lines.append("\t\t\t\t_vars[_pname] = _val")
						code_lines.append("\t\t_ndata[\"variables\"] = _vars")
					code_lines.append("\t_save_data[str(_gnode.get_path())] = _ndata")
					code_lines.append("var _file = FileAccess.open(\"%s\", FileAccess.WRITE)" % _gd_string(str(resolved_path)))
					code_lines.append("if _file:")
					code_lines.append("\t_file.store_string(JSON.stringify(_save_data))")
					code_lines.append("\t_file.close()")
					code_lines.append("\tprint(\"Game saved to: %s\")" % _gd_string(str(resolved_path)))
					code_lines.append("else:")
					code_lines.append("\tpush_error(\"Save/Load Actuator: Failed to open save file: %s\")" % _gd_string(str(resolved_path)))

				"load":
					code_lines.append("# Load game state (group: %s)" % _gd_string(str(group_name)))
					code_lines.append("if FileAccess.file_exists(\"%s\"):" % _gd_string(str(resolved_path)))
					code_lines.append("\tvar _file = FileAccess.open(\"%s\", FileAccess.READ)" % _gd_string(str(resolved_path)))
					code_lines.append("\tif _file:")
					code_lines.append("\t\tvar _json = JSON.new()")
					code_lines.append("\t\tvar _err = _json.parse(_file.get_as_text())")
					code_lines.append("\t\t_file.close()")
					code_lines.append("\t\tif _err == OK and _json.data is Dictionary:")
					code_lines.append("\t\t\tfor _node_path in _json.data.keys():")
					code_lines.append("\t\t\t\tvar _gnode = get_node_or_null(_node_path)")
					code_lines.append("\t\t\t\tif not _gnode:")
					code_lines.append("\t\t\t\t\tpush_warning(\"Save/Load Actuator: Could not find node at path '%s'.\" % _node_path)")
					code_lines.append("\t\t\t\t\tcontinue")
					code_lines.append("\t\t\t\tvar _ndata = _json.data[_node_path]")
					if save_position:
						code_lines.append("\t\t\t\tif _ndata.has(\"position\") and _gnode.get(\"global_position\") != null:")
						code_lines.append("\t\t\t\t\tvar _pos = _ndata[\"position\"]")
						code_lines.append("\t\t\t\t\t_gnode.global_position = Vector3(_pos[\"x\"], _pos[\"y\"], _pos[\"z\"])")
					if save_rotation:
						code_lines.append("\t\t\t\tif _ndata.has(\"rotation\") and _gnode.get(\"global_rotation\") != null:")
						code_lines.append("\t\t\t\t\tvar _rot = _ndata[\"rotation\"]")
						code_lines.append("\t\t\t\t\t_gnode.global_rotation = Vector3(_rot[\"x\"], _rot[\"y\"], _rot[\"z\"])")
					if save_variables:
						code_lines.append("\t\t\t\tif _ndata.has(\"variables\"):")
						code_lines.append("\t\t\t\t\tfor _vname in _ndata[\"variables\"]:")
						code_lines.append("\t\t\t\t\t\t_gnode.set(_vname, _ndata[\"variables\"][_vname])")
					code_lines.append("\t\t\tprint(\"Game loaded from: %s\")" % _gd_string(str(resolved_path)))
					code_lines.append("\t\telse:")
					code_lines.append("\t\t\tpush_error(\"Save/Load Actuator: Invalid save data: %s\")" % _gd_string(str(resolved_path)))
					code_lines.append("\telse:")
					code_lines.append("\t\tpush_error(\"Save/Load Actuator: Failed to open save file: %s\")" % _gd_string(str(resolved_path)))
					code_lines.append("else:")
					code_lines.append("\tpush_warning(\"Save/Load Actuator: Save file not found: %s\")" % _gd_string(str(resolved_path)))

	return {
		"actuator_code": "\n".join(code_lines)
	}


## Global Variables scope: the whole game's progress, handled by runtime/world_state.gd.
func _generate_progress_code(mode: String, save_path: String, slot: String) -> Dictionary:
	var path := "user://saves/%s_progress.json" % slot
	if not save_path.is_empty():
		if save_path.begins_with("user://"):
			path = save_path
		else:
			push_error("Save/Load Actuator: 'Save Path' must start with 'user://' (got '%s'). Falling back to the slot-based path." % save_path)
	var code_lines: Array[String] = []
	if mode == "load":
		var go_to_scene := bool(properties.get("go_to_saved_scene", true))
		code_lines.append("# Load global variables, remembered objects and flags%s" % (", then go to the saved scene" if go_to_scene else ""))
		code_lines.append("LBWorld.load_progress(get_tree(), \"%s\", %s)" % [_gd_string(path), str(go_to_scene).to_lower()])
	else:
		code_lines.append("# Save global variables, remembered objects and flags, and the current scene")
		code_lines.append("LBWorld.save_progress(get_tree(), \"%s\")" % _gd_string(path))
	return {"actuator_code": "\n".join(code_lines), "member_vars": [RUNTIME_CONST] as Array[String]}


## Best Times scope: every checkpoint course's best lap and total time (runtime/checkpoints.gd).
func _generate_best_times_code(mode: String, save_path: String, slot: String) -> Dictionary:
	var path := "user://saves/%s_best_times.json" % slot
	if not save_path.is_empty():
		if save_path.begins_with("user://"):
			path = save_path
		else:
			push_error("Save/Load Actuator: 'Save Path' must start with 'user://' (got '%s'). Falling back to the slot-based path." % save_path)
	var code_lines: Array[String] = []
	if mode == "load":
		code_lines.append("# Load the best lap and total times (faster times already set are kept)")
		code_lines.append("LBCheckpoints.load_best_times(\"%s\")" % _gd_string(path))
	else:
		code_lines.append("# Save the best lap and total time of every checkpoint course")
		code_lines.append("LBCheckpoints.save_best_times(\"%s\")" % _gd_string(path))
	return {"actuator_code": "\n".join(code_lines), "member_vars": [CHECKPOINTS_CONST] as Array[String]}


## Appends save lines for a single node reference (inline helper)
func _append_node_save_lines(lines: Array, node_ref: String, pos: bool, rot: bool, vars: bool, indent: String) -> void:
	if pos:
		lines.append("%s_save_data[\"position\"] = {\"x\": %s.global_position.x, \"y\": %s.global_position.y, \"z\": %s.global_position.z}" % [indent, node_ref, node_ref, node_ref])
	if rot:
		lines.append("%s_save_data[\"rotation\"] = {\"x\": %s.global_rotation.x, \"y\": %s.global_rotation.y, \"z\": %s.global_rotation.z}" % [indent, node_ref, node_ref, node_ref])
	if vars:
		lines.append("%sif %s.get_script():" % [indent, node_ref])
		lines.append("%s\tvar _vars: Dictionary = {}" % indent)
		lines.append("%s\tfor _prop in %s.get_script().get_script_property_list():" % [indent, node_ref])
		lines.append("%s\t\tvar _name = _prop[\"name\"]" % indent)
		lines.append("%s\t\tif _name.begins_with(\"_\") or _name.begins_with(\"@\"):" % indent)
		lines.append("%s\t\t\tcontinue" % indent)
		lines.append("%s\t\tvar _val = %s.get(_name)" % [indent, node_ref])
		lines.append("%s\t\tif _val is int or _val is float or _val is bool or _val is String or _val is Array or _val is Dictionary:" % indent)
		lines.append("%s\t\t\t_vars[_name] = _val" % indent)
		lines.append("%s\t_save_data[\"variables\"] = _vars" % indent)


## Appends load lines for a single node reference (inline helper)
func _append_node_load_lines(lines: Array, node_ref: String, pos: bool, rot: bool, vars: bool, indent: String) -> void:
	if pos:
		lines.append("%sif _json.data.has(\"position\"):" % indent)
		lines.append("%s\tvar _pos = _json.data[\"position\"]" % indent)
		lines.append("%s\t%s.global_position = Vector3(_pos[\"x\"], _pos[\"y\"], _pos[\"z\"])" % [indent, node_ref])
	if rot:
		lines.append("%sif _json.data.has(\"rotation\"):" % indent)
		lines.append("%s\tvar _rot = _json.data[\"rotation\"]" % indent)
		lines.append("%s\t%s.global_rotation = Vector3(_rot[\"x\"], _rot[\"y\"], _rot[\"z\"])" % [indent, node_ref])
	if vars:
		lines.append("%sif _json.data.has(\"variables\"):" % indent)
		lines.append("%s\tfor _vname in _json.data[\"variables\"]:" % indent)
		lines.append("%s\t\t%s.set(_vname, _json.data[\"variables\"][_vname])" % [indent, node_ref])

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Saves or loads game state to/from a JSON file.\nFour scopes — no custom save()/load() methods needed on any node.\n• This Node: saves the node this brick is on\n• Target Node: saves a specific node found by name\n• Group: saves every node in a named group\n• Global Variables: saves the whole game's progress (global variables, remembered objects and flags, current scene)",
		"mode": "Save: write data to file. Load: read data from file.",
		"scope": "This Node: save/load the node this brick is on.\nTarget Node: save/load a specific node by name.\nGroup: save/load every node in a named group automatically.\nGlobal Variables: save/load every variable in the Globals tab, everything marked with the Remember action, the current scene and where the player entered it. Use this for Save Game / Continue. Saved to user://saves/<slot>_progress.json.\nBest Times: the best lap and total time of every checkpoint course (Checkpoint trigger). Load it when the game starts and Save it on Checkpoint > New Record. Saved to user://saves/<slot>_best_times.json.",
		"target_node_name": "Target Node scope: the name of the node to save/load.",
		"target_group": "Group scope: every node in this group is saved/loaded (defaults to 'save' if left empty).",
		"slot": "Named save slot. Used as the filename when Save Path is empty (e.g. \'slot1\' → user://saves/slot1.json).",
		"save_path": "Custom file path, e.g. \'user://saves/my_save.json\'. Leave empty to use the Slot name instead.",
		"save_position": "Include the node\'s global position in the save data.",
		"save_rotation": "Include the node\'s global rotation in the save data.",
		"save_variables": "Include non-private script variables in the save data (numbers, true/false, text, and Arrays such as an inventory).",
		"go_to_saved_scene": "After loading, change to the scene that was saved. The player arrives at the entry point it last came in through (needs Teleport > Scene Entry Point).\nTurn off to only load the values (for example to show them on a title screen).",
	}
