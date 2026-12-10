extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## 3D motion bricks: Character Physics, Jump, Position, Rotation, Scale,
## Teleport, Rotate Towards, Move Towards, Look At Movement / Input.

func player(pos := Vector3(0, 0.5, 0), extra_vars: Array = []) -> CharacterBody3D:
	var l := new_level3d()
	var p: CharacterBody3D = body3d("CharacterBody3D", "Player", pos)
	var vl: Array = [["n", "int", 0]]
	vl.append_array(extra_vars)
	vars(p, vl)
	l.add_child(p)
	return p

func physics(props: Dictionary = {}) -> Dictionary:
	return b("CharacterActuator", props)

func once() -> Dictionary:
	return b("DelaySensor", {})

func when_var(v: String) -> Dictionary:
	return b("VariableSensor", {"variable_name": v, "evaluation_type": "equal", "value": "true"})


# ---------------- Character Physics ----------------
func t_CharacterActuator__gravity_and_landing() -> void:
	var p := player(Vector3(0, 5, 0))
	apply(p, [chain("phys", [always()], [physics()])])
	await seconds(0.3)
	check(p.position.y < 5.0, "falls under gravity", p.position.y)
	await seconds(1.5)
	check(p.is_on_floor() and p.position.y > 0.4 and p.position.y < 0.65, "lands on floor", p.position.y)

func t_CharacterActuator__max_fall_speed() -> void:
	var p := player(Vector3(0, 50, 0))
	apply(p, [chain("phys", [always()], [physics({"gravity_strength": "30", "max_fall_speed": "3"})])])
	await seconds(0.6)
	check(p.velocity.y >= -3.01 and p.velocity.y <= -2.9, "fall speed capped at 3", p.velocity.y)

func t_CharacterActuator__gravity_variable() -> void:
	var p := player(Vector3(0, 20, 0), [["g", "float", 0.0]])
	apply(p, [chain("phys", [always()], [physics({"gravity_strength": "g"})])])
	await seconds(0.3)
	check(near(p.position.y, 20.0, 0.01), "gravity from variable (0) -> no fall", p.position.y)
	p.g = 9.8
	await seconds(0.3)
	check(p.position.y < 19.9, "changing variable at runtime applies", p.position.y)

func t_CharacterActuator__can_move() -> void:
	var p := player(Vector3(0, 0.5, 0), [["allowed", "bool", false]])
	apply(p, [chain("phys", [always()], [physics({"can_move": "allowed"})]),
		chain("walk", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "x": "5", "space": "global"})])])
	await seconds(0.4)
	check(absf(p.position.x) < 0.05, "can_move=false blocks walking", p.position.x)
	p.allowed = true
	await seconds(0.4)
	check(p.position.x > 1.0, "can_move=true walks", p.position.x)

func t_CharacterActuator__acceleration() -> void:
	var p := player()
	apply(p, [chain("phys", [always()], [physics({"use_acceleration": true, "acceleration": "0.1"})]),
		chain("walk", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "x": "10", "space": "global"})])])
	await frames(3)
	var v1: float = p.velocity.x
	await seconds(1.0)
	var v2: float = p.velocity.x
	check(v1 > 0.0 and v1 < 9.0 and v2 > v1, "velocity ramps up with acceleration", [v1, v2])

func t_CharacterActuator__bounce() -> void:
	var p := player(Vector3(0, 4, 0))
	apply(p, [chain("phys", [always()], [physics({"bounce": "0.8"})])])
	await seconds(0.9)
	var peak := -INF
	for i in 60:
		await get_tree().physics_frame
		peak = maxf(peak, p.velocity.y)
	check(peak > 1.0, "bounce: rebounds upward after landing", peak)


# ---------------- Jump ----------------
func _jumper(props: Dictionary, extra := []) -> CharacterBody3D:
	var vl: Array = [["jump", "bool", false]]
	vl.append_array(extra)
	var p := player(Vector3(0, 0.55, 0), vl)
	var jp := {"jump_height": "2", "gravity_strength": "9.8"}
	jp.merge(props, true)
	apply(p, [chain("phys", [always()], [physics()]),
		chain("jump", [when_var("jump")], [b("JumpActuator", jp), b("VariableActuator", {"variable_name": "jump", "mode": "assign", "value": "false"})])])
	return p

