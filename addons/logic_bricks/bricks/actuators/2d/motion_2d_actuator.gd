@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Motion 2D Actuator
## For CharacterBody2D movement, this only requests/accumulates velocity for the frame.
## Character 2D Physics should be used once on the character to apply friction, gravity,
## diagonal normalization, and move_and_slide().

func get_brick_info() -> Dictionary:
	return {
		"class": "Motion2DActuator",
		"name": "Motion 2D",
		"type": "actuator",
		"category": "Motion",
		"domain": "2d",
		"description": "Legacy combined 2D motion actuator kept for existing graphs.",
		"menu_order": 9999,
		"hidden_menu": true,
	}

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Motion 2D"

func _initialize_properties() -> void:
	properties = {
		"target_node_name": "",
		"motion_type": "location",
		"movement_method": "character_velocity",
		"x": "0.0",
		"y": "0.0",
		"space": "local",
	}

func apply_context_defaults(node: Node) -> void:
	properties["movement_method"] = "character_velocity" if node is CharacterBody2D else "translate"

func get_compatibility_error(node: Node) -> String:
	var motion_type = str(properties.get("motion_type", "location")).to_lower()
	var method = str(properties.get("movement_method", "character_velocity")).to_lower().replace(" ", "_")
	if motion_type != "rotation" and method == "character_velocity" and not (node is CharacterBody2D):
		return "Character Velocity requires CharacterBody2D"
	return ""

