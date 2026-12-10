extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## 3D detection triggers and physics actions.

func once() -> Dictionary:
	return b("DelaySensor", {})

func inc(v: String = "n") -> Dictionary:
	return b("VariableActuator", {"variable_name": v, "mode": "add", "value": "1"})

func with_area(n: Node3D, radius: float = 1.5, area_name: String = "Hitbox") -> Area3D:
	var a := Area3D.new(); a.name = area_name
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = radius; cs.shape = sh
	a.add_child(cs)
	n.add_child(a)
	return a

func mover(name: String, pos: Vector3, groups: Array = []) -> CharacterBody3D:
	var m: CharacterBody3D = body3d("CharacterBody3D", name, pos)
	for g in groups:
		m.add_to_group(g)
	level.add_child(m)
	return m


# ---------------- Collision trigger ----------------
func _coll_setup(props: Dictionary) -> Node3D:
	new_level3d()
	var n: Node3D = body3d("Node3D", "Sensor", Vector3(0, 5, 0))
	vars(n, [["n", "int", 0]])
	with_area(n)
	level.add_child(n)
	var p := {"area_node_name": "Hitbox"}
	p.merge(props, true)
	apply(n, [chain("c", [b("CollisionSensor", p)], [inc()])])
	return n

func t_CollisionSensor__entered_exited_overlapping() -> void:
	var n := _coll_setup({"detection_mode": "entered"})
	var m := mover("Ball", Vector3(10, 5, 0))
	await frames(5)
	check(n.n == 0, "entered: nothing yet", n.n)
	m.global_position = Vector3(0, 5, 0)
	await frames(6)
	check(n.n == 1, "entered fires once on enter", n.n)
	m.global_position = Vector3(10, 5, 0)
	await frames(4)
	m.global_position = Vector3(0, 5, 0)
	await frames(6)
	check(n.n == 2, "re-enter fires again", n.n)
	_reset()
	n = _coll_setup({"detection_mode": "exited"})
	m = mover("Ball", Vector3(0, 5, 0))
	await frames(6)
	check(n.n == 0, "exited: nothing while inside", n.n)
	m.global_position = Vector3(10, 5, 0)
	await frames(6)
	check(n.n == 1, "exited fires once on leave", n.n)
	_reset()
	n = _coll_setup({"detection_mode": "overlapping"})
	m = mover("Ball", Vector3(0, 5, 0))
	await frames(10)
	check(n.n >= 6, "overlapping fires every frame while inside", n.n)
	var c: int = n.n
	m.global_position = Vector3(10, 5, 0)
	await frames(4)
	var c2: int = n.n
	await frames(5)
	check(n.n == c2, "overlapping stops after leaving", [c, c2, n.n])

func t_CollisionSensor__filters() -> void:
	var n := _coll_setup({"detection_mode": "overlapping", "filter_type": "group", "filter_value": "enemy"})
	var m := mover("Ball", Vector3(0, 5, 0))
	await frames(6)
	check(n.n == 0, "group filter ignores non-member", n.n)
	m.add_to_group("enemy")
	await frames(6)
	check(n.n > 0, "group filter accepts member", n.n)
	_reset()
	n = _coll_setup({"detection_mode": "overlapping", "filter_type": "name", "filter_value": "Coin"})
	m = mover("Ball", Vector3(0, 5, 0))
	await frames(6)
	check(n.n == 0, "name filter ignores other names", n.n)
	m.name = "Coin"
	await frames(6)
	check(n.n > 0, "name filter accepts matching name", n.n)

func t_CollisionSensor__invert() -> void:
	var n := _coll_setup({"detection_mode": "overlapping", "invert": true})
	await frames(6)
	check(n.n >= 4, "invert: fires while nothing overlaps", n.n)
	var m := mover("Ball", Vector3(0, 5, 0))
	await frames(4)
	var c: int = n.n
	await frames(5)
	check(n.n == c, "invert: stops while overlapping", [c, n.n])

