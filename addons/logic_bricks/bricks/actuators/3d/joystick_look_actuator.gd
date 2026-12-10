@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Joystick Look Actuator - the controller version of Mouse > Mouse Look.
## Turns objects from a gamepad stick (or four Input Map actions) with the same
## targets, invert, limits and rotation-axis options as Mouse Look.
##
## The difference from the mouse: a mouse reports how far it MOVED since last
## frame, so Mouse Look turns by that amount. A stick reports where it is HELD,
## so Joystick Look turns at a speed (degrees per second) while it is held.
## Use it next to Mouse Look (same Always trigger) to support both.

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Joystick Look"


func _initialize_properties() -> void:
	properties = {
		"input_source": "right_stick",  # right_stick, left_stick, input_map_actions
		"device": 0,                    # joypad index, 0 = first controller
		"look_left_action": "",
		"look_right_action": "",
		"look_up_action": "",
		"look_down_action": "",
		"deadzone": 0.15,
		"response_curve": 1.0,          # 1 = linear, 2 = finer aim near the center
		"use_x_axis": true,
		"use_y_axis": true,
		"x_target": "self",
		"y_target": "self",
		"x_speed": 150.0,               # degrees per second at full tilt
		"y_speed": 100.0,
		"x_invert": false,
		"y_invert": false,
		"x_min_degrees": 0.0,           # 0 = no limit
		"x_max_degrees": 0.0,           # 0 = no limit
		"y_min_degrees": -90.0,
		"y_max_degrees": 90.0,
		"x_rotation_axis": "y",
		"y_rotation_axis": "x",
		"x_use_local": false,
		"y_use_local": false,
		"enable_physics_interpolation": true,
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "input_source",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Right Stick,Left Stick,Input Map Actions",
			"default": "right_stick"
		},
		{"name": "device", "type": TYPE_INT, "default": 0, "visible_if": {"input_source": ["right_stick", "left_stick"]}},
		{"name": "look_left_action", "type": TYPE_STRING, "default": "", "placeholder": "Input Map action", "input_action_picker": true, "visible_if": {"input_source": "input_map_actions"}},
		{"name": "look_right_action", "type": TYPE_STRING, "default": "", "placeholder": "Input Map action", "input_action_picker": true, "visible_if": {"input_source": "input_map_actions"}},
		{"name": "look_up_action", "type": TYPE_STRING, "default": "", "placeholder": "Input Map action", "input_action_picker": true, "visible_if": {"input_source": "input_map_actions"}},
		{"name": "look_down_action", "type": TYPE_STRING, "default": "", "placeholder": "Input Map action", "input_action_picker": true, "visible_if": {"input_source": "input_map_actions"}},
		{"name": "deadzone", "type": TYPE_FLOAT, "default": 0.15},
		{"name": "response_curve", "type": TYPE_FLOAT, "default": 1.0},
		{"name": "enable_physics_interpolation", "type": TYPE_BOOL, "default": true},
		{"name": "use_x_axis", "type": TYPE_BOOL, "default": true},
		{"name": "use_y_axis", "type": TYPE_BOOL, "default": true},
		{
			"name": "x_target",
			"type": TYPE_STRING,
			"default": "self",
			"node_reference": true,
			"node_picker_scope": "children",
			"accepted_node_types": ["Node3D"]
		},
		{
			"name": "y_target",
			"type": TYPE_STRING,
			"default": "self",
			"node_reference": true,
			"node_picker_scope": "children",
			"accepted_node_types": ["Node3D"]
		},
		{"name": "x_speed", "type": TYPE_FLOAT, "default": 150.0},
		{"name": "y_speed", "type": TYPE_FLOAT, "default": 100.0},
		{"name": "x_invert", "type": TYPE_BOOL, "default": false},
		{"name": "y_invert", "type": TYPE_BOOL, "default": false},
		{"name": "x_min_degrees", "type": TYPE_FLOAT, "default": 0.0},
		{"name": "x_max_degrees", "type": TYPE_FLOAT, "default": 0.0},
		{"name": "y_min_degrees", "type": TYPE_FLOAT, "default": -90.0},
		{"name": "y_max_degrees", "type": TYPE_FLOAT, "default": 90.0},
		{"name": "x_rotation_axis", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "X,Y,Z", "default": "y"},
		{"name": "y_rotation_axis", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "X,Y,Z", "default": "x"},
		{"name": "x_use_local", "type": TYPE_BOOL, "default": false},
		{"name": "y_use_local", "type": TYPE_BOOL, "default": false},
	]


