@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Button Sensor - UI-only sensor for Button/BaseButton nodes.
## The generated code intentionally avoids typed BaseButton assignment so the
## Logic Bricks script can safely live on a Control container.

func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Button"

func get_brick_info() -> Dictionary:
	return {
		"class": "UIButtonSensor",
		"name": "Button",
		"type": "sensor",
		"category": "UI",
		"description": "Detects when a Button is pressed, toggled, hovered, or focused.",
		"menu_order": 5,
		"domain": "ui"
	}

func serialize() -> Dictionary:
	var data = super.serialize()
	var info = get_brick_info()
	if typeof(info) == TYPE_DICTIONARY and info.has("class"):
		data["type"] = str(info["class"])
	return data

func _initialize_properties() -> void:
	properties = {
		"target_node_name": "",
		"event": "just_pressed",
		"store_pressed": ""
	}

func get_property_definitions() -> Array:
	return [
		{"name": "target_node_name", "type": TYPE_STRING, "default": ""},
		{"name": "event", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Just Pressed,Pressed,Just Released,Hovering,Focused,Toggled On,Toggled Off", "default": "just_pressed"},
		{"name": "store_pressed", "type": TYPE_STRING, "default": "", "variable_picker": true},
	]

func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings = super.get_configuration_warnings(node)
	var target_node_name = str(properties.get("target_node_name", "")).strip_edges()
	if target_node_name.is_empty() and not node is BaseButton:
		warnings.append("Select or enter a Button node name, or attach these Logic Bricks directly to a Button node.")
	return warnings


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Detects UI button state from a Button node. Leave Target Node Name blank to use self only when this Logic Bricks graph is on the Button itself.",
		"target_node_name": "Button node name to check. Leave blank to check the selected node itself.",
		"event": "Just Pressed fires once per press (mouse, touch, keyboard/gamepad, a pressed signal sent by a Button action, or a toggle button switched on by code). Just Released fires once when it is let go. Pressed is on while the button is held. Hovering and Focused check UI state. Toggled modes require a toggle button.",
		"store_pressed": "Optional variable name to store the button's current pressed/toggle state."
	}