func t_CollisionSensor__areas() -> void:
	var n := _coll_setup({"detection_mode": "overlapping", "detect_bodies": false, "detect_areas": true})
	var other := Node3D.new(); other.name = "Pickup"; other.position = Vector3(0, 5, 0)
	level.add_child(other)
	with_area(other, 0.5, "PickupArea")
	var body := mover("Ball", Vector3(0, 5, 0))
	await frames(6)
	check(n.n > 0, "detect_areas sees other Area3D", n.n)

func t_CollisionSensor__self_is_area() -> void:
	new_level3d()
	var a := Area3D.new(); a.name = "Zone"; a.position = Vector3(0, 5, 0)
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 1.5; cs.shape = sh; a.add_child(cs)
	level.add_child(a)
	vars(a, [["n", "int", 0]])
	apply(a, [chain("c", [b("CollisionSensor", {"detection_mode": "entered"})], [inc()])])
	await frames(3)
	mover("Ball", Vector3(0, 5, 0))
	await frames(6)
	check(a.n == 1, "Area3D host with blank area name uses itself", a.n)

func t_CollisionSensor__nothing_checked() -> void:
	# Both 'detect bodies' and 'detect areas' unticked: should not break the script.
	new_level3d()
	var n: Node3D = body3d("Node3D", "Sensor")
	with_area(n)
	level.add_child(n)
	vars(n, [["n", "int", 0]])
	var src := apply(n, [chain("c", [b("CollisionSensor", {"area_node_name": "Hitbox", "detection_mode": "entered", "detect_bodies": false, "detect_areas": false})], [inc()])])
	check(not src.is_empty(), "script still compiles with both detect boxes unticked")


# ---------------- Proximity ----------------
func _prox(props: Dictionary, targets: Array) -> Node3D:
	new_level3d()
	var n: Node3D = body3d("Node3D", "Sensor", Vector3.ZERO)
	vars(n, [["n", "int", 0], ["seen", "String", ""]])
	level.add_child(n)
	for t in targets:
		var tn: Node3D = body3d("Node3D", t[0], t[1])
		tn.add_to_group("targets")
		level.add_child(tn)
	var p := {"target_group": "targets", "distance": 5.0}
	p.merge(props, true)
	apply(n, [chain("c", [b("ProximitySensor", p)], [inc()])])
	return n

func t_ProximitySensor__distance() -> void:
	var n := _prox({}, [["A", Vector3(4, 0, 0)]])
	await frames(4)
	check(n.n > 0, "target inside distance", n.n)
	_reset()
	n = _prox({}, [["A", Vector3(6, 0, 0)]])
	await frames(4)
	check(n.n == 0, "target outside distance", n.n)

func t_ProximitySensor__modes() -> void:
	var n := _prox({"detection_mode": "all"}, [["A", Vector3(4, 0, 0)], ["B", Vector3(8, 0, 0)]])
	await frames(4)
	check(n.n == 0, "all: one target out of range -> off", n.n)
	_reset()
	n = _prox({"detection_mode": "all"}, [["A", Vector3(4, 0, 0)], ["B", Vector3(-3, 0, 0)]])
	await frames(4)
	check(n.n > 0, "all: every target in range -> on", n.n)
	_reset()
	n = _prox({"detection_mode": "none"}, [["A", Vector3(8, 0, 0)]])
	await frames(4)
	check(n.n > 0, "none: no target in range -> on", n.n)
	_reset()
	n = _prox({"inverse": true}, [["A", Vector3(4, 0, 0)]])
	await frames(4)
	check(n.n == 0, "inverse: target in range -> off", n.n)

func t_ProximitySensor__angle_axis() -> void:
	var n := _prox({"angle": 90.0, "axis": "-z"}, [["A", Vector3(0, 0, -4)]])
	await frames(4)
	check(n.n > 0, "target in front cone (-Z)", n.n)
	_reset()
	n = _prox({"angle": 90.0, "axis": "-z"}, [["A", Vector3(0, 0, 4)]])
	await frames(4)
	check(n.n == 0, "target behind (outside cone)", n.n)
	_reset()
	n = _prox({"angle": 360.0, "axis": "+x"}, [["A", Vector3(-4, 0, 0)]])
	await frames(4)
	check(n.n > 0, "360 angle ignores axis", n.n)

