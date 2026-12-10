extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## 2D motion and physics bricks.
## Coordinates: y grows downward. The floor (when present) is at y = 0.

func lvl(with_floor: bool = true) -> Node2D:
	var l := new_level2d()
	if with_floor:
		var fl := StaticBody2D.new(); fl.name = "Floor"
		var cs := CollisionShape2D.new(); cs.name = "FloorShape"; cs.shape = WorldBoundaryShape2D.new()
		fl.add_child(cs)
		l.add_child(fl)
	var cam := Camera2D.new(); cam.name = "MainCam"; l.add_child(cam); cam.make_current()
	return l

func body2d(cls: String = "CharacterBody2D", name: String = "Player", pos := Vector2(0, -16), size := Vector2(32, 32)) -> Node2D:
	var n: Node2D = ClassDB.instantiate(cls)
	n.name = name
	n.position = pos
	if n is CollisionObject2D:
		var cs := CollisionShape2D.new(); cs.name = "CollisionShape2D"
		var rs := RectangleShape2D.new(); rs.size = size; cs.shape = rs
		n.add_child(cs)
	var sp := Sprite2D.new(); sp.name = "Sprite2D"
	n.add_child(sp)
	return n

func rigid(name: String = "Box", pos := Vector2(0, -200), gravity_scale := 0.0) -> RigidBody2D:
	var r: RigidBody2D = body2d("RigidBody2D", name, pos)
	r.gravity_scale = gravity_scale
	r.can_sleep = false
	return r

func player(pos := Vector2(0, -16), extra_vars: Array = [], with_floor := true) -> CharacterBody2D:
	if level == null:
		lvl(with_floor)
	var p: CharacterBody2D = body2d("CharacterBody2D", "Player", pos)
	var vl: Array = [["n", "int", 0]]
	vl.append_array(extra_vars)
	vars(p, vl)
	level.add_child(p)
	return p

func add(n: Node, extra_vars: Array = []) -> Node:
	if level == null:
		lvl()
	if not extra_vars.is_empty():
		vars(n, extra_vars)
	level.add_child(n)
	return n

func physics(props: Dictionary = {}) -> Dictionary:
	return b("Character2DActuator", props)

func once() -> Dictionary:
	return b("DelaySensor", {})

func when_var(v: String) -> Dictionary:
	return b("VariableSensor", {"variable_name": v, "evaluation_type": "equal", "value": "true"})

func clear_var(v: String) -> Dictionary:
	return b("VariableActuator", {"variable_name": v, "mode": "assign", "value": "false"})

func walk(x: String, var_name: String = "") -> Dictionary:
	var sensor := always() if var_name == "" else when_var(var_name)
	return chain("walk", [sensor], [b("Position2DActuator", {"movement_method": "character_velocity", "x": x, "space": "global"})])

func vnear2(a: Vector2, b_: Vector2, eps: float = 1.0) -> bool:
	return a.distance_to(b_) <= eps

func _min_y(n: Node2D, secs: float) -> float:
	var m := INF
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		m = minf(m, n.position.y)
	return m


# ================= Character 2D Physics =================
func t_Character2DActuator__gravity_and_landing() -> void:
	var p := player(Vector2(0, -300))
	apply(p, [chain("phys", [always()], [physics()])])
	await seconds(0.25)
	check(p.position.y > -290.0, "falls (y grows)", p.position.y)
	await seconds(1.2)
	check(p.is_on_floor() and near(p.position.y, -16.0, 2.0), "lands on floor", p.position.y)

func t_Character2DActuator__max_fall_speed() -> void:
	var p := player(Vector2(0, -5000))
	apply(p, [chain("phys", [always()], [physics({"gravity_strength": "3000", "max_fall_speed": "100"})])])
	await seconds(0.5)
	check(p.velocity.y <= 100.5 and p.velocity.y >= 99.0, "fall speed capped at 100", p.velocity.y)

func t_Character2DActuator__gravity_variable() -> void:
	var p := player(Vector2(0, -300), [["g", "float", 0.0]])
	apply(p, [chain("phys", [always()], [physics({"gravity_strength": "g"})])])
	await seconds(0.3)
	check(near(p.position.y, -300.0, 0.5), "gravity variable 0 -> hovers", p.position.y)
	p.g = 980.0
	await seconds(0.3)
	check(p.position.y > -295.0, "changing the variable at runtime applies", p.position.y)

func t_Character2DActuator__walk_and_friction() -> void:
	for fr in ["1.0", "0.0"]:
		var p := player(Vector2(0, -16), [["go", "bool", true]])
		apply(p, [chain("phys", [always()], [physics({"friction": fr})]), walk("200", "go")])
		await seconds(0.5)
		var x1: float = p.position.x
		check(x1 > 70.0 and x1 < 120.0, "walks ~200 px/s (friction %s)" % fr, x1)
		p.go = false
		await seconds(0.4)
		if fr == "1.0":
			check(absf(p.velocity.x) < 1.0, "friction 1 stops", p.velocity.x)
		else:
			check(p.velocity.x > 190.0, "friction 0 keeps sliding", p.velocity.x)
		_reset()

func t_Character2DActuator__acceleration() -> void:
	var p := player()
	apply(p, [chain("phys", [always()], [physics({"use_acceleration": true, "acceleration": "0.1"})]), walk("300")])
	await frames(3)
	var v1: float = p.velocity.x
	await seconds(0.5)
	var v2: float = p.velocity.x
	check(v1 > 0.0 and v1 < 200.0 and v2 > v1, "velocity ramps up", [v1, v2])

func t_Character2DActuator__bounce() -> void:
	var p := player(Vector2(0, -200))
	apply(p, [chain("phys", [always()], [physics({"bounce": "0.8"})])])
	await seconds(0.55)
	var peak := INF
	for i in 50:
		await get_tree().physics_frame
		peak = minf(peak, p.velocity.y)
	check(peak < -100.0, "rebounds upward after landing", peak)

