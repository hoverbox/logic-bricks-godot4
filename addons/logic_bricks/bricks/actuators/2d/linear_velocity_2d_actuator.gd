@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"
func get_brick_info() -> Dictionary: return {"class":"LinearVelocity2DActuator","name":"Linear Velocity 2D","type":"actuator","category":"Physics","domain":"2d","menu_order":420}
func _init()->void: super._init(); brick_type=BrickType.ACTUATOR; brick_name="Linear Velocity 2D"
func get_compatibility_error(node: Node) -> String:
	return "" if node is RigidBody2D or node is CharacterBody2D else "Requires RigidBody2D or CharacterBody2D"
func _initialize_properties()->void: properties={"x":"0.0","y":"0.0"}
func get_property_definitions()->Array: return [{"name":"x","type":TYPE_STRING,"default":"0.0"},{"name":"y","type":TYPE_STRING,"default":"0.0"}]
# No warning for X = Y = 0: setting zero velocity (stopping) is a valid action.

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Directly sets velocity on a RigidBody2D or CharacterBody2D.",
		"x": "Horizontal velocity. Accepts a number, variable, or expression.",
		"y": "Vertical velocity. Accepts a number, variable, or expression.",
	}

func generate_code(node:Node, chain_name:String)->Dictionary:
	var v="Vector2(%s, %s)"%[_numeric_expr(properties.get("x","0.0")),_numeric_expr(properties.get("y","0.0"))]
	# The body type is known while generating (self checks are settled then),
	# so no probing of properties that may not exist.
	var lines: Array[String] = [
		"if self is RigidBody2D:",
		"\tset(\"linear_velocity\", %s)" % v,
		"elif self is CharacterBody2D:",
		"\tset(\"velocity\", %s)" % v,
		"else:",
		"\tpush_warning(\"Linear Velocity 2D requires RigidBody2D or CharacterBody2D\")",
	]
	return {"actuator_code": "\n".join(lines)}