func get_field_visibility_rules(_context_node: Node) -> Dictionary:
	var shown := {}
	var use_x := bool(properties.get("use_x_axis", true))
	var use_y := bool(properties.get("use_y_axis", true))
	for field in ["x_target", "x_speed", "x_invert", "x_min_degrees", "x_max_degrees", "x_rotation_axis", "x_use_local"]:
		shown[field] = use_x
	for field in ["y_target", "y_speed", "y_invert", "y_min_degrees", "y_max_degrees", "y_rotation_axis", "y_use_local"]:
		shown[field] = use_y
	return shown


## Same as Mouse Look: turning happens on physics ticks, so physics
## interpolation keeps it smooth on high refresh rate screens.
func get_required_project_settings() -> Dictionary:
	if bool(properties.get("enable_physics_interpolation", true)):
		return {"physics/common/physics_interpolation": true}
	return {}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	if not bool(properties.get("use_x_axis", true)) and not bool(properties.get("use_y_axis", true)):
		warnings.append("Turn on Use X Axis or Use Y Axis, or this action does nothing.")
	if _source() == "input_map_actions":
		var count := 0
		for key in ["look_left_action", "look_right_action", "look_up_action", "look_down_action"]:
			if not str(properties.get(key, "")).strip_edges().is_empty():
				count += 1
		if count < 2:
			warnings.append("Select at least two look actions (for example Look Left and Look Right).")
	return warnings


func _source() -> String:
	return str(properties.get("input_source", "right_stick")).to_lower().replace(" ", "_")


const JOY_LOOK_METHODS := """
func _logic_joy_look_shape(stick: Vector2, deadzone: float, curve: float) -> Vector2:
	# Radial deadzone, then rescale so the stick still reaches full speed,
	# then the response curve (1 = linear, 2 = finer aim near the center).
	var strength := stick.length()
	if strength < 0.0001 or strength <= deadzone:
		return Vector2.ZERO
	var shaped := clampf((strength - deadzone) / maxf(0.0001, 1.0 - deadzone), 0.0, 1.0)
	return stick / strength * pow(shaped, maxf(0.1, curve))


func _logic_joy_look_target(path: String) -> Node3D:
	var target = _lb_find_target(path)
	return target as Node3D if target is Node3D else null
"""


func _action_strength(key: String) -> String:
	var action := str(properties.get(key, "")).strip_edges()
	if action.is_empty():
		return "0.0"
	return "Input.get_action_raw_strength(\"%s\")" % _gd_string(action)


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var label := _unique_label(chain_name)
	var stick_var := "_joy_look_%s" % label
	var source := _source()
	var use_x := bool(properties.get("use_x_axis", true))
	var use_y := bool(properties.get("use_y_axis", true))
	var code_lines: Array[String] = []

	code_lines.append("# Joystick look rotation")
	match source:
		"input_map_actions":
			code_lines.append("var %s := Vector2(%s - %s, %s - %s)" % [stick_var,
				_action_strength("look_right_action"), _action_strength("look_left_action"),
				_action_strength("look_down_action"), _action_strength("look_up_action")])
		_:
			var device := _int_num("device", 0)
			var axis_x := "JOY_AXIS_LEFT_X" if source == "left_stick" else "JOY_AXIS_RIGHT_X"
			var axis_y := "JOY_AXIS_LEFT_Y" if source == "left_stick" else "JOY_AXIS_RIGHT_Y"
			code_lines.append("var %s := Vector2(Input.get_joy_axis(%s, %s), Input.get_joy_axis(%s, %s))" % [stick_var, device, axis_x, device, axis_y])
	code_lines.append("%s = _logic_joy_look_shape(%s, %s, %s)" % [stick_var, stick_var, _num("deadzone", 0.15, 3), _num("response_curve", 1.0, 3)])

	if not use_x and not use_y:
		code_lines.append("pass")
	else:
		# Skip target lookups entirely while the stick is centered.
		code_lines.append("if %s != Vector2.ZERO:" % stick_var)
		if use_x:
			_append_axis(code_lines, "x", stick_var)
		if use_y:
			_append_axis(code_lines, "y", stick_var)

	var result := {
		"actuator_code": "\n".join(code_lines),
		"methods": [JOY_LOOK_METHODS],
		"ready_code": [],
	}
	if bool(properties.get("enable_physics_interpolation", true)):
		result["ready_code"].append("physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON")
		result["ready_code"].append("if not get_tree().physics_interpolation: push_warning(\"Joystick Look: turn on Project Settings > Physics > Common > Physics Interpolation (Apply Code does this) for smooth turning.\")")
	return result