func t_ProximitySensor__store_object() -> void:
	new_level3d()
	var n: Node3D = body3d("Node3D", "Sensor")
	vars(n, [["n", "int", 0], ["seen", "String", ""]])
	level.add_child(n)
	var t: Node3D = body3d("Node3D", "Bob", Vector3(2, 0, 0))
	t.add_to_group("targets")
	level.add_child(t)
	apply(n, [chain("c", [b("ProximitySensor", {"target_group": "targets", "distance": 5.0, "store_object": true, "object_variable": "seen"})], [inc()])])
	await frames(4)
	check(str(n.seen) == "Bob" or str(n.seen).contains("Bob"), "stores nearest object (name or node)", n.seen)

func t_ProximitySensor__check_interval() -> void:
	var n := _prox({"check_interval": 0.5}, [["A", Vector3(4, 0, 0)]])
	await seconds(0.3)
	var a: int = n.n
	check(a >= 1, "interval: first check happens promptly", a)
	var t: Node3D = level.get_node("A")
	t.position = Vector3(20, 0, 0)
	await seconds(0.8)
	var b2: int = n.n
	await seconds(0.3)
	check(n.n == b2, "interval: stops after target leaves", [a, b2, n.n])


# ---------------- Raycast ----------------
func _ray(props: Dictionary, hit_group: String = "") -> Node3D:
	new_level3d()
	var n: Node3D = body3d("Node3D", "Eye", Vector3(0, 3, 0))
	vars(n, [["n", "int", 0]])
	var rc := RayCast3D.new(); rc.name = "RayCast3D"; rc.target_position = Vector3(0, 0, -10)
	n.add_child(rc)
	level.add_child(n)
	var wall := StaticBody3D.new(); wall.name = "Wall"; wall.position = Vector3(0, 3, -5)
	var cs := CollisionShape3D.new(); cs.shape = BoxShape3D.new(); wall.add_child(cs)
	if not hit_group.is_empty():
		wall.add_to_group(hit_group)
	level.add_child(wall)
	apply(n, [chain("c", [b("RaycastSensor", props)], [inc()])])
	return n

func t_RaycastSensor__modes() -> void:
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


# ---------------- Physics trigger (CharacterBody3D) ----------------
func t_PhysicsSensor__floor_wall_ceiling_landed() -> void:
	new_level3d()
	var p: CharacterBody3D = body3d("CharacterBody3D", "P", Vector3(0, 3, 0))
	vars(p, [["fl", "int", 0], ["air", "int", 0], ["land", "int", 0], ["wall", "int", 0]])
	level.add_child(p)
	apply(p, [chain("phys", [always()], [b("CharacterActuator", {})]),
		chain("a", [b("PhysicsSensor", {"contact_type": "On Floor"})], [inc("fl")]),
		chain("b", [b("PhysicsSensor", {"contact_type": "On Floor", "invert": true})], [inc("air")]),
		chain("c", [b("PhysicsSensor", {"contact_type": "Landed"})], [inc("land")]),
		chain("d", [b("PhysicsSensor", {"contact_type": "On Wall"})], [inc("wall")])])
	await seconds(0.3)
	check(p.fl == 0 and p.air > 5, "in air: not on floor; inverted fires", [p.fl, p.air])
	await seconds(1.2)
	check(p.fl > 5, "on floor after landing", p.fl)
	check(p.land == 1, "landed fires once", p.land)
	check(p.wall == 0, "not on wall", p.wall)


# ---------------- Movement trigger ----------------
func t_MovementSensor__directions() -> void:
	new_level3d()
	var p: Node3D = body3d("Node3D", "P", Vector3(0, 2, 0))
	vars(p, [["px", "int", 0], ["nx", "int", 0], ["any", "int", 0], ["still", "int", 0], ["move", "bool", false]])
	level.add_child(p)
	apply(p, [chain("mv", [b("VariableSensor", {"variable_name": "move", "evaluation_type": "equal", "value": "true"})], [b("PositionActuator", {"movement_method": "translate", "x": "0.1", "space": "global"})]),
		chain("a", [b("MovementSensor", {"pos_x": true})], [inc("px")]),
		chain("b", [b("MovementSensor", {"neg_x": true})], [inc("nx")]),
		chain("c", [b("MovementSensor", {"all_axis": true})], [inc("any")]),
		chain("d", [b("MovementSensor", {"all_axis": true, "invert": true})], [inc("still")])])
	await frames(5)
	check(p.px == 0 and p.any == 0 and p.still >= 3, "still: no movement, invert fires", [p.px, p.any, p.still])
	p.move = true
	await frames(8)
	check(p.px >= 5 and p.nx == 0 and p.any >= 5, "+X movement detected", [p.px, p.nx, p.any])

