extends "res://addons/logic_bricks/tests/behaviour/suites/bt_motion2d.gd"
## 2D triggers, cameras, game feel, animation, save/load, and common bricks on 2D nodes.
## Reuses the level/body helpers from bt_motion2d (its own t_ tests are skipped below).

func run_all(only: String = "") -> void:
	# Only this file's tests: skip the inherited motion tests.
	var own: Array = []
	var re := RegEx.new()
	re.compile("(?m)^func (t_\\w+)\\(")
	for m in re.search_all(FileAccess.get_file_as_string(get_script().resource_path)):
		own.append(m.get_string(1))
	if only.is_empty():
		only = ",".join(own)
	await super.run_all(only)

func inc(v: String = "n") -> Dictionary:
	return b("VariableActuator", {"variable_name": v, "mode": "add", "value": "1"})

func with_area(n: Node2D, radius: float = 24.0, area_name: String = "Hitbox") -> Area2D:
	var a := Area2D.new(); a.name = area_name
	var cs := CollisionShape2D.new(); cs.name = "AreaShape"; var sh := CircleShape2D.new(); sh.radius = radius; cs.shape = sh
	a.add_child(cs)
	n.add_child(a)
	return a

func mover(name: String, pos: Vector2, groups: Array = []) -> CharacterBody2D:
	var m: CharacterBody2D = body2d("CharacterBody2D", name, pos)
	for g in groups:
		m.add_to_group(g)
	level.add_child(m)
	return m


# ================= Collision 2D trigger =================
func _coll_setup(props: Dictionary) -> Node2D:
	lvl(false)
	var n: Node2D = body2d("Node2D", "Sensor", Vector2(0, -200))
	vars(n, [["n", "int", 0]])
	with_area(n)
	level.add_child(n)
	var p := {"area_node_name": "Hitbox"}
	p.merge(props, true)
	apply(n, [chain("c", [b("Collision2DSensor", p)], [inc()])])
	return n

func t_Collision2DSensor__entered_exited_overlapping() -> void:
	var n := _coll_setup({"detection_mode": "entered"})
	var m := mover("Ball", Vector2(300, -200))
	await frames(5)
	check(n.n == 0, "entered: nothing yet", n.n)
	m.global_position = Vector2(0, -200)
	await frames(6)
	check(n.n == 1, "entered fires once on enter", n.n)
	m.global_position = Vector2(300, -200)
	await frames(4)
	m.global_position = Vector2(0, -200)
	await frames(6)
	check(n.n == 2, "re-enter fires again", n.n)
	_reset()
	n = _coll_setup({"detection_mode": "exited"})
	m = mover("Ball", Vector2(0, -200))
	await frames(6)
	check(n.n == 0, "exited: nothing while inside", n.n)
	m.global_position = Vector2(300, -200)
	await frames(6)
	check(n.n == 1, "exited fires once on leave", n.n)
	_reset()
	n = _coll_setup({"detection_mode": "overlapping"})
	m = mover("Ball", Vector2(0, -200))
	await frames(10)
	check(n.n >= 6, "overlapping fires every frame while inside", n.n)
	m.global_position = Vector2(300, -200)
	await frames(4)
	var c2: int = n.n
	await frames(5)
	check(n.n == c2, "overlapping stops after leaving", [c2, n.n])

func t_Collision2DSensor__filters_invert() -> void:
	var n := _coll_setup({"detection_mode": "overlapping", "filter_type": "group", "filter_value": "enemy"})
	var m := mover("Ball", Vector2(0, -200))
	await frames(6)
	check(n.n == 0, "group filter ignores non-member", n.n)
	m.add_to_group("enemy")
	await frames(6)
	check(n.n > 0, "group filter accepts member", n.n)
	_reset()
	n = _coll_setup({"detection_mode": "overlapping", "filter_type": "name", "filter_value": "Coin"})
	m = mover("Ball", Vector2(0, -200))
	await frames(6)
	check(n.n == 0, "name filter ignores other names", n.n)
	m.name = "Coin"
	await frames(6)
	check(n.n > 0, "name filter accepts matching name", n.n)
	_reset()
	n = _coll_setup({"detection_mode": "overlapping", "invert": true})
	await frames(6)
	check(n.n >= 4, "invert: fires while nothing overlaps", n.n)
	mover("Ball", Vector2(0, -200))
	await frames(4)
	var c: int = n.n
	await frames(5)
	check(n.n == c, "invert: stops while overlapping", [c, n.n])

func t_Collision2DSensor__areas_and_self_area() -> void:
	var n := _coll_setup({"detection_mode": "overlapping", "detect_bodies": false, "detect_areas": true})
	var other := Node2D.new(); other.name = "Pickup"; other.position = Vector2(0, -200)
	level.add_child(other)
	with_area(other, 10.0, "PickupArea")
	await frames(6)
	check(n.n > 0, "detect_areas sees another Area2D", n.n)
	_reset()
	lvl(false)
	var a := Area2D.new(); a.name = "Zone"; a.position = Vector2(0, -200)
	var cs := CollisionShape2D.new(); var sh := CircleShape2D.new(); sh.radius = 24; cs.shape = sh; a.add_child(cs)
	level.add_child(a)
	vars(a, [["n", "int", 0]])
	apply(a, [chain("c", [b("Collision2DSensor", {"detection_mode": "entered"})], [inc()])])
	await frames(3)
	mover("Ball", Vector2(0, -200))
	await frames(6)
	check(a.n == 1, "Area2D host with blank area name uses itself", a.n)