## One look axis. Mirrors Mouse Look: X limits are a separate min and max
## (each 0 = no limit); Y limits clamp between min and max (both 0 = no limit).
func _append_axis(lines: Array[String], axis: String, stick_var: String) -> void:
	var target := str(properties.get("%s_target" % axis, "self")).strip_edges()
	if target.is_empty():
		target = "self"
	var rot_axis := str(properties.get("%s_rotation_axis" % axis, "y" if axis == "x" else "x")).to_lower()
	if not rot_axis in ["x", "y", "z"]:
		rot_axis = "y" if axis == "x" else "x"
	var use_local := bool(properties.get("%s_use_local" % axis, false))
	var invert := bool(properties.get("%s_invert" % axis, false))
	var speed := _num("%s_speed" % axis, 150.0 if axis == "x" else 100.0, 3)
	var mult := 1.0 if invert else -1.0
	var rot_var := "_%s_rotation" % axis
	var target_var := "_j%s_target" % axis

	lines.append("\t# %s axis (%s) stick" % [axis.to_upper(), "horizontal" if axis == "x" else "vertical"])
	var indent := "\t"
	var prefix := ""
	if target != "self":
		lines.append("\tvar %s = _logic_joy_look_target(\"%s\")" % [target_var, _gd_string(target)])
		lines.append("\tif %s:" % target_var)
		indent = "\t\t"
		prefix = target_var + "."
	lines.append("%sif not is_zero_approx(%s.%s):" % [indent, stick_var, axis])
	indent += "\t"
	lines.append("%svar %s = %s.%s * %s * _delta * %.1f" % [indent, rot_var, stick_var, axis, speed, mult])

	var axis_index: String = {"x": "0", "y": "1", "z": "2"}[rot_axis]
	var min_key := "%s_min_degrees" % axis
	var max_key := "%s_max_degrees" % axis
	var min_default := 0.0 if axis == "x" else -90.0
	var max_default := 0.0 if axis == "x" else 90.0
	var min_lit = _literal_number(min_key, min_default)
	var max_lit = _literal_number(max_key, max_default)
	var min_code := _num(min_key, min_default, 2)
	var max_code := _num(max_key, max_default, 2)

	if axis == "x":
		if min_lit == null or max_lit == null or min_lit != 0.0 or max_lit != 0.0:
			lines.append("%svar _current_rot = %srotation_degrees[%s]" % [indent, prefix, axis_index])
			lines.append("%svar _new_rot = _current_rot + %s" % [indent, rot_var])
			_append_limit(lines, indent, "max", min_lit, min_code, "_min_deg")
			_append_limit(lines, indent, "min", max_lit, max_code, "_max_deg")
			lines.append("%s%s = _new_rot - _current_rot" % [indent, rot_var])
	else:
		var limit_indent := indent
		var has_limits: bool = min_lit != 0.0 or max_lit != 0.0
		if min_lit == null or max_lit == null:
			lines.append("%svar _min_deg = %s" % [limit_indent, min_code])
			lines.append("%svar _max_deg = %s" % [limit_indent, max_code])
			lines.append("%sif _min_deg != 0.0 or _max_deg != 0.0:" % limit_indent)
			limit_indent += "\t"
			min_code = "_min_deg"
			max_code = "_max_deg"
			has_limits = true
		if has_limits:
			lines.append("%svar _current_rot = %srotation_degrees[%s]" % [limit_indent, prefix, axis_index])
			lines.append("%svar _new_rot = clamp(_current_rot + %s, %s, %s)" % [limit_indent, rot_var, min_code, max_code])
			lines.append("%s%s = _new_rot - _current_rot" % [limit_indent, rot_var])

	var axis_vector: String = {"x": "Vector3.RIGHT", "y": "Vector3.UP", "z": "Vector3.BACK"}[rot_axis]
	# Don't touch the transform on a zero/clamped turn (keeps physics interpolation clean).
	lines.append("%sif not is_zero_approx(%s):" % [indent, rot_var])
	if use_local:
		lines.append("%s\t%srotate_object_local(%s, deg_to_rad(%s))" % [indent, prefix, axis_vector, rot_var])
	else:
		lines.append("%s\t%srotate(%s, deg_to_rad(%s))" % [indent, prefix, axis_vector, rot_var])