func t_Character2DActuator__snap_and_slope_props() -> void:
	var p := player()
	apply(p, [chain("phys", [always()], [physics({"floor_snap_length": "7", "slope_limit": "20"})])])
	await frames(3)
	check(near(p.floor_snap_length, 7.0) and near(rad_to_deg(p.floor_max_angle), 20.0, 0.1), "floor_snap_length and slope_limit applied", [p.floor_snap_length, rad_to_deg(p.floor_max_angle)])

func t_Character2DActuator__ground_groups() -> void:
	for in_group in [false, true]:
		var p := player(Vector2(0, -16), [["jump", "bool", false]])
		if in_group:
			level.get_node("Floor").add_to_group("ground")
		apply(p, [chain("phys", [always()], [physics({"ground_groups": "ground"})]),
			chain("j", [when_var("jump")], [b("Jump2DActuator", {"jump_height": "80"}), clear_var("jump")])])
		await seconds(0.3)
		var ground: float = p.position.y
		p.jump = true
		var peak := await _min_y(p, 0.6)
		if in_group:
			check(ground - peak > 60.0, "floor in ground group: can jump", ground - peak)
		else:
			check(ground - peak < 5.0, "floor not in ground group: not grounded, no jump", ground - peak)
		_reset()


# ================= Jump 2D =================
func _jumper(props: Dictionary, pos := Vector2(0, -16), extra := [], extra_chains := []) -> CharacterBody2D:
	var vl: Array = [["jump", "bool", false]]
	vl.append_array(extra)
	var p := player(pos, vl)
	var jp := {"jump_height": "80"}
	jp.merge(props, true)
	var chains: Array = [chain("phys", [always()], [physics()]),
		chain("jump", [when_var("jump")], [b("Jump2DActuator", jp), clear_var("jump")])]
	chains.append_array(extra_chains)
	apply(p, chains)
	return p

func t_Jump2DActuator__height() -> void:
	var p := _jumper({})
	await seconds(0.3)
	var ground: float = p.position.y
	p.jump = true
	var peak := await _min_y(p, 0.8)
	check(near(ground - peak, 80.0, 8.0), "jump_height 80 reaches ~80 px", ground - peak)

func t_Jump2DActuator__max_jumps() -> void:
	for mj in [1, 2]:
		var p := _jumper({"max_jumps": str(mj)})
		await seconds(0.3)
		var ground: float = p.position.y
		p.jump = true
		await seconds(0.2)
		p.jump = true
		var peak := await _min_y(p, 0.9)
		if mj == 1:
			check(ground - peak < 90.0, "max_jumps 1: no air jump", ground - peak)
		else:
			check(ground - peak > 110.0, "max_jumps 2: air jump adds height", ground - peak)
		_reset()

func t_Jump2DActuator__ignore_limit() -> void:
	var p := _jumper({"max_jumps": "1", "ignore_jump_limit": true})
	await seconds(0.3)
	var ground: float = p.position.y
	for i in 3:
		p.jump = true
		await seconds(0.2)
	var peak := await _min_y(p, 0.6)
	check(ground - peak > 150.0, "ignore_jump_limit: keeps jumping in the air", ground - peak)

func t_Jump2DActuator__reset_mode() -> void:
	var p := _jumper({"max_jumps": "1"}, Vector2(0, -16), [["reset", "bool", false]],
		[chain("reset", [when_var("reset")], [b("Jump2DActuator", {"mode": "reset", "max_jumps": "1"}), clear_var("reset")])])
	await seconds(0.3)
	var ground: float = p.position.y
	p.jump = true
	await seconds(0.2)
	p.reset = true
	await frames(2)
	p.jump = true
	var peak := await _min_y(p, 0.9)
	check(ground - peak > 110.0, "Reset Jump Count allows another air jump", ground - peak)

func _ledge_level() -> void:
	lvl(false)
	var plat := StaticBody2D.new(); plat.name = "Ledge"; plat.position = Vector2(-150, 50)
	var cs := CollisionShape2D.new(); cs.name = "LedgeShape"; var rs := RectangleShape2D.new(); rs.size = Vector2(300, 100); cs.shape = rs
	plat.add_child(cs)
	level.add_child(plat)

func t_Jump2DActuator__coyote_time() -> void:
	for coyote in [false, true]:
		_ledge_level()
		var p := _jumper({"use_coyote_time": coyote, "coyote_time": "0.25"}, Vector2(-40, -16), [], [walk("200")])
		var left_at := -1
		var jumped := false
		for i in 90:
			await get_tree().physics_frame
			if left_at < 0 and not p.is_on_floor() and p.position.x > 0.0:
				left_at = i
			if left_at >= 0 and i == left_at + 4:
				p.jump = true
			if left_at >= 0 and i > left_at + 5 and p.velocity.y < -150.0:
				jumped = true
		if coyote:
			check(jumped, "coyote time: jump just after leaving the ledge works", left_at)
		else:
			check(not jumped, "no coyote: jump after leaving the ledge is refused", left_at)
		_reset()

func t_Jump2DActuator__jump_buffer() -> void:
	for buf in [false, true]:
		var p := _jumper({"use_jump_buffer": buf, "jump_buffer_time": "0.3"}, Vector2(0, -80))
		await seconds(0.12)
		p.jump = true  # pressed in the air, ~0.24 s before landing
		await seconds(0.33)
		var peak := await _min_y(p, 0.6)
		if buf:
			check(peak < -60.0, "jump buffer: early press jumps on landing", peak)
		else:
			check(peak > -30.0, "no buffer: early press is dropped", peak)
		_reset()

func t_Jump2DActuator__variable_jump() -> void:
	if not InputMap.has_action("lb_jump"):
		InputMap.add_action("lb_jump")
	var heights: Array = []
	for hold in [true, false]:
		var p := _jumper({"use_variable_jump": true, "jump_action": "lb_jump", "release_multiplier": "0.3"})
		await seconds(0.3)
		var ground: float = p.position.y
		Input.action_press("lb_jump")
		p.jump = true
		await seconds(0.08 if not hold else 0.6)
		Input.action_release("lb_jump")
		var peak := await _min_y(p, 0.6)
		heights.append(ground - peak)
		_reset()
	check(heights[0] > heights[1] + 15.0, "releasing early gives a lower jump", heights)