func _peak(p: Node3D, secs: float) -> float:
	var peak := -INF
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		peak = maxf(peak, p.position.y)
	return peak

func t_JumpActuator__height() -> void:
	var p := _jumper({})
	await seconds(0.3)
	var ground: float = p.position.y
	p.jump = true
	var peak := await _peak(p, 1.0)
	check(near(peak - ground, 2.0, 0.25), "jump_height 2 reaches ~2 units", peak - ground)

func t_JumpActuator__max_jumps() -> void:
	for mj in [1, 2]:
		var p := _jumper({"max_jumps": str(mj)})
		await seconds(0.3)
		var ground: float = p.position.y
		p.jump = true
		await seconds(0.3)
		p.jump = true
		var peak := await _peak(p, 1.2)
		if mj == 1:
			check(peak - ground < 2.3, "max_jumps=1: no air jump", peak - ground)
		else:
			check(peak - ground > 2.6, "max_jumps=2: air jump adds height", peak - ground)
		_reset()

func t_JumpActuator__ignore_limit() -> void:
	var p := _jumper({"max_jumps": "1", "ignore_jump_limit": true})
	await seconds(0.3)
	var ground: float = p.position.y
	p.jump = true
	await seconds(0.3)
	p.jump = true
	var peak := await _peak(p, 1.2)
	check(peak - ground > 2.6, "ignore_jump_limit allows air jump", peak - ground)

func t_JumpActuator__reset_mode() -> void:
	var p := player(Vector3(0, 0.55, 0), [["jump", "bool", false], ["rst", "bool", false]])
	apply(p, [chain("phys", [always()], [physics()]),
		chain("jump", [when_var("jump")], [b("JumpActuator", {"jump_height": "2", "max_jumps": "1"}), b("VariableActuator", {"variable_name": "jump", "mode": "assign", "value": "false"})]),
		chain("rst", [when_var("rst")], [b("JumpActuator", {"mode": "reset", "max_jumps": "1"}), b("VariableActuator", {"variable_name": "rst", "mode": "assign", "value": "false"})])])
	await seconds(0.3)
	var ground: float = p.position.y
	p.jump = true
	await seconds(0.3)
	p.rst = true
	await frames(2)
	p.jump = true
	var peak := await _peak(p, 1.2)
	check(peak - ground > 2.6, "reset jump count enables another jump in the air", peak - ground)

func t_JumpActuator__coyote_time() -> void:
	var results_h := {}
	for coy in [false, true]:
		var l := new_level3d()
		l.get_node("Floor").free()
		var ledge := StaticBody3D.new(); ledge.name = "Ledge"
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(4, 1, 4); cs.shape = bs; ledge.add_child(cs)
		ledge.position = Vector3(0, -0.5, 0)
		l.add_child(ledge)
		var p: CharacterBody3D = body3d("CharacterBody3D", "P", Vector3(1.0, 0.55, 0))
		vars(p, [["jump", "bool", false]])
		l.add_child(p)
		apply(p, [chain("phys", [always()], [physics()]),
			chain("walk", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "x": "3", "space": "global"})]),
			chain("jump", [when_var("jump")], [b("JumpActuator", {"jump_height": "2", "use_coyote_time": coy, "coyote_time": "0.25"}), b("VariableActuator", {"variable_name": "jump", "mode": "assign", "value": "false"})])])
		await seconds(0.2)
		var t0 := Time.get_ticks_msec()
		while p.is_on_floor() and Time.get_ticks_msec() - t0 < 3000:
			await get_tree().physics_frame
		await seconds(0.08)
		var y0: float = p.position.y
		p.jump = true
		var peak := await _peak(p, 0.6)
		results_h[coy] = peak - y0
		_reset()
	check(results_h[false] < 0.2, "no coyote: can't jump after leaving ledge", results_h[false])
	check(results_h[true] > 1.0, "coyote time: jump allowed shortly after leaving ledge", results_h[true])

func t_JumpActuator__jump_buffer() -> void:
	var out := {}
	for buf in [false, true]:
		var p := _jumper({"use_jump_buffer": buf, "jump_buffer_time": "0.3"})
		await seconds(0.3)
		p.jump = true  # use the only jump
		await seconds(0.4)
		var t0 := Time.get_ticks_msec()
		while p.position.y > 0.8 and Time.get_ticks_msec() - t0 < 2000:
			await get_tree().physics_frame
		p.jump = true
		await seconds(0.25)
		var peak := await _peak(p, 0.8)
		out[buf] = peak
		_reset()
	check(out[false] < 0.9, "no buffer: early press is lost", out[false])
	check(out[true] > 1.8, "jump buffer: early press jumps on landing", out[true])