func t_Collision2DSensor__character_body_child_area() -> void:
	# Player CharacterBody2D with a named child Area2D.
	lvl(false)
	var p: CharacterBody2D = body2d("CharacterBody2D", "Player", Vector2(0, -200))
	vars(p, [["n", "int", 0]])
	with_area(p, 24.0, "Hurtbox")
	level.add_child(p)
	apply(p, [chain("c", [b("Collision2DSensor", {"detection_mode": "entered", "area_node_name": "Hurtbox"})], [inc()])])
	await frames(3)
	mover("Spike", Vector2(0, -200))
	await frames(6)
	check(p.n == 1, "named child Area2D on a CharacterBody2D", p.n)


# ================= Raycast 2D =================
func _ray(props: Dictionary, hit_group: String = "") -> Node2D:
	lvl(false)
	var n: Node2D = body2d("Node2D", "Eye", Vector2(0, -200))
	vars(n, [["n", "int", 0]])
	var rc := RayCast2D.new(); rc.name = "RayCast2D"; rc.target_position = Vector2(300, 0)
	n.add_child(rc)
	level.add_child(n)
	var wall := StaticBody2D.new(); wall.name = "Wall"; wall.position = Vector2(150, -200)
	var cs := CollisionShape2D.new(); var rs := RectangleShape2D.new(); rs.size = Vector2(20, 200); cs.shape = rs; wall.add_child(cs)
	if not hit_group.is_empty():
		wall.add_to_group(hit_group)
	level.add_child(wall)
	apply(n, [chain("c", [b("Raycast2DSensor", props)], [inc()])])
	return n

func t_Raycast2DSensor__modes() -> void:
	var n := _ray({"detect_mode": "any"})
	await frames(5)
	check(n.n > 0, "any: hits wall", n.n)
	_reset()
	n = _ray({"detect_mode": "group", "group_filter": "walls"})
	await frames(5)
	check(n.n == 0, "group: wall not in group -> off", n.n)
	_reset()
	n = _ray({"detect_mode": "group", "group_filter": "walls"}, "walls")
	await frames(5)
	check(n.n > 0, "group: wall in group -> on", n.n)
	_reset()
	n = _ray({"detect_mode": "nothing"})
	await frames(5)
	check(n.n == 0, "nothing: something hit -> off", n.n)
	_reset()
	n = _ray({"detect_mode": "any", "invert": true})
	await frames(5)
	check(n.n == 0, "invert any: hit -> off", n.n)
	_reset()
	n = _ray({"detect_mode": "any", "raycast_node_name": "Missing"})
	await frames(5)
	check(n.n == 0, "missing ray node: off", n.n)


# ================= Proximity 2D =================
func _prox(props: Dictionary, targets: Array) -> Node2D:
	lvl(false)
	var n: Node2D = body2d("Node2D", "Sensor", Vector2.ZERO)
	vars(n, [["n", "int", 0], ["seen", "String", ""]])
	level.add_child(n)
	for t in targets:
		var tn: Node2D = body2d("Node2D", t[0], t[1])
		tn.add_to_group("targets")
		level.add_child(tn)
	var p := {"target_group": "targets", "distance": 100.0}
	p.merge(props, true)
	apply(n, [chain("c", [b("Proximity2DSensor", p)], [inc()])])
	return n

func t_Proximity2DSensor__distance_modes() -> void:
	var n := _prox({}, [["A", Vector2(80, 0)]])
	await frames(4)
	check(n.n > 0, "target inside distance", n.n)
	_reset()
	n = _prox({}, [["A", Vector2(120, 0)]])
	await frames(4)
	check(n.n == 0, "target outside distance", n.n)
	_reset()
	n = _prox({"detection_mode": "all"}, [["A", Vector2(80, 0)], ["B", Vector2(160, 0)]])
	await frames(4)
	check(n.n == 0, "all: one out of range -> off", n.n)
	_reset()
	n = _prox({"detection_mode": "all"}, [["A", Vector2(80, 0)], ["B", Vector2(-60, 0)]])
	await frames(4)
	check(n.n > 0, "all: every target in range -> on", n.n)
	_reset()
	n = _prox({"detection_mode": "none"}, [["A", Vector2(160, 0)]])
	await frames(4)
	check(n.n > 0, "none: nothing in range -> on", n.n)
	_reset()
	n = _prox({"inverse": true}, [["A", Vector2(80, 0)]])
	await frames(4)
	check(n.n == 0, "inverse: in range -> off", n.n)

func t_Proximity2DSensor__angle_axis() -> void:
	var cases := [["+x", Vector2(80, 0), true], ["+x", Vector2(-80, 0), false], ["-x", Vector2(-80, 0), true],
		["+y", Vector2(0, 80), true], ["-y", Vector2(0, -80), true], ["-y", Vector2(0, 80), false]]
	for c in cases:
		var n := _prox({"angle": 90.0, "axis": c[0]}, [["A", c[1]]])
		await frames(4)
		check((n.n > 0) == c[2], "axis %s, target at %s -> %s" % [c[0], c[1], c[2]], n.n)
		_reset()
	var n2 := _prox({"angle": 90.0, "axis": "+x"}, [["A", Vector2(0, 80)]])
	var host: Node2D = level.get_node("Sensor")
	host.rotation = PI / 2.0
	await frames(4)
	check(n2.n > 0, "cone turns with the node (+x rotated to +y)", n2.n)