func t_Jump2DActuator__inherit_platform_velocity() -> void:
	var results_x: Array = []
	for inherit in [true, false]:
		lvl(false)
		var plat := AnimatableBody2D.new(); plat.name = "Platform"; plat.position = Vector2(0, 10)
		var cs := CollisionShape2D.new(); cs.name = "PlatShape"; var rs := RectangleShape2D.new(); rs.size = Vector2(2000, 20); cs.shape = rs
		plat.add_child(cs)
		var mover := GDScript.new()
		mover.source_code = "extends AnimatableBody2D\nfunc _physics_process(d):\n\tposition.x += 150.0 * d\n"
		mover.reload()
		plat.set_script(mover)
		level.add_child(plat)
		var p := _jumper({"inherit_platform_velocity": inherit}, Vector2(0, -16))
		await seconds(0.3)
		var xr: float = p.position.x
		await seconds(0.2)
		check(p.position.x - xr > 20.0, "rides the moving platform before jumping", p.position.x - xr)
		var x0: float = p.position.x
		p.jump = true
		await seconds(0.4)
		results_x.append(p.position.x - x0)
		_reset()
	check(results_x[0] > 40.0, "inherit on: keeps platform speed in the air", results_x)
	check(results_x[1] < results_x[0] - 30.0, "inherit off: does not carry platform speed", results_x)


# ================= Position 2D =================
func t_Position2DActuator__character_velocity() -> void:
	var p := player()
	apply(p, [chain("phys", [always()], [physics()]), walk("200")])
	await seconds(0.5)
	check(p.position.x > 80.0 and p.position.x < 120.0, "with Character 2D Physics: ~200 px/s", p.position.x)
	_reset()
	p = player(Vector2(0, -16))
	apply(p, [walk("200")])
	await seconds(0.5)
	check(p.position.x > 80.0, "without Character 2D Physics: still moves", p.position.x)

func t_Position2DActuator__translate_local_global() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	n.rotation = PI / 2.0
	apply(n, [chain("m", [always()], [b("Position2DActuator", {"movement_method": "translate", "x": "100", "space": "local"})])])
	await seconds(0.5)
	check(absf(n.position.x) < 2.0 and n.position.y > -160.0, "local: moves along rotated axis (+y)", n.position)
	_reset()
	lvl()
	n = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	n.rotation = PI / 2.0
	apply(n, [chain("m", [always()], [b("Position2DActuator", {"movement_method": "translate", "x": "100", "space": "global"})])])
	await seconds(0.5)
	check(n.position.x > 40.0 and near(n.position.y, -200.0, 1.0), "global: moves along world +x", n.position)

func t_Position2DActuator__set_position() -> void:
	lvl()
	var parent: Node2D = add(Node2D.new())
	parent.position = Vector2(100, 0)
	var n: Node2D = body2d("Node2D", "Obj", Vector2.ZERO)
	parent.add_child(n)
	apply(n, [chain("m", [once()], [b("Position2DActuator", {"movement_method": "set_position", "x": "10", "y": "20", "space": "local"})])])
	await frames(3)
	check(vnear2(n.position, Vector2(10, 20), 0.01), "local set position", n.position)
	apply(n, [chain("m2", [once()], [b("Position2DActuator", {"movement_method": "set_position", "x": "10", "y": "20", "space": "global"})])])
	await frames(3)
	check(vnear2(n.global_position, Vector2(10, 20), 0.01), "global set position", n.global_position)

func t_Position2DActuator__target_child() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("m", [always()], [b("Position2DActuator", {"movement_method": "translate", "x": "100", "space": "local", "target_node_name": "Sprite2D"})])])
	await seconds(0.4)
	check(n.get_node("Sprite2D").position.x > 20.0 and near(n.position.x, 0.0), "moves the named child only", [n.position, n.get_node("Sprite2D").position])

func t_Position2DActuator__target_other_character() -> void:
	# Player pushes a named CharacterBody2D with Character Velocity.
	for enemy_has_physics in [false, true]:
		var p := player(Vector2(-200, -16))
		var e: CharacterBody2D = add(body2d("CharacterBody2D", "Enemy", Vector2(200, -16)))
		if enemy_has_physics:
			apply(e, [chain("phys", [always()], [physics()])])
		apply(p, [chain("push", [always()], [b("Position2DActuator", {"movement_method": "character_velocity", "x": "200", "space": "global", "target_node_name": "Enemy"})])])
		await seconds(0.5)
		check(e.position.x > 260.0, "Character Velocity on another CharacterBody2D moves it (enemy physics=%s)" % enemy_has_physics, e.position.x)
		_reset()

func t_Position2DActuator__variable_expression() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)), [["spd", "float", 50.0]])
	apply(n, [chain("m", [always()], [b("Position2DActuator", {"movement_method": "translate", "x": "spd * 2", "space": "global"})])])
	await seconds(0.5)
	check(n.position.x > 35.0 and n.position.x < 65.0, "x from variable math (100 px/s)", n.position.x)


# ================= Rotation / Scale =================
func t_Rotation2DActuator__local_global_target() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("r", [always()], [b("Rotation2DActuator", {"degrees": "3"})])])
	await frames(10)
	var deg := rad_to_deg(n.rotation)
	check(deg > 25.0 and deg < 36.0, "3 deg per frame", deg)
	_reset()
	lvl()
	var parent: Node2D = add(Node2D.new())
	parent.rotation = deg_to_rad(40)
	var c: Node2D = body2d("Node2D", "Obj", Vector2.ZERO)
	parent.add_child(c)
	apply(c, [chain("r", [once()], [b("Rotation2DActuator", {"degrees": "10", "space": "global"})])])
	await frames(3)
	check(near(rad_to_deg(c.global_rotation), 50.0, 0.5), "global adds to global rotation", rad_to_deg(c.global_rotation))
	_reset()
	lvl()
	n = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("r", [always()], [b("Rotation2DActuator", {"degrees": "2", "target_node_name": "Sprite2D"})])])
	await frames(10)
	check(n.get_node("Sprite2D").rotation > deg_to_rad(15) and near(n.rotation, 0.0), "rotates named child only", n.get_node("Sprite2D").rotation)

