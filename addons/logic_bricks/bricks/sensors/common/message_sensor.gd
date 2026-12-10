@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Signal Receive Trigger - Detect signals sent by Signal Send Action
## Listens for signals with a specific name
## Automatically adds the node to the broadcast listener group
## Store Value In puts the value sent with the signal into one of this node's
## variables (converted to that variable's type).

const RUNTIME_CONST := "const LBSignals = preload(\"res://addons/logic_bricks/runtime/signals.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Signal Receive"


func _initialize_properties() -> void:
	properties = {
		"signal_name": "",       # Signal name to listen for (blank = any)
		"match_mode": "exact",   # exact, contains, starts_with
		"response_delay": 0.0,   # Seconds to wait after receiving before activating (0 = immediate)
		"store_value_in": "",    # Variable that receives the signal's value
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "signal_name",
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "match_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Exact,Contains,Starts With",
			"default": "exact"
		},
		{
			"name": "response_delay",
			"type": TYPE_FLOAT,
			"default": 0.0
		},
		{
			"name": "store_value_in",
			"type": TYPE_STRING,
			"default": "",
			"variable_picker": true,
			"placeholder": "optional variable, e.g. damage_taken"
		}
	]


func renamed_properties() -> Dictionary:
	return {"subject": "signal_name"}


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Detects signals sent by a Signal Send Action.\nListens for a specific Signal name.",
		"signal_name": "Signal name to listen for.\nMust match what the Signal Send Action sends.",
		"match_mode": "Exact: Signal name must match exactly\nContains: Signal name contains the text\nStarts With: Signal name starts with the text",
		"response_delay": "Seconds to wait after receiving the message before activating.\n0 = activate immediately on the same frame the message arrives.\nEach signal gets its own wait, so signals that arrive close together each produce their own response, in order.",
		"store_value_in": "Optional. Puts the value sent with the signal into this variable (a number goes into an int or float, true/false into a bool).\nThe sender is also remembered, so Signal Send can Reply To Sender.",
	}


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var signal_name = properties.get("signal_name", "")
	var match_mode = properties.get("match_mode", "exact")
	# A variable/math delay always uses the timer path; a delay <= 0 then fires on the next check.
	var delay_number = _literal_number("response_delay", 0.0)
	var use_delay: bool = delay_number == null or delay_number > 0.0

	# Normalize match_mode
	if typeof(match_mode) == TYPE_STRING:
		match_mode = match_mode.to_lower().replace(" ", "_")

	var listens_to_any_signal: bool = str(signal_name).strip_edges().is_empty()

	var code_lines: Array[String] = []
	var member_vars: Array[String] = []

	# Core message tracking vars
	var msg_received_var = "_msg_received_%s" % chain_name
	var msg_signal_name_var  = "_msg_signal_name_%s" % chain_name
	var msg_body_var     = "_msg_body_%s" % chain_name
	var msg_sender_var   = "_msg_sender_%s" % chain_name

	member_vars.append("var %s: bool = false" % msg_received_var)
	member_vars.append("var %s: String = \"\"" % msg_signal_name_var)
	member_vars.append("var %s: String = \"\"" % msg_body_var)
	member_vars.append("var %s: Node = null" % msg_sender_var)

	var store_in := str(properties.get("store_value_in", "")).strip_edges()
	var msg_queue_var = "_msg_queue_%s" % chain_name
	if use_delay:
		# Delay path: every received signal is queued with its own timer and its
		# own payload, so a steady stream of signals still produces one response
		# per signal (in order) instead of endlessly restarting a single timer.
		member_vars.append("var %s: Array = []  # [elapsed, signal_name, body, sender]" % msg_queue_var)
		var loop_var := "_lb_msg_%s" % chain_name
		code_lines.append("var sensor_active = false")
		code_lines.append("for %s in %s:" % [loop_var, msg_queue_var])
		code_lines.append("\t%s[0] += _delta" % loop_var)
		code_lines.append("if not %s.is_empty() and %s[0][0] >= %s:" % [msg_queue_var, msg_queue_var, _num("response_delay", 0.0, 4)])
		code_lines.append("\tvar _due_msg = %s.pop_front()" % msg_queue_var)
		code_lines.append("\t%s = _due_msg[1]" % msg_signal_name_var)
		code_lines.append("\t%s = _due_msg[2]" % msg_body_var)
		code_lines.append("\t%s = _due_msg[3]" % msg_sender_var)
		code_lines.append("\tset_meta(LBSignals.LAST_SENDER_META, _due_msg[3])  # for Signal Send: Reply To Sender")
		if not store_in.is_empty():
			code_lines.append("\tLBSignals.store(self, \"%s\", _due_msg[2])" % _gd_string(store_in))
		code_lines.append("\tsensor_active = true")
	else:
		# Immediate path: fire for one frame then clear (pulse, not latch)
		code_lines.append("var sensor_active = %s" % msg_received_var)
		code_lines.append("%s = false" % msg_received_var)

	# Generate the message handler method (name is chain-scoped to avoid duplicates)
	var handler_name = "_on_message_received_%s" % chain_name
	var handler_code: Array[String] = []
	handler_code.append("")
	handler_code.append("# Message handler method (called by Signal Send Action)")
	handler_code.append("func %s(signal_name: String, body: String, sender: Node) -> void:" % handler_name)

	match match_mode:
		"exact":
			if listens_to_any_signal:
				handler_code.append("\tif true:")
			else:
				handler_code.append("\tif signal_name == \"%s\":" % _gd_string(str(signal_name)))
		"contains":
			if listens_to_any_signal:
				handler_code.append("\tif true:")
			else:
				handler_code.append("\tif \"%s\" in signal_name:" % _gd_string(str(signal_name)))
		"starts_with":
			if listens_to_any_signal:
				handler_code.append("\tif true:")
			else:
				handler_code.append("\tif signal_name.begins_with(\"%s\"):" % _gd_string(str(signal_name)))

	if use_delay:
		handler_code.append("\t\tif %s.size() < 64:  # safety cap" % msg_queue_var)
		handler_code.append("\t\t\t%s.append([0.0, signal_name, body, sender])" % msg_queue_var)
	else:
		handler_code.append("\t\t%s = true" % msg_received_var)
		handler_code.append("\t\t%s = signal_name" % msg_signal_name_var)
		handler_code.append("\t\t%s = body" % msg_body_var)
		handler_code.append("\t\t%s = sender" % msg_sender_var)
		handler_code.append("\t\tset_meta(LBSignals.LAST_SENDER_META, sender)  # for Signal Send: Reply To Sender")
		if not store_in.is_empty():
			handler_code.append("\t\tLBSignals.store(self, \"%s\", body)" % _gd_string(store_in))
	member_vars.append(RUNTIME_CONST)

	# Add node to broadcast listener group via ready code
	var ready_code: Array[String] = []
	ready_code.append("add_to_group(\"_logic_bricks_message_listeners\")")

	var result = {
		"sensor_code": "\n".join(code_lines),
		"methods": ["\n".join(handler_code)],
		"ready_code": ready_code,
		# Contributes one call line to the shared _on_message_received dispatcher
		# assembled by the manager. Using a dedicated key avoids the duplicate-
		# function error that occurs when two chains each try to emit the full method.
		"message_handler_calls": ["%s(signal_name, body, sender)" % handler_name]
	}

	if member_vars.size() > 0:
		result["member_vars"] = member_vars

	return result