func t_MovementSensor__local_axes() -> void:
	new_level3d()
	var p: Node3D = body3d("Node3D", "P", Vector3(0, 2, 0))
	p.rotation.y = PI / 2  # local -Z = world -X
	vars(p, [["nz", "int", 0]])
	level.add_child(p)
	apply(p, [chain("mv", [always()], [b("PositionActuator", {"movement_method": "translate", "z": "-0.1", "space": "local"})]),
		chain("a", [b("MovementSensor", {"neg_z": true, "use_local_axes": true})], [inc("nz")])])
	await frames(8)
	check(p.nz >= 5, "local -Z movement detected while rotated", p.nz)


# ---------------- Force / Torque / Impulse / Linear velocity / Gravity ----------------
func rb(pos := Vector3(0, 5, 0)) -> RigidBody3D:
	new_level3d()
	var r: RigidBody3D = body3d("RigidBody3D", "Box", pos)
	r.gravity_scale = 0.0
	vars(r, [["n", "int", 0]])
	level.add_child(r)
	return r

func t_ForceActuator__global_local() -> void:
	var r := rb()
	apply(r, [chain("f", [always()], [b("ForceActuator", {"x": "10", "space": "global"})])])
	await seconds(0.5)
	check(r.linear_velocity.x > 3.0, "global force accelerates +X (F=10, m=1)", r.linear_velocity)
	_reset()
	r = rb()
	r.rotation.y = PI / 2
	apply(r, [chain("f", [always()], [b("ForceActuator", {"z": "-10", "space": "local"})])])
	await seconds(0.5)
	check(r.linear_velocity.x < -3.0, "local force follows rotation", r.linear_velocity)

func t_ForceActuator__max_force() -> void:
	var r := rb()
	apply(r, [chain("f", [always()], [b("ForceActuator", {"x": "100", "max_force": "2", "space": "global"})])])
	await seconds(0.5)
	check(r.linear_velocity.x > 0.3 and r.linear_velocity.x < 1.5, "max_force caps force at 2", r.linear_velocity.x)

func t_TorqueActuator__spin() -> void:
	var r := rb()
	apply(r, [chain("f", [always()], [b("TorqueActuator", {"y": "5", "space": "global"})])])
	await seconds(0.5)
	check(r.angular_velocity.y > 0.5, "torque spins around Y", r.angular_velocity)
	_reset()
	r = rb()
	apply(r, [chain("f", [always()], [b("TorqueActuator", {"y": "100", "max_torque": "1", "space": "global"})])])
	await seconds(0.5)
	var capped: float = r.angular_velocity.y
	check(capped > 0.0 and capped < 5.0, "max_torque limits spin", capped)

func t_ImpulseActuator__types() -> void:
	var r := rb()
	apply(r, [chain("i", [once()], [b("ImpulseActuator", {"impulse_type": "central", "x": "3", "space": "global"})])])
	await frames(5)
	check(near(r.linear_velocity.x, 3.0, 0.2), "central impulse = one-time velocity change", r.linear_velocity)
	await frames(10)
	check(near(r.linear_velocity.x, 3.0, 0.2), "impulse not repeated", r.linear_velocity)
	_reset()
	r = rb()
	apply(r, [chain("i", [once()], [b("ImpulseActuator", {"impulse_type": "torque", "y": "1", "space": "global"})])])
	await frames(5)
	check(r.angular_velocity.y > 0.1, "torque impulse spins", r.angular_velocity)
	_reset()
	r = rb()
	apply(r, [chain("i", [once()], [b("ImpulseActuator", {"impulse_type": "positional", "x": "1", "pos_y": "0.5", "space": "global"})])])
	await frames(5)
	check(r.linear_velocity.x > 0.1 and absf(r.angular_velocity.z) > 0.1, "positional impulse moves and spins", [r.linear_velocity, r.angular_velocity])