func t_Scale2DActuator__instant_tween_target() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("s", [once()], [b("Scale2DActuator", {"x": "2", "y": "3"})])])
	await frames(3)
	check(vnear2(n.scale, Vector2(2, 3), 0.001), "instant scale", n.scale)
	_reset()
	lvl()
	n = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("s", [always()], [b("Scale2DActuator", {"x": "2", "y": "2", "use_tween": true, "duration": "0.5", "transition": "Linear"})])])
	await seconds(0.25)
	var mid: Vector2 = n.scale
	await seconds(0.45)
	check(mid.x > 1.2 and mid.x < 1.8, "tween midway", mid)
	check(vnear2(n.scale, Vector2(2, 2), 0.02), "tween reaches target", n.scale)
	_reset()
	lvl()
	n = add(body2d("Node2D", "Obj", Vector2(0, -200)), [["dur", "float", 0.0]])
	apply(n, [chain("s", [once()], [b("Scale2DActuator", {"x": "4", "y": "4", "use_tween": true, "duration": "dur", "target_node_name": "Sprite2D"})])])
	await frames(3)
	check(vnear2(n.get_node("Sprite2D").scale, Vector2(4, 4), 0.01) and vnear2(n.scale, Vector2.ONE, 0.001), "duration variable 0 sets at once, on the named child", n.get_node("Sprite2D").scale)


# ================= Teleport 2D =================
func t_Teleport2DActuator__modes() -> void:
	var p := player(Vector2(0, -16), [["dest", "Vector2", "Vector2(300, -400)"], ["go", "bool", false]])
	var t: Node2D = add(Node2D.new()); t.name = "Target"; t.position = Vector2(-250, -300)
	p.velocity = Vector2(500, 0)
	apply(p, [chain("t", [once()], [b("Teleport2DActuator", {"mode": "target_node", "target_node_name": "Target"})])])
	await frames(2)
	check(vnear2(p.global_position, Vector2(-250, -300)), "target node", p.global_position)
	check(p.velocity == Vector2.ZERO, "clear velocity", p.velocity)
	apply(p, [chain("t", [once()], [b("Teleport2DActuator", {"mode": "coordinates", "x": 50.0, "y": -60.0})])])
	await frames(2)
	check(vnear2(p.global_position, Vector2(50, -60)), "coordinates", p.global_position)
	apply(p, [chain("t", [when_var("go")], [b("Teleport2DActuator", {"mode": "vector_variable", "vector_variable": "dest"}), clear_var("go")])])
	p.go = true
	await frames(2)
	check(vnear2(p.global_position, Vector2(300, -400)), "vector variable", p.global_position)

func t_Teleport2DActuator__keep_velocity() -> void:
	var p := player(Vector2(0, -200))
	p.velocity = Vector2(500, 0)
	apply(p, [chain("t", [once()], [b("Teleport2DActuator", {"mode": "coordinates", "x": 10.0, "y": -300.0, "clear_velocity": false})])])
	await frames(2)
	check(p.velocity.x == 500.0, "clear_velocity off keeps velocity", p.velocity)

func t_Teleport2DActuator__rigid_body() -> void:
	lvl()
	var r: RigidBody2D = add(rigid("Box", Vector2(0, -100), 1.0))
	r.linear_velocity = Vector2(300, 0)
	apply(r, [chain("t", [once()], [b("Teleport2DActuator", {"mode": "coordinates", "x": 400.0, "y": -500.0})])])
	await frames(4)
	check(r.global_position.distance_to(Vector2(400, -500)) < 10.0, "RigidBody2D is teleported", r.global_position)
	check(absf(r.linear_velocity.x) < 1.0, "RigidBody2D velocity cleared", r.linear_velocity)

func t_Teleport2DActuator__missing_target_warns() -> void:
	var p := player()
	apply(p, [chain("t", [once()], [b("Teleport2DActuator", {"mode": "target_node", "target_node_name": "Nope"})])])
	await frames(3)
	check(near(p.position.x, 0.0), "missing target: stays put", p.position)


# ================= Move Towards 2D =================
func _mover(props: Dictionary, host := "Node2D", start := Vector2(0, -300), target_pos := Vector2(400, -300)) -> Array:
	lvl()
	var t: Node2D = add(Node2D.new()); t.name = "Goal"; t.position = target_pos
	var m: Node2D = add(body2d(host, "Mover", start))
	var p := {"target_name": "Goal", "speed": "200"}
	p.merge(props, true)
	apply(m, [chain("mv", [always()], [b("MoveTowards2DActuator", p)])])
	return [m, t]

func t_MoveTowards2DActuator__seek_and_arrive() -> void:
	var r := _mover({})
	var m: Node2D = r[0]
	await seconds(0.5)
	check(m.position.x > 80.0 and m.position.x < 120.0, "seek ~200 px/s", m.position.x)
	await seconds(2.0)
	check(m.position.distance_to(Vector2(400, -300)) < 8.0, "stops at arrival distance", m.position)
	_reset()
	r = _mover({"behavior": "arrive", "slowing_distance": "200"})
	m = r[0]
	await seconds(0.5)
	var x1: float = m.position.x
	await seconds(1.5)
	var near_x: float = m.position.x
	check(x1 > 80.0 and near_x > 300.0 and near_x <= 400.0, "arrive approaches", [x1, near_x])

func t_MoveTowards2DActuator__flee() -> void:
	var r := _mover({"behavior": "flee"}, "Node2D", Vector2(100, -300), Vector2(0, -300))
	var m: Node2D = r[0]
	await seconds(0.5)
	check(m.position.x > 160.0, "flee moves away", m.position.x)

func t_MoveTowards2DActuator__maintain_distance() -> void:
	var r := _mover({"behavior": "maintain_distance", "desired_distance": "150", "distance_tolerance": "10"}, "Node2D", Vector2(390, -300))
	var m: Node2D = r[0]
	await seconds(1.5)
	var d: float = m.position.distance_to(Vector2(400, -300))
	check(d > 135.0 and d < 165.0, "settles at ~150", d)

