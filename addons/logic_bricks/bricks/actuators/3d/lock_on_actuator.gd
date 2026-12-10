@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Lock-On Action - Z-targeting. Locks on to the nearest enemy (preferring ones
## in front), switches to the next one, or lets go. While locked, the Facing Node
## (the mesh, the same node Look At Input turns) turns toward the target every
## frame and an optional marker floats over it. The physics body itself is never
## turned, so movement keys keep moving the same way while strafing.
## Other bricks use the target: Signal Send > Lock-On Target, Rotate Towards >
## Lock-On Target, and the cameras' lock-on framing.
## The work is done by runtime/lock_on.gd.

const RUNTIME_CONST := "const LBLockOn = preload(\"res://addons/logic_bricks/runtime/lock_on.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "LockOnActuator",
		"name": "Lock-On",
		"type": "actuator",
		"category": "Motion",
		"menu_order": 190,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Lock-On"


func _initialize_properties() -> void:
	properties = {
		"action": "toggle",          # toggle, lock_nearest, next_target, release
		"target_group": "enemies",
		"range": "12.0",
		"release_distance": "18.0",
		"facing_node": "",
		"forward_axis": "-z",
		"turn_speed": "10.0",
		"marker_node": "",
		"marker_height": "2.2",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "action",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Toggle,Lock Nearest,Next Target,Release",
			"default": "toggle"
		},
		{
			"name": "target_group", "required": true, "required_label": "a target group", "required_if": {"action": ["toggle", "lock_nearest", "next_target"]},
			"type": TYPE_STRING,
			"default": "enemies",
			"group_picker": true,
			"visible_if": {"action": ["toggle", "lock_nearest", "next_target"]}
		},
		{"name": "range", "type": TYPE_STRING, "default": "12.0", "visible_if": {"action": ["toggle", "lock_nearest", "next_target"]}},
		{"name": "release_distance", "type": TYPE_STRING, "default": "18.0"},
		{"name": "facing_node", "type": TYPE_STRING, "default": "", "placeholder": "the mesh, e.g. Body", "node_reference": true, "accepted_node_types": ["Node3D"]},
		{
			"name": "forward_axis",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "-Z (Godot Default),+Z,+X,-X",
			"default": "-z"
		},
		{"name": "turn_speed", "type": TYPE_STRING, "default": "10.0"},
		{"name": "marker_node", "type": TYPE_STRING, "default": "", "placeholder": "optional, e.g. LockMarker", "node_reference": true, "accepted_node_types": ["Node3D"]},
		{"name": "marker_height", "type": TYPE_STRING, "default": "2.2"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Z-targeting. Lock on to the nearest enemy, switch targets, or let go.\nWhile locked, this node (or its Facing Node) turns toward the target, and a marker can float over it.\nUse the target with Signal Send > Lock-On Target, Rotate Towards > Lock-On Target, and the cameras' Lock-On Framing.\nTypical use: Input Map (Just Pressed) -> Lock-On (Toggle).",
		"action": "Toggle: lock on if not locked, otherwise let go.\nLock Nearest: lock on to the closest target (ones in front first).\nNext Target: switch to the next target in range.\nRelease: let go.",
		"target_group": "Group of things that can be targeted, e.g. enemies.",
		"range": "How far away a target can be when locking on.",
		"release_distance": "Let go automatically when the target gets farther than this (or is removed). 0 = never.",
		"facing_node": "The mesh that turns to face the target: the same node Look At Input turns (for example Body or the character model). It must be inside this node.\nThe physics body is never turned, so WASD keeps moving the same way while you strafe. Blank = nothing turns.",
		"forward_axis": "Which way the mesh faces. Use the same setting as the Look At Input action that turns this mesh, so both agree.",
		"turn_speed": "How fast it turns toward the target. 0 = don't turn.",
		"marker_node": "Optional node (an arrow or a Sprite3D) that is shown above the target while locked and hidden otherwise.",
		"marker_height": "How high above the target the marker floats.",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	var action := str(properties.get("action", "toggle")).to_lower().replace(" ", "_")
	if action != "release" and str(properties.get("facing_node", "")).strip_edges().is_empty() and not _is_literal_zero(properties.get("turn_speed", "10.0")):
		warnings.append("Set Facing Node to the mesh (the node Look At Input turns). With it blank, nothing turns toward the target.")
	return warnings


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var action := str(properties.get("action", "toggle")).to_lower().replace(" ", "_")
	var group_name := _gd_string(str(properties.get("target_group", "enemies")).strip_edges())
	var range_expr := "float(%s)" % _expr(properties.get("range", "12.0"), "12.0")
	var facing_name := _gd_string(str(properties.get("facing_node", "")).strip_edges().trim_prefix("%"))
	var forward_axis := _gd_string(str(properties.get("forward_axis", "-z")))
	var facing := "\"%s\", \"%s\"" % [facing_name, forward_axis]
	var code_lines: Array[String] = []
	match action:
		"lock_nearest":
			code_lines.append("# Lock on to the nearest '%s' (ones in front first)" % group_name)
			code_lines.append("LBLockOn.lock_nearest(self, \"%s\", %s, %s)" % [group_name, range_expr, facing])
		"next_target":
			code_lines.append("# Switch to the next '%s' in range" % group_name)
			code_lines.append("LBLockOn.next_target(self, \"%s\", %s, %s)" % [group_name, range_expr, facing])
		"release":
			code_lines.append("# Let go of the lock-on target")
			code_lines.append("LBLockOn.release(self)")
		_:
			code_lines.append("# Lock on to the nearest '%s', or let go if already locked" % group_name)
			code_lines.append("LBLockOn.toggle(self, \"%s\", %s, %s)" % [group_name, range_expr, facing])
	var update := "LBLockOn.update(self, delta, float(%s), \"%s\", \"%s\", float(%s), \"%s\", float(%s))" % [
		_expr(properties.get("release_distance", "18.0"), "18.0"), facing_name, forward_axis,
		_expr(properties.get("turn_speed", "10.0"), "10.0"),
		_gd_string(str(properties.get("marker_node", "")).strip_edges().trim_prefix("%")),
		_expr(properties.get("marker_height", "2.2"), "2.2")]
	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": [RUNTIME_CONST] as Array[String],
		# Facing, the marker and letting go of lost targets happen every frame.
		"post_process_code": ["# Lock-On: face the target, move the marker, let go of lost targets", update] as Array[String],
	}