func get_property_definitions() -> Array:
	return [
		{"name": "target_node_name", "type": TYPE_STRING, "default": "", "placeholder": "blank = self, or child/node name"},
		{"name": "motion_type", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Location,Rotation", "default": "location"},
		{"name": "movement_method", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Character Velocity,Translate,Position", "default": "character_velocity"},
		{"name": "x", "type": TYPE_STRING, "default": "0.0"},
		{"name": "y", "type": TYPE_STRING, "default": "0.0"},
		{"name": "space", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Local,Global", "default": "local"},
	]

func _safe_label(text: String) -> String:
	var result = text.to_lower().replace(" ", "_")
	result = result.replace("-", "_").replace(".", "_")
	if result.is_empty():
		result = "motion2d"
	return result

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Legacy combined 2D movement brick kept for existing graphs. New work is usually clearer with Position and Rotation bricks.",
	}

## Member variables this brick declares that keep their value when the node
## changes state (other state-specific variables are reset on state entry).
## Shared with the Character 2D brick, which consumes it every frame.
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_logic_brick_character_*"])


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var motion_type = str(properties.get("motion_type", "location")).to_lower()
	var movement_method = str(properties.get("movement_method", "character_velocity")).to_lower().replace(" ", "_")
	var space = str(properties.get("space", "local")).to_lower()
	var x_expr = _numeric_expr(properties.get("x", "0.0"))
	var y_expr = _numeric_expr(properties.get("y", "0.0"))
	var label = _safe_label(instance_name if not instance_name.is_empty() else chain_name)
	var target_name = str(properties.get("target_node_name", "")).strip_edges()
	var use_self = target_name.is_empty()
	var target_var = "self" if use_self else "_motion2d_target_" + label

	var member_vars: Array[String] = []
	if not use_self:
		member_vars.append("var %s = null" % target_var)

	# Shared with Character 2D Physics. Only Character Velocity uses these.
	if motion_type != "rotation" and movement_method == "character_velocity":
		member_vars.append("var _logic_brick_character_2d_motion_active: bool = false")
		member_vars.append("var _logic_brick_character_2d_target_velocity: Vector2 = Vector2.ZERO")

	var code_lines: Array[String] = []
	if use_self:
		code_lines.append("if not (self is Node2D):")
		code_lines.append("\tpush_warning(\"Motion 2D: self is not a Node2D\")")
		code_lines.append("else:")
	else:
		var escaped_target_name = _gd_string(target_name)
		code_lines.append("var _motion2d_name_%s = \"%s\"" % [label, escaped_target_name])
		code_lines.append("%s = _lb_find_target(_motion2d_name_%s)" % [target_var, label])
		code_lines.append("if not (%s is Node2D):" % target_var)
		code_lines.append("\tpush_warning(\"Motion 2D target is missing or is not Node2D\")")
		code_lines.append("else:")

	if motion_type == "rotation":
		code_lines.append("\t%s.rotation += deg_to_rad(%s)" % [target_var, x_expr])
	else:
		var vec_expr = "Vector2(%s, %s)" % [x_expr, y_expr]
		if movement_method == "translate":
			if space == "local":
				# Local: the direction turns with the target (Node2D.translate() moves
				# in parent space and would ignore the target's rotation).
				code_lines.append("\t%s.position += (%s).rotated(%s.rotation) * _delta" % [target_var, vec_expr, target_var])
			else:
				code_lines.append("\t%s.global_position += (%s) * _delta" % [target_var, vec_expr])
		elif movement_method == "position":
			if space == "local":
				code_lines.append("\t%s.position = %s" % [target_var, vec_expr])
			else:
				code_lines.append("\t%s.global_position = %s" % [target_var, vec_expr])
		else:
			code_lines.append("\tvar _motion2d_vec_%s := %s" % [label, vec_expr])
			code_lines.append("\tif %s is CharacterBody2D:" % target_var)
			if use_self:
				if space == "local":
					code_lines.append("\t\t_motion2d_vec_%s = _motion2d_vec_%s.rotated(rotation)" % [label, label])
				# Character 2D Physics consumes the request; without it, move directly.
				code_lines.append("\t\tif has_meta(\"_lb_character_2d_physics\"):")
				code_lines.append("\t\t\t_logic_brick_character_2d_motion_active = true")
				code_lines.append("\t\t\t_logic_brick_character_2d_target_velocity += _motion2d_vec_%s" % label)
				code_lines.append("\t\telse:")
				code_lines.append("\t\t\tvelocity = _motion2d_vec_%s" % label)
				code_lines.append("\t\t\tmove_and_slide()")
			else:
				code_lines.append("\t\tif %s == self:" % target_var)
				if space == "local":
					code_lines.append("\t\t\t_motion2d_vec_%s = _motion2d_vec_%s.rotated(rotation)" % [label, label])
				code_lines.append("\t\t\t_logic_brick_character_2d_motion_active = true")
				code_lines.append("\t\t\t_logic_brick_character_2d_target_velocity += _motion2d_vec_%s" % label)
				code_lines.append("\t\telse:")
				if space == "local":
					code_lines.append("\t\t\t_motion2d_vec_%s = _motion2d_vec_%s.rotated(%s.rotation)" % [label, label, target_var])
				# Another CharacterBody2D: hand the request to its Character 2D Physics
				# when it has one, otherwise move it here (velocity alone moves nothing).
				code_lines.append("\t\t\tif %s.has_meta(\"_lb_character_2d_physics\"):" % target_var)
				code_lines.append("\t\t\t\t%s.set(\"_logic_brick_character_2d_external_active\", true)" % target_var)
				code_lines.append("\t\t\t\t%s.set(\"_logic_brick_character_2d_external_velocity\", %s.get(\"_logic_brick_character_2d_external_velocity\") + _motion2d_vec_%s)" % [target_var, target_var, label])
				code_lines.append("\t\t\telse:")
				code_lines.append("\t\t\t\t%s.velocity = _motion2d_vec_%s" % [target_var, label])
				code_lines.append("\t\t\t\t%s.move_and_slide()" % target_var)
			code_lines.append("\telse:")
			if space == "local":
				code_lines.append("\t\t%s.position += _motion2d_vec_%s.rotated(%s.rotation) * _delta" % [target_var, label, target_var])
			else:
				code_lines.append("\t\t%s.global_position += _motion2d_vec_%s * _delta" % [target_var, label])

	return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}
