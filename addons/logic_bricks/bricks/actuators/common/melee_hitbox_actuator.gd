@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Melee Hitbox Action - a sword swing, punch or tail whip in one brick.
## Turns a hitbox Area3D/Area2D on for Active Time, shows an optional node
## (the sword) while it is on, and sends a signal with a value to each thing it
## touches, once per swing. The work is done by res://addons/logic_bricks/runtime/melee.gd.

const RUNTIME_CONST := "const LBMelee = preload(\"res://addons/logic_bricks/runtime/melee.gd\")"
const SIGNALS_CONST := "const LBSignals = preload(\"res://addons/logic_bricks/runtime/signals.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Melee Hitbox"


func get_brick_info() -> Dictionary:
	return {
		"class": "MeleeHitboxActuator",
		"name": "Melee Hitbox",
		"type": "actuator",
		"category": "Physics",
		"description": "Swing a sword, punch, or bite: turns a hitbox Area on for a moment and sends a signal (with a value such as damage) to everything it touches, once per swing.",
		"menu_order": 15,
		"domain": "common"
	}


func _initialize_properties() -> void:
	properties = {
		"hitbox_node": "",
		"active_time": "0.2",
		"hit_group": "",
		"signal_name": "hit",
		"value": "1",
		"show_node": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "hitbox_node", "type": TYPE_STRING, "default": "", "node_reference": true,
			"accepted_node_types": ["Area3D", "Area2D"], "placeholder": "e.g. Sword",
			"required": true, "required_label": "the hitbox Area's name"},
		{"name": "active_time", "type": TYPE_STRING, "default": "0.2"},
		{"name": "hit_group", "type": TYPE_STRING, "default": "", "group_picker": true, "placeholder": "e.g. enemies (blank = anything)"},
		{"name": "signal_name", "type": TYPE_STRING, "default": "hit", "required": true, "required_label": "a signal name"},
		{"name": "value", "type": TYPE_STRING, "default": "1", "placeholder": "optional: 2, damage, \"fire\""},
		{"name": "show_node", "type": TYPE_STRING, "default": "", "node_reference": true, "placeholder": "optional, e.g. SwordMesh"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "One brick for a melee attack. Connect a trigger that fires once per attack, such as Input (Just Pressed).\nMake an Area3D (or Area2D) with a collision shape where the attack reaches, e.g. a child of the character's mesh so it turns with it. Leave it with Monitoring off; this action turns it on during the swing.\nThe things it hits need a Signal Receive trigger (on them or a parent) with the same Signal name. This node is the sender, so Knockback (Signal Sender) pushes them away from the attacker.",
		"hitbox_node": "The Area3D or Area2D that is the attack's reach. Type its name, or Ctrl-drag it here from the Scene dock.",
		"active_time": "How long the hitbox stays on, in seconds. Pressing again before it ends does nothing, so this is also the shortest time between swings. A number, variable or math.",
		"hit_group": "Only hit things in this group (or whose parent is in it), e.g. enemies or hittable. Blank = anything the hitbox touches. This node and its own parts are never hit.",
		"signal_name": "Signal sent to each thing hit. Its Signal Receive trigger must use the same name.",
		"value": "Sent with the signal, e.g. the damage. A number (2), a variable name (damage) to send its value, or \"text in quotes\". The receiver keeps it with Store Value In.",
		"show_node": "Optional node shown only while the hitbox is on, e.g. the sword mesh or a swoosh effect.",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	if str(properties.get("hitbox_node", "")).strip_edges().is_empty():
		warnings.append("Enter the hitbox Area's name (for example Sword).")
	if str(properties.get("signal_name", "")).strip_edges().is_empty():
		warnings.append("Enter a signal name for the things it hits (for example hit).")
	return warnings


## Generated expression for the value, as text (same rules as Signal Send).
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


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var hitbox := str(properties.get("hitbox_node", "")).strip_edges()
	var signal_name := str(properties.get("signal_name", "hit")).strip_edges()
	if hitbox.is_empty():
		return {"actuator_code": "push_warning(\"Melee Hitbox: enter the hitbox Area's name.\")"}
	var code_lines: Array[String] = []
	code_lines.append("# Melee Hitbox: turn '%s' on and hit each thing it touches once" % _gd_string(hitbox))
	code_lines.append("LBMelee.swing(self, \"%s\", float(%s), \"%s\", \"%s\", %s, \"%s\")" % [
		_gd_string(hitbox),
		_num("active_time", 0.2),
		_gd_string(str(properties.get("hit_group", "")).strip_edges()),
		_gd_string(signal_name),
		_value_expr(),
		_gd_string(str(properties.get("show_node", "")).strip_edges()),
	])
	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": [RUNTIME_CONST, SIGNALS_CONST] as Array[String],
	}