func t_MoveTowards2DActuator__orbit_direction() -> void:
	# Godot 2D: positive angle change = clockwise on screen (y points down).
	for dir in ["clockwise", "counterclockwise"]:
		var r := _mover({"behavior": "orbit", "orbit_distance": "150", "orbit_direction": dir}, "Node2D", Vector2(550, -300))
		var m: Node2D = r[0]
		var a0 := (m.position - Vector2(400, -300)).angle()
		await seconds(0.3)
		var a1 := (m.position - Vector2(400, -300)).angle()
		var turned := wrapf(a1 - a0, -PI, PI)
		if dir == "clockwise":
			check(turned > 0.05, "orbit clockwise turns clockwise on screen", rad_to_deg(turned))
		else:
			check(turned < -0.05, "orbit counterclockwise turns counterclockwise on screen", rad_to_deg(turned))
		var d: float = m.position.distance_to(Vector2(400, -300))
		check(d > 120.0 and d < 180.0, "orbit keeps distance (%s)" % dir, d)
		_reset()

func t_MoveTowards2DActuator__wander() -> void:
	lvl()
	var m: Node2D = add(body2d("Node2D", "Mover", Vector2(0, -300)))
	apply(m, [chain("mv", [always()], [b("MoveTowards2DActuator", {"behavior": "wander", "speed": "200", "face_target": true})])])
	await seconds(0.5)
	check(m.position.distance_to(Vector2(0, -300)) > 40.0, "wander moves", m.position)

func t_MoveTowards2DActuator__group_and_coordinates() -> void:
	lvl()
	for pos in [Vector2(300, -300), Vector2(-100, -300)]:
		var g: Node2D = add(Node2D.new()); g.position = pos; g.add_to_group("goals")
	var m: Node2D = add(body2d("Node2D", "Mover", Vector2(0, -300)))
	apply(m, [chain("mv", [always()], [b("MoveTowards2DActuator", {"target_mode": "group", "target_name": "goals", "speed": "200"})])])
	await seconds(0.3)
	check(m.position.x < -20.0, "group: goes to the nearest member", m.position.x)
	_reset()
	lvl()
	m = add(body2d("Node2D", "Mover", Vector2(0, -300)))
	apply(m, [chain("mv", [always()], [b("MoveTowards2DActuator", {"target_mode": "coordinates", "coordinate_x": "0", "coordinate_y": "-500", "speed": "200"})])])
	await seconds(0.3)
	check(m.position.y < -330.0 and absf(m.position.x) < 1.0, "coordinates", m.position)

func t_MoveTowards2DActuator__face_target() -> void:
	var r := _mover({"face_target": true}, "Node2D", Vector2(0, -300), Vector2(0, -600))
	var m: Node2D = r[0]
	await frames(4)
	check(near(m.rotation, -PI / 2.0, 0.01), "faces the target (up = -90)", rad_to_deg(m.rotation))

func t_MoveTowards2DActuator__character_with_physics() -> void:
	lvl()
	var t: Node2D = add(Node2D.new()); t.name = "Goal"; t.position = Vector2(400, -16)
	var p := player()
	apply(p, [chain("phys", [always()], [physics()]), chain("mv", [always()], [b("MoveTowards2DActuator", {"target_name": "Goal", "speed": "200"})])])
	await seconds(0.5)
	check(p.position.x > 80.0 and p.position.x < 120.0, "CharacterBody2D + physics: ~200 px/s, not doubled", p.position.x)

func t_MoveTowards2DActuator__target_gone_stops() -> void:
	lvl()
	var t: Node2D = add(Node2D.new()); t.name = "Goal"; t.position = Vector2(400, -16)
	var p := player()
	apply(p, [chain("mv", [always()], [b("MoveTowards2DActuator", {"target_name": "Goal", "speed": "200"})])])
	await seconds(0.3)
	t.free()
	await frames(3)
	var x: float = p.position.x
	await seconds(0.3)
	check(absf(p.position.x - x) < 1.0, "stops when the target is gone", [x, p.position.x])


# ================= Rotate Towards 2D =================
func t_RotateTowards2DActuator__snap_speed_group_offset() -> void:
	lvl()
	var t: Node2D = add(Node2D.new()); t.name = "Goal"; t.position = Vector2(0, 300)
	var n: Node2D = add(body2d("Node2D", "Turret", Vector2.ZERO))
	apply(n, [chain("r", [always()], [b("RotateTowards2DActuator", {"target_name": "Goal", "speed": "0"})])])
	await frames(3)
	check(near(n.rotation, PI / 2.0, 0.01), "speed 0 snaps to face target (+90)", rad_to_deg(n.rotation))
	_reset()
	lvl()
	t = add(Node2D.new()); t.name = "Goal"; t.position = Vector2(0, 300)
	n = add(body2d("Node2D", "Turret", Vector2.ZERO))
	apply(n, [chain("r", [always()], [b("RotateTowards2DActuator", {"target_name": "Goal", "speed": "90"})])])
	await seconds(0.5)
	var deg := rad_to_deg(n.rotation)
	check(deg > 35.0 and deg < 58.0, "90 deg/s for 0.5 s ~45", deg)
	_reset()
	lvl()
	for pos in [Vector2(0, -300), Vector2(100, 0)]:
		var g: Node2D = add(Node2D.new()); g.position = pos; g.add_to_group("aim")
	n = add(body2d("Node2D", "Turret", Vector2.ZERO))
	apply(n, [chain("r", [always()], [b("RotateTowards2DActuator", {"target_mode": "group", "target_name": "aim", "speed": "0", "angle_offset": "90"})])])
	await frames(3)
	check(near(n.rotation, PI / 2.0, 0.01), "group nearest (right) + 90 offset", rad_to_deg(n.rotation))


# ================= Waypoint Path 2D =================
func _wp(host: String, props: Dictionary, secs: float) -> Array:
	lvl()
	var o: Node2D = add(body2d(host, "Walker", Vector2(0, -300)))
	var p := {"path_source": "node_positions", "waypoints": ["200,-300", "200,-100"], "speed": "400", "arrival_distance": "4"}
	p.merge(props, true)
	var src := apply(o, [chain("w", [always()], [b("WaypointPath2DActuator", p)])])
	var trace: Array = []
	if src == "":
		_reset()
		return trace
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		trace.append(o.global_position)
	_reset()
	return trace

