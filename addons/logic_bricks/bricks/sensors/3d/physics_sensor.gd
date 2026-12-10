@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Surface Check Trigger - Detects CharacterBody3D contact state.
## Useful for platformers: on floor, touching wall, or touching ceiling.
## For karts: Floor Group plus Speed/Grip Multiplier make grass slow and dirt slide.

const KART_CONST := "const LBKart = preload(\"res://addons/logic_bricks/runtime/kart.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Surface Check"


func _initialize_properties() -> void:
	properties = {
		"contact_type": "On Floor", # On Floor, On Wall, On Ceiling, Landed
		"invert": false,
		"require_contact_loss_first": false,
		"minimum_landing_speed": 0.0,
		"floor_group": "",
		"speed_multiplier": "1.0",
		"grip_multiplier": "1.0",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "contact_type",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "On Floor,On Wall,On Ceiling,Landed",
			"default": "On Floor"
		},
		{
			"name": "invert",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "require_contact_loss_first",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "minimum_landing_speed",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0,10000,0.01",
			"default": 0.0
		},
		{"name": "surface_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Surface (Vehicle Physics)", "collapsed": true},
		{"name": "floor_group", "type": TYPE_STRING, "default": "", "group_picker": true, "placeholder": "optional, e.g. grass"},
		{"name": "speed_multiplier", "type": TYPE_STRING, "default": "1.0"},
		{"name": "grip_multiplier", "type": TYPE_STRING, "default": "1.0"},
	]


func renamed_properties() -> Dictionary:
	return {"minimum_impact_speed": "minimum_landing_speed"}


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Checks CharacterBody3D collision state: on floor, on wall, on ceiling, or just landed.\nUse Landed for landing sounds, camera shake, particles, and other impact effects.",
		"contact_type": "Which contact state to check.\nOn Floor: true when the character is standing on a floor.\nOn Wall: true when the character is touching a wall.\nOn Ceiling: true when the character is touching a ceiling.\nLanded: triggers once after the character was airborne and touches down.",
		"minimum_landing_speed": "Minimum downward speed immediately before landing.\n0 accepts any landing. Select Landed to trigger once at the chosen minimum speed.\nRequires the Character action to capture speed before collision handling.",
		"invert": "Invert the result.\nExample: NOT On Floor is useful for airborne or falling logic.",
		"floor_group": "On Floor only: count only floors in this group (or whose parent is), e.g. grass or dirt. Blank = any floor.",
		"speed_multiplier": "While this check is true, a kart with Vehicle Physics on this node drives with its top speed x this. Grass: 0.5. 1 = no change.\nThe chain still needs an action (for example dust Particles or a sound).",
		"grip_multiplier": "While this check is true, the kart's grip is x this. Dirt or ice: 0.3 (slides). 1 = no change.",
		"require_contact_loss_first": "Legacy contact-return setting. Wait for contact to be lost before triggering once when it returns. For new landing effects, select Landed instead.",
	}


