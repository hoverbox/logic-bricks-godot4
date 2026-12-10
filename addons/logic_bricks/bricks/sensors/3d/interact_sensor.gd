@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Interact Trigger - Put it on the thing the player interacts with (a chest, an
## NPC, a sign, a lever). It fires when the player is close, is facing it, and
## presses the action. If several are in reach, only the one the player is
## closest to and facing fires, and only its prompt shows.
## The choosing is done by runtime/interact.gd.

const RUNTIME_CONST := "const LBInteract = preload(\"res://addons/logic_bricks/runtime/interact.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "InteractSensor",
		"name": "Interact",
		"type": "sensor",
		"menu_order": 120,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Interact"


func _initialize_properties() -> void:
	properties = {
		"action_name": "interact",
		"fire_when": "pressed",       # pressed, in_reach
		"player_group": "player",
		"range": 2.0,
		"max_angle": 70.0,
		"player_facing_node": "",
		"facing_axis": "-z",
		"prompt_node": "",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "action_name", "required": true, "required_label": "an Input action", "required_if": {"fire_when": "pressed"},
			"type": TYPE_STRING,
			"input_action_picker": true,
			"default": "interact",
			"visible_if": {"fire_when": "pressed"}
		},
		{
			"name": "fire_when",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Pressed,In Reach",
			"default": "pressed"
		},
		{"name": "player_group", "type": TYPE_STRING, "default": "player", "group_picker": true},
		{"name": "range", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0.1,20.0,0.1,or_greater", "default": 2.0},
		{"name": "max_angle", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0.0,180.0,1.0", "default": 70.0},
		{"name": "player_facing_node", "type": TYPE_STRING, "default": "", "placeholder": "blank = player, e.g. Body"},
		{
			"name": "facing_axis",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "-Z (Godot Default),+Z,+X,-X",
			"default": "-z"
		},
		{"name": "prompt_node", "type": TYPE_STRING, "default": "", "placeholder": "optional child, e.g. Prompt", "node_reference": true, "accepted_node_types": ["Node3D"]},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Put this on the object the player interacts with (chest, NPC, sign, lever).\nFires when the player is in Range, facing it, and presses the action.\nIf several objects are in reach, only the closest one the player faces fires, and only its prompt shows.",
		"action_name": "Input action that interacts, e.g. interact (add it in Project Settings > Input Map).",
		"fire_when": "Pressed: once when the action is pressed.\nIn Reach: every frame while this is the object the player would interact with (for highlights).",
		"player_group": "Group the player is in.",
		"range": "How close the player must be (measured along the ground).",
		"max_angle": "How far off to the side the player can be looking, in degrees. 180 = any direction.",
		"player_facing_node": "Child of the player that shows which way it faces, e.g. the Body mesh that Look At Input turns. Blank = the player itself.",
		"facing_axis": "Which way the player's facing node faces. Use the same setting as the Look At Input action that turns it.",
		"prompt_node": "Optional child of this object (for example a Label3D saying 'E: Open') that is shown only while the player can interact with it.",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var action := _gd_string(str(properties.get("action_name", "interact")).strip_edges())
	var fire_when := str(properties.get("fire_when", "pressed")).to_lower().replace(" ", "_")
	var player_group := _gd_string(str(properties.get("player_group", "player")).strip_edges())
	var facing := _gd_string(str(properties.get("player_facing_node", "")).strip_edges().trim_prefix("%"))
	var facing_axis := _gd_string(str(properties.get("facing_axis", "-z")))
	var prompt := _gd_string(str(properties.get("prompt_node", "")).strip_edges().trim_prefix("%"))
	# Each Interact trigger registers under its own key, so two on one object keep
	# their own range, angle and player group.
	var trigger_key := _gd_string(_unique_label(chain_name))
	var ready_code: Array[String] = [
		"LBInteract.register(self, \"%s\", %s, %s, \"%s\", \"%s\", \"%s\")  # Interact trigger" % [player_group, _num("range", 2.0), _num("max_angle", 70.0), facing, facing_axis, trigger_key],
	]
	var code_lines: Array[String] = ["# Interact: is this the object the player would interact with?", "var _can_interact = LBInteract.is_current(self, \"%s\")" % trigger_key]
	if not prompt.is_empty():
		code_lines.append("LBInteract.show_prompt(self, \"%s\", _can_interact)" % prompt)
	if fire_when == "in_reach":
		code_lines.append("var sensor_active = _can_interact")
	else:
		code_lines.append("var sensor_active = _can_interact and InputMap.has_action(\"%s\") and Input.is_action_just_pressed(\"%s\")" % [action, action])
	return {"sensor_code": "\n".join(code_lines), "member_vars": [RUNTIME_CONST] as Array[String], "ready_code": ready_code}
