@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Edit Object actuator - Add a new object, end (remove) this object, or replace its mesh.
## Similar to UPBGE's Edit Object actuator.
## Add Object can place the object in front of or behind this node, and move it
## as a projectile (aim, homing, bounces, staying on the ground, a signal on hit).

const PROJECTILE_CONST := "const LBProjectile = preload(\"res://addons/logic_bricks/runtime/projectile.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Edit Object"


func _initialize_properties() -> void:
	properties = {
		"edit_type": "End Object",          # "Add Object", "End Object", "Replace Mesh"
		"spawn_object": "",                # Scene file to spawn (Add mode)
		"spawn_point": NodePath(""),       # Node to spawn at (Add mode)
		"velocity_x": 0.0,                 # Initial velocity X (Add mode)
		"velocity_y": 0.0,                 # Initial velocity Y (Add mode)
		"velocity_z": 0.0,                 # Initial velocity Z (Add mode)
		"velocity_local": false,           # Use local velocity (relative to spawn orientation)
		"lifespan": 0.0,                   # Auto-destroy after seconds, 0 = infinite (Add mode)
		"end_mode": "queue_free",          # "queue_free" or "free" (End mode)
		"end_delay": 0.0,                  # Delay before ending object in seconds (End mode)
		"mesh_path": "",                   # Path to mesh resource (Replace Mesh mode)
		# Add Object: where it appears
		"placement": "spawn_point",        # spawn_point, in_front, behind
		"spawn_distance": "2.0",
		"forward_axis": "-z",
		# Add Object: move it as a projectile (runtime/projectile.gd)
		"projectile": false,
		"projectile_speed": "20.0",
		"aim": "forward",                  # forward, lock_on_target, nearest_in_group
		"aim_group": "",
		"homing": false,
		"bounces": 0,
		"follow_ground": false,
		"hit_group": "",
		"hit_radius": "1.0",
		"hit_signal": "hit",
		"end_on_hit": true,
		"return_to_thrower": false,
		"return_after_distance": false,
		"return_distance": "8.0",
		"return_when_true": "",
		"return_speed": "15.0",
	}


## Velocity used to sit outside the Projectile section. Bricks saved before
## the section existed that set a velocity turn Projectile on with Speed 0,
## so they still throw the object the same way.
func deserialize(data: Dictionary) -> void:
	super.deserialize(data)
	var saved = data.get("properties", {})
	if saved is Dictionary and not saved.has("projectile"):
		for key in ["velocity_x", "velocity_y", "velocity_z"]:
			if not _is_literal_zero(saved.get(key, 0.0)):
				properties["projectile"] = true
				properties["projectile_speed"] = "0.0"
				break