func t_Proximity2DSensor__store_and_interval() -> void:
	lvl(false)
	var n: Node2D = body2d("Node2D", "Sensor")
	vars(n, [["n", "int", 0], ["seen", "String", ""]])
	level.add_child(n)
	var t: Node2D = body2d("Node2D", "Bob", Vector2(40, 0))
	t.add_to_group("targets")
	level.add_child(t)
	apply(n, [chain("c", [b("Proximity2DSensor", {"target_group": "targets", "distance": 100.0, "store_object": true, "object_variable": "seen"})], [inc()])])
	await frames(4)
	check(str(n.seen) == "Bob", "stores nearest object name in a String variable", n.seen)
	_reset()
	n = _prox({"check_interval": 0.5}, [["A", Vector2(80, 0)]])
	await seconds(0.3)
	var a: int = n.n
	check(a >= 1, "interval: first check is prompt", a)
	level.get_node("A").position = Vector2(500, 0)
	await seconds(0.8)
	var b2: int = n.n
	await seconds(0.3)
	check(n.n == b2, "interval: stops after target leaves", [a, b2, n.n])


# ================= Physics 2D trigger =================
func t_Physics2DSensor__floor_wall_ceiling_landed() -> void:
	lvl()
	var wall := StaticBody2D.new(); wall.name = "Wall"; wall.position = Vector2(60, -100)
	var wcs := CollisionShape2D.new(); var wrs := RectangleShape2D.new(); wrs.size = Vector2(20, 200); wcs.shape = wrs; wall.add_child(wcs)
	level.add_child(wall)
	var p := player(Vector2(0, -200), [["fl", "int", 0], ["air", "int", 0], ["land", "int", 0], ["wall", "int", 0], ["push", "bool", false]])
	apply(p, [chain("phys", [always()], [physics()]),
		walk("200", "push"),
		chain("a", [b("Physics2DSensor", {"contact_type": "On Floor"})], [inc("fl")]),
		chain("b", [b("Physics2DSensor", {"contact_type": "On Floor", "invert": true})], [inc("air")]),
		chain("c", [b("Physics2DSensor", {"contact_type": "Landed"})], [inc("land")]),
		chain("d", [b("Physics2DSensor", {"contact_type": "On Wall"})], [inc("wall")])])
	await seconds(0.25)
	check(p.fl == 0 and p.air > 5, "in air: not on floor; inverted fires", [p.fl, p.air])
	await seconds(0.8)
	check(p.fl > 5, "on floor after landing", p.fl)
	check(p.land == 1, "landed fires once", p.land)
	check(p.wall == 0, "not on wall yet", p.wall)
	p.push = true
	await seconds(0.5)
	check(p.wall > 3, "on wall while pushing into it", p.wall)

func t_Physics2DSensor__min_landing_speed() -> void:
	for h in [-40.0, -400.0]:
		var p := player(Vector2(0, h), [["land", "int", 0]])
		apply(p, [chain("phys", [always()], [physics()]),
			chain("c", [b("Physics2DSensor", {"contact_type": "Landed", "minimum_landing_speed": "500"})], [inc("land")])])
		await seconds(1.2)
		if h > -100.0:
			check(p.land == 0, "soft landing (below 500 px/s) ignored", p.land)
		else:
			check(p.land == 1, "hard landing counts", p.land)
		_reset()

func t_Physics2DSensor__ceiling() -> void:
	lvl()
	var roof := StaticBody2D.new(); roof.name = "Roof"; roof.position = Vector2(0, -120)
	var rcs := CollisionShape2D.new(); var rrs := RectangleShape2D.new(); rrs.size = Vector2(400, 20); rcs.shape = rrs; roof.add_child(rcs)
	level.add_child(roof)
	var p := player(Vector2(0, -16), [["ceil", "int", 0], ["jump", "bool", false]])
	apply(p, [chain("phys", [always()], [physics()]),
		chain("j", [when_var("jump")], [b("Jump2DActuator", {"jump_height": "200"}), clear_var("jump")]),
		chain("c", [b("Physics2DSensor", {"contact_type": "On Ceiling"})], [inc("ceil")])])
	await seconds(0.2)
	p.jump = true
	await seconds(0.5)
	check(p.ceil >= 1, "on ceiling when bumping the roof", p.ceil)


# ================= Movement 2D trigger =================
func t_Movement2DSensor__directions() -> void:
	lvl()
	var p: Node2D = add(body2d("Node2D", "P", Vector2(0, -200)), [["px", "int", 0], ["nx", "int", 0], ["ny", "int", 0], ["any", "int", 0], ["still", "int", 0], ["move", "bool", false]])
	apply(p, [chain("mv", [when_var("move")], [b("Position2DActuator", {"movement_method": "translate", "x": "200", "y": "-200", "space": "global"})]),
		chain("a", [b("Movement2DSensor", {"pos_x": true})], [inc("px")]),
		chain("b", [b("Movement2DSensor", {"neg_x": true})], [inc("nx")]),
		chain("e", [b("Movement2DSensor", {"neg_y": true})], [inc("ny")]),
		chain("c", [b("Movement2DSensor", {"all_axis": true})], [inc("any")]),
		chain("d", [b("Movement2DSensor", {"all_axis": true, "invert": true})], [inc("still")])])
	await frames(5)
	check(p.px == 0 and p.any == 0 and p.still >= 3, "still: nothing, invert fires", [p.px, p.any, p.still])
	p.move = true
	await frames(8)
	check(p.px >= 5 and p.nx == 0 and p.ny >= 5 and p.any >= 5, "+X and -Y (up) detected", [p.px, p.nx, p.ny, p.any])

func t_Movement2DSensor__character_threshold_local() -> void:
	var p := player(Vector2(0, -16), [["fast", "int", 0], ["slow", "int", 0]])
	apply(p, [chain("phys", [always()], [physics()]), walk("100"),
		chain("a", [b("Movement2DSensor", {"pos_x": true, "threshold": "150"})], [inc("fast")]),
		chain("b", [b("Movement2DSensor", {"pos_x": true, "threshold": "50"})], [inc("slow")])])
	await seconds(0.4)
	check(p.fast == 0 and p.slow > 5, "threshold compares speed (100 px/s)", [p.fast, p.slow])
	_reset()
	lvl()
	var n: Node2D = add(body2d("Node2D", "P", Vector2(0, -200)), [["ly", "int", 0]])
	n.rotation = PI / 2.0
	apply(n, [chain("mv", [always()], [b("Position2DActuator", {"movement_method": "translate", "x": "200", "space": "local"})]),
		chain("a", [b("Movement2DSensor", {"pos_x": true, "use_local_axes": true})], [inc("ly")])])
	await frames(8)
	check(n.ly >= 5, "local +X while rotated", n.ly)