func t_JumpActuator__variable_jump() -> void:
	if not InputMap.has_action("lb_jump"):
		InputMap.add_action("lb_jump")
	var heights := {}
	for hold in [true, false]:
		var p := player(Vector3(0, 0.55, 0))
		apply(p, [chain("phys", [always()], [physics()]),
			chain("jump", [b("InputMapSensor", {"input_mode": "just_pressed", "action_name": "lb_jump"})],
				[b("JumpActuator", {"jump_height": "3", "use_variable_jump": true, "jump_action": "lb_jump", "release_multiplier": "0.3"})])])
		await seconds(0.3)
		var ground: float = p.position.y
		Input.action_press("lb_jump")
		if not hold:
			await frames(3)
			Input.action_release("lb_jump")
		var peak := await _peak(p, 1.2)
		Input.action_release("lb_jump")
		heights[hold] = peak - ground
		_reset()
	check(heights[true] > 2.5 and heights[false] < heights[true] * 0.7, "short tap jumps lower than held", heights)


# ---------------- Position ----------------
func t_PositionActuator__translate_local_global() -> void:
	var p := player(Vector3(0, 3, 0))
	p.rotation.y = PI / 2  # local -Z now points to world -X
	apply(p, [chain("m", [always()], [b("PositionActuator", {"movement_method": "translate", "z": "-0.1", "space": "local"})])])
	await frames(10)
	check(p.position.x < -0.8 and absf(p.position.z) < 0.05, "translate local follows rotation", p.position)
	_reset()
	p = player(Vector3(0, 3, 0))
	p.rotation.y = PI / 2
	apply(p, [chain("m", [always()], [b("PositionActuator", {"movement_method": "translate", "z": "-0.1", "space": "global"})])])
	await frames(10)
	check(p.position.z < -0.8 and absf(p.position.x) < 0.05, "translate global ignores rotation", p.position)

func t_PositionActuator__set_position() -> void:
	for sp in ["local", "global"]:
		var l := new_level3d()
		var parent := Node3D.new(); parent.name = "Parent"; parent.position = Vector3(10, 0, 0)
		l.add_child(parent)
		var p: Node3D = body3d("Node3D", "Obj")
		parent.add_child(p)
		apply(p, [chain("m", [once()], [b("PositionActuator", {"movement_method": "position", "x": "1", "y": "2", "z": "3", "space": sp})])])
		await frames(3)
		var got: Vector3 = p.position if sp == "local" else p.global_position
		check(vnear(got, Vector3(1, 2, 3)), "set %s position" % sp, got)
		_reset()

func t_PositionActuator__character_velocity() -> void:
	var p := player()
	apply(p, [chain("m", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "x": "4", "space": "global", "call_move_and_slide": true})])])
	await seconds(1.0)
	check(p.position.x > 3.0 and p.position.x < 5.0, "4 m/s for 1s with move_and_slide", p.position.x)

func t_PositionActuator__character_velocity_local() -> void:
	var p := player()
	p.rotation.y = PI / 2
	apply(p, [chain("phys", [always()], [physics()]),
		chain("m", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "z": "-4", "space": "local"})])])
	await seconds(0.5)
	check(p.position.x < -1.0 and absf(p.position.z) < 0.2, "local velocity follows facing", p.position)

func t_PositionActuator__camera_relative() -> void:
	var p := player()
	var cam: Camera3D = level.get_node("MainCamera")
	cam.rotation.y = PI / 2  # camera looks toward world -X
	apply(p, [chain("phys", [always()], [physics()]),
		chain("m", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "z": "-4", "camera_relative": true})])])
	await seconds(0.5)
	check(p.position.x < -1.0 and absf(p.position.z) < 0.2, "camera-relative forward = camera forward", p.position)

func t_PositionActuator__camera_relative_named() -> void:
	var p := player()
	var cam2 := Camera3D.new(); cam2.name = "OtherCam"; cam2.rotation.y = -PI / 2
	level.add_child(cam2)
	apply(p, [chain("phys", [always()], [physics()]),
		chain("m", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "z": "-4", "camera_relative": true, "camera_name": "OtherCam"})])])
	await seconds(0.5)
	check(p.position.x > 1.0, "named camera used for camera-relative", p.position)