## Member variables this brick declares that keep their value when the node
## changes state (other state-specific variables are reset on state entry).
## Written by the Character brick before move_and_slide().
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_logic_brick_pre_slide_velocity*"])


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var contact_type = str(properties.get("contact_type", "On Floor")).to_lower().replace(" ", "_")
	var landed = contact_type == "landed"
	var landing_check = landed or (contact_type in ["floor", "on_floor"] and bool(properties.get("require_contact_loss_first", false)) and not bool(properties.get("invert", false)))
	for child in _get_field_names():
		var property_name = child
		if property_name == "minimum_landing_speed":
			shown[child] = landing_check
		elif property_name in ["require_contact_loss_first", "invert"]:
			shown[child] = not landed
		elif property_name in ["surface_group", "floor_group", "speed_multiplier", "grip_multiplier"]:
			shown[child] = contact_type in ["floor", "on_floor"]
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var contact_type = str(properties.get("contact_type", "floor")).to_lower().replace(" ", "_")
	var landed = contact_type == "landed"
	# Landed is a one-shot event; legacy contact-loss and invert settings do not alter it.
	var invert = properties.get("invert", false) and not landed
	var require_contact_loss_first = properties.get("require_contact_loss_first", false) or landed
	# A variable/math speed is compared at runtime (as absf(value); 0 accepts any landing).
	var minimum_landing_speed = _literal_number("minimum_landing_speed", 0.0)
	var landing_speed_code := "absf(%s)" % _num("minimum_landing_speed")
	if minimum_landing_speed != null:
		minimum_landing_speed = absf(minimum_landing_speed)
		if not is_finite(minimum_landing_speed):
			minimum_landing_speed = 0.0
		landing_speed_code = "%.6f" % minimum_landing_speed

	var method_name = "is_on_floor"
	match contact_type:
		"wall", "on_wall":
			method_name = "is_on_wall"
		"ceiling", "on_ceiling":
			method_name = "is_on_ceiling"
		_:
			method_name = "is_on_floor"

	var warned_var = "_physics_sensor_warned_%s" % chain_name
	var armed_var = "_physics_sensor_contact_loss_armed_%s" % chain_name
	var member_vars: Array[String] = []
	member_vars.append("var %s: bool = false" % warned_var)
	member_vars.append("var %s: bool = false" % armed_var)
	var filter_landing = method_name == "is_on_floor" and require_contact_loss_first and not invert and (minimum_landing_speed == null or minimum_landing_speed > 0.0)
	if filter_landing:
		# Shared with the Character action, which captures this before move_and_slide().
		member_vars.append("var _logic_brick_pre_slide_velocity: Vector3 = Vector3.ZERO")

	var code_lines: Array[String] = []
	code_lines.append("# Physics sensor: %s" % _gd_string(str(method_name)))
	code_lines.append("var sensor_active = false")
	code_lines.append("if has_method(\"%s\"):" % _gd_string(str(method_name)))
	# Called dynamically so the script still compiles on hosts without the method
	# (e.g. a plain Node2D/Node3D); the else branch below then warns once.
	code_lines.append("\tvar _physics_contact_active = bool(call(\"%s\"))" % method_name)
	var floor_group := str(properties.get("floor_group", "")).strip_edges()
	var surface_check := method_name == "is_on_floor" and not landed
	if surface_check and not floor_group.is_empty():
		member_vars.append(KART_CONST)
		code_lines.append("\t_physics_contact_active = _physics_contact_active and LBKart.floor_in_group(self, \"%s\")" % _gd_string(floor_group))
	if invert:
		code_lines.append("\tsensor_active = not _physics_contact_active")
	elif require_contact_loss_first:
		code_lines.append("\tif not _physics_contact_active:")
		code_lines.append("\t\t%s = true" % armed_var)
		code_lines.append("\telif %s:" % armed_var)
		if filter_landing:
			code_lines.append("\t\tsensor_active = maxf(0.0, -_logic_brick_pre_slide_velocity.dot((get(\"up_direction\") as Vector3).normalized())) >= %s" % landing_speed_code)
		else:
			code_lines.append("\t\tsensor_active = true")
		code_lines.append("\t\t%s = false" % armed_var)
	else:
		code_lines.append("\tsensor_active = _physics_contact_active")
	code_lines.append("else:")
	code_lines.append("\tsensor_active = false")
	code_lines.append("\tif not %s:" % warned_var)
	code_lines.append("\t\tpush_warning(\"Physics Sensor: This node does not support %s(). Use it on a CharacterBody3D.\")" % _gd_string(str(method_name)))
	code_lines.append("\t\t%s = true" % warned_var)

	var speed_mult = _literal_number("speed_multiplier", 1.0)
	var grip_mult = _literal_number("grip_multiplier", 1.0)
	if surface_check and not (speed_mult != null and grip_mult != null and is_equal_approx(speed_mult, 1.0) and is_equal_approx(grip_mult, 1.0)):
		if not member_vars.has(KART_CONST):
			member_vars.append(KART_CONST)
		code_lines.append("# Tell Vehicle Physics what it is driving on")
		code_lines.append("if sensor_active:")
		code_lines.append("\tLBKart.set_surface(self, %s, %s)" % [_num("speed_multiplier", 1.0), _num("grip_multiplier", 1.0)])

	return {
		"sensor_code": "\n".join(code_lines),
		"member_vars": member_vars
	}