# ================= Cameras =================
func _cam(name: String = "Camera2D", pos := Vector2.ZERO) -> Camera2D:
	var c := Camera2D.new(); c.name = name; c.position = pos
	level.add_child(c)
	return c

func t_SetCamera2DActuator__make_current() -> void:
	lvl()
	var c := _cam("Cam2")
	var n: Node2D = add(Node2D.new())
	apply(n, [chain("c", [once()], [b("SetCamera2DActuator", {"camera_node_name": "Cam2"})])])
	await frames(3)
	check(c.is_current(), "named Camera2D becomes current", get_viewport().get_camera_2d())

func t_CameraZoom2DActuator__instant_and_transition() -> void:
	lvl()
	var c := _cam()
	var n: Node2D = add(Node2D.new())
	apply(n, [chain("z", [once()], [b("CameraZoom2DActuator", {"zoom": "2", "transition": false})])])
	await frames(3)
	check(vnear2(c.zoom, Vector2(2, 2), 0.001), "instant zoom 2", c.zoom)
	apply(n, [chain("z", [always()], [b("CameraZoom2DActuator", {"zoom": "0.5", "transition": true, "transition_speed": "5"})])])
	await seconds(0.1)
	var mid: Vector2 = c.zoom
	await seconds(1.5)
	check(mid.x < 2.0 and mid.x > 0.6 and near(c.zoom.x, 0.5, 0.02), "transition lerps to 0.5", [mid, c.zoom])

func t_SmoothFollowCamera2DActuator__follow_deadzone_positioning() -> void:
	lvl()
	var c := _cam("Camera2D", Vector2(0, -50))
	var n: Node2D = add(body2d("Node2D", "P", Vector2(0, 0)))
	apply(n, [chain("f", [always()], [b("SmoothFollowCamera2DActuator", {"follow_speed": "20"})])])
	await frames(3)
	n.position = Vector2(300, 0)
	await seconds(1.0)
	check(vnear2(c.global_position, Vector2(300, -50), 3.0), "follows keeping its starting offset", c.global_position)
	_reset()
	lvl()
	c = _cam("Camera2D", Vector2.ZERO)
	n = add(body2d("Node2D", "P", Vector2.ZERO))
	apply(n, [chain("f", [always()], [b("SmoothFollowCamera2DActuator", {"follow_speed": "20", "dead_zone_x": "100", "follow_pos_y": false})])])
	await frames(3)
	n.position = Vector2(80, 200)
	await seconds(0.6)
	check(vnear2(c.global_position, Vector2.ZERO, 1.0), "inside dead zone / y not followed: camera stays", c.global_position)
	n.position = Vector2(300, 200)
	await seconds(1.0)
	check(near(c.global_position.x, 200.0, 3.0) and near(c.global_position.y, 0.0, 0.5), "moves only to keep target at the dead-zone edge", c.global_position)
	_reset()
	for pos_mode in [["Left", -1.0], ["Right", 1.0], ["Center", 0.0]]:
		lvl()
		c = _cam("Camera2D", Vector2.ZERO)
		n = add(body2d("Node2D", "P", Vector2.ZERO))
		apply(n, [chain("f", [always()], [b("SmoothFollowCamera2DActuator", {"follow_speed": "50", "positioning": pos_mode[0], "position_offset_amount": "100"})])])
		await seconds(0.6)
		check(near(c.global_position.x, 100.0 * pos_mode[1], 3.0), "positioning %s puts camera at x=%d" % [pos_mode[0], int(100.0 * pos_mode[1])], c.global_position)
		_reset()

func t_SmoothFollowCamera2DActuator__rotation() -> void:
	lvl()
	var c := _cam()
	var n: Node2D = add(body2d("Node2D", "P", Vector2.ZERO))
	n.rotation = deg_to_rad(60)
	apply(n, [chain("f", [always()], [b("SmoothFollowCamera2DActuator", {"follow_rotation": true, "rotation_speed": "30"})])])
	await seconds(0.6)
	check(near(rad_to_deg(c.global_rotation), 60.0, 1.0), "follows rotation of self (blank source)", rad_to_deg(c.global_rotation))

func t_SplitScreen2DActuator__creates_views() -> void:
	for layout in ["vertical", "horizontal"]:
		lvl()
		_cam("Camera2D", Vector2(-200, 0))
		_cam("Camera2D2", Vector2(200, 0))
		var n: Node2D = add(Node2D.new())
		apply(n, [chain("s", [always()], [b("SplitScreen2DActuator", {"layout": layout})])])
		await seconds(0.3)
		var layers := get_tree().root.find_children("LogicBricksSplitScreen2D_*", "", false, false)
		check(layers.size() == 1, "one split-screen overlay (%s)" % layout, layers.size())
		if layers.size() == 1:
			var boxes: Array = layers[0].find_children("*", "SubViewportContainer", true, false)
			check(boxes.size() == 2, "two viewports", boxes.size())
			if boxes.size() == 2:
				var r0: Rect2 = boxes[0].get_global_rect()
				var r1: Rect2 = boxes[1].get_global_rect()
				if layout == "vertical":
					check(r1.position.x > r0.position.x + 10.0 and near(r0.position.y, r1.position.y, 1.0), "vertical: side by side", [r0, r1])
				else:
					check(r1.position.y > r0.position.y + 10.0 and near(r0.position.x, r1.position.x, 1.0), "horizontal: stacked", [r0, r1])
				var proxies: Array = layers[0].find_children("*", "Camera2D", true, false)
				check(proxies.size() == 2 and vnear2(proxies[0].global_position, Vector2(-200, 0), 1.0), "proxy cameras follow the source cameras", proxies.map(func(p): return p.global_position))
		_reset()
		await frames(2)

