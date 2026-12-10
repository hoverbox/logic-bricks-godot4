extends RefCounted

## Helpers for the Signal Send action and Signal Receive trigger.
##
## A signal carries its value as text (the receivers' handler takes a String),
## so a value is turned into text when it is sent and back into the receiving
## variable's type when it is stored: "5" goes into an int as 5, into a float
## as 5.0, "Vector3(1, 2, 3)" goes into a Vector3.
##
## Generated scripts use this file as:
##     const LBSignals = preload("res://addons/logic_bricks/runtime/signals.gd")
##     LBSignals.send(self, "hit", LBSignals.value_of(self, "damage"), LBSignals.last_collided(self))

const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")
const LISTENER_GROUP := "_logic_bricks_message_listeners"
const LAST_SENDER_META := "_lb_last_signal_sender"
const LAST_COLLIDED_META := "_lb_last_collided"


## Value of a variable on this node (or a global variable) as signal text.
## If there is no variable with that name, the name itself is sent as text.
static func value_of(node: Node, token: String) -> String:
	if token in node:
		return encode(node.get(token))
	var global_vars := node.get_tree().root.get_node_or_null("GlobalVars")
	if global_vars and token in global_vars:
		return encode(global_vars.get(token))
	return token


static func encode(value) -> String:
	if value is String or value is StringName:
		return str(value)
	if value is int or value is float or value is bool:
		return str(value)
	return var_to_str(value)


## Convert received text into the type of the variable that will hold it.
static func convert_like(current, text: String):
	match typeof(current):
		TYPE_STRING, TYPE_STRING_NAME:
			return text
		TYPE_INT:
			return int(text.to_float()) if text.is_valid_float() else current
		TYPE_FLOAT:
			return text.to_float() if text.is_valid_float() else current
		TYPE_BOOL:
			return text.strip_edges().to_lower() in ["true", "1", "yes", "on"]
		TYPE_NIL:
			if text.is_valid_int():
				return text.to_int()
			if text.is_valid_float():
				return text.to_float()
			if text.to_lower() in ["true", "false"]:
				return text.to_lower() == "true"
			var parsed = str_to_var(text)
			return parsed if parsed != null else text
		_:
			var parsed = str_to_var(text)
			return parsed if typeof(parsed) == typeof(current) else current


## Put a received value into a variable on this node, or a global variable.
static func store(node: Node, variable_name: String, text: String) -> void:
	if variable_name.is_empty():
		return
	if variable_name in node:
		node.set(variable_name, convert_like(node.get(variable_name), text))
		return
	var global_vars := node.get_tree().root.get_node_or_null("GlobalVars")
	if global_vars and variable_name in global_vars:
		global_vars.set(variable_name, convert_like(global_vars.get(variable_name), text))
		return
	push_warning("Signal Receive: '%s' has no variable named '%s' to store the value in." % [node.name, variable_name])


# --- Targets -------------------------------------------------------------------------

## The object this node last touched (set by the Collision trigger).
static func last_collided(node: Node) -> Node:
	var hit = node.get_meta(LAST_COLLIDED_META) if node.has_meta(LAST_COLLIDED_META) else null
	return hit if is_instance_valid(hit) else null


## The node that sent the last signal this node received.
static func last_sender(node: Node) -> Node:
	var sender = node.get_meta(LAST_SENDER_META) if node.has_meta(LAST_SENDER_META) else null
	return sender if is_instance_valid(sender) else null


## The target this node is locked on to (set by the Lock-On action).
static func lock_on_target(node: Node) -> Node:
	var target = node.get_meta("_lb_lock_target") if node.has_meta("_lb_lock_target") else null
	return target if is_instance_valid(target) else null


## A target that can't receive (for example a sword's hitbox Area) passes the
## signal to the nearest parent that has a Signal Receive trigger.
static func _receiver_for(target: Node) -> Node:
	var scene := target.get_tree().current_scene if target.is_inside_tree() else null
	var current := target
	while current:
		if current.has_method("_on_message_received"):
			return current
		if current == scene:
			break
		current = current.get_parent()
	return null


## Send to one node (or its nearest parent with a Signal Receive trigger).
static func send(sender: Node, signal_name: String, value: String, target: Node) -> bool:
	if target == null:
		return false
	var receiver := _receiver_for(target)
	if receiver == null:
		return false
	receiver._on_message_received(signal_name, value, sender)
	return true


static func send_to_group(sender: Node, signal_name: String, value: String, group_name: String) -> void:
	for target in sender.get_tree().get_nodes_in_group(group_name):
		if target.has_method("_on_message_received"):
			target._on_message_received(signal_name, value, sender)


static func send_to_name(sender: Node, signal_name: String, value: String, node_name: String) -> bool:
	var target: Node = LBTargets.search(sender, node_name)
	if target == null:
		push_warning("Signal Send: there is no node named '%s' in this scene." % node_name)
		return false
	return send(sender, signal_name, value, target)


static func broadcast(sender: Node, signal_name: String, value: String) -> void:
	send_to_group(sender, signal_name, value, LISTENER_GROUP)
