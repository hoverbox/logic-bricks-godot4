@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Input Trigger - Detects input via Godot's Input Map actions
## Works with keyboard, gamepad, mouse buttons, or any device mapped to actions
## Configure actions in Project > Project Settings > Input Map
##
## Modes:
##   Pressed/Just Pressed/Just Released: Boolean input (button-style)
##   Any Pressed/Any Just Pressed/Any Just Released: Checks every action in the Input Map
##   Axis: Reads two opposing actions as a -1 to 1 value and stores it in a variable


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Input"


func _initialize_properties() -> void:
	properties = {
		"input_mode": "pressed",     # pressed, just_pressed, just_released, any_pressed, any_just_pressed, any_just_released, axis
		"action_name": "",           # Button modes: Input Map action name
		"negative_action": "",       # Axis mode: action for -1 direction
		"positive_action": "",       # Axis mode: action for +1 direction
		"invert": false,             # Flip the result
		"store_in": "",              # Variable name to store the value (-1 to 1)
		"deadzone": 0.1,             # Ignore values smaller than this
		"repeat_every": "0.0",       # Pressed modes: fire rate in seconds (0 = every frame). Number or variable name
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "input_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Pressed,Just Pressed,Just Released,Any Pressed,Any Just Pressed,Any Just Released,Axis",
			"default": "pressed"
		},
		{
			"name": "action_name", "required": true, "required_label": "an Input action", "required_if": {"input_mode": ["pressed", "just_pressed", "just_released"]},
			"type": TYPE_STRING,
			"input_action_picker": true,
			"default": ""
		},
		{
			"name": "negative_action", "required": true, "required_label": "a negative Input action", "required_if": {"input_mode": "axis"},
			"type": TYPE_STRING,
			"input_action_picker": true,
			"default": ""
		},
		{
			"name": "positive_action", "required": true, "required_label": "a positive Input action", "required_if": {"input_mode": "axis"},
			"type": TYPE_STRING,
			"input_action_picker": true,
			"default": ""
		},
		{
			"name": "invert",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "store_in",
			"type": TYPE_STRING,
			"default": "",
			"variable_picker": true
		},
		{
			"name": "deadzone",
			"type": TYPE_FLOAT,
			"default": 0.1
		},
		{
			"name": "repeat_every",
			"type": TYPE_STRING,
			"default": "0.0"
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Detects input actions from Project > Input Map.\nSupports button presses, any-action checks, and analog joystick axis input.",
		"input_mode": "Pressed: active while held (use Repeat Every for a fire rate)\nJust Pressed: one frame on press\nJust Released: one frame on release\nAny Pressed: active when any action in the Input Map is held\nAny Just Pressed: one frame when any Input Map action is pressed\nAny Just Released: one frame when any Input Map action is released\nAxis: joystick/WASD axis value (-1 to 1)",
		"action_name": "Type an Input Map action name or choose one from the dropdown. Project-created actions are listed first, followed by Godot's built-in actions. Ignored by Any modes.",
		"negative_action": "Input Map action for the -1 direction.\nExample: 'move_left', 'move_forward', 'look_down'\nMust match an action in Project > Input Map.",
		"positive_action": "Input Map action for the +1 direction.\nExample: 'move_right', 'move_back', 'look_up'\nMust match an action in Project > Input Map.",
		"invert": "Invert the sensor result.\nButton modes: active when action is NOT pressed.\nAny modes: active when no Input Map action matches.\nAxis mode: active when the axis is NOT moved past the deadzone.",
		"store_in": "Variable name to store the axis value (-1.0 to 1.0).\nCreate this variable in the Variables tab.\nThen use it in a Motion actuator field (e.g. 'up * speed').",
		"deadzone": "Ignore stick values smaller than this.\nPrevents drift from loose joysticks.\n0.1 is a good default.",
		"repeat_every": "Fire rate while held, in seconds.\n0 = active every frame while held (normal Pressed).\nAbove 0 = active for one frame right away, then once every this many seconds while held.\nAlso acts as a cooldown, so tapping can't fire faster.\nExample: 0.2 = 5 shots per second.\nIgnored when Invert is on.\nAccepts a number (0.2) or a variable name (fire_rate).",
	}


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var input_mode = properties.get("input_mode", "pressed")

	# Normalize
	if typeof(input_mode) == TYPE_STRING:
		input_mode = input_mode.to_lower().replace(" ", "_")

	var is_button = input_mode in ["pressed", "just_pressed", "just_released"]
	var is_axis = (input_mode == "axis")
	var is_held = input_mode in ["pressed", "any_pressed"]

	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"action_name":
					shown[child] = is_button
				"negative_action", "positive_action", "store_in", "deadzone":
					shown[child] = is_axis
				"invert":
					shown[child] = true  # Invert is useful for all input modes
				"repeat_every":
					shown[child] = is_held  # A fire rate only makes sense while a button is held (ignored when Invert is on)
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var input_mode = properties.get("input_mode", "pressed")

	# Normalize input_mode
	if typeof(input_mode) == TYPE_STRING:
		input_mode = input_mode.to_lower().replace(" ", "_")

	var result: Dictionary
	match input_mode:
		"pressed", "just_pressed", "just_released":
			result = _generate_button_code(input_mode)
		"any_pressed", "any_just_pressed", "any_just_released":
			result = _generate_any_action_code(input_mode)
		"axis":
			result = _generate_axis_code()
		_:
			input_mode = "pressed"
			result = _generate_button_code("pressed")

	if input_mode in ["pressed", "any_pressed"] and not bool(properties.get("invert", false)):
		result = _apply_repeat_every(result, chain_name)
	return result