func t_ScreenShake2DActuator__shakes_and_restores() -> void:
	lvl()
	var c := _cam()
	c.offset = Vector2(5, 0)
	var n: Node2D = add(Node2D.new())
	apply(n, [chain("s", [once()], [b("ScreenShake2DActuator", {"intensity": "20", "duration": "0.3"})])])
	var moved := false
	for i in 12:
		await get_tree().process_frame
		if c.offset.distance_to(Vector2(5, 0)) > 1.0:
			moved = true
	await seconds(0.4)
	check(moved, "camera offset shakes", c.offset)
	check(vnear2(c.offset, Vector2(5, 0), 0.01), "offset returns to its resting value", c.offset)
	check(c.get_meta_list().is_empty(), "no shake state left after a normal shake", c.get_meta_list())

func t_ScreenShake2DActuator__source_freed_mid_shake() -> void:
	# e.g. an enemy shakes the screen as it dies and is freed.
	lvl()
	var c := _cam()
	var n: Node2D = add(Node2D.new())
	apply(n, [chain("s", [once()], [b("ScreenShake2DActuator", {"intensity": "20", "duration": "0.5"})])])
	await seconds(0.1)
	n.queue_free()
	await seconds(0.6)
	check(vnear2(c.offset, Vector2.ZERO, 0.01), "camera offset is restored even if the node that started the shake is freed", c.offset)
	check(not c.has_meta("_lb_shake_base_offset") and not c.has_meta("_lb_shake_base_rotation") and not c.has_meta("_lb_shake_tween"), "no stale shake state left on the camera", c.get_meta_list())


# ================= Object Shake / Flash =================
func t_ObjectShake2DActuator__types_restore() -> void:
	for st in ["translate", "rotate", "scale"]:
		lvl()
		var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
		apply(n, [chain("s", [once()], [b("ObjectShake2DActuator", {"shake_type": st, "x": ("0.2" if st == "scale" else "10"), "y": ("0.2" if st == "scale" else "10"), "rotation_degrees": "15"})])])
		var changed := false
		for i in 10:
			await get_tree().process_frame
			match st:
				"translate": changed = changed or n.position.distance_to(Vector2(0, -200)) > 0.5
				"rotate": changed = changed or absf(n.rotation) > 0.01
				"scale": changed = changed or n.scale.distance_to(Vector2.ONE) > 0.01
		await seconds(0.5)
		check(changed, "%s shakes" % st)
		check(n.position.distance_to(Vector2(0, -200)) < 0.01 and absf(n.rotation) < 0.001 and n.scale.distance_to(Vector2.ONE) < 0.001, "%s returns to rest" % st, [n.position, n.rotation, n.scale])
		_reset()

func t_ObjectShake2DActuator__moving_body() -> void:
	# A walking character is hit and shakes: it should not be pulled back to where the shake started.
	var p := player(Vector2(0, -16), [["hit", "bool", false]])
	apply(p, [chain("phys", [always()], [physics()]), walk("200"),
		chain("s", [when_var("hit")], [b("ObjectShake2DActuator", {"shake_type": "translate"}), clear_var("hit")])])
	await seconds(0.3)
	var x0: float = p.position.x
	p.hit = true
	await seconds(0.5)
	check(p.position.x > x0 + 60.0, "keeps walking through the shake (not snapped back)", [x0, p.position.x])

func t_ObjectFlash2DActuator__effects_restore() -> void:
	for eff in ["single_flash", "strobe", "color_strobe"]:
		lvl()
		var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
		n.modulate = Color(0.5, 0.5, 0.5, 1)
		apply(n, [chain("f", [once()], [b("ObjectFlash2DActuator", {"effect": eff, "color": Color(1, 0, 0, 1), "speed": "0.05"})])])
		var reddest := 0.0
		for i in 12:
			await get_tree().process_frame
			reddest = maxf(reddest, n.modulate.r - n.modulate.g)
		await seconds(1.2)
		check(reddest > 0.3, "%s tints red" % eff, reddest)
		check(n.modulate.is_equal_approx(Color(0.5, 0.5, 0.5, 1)), "%s restores modulate" % eff, n.modulate)
		_reset()

func t_ObjectFlash2DActuator__named_target() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	var other: Node2D = add(body2d("Node2D", "Other", Vector2(100, -200)))
	apply(n, [chain("f", [once()], [b("ObjectFlash2DActuator", {"object_node_name": "Other", "color": Color(0, 0, 1, 1), "speed": "0.1"})])])
	await frames(3)
	check(other.modulate.b > other.modulate.r + 0.2 and n.modulate == Color.WHITE, "flashes the named node only", [other.modulate, n.modulate])


# ================= Sprite Animation 2D =================
func _anim_sprite(n: Node) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new(); s.name = "Anim"
	var f := SpriteFrames.new()
	f.add_animation("walk"); f.set_animation_loop("walk", true); f.set_animation_speed("walk", 10)
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	for i in 4:
		f.add_frame("walk", tex)
		f.add_frame("default", tex)
	s.sprite_frames = f
	n.add_child(s)
	return s

