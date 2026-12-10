@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Signal Send Action - Send signals to other objects
## Sends a named signal, with an optional value, to nodes with a Signal Receive Trigger.
## Send To picks who gets it: everyone, a group, one node by name, the object this
## node last touched (Collision trigger), its Lock-On target, or whoever sent this
## node the last signal (a reply).

const RUNTIME_CONST := "const LBSignals = preload(\"res://addons/logic_bricks/runtime/signals.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Signal Send"


func _initialize_properties() -> void:
	properties = {
		"signal_name": "",
		"send_to": "everyone",   # everyone, group, node_name, last_collided, lock_on_target, reply_to_sender
		"target_group": "",
		"target_name": "",
		"value": "",
	}


## Bricks saved before Send To existed: a saved group meant "send to that group",
## and the old Body field is the value.
func deserialize(data: Dictionary) -> void:
	super.deserialize(data)
	var saved = data.get("properties", {})
	if saved is Dictionary and not saved.has("send_to"):
		properties["send_to"] = "group" if not str(saved.get("target_group", "")).strip_edges().is_empty() else "everyone"
	if saved is Dictionary and not saved.has("value") and not str(saved.get("body", "")).is_empty():
		properties["value"] = "\"%s\"" % str(saved.get("body", ""))


func get_property_definitions() -> Array:
	return [
		{
			"name": "signal_name",
			"required": true,
			"required_label": "a signal name",
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "send_to",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Everyone,Group,Node Name,Last Collided Object,Lock-On Target,Reply To Sender",
			"default": "everyone"
		},
		{
			"name": "target_group", "required": true, "required_label": "a group", "required_if": {"send_to": "group"},
			"type": TYPE_STRING,
			"default": "",
			"group_picker": true,
			"placeholder": "e.g. enemies",
			"visible_if": {"send_to": "group"}
		},
		{
			"name": "target_name", "required": true, "required_label": "a node name", "required_if": {"send_to": "node_name"},
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "e.g. Boss",
			"visible_if": {"send_to": "node_name"}
		},
		{
			"name": "value",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "optional: 2, damage, \"text\""
		},
	]


func renamed_properties() -> Dictionary:
	return {"subject": "signal_name"}


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Sends a named signal, with an optional value, to other nodes.\nReceiving nodes need a Signal Receive Trigger with a matching Signal name.",
		"signal_name": "Signal name (must match the Signal Receive Trigger's Signal Name).",
		"send_to": "Everyone: every node with a Signal Receive trigger.\nGroup: every node in a group.\nNode Name: one node, found by name.\nLast Collided Object: whatever this node's Collision trigger last touched (the enemy your sword hit). If it touched a child such as a hitbox, the signal goes to the nearest parent with a Signal Receive trigger.\nLock-On Target: the target picked by this node's Lock-On action.\nReply To Sender: whoever sent this node the last signal it received.",
		"target_group": "Group that receives the signal.",
		"target_name": "Name of the node that receives the signal.",
		"value": "Optional value sent with the signal. The receiver can store it with Store Value In.\nA number (2), true/false, a variable name (damage) to send that variable's value, or \"text in quotes\".",
	}


## Generated expression for the value, as text.
func _value_expr() -> String:
	var token := str(properties.get("value", "")).strip_edges()
	if token.is_empty():
		return "\"\""
	if token.length() >= 2 and token.begins_with("\"") and token.ends_with("\""):
		return "\"%s\"" % _gd_string(token.substr(1, token.length() - 2))
	if token.is_valid_float() or token.to_lower() in ["true", "false"]:
		return "\"%s\"" % _gd_string(token.to_lower() if not token.is_valid_float() else token)
	if token.is_valid_identifier():
		return "LBSignals.value_of(self, \"%s\")" % _gd_string(token)
	return "\"%s\"" % _gd_string(token)


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var signal_name := str(properties.get("signal_name", "")).strip_edges()
	var send_to := str(properties.get("send_to", "everyone")).to_lower().replace(" ", "_").replace("-", "_")
	# Older saves stored a group without Send To.
	var legacy_group := str(properties.get("target_group", "")).strip_edges()
	if not properties.has("send_to") and not legacy_group.is_empty():
		send_to = "group"

	if signal_name.is_empty():
		return {"actuator_code": "pass  # Signal Send: signal name not set"}

	var name_literal := "\"%s\"" % _gd_string(signal_name)
	var value := _value_expr()
	var code_lines: Array[String] = []

	match send_to:
		"group":
			var group_name := str(properties.get("target_group", "")).strip_edges()
			if group_name.is_empty():
				return {"actuator_code": "push_warning(\"Signal Send: Group needs a group name\")"}
			code_lines.append("# Send signal '%s' to every node in group '%s'" % [_gd_string(signal_name), _gd_string(group_name)])
			code_lines.append("LBSignals.send_to_group(self, %s, %s, \"%s\")" % [name_literal, value, _gd_string(group_name)])
		"node_name":
			var target_name := str(properties.get("target_name", "")).strip_edges().trim_prefix("%")
			if target_name.is_empty():
				return {"actuator_code": "push_warning(\"Signal Send: Node Name needs a node name\")"}
			code_lines.append("# Send signal '%s' to the node named '%s'" % [_gd_string(signal_name), _gd_string(target_name)])
			code_lines.append("LBSignals.send_to_name(self, %s, %s, \"%s\")" % [name_literal, value, _gd_string(target_name)])
		"last_collided_object":
			code_lines.append("# Send signal '%s' to what this node's Collision trigger last touched" % _gd_string(signal_name))
			code_lines.append("LBSignals.send(self, %s, %s, LBSignals.last_collided(self))" % [name_literal, value])
		"lock_on_target":
			code_lines.append("# Send signal '%s' to this node's Lock-On target" % _gd_string(signal_name))
			code_lines.append("LBSignals.send(self, %s, %s, LBSignals.lock_on_target(self))" % [name_literal, value])
		"reply_to_sender":
			code_lines.append("# Reply with signal '%s' to whoever sent this node its last signal" % _gd_string(signal_name))
			code_lines.append("LBSignals.send(self, %s, %s, LBSignals.last_sender(self))" % [name_literal, value])
		_:
			code_lines.append("# Send signal '%s' to every node with a Signal Receive trigger" % _gd_string(signal_name))
			code_lines.append("LBSignals.broadcast(self, %s, %s)" % [name_literal, value])

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": [RUNTIME_CONST] as Array[String],
	}
