@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Vehicle Physics Action - kart driving for a CharacterBody3D: gas, brake and
## reverse, steering, grip, gravity, drifting with a hop and mini-turbo charge,
## and a mesh that tilts to the ground. Use it with Always.
## The body only turns left and right; the Facing Node (the mesh) does the
## tilting, leaning and spinning, the way Lock-On only turns the mesh.
## AI karts use the same brick: Path Follow presses the pedals for them.
## The work is done by runtime/kart.gd (LBKart).

const RUNTIME_CONST := "const LBKart = preload(\"res://addons/logic_bricks/runtime/kart.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "VehiclePhysicsActuator",
		"name": "Vehicle Physics",
		"type": "actuator",
		"category": "Physics",
		"description": "Kart driving: speed, steering, grip, gravity, drifting and mini-turbos. Use with Always.",
		"menu_order": 15,
		"domain": "3d",
		"aliases": ["KartDriveActuator"],
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Vehicle Physics"


func get_compatibility_error(node: Node) -> String:
	return "" if node is CharacterBody3D else "Requires CharacterBody3D"


func _initialize_properties() -> void:
	properties = {
		"can_drive": "",
		"accelerate_action": "ui_up",
		"brake_action": "ui_down",
		"steer_left_action": "ui_left",
		"steer_right_action": "ui_right",
		"max_speed": "20.0",
		"acceleration": "12.0",
		"brake": "30.0",
		"coast_friction": "4.8",
		"reverse_speed": "6.0",
		"turn_rate": "100.0",
		"grip": "8.0",
		"gravity": "30.0",
		"forward_axis": "-z",
		"drift_action": "",
		"hop": "4.0",
		"drift_min_speed": "6.0",
		"drift_tight": "1.4",
		"drift_wide": "0.5",
		"charge_time": "0.8",
		"mini_turbo": true,
		"turbo_strength": "0.35",
		"turbo_time": "0.5",
		"align_to_ground": true,
		"facing_node": "",
		"tilt_speed": "8.0",
		"drift_lean": "20.0",
		"spark_nodes": "",
		"spark_color_1": Color(0.3, 0.6, 1.0),
		"spark_color_2": Color(1.0, 0.55, 0.1),
		"spark_color_3": Color(0.85, 0.3, 1.0),
		"store_speed_in": "",
		"store_drifting_in": "",
		"store_charge_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "controls_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Controls"},
		{"name": "can_drive", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["bool"], "placeholder": "blank = always"},
		{"name": "accelerate_action", "type": TYPE_STRING, "default": "ui_up", "input_action_picker": true},
		{"name": "brake_action", "type": TYPE_STRING, "default": "ui_down", "input_action_picker": true},
		{"name": "steer_left_action", "type": TYPE_STRING, "default": "ui_left", "input_action_picker": true},
		{"name": "steer_right_action", "type": TYPE_STRING, "default": "ui_right", "input_action_picker": true},
		{"name": "driving_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Driving"},
		{"name": "max_speed", "type": TYPE_STRING, "default": "20.0"},
		{"name": "acceleration", "type": TYPE_STRING, "default": "12.0"},
		{"name": "brake", "type": TYPE_STRING, "default": "30.0"},
		{"name": "coast_friction", "type": TYPE_STRING, "default": "4.8"},
		{"name": "reverse_speed", "type": TYPE_STRING, "default": "6.0"},
		{"name": "turn_rate", "type": TYPE_STRING, "default": "100.0"},
		{"name": "grip", "type": TYPE_STRING, "default": "8.0"},
		{"name": "gravity", "type": TYPE_STRING, "default": "30.0"},
		{"name": "forward_axis", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "-Z (Godot Default),+Z,+X,-X", "default": "-z"},
		{"name": "drift_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Drift", "collapsed": true},
		{"name": "drift_action", "type": TYPE_STRING, "default": "", "input_action_picker": true, "placeholder": "blank = no drifting"},
		{"name": "hop", "type": TYPE_STRING, "default": "4.0"},
		{"name": "drift_min_speed", "type": TYPE_STRING, "default": "6.0"},
		{"name": "drift_tight", "type": TYPE_STRING, "default": "1.4"},
		{"name": "drift_wide", "type": TYPE_STRING, "default": "0.5"},
		{"name": "charge_time", "type": TYPE_STRING, "default": "0.8"},
		{"name": "mini_turbo", "type": TYPE_BOOL, "default": true},
		{"name": "turbo_strength", "type": TYPE_STRING, "default": "0.35", "visible_if": {"mini_turbo": true}},
		{"name": "turbo_time", "type": TYPE_STRING, "default": "0.5", "visible_if": {"mini_turbo": true}},
		{"name": "look_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Mesh and Sparks"},
		{"name": "align_to_ground", "type": TYPE_BOOL, "default": true},
		{"name": "facing_node", "label": "Align to Ground Node", "type": TYPE_STRING, "default": "", "placeholder": "the kart mesh, e.g. Body", "node_reference": true, "accepted_node_types": ["Node3D"]},
		{"name": "tilt_speed", "type": TYPE_STRING, "default": "8.0"},
		{"name": "drift_lean", "type": TYPE_STRING, "default": "20.0"},
		{"name": "spark_nodes", "type": TYPE_STRING, "default": "", "placeholder": "optional, e.g. SparkL, SparkR"},
		{"name": "spark_color_1", "type": TYPE_COLOR, "default": Color(0.3, 0.6, 1.0)},
		{"name": "spark_color_2", "type": TYPE_COLOR, "default": Color(1.0, 0.55, 0.1)},
		{"name": "spark_color_3", "type": TYPE_COLOR, "default": Color(0.85, 0.3, 1.0)},
		{"name": "output_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Store In Variables"},
		{"name": "store_speed_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float", "int"], "placeholder": "optional float variable"},
		{"name": "store_drifting_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["bool"], "placeholder": "optional bool variable"},
		{"name": "store_charge_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Drives a kart (a CharacterBody3D): gas, brake/reverse, steering, grip, gravity, drifting with a hop and mini-turbos.\nUse it with Always. Don't use Character Physics on the same node: this brick moves the body itself.\nThe body only turns left and right; the Align to Ground Node (the mesh) tilts to the ground, leans into drifts and spins out.\nAI karts use the same brick, driven by Path Follow (Drive Vehicle Physics).",
		"can_drive": "Optional bool variable (or a condition). While it's false, the pedals and steering do nothing, e.g. until a countdown ends: Timer (Finished) -> Modify Variable (can_drive = true). Blank = always.",
		"accelerate_action": "Input Map action for the gas pedal.",
		"brake_action": "Input Map action for brake. Held while stopped, it reverses.",
		"steer_left_action": "Input Map action that steers left.",
		"steer_right_action": "Input Map action that steers right.",
		"max_speed": "Top speed in units per second. Status Effect Speed Up raises it; Slow Down and Surface Check (grass) lower it.",
		"acceleration": "How fast it gets up to speed (units per second, every second).",
		"brake": "How fast the brake slows it down. Also how fast it drops to a lower top speed (leaving a boost, driving onto grass).",
		"coast_friction": "How fast it slows down when no pedal is pressed (units per second, every second). Low = rolls a long way; high = stops quickly. 4.8 rolls to a stop from 20 in about 4 seconds; try 15-20 for a quick stop.",
		"reverse_speed": "Top speed backwards.",
		"turn_rate": "Degrees per second it turns with the stick all the way over. It can't turn while standing still.",
		"grip": "How quickly the kart goes the way it points. High = on rails; low = slides like ice. Surface Check's Grip Multiplier changes it (dirt slides).",
		"gravity": "How fast it falls when off the ground.",
		"forward_axis": "Which way the body drives. Godot's forward is -Z. Point the kart mesh that way inside the body.",
		"drift_action": "Input Map action for drifting (hold it). Pressing it makes the kart hop; steering while it's held starts a drift. Blank = no drifting.",
		"hop": "How high the kart hops when the drift button is pressed. 0 = no hop.",
		"drift_min_speed": "The kart has to be going at least this fast to drift.",
		"drift_tight": "While drifting, steering into the drift turns this much (x Turn Rate).",
		"drift_wide": "While drifting, steering out of the drift turns this much (x Turn Rate). The kart keeps drifting the same way.",
		"charge_time": "Seconds of drifting for each charge level (1, 2, 3). Steering into the drift charges faster.",
		"mini_turbo": "Letting go of a charged drift gives a Speed Up status effect (check it with Status Effect > Started).",
		"turbo_strength": "How much the mini-turbo raises top speed: 0.35 = 35% faster.",
		"turbo_time": "Seconds of boost per charge level (level 3 = 3 x this).",
		"align_to_ground": "Tilt the Align to Ground Node (the kart mesh) to match slopes, ramps and terrain. Needs the Align to Ground Node set.",
		"facing_node": "The kart's mesh inside this node (e.g. Body). It tilts to match the ground (when Align To Ground is on), leans into drifts and spins when spun out. The physics body itself stays level.",
		"tilt_speed": "How quickly the mesh tilts to a new slope.",
		"drift_lean": "Degrees the mesh turns into a drift.",
		"spark_nodes": "Optional particle nodes inside the kart (comma-separated), e.g. at the back wheels. They emit while a drift is charged, in the level's colour.",
		"spark_color_1": "Spark colour at charge level 1.",
		"spark_color_2": "Spark colour at charge level 2.",
		"spark_color_3": "Spark colour at charge level 3.",
		"store_speed_in": "Optional float variable that gets the speed (units per second; negative when reversing). Use it for a speedometer or engine pitch.",
		"store_drifting_in": "Optional bool variable that is true while drifting.",
		"store_charge_in": "Optional int variable that gets the drift charge level (0 to 3).",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	if node != null and not node is CharacterBody3D:
		warnings.append("Vehicle Physics needs a CharacterBody3D.")
	if node != null and node.has_meta("logic_bricks_graph"):
		var graph = node.get_meta("logic_bricks_graph")
		if str(graph).contains("CharacterActuator"):
			warnings.append("Remove Character Physics from this node: Vehicle Physics moves the body itself.")
	if str(properties.get("facing_node", "")).strip_edges().is_empty():
		warnings.append("Set Align to Ground Node to the kart mesh, so it can tilt to the ground and lean into drifts.")
	for key in ["store_speed_in", "store_drifting_in", "store_charge_in"]:
		var name := str(properties.get(key, "")).strip_edges()
		if not name.is_empty():
			var problem := _destination_identifier_problem(name)
			if not problem.is_empty():
				warnings.append("%s: %s." % [key.capitalize(), problem])
	return warnings


func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray()


func _color_code(key: String, fallback: Color) -> String:
	var color = properties.get(key, fallback)
	if typeof(color) != TYPE_COLOR:
		color = fallback
	return "Color(%.3f, %.3f, %.3f, %.3f)" % [color.r, color.g, color.b, color.a]


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var axis := str(properties.get("forward_axis", "-z")).to_lower().replace(" ", "_").split("_")[0].strip_edges()
	var entries: Array[String] = []
	for key in ["accelerate_action", "brake_action", "steer_left_action", "steer_right_action", "drift_action"]:
		entries.append("\"%s\": \"%s\"" % [key, _gd_string(str(properties.get(key, "")).strip_edges())])
	var numbers := {
		"max_speed": 20.0, "acceleration": 12.0, "brake": 30.0, "coast_friction": 4.8, "reverse_speed": 6.0, "turn_rate": 100.0,
		"grip": 8.0, "gravity": 30.0, "hop": 4.0, "drift_min_speed": 6.0, "drift_tight": 1.4,
		"drift_wide": 0.5, "charge_time": 0.8, "turbo_strength": 0.35, "turbo_time": 0.5,
		"tilt_speed": 8.0, "drift_lean": 20.0,
	}
	for key in numbers:
		entries.append("\"%s\": %s" % [key, _num(key, numbers[key])])
	entries.append("\"forward_axis\": \"%s\"" % _gd_string(axis))
	entries.append("\"mini_turbo\": %s" % str(bool(properties.get("mini_turbo", true))).to_lower())
	entries.append("\"facing_node\": \"%s\"" % _gd_string(str(properties.get("facing_node", "")).strip_edges().trim_prefix("%")))
	entries.append("\"align_to_ground\": %s" % str(bool(properties.get("align_to_ground", true))).to_lower())
	entries.append("\"spark_nodes\": \"%s\"" % _gd_string(str(properties.get("spark_nodes", "")).strip_edges()))
	entries.append("\"spark_color_1\": %s" % _color_code("spark_color_1", Color(0.3, 0.6, 1.0)))
	entries.append("\"spark_color_2\": %s" % _color_code("spark_color_2", Color(1.0, 0.55, 0.1)))
	entries.append("\"spark_color_3\": %s" % _color_code("spark_color_3", Color(0.85, 0.3, 1.0)))

	var can_drive := str(properties.get("can_drive", "")).strip_edges()
	if not can_drive.is_empty():
		entries.append("\"enabled\": bool(%s)" % can_drive)
	var code_lines: Array[String] = ["# Vehicle Physics: drive the kart (runtime/kart.gd)"]
	code_lines.append("LBKart.drive(self, _delta, {%s})" % ", ".join(entries))
	var stores := {
		"store_speed_in": "LBKart.speed(self)",
		"store_drifting_in": "LBKart.is_drifting(self)",
		"store_charge_in": "LBKart.charge_level(self)",
	}
	for key in stores:
		var target := str(properties.get(key, "")).strip_edges()
		if not target.is_empty() and _destination_identifier_problem(target).is_empty():
			code_lines.append("%s = %s" % [target, stores[key]])
	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": [RUNTIME_CONST] as Array[String],
		# Lets other actions know this node's body is moved by Vehicle Physics.
		"ready_code": ["set_meta(\"_lb_character_3d_physics\", true)"] as Array[String],
	}