func t_SpriteAnimation2DActuator__play_stop_pause() -> void:
	lvl()
	var n: Node2D = add(Node2D.new())
	var s := _anim_sprite(n)
	apply(n, [chain("a", [once()], [b("SpriteAnimation2DActuator", {"animation_name": "walk", "speed_scale": "2"})])])
	await frames(3)
	check(s.is_playing() and s.animation == &"walk" and near(s.speed_scale, 2.0), "play walk at speed 2 (blank target finds child)", [s.animation, s.is_playing(), s.speed_scale])
	apply(n, [chain("a", [once()], [b("SpriteAnimation2DActuator", {"mode": "pause"})])])
	await frames(3)
	var fr := s.frame
	await seconds(0.3)
	check(not s.is_playing() and s.frame == fr, "pause holds the frame", [s.is_playing(), fr, s.frame])
	apply(n, [chain("a", [once()], [b("SpriteAnimation2DActuator", {"mode": "stop", "target_node": "Anim"})])])
	await frames(3)
	check(not s.is_playing(), "stop (named target)", s.is_playing())

func t_SpriteAnimation2DActuator__always_does_not_restart() -> void:
	lvl()
	var n: Node2D = add(Node2D.new())
	var s := _anim_sprite(n)
	apply(n, [chain("a", [always()], [b("SpriteAnimation2DActuator", {"animation_name": "walk"})])])
	await seconds(0.35)
	check(s.frame >= 2, "playing every frame keeps advancing (not restarted)", s.frame)


# ================= Tween (2D) =================
func t_Tween2DActuator__property_loop_node() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("t", [once()], [b("Tween2DActuator", {"property": "position:y", "target_value": "-100", "duration": "0.3"})])])
	await seconds(0.5)
	check(near(n.position.y, -100.0, 0.5), "tweens position:y", n.position.y)
	_reset()
	lvl()
	n = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	var o: Node2D = add(body2d("Node2D", "Other", Vector2(0, -200)))
	apply(n, [chain("t", [once()], [b("Tween2DActuator", {"target_mode": "node", "target_node_name": "Other", "property": "rotation", "target_value": "1.0", "duration": "0.2"})])])
	await seconds(0.4)
	check(near(o.rotation, 1.0, 0.01) and near(n.rotation, 0.0), "node target", [o.rotation, n.rotation])
	_reset()
	lvl()
	n = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("t", [once()], [b("Tween2DActuator", {"property": "position:x", "target_value": "100", "duration": "0.2", "loop": true})])])
	var xs: Array = []
	for i in 30:
		await get_tree().process_frame
		xs.append(n.position.x)
	await seconds(0.3)
	var restarted := false
	for i in range(1, xs.size()):
		if xs[i] < xs[i - 1] - 20.0:
			restarted = true
	check(restarted, "loop repeats", xs.slice(0, 30, 5))


# ================= Save / Load 2D =================
func t_SaveLoad2DActuator__this_node() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/lbt2d_2d.json"))
	lvl()
	var n: Node2D = add(body2d("Node2D", "Hero", Vector2(10, -20)), [["coins", "int", 7], ["name_s", "String", "A"], ["save", "bool", false], ["load", "bool", false]])
	n.rotation = 0.5
	apply(n, [chain("s", [when_var("save")], [b("SaveLoad2DActuator", {"slot": "lbt2d"}), clear_var("save")]),
		chain("l", [when_var("load")], [b("SaveLoad2DActuator", {"mode": "load", "slot": "lbt2d"}), clear_var("load")])])
	n.save = true
	await frames(3)
	n.position = Vector2(500, 500); n.rotation = 2.0; n.coins = 1; n.name_s = "B"
	n.load = true
	await frames(3)
	check(vnear2(n.position, Vector2(10, -20), 0.01) and near(n.rotation, 0.5, 0.001), "restores position and rotation", [n.position, n.rotation])
	check(n.coins == 7 and n.name_s == "A", "restores variables", [n.coins, n.name_s])
	check(typeof(n.coins) == TYPE_INT, "int variable stays int", typeof(n.coins))

func t_SaveLoad2DActuator__options_group_rigid() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/lbt2db_2d.json"))
	lvl(false)
	var r: RigidBody2D = add(rigid("Crate", Vector2(0, -100)))
	r.add_to_group("crates")
	var n: Node2D = add(Node2D.new(), [["save", "bool", false], ["load", "bool", false]])
	apply(n, [chain("s", [when_var("save")], [b("SaveLoad2DActuator", {"slot": "lbt2db", "scope": "group", "target_group": "crates", "save_rotation": false}), clear_var("save")]),
		chain("l", [when_var("load")], [b("SaveLoad2DActuator", {"mode": "load", "slot": "lbt2db", "scope": "group", "target_group": "crates", "save_rotation": false, "restore_velocity": true}), clear_var("load")])])
	r.linear_velocity = Vector2(50, 0)
	await frames(2)
	n.save = true
	await frames(2)
	var saved: Vector2 = r.global_position
	r.rotation = 1.0
	await seconds(0.3)
	n.load = true
	await frames(3)
	check(r.global_position.distance_to(saved) < 5.0, "group: rigid body position restored", [saved, r.global_position])
	check(near(r.rotation, 1.0, 0.05), "save_rotation off: rotation untouched", r.rotation)
	check(near(r.linear_velocity.x, 50.0, 2.0), "restore_velocity", r.linear_velocity)


# ================= Common bricks on 2D nodes =================
func t_Common2D__visibility_modulate_property() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)))
	apply(n, [chain("v", [once()], [b("VisibilityActuator", {"action": "hide"}),
		b("ModulateActuator", {"target_node_name": "Obj", "target_modulate": "modulate", "color": Color(0, 1, 0, 1)}),
		b("PropertyActuator", {"property_name": "position:x", "value": "42"})])])
	await frames(3)
	check(not n.visible, "Visibility hides Node2D", n.visible)
	check(n.modulate.is_equal_approx(Color(0, 1, 0, 1)), "Modulate on Node2D", n.modulate)
	check(near(n.position.x, 42.0), "Property sets position:x", n.position)

