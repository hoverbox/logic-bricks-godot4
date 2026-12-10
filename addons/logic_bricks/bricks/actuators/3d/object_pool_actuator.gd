@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Object Pool Actuator - Spawn/recycle instances from pre-allocated pools
## Supports multiple scene types with individual pool sizes
## Spawn modes: Random (pick one randomly), All (spawn one of each type)


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Object Pool"


func _initialize_properties() -> void:
	properties = {
		"action":           "spawn",   # spawn, despawn_all
		"scenes":           [],        # Array of scene file paths
		"pool_sizes":       [],        # Array of pool sizes (parallel to scenes)
		"spawn_mode":       "random",  # random, all
		"spawn_amount":     "1",       # How many to spawn per trigger (number or variable)
		"spawn_delay":      0.0,       # Minimum seconds between spawns
		"spawn_at_self":    true,
		"spawn_node":       "",
		"inherit_rotation": true,
		"lifespan":         0.0,       # Seconds before auto-despawn. 0 = no limit.
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "action",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Spawn,Despawn All",
			"default": "spawn"
		},
		{
			"name": "scenes", "required": true, "required_label": "at least one scene", "required_if": {"action": "spawn"},
			"type": TYPE_ARRAY,
			"default": [],
			"item_hint": PROPERTY_HINT_FILE,
			"item_hint_string": "*.tscn,*.scn",
			"item_label": "Scene",
			"linked_array": "pool_sizes",
			"linked_default": "10"
		},
		{
			"name": "spawn_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Random,All",
			"default": "random"
		},
		{
			"name": "spawn_amount",
			"type": TYPE_STRING,
			"default": "1"
		},
		{
			"name": "spawn_delay",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,60.0,0.05",
			"default": 0.0
		},
		{
			"name": "spawn_at_self",
			"type": TYPE_BOOL,
			"default": true
		},
		{
			"name": "spawn_node", "required": true, "required_label": "a spawn node", "required_if": {"action": "spawn", "spawn_at_self": false},
			"type": TYPE_STRING,
			"default": "",
			"node_reference": true,
			"node_picker_scope": "scene",
			"node_reference_store": "path",
			"accepted_node_types": ["Node3D"]
		},
		{
			"name": "inherit_rotation",
			"type": TYPE_BOOL,
			"default": true
		},
		{
			"name": "lifespan",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,600.0,0.1",
			"default": 0.0
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Spawns objects from reusable pools.\nFaster than instancing — reuses inactive nodes.\nPools are created at startup.",
		"action":           "Spawn: activate the next available pooled object.\nDespawn All: deactivate all pooled objects.",
		"scenes":           "Scene files to pool. Add one per type.",
		"pool_sizes":       "Pool size for each scene. Must match the Scenes list order.\nLeave a value empty to default to 10.",
		"spawn_mode":       "Random: pick a random scene type each spawn.\nAll: spawn one of each type simultaneously.",
		"spawn_amount":     "How many objects to spawn per trigger.\nAccepts:\n• A number: 3\n• A variable: wave_size\n• An expression: level * 2",
		"spawn_delay":      "Minimum seconds between spawns.\n0 = no limit. Use this to control spawn rate with a repeating sensor.",
		"spawn_at_self":    "Spawn at this node's position.\nDisable to use a custom spawn point node.",
		"spawn_node":       "Node path to spawn point (if Spawn At Self is disabled).",
		"inherit_rotation": "Copy this node's rotation when spawning.",
		"lifespan":         "Seconds before a spawned object is automatically returned to the pool.\n0 = no limit — objects stay active until despawned manually.",
	}