func t_PositionActuator__camera_relative_translate() -> void:
	var p := player(Vector3(0, 3, 0))
	var cam: Camera3D = level.get_node("MainCamera")
	cam.rotation.y = PI / 2
	apply(p, [chain("m", [always()], [b("PositionActuator", {"movement_method": "translate", "z": "-0.1", "camera_relative": true})])])
	await frames(10)
	check(p.position.x < -0.8, "camera-relative translate", p.position)

func t_PositionActuator__target_child() -> void:
	var p := player(Vector3(0, 3, 0))
	apply(p, [chain("m", [once()], [b("PositionActuator", {"target_node_name": "MeshInstance3D", "movement_method": "position", "y": "2", "space": "local"})])])
	await frames(3)
	check(near(p.get_node("MeshInstance3D").position.y, 2.0) and near(p.position.y, 3.0), "moves only the named child", [p.position.y, p.get_node("MeshInstance3D").position.y])

func t_PositionActuator__variables() -> void:
	var p := player(Vector3(0, 3, 0), [["spd", "float", 0.2]])
	apply(p, [chain("m", [always()], [b("PositionActuator", {"movement_method": "translate", "x": "spd * 2", "space": "global"})])])
	await frames(5)
	check(p.position.x > 1.5 and p.position.x < 2.5, "x from variable math (0.4/frame)", p.position.x)


# ---------------- Rotation ----------------
func t_RotationActuator__local_global_target() -> void:
	var p := player(Vector3(0, 3, 0))
	apply(p, [chain("r", [always()], [b("RotationActuator", {"y": "3"})])])
	await frames(10)
	var deg := rad_to_deg(p.rotation.y)
	check(deg > 25 and deg < 36, "3 deg/frame local y", deg)
	_reset()
	p = player(Vector3(0, 3, 0))
	p.rotation.z = deg_to_rad(90)
	apply(p, [chain("r", [always()], [b("RotationActuator", {"y": "3", "space": "global"})])])
	await frames(10)
	# Global yaw should spin the body around world Y: its local Y axis (now world -X) swings.
	var up_axis: Vector3 = p.global_transform.basis.y
	check(absf(up_axis.y) < 0.1, "global Y rotation keeps tilted axis horizontal", up_axis)
	_reset()
	p = player(Vector3(0, 3, 0))
	apply(p, [chain("r", [always()], [b("RotationActuator", {"x": "2", "target_node_name": "MeshInstance3D"})])])
	await frames(10)
	check(p.get_node("MeshInstance3D").rotation.x > deg_to_rad(15) and near(p.rotation.x, 0.0), "rotates named child only", p.get_node("MeshInstance3D").rotation)


# ---------------- Scale ----------------
func t_ScaleActuator__instant_and_tween() -> void:
	var p := player(Vector3(0, 3, 0))
	apply(p, [chain("s", [once()], [b("ScaleActuator", {"x": "2", "y": "3", "z": "4"})])])
	await frames(3)
	check(vnear(p.scale, Vector3(2, 3, 4)), "instant scale", p.scale)
	_reset()
	p = player(Vector3(0, 3, 0))
	apply(p, [chain("s", [always()], [b("ScaleActuator", {"x": "2", "y": "2", "z": "2", "use_tween": true, "duration": 0.5, "transition": "Linear"})])])
	await seconds(0.25)
	var mid: Vector3 = p.scale
	await seconds(0.45)
	check(mid.x > 1.2 and mid.x < 1.8, "tween midway", mid)
	check(vnear(p.scale, Vector3(2, 2, 2), 0.02), "tween reaches target", p.scale)
	_reset()
	p = player(Vector3(0, 3, 0))
	apply(p, [chain("s", [once()], [b("ScaleActuator", {"x": "0.5", "target_node_name": "MeshInstance3D"})])])
	await frames(3)
	check(near(p.get_node("MeshInstance3D").scale.x, 0.5) and near(p.scale.x, 1.0), "scale named child only", p.get_node("MeshInstance3D").scale)