func t_Common2D__transforms_and_get() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)), [["pos", "Vector2", "Vector2(0, 0)"], ["rot", "float", 0.0]])
	var o: Node2D = add(body2d("Node2D", "Other", Vector2(33, 44)))
	o.rotation = 0.7
	apply(n, [chain("t", [once()], [b("TransformsActuator", {"set_position": true, "position_x": "5", "position_y": "6", "set_rotation": true, "rotation_z": "90", "set_scale": true, "scale_x": "2", "scale_y": "3"}),
		b("GetTransformsActuator", {"target_name": "Other", "position_variable": "pos", "get_rotation": true, "rotation_variable": "rot"})])])
	await frames(3)
	check(vnear2(n.position, Vector2(5, 6), 0.01), "Transforms sets 2D position", n.position)
	check(near(absf(rad_to_deg(n.rotation)), 90.0, 0.5), "Transforms rotation (Z) on 2D", rad_to_deg(n.rotation))
	check(vnear2(n.scale, Vector2(2, 3), 0.01), "Transforms scale on 2D", n.scale)
	check(n.pos is Vector2 and vnear2(n.pos, Vector2(33, 44), 0.01), "Get Transforms reads 2D position", n.pos)
	check(near(float(n.rot), 0.7, 0.01) or near(float(n.rot), rad_to_deg(0.7), 0.1), "Get Transforms reads 2D rotation", n.rot)

func t_Common2D__audio_particles_group_message() -> void:
	lvl()
	var n: Node2D = add(body2d("Node2D", "Obj", Vector2(0, -200)), [["got", "int", 0]])
	var parts := GPUParticles2D.new(); parts.name = "Sparks"; parts.emitting = false; parts.one_shot = true
	n.add_child(parts)
	var r: Node2D = add(body2d("Node2D", "Receiver", Vector2(100, -200)), [["got", "int", 0]])
	r.add_to_group("listeners")
	apply(r, [chain("m", [b("MessageSensor", {"signal_name": "ping"})], [inc("got")])])
	ResourceSaver.save(AudioStreamWAV.new(), "user://lbt_silence.tres")
	apply(n, [chain("a", [once()], [b("ParticlesActuator", {"target_node_name": "Sparks", "action": "start"}),
		b("GroupActuator", {"mode": "add", "group_name": "tagged"}),
		b("MessageActuator", {"signal_name": "ping", "send_to": "group", "target_group": "listeners"}),
		b("Audio2DActuator", {"sound_file": "user://lbt_silence.tres", "player_type": "audiostreamplayer2d", "sound_name": "s"})])])
	await frames(4)
	check(parts.emitting, "Particles starts GPUParticles2D", parts.emitting)
	check(n.is_in_group("tagged"), "Group adds the 2D node", n.get_groups())
	check(r.got == 1, "Message reaches a 2D node in the group", r.got)
	var players := n.find_children("*", "AudioStreamPlayer2D", true, false)
	check(players.size() >= 1, "Audio 2D creates an AudioStreamPlayer2D", n.get_children().map(func(c): return c.get_class()))

func t_Common2D__mouse_hover_object() -> void:
	lvl(false)
	var a := Area2D.new(); a.name = "Button2D"; a.input_pickable = true
	var cs := CollisionShape2D.new(); var rs := RectangleShape2D.new(); rs.size = Vector2(200, 200); cs.shape = rs; a.add_child(cs)
	level.add_child(a)
	vars(a, [["hov", "int", 0]])
	apply(a, [chain("h", [b("MouseSensor", {"detection_type": "hover_object", "ignore_ui": false})], [inc("hov")])])
	var center := get_viewport().get_visible_rect().size / 2.0
	if not await _warp(center):
		check(false, "mouse warp unavailable (skipped)")
		return
	var cam: Camera2D = level.get_node("MainCam")
	a.global_position = cam.get_screen_center_position()
	await frames(6)
	var ev := InputEventMouseMotion.new(); ev.position = center + Vector2(1, 1); ev.global_position = ev.position
	Input.parse_input_event(ev)
	await frames(6)
	check(a.hov > 0, "Mouse hover object works on an Area2D", a.hov)


func t_Lookup2D__two_instances_same_child_names() -> void:
	# Two copies of an enemy, each with children "Sprite2D" and "Anim".
	# The second enemy's bricks should affect its OWN children.
	lvl()
	var e1: Node2D = add(body2d("Node2D", "Enemy1", Vector2(-100, -200)))
	var e2: Node2D = add(body2d("Node2D", "Enemy2", Vector2(100, -200)))
	var a1 := _anim_sprite(e1)
	var a2 := _anim_sprite(e2)
	apply(e2, [chain("x", [once()], [
		b("ModulateActuator", {"target_node_name": "Sprite2D", "color": Color(0, 1, 0, 1)}),
		b("SpriteAnimation2DActuator", {"target_node": "Anim", "animation_name": "walk"}),
		b("ObjectShake2DActuator", {"shake_type": "rotate", "target_node_name": "Sprite2D", "rotation_degrees": "30"}),
		b("ObjectFlash2DActuator", {"object_node_name": "Anim", "color": Color(0, 0, 1, 1), "speed": "0.2"})])])
	var rot1 := 0.0
	var rot2 := 0.0
	for i in 6:
		await get_tree().process_frame
		rot1 = maxf(rot1, absf(e1.get_node("Sprite2D").rotation))
		rot2 = maxf(rot2, absf(e2.get_node("Sprite2D").rotation))
	var s1: Sprite2D = e1.get_node("Sprite2D")
	var s2: Sprite2D = e2.get_node("Sprite2D")
	check(s2.self_modulate.g > 0.9 and s2.self_modulate.r < 0.1 and s1.self_modulate == Color.WHITE, "Modulate: own Sprite2D", {"own": s2.self_modulate, "other": s1.self_modulate})
	check(a2.is_playing() and not a1.is_playing(), "Sprite Animation 2D: own Anim", {"own": a2.is_playing(), "other": a1.is_playing()})
	check(rot2 > 0.01 and rot1 < 0.001, "Object Shake 2D: own Sprite2D", {"own": rot2, "other": rot1})
	check(a2.modulate.b > a2.modulate.r + 0.2 and a1.modulate == Color.WHITE, "Object Flash 2D: own Anim", {"own": a2.modulate, "other": a1.modulate})