## A literal 0 means no limit (nothing added); a variable/math limit is
## checked at runtime (0 = no limit). op is "max" for a minimum, "min" for a maximum.
func _append_limit(lines: Array[String], indent: String, op: String, literal, code: String, var_name: String) -> void:
	if literal == null:
		lines.append("%svar %s = %s" % [indent, var_name, code])
		lines.append("%sif %s != 0.0:" % [indent, var_name])
		lines.append("%s\t_new_rot = %s(_new_rot, %s)" % [indent, op, var_name])
	elif literal != 0.0:
		lines.append("%s_new_rot = %s(_new_rot, %s)" % [indent, op, code])


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Controller version of Mouse Look: turns objects with a gamepad stick. Put it on an Always trigger, next to Mouse (Mouse Look) to support both mouse and controller.",
		"input_source": "Right Stick / Left Stick: read the stick directly from the controller.\nInput Map Actions: use four Input Map actions instead (works with any controller, and with keys too).",
		"device": "Controller number. 0 = the first connected controller. Use 1, 2... for split-screen players.",
		"look_left_action": "Input Map action that turns left, e.g. a Right Stick Left axis event.",
		"look_right_action": "Input Map action that turns right.",
		"look_up_action": "Input Map action that looks up.",
		"look_down_action": "Input Map action that looks down.",
		"deadzone": "How far the stick must move before the view turns (0 to 1). Stops drift from a worn stick. 0.1 to 0.2 suits most controllers.",
		"response_curve": "1 = linear. Higher (try 2) turns slowly when the stick is pushed a little, for precise aiming, and still reaches full speed at full tilt.",
		"enable_physics_interpolation": "Turn on physics interpolation in Project Settings (done when you press Apply Code) for smooth turning, the same as Mouse Look.",
		"use_x_axis": "Turn left/right from the stick's horizontal movement.",
		"use_y_axis": "Look up/down from the stick's vertical movement.",
		"x_target": "Node turned left/right. Usually self (the player body).",
		"y_target": "Node tilted up/down. Usually the Camera3D (or a head node) under the player.",
		"x_speed": "Turn speed in degrees per second with the stick pushed all the way. Accepts numbers, variables, or math.",
		"y_speed": "Look up/down speed in degrees per second with the stick pushed all the way.",
		"x_invert": "Invert left/right.",
		"y_invert": "Invert up/down (flight-style controls).",
		"x_min_degrees": "Smallest left/right angle. 0 = no limit.",
		"x_max_degrees": "Largest left/right angle. 0 = no limit.",
		"y_min_degrees": "How far down you can look, in degrees.",
		"y_max_degrees": "How far up you can look, in degrees.",
		"x_rotation_axis": "Which axis of the target turns for left/right. Y for a normal first person body.",
		"y_rotation_axis": "Which axis of the target turns for up/down. X for a normal first person camera.",
		"x_use_local": "Turn around the target's own axis instead of the world axis.",
		"y_use_local": "Turn around the target's own axis instead of the world axis.",
	}