# ---------------- Teleport ----------------
func t_TeleportActuator__modes() -> void:
	var p := player(Vector3(0, 0.5, 0), [["dest", "Vector3", Vector3(-3, 1, 7)]])
	var t := Node3D.new(); t.name = "Target"; t.position = Vector3(5, 2, -4); t.rotation.y = 1.0
	level.add_child(t)
	apply(p, [chain("t", [once()], [b("TeleportActuator", {"mode": "target_node", "target_node_name": "Target", "copy_rotation": true, "move_camera": false})])])
	await frames(3)
	check(vnear(p.global_position, Vector3(5, 2, -4)), "to target node", p.global_position)
	check(near(p.rotation.y, 1.0, 0.02), "copy_rotation", p.rotation.y)
	_reset()
	p = player(Vector3(0, 0.5, 0))
	apply(p, [chain("t", [once()], [b("TeleportActuator", {"mode": "coordinates", "x": 1.0, "y": 2.0, "z": 3.0, "move_camera": false})])])
	await frames(3)
	check(vnear(p.global_position, Vector3(1, 2, 3)), "to coordinates", p.global_position)
	_reset()
	p = player(Vector3(0, 0.5, 0), [["dest", "Vector3", "Vector3(-3, 1, 7)"], ["go", "bool", false]])
	apply(p, [chain("t", [when_var("go")], [b("TeleportActuator", {"mode": "vector_variable", "vector_variable": "dest", "move_camera": false})])])
	await frames(2)
	check(vnear(p.dest, Vector3(-3, 1, 7)), "Vector3 variable initial value from string literal", p.dest)
	p.dest = Vector3(-3, 1, 7)
	p.go = true
	await frames(3)
	check(vnear(p.global_position, Vector3(-3, 1, 7)), "to vector variable", p.global_position)

func t_TeleportActuator__move_camera() -> void:
	var p := player(Vector3(0, 0.5, 0))
	var cam: Camera3D = level.get_node("MainCamera")
	var offset: Vector3 = cam.global_position - p.global_position
	apply(p, [chain("t", [once()], [b("TeleportActuator", {"mode": "coordinates", "x": 50.0, "y": 0.5, "z": 0.0, "move_camera": true})])])
	await frames(3)
	check(vnear(cam.global_position - p.global_position, offset, 0.1), "camera keeps its offset", cam.global_position)

func t_TeleportActuator__facing_node() -> void:
	var p := player(Vector3(0, 0.5, 0))
	var t := Node3D.new(); t.name = "Target"; t.position = Vector3(4, 0.5, 0); t.rotation.y = -PI / 2  # marker -Z points to +X
	level.add_child(t)
	apply(p, [chain("t", [once()], [b("TeleportActuator", {"mode": "target_node", "target_node_name": "Target", "facing_node": "MeshInstance3D", "forward_axis": "-z", "move_camera": false})])])
	await frames(3)
	var mesh: Node3D = p.get_node("MeshInstance3D")
	var fwd: Vector3 = -mesh.global_transform.basis.z
	check(fwd.dot(Vector3.RIGHT) > 0.95, "facing mesh turns to the marker's -Z", fwd)


# ---------------- Rotate Towards ----------------
func t_RotateTowardsActuator__node_and_group() -> void:
	for mode in [["node_name", "Enemy"], ["group", "enemies"]]:
		var p := player(Vector3(0, 0.5, 0))
		var t := body3d("Node3D", "Enemy", Vector3(10, 0.5, 0))
		level.add_child(t)
		t.add_to_group("enemies")
		apply(p, [chain("r", [always()], [b("RotateTowardsActuator", {"target_mode": mode[0], "target_name": mode[1], "forward_axis": "positive_z", "speed": 720.0})])])
		await seconds(0.6)
		var fwd: Vector3 = p.global_transform.basis.z
		check(fwd.dot(Vector3.RIGHT) > 0.95, "+Z faces target (%s)" % mode[0], fwd)
		_reset()

func t_RotateTowardsActuator__negative_z_both() -> void:
	var p := player(Vector3(0, 0.5, 0))
	var t := body3d("Node3D", "Enemy", Vector3(0, 10.5, -10))
	level.add_child(t)
	apply(p, [chain("r", [always()], [b("RotateTowardsActuator", {"target_name": "Enemy", "forward_axis": "negative_z", "axes": "both", "speed": 720.0})])])
	await seconds(0.6)
	var fwd: Vector3 = -p.global_transform.basis.z
	var want: Vector3 = (t.global_position - p.global_position).normalized()
	check(fwd.dot(want) > 0.95, "-Z and both axes aim at target above", [fwd, want])

