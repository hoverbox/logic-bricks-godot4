@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Character Jump 2D - Applies a jump to a CharacterBody2D.
## Pair with Character 2D Physics for gravity and grounded behavior.
## In 2D, up is negative Y, so a jump sets velocity.y to a negative value.


func get_brick_info() -> Dictionary:
	return {"class": "Jump2DActuator", "name": "Character Jump 2D", "type": "actuator", "category": "Motion", "domain": "2d", "menu_order": 20}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Character Jump 2D"


func get_compatibility_error(node: Node) -> String:
	return "" if node is CharacterBody2D else "Requires CharacterBody2D"


func _initialize_properties() -> void:
	properties = {
		"mode": "jump",
		"jump_height": "80.0",
		"gravity_strength": "980.0",
		"max_jumps": "1",
		"inherit_platform_velocity": true,
		"ignore_jump_limit": false,
		# Jump feel (all off by default so existing setups behave the same)
		"use_coyote_time": false,
		"coyote_time": "0.1",
		"use_jump_buffer": false,
		"jump_buffer_time": "0.1",
		"use_variable_jump": false,
		"jump_action": "",
		"release_multiplier": "0.5",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "mode", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Jump:jump,Reset Jump Count:reset", "default": "jump"},
		{"name": "jump_height", "type": TYPE_STRING, "default": "80.0"},
		{"name": "gravity_strength", "type": TYPE_STRING, "default": "980.0"},
		{"name": "max_jumps", "type": TYPE_STRING, "default": "1"},
		{"name": "inherit_platform_velocity", "type": TYPE_BOOL, "default": true},
		{"name": "ignore_jump_limit", "type": TYPE_BOOL, "default": false},
		{"name": "use_coyote_time", "type": TYPE_BOOL, "default": false},
		{"name": "coyote_time", "type": TYPE_STRING, "default": "0.1"},
		{"name": "use_jump_buffer", "type": TYPE_BOOL, "default": false},
		{"name": "jump_buffer_time", "type": TYPE_STRING, "default": "0.1"},
		{"name": "use_variable_jump", "type": TYPE_BOOL, "default": false},
		{
			"name": "jump_action", "required": true, "required_label": "an Input action", "required_if": {"mode": "jump", "use_variable_jump": true},
			"type": TYPE_STRING,
			"input_action_picker": true,
			"default": ""
		},
		{"name": "release_multiplier", "type": TYPE_STRING, "default": "0.5"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Applies a jump to a CharacterBody2D. Pair with Character Physics for gravity and grounded behavior.",
		"mode": "Jump launches the character. Reset Jump Count restores Max Jumps without changing velocity. Trigger reset when attaching to a wall or reaching a checkpoint.",
		"jump_height": "Approximate jump height in pixels.",
		"gravity_strength": "Gravity used to calculate the launch speed.",
		"max_jumps": "Jump: jumps allowed before landing. Reset Jump Count: jumps to restore; use the same value as your normal Jump action.",
		"inherit_platform_velocity": "Carry horizontal moving-platform velocity when jumping from a platform.",
		"ignore_jump_limit": "Jump even when no normal jumps remain. Useful for enemy stomps, bounce pads, knockback launches, and other forced jumps. Does not consume the normal jump counter.",
		"use_coyote_time": "Coyote Time: the player can still jump for a moment after walking off a ledge.\nWithout it, walking off a ledge uses up the ground jump at once; extra jumps from Max Jumps (double jump) still work in the air.",
		"coyote_time": "Seconds after leaving the ground that a jump still counts as a ground jump. 0.1 is a good start. Accepts numbers, variable names, or math expressions.",
		"use_jump_buffer": "Jump Buffer: pressing jump just before landing is remembered, and the character jumps the moment it lands.",
		"jump_buffer_time": "Seconds an early jump press is remembered. 0.1 is a good start. Accepts numbers, variable names, or math expressions.",
		"use_variable_jump": "Variable Jump: hold the jump button for a full jump, tap it for a short hop.\nUse it on the player's jump only. An AI or scripted jump isn't holding a button, so it would always hop.",
		"jump_action": "The Input Map action the player holds while jumping. Usually the same action as the Input sensor that triggers this jump.",
		"release_multiplier": "How much upward speed is kept when the button is let go early. 0.5 = half speed (short hop), 1 = no change. Accepts numbers, variable names, or math expressions.",
	}


## Member variables this brick declares that keep their value when the node
## changes state (other state-specific variables are reset on state entry).
## Platform velocity is shared with the Character 2D brick; jump-feel timers
## must survive a "press jump -> enter Jump state" transition.
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_inherited_platform_velocity*", "_logic_brick_jump_*"])


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var jumping = str(properties.get("mode", "jump")) != "reset"
	var forced = bool(properties.get("ignore_jump_limit", false))
	var coyote = bool(properties.get("use_coyote_time", false))
	var buffer = bool(properties.get("use_jump_buffer", false))
	var variable = bool(properties.get("use_variable_jump", false))
	for child in _get_field_names():
		match str(child):
			"jump_height", "gravity_strength", "inherit_platform_velocity", "ignore_jump_limit", "use_variable_jump":
				shown[child] = jumping
			# Coyote Time and Jump Buffer only matter for jumps that use the jump counter
			"use_coyote_time", "use_jump_buffer":
				shown[child] = jumping and not forced
			"coyote_time":
				shown[child] = jumping and not forced and coyote
			"jump_buffer_time":
				shown[child] = jumping and not forced and buffer
			"jump_action", "release_multiplier":
				shown[child] = jumping and variable
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	if str(properties.get("mode", "jump")) == "reset":
		return {"actuator_code": "# Jump 2D — reset jump count without launching\nset_meta('_logic_brick_jumps_remaining', maxi(0, int(%s)))" % _gd_string(str(_numeric_expr(properties.get("max_jumps", "1"))))}

	var h = _numeric_expr(properties.get("jump_height", "80.0"))
	var g = _numeric_expr(properties.get("gravity_strength", "980.0"))
	var m = _numeric_expr(properties.get("max_jumps", "1"))
	var inherit_platform_velocity: bool = properties.get("inherit_platform_velocity", true)
	var ignore_limit: bool = properties.get("ignore_jump_limit", false)
	var jump_action := str(properties.get("jump_action", "")).strip_edges()
	var use_coyote: bool = bool(properties.get("use_coyote_time", false)) and not ignore_limit
	var use_buffer: bool = bool(properties.get("use_jump_buffer", false)) and not ignore_limit
	var use_variable: bool = bool(properties.get("use_variable_jump", false)) and not jump_action.is_empty()
	var coyote_expr = _numeric_expr(properties.get("coyote_time", "0.1"))
	var buffer_expr = _numeric_expr(properties.get("jump_buffer_time", "0.1"))
	var release_expr = _numeric_expr(properties.get("release_multiplier", "0.5"))
	# maxf() guards against a negative height/gravity making the launch NaN.
	var launch: String = "velocity.y = -sqrt(maxf(0.0, 2.0 * float(%s) * float(%s)))" % [g, h]
	var cut_flag: String = "true" if use_variable else "false"

	var member_vars: Array[String] = [
		"var _inherited_platform_velocity_2d: Vector2 = Vector2.ZERO",
		"var _logic_brick_jump_air_time: float = 0.0",      # seconds since last standing on the floor
		"var _logic_brick_jump_launched: bool = false",     # left the ground by jumping (not by walking off)
		"var _logic_brick_jump_buffer_age: float = 999.0",  # seconds since an early, buffered press
		"var _logic_brick_jump_cut_pending: bool = false",  # Variable Jump may still cut this jump
	]

	member_vars.append("")
	member_vars.append("func _lb_jump_on_ground() -> bool:")
	member_vars.append("\t# Standing on a floor, and (when Character Physics lists Ground Groups) on one of those groups.")
	member_vars.append("\tif not is_on_floor():")
	member_vars.append("\t\treturn false")
	member_vars.append("\tvar _lb_groups: Array = get_meta(\"_lb_ground_groups\", [])")
	member_vars.append("\tif _lb_groups.is_empty():")
	member_vars.append("\t\treturn true")
	member_vars.append("\tfor _lb_i in get_slide_collision_count():")
	member_vars.append("\t\tvar _lb_col = get_slide_collision(_lb_i)")
	member_vars.append("\t\tif _lb_col == null or _lb_col.get_normal().dot(up_direction) <= cos(floor_max_angle):")
	member_vars.append("\t\t\tcontinue")
	member_vars.append("\t\tvar _lb_collider = _lb_col.get_collider()")
	member_vars.append("\t\tif _lb_collider:")
	member_vars.append("\t\t\tfor _lb_g in _lb_groups:")
	member_vars.append("\t\t\t\tif _lb_collider.is_in_group(str(_lb_g)):")
	member_vars.append("\t\t\t\t\treturn true")
	member_vars.append("\treturn false")
	var l: Array[String] = []
	l.append("if not (self is CharacterBody2D):")
	l.append("\tpush_warning(\"Character Jump 2D requires CharacterBody2D\")")
	l.append("else:")
	l.append("\tvar _jumps_remaining = int(get_meta('_logic_brick_jumps_remaining', int(%s)))" % m)
	# Refill only when grounded and not already rising: is_on_floor() still
	# reports the previous move until move_and_slide() runs, so a second jump in
	# the same tick must not refill the counter (matches the 3D Character Jump).
	l.append("\tif _lb_jump_on_ground() and velocity.y >= 0.0: _jumps_remaining = int(%s)" % m)
	if use_coyote:
		l.append("\t# Coyote Time — a late press just after walking off a ledge still counts as a ground jump")
		l.append("\tif not _lb_jump_on_ground() and not _logic_brick_jump_launched:")
		l.append("\t\tif _logic_brick_jump_air_time <= float(%s):" % coyote_expr)
		l.append("\t\t\t_jumps_remaining = int(%s)" % m)
		l.append("\t\telif _jumps_remaining >= int(%s):" % m)
		l.append("\t\t\t# Too late: the ground jump is gone, but air jumps (double jump) remain")
		l.append("\t\t\t_jumps_remaining = maxi(0, int(%s) - 1)" % m)
	if not use_coyote and not ignore_limit:
		l.append("\t# Walked off a ledge (didn't jump): the ground jump is gone, air jumps remain")
		l.append("\tif not _lb_jump_on_ground() and not _logic_brick_jump_launched and _jumps_remaining >= int(%s):" % m)
		l.append("\t\t_jumps_remaining = maxi(0, int(%s) - 1)" % m)
	if ignore_limit:
		if inherit_platform_velocity:
			l.append("\tif is_on_floor(): _inherited_platform_velocity_2d = Vector2(get_platform_velocity().x, 0.0)")
		l.append("\t" + launch)
		l.append("\t_logic_brick_jump_launched = true")
		l.append("\t_logic_brick_jump_cut_pending = " + cut_flag)
	else:
		l.append("\tif _jumps_remaining > 0:")
		if inherit_platform_velocity:
			l.append("\t\tif is_on_floor(): _inherited_platform_velocity_2d = Vector2(get_platform_velocity().x, 0.0)")
		l.append("\t\t" + launch)
		l.append("\t\t_jumps_remaining -= 1")
		l.append("\t\t_logic_brick_jump_launched = true")
		l.append("\t\t_logic_brick_jump_buffer_age = 999.0")
		l.append("\t\t_logic_brick_jump_cut_pending = " + cut_flag)
		if use_buffer:
			l.append("\telse:")
			l.append("\t\t# Jump Buffer — no jumps left right now, so remember the press and jump on landing")
			l.append("\t\t_logic_brick_jump_buffer_age = 0.0")
	l.append("\tset_meta('_logic_brick_jumps_remaining', _jumps_remaining)")

	# Per-frame jump timing (see the 3D Character Jump for why each block is one entry).
	var pre_process: Array[String] = []
	# Always tracked: without Coyote Time, walking off a ledge must still use up
	# the ground jump, which needs to know whether we left the floor by jumping.
	pre_process.append(_block([
		"# Character Jump 2D timing: time in the air, time since a buffered press",
		"if _lb_jump_on_ground() and velocity.y >= 0.0:",
		"\t_logic_brick_jump_air_time = 0.0",
		"\t_logic_brick_jump_launched = false",
		"else:",
		"\t_logic_brick_jump_air_time += delta",
		"_logic_brick_jump_buffer_age += delta",
	]))
	if use_buffer:
		var buffer_lines: Array[String] = [
			"# Jump Buffer: an early press jumps the moment we land",
			"if _logic_brick_jump_buffer_age <= float(%s) and _lb_jump_on_ground() and velocity.y >= 0.0:" % buffer_expr,
			"\t_logic_brick_jump_buffer_age = 999.0",
		]
		if inherit_platform_velocity:
			buffer_lines.append("\t_inherited_platform_velocity_2d = Vector2(get_platform_velocity().x, 0.0)")
		buffer_lines.append("\t" + launch)
		buffer_lines.append("\tset_meta('_logic_brick_jumps_remaining', maxi(0, int(%s) - 1))" % m)
		buffer_lines.append("\t_logic_brick_jump_launched = true")
		buffer_lines.append("\t_logic_brick_jump_cut_pending = " + cut_flag)
		pre_process.append(_block(buffer_lines))
	if use_variable:
		var action: String = _gd_string(jump_action)
		pre_process.append(_block([
			"# Variable Jump: letting go of \"%s\" while rising cuts the jump short" % action,
			"if _logic_brick_jump_cut_pending:",
			"\tif velocity.y >= 0.0:",
			"\t\t_logic_brick_jump_cut_pending = false",
			"\telif InputMap.has_action(\"%s\") and not Input.is_action_pressed(\"%s\"):" % [action, action],
			"\t\tvelocity.y *= clampf(float(%s), 0.0, 1.0)" % release_expr,
			"\t\t_logic_brick_jump_cut_pending = false",
		]))

	var result: Dictionary = {"actuator_code": "\n".join(l), "member_vars": member_vars}
	if pre_process.size() > 0:
		result["pre_process_code"] = pre_process
	return result


## Join lines into one pre/post-process entry. The manager indents each entry
## with one tab, so the following lines get that tab added here.
func _block(lines: Array) -> String:
	return "\n\t".join(PackedStringArray(lines))