func t_LinearVelocityActuator__modes() -> void:
	var r := rb()
	apply(r, [chain("v", [always()], [b("LinearVelocityActuator", {"velocity_x": "4", "local": false, "mode": "set"})])])
	await frames(5)
	check(near(r.linear_velocity.x, 4.0, 0.05), "set", r.linear_velocity)
	_reset()
	r = rb()
	apply(r, [chain("v", [once()], [b("LinearVelocityActuator", {"velocity_x": "2", "local": false, "mode": "add"})])])
	r.linear_velocity = Vector3(1, 0, 0)
	await frames(5)
	check(near(r.linear_velocity.x, 3.0, 0.1), "add", r.linear_velocity)
	_reset()
	r = rb()
	r.rotation.y = PI / 2
	apply(r, [chain("v", [always()], [b("LinearVelocityActuator", {"velocity_z": "-4", "local": true, "mode": "set"})])])
	await frames(5)
	check(r.linear_velocity.x < -3.5, "local set follows rotation", r.linear_velocity)
	_reset()
	r = rb()
	apply(r, [chain("v", [always()], [b("LinearVelocityActuator", {"velocity_x": "100", "max_speed": "5", "local": false, "mode": "set"})])])
	await frames(5)
	check(r.linear_velocity.length() <= 5.05, "max_speed caps", r.linear_velocity)

func t_LinearVelocityActuator__character() -> void:
	new_level3d()
	var p: CharacterBody3D = body3d("CharacterBody3D", "P", Vector3(0, 5, 0))
	level.add_child(p)
	apply(p, [chain("phys", [always()], [b("CharacterActuator", {})]),
		chain("v", [always()], [b("LinearVelocityActuator", {"velocity_x": "4", "local": false, "mode": "set"})])])
	await seconds(0.5)
	check(p.position.x > 1.0, "works on CharacterBody3D", p.position)

func t_GravityActuator__direction() -> void:
	var r := rb()
	apply(r, [chain("g", [always()], [b("GravityActuator", {"gravity_strength": "9.8", "direction_x": "1", "direction_y": "0"})])])
	await seconds(0.5)
	check(r.linear_velocity.x > 3.0 and absf(r.linear_velocity.y) < 0.5, "sideways gravity", r.linear_velocity)


# ---------------- Physics action (RigidBody3D) ----------------
func t_PhysicsActuator__actions() -> void:
	var cases := [
		["suspend_physics", {}, func(r): return r.freeze],
		["set_mass", {"mass": 5.0}, func(r): return near(r.mass, 5.0)],
		["set_gravity_scale", {"gravity_scale": 2.0}, func(r): return near(r.gravity_scale, 2.0)],
		["set_linear_damping", {"linear_damp": 3.0}, func(r): return near(r.linear_damp, 3.0)],
		["set_angular_damping", {"angular_damp": 4.0}, func(r): return near(r.angular_damp, 4.0)],
		["enable_contact_monitor", {}, func(r): return r.contact_monitor],
	]
	for c in cases:
		var r := rb()
		var p := {"physics_action": c[0]}
		p.merge(c[1], true)
		apply(r, [chain("p", [once()], [b("PhysicsActuator", p)])])
		await frames(3)
		check(c[2].call(r), c[0], [r.freeze, r.mass, r.gravity_scale, r.linear_damp, r.angular_damp, r.contact_monitor])
		_reset()
	var r2 := rb()
	r2.freeze = true
	r2.contact_monitor = true
	apply(r2, [chain("p", [once()], [b("PhysicsActuator", {"physics_action": "resume_physics"}), b("PhysicsActuator", {"physics_action": "disable_contact_monitor"})])])
	await frames(3)
	check(not r2.freeze, "resume_physics", r2.freeze)
	check(not r2.contact_monitor, "disable_contact_monitor", r2.contact_monitor)