## Each trigger keeps its own signal connection and press/release counters, so
## several triggers watching one button all see the same press. Kept across state
## changes so the connection is not lost and a held button isn't counted again.
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_lb_btn_*"])


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var target_node_name = str(properties.get("target_node_name", "")).strip_edges()
	var event = str(properties.get("event", "just_pressed")).to_lower().replace(" ", "_")
	var store_pressed = str(properties.get("store_pressed", "")).strip_edges()
	var label = _unique_label(chain_name)
	var button_var = "_%s_button" % label
	var target_var = "_target_name_%s" % label
	var was_pressed_var = "_lb_btn_was_pressed_%s" % label
	var code_lines: Array[String] = []
	var member_vars: Array[String] = []

	member_vars.append("var %s = null" % button_var)
	# Look in this UI scene first, so two copies of a menu each find their own button.
	_append_local_first_find_helper(member_vars)

	code_lines.append("# Button Sensor")
	code_lines.append("var sensor_active = false")
	code_lines.append("var %s = \"%s\"" % [target_var, _gd_string(target_node_name)])
	code_lines.append("if %s.strip_edges().is_empty():" % target_var)
	code_lines.append("\t%s = self" % button_var)
	code_lines.append("elif not is_instance_valid(%s) or %s.name != %s.get_file().trim_prefix(\"%%\"):" % [button_var, button_var, target_var])
	code_lines.append("\t%s = _lb_find_target(%s)" % [button_var, target_var])
	code_lines.append("if %s != null and %s is BaseButton:" % [button_var, button_var])
	# Presses and releases are counted from the button's own signals, so a click that
	# starts and ends inside one frame, a keyboard/gamepad press, and a pressed signal
	# emitted by code (Button action 'Emit Pressed') are all seen. Polling
	# button_pressed once per frame missed those.
	var act_var = "_lb_btn_act_%s" % label
	var up_var = "_lb_btn_up_%s" % label
	var cycle_var = "_lb_btn_cycle_%s" % label
	var frame_var = "_lb_btn_evt_frame_%s" % label
	var conn_var = "_lb_btn_conn_%s" % label
	if event in ["just_pressed", "pressed", "just_released"]:
		member_vars.append("var %s: Object = null" % conn_var)
		member_vars.append("var %s: int = 0" % act_var)
		member_vars.append("var %s: int = 0" % up_var)
		member_vars.append("var %s: bool = false" % cycle_var)
		member_vars.append("var %s: int = -100" % frame_var)
		member_vars.append("")
		member_vars.append("func _lb_btn_on_down_%s() -> void:" % label)
		member_vars.append("\t# One activation per press: button_down starts it, the pressed signal")
		member_vars.append("\t# that follows in the same press is not counted again.")
		member_vars.append("\tif not %s:" % cycle_var)
		member_vars.append("\t\t%s += 1" % act_var)
		member_vars.append("\t%s = true" % cycle_var)
		member_vars.append("\t%s = Engine.get_process_frames()" % frame_var)
		member_vars.append("")
		member_vars.append("func _lb_btn_on_pressed_%s() -> void:" % label)
		member_vars.append("\tif not %s:  # pressed without a button_down: emitted by code" % cycle_var)
		member_vars.append("\t\t%s += 1" % act_var)
		member_vars.append("\t\t%s = Engine.get_process_frames()" % frame_var)
		member_vars.append("")
		member_vars.append("func _lb_btn_on_toggled_%s(on: bool) -> void:" % label)
		member_vars.append("\t# A toggle button switched on by code (button_pressed = true, or the")
		member_vars.append("\t# Button action's Press/Toggle) sends only 'toggled'. A real click sends")
		member_vars.append("\t# button_down first, so it is already counted. Switching off (including")
		member_vars.append("\t# a button group turning the others off) is not a press.")
		member_vars.append("\tif on and not %s:" % cycle_var)
		member_vars.append("\t\t%s += 1" % act_var)
		member_vars.append("\t\t%s = Engine.get_process_frames()" % frame_var)
		member_vars.append("")
		member_vars.append("func _lb_btn_on_up_%s() -> void:" % label)
		member_vars.append("\t%s += 1" % up_var)
		member_vars.append("\t%s = false" % cycle_var)
		member_vars.append("\t%s = Engine.get_process_frames()" % frame_var)
		code_lines.append("\tif %s != %s:" % [conn_var, button_var])
		code_lines.append("\t\tif is_instance_valid(%s):" % conn_var)
		for sig_cb in [["button_down", "_lb_btn_on_down_%s" % label], ["pressed", "_lb_btn_on_pressed_%s" % label], ["toggled", "_lb_btn_on_toggled_%s" % label], ["button_up", "_lb_btn_on_up_%s" % label]]:
			code_lines.append("\t\t\tif %s.is_connected(\"%s\", %s): %s.disconnect(\"%s\", %s)" % [conn_var, sig_cb[0], sig_cb[1], conn_var, sig_cb[0], sig_cb[1]])
		code_lines.append("\t\t%s = %s" % [conn_var, button_var])
		for sig_cb in [["button_down", "_lb_btn_on_down_%s" % label], ["pressed", "_lb_btn_on_pressed_%s" % label], ["toggled", "_lb_btn_on_toggled_%s" % label], ["button_up", "_lb_btn_on_up_%s" % label]]:
			code_lines.append("\t\t%s.connect(\"%s\", %s)" % [button_var, sig_cb[0], sig_cb[1]])
		code_lines.append("\t\t%s = 0" % act_var)
		code_lines.append("\t\t%s = 0" % up_var)
		# Events older than a couple of frames (e.g. while this chain's state was
		# inactive) are dropped instead of firing late.
		code_lines.append("\tif Engine.get_process_frames() - %s > 2:" % frame_var)
		code_lines.append("\t\t%s = 0" % act_var)
		code_lines.append("\t\t%s = 0" % up_var)
	match event:
		"just_pressed":
			code_lines.append("\tsensor_active = %s > 0" % act_var)
			code_lines.append("\t%s = maxi(%s - 1, 0)" % [act_var, act_var])
		"pressed":
			# Held state, plus at least one frame for a click that was over within a frame.
			code_lines.append("\tsensor_active = bool(%s.get(\"button_pressed\")) or %s > 0" % [button_var, act_var])
			code_lines.append("\t%s = 0" % act_var)
		"just_released":
			code_lines.append("\tsensor_active = %s > 0" % up_var)
			code_lines.append("\t%s = maxi(%s - 1, 0)" % [up_var, up_var])
		"hovering":
			code_lines.append("\tsensor_active = %s.is_hovered()" % button_var)
		"focused":
			code_lines.append("\tsensor_active = %s.has_focus()" % button_var)
		"toggled_on":
			code_lines.append("\tsensor_active = bool(%s.get(\"toggle_mode\")) and bool(%s.get(\"button_pressed\"))" % [button_var, button_var])
		"toggled_off":
			code_lines.append("\tsensor_active = bool(%s.get(\"toggle_mode\")) and not bool(%s.get(\"button_pressed\"))" % [button_var, button_var])
		_:
			code_lines.append("\tsensor_active = bool(%s.get(\"button_pressed\"))" % button_var)
	if not store_pressed.is_empty():
		code_lines.append("\t%s = bool(%s.get(\"button_pressed\"))" % [store_pressed, button_var])
	return {"member_vars": member_vars, "sensor_code": "\n".join(code_lines)}

func _gd_string(value: String) -> String:
	return value.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n")