## Member variables this brick declares that keep their value when the node
## changes state (other state-specific variables are reset on state entry).
## Pools are built once in _ready(); resetting them on state entry would empty
## the pool on the first frame.
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_pools_*", "_pool_scene_*", "_pool_scenes_*", "_pool_cap_*", "_pool_timers_*"])


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var action = properties.get("action", "spawn")
	if typeof(action) == TYPE_STRING:
		action = action.to_lower().replace(" ", "_")
	var spawn_at_self = properties.get("spawn_at_self", true)
	var is_spawn = (action == "spawn")
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"pool_sizes":
					shown[child] = false  # managed automatically by the scenes array
				"scenes", "spawn_mode", "spawn_delay", "spawn_at_self", "inherit_rotation", "lifespan":
					shown[child] = is_spawn
				"spawn_node":
					shown[child] = is_spawn and not spawn_at_self
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var action          = properties.get("action", "spawn")
	var scenes          = properties.get("scenes", [])
	var pool_sizes      = properties.get("pool_sizes", [])
	var spawn_mode      = properties.get("spawn_mode", "random")
	var spawn_amount    = properties.get("spawn_amount", "1")
	# Plain numbers are decided now; a variable/math is checked while the game runs.
	var delay_is_expr   = _is_number_expression("spawn_delay")
	var spawn_delay     = 0.0 if delay_is_expr else float(_literal_number("spawn_delay", 0.0))
	var spawn_at_self   = properties.get("spawn_at_self", true)
	var spawn_node_path = str(properties.get("spawn_node", "")).strip_edges()
	var inherit_rot     = properties.get("inherit_rotation", true)
	var lifespan_is_expr = _is_number_expression("lifespan")
	var lifespan        = 0.0 if lifespan_is_expr else float(_literal_number("lifespan", 0.0))
	var uses_lifespan   = lifespan_is_expr or lifespan > 0.0

	if typeof(action) == TYPE_STRING:
		action = action.to_lower().replace(" ", "_")
	if typeof(spawn_mode) == TYPE_STRING:
		spawn_mode = spawn_mode.to_lower()

	# Filter out empty scene paths
	var valid_scenes: Array = []
	var valid_sizes:  Array = []
	for i in scenes.size():
		var path = str(scenes[i]).strip_edges()
		if not path.is_empty():
			valid_scenes.append(path)
			var sz = "10"
			if i < pool_sizes.size():
				var raw = str(pool_sizes[i]).strip_edges()
				if not raw.is_empty():
					sz = raw  # Accept integers OR variable/expression names
			valid_sizes.append(sz)

	if valid_scenes.is_empty():
		return {
			"actuator_code": "pass",
			"ready_code": ["push_warning(\"Object Pool: No scenes added — open the brick and add at least one scene\")"]
		}

	# Derive shared pool name from instance/brick name
	var _export_label = instance_name if not instance_name.is_empty() else brick_name
	_export_label = _export_label.to_lower().replace(" ", "_")
	var _regex = RegEx.new()
	_regex.compile("[^a-z0-9_]")
	_export_label = _regex.sub(_export_label, "", true)
	if _export_label.is_empty():
		_export_label = chain_name

	var pools_var = "_pools_%s" % _export_label   # Array of Arrays
	var member_vars: Array[String] = []
	var ready_code:  Array[String] = []
	var code_lines:  Array[String] = []

	# Collision helper — only emit once per script via member_vars deduplication
	member_vars.append("var %s: Array = []" % pools_var)
	member_vars.append("")
	member_vars.append("func _pool_set_collision(node: Node, enabled: bool) -> void:")
	member_vars.append("\tfor child in node.get_children():")
	member_vars.append("\t\tif child is CollisionShape3D or child is CollisionShape2D:")
	member_vars.append("\t\t\tchild.set_deferred(\"disabled\", not enabled)")
	member_vars.append("\t\t_pool_set_collision(child, enabled)")
	member_vars.append("")
	# Release/acquire: a pooled object that is waiting in the pool is hidden,
	# has no collision AND stops processing (scripts, timers, audio, animation),
	# and its physics motion is cleared when it is used again. A scene can add
	# _on_pool_acquire()/_on_pool_release() methods to reset its own state.
	member_vars.append("func _pool_release(node) -> void:")
	member_vars.append("\t_pool_set_collision(node, false)")
	member_vars.append("\tnode.visible = false")
	member_vars.append("\tnode.process_mode = Node.PROCESS_MODE_DISABLED")
	member_vars.append("\tif node.has_method(\"_on_pool_release\"):")
	member_vars.append("\t\tnode._on_pool_release()")
	member_vars.append("")
	member_vars.append("func _pool_acquire(node) -> void:")
	member_vars.append("\tnode.process_mode = Node.PROCESS_MODE_INHERIT")
	member_vars.append("\tif \"linear_velocity\" in node:")
	member_vars.append("\t\tnode.set(\"linear_velocity\", node.get(\"linear_velocity\") * 0)")
	member_vars.append("\t\tnode.set(\"angular_velocity\", node.get(\"angular_velocity\") * 0)")
	member_vars.append("\telif \"velocity\" in node:")
	member_vars.append("\t\tnode.set(\"velocity\", node.get(\"velocity\") * 0)")
	member_vars.append("\tif node.has_method(\"reset_physics_interpolation\"):")
	member_vars.append("\t\tnode.reset_physics_interpolation()")
	member_vars.append("\t_pool_set_collision(node, true)")
	member_vars.append("\tnode.visible = true")
	member_vars.append("\tif node.has_method(\"_on_pool_acquire\"):")
	member_vars.append("\t\tnode._on_pool_acquire()")
	member_vars.append("")
	# When the spawner leaves the tree, free the idle pooled objects it created
	# (they live beside the spawner, so they would otherwise stay behind).
	member_vars.append("func _pool_free_idle_%s() -> void:" % _export_label)
	member_vars.append("\tfor _sub in %s:" % pools_var)
	member_vars.append("\t\tfor _idle in _sub:")
	member_vars.append("\t\t\tif is_instance_valid(_idle) and not _idle.visible:")
	member_vars.append("\t\t\t\t_idle.queue_free()")
	member_vars.append("")
	# Pool grow helper — grows a sub-pool by adding new instances up to the requested total
	var scenes_array_var = "_pool_scenes_%s" % _export_label
	member_vars.append("var %s: Array = []  # PackedScenes parallel to %s" % [scenes_array_var, pools_var])
	member_vars.append("")
	member_vars.append("func _pool_grow_%s(sub_pool_index: int, new_total: int) -> void:" % _export_label)
	member_vars.append("\tif sub_pool_index < 0 or sub_pool_index >= %s.size(): return" % pools_var)
	member_vars.append("\tvar _sub = %s[sub_pool_index]" % pools_var)
	member_vars.append("\tvar _scene = %s[sub_pool_index]" % scenes_array_var)
	member_vars.append("\tfor _gi in range(_sub.size(), new_total):")
	member_vars.append("\t\tvar _new_inst = _scene.instantiate()")
	member_vars.append("\t\tget_parent().add_child(_new_inst)")
	member_vars.append("\t\t_pool_release(_new_inst)")
	member_vars.append("\t\t_sub.append(_new_inst)")

	# Lifespan: per-object spawn-time tracking
	var timers_var = "_pool_timers_%s" % _export_label
	var pre_process_code: Array[String] = []
	if uses_lifespan:
		member_vars.append("")
		member_vars.append("var %s: Dictionary = {}  # instance_id -> spawn time (msec)" % timers_var)
		# pre_process tick: check all visible objects and despawn expired ones
		pre_process_code.append("# Object Pool lifespan tick for %s" % _gd_string(str(_export_label)))
		var lifespan_ms = "%.1f" % (lifespan * 1000.0)
		if lifespan_is_expr:
			lifespan_ms = "_lifespan_ms_%s" % _export_label
			pre_process_code.append("var %s = %s * 1000.0  # 0 or less = no limit" % [lifespan_ms, _num("lifespan")])
			pre_process_code.append("if %s > 0.0 and not %s.is_empty():" % [lifespan_ms, timers_var])
		else:
			pre_process_code.append("if not %s.is_empty():" % timers_var)
		pre_process_code.append("\tvar _now_ms_%s = Time.get_ticks_msec()" % _export_label)
		pre_process_code.append("\tfor _sub_pool_%s in %s:" % [_export_label, pools_var])
		pre_process_code.append("\t\tfor _lobj_%s in _sub_pool_%s:" % [_export_label, _export_label])
		pre_process_code.append("\t\t\tif _lobj_%s.visible:" % _export_label)
		pre_process_code.append("\t\t\t\tvar _lid_%s = _lobj_%s.get_instance_id()" % [_export_label, _export_label])
		pre_process_code.append("\t\t\t\tif %s.has(_lid_%s):" % [timers_var, _export_label])
		pre_process_code.append("\t\t\t\t\tif _now_ms_%s - %s[_lid_%s] >= %s:" % [_export_label, timers_var, _export_label, lifespan_ms])
		pre_process_code.append("\t\t\t\t\t\t%s.erase(_lid_%s)" % [timers_var, _export_label])
		pre_process_code.append("\t\t\t\t\t\t_pool_release(_lobj_%s)" % _export_label)

	# _ready: create one sub-pool per scene type
	ready_code.append("# Object Pool: pre-allocate pools")
	ready_code.append("await get_tree().process_frame")
	ready_code.append("if not tree_exiting.is_connected(_pool_free_idle_%s):" % _export_label)
	ready_code.append("\ttree_exiting.connect(_pool_free_idle_%s)" % _export_label)
	# One sub-pool per scene, shared by every Object Pool brick on this node with
	# the same pool name. Names that differ per brick (chain) keep the script's
	# duplicate-line removal from stripping a second brick's loop body, and the
	# has() guard stops a second brick from allocating the same scene twice.
	# Despawn All only empties the pools, so it allocates nothing.
	if action != "despawn_all":
		for i in valid_scenes.size():
			var path = valid_scenes[i]
			var sz   = valid_sizes[i]
			var scene_key = "%s_%d" % [_export_label, absi(hash(path))]
			var sv   = "_pool_scene_%s" % scene_key
			var pv   = "_pool_%s_%s_%d" % [_export_label, chain_name, i]
			var iv   = "_i_%s_%d" % [chain_name, i]
			var inst = "_inst_%s_%s_%d" % [_export_label, chain_name, i]
			var cap_var = "_pool_cap_%s_%s_%d" % [_export_label, chain_name, i]
			member_vars.append("var %s: PackedScene = preload(\"%s\")" % [sv, _gd_string(str(path))])
			ready_code.append("if not %s.has(%s):  # %s" % [scenes_array_var, sv, chain_name])
			ready_code.append("\tvar %s: Array = []" % pv)
			ready_code.append("\tfor %s in range(%s):" % [iv, sz])
			ready_code.append("\t\tvar %s = %s.instantiate()" % [inst, sv])
			ready_code.append("\t\tget_parent().add_child(%s)" % inst)
			ready_code.append("\t\t_pool_release(%s)" % inst)
			ready_code.append("\t\t%s.append(%s)" % [pv, inst])
			ready_code.append("\t%s.append(%s)" % [pools_var, pv])
			ready_code.append("\t%s.append(%s)  # %s" % [scenes_array_var, sv, chain_name])
			# If pool size is a variable, track last-known capacity and grow on increase
			if _is_variable(sz):
				member_vars.append("var %s: int = 0" % cap_var)
				ready_code.append("%s = %s" % [cap_var, sz])
				code_lines.append("# Auto-grow pool for %s when %s increases" % [_gd_string(str(path)), _gd_string(str(sz))])
				code_lines.append("if %s > %s:" % [sz, cap_var])
				code_lines.append("\t_pool_grow_%s(%s.find(%s), %s)" % [_export_label, scenes_array_var, sv, sz])
				code_lines.append("\t%s = %s" % [cap_var, sz])

	# Position/rotation helper lines (reused in spawn code)
	var pos_lines: Array[String] = []
	if spawn_at_self:
		pos_lines.append("\t\t_spawn_obj.global_position = global_position")
		if inherit_rot:
			pos_lines.append("\t\t_spawn_obj.global_rotation = global_rotation")
	elif not spawn_node_path.is_empty():
		pos_lines.append("\t\tvar _sp = _lb_find_target(\"%s\")" % _gd_string(str(spawn_node_path)))
		pos_lines.append("\t\tif _sp:")
		pos_lines.append("\t\t\t_spawn_obj.global_position = _sp.global_position")
		if inherit_rot:
			pos_lines.append("\t\t\t_spawn_obj.global_rotation = _sp.global_rotation")

	# Spawn delay timer
	var delay_var = "_pool_last_spawn_%s" % _export_label
	if delay_is_expr or spawn_delay > 0.0:
		member_vars.append("var %s: float = -999.0" % delay_var)

	# Actuator code
	code_lines.append("# Object Pool Actuator")
	match action:
		"spawn":
			# Wrap entire spawn block in delay check if needed
			var ind = ""
			if delay_is_expr or spawn_delay > 0.0:
				code_lines.append("var _now_%s = Time.get_ticks_msec() / 1000.0" % chain_name)
				code_lines.append("if _now_%s - %s >= %s:" % [chain_name, delay_var, _num("spawn_delay")])
				code_lines.append("\t%s = _now_%s" % [delay_var, chain_name])
				ind = "\t"
			# Spawn-amount loop
			# A number, a variable or math (level * 2): that many per trigger.
			var amount_expr = _expr(spawn_amount, "1")
			var ind2 = ind + "\t"
			if _is_variable(spawn_amount):
				code_lines.append("%sfor _spawn_i in range(int(%s)):" % [ind, amount_expr])
			else:
				code_lines.append("%sfor _spawn_i in range(%d):" % [ind, int(float(str(spawn_amount)))])
			match spawn_mode:
				"random":
					code_lines.append("%sif not %s.is_empty():" % [ind2, pools_var])
					code_lines.append("%s\tvar _pick = %s[randi() %% %s.size()]" % [ind2, pools_var, pools_var])
					code_lines.append("%s\tvar _spawned = false" % ind2)
					code_lines.append("%s\tfor _spawn_obj in _pick:" % ind2)
					code_lines.append("%s\t\tif not _spawn_obj.visible:" % ind2)
					for l in pos_lines:
						code_lines.append(ind2 + "\t" + l)
					code_lines.append("%s\t\t\t_pool_acquire(_spawn_obj)" % ind2)
					if uses_lifespan:
						code_lines.append("%s\t\t\t%s[_spawn_obj.get_instance_id()] = Time.get_ticks_msec()" % [ind2, timers_var])
					code_lines.append("%s\t\t\t_spawned = true" % ind2)
					code_lines.append("%s\t\t\tbreak" % ind2)
				"all":
					code_lines.append("%sfor _sub_pool in %s:" % [ind2, pools_var])
					code_lines.append("%s\tvar _spawned = false" % ind2)
					code_lines.append("%s\tfor _spawn_obj in _sub_pool:" % ind2)
					code_lines.append("%s\t\tif not _spawn_obj.visible:" % ind2)
					for l in pos_lines:
						code_lines.append(ind2 + "\t" + l)
					code_lines.append("%s\t\t\t_pool_acquire(_spawn_obj)" % ind2)
					if uses_lifespan:
						code_lines.append("%s\t\t\t%s[_spawn_obj.get_instance_id()] = Time.get_ticks_msec()" % [ind2, timers_var])
					code_lines.append("%s\t\t\t_spawned = true" % ind2)
					code_lines.append("%s\t\t\tbreak" % ind2)

		"despawn_all":
			code_lines.append("for _sub_pool in %s:" % pools_var)
			code_lines.append("\tfor _spawn_obj in _sub_pool:")
			code_lines.append("\t\tif _spawn_obj.visible:")
			code_lines.append("\t\t\t_pool_release(_spawn_obj)")

	return {
		"actuator_code":    "\n".join(code_lines),
		"member_vars":      member_vars,
		"ready_code":       ready_code,
		"pre_process_code": pre_process_code,
	}


## Returns true if val is a variable/expression name rather than a plain number literal.
func _is_variable(val) -> bool:
	if typeof(val) == TYPE_FLOAT or typeof(val) == TYPE_INT:
		return false
	var s = str(val).strip_edges()
	if s.is_empty(): return false
	return not (s.is_valid_float() or s.is_valid_int())
