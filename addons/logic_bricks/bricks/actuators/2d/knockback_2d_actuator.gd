@tool
extends "res://addons/logic_bricks/bricks/actuators/3d/knockback_actuator.gd"

## 2D version of the Knockback action: same options, pushes a CharacterBody2D,
## RigidBody2D or Node2D. Lift is an upward hop for platformers.


func get_brick_info() -> Dictionary:
	return {
		"class": "Knockback2DActuator",
		"name": "Knockback 2D",
		"type": "actuator",
		"category": "Game Feel",
		"domain": "2d",
		"menu_order": 260,
	}


func _init() -> void:
	super._init()
	brick_name = "Knockback 2D"


func _initialize_properties() -> void:
	super._initialize_properties()
	properties.erase("z")
	properties["x"] = -1.0
	properties["strength"] = "400.0"
	properties["lift"] = "0.0"


func get_property_definitions() -> Array:
	var definitions: Array = []
	for definition in super.get_property_definitions():
		match str(definition.get("name", "")):
			"z":
				continue
			"x":
				definition["default"] = -1.0
			"strength":
				definition["default"] = "400.0"
		definitions.append(definition)
	return definitions


func get_tooltip_definitions() -> Dictionary:
	var tips := super.get_tooltip_definitions()
	tips["strength"] = "Starting speed of the push, in pixels per second. Accepts a number or a variable."
	tips["lift"] = "Upward speed for a small hop (platformers). 0 = no hop."
	tips["away_from"] = str(tips["away_from"]).replace("X/Y/Z", "X/Y")
	return tips


func _direction_literal() -> String:
	return "Vector2(%s, %s).normalized()" % [_num("x", -1.0), _num("y", 0.0)]
