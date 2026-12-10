@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"


func get_brick_info()->Dictionary: return {"class":"ScreenShake2DActuator","name":"Camera Shake","type":"actuator","category":"Game Feel","domain":"2d","menu_order":500}
func _init()->void: super._init(); brick_type=BrickType.ACTUATOR; brick_name="Camera Shake"
func _initialize_properties()->void: properties={"camera_node_name":"Camera2D","intensity":"10.0","duration":"0.3","rotation_intensity":"1.5"}
func get_property_definitions()->Array: return [{"name":"camera_node_name","type":TYPE_STRING,"default":"Camera2D"},{"name":"intensity","type":TYPE_STRING,"default":"10.0"},{"name":"duration","type":TYPE_STRING,"default":"0.3"},{"name":"rotation_intensity","type":TYPE_STRING,"default":"1.5"}]
func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Shakes a Camera2D and returns it to its original offset and rotation.",
		"camera_node_name": "Camera2D node to shake.",
		"intensity": "Maximum positional shake in pixels.",
		"duration": "Length of the shake in seconds.",
		"rotation_intensity": "Maximum rotational shake in degrees.",
	}

func generate_code(node:Node,chain_name:String)->Dictionary:
	var n=_gd_string(str(properties.get("camera_node_name","Camera2D")))
	var i=_expr(properties.get("intensity","10.0"))
	var d=_expr(properties.get("duration","0.3"))
	var r=_expr(properties.get("rotation_intensity","1.5"))
	# One shake per camera: the resting offset/rotation is remembered on the
	# camera when a shake starts and reused if a new shake interrupts a running
	# one, so rapid retriggers never drift or restore a shaken pose.
	var l: Array[String] = [
		"var _ss2 = _lb_find_target(\"%s\", \"Camera2D\")" % n,
		"if _ss2 is Camera2D:",
		"\tvar _ss2_old = _ss2.get_meta(\"_lb_shake_tween\") if _ss2.has_meta(\"_lb_shake_tween\") else null",
		"\tif _ss2_old is Tween and _ss2_old.is_valid():",
		"\t\t_ss2_old.kill()",
		"\tif not _ss2.has_meta(\"_lb_shake_base_offset\"):",
		"\t\t_ss2.set_meta(\"_lb_shake_base_offset\", _ss2.offset)",
		"\t\t_ss2.set_meta(\"_lb_shake_base_rotation\", _ss2.rotation)",
		"\tvar _ss2_offset: Vector2 = _ss2.get_meta(\"_lb_shake_base_offset\")",
		"\tvar _ss2_rot: float = _ss2.get_meta(\"_lb_shake_base_rotation\")",
		"\t# The tween belongs to the camera, so it still finishes (and puts the camera back)",
		"\t# if the node that started the shake is freed mid-shake.",
		"\tvar _ss2_t = _ss2.create_tween()",
		"\t_ss2.set_meta(\"_lb_shake_tween\", _ss2_t)",
		"\t# Each step lasts 0.02 s (offset and rotation run in parallel)",
		"\tvar _ss2_steps = maxi(1, int(maxf(float(%s) - 0.03, 0.0) / 0.02))" % d,
		"\tfor _j in range(_ss2_steps):",
		"\t\t_ss2_t.tween_property(_ss2, \"offset\", _ss2_offset + Vector2(randf_range(-(%s), (%s)), randf_range(-(%s), (%s))), 0.02)" % [i,i,i,i],
		"\t\t_ss2_t.parallel().tween_property(_ss2, \"rotation\", _ss2_rot + deg_to_rad(randf_range(-(%s), (%s))), 0.02)" % [r,r],
		"\t_ss2_t.tween_property(_ss2, \"offset\", _ss2_offset, 0.03)",
		"\t_ss2_t.parallel().tween_property(_ss2, \"rotation\", _ss2_rot, 0.03)",
		"\t# One callback: connecting remove_meta three times with different binds counts as",
		"\t# the same connection, so only the first meta was being cleared.",
		"\tvar _ss2_cam = _ss2",
		"\t_ss2_t.finished.connect(func():",
		"\t\tif is_instance_valid(_ss2_cam):",
		"\t\t\tfor _ss2_k in [\"_lb_shake_base_offset\", \"_lb_shake_base_rotation\", \"_lb_shake_tween\"]:",
		"\t\t\t\t_ss2_cam.remove_meta(_ss2_k)",
		"\t)",
	]
	return {"actuator_code":"\n".join(l)}
