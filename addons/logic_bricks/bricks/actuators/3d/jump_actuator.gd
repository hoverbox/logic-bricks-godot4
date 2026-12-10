@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Jump Actuator - Applies a jump impulse to a CharacterBody3D
##
## Designed to work alongside the Character Actuator.
## The Character Actuator manages gravity and resets _jumps_remaining when grounded.
## This actuator fires the jump impulse whenever its sensor chain activates —
## so you can trigger it from an InputMap Sensor, a Proximity Sensor, a Message Sensor,
## or any other sensor without needing a jump_action on the Character Actuator.
##
## Usage:
##   Chain 1 (Always): Character Actuator  — gravity + ground detection + move_and_slide
##   Chain 2 (InputMap "jump", Just Pressed): Jump Actuator  — player jump
##   Chain 3 (Proximity / Message / etc.):   Jump Actuator  — AI / scripted jump


func get_brick_info() -> Dictionary:
	return {
		"class": "JumpActuator",
		"name": "Character Jump",
		"type": "actuator",
		"category": "Motion",
		"description": "Jump or reset the available jump count on a CharacterBody3D. Pair with Character Physics for gravity and ground detection.",
		"menu_order": 20,
		"domain": "3d"
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Character Jump"


func get_compatibility_error(node: Node) -> String:
	return "" if node is CharacterBody3D else "Requires CharacterBody3D"


func _initialize_properties() -> void:
	properties = {
		"mode": "jump",
		"jump_height": "4.5",              # Desired jump height in units; accepts numbers, variables, or expressions
		"gravity_strength": "9.8",         # Must match Character Actuator; accepts numbers, variables, or expressions
		"max_jumps": "1",                  # 1 = single jump, 2 = double jump, etc.; accepts numbers, variables, or expressions
		"inherit_platform_velocity": true, # Carry horizontal platform velocity on jump
		"ignore_jump_limit": false,       # Force jump without using the shared jump counter
		# Jump feel (all off by default so existing setups behave the same)
		"use_coyote_time": false,          # A late press just after leaving a ledge still jumps
		"coyote_time": "0.1",              # Seconds
		"use_jump_buffer": false,          # An early press just before landing jumps on landing
		"jump_buffer_time": "0.1",         # Seconds
		"use_variable_jump": false,        # Releasing the jump button early makes a shorter jump
		"jump_action": "",                 # Input Map action that is held for a full-height jump
		"release_multiplier": "0.5",       # 0..1 upward speed kept when the button is released early
	}


func get_property_definitions() -> Array:
	return [
		{"name": "mode", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Jump:jump,Reset Jump Count:reset", "default": "jump"},
		{
			"name": "jump_height",
			"type": TYPE_STRING,
			"default": "4.5"
		},
		{
			"name": "gravity_strength",
			"type": TYPE_STRING,
			"default": "9.8"
		},
		{
			"name": "max_jumps",
			"type": TYPE_STRING,
			"default": "1"
		},
		{
			"name": "inherit_platform_velocity",
			"type": TYPE_BOOL,
			"default": true
		},
		{
			"name": "ignore_jump_limit",
			"type": TYPE_BOOL,
			"default": false
		},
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
		"_description": "Applies a jump impulse to a CharacterBody3D.\n\nPair with any sensor — InputMap, Proximity, Message, etc.\nThe Character Actuator handles gravity and resets the jump counter when grounded.\nBoth actuators share _jumps_remaining and _on_ground automatically.",
		"mode": "Jump launches the character. Reset Jump Count restores Max Jumps without changing velocity. Trigger reset when attaching to a wall or reaching a checkpoint.",
		"jump_height": "Target jump height in world units. Accepts numbers, variable names, or math expressions.",
		"gravity_strength": "Must match the gravity_strength set on the Character Actuator. Accepts numbers, variable names, or math expressions.",
		"max_jumps": "Jump: jumps allowed before landing. Reset Jump Count: jumps to restore; use the same value as your normal Jump action. Accepts numbers, variable names, or integer expressions. 1 = single, 2 = double jump, etc.",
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


## Convert a value to a code expression.
## If it's a number (or string of a number), returns the numeric literal.
## Otherwise returns it as-is (a variable name or expression).
## Member variables this brick declares that keep their value when the node
## changes state (other state-specific variables are reset on state entry).
## Jump count and ground/platform state carry across states, so a jump that
## enters a new state still has its jumps (press jump -> enter Jump state -> jump).
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_on_ground*", "_moving_platform_*", "_inherited_platform_velocity*", "_jumps_remaining*", "_max_jumps*", "_logic_brick_jump_*"])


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
	var jump_height = properties.get("jump_height", "4.5")
	var gravity_strength = properties.get("gravity_strength", "9.8")
	var max_jumps = properties.get("max_jumps", "1")
	if str(properties.get("mode", "jump")) == "reset":
		return {
			"actuator_code": "# Jump — reset jump count without launching\n_max_jumps = maxi(0, int(%s))\n_jumps_remaining = _max_jumps" % _gd_string(str(_numeric_expr(max_jumps))),
			"member_vars": ["var _jumps_remaining: int = 0", "var _max_jumps: int = 0"],
		}
	var inherit_platform_velocity = properties.get("inherit_platform_velocity", true)
	var ignore_jump_limit = properties.get("ignore_jump_limit", false)
	var jump_action := str(properties.get("jump_action", "")).strip_edges()
	var use_coyote: bool = bool(properties.get("use_coyote_time", false)) and not ignore_jump_limit
	var use_buffer: bool = bool(properties.get("use_jump_buffer", false)) and not ignore_jump_limit
	var use_variable: bool = bool(properties.get("use_variable_jump", false)) and not jump_action.is_empty()
	var coyote_expr = _numeric_expr(properties.get("coyote_time", "0.1"))
	var buffer_expr = _numeric_expr(properties.get("jump_buffer_time", "0.1"))
	var release_expr = _numeric_expr(properties.get("release_multiplier", "0.5"))

	var member_vars: Array[String] = []
	var ready_lines: Array[String] = []
	var code_lines: Array[String] = []
	var pre_process: Array[String] = []

	# Jump feel state, shared by every Character Jump on this node.
	member_vars.append("var _logic_brick_jump_air_time: float = 0.0")       # seconds since last standing on the floor
	member_vars.append("var _logic_brick_jump_launched: bool = false")      # left the ground by jumping (not by walking off)
	member_vars.append("var _logic_brick_jump_buffer_age: float = 999.0")   # seconds since an early, buffered press
	member_vars.append("var _logic_brick_jump_cut_pending: bool = false")   # Variable Jump may still cut this jump

	# Declare shared variables — the manager deduplicates these, so it is safe
	# if the Character Actuator also declares them. The ready_lines below always
	# run and set the authoritative values.
	member_vars.append("var _jumps_remaining: int = 0")
	member_vars.append("var _max_jumps: int = 0")
	member_vars.append("var _on_ground: bool = false")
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
	member_vars.append("var _moving_platform_velocity: Vector3 = Vector3.ZERO")
	member_vars.append("var _inherited_platform_velocity: Vector3 = Vector3.ZERO")

	var jump_height_expr = _numeric_expr(jump_height)
	var gravity_expr = _numeric_expr(gravity_strength)
	var max_jumps_expr = _numeric_expr(max_jumps)

	# _ready: configure max jumps (runs after all member-var initialisers)
	ready_lines.append("# Jump Actuator: set max_jumps")
	ready_lines.append("_max_jumps = int(%s)" % max_jumps_expr)
	ready_lines.append("_jumps_remaining = int(%s)" % max_jumps_expr)

	# Actuator body — runs when the sensor chain fires.
	# Re-sync max_jumps here instead of relying only on _ready(). This protects the
	# counter from stale generated scripts, state changes, or another shared jump
	# actuator value overwriting _max_jumps. Preserve jumps already consumed so
	# changing 1 -> 2 grants exactly one additional airborne jump, not a full refill.
	code_lines.append("# Jump — keep the configured jump count synchronized")
	code_lines.append("var _configured_max_jumps := maxi(0, int(%s))" % max_jumps_expr)
	code_lines.append("if _configured_max_jumps != _max_jumps:")
	code_lines.append("\tvar _used_jumps := maxi(0, _max_jumps - _jumps_remaining)")
	code_lines.append("\t_max_jumps = _configured_max_jumps")
	code_lines.append("\t_jumps_remaining = maxi(0, _max_jumps - _used_jumps)")
	code_lines.append("# Refresh only while truly grounded and not already moving upward")
	code_lines.append("if _lb_jump_on_ground() and velocity.y <= 0.0:")
	code_lines.append("\t_jumps_remaining = _max_jumps")
	if use_coyote:
		code_lines.append("# Coyote Time — a late press just after walking off a ledge still counts as a ground jump")
		code_lines.append("if not _lb_jump_on_ground() and not _logic_brick_jump_launched:")
		code_lines.append("\tif _logic_brick_jump_air_time <= float(%s):" % coyote_expr)
		code_lines.append("\t\t_jumps_remaining = _max_jumps")
		code_lines.append("\telif _jumps_remaining >= _max_jumps:")
		code_lines.append("\t\t# Too late: the ground jump is gone, but air jumps (double jump) remain")
		code_lines.append("\t\t_jumps_remaining = maxi(0, _max_jumps - 1)")
	if not use_coyote and not ignore_jump_limit:
		code_lines.append("# Walked off a ledge (didn't jump): the ground jump is gone, air jumps remain")
		code_lines.append("if not _lb_jump_on_ground() and not _logic_brick_jump_launched and _jumps_remaining >= _max_jumps:")
		code_lines.append("\t_jumps_remaining = maxi(0, _max_jumps - 1)")
	if ignore_jump_limit:
		code_lines.append("# Forced jump — ignore and preserve the normal jump counter")
		if inherit_platform_velocity:
			code_lines.append("if _on_ground and _moving_platform_velocity != Vector3.ZERO:")
			code_lines.append("\t_inherited_platform_velocity = Vector3(_moving_platform_velocity.x, 0.0, _moving_platform_velocity.z)")
		code_lines.append("velocity.y = sqrt(maxf(0.0, 2.0 * (%s) * (%s)))" % [gravity_expr, jump_height_expr])
		code_lines.append("_logic_brick_jump_launched = true")
		code_lines.append("_logic_brick_jump_cut_pending = %s" % ("true" if use_variable else "false"))
	else:
		code_lines.append("if _jumps_remaining > 0:")
		if inherit_platform_velocity:
			code_lines.append("\tif _on_ground and _moving_platform_velocity != Vector3.ZERO:")
			code_lines.append("\t\t_inherited_platform_velocity = Vector3(_moving_platform_velocity.x, 0.0, _moving_platform_velocity.z)")
		code_lines.append("\t# v = sqrt(2 * gravity * height)")
		code_lines.append("\tvelocity.y = sqrt(maxf(0.0, 2.0 * (%s) * (%s)))" % [gravity_expr, jump_height_expr])
		code_lines.append("\t_jumps_remaining -= 1")
		code_lines.append("\t_logic_brick_jump_launched = true")
		code_lines.append("\t_logic_brick_jump_buffer_age = 999.0")
		code_lines.append("\t_logic_brick_jump_cut_pending = %s" % ("true" if use_variable else "false"))
		if use_buffer:
			code_lines.append("else:")
			code_lines.append("\t# Jump Buffer — no jumps left right now, so remember the press and jump on landing")
			code_lines.append("\t_logic_brick_jump_buffer_age = 0.0")

	# Per-frame jump timing. Pre-process runs every physics frame (even when the
	# jump chain doesn't fire), before the chains and before Character Physics'
	# move_and_slide(). Each block is ONE entry so the manager's per-line
	# de-duplication can't drop an "else:" shared with another brick, and an
	# identical block from a second Jump brick is only emitted once.
	# Always tracked: without Coyote Time, walking off a ledge must still use up
	# the ground jump, which needs to know whether we left the floor by jumping.
	pre_process.append(_block([
		"# Character Jump timing: time in the air, time since a buffered press",
		"if _lb_jump_on_ground() and velocity.y <= 0.0:",
		"\t_logic_brick_jump_air_time = 0.0",
		"\t_logic_brick_jump_launched = false",
		"else:",
		"\t_logic_brick_jump_air_time += delta",
		"_logic_brick_jump_buffer_age += delta",
	]))
	if use_buffer:
		var buffer_lines: Array[String] = [
			"# Jump Buffer: an early press jumps the moment we land",
			"if _logic_brick_jump_buffer_age <= float(%s) and _lb_jump_on_ground() and velocity.y <= 0.0:" % buffer_expr,
			"\t_logic_brick_jump_buffer_age = 999.0",
		]
		if inherit_platform_velocity:
			buffer_lines.append("\tif _on_ground and _moving_platform_velocity != Vector3.ZERO:")
			buffer_lines.append("\t\t_inherited_platform_velocity = Vector3(_moving_platform_velocity.x, 0.0, _moving_platform_velocity.z)")
		buffer_lines.append("\tvelocity.y = sqrt(maxf(0.0, 2.0 * (%s) * (%s)))" % [gravity_expr, jump_height_expr])
		buffer_lines.append("\t_jumps_remaining = maxi(0, _max_jumps - 1)")
		buffer_lines.append("\t_logic_brick_jump_launched = true")
		buffer_lines.append("\t_logic_brick_jump_cut_pending = %s" % ("true" if use_variable else "false"))
		pre_process.append(_block(buffer_lines))
	if use_variable:
		var action := _gd_string(jump_action)
		pre_process.append(_block([
			"# Variable Jump: letting go of \"%s\" while rising cuts the jump short" % action,
			"if _logic_brick_jump_cut_pending:",
			"\tif velocity.y <= 0.0:",
			"\t\t_logic_brick_jump_cut_pending = false",
			"\telif InputMap.has_action(\"%s\") and not Input.is_action_pressed(\"%s\"):" % [action, action],
			"\t\tvelocity.y *= clampf(float(%s), 0.0, 1.0)" % release_expr,
			"\t\t_logic_brick_jump_cut_pending = false",
		]))

	var result = {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars,
	}
	if pre_process.size() > 0:
		result["pre_process_code"] = pre_process

	if ready_lines.size() > 0:
		result["ready_code"] = ready_lines

	return result


## Join lines into one pre/post-process entry. The manager indents each entry
## with one tab, so the following lines get that tab added here.
func _block(lines: Array) -> String:
	return "\n\t".join(PackedStringArray(lines))