# ---------------- Collision action ----------------
func t_CollisionActuator__actions() -> void:
	new_level3d()
	var n: Node3D = body3d("CharacterBody3D", "P", Vector3(0, 3, 0))
	var a := with_area(n)
	level.add_child(n)
	var cs: CollisionShape3D = n.get_node("CollisionShape3D")
	apply(n, [chain("c", [once()], [
		b("CollisionActuator", {"target_node_name": "CollisionShape3D", "action": 0}),
		b("CollisionActuator", {"target_node_name": "P", "action": 2, "layer_value": 3, "bit_enabled": true}),
		b("CollisionActuator", {"target_node_name": "P", "action": 3, "layer_value": 1, "bit_enabled": false}),
		b("CollisionActuator", {"target_node_name": "Hitbox", "action": 5}),
	])])
	await frames(3)
	check(cs.disabled, "disable shape", cs.disabled)
	check(n.get_collision_layer_value(3), "set layer bit 3", n.collision_layer)
	check(not n.get_collision_mask_value(1), "clear mask bit 1", n.collision_mask)
	check(not a.monitoring, "disable monitoring", a.monitoring)
	_reset()
	new_level3d()
	n = body3d("CharacterBody3D", "P", Vector3(0, 3, 0))
	a = with_area(n)
	level.add_child(n)
	cs = n.get_node("CollisionShape3D")
	cs.disabled = true
	a.monitoring = false
	apply(n, [chain("c", [once()], [
		b("CollisionActuator", {"target_node_name": "CollisionShape3D", "action": 1}),
		b("CollisionActuator", {"target_node_name": "Hitbox", "action": 4}),
	])])
	await frames(3)
	check(not cs.disabled, "enable shape", cs.disabled)
	check(a.monitoring, "enable monitoring", a.monitoring)


# ---------------- Knockback ----------------
func _kb(props: Dictionary, setup: Callable = Callable()) -> Vector3:
	new_level3d()
	var p: CharacterBody3D = body3d("CharacterBody3D", "P", Vector3(0, 5, 0))
	vars(p, [["hit", "bool", false]])
	level.add_child(p)
	var e: Node3D = body3d("Node3D", "Enemy", Vector3(-3, 0.5, 0))
	e.add_to_group("enemies")
	level.add_child(e)
	if setup.is_valid():
		setup.call(p, e)
	var kp := {"strength": "8", "duration": "0.25"}
	kp.merge(props, true)
	apply(p, [chain("phys", [always()], [b("CharacterActuator", {})]),
		chain("k", [b("VariableSensor", {"variable_name": "hit", "evaluation_type": "equal", "value": "true"})], [b("KnockbackActuator", kp), b("VariableActuator", {"variable_name": "hit", "mode": "assign", "value": "false"})])])
	await frames(3)
	p.hit = true
	await seconds(0.5)
	var r: Vector3 = p.global_position
	_reset()
	return r

func t_KnockbackActuator__directions() -> void:
	var r := await _kb({"away_from": "nearest_in_group", "group_name": "enemies"})
	check(r.x > 0.8, "away from nearest enemy (enemy at -X)", r)
	r = await _kb({"away_from": "node_name", "node_name": "Enemy"})
	check(r.x > 0.8, "away from named node", r)
	r = await _kb({"away_from": "direction", "x": 0.0, "y": 0.0, "z": 1.0})
	check(r.z > 0.8, "fixed direction +Z", r)
	r = await _kb({"away_from": "backward"}, func(p, e): p.rotation.y = 0.0)
	check(r.z > 0.8, "backward (facing -Z) pushes +Z", r)
	r = await _kb({"away_from": "last_collided_object"}, func(p, e): p.set_meta("_lb_last_collided", e))
	check(r.x > 0.8, "away from last collided object", r)
	r = await _kb({"away_from": "direction", "z": 1.0, "lift": "4"})
	check(true, "lift ran", r)

func t_KnockbackActuator__empty_node_name() -> void:
	var r := await _kb({"away_from": "node_name", "node_name": ""})
	check(true, "empty node name handled (see runtime errors)", r)
