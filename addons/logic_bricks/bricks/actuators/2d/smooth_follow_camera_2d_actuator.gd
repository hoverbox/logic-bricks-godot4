@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Smooth Follow Camera 2D Actuator
## Camera2D smoothly follows this Node2D while maintaining its initial offset.

func get_brick_info() -> Dictionary:
	return {"class":"SmoothFollowCamera2DActuator","name":"Smooth Follow Camera","type":"actuator","category":"Camera","domain":"2d","menu_order":320}

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Smooth Follow Camera"

func _initialize_properties() -> void:
	properties = {
		"camera_node_name": "Camera2D",
		"positioning": "Keep Offset",
		"position_offset_amount": 100.0,
		"follow_speed": 5.0,
		"dead_zone_x": 0.0,
		"dead_zone_y": 0.0,
		"follow_pos_x": true,
		"follow_pos_y": true,
		"rotation_source_node_name": "",
		"follow_rotation": false,
		"rotation_speed": 5.0,
	}

func get_property_definitions() -> Array:
	return [
		{"name":"camera_node_name", "required": true, "required_label": "a Camera2D node name","type":TYPE_STRING,"default":"Camera2D","placeholder":"Camera2D node name"},
		{"name":"positioning","type":TYPE_STRING,"hint":PROPERTY_HINT_ENUM,"hint_string":"Keep Offset,Left,Center,Right","default":"Keep Offset"},
		{"name":"position_offset_amount","type":TYPE_FLOAT,"hint":PROPERTY_HINT_RANGE,"hint_string":"0.0,10000.0,1.0","default":100.0},
		{"name":"follow_speed","type":TYPE_FLOAT,"default":5.0},
		{"name":"dead_zone_x","type":TYPE_FLOAT,"default":0.0},
		{"name":"dead_zone_y","type":TYPE_FLOAT,"default":0.0},
		{"name":"follow_pos_x","type":TYPE_BOOL,"default":true},
		{"name":"follow_pos_y","type":TYPE_BOOL,"default":true},
		{"name":"rotation_source_node_name","type":TYPE_STRING,"default":"","placeholder":"Blank = this node"},
		{"name":"follow_rotation","type":TYPE_BOOL,"default":false},
		{"name":"rotation_speed","type":TYPE_FLOAT,"default":5.0},
	]

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Smoothly follows this Node2D with the named Camera2D while maintaining the camera's initial offset from the target.",
		"camera_node_name": "Name of the Camera2D node to move.",
		"positioning": "Horizontal framing relative to the followed node. Keep Offset preserves the captured X offset; Left/Center/Right set an explicit horizontal framing.",
		"position_offset_amount": "Horizontal distance used by Left or Right positioning, in pixels. Center ignores this value.",
		"follow_speed": "How quickly the camera catches up to the target.",
		"dead_zone_x": "Camera ignores X movement smaller than this many pixels.",
		"dead_zone_y": "Camera ignores Y movement smaller than this many pixels.",
		"rotation_source_node_name": "Optional Node2D to read rotation from. Leave blank to use this node.",
		"follow_rotation": "Smoothly match the rotation source's rotation.",
		"rotation_speed": "How quickly the camera rotates toward the source rotation.",
	}