func _visited(trace: Array, pt: Vector2, eps := 6.0) -> bool:
	return trace.any(func(v): return Vector2(v).distance_to(pt) < eps)

func t_WaypointPath2DActuator__node_positions() -> void:
	for host in ["CharacterBody2D", "Node2D", "AnimatableBody2D"]:
		var tr := await _wp(host, {"loop_mode": "once"}, 1.6)
		if tr.is_empty():
			continue
		check(_visited(tr, Vector2(200, -300)) and Vector2(tr.back()).distance_to(Vector2(200, -100)) < 6.0, "once: visits both, stops at last (%s)" % host, tr.back())
	var tr2 := await _wp("Node2D", {"loop_mode": "loop"}, 2.2)
	var back := false
	var seen2 := false
	for v in tr2:
		if Vector2(v).distance_to(Vector2(200, -100)) < 6.0:
			seen2 = true
		elif seen2 and Vector2(v).distance_to(Vector2(200, -300)) < 6.0:
			back = true
	check(back, "loop returns to first", tr2.back() if not tr2.is_empty() else null)
	var tr3 := await _wp("Node2D", {"loop_mode": "ping_pong", "waypoints": ["200,-300", "200,-100", "0,-100"]}, 2.5)
	check(_visited(tr3, Vector2(0, -100)), "ping pong reaches the end", tr3.back() if not tr3.is_empty() else null)

func t_WaypointPath2DActuator__face_direction() -> void:
	lvl()
	var o: Node2D = add(body2d("Node2D", "Walker", Vector2(0, -300)))
	apply(o, [chain("w", [always()], [b("WaypointPath2DActuator", {"waypoints": ["0,-100"], "speed": "200", "face_direction": true, "loop_mode": "once"})])])
	await frames(4)
	check(near(o.rotation, PI / 2.0, 0.02), "faces travel direction (down)", rad_to_deg(o.rotation))

func _path2d_walker(host: String) -> Node2D:
	lvl()
	var o: Node2D = add(body2d(host, "Walker", Vector2(0, -300)))
	var path := Path2D.new(); path.name = "WaypointPath2D"
	var c := Curve2D.new(); c.add_point(Vector2.ZERO); c.add_point(Vector2(300, 0))
	path.curve = c
	o.add_child(path)
	return o

func t_WaypointPath2DActuator__path2d() -> void:
	for host in ["CharacterBody2D", "Node2D"]:
		var o := _path2d_walker(host)
		var src := apply(o, [chain("w", [always()], [b("WaypointPath2DActuator", {"path_source": "path2d", "speed": "300", "loop_mode": "once"})])])
		if src == "":
			check(false, "Path2D mode compiles on %s" % host)
			_reset()
			continue
		await seconds(1.4)
		check(o.global_position.distance_to(Vector2(300, -300)) < 6.0, "Path2D once reaches the end (%s)" % host, o.global_position)
		_reset()


# ================= Mouse 2D =================
func _warp(p: Vector2) -> bool:
	get_viewport().warp_mouse(p)
	var ev := InputEventMouseMotion.new(); ev.position = p; ev.global_position = p
	Input.parse_input_event(ev)
	await frames(2)
	return get_viewport().get_mouse_position().distance_to(p) < 2.0

func t_Mouse2DActuator__cursor_visibility() -> void:
	lvl()
	var n: Node2D = add(Node2D.new())
	apply(n, [chain("m", [once()], [b("Mouse2DActuator", {"mode": "cursor_visibility", "cursor_visible": false})])])
	await frames(2)
	check(Input.mouse_mode == Input.MOUSE_MODE_HIDDEN, "hidden", Input.mouse_mode)
	apply(n, [chain("m", [once()], [b("Mouse2DActuator", {"mode": "cursor_visibility", "cursor_visible": true})])])
	await frames(2)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "visible", Input.mouse_mode)

func t_Mouse2DActuator__look_towards() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Turret", Vector2.ZERO))
	if not await _warp(Vector2(100, 100)):
		check(false, "mouse warp unavailable in this window (skipped)", get_viewport().get_mouse_position())
		return
	for axis in ["+x", "-y"]:
		apply(n, [chain("m", [always()], [b("Mouse2DActuator", {"mode": "look_towards", "mouse_facing_axis": axis})])])
		await frames(3)
		var want := (n.get_global_mouse_position() - n.global_position).angle()
		if axis == "-y":
			want += PI * 0.5
		check(absf(angle_difference(n.rotation, want)) < 0.02, "look towards mouse, axis %s" % axis, [rad_to_deg(n.rotation), rad_to_deg(want)])

func t_Mouse2DActuator__move_towards_cursor() -> void:
	for host in ["Node2D", "CharacterBody2D"]:
		lvl(false)
		var n: Node2D = add(body2d(host, "Mover", Vector2.ZERO))
		if not await _warp(Vector2(10, 10)):
			check(false, "mouse warp unavailable (skipped)")
			return
		var goal := n.get_global_mouse_position()
		apply(n, [chain("m", [always()], [b("Mouse2DActuator", {"mode": "move_towards_cursor", "mouse_velocity": "200"})])])
		var d0: float = n.global_position.distance_to(goal)
		await seconds(0.4)
		var d1: float = n.global_position.distance_to(goal)
		check(d0 - d1 > 50.0, "move towards cursor (%s)" % host, [d0, d1])
		_reset()

func t_Mouse2DActuator__move_to_click() -> void:
	lvl(false)
	var n: Node2D = add(body2d("Node2D", "Mover", Vector2.ZERO))
	if not await _warp(Vector2(20, 20)):
		check(false, "mouse warp unavailable (skipped)")
		return
	var goal := n.get_global_mouse_position()
	apply(n, [chain("m", [always()], [b("Mouse2DActuator", {"mode": "move_to_mouse_click", "mouse_velocity": "400", "ignore_ui": false})])])
	await frames(3)
	check(n.global_position.distance_to(Vector2.ZERO) < 1.0, "does not move before a click", n.global_position)
	var down := InputEventMouseButton.new(); down.button_index = MOUSE_BUTTON_LEFT; down.pressed = true; down.position = Vector2(20, 20)
	Input.parse_input_event(down)
	await frames(2)
	var up := InputEventMouseButton.new(); up.button_index = MOUSE_BUTTON_LEFT; up.pressed = false; up.position = Vector2(20, 20)
	Input.parse_input_event(up)
	await seconds(2.0)
	check(n.global_position.distance_to(goal) < 6.0, "walks to the clicked point", [n.global_position, goal])