func get_property_definitions() -> Array:
	return [
		{
			"name": "edit_type",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Add Object,End Object,Replace Mesh",
			"default": "End Object"
		},
		{
			"name": "spawn_object", "required": true, "required_label": "a scene to spawn", "required_if": {"edit_type": "add_object"},
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_FILE,
			"hint_string": "*.tscn,*.scn",
			"default": "",
			"visible_if": {"edit_type": "Add Object"}
		},
		{
			"name": "spawn_point",
			"type": TYPE_STRING,
			"node_reference": true,
			"node_reference_store": "path",
			"node_reference_drop_path": true,
			"accepted_node_types": ["Node3D"],
			"default": "",
			"visible_if": {"edit_type": "Add Object"}
		},
		{"name": "placement", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Spawn Point:spawn_point,In Front:in_front,Behind:behind", "default": "spawn_point", "visible_if": {"edit_type": "add_object"}},
		{"name": "spawn_distance", "type": TYPE_STRING, "default": "2.0", "visible_if": {"edit_type": "add_object", "placement": ["in_front", "behind"]}},
		{"name": "forward_axis", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "-Z (Godot Default),+Z,+X,-X", "default": "-z", "visible_if": {"edit_type": "add_object"}},
		{
			"name": "lifespan",
			"type": TYPE_FLOAT,
			"default": 0.0,
			"visible_if": {"edit_type": "Add Object"}
		},
		{
			"name": "end_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Queue Free,Free Immediate",
			"default": "queue_free",
			"visible_if": {"edit_type": "End Object"}
		},
		{
			"name": "end_delay",
			"type": TYPE_FLOAT,
			"default": 0.0,
			"visible_if": {"edit_type": "End Object"}
		},
		{
			"name": "mesh_path", "required": true, "required_label": "a mesh file", "required_if": {"edit_type": "replace_mesh"},
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_FILE,
			"hint_string": "*.mesh,*.obj",
			"default": "",
			"visible_if": {"edit_type": "Replace Mesh"}
		},
		{"name": "projectile_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Projectile", "collapsed": true, "visible_if": {"edit_type": "add_object"}},
		{"name": "projectile", "type": TYPE_BOOL, "default": false, "visible_if": {"edit_type": "add_object"}},
		{"name": "projectile_speed", "type": TYPE_STRING, "default": "20.0", "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "velocity_x", "type": TYPE_STRING, "default": 0.0, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "velocity_y", "type": TYPE_STRING, "default": 0.0, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "velocity_z", "type": TYPE_STRING, "default": 0.0, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "velocity_local", "type": TYPE_BOOL, "default": false, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "aim", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Forward:forward,Lock-On Target:lock_on_target,Nearest In Group:nearest_in_group", "default": "forward", "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "aim_group", "type": TYPE_STRING, "default": "", "group_picker": true, "visible_if": {"edit_type": "add_object", "projectile": true, "aim": "nearest_in_group"}},
		{"name": "homing", "type": TYPE_BOOL, "default": false, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "bounces", "type": TYPE_INT, "default": 0, "min": 0, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "follow_ground", "type": TYPE_BOOL, "default": false, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "hit_group", "type": TYPE_STRING, "default": "", "group_picker": true, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "hit_radius", "type": TYPE_STRING, "default": "1.0", "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "hit_signal", "type": TYPE_STRING, "default": "hit", "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "end_on_hit", "type": TYPE_BOOL, "default": true, "visible_if": {"edit_type": "add_object", "projectile": true, "return_to_thrower": false}},
		{"name": "return_to_thrower", "type": TYPE_BOOL, "default": false, "visible_if": {"edit_type": "add_object", "projectile": true}},
		{"name": "return_after_distance", "type": TYPE_BOOL, "default": false, "visible_if": {"edit_type": "add_object", "projectile": true, "return_to_thrower": true}},
		{"name": "return_distance", "type": TYPE_STRING, "default": "8.0", "visible_if": {"edit_type": "add_object", "projectile": true, "return_to_thrower": true, "return_after_distance": true}},
		{"name": "return_when_true", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["bool"], "placeholder": "optional bool variable, e.g. call_back",
			"visible_if": {"edit_type": "add_object", "projectile": true, "return_to_thrower": true}},
		{"name": "return_speed", "type": TYPE_STRING, "default": "15.0", "visible_if": {"edit_type": "add_object", "projectile": true, "return_to_thrower": true}},
	]


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var edit_type = properties.get("edit_type", "end")

	# Normalize
	if typeof(edit_type) == TYPE_STRING:
		edit_type = edit_type.to_lower().replace(" ", "_")

	# Show/hide fields based on edit_type
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"spawn_object", "spawn_point", "lifespan":
					shown[child] = (edit_type == "add_object")
				"end_mode":
					shown[child] = (edit_type == "end_object")
				"mesh_path":
					shown[child] = (edit_type == "replace_mesh")
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var edit_type = properties.get("edit_type", "end_object")
	var spawn_object = properties.get("spawn_object", "")
	var spawn_point = properties.get("spawn_point", NodePath(""))
	var velocity_x = properties.get("velocity_x", 0.0)
	var velocity_y = properties.get("velocity_y", 0.0)
	var velocity_z = properties.get("velocity_z", 0.0)
	var velocity_local = properties.get("velocity_local", false)
	var lifespan = _literal_number("lifespan", 0.0)
	var end_mode = properties.get("end_mode", "queue_free")
	var end_delay = _literal_number("end_delay", 0.0)
	var mesh_path = properties.get("mesh_path", "")

	# Normalize edit_type to snake_case
	if typeof(edit_type) == TYPE_STRING:
		edit_type = edit_type.to_lower().replace(" ", "_")

	# FIX (Bug 3): Explicit end_mode normalization — avoids fragile string stripping
	if typeof(end_mode) == TYPE_STRING:
		var em = end_mode.to_lower()
		if "queue" in em:
			end_mode = "queue_free"
		else:
			end_mode = "free"

	# Convert NodePath to string for code generation
	var spawn_point_str = ""
	if spawn_point is NodePath:
		spawn_point_str = str(spawn_point)
	elif spawn_point is String:
		spawn_point_str = spawn_point

	var code = ""

	match edit_type:
		"add_object":
			# Instantiate a scene and add it to the scene root (independent of spawner)
			if spawn_object.is_empty():
				code = "pass # No spawn object set"
			else:
				var code_lines: Array[String] = []
				code_lines.append("var _scene = _spawn_resource.instantiate()")

				# FIX (Bug 2): Declare vars before the if/else so they stay in scope
				code_lines.append("var _spawn_pos = global_position")
				code_lines.append("var _spawn_basis = global_transform.basis.orthonormalized()")

				if not spawn_point_str.is_empty():
					code_lines.append("var _spawn_point = _lb_find_target(%s)" % var_to_str(spawn_point_str))
					code_lines.append("if _spawn_point:")
					code_lines.append("\t_spawn_pos = _spawn_point.global_position")
					code_lines.append("\t_spawn_basis = _spawn_point.global_transform.basis.orthonormalized()")

				var placement := str(properties.get("placement", "spawn_point")).to_lower().replace(" ", "_")
				var axis := str(properties.get("forward_axis", "-z")).to_lower().replace(" ", "_").split("_")[0].strip_edges()
				if placement in ["in_front", "behind"]:
					code_lines.append("# Appear %s this node" % ("in front of" if placement == "in_front" else "behind"))
					code_lines.append("_spawn_pos = LBProjectile.placement(self, \"%s\", %s, \"%s\")" % [placement, _num("spawn_distance", 2.0), axis])
				# Add under the current scene (not as a child of the spawner, so it is
				# independent; and not under SceneTree.root, so a scene change frees it).
				code_lines.append("var _spawn_parent = get_tree().current_scene if get_tree().current_scene else get_tree().root")
				code_lines.append("_spawn_parent.add_child(_scene)")
				# Remember it, for Line Between (To: Last Spawned Object)
				code_lines.append("set_meta(\"_lb_last_spawned\", _scene)")
				# Global transforms are only reliable once the node is in the tree.
				code_lines.append("if _scene is Node3D:")
				code_lines.append("\t_scene.global_transform = Transform3D(_spawn_basis, _spawn_pos)")

				# Numbers, variable names (local or global) and math such as speed * 2.
				var velocity_values = [velocity_x, velocity_y, velocity_z]
				var velocity_expressions: Array[String] = []
				var needs_velocity = false
				var use_velocity := bool(properties.get("projectile", false))
				for component in velocity_values:
					var value_text = str(component).strip_edges()
					if value_text.is_empty() or _is_literal_zero(value_text):
						velocity_expressions.append("0.0")
					else:
						needs_velocity = true
						if value_text.is_valid_float() or value_text.is_valid_int():
							velocity_expressions.append(_numeric_expr(value_text))
						else:
							velocity_expressions.append("float(%s)" % value_text)
				if needs_velocity and use_velocity:
					code_lines.append("var _velocity = Vector3(%s, %s, %s)" % velocity_expressions)
					if velocity_local:
						code_lines.append("_velocity = _spawn_basis * _velocity")
					code_lines.append("if _scene is RigidBody3D:")
					code_lines.append("\t_scene.linear_velocity = _velocity")
					code_lines.append("elif _scene.has_method(\"set_velocity\"):")
					code_lines.append("\t_scene.set_velocity(_velocity)")

				if bool(properties.get("projectile", false)):
					var aim := str(properties.get("aim", "forward")).to_lower().replace(" ", "_").replace("-", "_")
					var cfg: Array[String] = [
						"\"speed\": %s" % _num("projectile_speed", 20.0),
						"\"aim\": \"%s\"" % _gd_string(aim),
						"\"aim_group\": \"%s\"" % _gd_string(str(properties.get("aim_group", "")).strip_edges()),
						"\"homing\": %s" % str(bool(properties.get("homing", false))).to_lower(),
						"\"bounces\": %s" % _int_num("bounces", 0),
						"\"follow_ground\": %s" % str(bool(properties.get("follow_ground", false))).to_lower(),
						"\"hit_group\": \"%s\"" % _gd_string(str(properties.get("hit_group", "")).strip_edges()),
						"\"hit_radius\": %s" % _num("hit_radius", 1.0),
						"\"hit_signal\": \"%s\"" % _gd_string(str(properties.get("hit_signal", "")).strip_edges()),
						"\"end_on_hit\": %s" % str(bool(properties.get("end_on_hit", true))).to_lower(),
						"\"forward_axis\": \"%s\"" % _gd_string(axis),
					]
					if bool(properties.get("return_to_thrower", false)):
						cfg.append("\"return\": true")
						if bool(properties.get("return_after_distance", false)):
							cfg.append("\"return_distance\": %s" % _num("return_distance", 8.0))
						else:
							cfg.append("\"return_distance\": 0.0")  # no distance: the game decides when
						cfg.append("\"return_speed\": %s" % _num("return_speed", 15.0))
						var return_var := str(properties.get("return_when_true", "")).strip_edges()
						if return_var.is_valid_identifier():
							cfg.append("\"return_variable\": \"%s\"" % _gd_string(return_var))
					if not spawn_point_str.is_empty():
						# Fly the way the Spawn Point faces (a marker on a turning mesh).
						cfg.append("\"facing_node\": _spawn_point")
					code_lines.append("# Move it as a projectile; a hit sends the signal to whatever it touched")
					code_lines.append("LBProjectile.launch(self, _scene, {%s})" % ", ".join(cfg))

				# Set up auto-destruction if lifespan > 0
				# FIX (Bug 1): Wait a physics frame before freeing so Jolt can flush area events
				if _is_number_expression("lifespan"):
					# Lifespan is a variable/math: check it when the object is added.
					code_lines.append("# Auto-destroy after Lifespan seconds (0 = never)")
					code_lines.append("var _lifespan = %s" % _num("lifespan"))
					code_lines.append("if _lifespan > 0.0:")
					_append_lifespan_timer(code_lines, "_lifespan", "\t")
				elif lifespan > 0.0:
					code_lines.append("# Auto-destroy after %.2f seconds" % lifespan)
					_append_lifespan_timer(code_lines, "%.2f" % lifespan, "")

				# Only instance real scenes: a missing or non-scene file gives a warning.
				var guarded: Array[String] = []
				guarded.append("var _spawn_resource = load(\"%s\")" % _gd_string(str(spawn_object)))
				guarded.append("if not (_spawn_resource is PackedScene):")
				guarded.append("\tpush_warning(\"Edit Object: '%s' is not a scene (.tscn/.scn) or could not be loaded\")" % _gd_string(str(spawn_object)))
				guarded.append("else:")
				for line in code_lines:
					guarded.append("\t" + line)
				code = "\n".join(guarded)

		"end_object":
			# FIX (Bug 1): Always yield a physics frame before freeing to let Jolt flush
			# area overlap exit events — prevents the ref_count <= 0 Jolt assertion.
			var delayed_code = ("get_tree().create_timer(%s).timeout.connect(func():\n"
				+ "\tawait get_tree().physics_frame\n"
				+ "\tif is_instance_valid(self):\n"
				+ "\t\t%s())")
			# Stop this node's logic right away so its chains can't fire again
			# (and e.g. drop a second item) while it waits to be removed.
			var immediate_code = "set_process(false)\nset_physics_process(false)\nawait get_tree().physics_frame\nif is_instance_valid(self):\n\t%s()" % end_mode
			if _is_number_expression("end_delay"):
				# End Delay is a variable/math: choose delayed or immediate removal at runtime.
				code = "var _end_delay = %s\nif _end_delay > 0.0:\n%s\nelse:\n%s" % [
					_num("end_delay"),
					_indent(delayed_code % ["_end_delay", end_mode]),
					_indent(immediate_code)]
			elif end_delay > 0.0:
				# Delayed removal: timer fires, then wait one physics frame
				code = delayed_code % ["%.2f" % end_delay, end_mode]
			else:
				# Immediate removal: still defer past the physics step
				code = immediate_code

		"replace_mesh":
			# Swap the mesh on this object's MeshInstance3D
			if mesh_path.is_empty():
				code = "pass # No mesh path set"
			else:
				code = "var _mesh_instance = get_node_or_null(\"MeshInstance3D\")\nif _mesh_instance is MeshInstance3D:\n\t_mesh_instance.mesh = load(\"%s\")\nelse:\n\tpush_warning(\"Edit Object: no child MeshInstance3D named 'MeshInstance3D' to replace the mesh on\")" % _gd_string(str(mesh_path))

		_:
			code = "pass # Unknown edit type"

	var result := {"actuator_code": code}
	if edit_type == "add_object" and (bool(properties.get("projectile", false)) or str(properties.get("placement", "spawn_point")).to_lower().replace(" ", "_") in ["in_front", "behind"]):
		result["member_vars"] = [PROJECTILE_CONST] as Array[String]
	return result

## Free the spawned object (_scene) after delay_code seconds, waiting a physics
## frame first so Jolt can flush area events.
func _append_lifespan_timer(code_lines: Array[String], delay_code: String, indent: String) -> void:
	code_lines.append(indent + "var _spawned_ref = weakref(_scene)")
	code_lines.append(indent + "get_tree().create_timer(%s).timeout.connect(func():" % delay_code)
	code_lines.append(indent + "\tawait get_tree().physics_frame")
	code_lines.append(indent + "\tvar _expired_object = _spawned_ref.get_ref()")
	code_lines.append(indent + "\tif is_instance_valid(_expired_object):")
	code_lines.append(indent + "\t\t_expired_object.queue_free())")


func _indent(code: String) -> String:
	return "\t" + code.replace("\n", "\n\t")


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Add, remove, or replace objects in the scene at runtime.\nUseful for spawning enemies, projectiles, or swapping meshes.\nAdd Object can drop the object behind this node or put it in front, and move it as a projectile (bullets, fireballs, thrown items, traps) that sends a signal to whatever it hits.",
		"placement": "Where the new object appears.\nSpawn Point: at Spawn Point (or this node if blank).\nIn Front / Behind: Spawn Distance in front of or behind this node (a dropped trap, a thrown item).",
		"spawn_distance": "How far in front or behind it appears.",
		"forward_axis": "Which way this node faces (for In Front, Behind and projectiles). Godot's forward is -Z.",
		"projectile": "Launch the object: bullets, fireballs, arrows, thrown items, grenades. Shows the speed, velocity, aim and hit settings.",
		"projectile_speed": "Moves it by itself in a straight line (or homing), units per second, ignoring gravity. 0 = it doesn't move by itself: it stays put (a dropped trap) or flies by its Velocity (a RigidBody3D grenade).",
		"aim": "Forward: the way the Spawn Point faces (or this node, with no Spawn Point). Put the Spawn Point on the part that turns, such as the character's mesh.\nLock-On Target: at this node's Lock-On target (forward if none).\nNearest In Group: at the closest node in Aim Group.",
		"aim_group": "Group to aim at with Nearest In Group, e.g. enemies.",
		"homing": "Keep turning toward the target while it flies.",
		"bounces": "How many times it bounces off walls before it breaks. 0 = it breaks on the first wall.",
		"follow_ground": "Stay on the ground (slides over slopes and bumps) instead of flying straight.",
		"hit_group": "Group of the things it can hit, e.g. enemies or racers. It can hit this node too, after half a second.",
		"hit_radius": "How close something has to get to be hit. Bumping into the collision shape of something in Hit Group is always a hit too.",
		"hit_signal": "Signal sent to what it hits (its Signal Receive trigger reacts). This node is the sender, so Reply To Sender can give it points.",
		"end_on_hit": "Remove the object when it hits something. Off: it keeps going and can hit others (each one once).",
		"return_to_thrower": "Boomerang: it flies back to this node and disappears when caught. It comes back when it hits something in Hit Group or a wall, or when Return When True turns true (then hits and walls don't turn it back), or after Return Distance if that's ticked. It hits each thing once per throw, never hits this node, and flies back over walls so it can't get stuck. Keep Lifespan at 0 (or long enough for the trip back).",
		"return_after_distance": "Off (default): no distance limit. It comes back when Return When True turns true (or, without a variable, when it hits something or a wall).\nOn: it also turns back by itself after Return Distance.",
		"return_distance": "How far it flies before turning back by itself. A number, variable or math.",
		"return_speed": "How fast it flies back to this node, in units per second. Works for every projectile: straight-flying ones, ones thrown by physics (a RigidBody3D with a Velocity: its physics is frozen while it flies home) and ones that don't move by themselves (a dropped trap or turret). A number, variable or math, e.g. return_speed to change it during the game.",
		"return_when_true": "Optional bool variable on this node (or a global). The projectile flies back as soon as it is true, e.g. Input (Just Pressed) -> Modify Variable call_back = true. While waiting for it, hits don't turn it back (each thing is hit once), a straight-flying one stops at a wall and waits, and a physics one keeps bouncing and rolling. With Return After Distance on, it also turns back at that distance.\nThe variable is set to false when the projectile is thrown and again when it is caught. Set Lifespan to 0, or it may vanish while waiting.",
		"edit_type": "Action: Add Object (instance scene), End Object (remove), or Replace Mesh.",
		"end_mode": "How to end the object: Queue Free (deferred) or Free (immediate).",
		"mesh_path": "Path to the mesh resource to swap in (for Replace Mesh).",
		"velocity_x": "Projectile: a starting push along X for a physics object (RigidBody3D), so gravity can curve it (a grenade, a ball). Set Speed to 0 when you use it: Speed moves the object by itself in a straight line instead. Accepts a number, a variable, or math (for example: speed * 2).",
		"velocity_y": "Projectile: a starting push along Y (up) for a RigidBody3D, e.g. to throw it in an arc. Set Speed to 0 when you use it.",
		"velocity_z": "Projectile: a starting push along Z for a RigidBody3D. With Velocity Local on, -Z is the way the spawn point faces. Set Speed to 0 when you use it.",
		"velocity_local": "Projectile: the velocity is relative to the spawn point's facing (so -Z is forward), not the world.",
	}
