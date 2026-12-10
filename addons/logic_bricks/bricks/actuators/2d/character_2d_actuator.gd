@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Character 2D Physics Actuator
## Finalizes CharacterBody2D movement once per physics frame.
## Motion 2D bricks add requested movement; this brick applies gravity,
## friction, acceleration, snapping, slope limits, bounce, and move_and_slide().

func get_brick_info() -> Dictionary:
	return {
		"class": "Character2DActuator",
		"name": "Character 2D Physics",
		"type": "actuator",
		"category": "Motion",
		"domain": "2d",
		"menu_order": 10,
		"aliases": ["Character2DPhysicsActuator"]
	}

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Character 2D Physics"

func get_compatibility_error(node: Node) -> String:
	return "" if node is CharacterBody2D else "Requires CharacterBody2D"

func _initialize_properties() -> void:
	properties = {
		"gravity_strength": "980.0",
		"max_fall_speed": "1000.0",
		"floor_snap_length": "1.0",
		"slope_limit": "45.0",
		"use_acceleration": false,
		"acceleration": "1.0",
		"friction": "1.0",
		"bounce": "0.0",
		"ground_groups": "",
		"platform_groups": ""
	}

func get_property_definitions() -> Array:
	return [
		{"name": "gravity_strength", "type": TYPE_STRING, "default": "980.0"},
		{"name": "max_fall_speed", "type": TYPE_STRING, "default": "1000.0"},
		{"name": "floor_snap_length", "type": TYPE_STRING, "default": "1.0"},
		{"name": "slope_limit", "type": TYPE_STRING, "default": "45.0"},
		{"name": "use_acceleration", "type": TYPE_BOOL, "default": false},
		{"name": "acceleration", "type": TYPE_STRING, "default": "1.0"},
		{"name": "friction", "type": TYPE_STRING, "default": "1.0"},
		{"name": "bounce", "type": TYPE_STRING, "default": "0.0"},
		{"name": "ground_groups", "type": TYPE_STRING, "default": "", "placeholder": "Enter ground groups", "group_picker": true, "group_picker_multi": true},
		# platform_groups is no longer shown: CharacterBody2D already rides every
		# moving floor itself, and the setting was never used by generated code.
	]

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Applies reusable character physics to a CharacterBody2D. Pair with Position and Character Jump for player movement.",
		"gravity_strength": "Downward acceleration. Accepts a number, variable, or expression.",
		"max_fall_speed": "Maximum downward speed while falling.",
		"ground_groups": "Optional comma-separated groups that count as ground. Empty = any floor.",
	}