func t_Mouse2DActuator__mouse_look() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Turret", Vector2.ZERO))
	var center := get_viewport().get_visible_rect().size / 2.0
	if not await _warp(center + Vector2(100, 0)):
		check(false, "mouse warp unavailable (skipped)")
		return
	apply(n, [chain("m", [once()], [b("Mouse2DActuator", {"mode": "mouse_look", "x_sensitivity": "0.1", "recenter_cursor": false})])])
	await frames(3)
	check(near(rad_to_deg(n.rotation), 10.0, 1.0), "mouse look: 100 px * 0.1 = 10 deg", rad_to_deg(n.rotation))


# ================= Parent 2D =================
func t_Parent2DActuator__set_remove_group() -> void:
	lvl()
	var holder: Node2D = add(Node2D.new()); holder.name = "Holder"; holder.position = Vector2(100, 0)
	var n: Node2D = add(body2d("Node2D", "Item", Vector2(50, 50)))
	apply(n, [chain("p", [once()], [b("Parent2DActuator", {"parent_node": "Holder"})])])
	await frames(3)
	check(n.get_parent() == holder and vnear2(n.global_position, Vector2(50, 50)), "set parent keeps transform", [n.get_parent(), n.global_position])
	apply(n, [chain("p", [once()], [b("Parent2DActuator", {"mode": "remove_parent"})])])
	await frames(3)
	check(n.get_parent() == get_tree().current_scene, "remove parent -> scene root", n.get_parent())
	n.reparent(level)
	var g: Node2D = add(Node2D.new()); g.name = "G"; g.add_to_group("holders"); g.position = Vector2(-100, 0)
	apply(n, [chain("p", [once()], [b("Parent2DActuator", {"parent_target_mode": "group", "parent_group": "holders", "keep_transform": false})])])
	await frames(3)
	check(n.get_parent() == g and vnear2(n.position, Vector2(50, 50)), "group target, keep_transform off keeps local position", [n.get_parent(), n.position])


# ================= Force / Gravity / Impulse / Linear Velocity =================
func t_Force2DActuator__central_local_point() -> void:
	lvl(false)
	var r: RigidBody2D = add(rigid())
	apply(r, [chain("f", [always()], [b("Force2DActuator", {"x": "200", "y": "0"})])])
	await seconds(0.5)
	check(r.linear_velocity.x > 60.0 and absf(r.linear_velocity.y) < 1.0, "central force pushes right", r.linear_velocity)
	_reset()
	lvl(false)
	r = add(rigid())
	r.lock_rotation = true
	r.rotation = PI / 2.0
	apply(r, [chain("f", [always()], [b("Force2DActuator", {"x": "200", "y": "0", "space": "local"})])])
	await seconds(0.5)
	check(r.linear_velocity.y > 60.0 and absf(r.linear_velocity.x) < 2.0, "local force follows rotation (+y)", r.linear_velocity)
	_reset()
	lvl(false)
	r = add(rigid())
	apply(r, [chain("f", [always()], [b("Force2DActuator", {"x": "200", "y": "0", "apply_at_point": true, "point_x": "0", "point_y": "20"})])])
	await seconds(0.3)
	check(absf(r.angular_velocity) > 0.1, "force at a point spins the body", r.angular_velocity)

func t_Gravity2DActuator__direction_mass_override() -> void:
	lvl(false)
	var r: RigidBody2D = add(rigid("Box", Vector2(0, -200), 1.0))
	apply(r, [chain("g", [always()], [b("Gravity2DActuator", {"direction_x": "1", "direction_y": "0", "strength": "0.5"})])])
	await seconds(0.5)
	check(r.gravity_scale == 0.0, "override world gravity sets gravity_scale 0", r.gravity_scale)
	check(r.linear_velocity.x > 150.0 and absf(r.linear_velocity.y) < 5.0, "falls sideways at 490 px/s^2", r.linear_velocity)
	_reset()
	for use_mass in [true, false]:
		lvl(false)
		r = add(rigid("Box", Vector2(0, -200), 0.0))
		r.mass = 4.0
		apply(r, [chain("g", [always()], [b("Gravity2DActuator", {"strength": "0.5", "use_mass": use_mass})])])
		await seconds(0.4)
		if use_mass:
			check(r.linear_velocity.y > 150.0, "use_mass: same acceleration for heavy body", r.linear_velocity.y)
		else:
			check(r.linear_velocity.y < 80.0 and r.linear_velocity.y > 20.0, "use_mass off: heavy body accelerates less", r.linear_velocity.y)
		_reset()

func t_Gravity2DActuator__reset_on_direction_change() -> void:
	lvl(false)
	var r: RigidBody2D = add(rigid("Box", Vector2(0, -200), 0.0), [["flip", "bool", false]])
	apply(r, [chain("down", [b("VariableSensor", {"variable_name": "flip", "evaluation_type": "equal", "value": "false"})], [b("Gravity2DActuator", {"direction_y": "1"})]),
		chain("up", [when_var("flip")], [b("Gravity2DActuator", {"direction_y": "-1"})])])
	await seconds(0.4)
	r.flip = true
	await frames(2)
	check(r.linear_velocity.y < 10.0, "momentum cleared when direction flips", r.linear_velocity.y)

func t_Impulse2DActuator__once() -> void:
	lvl(false)
	var r: RigidBody2D = add(rigid())
	apply(r, [chain("i", [once()], [b("Impulse2DActuator", {"x": "300", "y": "-100"})])])
	await frames(4)
	check(near(r.linear_velocity.x, 300.0, 4.0) and near(r.linear_velocity.y, -100.0, 4.0), "impulse applied once", r.linear_velocity)
	await frames(6)
	check(r.linear_velocity.x < 305.0 and r.linear_velocity.x > 280.0, "not repeated", r.linear_velocity)

