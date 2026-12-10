@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Collision Actuator - Modify collision properties at runtime
## Can enable/disable CollisionShape3D nodes, set collision layer/mask bits,
## and toggle Area3D monitoring. Target node is found by name via _lb_find_target().


# Maps enum index -> internal action key.
# Must match the order of hint_string in get_property_definitions().
const ACTION_KEYS := [
	"disable_shape",
	"enable_shape",
	"set_layer_bit",
	"set_mask_bit",
	"enable_monitoring",
	"disable_monitoring",
]


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Collision"


func _initialize_properties() -> void:
	properties = {
		# Name of the target node (Area3D or CollisionShape3D), own children first
		"target_node_name": "",
		# Stored as an int index matching ACTION_KEYS / hint_string order.
		"action": 0,
		# Layer/mask number (1-32) for set_layer_bit / set_mask_bit
		"layer_value": 1,
		# Whether to enable or disable the layer/mask bit
		"bit_enabled": true,
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "target_node_name", "required": true, "required_label": "a collision target node name",
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "action",
			"type": TYPE_INT,
			"hint": PROPERTY_HINT_ENUM,
			# Order must match ACTION_KEYS above.
			"hint_string": "Disable Shape,Enable Shape,Set Layer Bit,Set Mask Bit,Enable Monitoring,Disable Monitoring",
			"default": 0
		},
		{
			"name": "layer_value",
			"type": TYPE_INT,
			"default": 1
		},
		{
			"name": "bit_enabled",
			"type": TYPE_BOOL,
			"default": true
		}
	]


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var target_node_name: String = properties.get("target_node_name", "")
	var action_raw = properties.get("action", 0)
	# Layer number as code: a literal int, or int(variable/math) read when the action runs.
	var layer_value := _int_num("layer_value", 1)
	var bit_enabled: bool = properties.get("bit_enabled", true)

	# Resolve action key whether stored as int index or legacy string.
	var action: String
	if typeof(action_raw) == TYPE_INT:
		action = ACTION_KEYS[clampi(action_raw, 0, ACTION_KEYS.size() - 1)]
	else:
		# Legacy: normalise old string values so existing scenes keep working.
		action = str(action_raw).to_lower().replace(" ", "_")
		if action not in ACTION_KEYS:
			action = "disable_shape"

	# Use chain-scoped variable name to guarantee uniqueness even when multiple
	# collision actuators exist on the same node.
	var temp_var := "_col_act_tgt_%s" % chain_name

	var member_vars: Array[String] = []
	var code_lines: Array[String] = []

	# Determine the expected node type for the warning message
	var expected_type: String
	match action:
		"disable_shape", "enable_shape":
			expected_type = "CollisionShape3D"
		"enable_monitoring", "disable_monitoring":
			expected_type = "Area3D"
		_:
			expected_type = "CollisionObject3D or SoftBody3D"

	# Resolve the target node at runtime (own children first, see _lb_find_target)
	var quoted_name = "\"%s\"" % _gd_string(str(target_node_name))
	code_lines.append("var %s = _lb_find_target(%s)" % [temp_var, quoted_name])
	code_lines.append("if %s == null:" % temp_var)
	code_lines.append("\tpush_warning(\"CollisionActuator: could not find node named '%s' under '\" + name + \"' (expected %s)\")" % [_gd_string(str(target_node_name)), _gd_string(str(expected_type))])
	code_lines.append("else:")

	match action:
		"disable_shape":
			code_lines.append("\tif %s is CollisionShape3D or %s is CollisionShape2D:" % [temp_var, temp_var])
			code_lines.append("\t\t%s.set_deferred(\"disabled\", true)" % temp_var)
			code_lines.append("\telse:")
			code_lines.append('\t\tpush_warning("CollisionActuator: disable_shape target is not a CollisionShape: " + str(%s))' % temp_var)

		"enable_shape":
			code_lines.append("\tif %s is CollisionShape3D or %s is CollisionShape2D:" % [temp_var, temp_var])
			code_lines.append("\t\t%s.set_deferred(\"disabled\", false)" % temp_var)
			code_lines.append("\telse:")
			code_lines.append('\t\tpush_warning("CollisionActuator: enable_shape target is not a CollisionShape: " + str(%s))' % temp_var)

		"set_layer_bit":
			code_lines.append("\tif %s is CollisionObject3D or %s is CollisionObject2D or %s is SoftBody3D:" % [temp_var, temp_var, temp_var])
			code_lines.append("\t\tif int(%s) < 1 or int(%s) > 32:" % [layer_value, layer_value])
			code_lines.append("\t\t\tpush_warning(\"CollisionActuator: layer number must be 1 to 32 (got \" + str(%s) + \")\")" % layer_value)
			code_lines.append("\t\telse:")
			code_lines.append("\t\t\t%s.set_collision_layer_value(int(%s), %s)" % [temp_var, layer_value, str(bit_enabled).to_lower()])
			code_lines.append("\telse:")
			code_lines.append('\t\tpush_warning("CollisionActuator: set_layer_bit target does not support collision layer/mask: " + str(%s))' % temp_var)

		"set_mask_bit":
			# Reminder: for an Area3D to detect a CharacterBody3D without the player
			# having its own Area3D, the Area3D's MASK must include the player's LAYER.
			code_lines.append("\tif %s is CollisionObject3D or %s is CollisionObject2D or %s is SoftBody3D:" % [temp_var, temp_var, temp_var])
			code_lines.append("\t\tif int(%s) < 1 or int(%s) > 32:" % [layer_value, layer_value])
			code_lines.append("\t\t\tpush_warning(\"CollisionActuator: layer number must be 1 to 32 (got \" + str(%s) + \")\")" % layer_value)
			code_lines.append("\t\telse:")
			code_lines.append("\t\t\t%s.set_collision_mask_value(int(%s), %s)" % [temp_var, layer_value, str(bit_enabled).to_lower()])
			code_lines.append("\telse:")
			code_lines.append('\t\tpush_warning("CollisionActuator: set_mask_bit target does not support collision layer/mask: " + str(%s))' % temp_var)

		"enable_monitoring":
			code_lines.append("\tif %s is Area3D or %s is Area2D:" % [temp_var, temp_var])
			code_lines.append("\t\t%s.set_deferred(\"monitoring\", true)" % temp_var)
			code_lines.append("\t\t%s.set_deferred(\"monitorable\", true)" % temp_var)
			code_lines.append("\telse:")
			code_lines.append('\t\tpush_warning("CollisionActuator: enable_monitoring target is not an Area: " + str(%s))' % temp_var)

		"disable_monitoring":
			code_lines.append("\tif %s is Area3D or %s is Area2D:" % [temp_var, temp_var])
			code_lines.append("\t\t%s.set_deferred(\"monitoring\", false)" % temp_var)
			code_lines.append("\t\t%s.set_deferred(\"monitorable\", false)" % temp_var)
			code_lines.append("\telse:")
			code_lines.append('\t\tpush_warning("CollisionActuator: disable_monitoring target is not an Area: " + str(%s))' % temp_var)

		_:
			code_lines.append('\tpush_warning("CollisionActuator: unknown action: %s")' % _gd_string(str(action)))

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars
	}

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Modifies collision properties at runtime.\nCan enable/disable shapes, change layers/masks, or toggle Area3D monitoring.",
		"action": "What to change:\n• Disable/Enable Shape: toggle a CollisionShape3D\n• Set Layer/Mask Bit: change collision filtering\n• Enable/Disable Monitoring: toggle Area3D detection",
		"layer_value": "Collision layer/mask bit number (1-32). Only used with Set Layer/Mask Bit.",
		"bit_enabled": "Whether to enable or disable the layer/mask bit.",
	}
