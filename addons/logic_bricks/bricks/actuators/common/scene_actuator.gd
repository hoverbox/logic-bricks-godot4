@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Scene Actuator - Restart or change scenes
## Similar to UPBGE's Scene actuator
## Set Scene can pick an Entry Point: the name of a node in the new scene where
## the player arrives (the player needs Teleport > Scene Entry Point).

const RUNTIME_CONST := "const LBWorld = preload(\"res://addons/logic_bricks/runtime/world_state.gd\")"

## Shared runtime helper (identical text in every Scene brick, written once).
## The pending latch lives on the SceneTree with an expiry time, so it can never
## block scene changes forever if this node is freed while waiting.
const SCENE_CHANGE_METHOD := """func _lb_scene_change(scene_path: String, entry_point: String, delay: float, reload: bool) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var now := Time.get_ticks_msec()
	if tree.has_meta("_lb_scene_change_until") and now < int(tree.get_meta("_lb_scene_change_until")):
		return  # a scene change is already on its way
	tree.set_meta("_lb_scene_change_until", now + int(maxf(delay, 0.0) * 1000.0) + 1000)
	if delay > 0.0:
		await tree.create_timer(delay).timeout
	if not reload:
		LBWorld.set_entry_point(tree, entry_point)
	var error := tree.reload_current_scene() if reload else tree.change_scene_to_file(scene_path)
	tree.remove_meta("_lb_scene_change_until")  # committed (or failed): the next scene may change again
	if error != OK:
		push_warning("Scene Actuator: could not %s (error %d)" % ["reload the scene" if reload else "change to '" + scene_path + "'", error])"""


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Scene"


func _initialize_properties() -> void:
	properties = {
		"mode": "restart",        # restart, set_scene
		"scene_path": "",         # Path to scene file for set_scene mode
		"entry_point": "",        # Node name in the new scene where the player arrives
		"delay": 0.0               # Seconds to wait before changing/restarting scene
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Restart,Set Scene",
			"default": "restart"
		},
		{
			"name": "scene_path", "required": true, "required_label": "a scene", "required_if": {"mode": "set_scene"},
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_FILE,
			"hint_string": "*.tscn,*.scn",
			"default": ""
		},
		{
			"name": "entry_point",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "Node in the new scene, e.g. FromCave",
			"visible_if": {"mode": "set_scene"}
		},
		{
			"name": "delay",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,60.0,0.1,or_greater",
			"default": 0.0
		}
	]


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var mode = properties.get("mode", "restart")

	# Normalize mode
	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")

	# Hide scene_path when mode is restart
	for child in _get_field_names():
		if true:
			var prop_name = child
			if prop_name == "scene_path":
				shown[child] = (mode == "set_scene")
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var mode = properties.get("mode", "restart")
	var scene_path = properties.get("scene_path", "")
	var entry_point = str(properties.get("entry_point", "")).strip_edges()
	# A variable/math delay always uses the timer (never below 0 seconds).
	var delay_number = _literal_number("delay", 0.0)
	var use_timer: bool = delay_number == null or delay_number > 0.0
	var delay := "maxf(%s, 0.0)" % _num("delay") if delay_number == null else "%.2f" % maxf(delay_number, 0.0)

	# Normalize mode
	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")


	var code_lines: Array[String] = []
	var member_vars: Array[String] = []

	# Every change goes through _lb_scene_change(): one pending change at a time
	# (a held trigger no longer queues a new delayed change every frame), the
	# entry point is applied when the change actually happens, and errors from
	# change_scene/reload are reported.
	var methods: Array[String] = []
	match mode:
		"restart":
			code_lines.append("# Restart current scene")
			code_lines.append("_lb_scene_change(\"\", \"\", %s, true)" % (delay if use_timer else "0.0"))
			member_vars.append(RUNTIME_CONST)
			methods.append(SCENE_CHANGE_METHOD)

		"set_scene":
			if scene_path.is_empty():
				code_lines.append("push_warning(\"Scene Actuator: No scene path specified\")")
			else:
				member_vars.append(RUNTIME_CONST)
				methods.append(SCENE_CHANGE_METHOD)
				if entry_point.is_empty():
					code_lines.append("# No entry point: the player stays where it was placed in the new scene")
				else:
					code_lines.append("# The player arrives at '%s' in the new scene (Teleport > Scene Entry Point)" % _gd_string(entry_point))
				code_lines.append("# Change to specified scene")
				code_lines.append("_lb_scene_change(\"%s\", \"%s\", %s, false)" % [_gd_string(str(scene_path)), _gd_string(entry_point), delay if use_timer else "0.0"])

		_:
			code_lines.append("push_warning(\"Scene Actuator: Unknown mode '%s'\")" % _gd_string(str(mode)))

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars,
		"methods": methods,
	}

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Changes or manages scenes.\nCan switch to a new scene or reload the current one.",
		"scene_path": "Path to the .tscn file to load (for Change Scene).",
		"entry_point": "Name of a node in the new scene where the player arrives, for example a Marker3D named FromCave.\nThe player needs a Teleport action set to Scene Entry Point (trigger it with Always).\nPut the marker a step inside the room, not on the door that leads back, or the player is sent straight back.\nLeave blank to keep the player where it was placed. Restart keeps the last entry point, so the player respawns at the room's entrance.",
		"delay": "Seconds to wait before changing or restarting the scene.",
	}
