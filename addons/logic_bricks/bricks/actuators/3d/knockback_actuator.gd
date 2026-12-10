@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Knockback Action - Pushes this object away from whatever hit it, slowing to a
## stop over a short time. Works on CharacterBody3D (with or without Character
## Physics: the push is added on top of normal movement and stops at walls),
## RigidBody3D (one impulse) and plain Node3D.
## The push itself runs in runtime/knockback.gd.

const RUNTIME_CONST := "const LBKnockback = preload(\"res://addons/logic_bricks/runtime/knockback.gd\")"
const SIGNALS_CONST := "const LBSignals = preload(\"res://addons/logic_bricks/runtime/signals.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "KnockbackActuator",
		"name": "Knockback",
		"type": "actuator",
		"category": "Game Feel",
		"menu_order": 260,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Knockback"


func _initialize_properties() -> void:
	properties = {
		"away_from": "last_collided_object",  # last_collided_object, signal_sender, nearest_in_group, node_name, backward, direction
		"group_name": "",
		"node_name": "",
		"x": 0.0,
		"y": 0.0,
		"z": 1.0,
		"strength": "8.0",
		"duration": "0.25",
		"lift": "0.0",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "away_from",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Last Collided Object,Signal Sender,Nearest In Group,Node Name,Backward,Direction",
			"default": "last_collided_object"
		},
		{
			"name": "group_name", "required": true, "required_label": "a group", "required_if": {"away_from": "nearest_in_group"},
			"type": TYPE_STRING,
			"default": "",
			"group_picker": true,
			"placeholder": "e.g. enemies",
			"visible_if": {"away_from": "nearest_in_group"}
		},
		{
			"name": "node_name", "required": true, "required_label": "a node name", "required_if": {"away_from": "node_name"},
			"type": TYPE_STRING,
			"default": "",
			"visible_if": {"away_from": "node_name"}
		},
		{"name": "x", "type": TYPE_FLOAT, "default": 0.0, "visible_if": {"away_from": "direction"}},
		{"name": "y", "type": TYPE_FLOAT, "default": 0.0, "visible_if": {"away_from": "direction"}},
		{"name": "z", "type": TYPE_FLOAT, "default": 1.0, "visible_if": {"away_from": "direction"}},
		{"name": "strength", "type": TYPE_STRING, "default": "8.0"},
		{"name": "duration", "type": TYPE_STRING, "default": "0.25"},
		{"name": "lift", "type": TYPE_STRING, "default": "0.0"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Pushes this object away from whatever hit it. The push slows to a stop over Duration and stops at walls.\nWorks on top of Character Physics and movement actions. A RigidBody gets one impulse instead.\nTypical use: Collision (enemy) -> Knockback + lose a heart.",
		"away_from": "Last Collided Object: what this node's Collision trigger last touched.\nSignal Sender: whoever sent this node the last signal (for example the enemy that sent 'hit').\nNearest In Group: the closest node in a group.\nNode Name: one node, found by name.\nBackward: straight back from the way this node faces.\nDirection: the X/Y/Z direction below (world space).",
		"group_name": "Group to push away from (the nearest member).",
		"node_name": "Node to push away from.",
		"strength": "Starting speed of the push, in units per second. Accepts a number or a variable.",
		"duration": "How long the push lasts, in seconds. It slows down evenly to a stop.",
		"lift": "Upward speed for a small hop (CharacterBody3D or RigidBody3D). 0 = stay on the ground.",
	}


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var away_from := str(properties.get("away_from", "last_collided_object")).to_lower().replace(" ", "_")
	var member_vars: Array[String] = [RUNTIME_CONST]
	var code_lines: Array[String] = []
	var direction := ""
	match away_from:
		"signal_sender":
			member_vars.append(SIGNALS_CONST)
			code_lines.append("# Knockback away from whoever sent this node its last signal")
			direction = "LBKnockback.away_from(self, LBSignals.last_sender(self))"
		"nearest_in_group":
			var group_name := str(properties.get("group_name", "")).strip_edges()
			code_lines.append("# Knockback away from the nearest node in group '%s'" % _gd_string(group_name))
			direction = "LBKnockback.away_from(self, LBKnockback.nearest_in_group(self, \"%s\"))" % _gd_string(group_name)
		"node_name":
			var target := str(properties.get("node_name", "")).strip_edges().trim_prefix("%")
			if target.is_empty():
				# find_child("") logs an engine error every time; say what's missing instead.
				return {"actuator_code": "push_warning(\"Knockback: Away From is Node Name, but no node name is set\")"}
			code_lines.append("# Knockback away from the node named '%s'" % _gd_string(target))
			direction = "LBKnockback.away_from(self, LBKnockback.find_in_scene(self, \"%s\"))" % _gd_string(target)
		"backward":
			code_lines.append("# Knockback straight back from the way this node faces")
			direction = "LBKnockback.away_from(self, null)"
		"direction":
			code_lines.append("# Knockback in a fixed direction")
			direction = _direction_literal()
		_:
			member_vars.append(SIGNALS_CONST)
			code_lines.append("# Knockback away from what this node's Collision trigger last touched")
			direction = "LBKnockback.away_from(self, LBSignals.last_collided(self))"
	code_lines.append("LBKnockback.start(self, %s, float(%s), float(%s), float(%s))" % [direction, _expr(properties.get("strength", "8.0"), "8.0"), _expr(properties.get("duration", "0.25"), "0.25"), _expr(properties.get("lift", "0.0"), "0.0")])
	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars,
		# The push continues for Duration after the trigger stops, so it moves every frame.
		"post_process_code": ["LBKnockback.step(self, delta)"] as Array[String],
	}


func _direction_literal() -> String:
	return "Vector3(%s, %s, %s).normalized()" % [_num("x", 0.0), _num("y", 0.0), _num("z", 1.0)]