## Repeat Every: turns a held button into a rate-limited pulse.
## Fires on the first frame the button is down, then once every N seconds
## while held. The timer is a cooldown, so tapping can't beat the rate either.
## The timer is a member variable, so it resets (ready to fire) when a state is entered.
func _apply_repeat_every(result: Dictionary, chain_name: String) -> Dictionary:
	var repeat_val = properties.get("repeat_every", "0.0")
	if _is_literal_zero(repeat_val):
		return result  # Normal Pressed behavior: active every frame while held

	var repeat_expr := _numeric_expr(repeat_val, "0.0", 4)
	var cooldown_var := "_input_cooldown_%s" % chain_name

	var code_lines: Array[String] = []
	# Keep the original detection first (it declares sensor_active), then gate it.
	code_lines.append(str(result.get("sensor_code", "var sensor_active = false")))
	code_lines.append("# Repeat Every: fire rate")
	code_lines.append("if %s > 0.0:" % cooldown_var)
	code_lines.append("\t%s -= _delta" % cooldown_var)
	code_lines.append("if sensor_active:")
	code_lines.append("\tif %s <= 0.0:" % cooldown_var)
	# += keeps the rate steady when a frame overshoots the timer slightly
	code_lines.append("\t\t%s += %s" % [cooldown_var, repeat_expr])
	code_lines.append("\telse:")
	code_lines.append("\t\tsensor_active = false")

	var member_vars: Array[String] = []
	for mv in result.get("member_vars", []):
		member_vars.append(str(mv))
	member_vars.append("var %s: float = 0.0" % cooldown_var)

	return {
		"sensor_code": "\n".join(code_lines),
		"member_vars": member_vars
	}


func _generate_button_code(input_mode: String) -> Dictionary:
	var action_name = str(properties.get("action_name", "")).strip_edges()
	var invert = properties.get("invert", false)
	if action_name.is_empty():
		return {"sensor_code": "var sensor_active = false  # Input action not set"}
	var raw = ""

	match input_mode:
		"pressed":
			raw = "Input.is_action_pressed(\"%s\")" % _gd_string(str(action_name))
		"just_pressed":
			raw = "Input.is_action_just_pressed(\"%s\")" % _gd_string(str(action_name))
		"just_released":
			raw = "Input.is_action_just_released(\"%s\")" % _gd_string(str(action_name))
		_:
			raw = "Input.is_action_pressed(\"%s\")" % _gd_string(str(action_name))

	# Guard with InputMap.has_action so a removed or renamed action never fires
	# (not even when inverted) and doesn't spam errors every tick.
	var has_action := "InputMap.has_action(\"%s\")" % _gd_string(str(action_name))
	var code = "var sensor_active = %s and %s%s" % [has_action, "not " if invert else "", raw]
	return {"sensor_code": code}


func _generate_any_action_code(input_mode: String) -> Dictionary:
	var invert = properties.get("invert", false)
	var method_name = "is_action_pressed"
	match input_mode:
		"any_pressed":
			method_name = "is_action_pressed"
		"any_just_pressed":
			method_name = "is_action_just_pressed"
		"any_just_released":
			method_name = "is_action_just_released"

	var code_lines: Array[String] = []
	code_lines.append("var sensor_active = false")
	code_lines.append("for _lb_input_action in InputMap.get_actions():")
	code_lines.append("\tif Input.%s(_lb_input_action):" % method_name)
	code_lines.append("\t\tsensor_active = true")
	code_lines.append("\t\tbreak")
	if invert:
		code_lines.append("sensor_active = not sensor_active")

	return {"sensor_code": "\n".join(code_lines)}


func _generate_axis_code() -> Dictionary:
	var neg_action = str(properties.get("negative_action", "")).strip_edges()
	var pos_action = str(properties.get("positive_action", "")).strip_edges()
	var store_var = str(properties.get("store_in", "")).strip_edges()
	var invert = properties.get("invert", false)
	var deadzone := _num("deadzone", 0.1)

	if neg_action.is_empty() or pos_action.is_empty():
		return {"sensor_code": "var sensor_active = false  # Axis: actions not set"}

	var axis_expr = "Input.get_axis(\"%s\", \"%s\")" % [_gd_string(str(neg_action)), _gd_string(str(pos_action))]
	var actions_exist = "InputMap.has_action(\"%s\") and InputMap.has_action(\"%s\")" % [_gd_string(str(neg_action)), _gd_string(str(pos_action))]
	var code_lines: Array[String] = []
	# Missing actions read as a centered axis (0.0) and the sensor stays off,
	# even when inverted.
	code_lines.append("var _lb_axis_ok = %s" % actions_exist)
	axis_expr = "(%s if _lb_axis_ok else 0.0)" % axis_expr

	# Axis invert must invert the final boolean sensor result, not the numeric axis.
	# Negating the axis value does not make the sensor inactive because absf(-axis) == absf(axis).
	# This matters for idle logic such as: NOT horizontal AND NOT vertical.
	if not store_var.is_empty():
		code_lines.append("%s = %s" % [store_var, axis_expr])
		code_lines.append("var sensor_active = absf(%s) > %s" % [store_var, deadzone])
	else:
		code_lines.append("var sensor_active = absf(%s) > %s" % [axis_expr, deadzone])

	if invert:
		code_lines.append("sensor_active = _lb_axis_ok and not sensor_active")

	return {"sensor_code": "\n".join(code_lines)}