## The follow offset is captured once and kept across logic state changes
## (re-capturing it from a lagging camera after every state change made the
## framing drift). It is captured again when a different camera is found.
func get_kept_member_vars() -> PackedStringArray:
	var kept := PackedStringArray(["_*_initial_offset", "_*_offset_ready", "smooth_follow_camera_2d_*"])
	var named := _sanitize_identifier(instance_name.to_lower())
	if not named.is_empty():
		kept.append(named)
	return kept


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var camera_node_name = str(properties.get("camera_node_name", "Camera2D")).strip_edges()
	var positioning := str(properties.get("positioning", "Keep Offset")).strip_edges().to_lower()
	# Number fields as generated code (a number, or the typed variable/math)
	var position_offset_amount := "%.6f" % absf(_literal_number("position_offset_amount", 100.0)) \
		if not _is_number_expression("position_offset_amount") \
		else "absf(%s)" % _num("position_offset_amount", 100.0, 6)
	var follow_speed := _num("follow_speed", 5.0, 6)
	var dead_zone_x := _num("dead_zone_x", 0.0, 6)
	var dead_zone_y := _num("dead_zone_y", 0.0, 6)
	var follow_pos_x = bool(properties.get("follow_pos_x", true))
	var follow_pos_y = bool(properties.get("follow_pos_y", true))
	var rotation_source_node_name = str(properties.get("rotation_source_node_name", "")).strip_edges()
	var follow_rotation = bool(properties.get("follow_rotation", false))
	var rotation_speed := _num("rotation_speed", 5.0, 6)
	var base_name = _action_member_base("smooth_follow_camera_2d", chain_name)
	var camera_var = base_name
	var offset_var = "_%s_initial_offset" % base_name
	var ready_var = "_%s_offset_ready" % base_name
	var rot_source_var = "_%s_rotation_source" % base_name
	var member_vars: Array[String] = []
	var lines: Array[String] = []
	member_vars.append("var %s: Camera2D = null" % camera_var)
	member_vars.append("var %s: Vector2 = Vector2.ZERO" % offset_var)
	member_vars.append("var %s: bool = false" % ready_var)
	member_vars.append("var %s: Node2D = null" % rot_source_var)
	_append_find_node_helpers(member_vars)
	lines.append("# Smooth Follow Camera 2D")
	lines.append("var _node_name_%s = \"%s\"" % [chain_name, _gd_string(camera_node_name)])
	lines.append("if _node_name_%s.is_empty():" % chain_name)
	lines.append("\tpush_warning(\"Smooth Follow Camera 2D: No camera node name set\")")
	lines.append("\t%s = null" % camera_var)
	lines.append("elif not is_instance_valid(%s) or %s.name != _node_name_%s:" % [camera_var, camera_var, chain_name])
	lines.append("\t%s = null  # cleared first so a failed lookup never keeps a stale target" % camera_var)
	lines.append("\tvar _found_node_%s = _lb_find_target(_node_name_%s)" % [chain_name, chain_name])
	lines.append("\tif _found_node_%s is Camera2D:" % chain_name)
	lines.append("\t\t%s = _found_node_%s" % [camera_var, chain_name])
	lines.append("\t\t%s = false" % ready_var)
	lines.append("\telif _found_node_%s:" % chain_name)
	lines.append("\t\tpush_warning(\"Smooth Follow Camera 2D: node '\" + str(_node_name_%s) + \"' is not a Camera2D\")" % chain_name)
	if follow_rotation:
		lines.append("var _rot_source_name_%s = \"%s\"" % [chain_name, _gd_string(rotation_source_node_name)])
		lines.append("if _rot_source_name_%s.is_empty():" % chain_name)
		lines.append("\t%s = self if self is Node2D else null" % rot_source_var)
		lines.append("else:")
		lines.append("\tvar _found_rot_source_%s = _lb_find_target(_rot_source_name_%s)" % [chain_name, chain_name])
		lines.append("\tif _found_rot_source_%s is Node2D:" % chain_name)
		lines.append("\t\t%s = _found_rot_source_%s" % [rot_source_var, chain_name])
		lines.append("\telif _found_rot_source_%s:" % chain_name)
		lines.append("\t\tpush_warning(\"Smooth Follow Camera 2D: rotation source '\" + str(_rot_source_name_%s) + \"' is not a Node2D\")" % chain_name)
		lines.append("\telse:")
		lines.append("\t\tpush_warning(\"Smooth Follow Camera 2D: rotation source '\" + str(_rot_source_name_%s) + \"' was not found\")" % chain_name)
	lines.append("if %s and self is Node2D:" % camera_var)
	lines.append("\tvar _follow_transform_%s: Transform2D = call(\"get_global_transform_interpolated\") if has_method(\"get_global_transform_interpolated\") else global_transform" % chain_name)
	lines.append("\tvar _follow_pos_%s: Vector2 = _follow_transform_%s.origin" % [chain_name, chain_name])
	lines.append("\tif not %s:" % ready_var)
	lines.append("\t\t%s = %s.global_position - _follow_pos_%s" % [offset_var, camera_var, chain_name])
	if positioning == "left":
		lines.append("\t\t%s.x = -%s" % [offset_var, position_offset_amount])
	elif positioning == "center":
		lines.append("\t\t%s.x = 0.0" % offset_var)
	elif positioning == "right":
		lines.append("\t\t%s.x = %s" % [offset_var, position_offset_amount])
	lines.append("\t\t%s = true" % ready_var)
	lines.append("\tvar _target_pos_%s = _follow_pos_%s + %s" % [chain_name, chain_name, offset_var])
	lines.append("\tvar _desired_pos_%s = %s.global_position" % [chain_name, camera_var])
	if follow_pos_x:
		# Dead zone: move only enough to keep the target on the zone edge.
		lines.append("\tvar _dz_diff_x_%s = _target_pos_%s.x - %s.global_position.x" % [chain_name, chain_name, camera_var])
		lines.append("\tvar _dz_x_%s = absf(float(%s))" % [chain_name, dead_zone_x])
		lines.append("\tif absf(_dz_diff_x_%s) > _dz_x_%s:" % [chain_name, chain_name])
		lines.append("\t\t_desired_pos_%s.x = _target_pos_%s.x - signf(_dz_diff_x_%s) * _dz_x_%s" % [chain_name, chain_name, chain_name, chain_name])
	if follow_pos_y:
		# Dead zone: move only enough to keep the target on the zone edge.
		lines.append("\tvar _dz_diff_y_%s = _target_pos_%s.y - %s.global_position.y" % [chain_name, chain_name, camera_var])
		lines.append("\tvar _dz_y_%s = absf(float(%s))" % [chain_name, dead_zone_y])
		lines.append("\tif absf(_dz_diff_y_%s) > _dz_y_%s:" % [chain_name, chain_name])
		lines.append("\t\t_desired_pos_%s.y = _target_pos_%s.y - signf(_dz_diff_y_%s) * _dz_y_%s" % [chain_name, chain_name, chain_name, chain_name])
	lines.append("\t%s.global_position = %s.global_position.lerp(_desired_pos_%s, clampf(%s * _delta, 0.0, 1.0))" % [camera_var, camera_var, chain_name, follow_speed])
	if follow_rotation:
		lines.append("\tif is_instance_valid(%s):" % rot_source_var)
		lines.append("\t\t%s.global_rotation = lerp_angle(%s.global_rotation, %s.global_rotation, clampf(%s * _delta, 0.0, 1.0))" % [camera_var, camera_var, rot_source_var, rotation_speed])
	lines.append("elif not %s:" % camera_var)
	lines.append("\tpush_warning(\"Smooth Follow Camera 2D: No Camera2D assigned\")")
	return {"actuator_code": "\n".join(lines), "member_vars": member_vars}


