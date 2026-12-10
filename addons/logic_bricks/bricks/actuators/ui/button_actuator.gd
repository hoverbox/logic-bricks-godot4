@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Button"

func get_brick_info() -> Dictionary:
	return {
		"class": "UIButtonActuator",
		"name": "Button",
		"type": "actuator",
		"category": "UI",
		"description": "Triggers, toggles, presses, or releases a Button node.",
		"menu_order": 210,
		"domain": "ui"
	}

func _initialize_properties() -> void:
	properties = {"target_node_name": "self", "action": "emit_pressed"}

func get_property_definitions() -> Array:
	return [
		{"name": "target_node_name", "type": TYPE_STRING, "default": "self", "placeholder": "self or Button node name"},
		{"name": "action", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Emit Pressed,Press,Release,Toggle", "default": "emit_pressed"},
	]

func get_tooltip_definitions() -> Dictionary:
	return {"_description": "Controls a BaseButton such as Button, CheckBox, or TextureButton.", "target_node_name": "Use self or type the Button node name.", "action": "Emit Pressed fires the pressed signal. On a toggle button, Press/Release turn it on/off and Toggle flips it. On a normal button, Press clicks it once (button_down, pressed, button_up); Release and Toggle need Toggle Mode."}

func generate_code(node: Node, chain_name: String) -> Dictionary:
	var target_node_name = str(properties.get("target_node_name", "self")).strip_edges()
	var action = str(properties.get("action", "emit_pressed")).to_lower().replace(" ", "_")
	var label = _runtime_unique_label(chain_name)
	var var_name = "_%s" % label
	var member_vars: Array[String] = []
	var code_lines: Array[String] = ["# Button Actuator"]
	code_lines.append("var %s: Node = null" % var_name)
	_append_target_lookup(code_lines, label, target_node_name, var_name)
	_append_target_finder(member_vars)
	code_lines.append("if %s is BaseButton:" % var_name)
	match action:
		"press", "release", "toggle":
			var state_expr = {"press": "true", "release": "false", "toggle": "not %s.button_pressed" % var_name}[action]
			code_lines.append("\tif %s.toggle_mode:" % var_name)
			code_lines.append("\t\t%s.button_pressed = %s" % [var_name, state_expr])
			# Godot ignores button_pressed unless Toggle Mode is on.
			if action == "press":
				code_lines.append("\telse:  # a normal button: Press clicks it once")
				code_lines.append("\t\t%s.emit_signal(\"button_down\")" % var_name)
				code_lines.append("\t\t%s.emit_signal(\"pressed\")" % var_name)
				code_lines.append("\t\t%s.emit_signal(\"button_up\")" % var_name)
			else:
				code_lines.append("\telif not %s.has_meta(\"_lb_btn_toggle_warned\"):" % var_name)
				code_lines.append("\t\t%s.set_meta(\"_lb_btn_toggle_warned\", true)" % var_name)
				code_lines.append("\t\tpush_warning(\"Button Actuator: %s needs Toggle Mode on '\" + str(%s.name) + \"'. Use Press or Emit Pressed to click a normal button.\")" % [action.capitalize(), var_name])
		_: code_lines.append("\t%s.emit_signal(\"pressed\")" % var_name)
	code_lines.append("elif %s:" % var_name)
	code_lines.append("\tpush_warning(\"Button Actuator: target is not a BaseButton\")")
	code_lines.append("else:")
	code_lines.append("\tpush_warning(\"Button Actuator: could not find target node\")")
	return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}