func t_LinearVelocity2DActuator__rigid_and_character() -> void:
	lvl(false)
	var r: RigidBody2D = add(rigid())
	apply(r, [chain("v", [once()], [b("LinearVelocity2DActuator", {"x": "120", "y": "-40"})])])
	await frames(3)
	check(near(r.linear_velocity.x, 120.0, 1.0) and near(r.linear_velocity.y, -40.0, 1.0), "rigid linear_velocity", r.linear_velocity)
	_reset()
	var p := player(Vector2(0, -300))
	apply(p, [chain("v", [always()], [b("LinearVelocity2DActuator", {"x": "120", "y": "0"})])])
	await frames(3)
	check(near(p.velocity.x, 120.0, 0.5), "character velocity set", p.velocity)


# ================= Collisions 2D (actuator) =================
func t_Collision2DActuator__disable_own_shape() -> void:
	# Two bodies, both with a child called CollisionShape2D. The enemy's brick
	# should disable the enemy's own shape, not the first one in the scene.
	lvl()
	var a: Node2D = add(body2d("CharacterBody2D", "Player", Vector2(-100, -16)))
	var e: Node2D = add(body2d("CharacterBody2D", "Enemy", Vector2(100, -16)))
	apply(e, [chain("c", [once()], [b("Collision2DActuator", {"action": "disable_shape"})])])
	await frames(3)
	var pe: bool = e.get_node("CollisionShape2D").disabled
	var pa: bool = a.get_node("CollisionShape2D").disabled
	check(pe and not pa, "disables its own CollisionShape2D (not another node's)", {"enemy": pe, "player": pa})

func t_Collision2DActuator__enable_layer_mask_monitoring() -> void:
	lvl()
	var e: CollisionObject2D = add(body2d("CharacterBody2D", "Solo", Vector2(100, -16)))
	e.get_node("CollisionShape2D").name = "Hitbox"
	e.get_node("Hitbox").disabled = true
	apply(e, [chain("c", [once()], [b("Collision2DActuator", {"action": "enable_shape", "target_node": "Hitbox"})])])
	await frames(3)
	check(not e.get_node("Hitbox").disabled, "enable shape", e.get_node("Hitbox").disabled)
	apply(e, [chain("c", [once()], [b("Collision2DActuator", {"action": "set_layer_bit", "target_node": "Solo", "layer_value": "5", "bit_enabled": true}),
		b("Collision2DActuator", {"action": "set_mask_bit", "target_node": "Solo", "layer_value": "1", "bit_enabled": false})])])
	await frames(3)
	check(e.get_collision_layer_value(5) and not e.get_collision_mask_value(1), "layer bit 5 on, mask bit 1 off", [e.collision_layer, e.collision_mask])
	var ar: Area2D = add(body2d("Area2D", "Zone", Vector2(0, -200)))
	apply(ar, [chain("c", [once()], [b("Collision2DActuator", {"action": "disable_monitoring", "target_node": "Zone"})])])
	await frames(3)
	check(not ar.monitoring, "disable monitoring", ar.monitoring)


# ================= Knockback 2D =================
func t_Knockback2DActuator__direction_distance() -> void:
	var p := player(Vector2(0, -16))
	apply(p, [chain("phys", [always()], [physics()]), chain("k", [once()], [b("Knockback2DActuator", {"away_from": "direction", "x": -1.0, "y": 0.0, "strength": "400", "duration": "0.25"})])])
	await seconds(0.5)
	check(p.position.x < -35.0 and p.position.x > -65.0, "pushed ~50 px left", p.position.x)

func t_Knockback2DActuator__away_from_node_backward_group() -> void:
	var p := player(Vector2(0, -16))
	var s: Node2D = add(Node2D.new()); s.name = "Bomb"; s.position = Vector2(-50, -16); s.add_to_group("bombs")
	apply(p, [chain("k", [once()], [b("Knockback2DActuator", {"away_from": "node_name", "node_name": "Bomb", "strength": "400"})])])
	await seconds(0.4)
	check(p.position.x > 30.0, "away from named node (pushed right)", p.position.x)
	_reset()
	p = player(Vector2(0, -16))
	apply(p, [chain("k", [once()], [b("Knockback2DActuator", {"away_from": "backward", "strength": "400"})])])
	await seconds(0.4)
	check(p.position.x < -30.0, "backward = opposite of facing (+x)", p.position.x)
	_reset()
	p = player(Vector2(0, -16))
	s = add(Node2D.new()); s.position = Vector2(60, -16); s.add_to_group("bombs")
	apply(p, [chain("k", [once()], [b("Knockback2DActuator", {"away_from": "nearest_in_group", "group_name": "bombs", "strength": "400"})])])
	await seconds(0.4)
	check(p.position.x < -30.0, "away from nearest group member", p.position.x)

func t_Knockback2DActuator__rigid_node_lift() -> void:
	lvl(false)
	var r: RigidBody2D = add(rigid())
	apply(r, [chain("k", [once()], [b("Knockback2DActuator", {"away_from": "direction", "x": 1.0, "y": 0.0, "strength": "300", "lift": "200"})])])
	await frames(3)
	check(near(r.linear_velocity.x, 300.0, 3.0), "RigidBody2D gets an impulse", r.linear_velocity)
	check(r.linear_velocity.y < -100.0, "RigidBody2D lift adds upward speed", r.linear_velocity)
	_reset()
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("k", [once()], [b("Knockback2DActuator", {"away_from": "direction", "x": 0.0, "y": -1.0, "strength": "400"})])])
	await seconds(0.4)
	check(n.position.y < -230.0, "Node2D pushed up", n.position.y)
	_reset()
	var p := player(Vector2(0, -16))
	apply(p, [chain("phys", [always()], [physics()]), chain("k", [once()], [b("Knockback2DActuator", {"away_from": "direction", "x": -1.0, "y": 0.0, "lift": "300"})])])
	var peak := await _min_y(p, 0.5)
	check(peak < -40.0, "CharacterBody2D lift hops", peak)