func t_RotateTowardsActuator__clamp_x() -> void:
	var p := player(Vector3(0, 0.5, 0))
	var t := body3d("Node3D", "Enemy", Vector3(0, 50, -1))
	level.add_child(t)
	apply(p, [chain("r", [always()], [b("RotateTowardsActuator", {"target_name": "Enemy", "forward_axis": "negative_z", "axes": "x_only", "speed": 720.0, "clamp_x": true, "clamp_x_min": -30.0, "clamp_x_max": 30.0})])])
	await seconds(0.6)
	var pitch := rad_to_deg(p.rotation.x)
	check(absf(pitch) <= 30.5 and absf(pitch) > 25.0, "pitch clamped to 30", pitch)


# ---------------- Move Towards ----------------
func _mt(behavior: String, extra: Dictionary, secs: float = 1.0) -> Array:
	var p := player(Vector3(0, 0.5, 0))
	var t := body3d("Node3D", "Goal", Vector3(8, 0.5, 0))
	level.add_child(t)
	t.add_to_group("goal")
	var props := {"behavior": behavior, "target_mode": "group", "target_name": "goal", "velocity": "4.0"}
	props.merge(extra, true)
	apply(p, [chain("phys", [always()], [physics()]), chain("m", [always()], [b("MoveTowardsActuator", props)])])
	var d0: float = p.global_position.distance_to(t.global_position)
	await seconds(secs)
	var d1: float = p.global_position.distance_to(t.global_position)
	var r := [d0, d1, p.global_position]
	_reset()
	return r

func t_MoveTowardsActuator__behaviors() -> void:
	var r := await _mt("seek", {})
	check(r[1] < r[0] - 2.5, "seek approaches target", r)
	r = await _mt("flee", {})
	check(r[1] > r[0] + 2.5, "flee moves away", r)
	r = await _mt("arrive", {"arrival_distance": "1.5", "slowing_distance": "3.0"}, 4.0)
	check(r[1] > 1.0 and r[1] < 2.2, "arrive stops near arrival distance", r)
	r = await _mt("maintain_distance", {"desired_distance": "4.0", "distance_tolerance": "0.5"}, 3.0)
	check(r[1] > 3.3 and r[1] < 4.7, "maintain distance ~4", r)
	r = await _mt("orbit", {"orbit_distance": "4.0"}, 3.0)
	check(r[1] > 3.0 and r[1] < 5.5 and absf(r[2].z) > 0.5, "orbit circles at ~4", r)
	r = await _mt("wander", {}, 1.5)
	check(Vector3(r[2]).length() > 0.5, "wander moves", r)

func t_MoveTowardsActuator__node_name_and_vector() -> void:
	var p := player(Vector3(0, 0.5, 0))
	var t := body3d("Node3D", "Goal", Vector3(8, 0.5, 0))
	level.add_child(t)
	apply(p, [chain("phys", [always()], [physics()]), chain("m", [always()], [b("MoveTowardsActuator", {"behavior": "seek", "target_mode": "node_name", "target_name": "Goal", "velocity": "4"})])])
	await seconds(1.0)
	check(p.position.x > 2.5, "seek by node name", p.position)
	_reset()
	p = player(Vector3(0, 0.5, 0), [["spot", "Vector3", Vector3.ZERO]])
	p.spot = Vector3(0, 0.5, 8)
	apply(p, [chain("phys", [always()], [physics()]), chain("m", [always()], [b("MoveTowardsActuator", {"behavior": "seek", "target_mode": "vector_variable", "target_variable": "spot", "velocity": "4"})])])
	p.spot = Vector3(0, 0.5, 8)
	await seconds(1.0)
	check(p.position.z > 2.5, "seek vector variable", p.position)

func t_MoveTowardsActuator__face_and_terminate() -> void:
	var p := player(Vector3(0, 0.5, 0))
	var t := body3d("Node3D", "Goal", Vector3(3, 0.5, 0))
	level.add_child(t)
	t.add_to_group("goal")
	apply(p, [chain("phys", [always()], [physics()]), chain("m", [always()], [b("MoveTowardsActuator", {"behavior": "seek", "target_name": "goal", "velocity": "4", "face_target": true, "facing_axis": "-z", "self_terminate": true, "arrival_distance": "1.2"})])])
	await seconds(0.3)
	if is_instance_valid(p):
		var fwd: Vector3 = -p.global_transform.basis.z
		check(fwd.dot(Vector3.RIGHT) > 0.9, "faces target while seeking", fwd)
	await seconds(2.0)
	check(p.global_position.distance_to(t.global_position) < 1.6, "stops at arrival distance", p.global_position)