func t_Lookup3D__two_instances_same_child_names() -> void:
	# Same check for common bricks on 3D copies.
	new_level3d()
	var copies: Array = []
	for i in 2:
		var e: Node3D = body3d("Node3D", "Enemy%d" % (i + 1), Vector3(i * 4, 1, 0))
		var p := GPUParticles3D.new(); p.name = "Sparks"; p.emitting = false; p.one_shot = true
		e.add_child(p)
		level.add_child(e)
		copies.append(e)
	var e1: Node3D = copies[0]
	var e2: Node3D = copies[1]
	apply(e2, [chain("x", [once()], [
		b("VisibilityActuator", {"target_node_name": "MeshInstance3D", "action": "hide"}),
		b("ParticlesActuator", {"target_node_name": "Sparks", "action": "start"}),
		b("TweenActuator", {"target_mode": "node", "target_node_name": "MeshInstance3D", "property": "position:y", "target_value": "3", "duration": "0.1"})])])
	await seconds(0.3)
	var m1: MeshInstance3D = e1.get_node("MeshInstance3D")
	var m2: MeshInstance3D = e2.get_node("MeshInstance3D")
	check(not m2.visible and m1.visible, "Visibility: own MeshInstance3D", {"own_visible": m2.visible, "other_visible": m1.visible})
	check(e2.get_node("Sparks").emitting and not e1.get_node("Sparks").emitting, "Particles: own Sparks", {"own": e2.get_node("Sparks").emitting, "other": e1.get_node("Sparks").emitting})
	check(near(m2.position.y, 3.0, 0.05) and near(m1.position.y, 0.0), "Tween (node target): own MeshInstance3D", {"own": m2.position.y, "other": m1.position.y})


# ================= 3D side of shared fixes =================
func t_Fix3D__ground_groups_jump() -> void:
	for in_group in [false, true]:
		new_level3d()
		if in_group:
			level.get_node("Floor").add_to_group("ground")
		var p: CharacterBody3D = body3d("CharacterBody3D", "P", Vector3(0, 0.5, 0))
		vars(p, [["jump", "bool", false]])
		level.add_child(p)
		apply(p, [chain("phys", [always()], [b("CharacterActuator", {"ground_groups": "ground"})]),
			chain("j", [when_var("jump")], [b("JumpActuator", {"jump_height": "2"}), clear_var("jump")])])
		await seconds(0.4)
		var y0: float = p.position.y
		p.jump = true
		var peak := y0
		for i in 40:
			await get_tree().physics_frame
			peak = maxf(peak, p.position.y)
		if in_group:
			check(peak - y0 > 1.5, "3D: floor in ground group -> jump", peak - y0)
		else:
			check(peak - y0 < 0.1, "3D: floor not in ground group -> no jump", peak - y0)
		_reset()

func t_Fix3D__screen_shake_source_freed() -> void:
	new_level3d()
	var cam: Camera3D = level.get_node("MainCamera")
	cam.h_offset = 0.25
	var n: Node3D = body3d("Node3D", "Enemy", Vector3(0, 1, 0))
	level.add_child(n)
	apply(n, [chain("s", [once()], [b("ScreenShakeActuator", {"camera_node_name": "MainCamera", "trauma": "1.0", "decay": "0.5"})])])
	await seconds(0.2)
	var shaking := not near(cam.h_offset, 0.25, 0.001) or not near(cam.v_offset, 0.0, 0.001)
	n.queue_free()
	await frames(3)
	check(shaking, "3D shake was running", [cam.h_offset, cam.v_offset])
	check(near(cam.h_offset, 0.25, 0.0001) and near(cam.v_offset, 0.0, 0.0001), "3D camera offsets restored when the shaking node is freed", [cam.h_offset, cam.v_offset])

func t_Fix3D__object_flash_own_child() -> void:
	new_level3d()
	var e1: Node3D = body3d("Node3D", "Enemy1", Vector3(-2, 1, 0))
	var e2: Node3D = body3d("Node3D", "Enemy2", Vector3(2, 1, 0))
	level.add_child(e1); level.add_child(e2)
	apply(e2, [chain("f", [once()], [b("ObjectFlashActuator", {"object_node_name": "MeshInstance3D", "color": Color(1, 0, 0, 1), "speed": "0.3"})])])
	await frames(4)
	var m1: MeshInstance3D = e1.get_node("MeshInstance3D")
	var m2: MeshInstance3D = e2.get_node("MeshInstance3D")
	check(m2.material_override != null or m2.get_surface_override_material(0) != null or m2.material_overlay != null, "3D Object Flash: flashes own mesh", [m2.material_override, m2.material_overlay])
	check(m1.material_override == null and m1.material_overlay == null and m1.get_surface_override_material(0) == null, "3D Object Flash: other copy untouched", [m1.material_override, m1.material_overlay])