## Member variables this brick declares that keep their value when the node
## changes state (other state-specific variables are reset on state entry).
## Character movement, jump and moving-platform state is shared with Jump and
## Movement bricks and must not be wiped when the node changes state.
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_logic_brick_character_*", "_on_ground*", "_moving_platform_*", "_inherited_platform_velocity*", "_logic_brick_pre_slide_velocity*", "_jumps_remaining*", "_max_jumps*"])


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var gravity_expr := _numeric_expr(properties.get("gravity_strength", "980.0"))
	var max_fall_expr := _numeric_expr(properties.get("max_fall_speed", "1000.0"))
	var floor_snap_expr := _numeric_expr(properties.get("floor_snap_length", "1.0"))
	var slope_limit_expr := _numeric_expr(properties.get("slope_limit", "45.0"))
	var acceleration_expr := _numeric_expr(properties.get("acceleration", "1.0"))
	var friction_expr := _numeric_expr(properties.get("friction", "1.0"))
	var bounce_expr := _numeric_expr(properties.get("bounce", "0.0"))
	var use_acceleration: bool = bool(properties.get("use_acceleration", false))

	var member_vars := []
	member_vars.append("var _on_ground: bool = false")
	member_vars.append("const LBLine = preload(\"res://addons/logic_bricks/runtime/line_between.gd\")")  # Line Between rope hooks
	member_vars.append("var _jumps_remaining: int = 0")
	member_vars.append("var _max_jumps: int = 0")
	member_vars.append("var _logic_brick_character_2d_motion_active: bool = false")
	member_vars.append("var _logic_brick_character_2d_target_velocity: Vector2 = Vector2.ZERO")
	member_vars.append("var _logic_brick_pre_slide_velocity_2d: Vector2 = Vector2.ZERO")
	member_vars.append("var _moving_platform_velocity_2d: Vector2 = Vector2.ZERO")
	member_vars.append("var _inherited_platform_velocity_2d: Vector2 = Vector2.ZERO")
	member_vars.append("var _inherited_platform_velocity_2d_applied: Vector2 = Vector2.ZERO")
	# Movement requested by OTHER nodes' bricks (Position 2D on a named target,
	# Mouse 2D). Not cleared in pre-process, so it survives whichever node runs first.
	member_vars.append("var _logic_brick_character_2d_external_velocity: Vector2 = Vector2.ZERO")
	member_vars.append("var _logic_brick_character_2d_external_active: bool = false")

	var pre_process := []
	pre_process.append("# Character 2D Physics: clear requested movement before Motion 2D bricks run")
	pre_process.append("_logic_brick_character_2d_motion_active = false")
	pre_process.append("_logic_brick_character_2d_target_velocity = Vector2.ZERO")

	var actuator_code := []
	actuator_code.append("if not (self is CharacterBody2D):")
	actuator_code.append("\tpush_warning(\"Character 2D Physics requires CharacterBody2D\")")
	actuator_code.append("else:")
	actuator_code.append("\tfloor_snap_length = maxf(0.0, float(%s))" % floor_snap_expr)
	actuator_code.append("\tfloor_max_angle = deg_to_rad(maxf(0.0, float(%s)))" % slope_limit_expr)
	var ground_groups: Array[String] = []
	for g in str(properties.get("ground_groups", "")).split(","):
		if not g.strip_edges().is_empty():
			ground_groups.append(g.strip_edges())
	if ground_groups.is_empty():
		actuator_code.append("\t_on_ground = is_on_floor()")
	else:
		# Only a floor contact (not a wall) whose collider is in a ground group counts.
		var group_checks: Array[String] = []
		for g in ground_groups:
			group_checks.append("_lb_ground_collider.is_in_group(\"%s\")" % _gd_string(g))
		actuator_code.append("\t_on_ground = false")
		actuator_code.append("\tif is_on_floor():")
		actuator_code.append("\t\tfor _lb_ground_i in get_slide_collision_count():")
		actuator_code.append("\t\t\tvar _lb_ground_col = get_slide_collision(_lb_ground_i)")
		actuator_code.append("\t\t\tif _lb_ground_col == null or _lb_ground_col.get_normal().dot(up_direction) <= cos(floor_max_angle):")
		actuator_code.append("\t\t\t\tcontinue")
		actuator_code.append("\t\t\tvar _lb_ground_collider = _lb_ground_col.get_collider()")
		actuator_code.append("\t\t\tif _lb_ground_collider and (%s):" % " or ".join(group_checks))
		actuator_code.append("\t\t\t\t_on_ground = true")
		actuator_code.append("\t\t\t\tbreak")
	actuator_code.append("\t_moving_platform_velocity_2d = Vector2.ZERO")
	actuator_code.append("\tif absf(float(%s)) > 0.0001:" % gravity_expr)
	actuator_code.append("\t\tif _on_ground:")
	actuator_code.append("\t\t\t_inherited_platform_velocity_2d = Vector2.ZERO")
	actuator_code.append("\t\t\tif velocity.y >= 0.0:")
	actuator_code.append("\t\t\t\t_jumps_remaining = _max_jumps")
	actuator_code.append("\t\t\tif velocity.y > 0.0:")
	actuator_code.append("\t\t\t\tvelocity.y = 0.0")
	actuator_code.append("\t\telse:")
	actuator_code.append("\t\t\tvelocity.y += float(%s) * _delta" % gravity_expr)
	actuator_code.append("\t\t\tvelocity.y = minf(velocity.y, float(%s))" % max_fall_expr)
	actuator_code.append("\telse:")
	actuator_code.append("\t\tif _on_ground:")
	actuator_code.append("\t\t\t_jumps_remaining = _max_jumps")

	var post_process := []
	post_process.append("# Character 2D Physics: apply requested movement once, after all Motion 2D bricks")
	post_process.append("if _logic_brick_character_2d_external_active:")
	post_process.append("\t_logic_brick_character_2d_motion_active = true")
	post_process.append("\t_logic_brick_character_2d_target_velocity += _logic_brick_character_2d_external_velocity")
	post_process.append("\t_logic_brick_character_2d_external_active = false")
	post_process.append("\t_logic_brick_character_2d_external_velocity = Vector2.ZERO")
	post_process.append("if self is CharacterBody2D:")
	post_process.append("\tvar _logic_brick_2d_gravity_active := absf(float(%s)) > 0.0001" % gravity_expr)
	post_process.append("\tvar _logic_brick_2d_friction := clampf(float(%s), 0.0, 1.0)" % friction_expr)
	post_process.append("\tvar _logic_brick_2d_target := _logic_brick_character_2d_target_velocity")
	post_process.append("\tif _logic_brick_2d_target.length() > 0.001:")
	post_process.append("\t\tvar _logic_brick_2d_speed := maxf(absf(_logic_brick_2d_target.x), absf(_logic_brick_2d_target.y))")
	post_process.append("\t\tif _logic_brick_2d_speed > 0.0 and _logic_brick_2d_target.length() > _logic_brick_2d_speed:")
	post_process.append("\t\t\t_logic_brick_2d_target = _logic_brick_2d_target.normalized() * _logic_brick_2d_speed")
	post_process.append("\t# Platform momentum from a jump is part of velocity once: take last frame's")
	post_process.append("\t# share out BEFORE input and friction, then add it back after them, so")
	post_process.append("\t# friction never eats it and it never accumulates while airborne.")
	post_process.append("\tvelocity.x -= _inherited_platform_velocity_2d_applied.x")
	post_process.append("\t_inherited_platform_velocity_2d_applied = Vector2.ZERO")
	post_process.append("\tif _logic_brick_character_2d_motion_active:")
	if use_acceleration:
		post_process.append("\t\tvar _logic_brick_2d_accel_step := maxf(_logic_brick_2d_target.length(), 1.0) * clampf(float(%s), 0.0, 1.0) * 12.0 * delta" % acceleration_expr)
		post_process.append("\t\tif _logic_brick_2d_gravity_active:")
		post_process.append("\t\t\tvelocity.x = move_toward(velocity.x, _logic_brick_2d_target.x, _logic_brick_2d_accel_step)")
		post_process.append("\t\telse:")
		post_process.append("\t\t\tvelocity = velocity.move_toward(_logic_brick_2d_target, _logic_brick_2d_accel_step)")
	else:
		post_process.append("\t\tif _logic_brick_2d_gravity_active:")
		post_process.append("\t\t\tvelocity.x = _logic_brick_2d_target.x")
		post_process.append("\t\telse:")
		post_process.append("\t\t\tvelocity = _logic_brick_2d_target")
	post_process.append("\telse:")
	post_process.append("\t\tif _logic_brick_2d_friction > 0.0:")
	post_process.append("\t\t\tif _logic_brick_2d_gravity_active:")
	post_process.append("\t\t\t\tvar _logic_brick_2d_x_step := maxf(absf(velocity.x) * _logic_brick_2d_friction * 12.0, _logic_brick_2d_friction * 0.1) * delta")
	post_process.append("\t\t\t\tvelocity.x = move_toward(velocity.x, 0.0, _logic_brick_2d_x_step)")
	post_process.append("\t\t\telse:")
	post_process.append("\t\t\t\tvar _logic_brick_2d_stop_step := maxf(velocity.length() * _logic_brick_2d_friction * 12.0, _logic_brick_2d_friction * 0.1) * delta")
	post_process.append("\t\t\t\tvelocity = velocity.move_toward(Vector2.ZERO, _logic_brick_2d_stop_step)")
	post_process.append("\tif absf(velocity.x) < 0.01:")
	post_process.append("\t\tvelocity.x = 0.0")
	post_process.append("\tif not _logic_brick_2d_gravity_active and absf(velocity.y) < 0.01:")
	post_process.append("\t\tvelocity.y = 0.0")
	post_process.append("\tif not _on_ground and _inherited_platform_velocity_2d != Vector2.ZERO:")
	post_process.append("\t\tvelocity.x += _inherited_platform_velocity_2d.x")
	post_process.append("\t\t_inherited_platform_velocity_2d_applied = _inherited_platform_velocity_2d")
	post_process.append("\tif has_meta(\"_lb_rope\"): LBLine.before_move(self, delta)  # Line Between rope: swing + hold")
	post_process.append("\t_logic_brick_pre_slide_velocity_2d = velocity")
	post_process.append("\tmove_and_slide()")
	post_process.append("\tvar _logic_brick_2d_bounce := clampf(float(%s), 0.0, 1.0)" % bounce_expr)
	post_process.append("\tif _logic_brick_2d_bounce > 0.0 and _logic_brick_pre_slide_velocity_2d.y > 0.08:")
	post_process.append("\t\tfor _logic_brick_col_i in range(get_slide_collision_count()):")
	post_process.append("\t\t\tvar _logic_brick_col = get_slide_collision(_logic_brick_col_i)")
	post_process.append("\t\t\tif _logic_brick_col:")
	post_process.append("\t\t\t\tvar _logic_brick_normal = _logic_brick_col.get_normal()")
	post_process.append("\t\t\t\tvar _logic_brick_impact_speed = -_logic_brick_pre_slide_velocity_2d.dot(_logic_brick_normal)")
	post_process.append("\t\t\t\tif _logic_brick_normal.dot(up_direction) > cos(floor_max_angle) and _logic_brick_impact_speed > 0.08:")
	post_process.append("\t\t\t\t\tvelocity.y = -_logic_brick_impact_speed * _logic_brick_2d_bounce")
	post_process.append("\t\t\t\t\tbreak")
	post_process.append("\tif has_meta(\"_lb_rope\"): LBLine.after_move(self)  # Line Between rope: back onto its length, draw it")

	# Surface Attachment owns gravity and sliding while clinging.
	# Keep the normal chains running so detach inputs and movement requests still work.
	var attachment_guard = "if not bool(get_meta(\"_lb_surface_attached\", false)):"
	var unattached_code: Array[String] = [attachment_guard]
	for line in actuator_code:
		unattached_code.append("\t" + str(line))
	actuator_code = unattached_code
	var unattached_post: Array[String] = [attachment_guard]
	for line in post_process:
		unattached_post.append("\t" + str(line))
	post_process = unattached_post

	return {
		"actuator_code": "\n".join(actuator_code),
		"member_vars": member_vars,
		"pre_process_code": pre_process,
		"post_process_code": post_process,
		# Lets Motion 2D know a Character 2D Physics brick will consume its requests.
		"ready_code": ["set_meta(\"_lb_character_2d_physics\", true)", "set_meta(\"_lb_ground_groups\", %s)" % _groups_literal(ground_groups)] as Array[String],
	}


## Ground Groups as a GDScript array literal; Jump 2D reads it from meta so only
## floors in these groups refill and allow jumps.
func _groups_literal(groups: Array) -> String:
	var parts: Array[String] = []
	for g in groups:
		parts.append("\"%s\"" % _gd_string(str(g)))
	return "[" + ", ".join(parts) + "]"