# ---------------- Look At Movement / Input ----------------
func t_LookAtMovementActuator__faces_velocity() -> void:
	for ax in [["-z", Vector3(0, 0, -1)], ["+z", Vector3(0, 0, 1)], ["+x", Vector3(1, 0, 0)], ["-x", Vector3(-1, 0, 0)]]:
		var p := player()
		apply(p, [chain("phys", [always()], [physics()]),
			chain("m", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "x": "4", "space": "global"}), b("LookAtMovementActuator", {"target_node_name": "MeshInstance3D", "forward_axis": ax[0], "smoothing": 0.0})])])
		await seconds(0.4)
		var mesh: Node3D = p.get_node("MeshInstance3D")
		var axis_world: Vector3 = mesh.global_transform.basis * ax[1]
		check(axis_world.normalized().dot(Vector3.RIGHT) > 0.95, "%s axis faces movement" % ax[0], axis_world)
		_reset()

func t_LookAtInputActuator__faces_input() -> void:
	for a in ["lb_f", "lb_b", "lb_l", "lb_r"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	var p := player()
	apply(p, [chain("m", [always()], [b("LookAtInputActuator", {"target_node_name": "MeshInstance3D", "forward_action": "lb_f", "backward_action": "lb_b", "left_action": "lb_l", "right_action": "lb_r", "forward_axis": "-z", "smoothing": 0.0})])])
	Input.action_press("lb_r")
	await seconds(0.3)
	var mesh: Node3D = p.get_node("MeshInstance3D")
	var fwd: Vector3 = -mesh.global_transform.basis.z
	check(fwd.dot(Vector3.RIGHT) > 0.95, "right input -> faces +X", fwd)
	Input.action_release("lb_r")
	Input.action_press("lb_b")
	await seconds(0.3)
	fwd = -mesh.global_transform.basis.z
	check(fwd.dot(Vector3.BACK) > 0.95, "backward input -> faces +Z", fwd)
	Input.action_release("lb_b")


func t_MoveTowardsActuator__speed_with_character_physics() -> void:
	# velocity 1.0 with Character Physics (default friction 100)
	var p := player(Vector3(0, 0.5, 0))
	var t := body3d("Node3D", "Goal", Vector3(20, 0.5, 0))
	level.add_child(t)
	apply(p, [chain("phys", [always()], [physics()]), chain("m", [always()], [b("MoveTowardsActuator", {"behavior": "seek", "target_mode": "node_name", "target_name": "Goal", "velocity": "1.0"})])])
	await seconds(1.0)
	check(p.position.x > 0.7, "velocity 1 moves ~1 unit/s with Character Physics", p.position.x)
	_reset()
	p = player(Vector3(0, 0.5, 0))
	t = body3d("Node3D", "Goal", Vector3(20, 0.5, 0))
	level.add_child(t)
	apply(p, [chain("phys", [always()], [physics()]), chain("m", [always()], [b("MoveTowardsActuator", {"behavior": "seek", "target_mode": "node_name", "target_name": "Goal", "velocity": "4.0"})])])
	await seconds(1.0)
	check(p.position.x > 3.3, "velocity 4 moves ~4 units/s with Character Physics", p.position.x)

func t_CharacterActuator__friction_semantics() -> void:
	# Friction is a braking rate in units/s^2 (tooltip now says so).
	var stops := {}
	for fr in [20.0, 1.0]:
		var p := player(Vector3(0, 0.5, 0), [["go", "bool", true]])
		apply(p, [chain("phys", [always()], [physics({"friction": fr})]),
			chain("walk", [when_var("go")], [b("PositionActuator", {"movement_method": "character_velocity", "x": "6", "space": "global"})])])
		await seconds(0.3)
		p.go = false
		await seconds(0.5)
		stops[fr] = absf(p.velocity.x)
		_reset()
	check(stops[20.0] < 0.5, "friction 20 stops from 6 u/s within 0.5 s", stops)
	check(stops[1.0] > 5.0, "friction 1 barely slows (icy)", stops)
