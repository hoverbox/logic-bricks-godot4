extends SceneTree

# Path Follow "Use Navigation": compile matrix, routing around a wall, nearest-waypoint resume.
# godot --headless --path . --script res://addons/logic_bricks/tests/test_path_navigation.gd

const PathAction = preload("res://addons/logic_bricks/bricks/actuators/3d/waypoint_path_actuator.gd")
const SteerAction = preload("res://addons/logic_bricks/bricks/actuators/3d/move_towards_actuator.gd")

func _initialize() -> void:
	call_deferred("run")

func build_source(generated: Dictionary, base: String) -> String:
	var src := "extends %s\n" % base
	src += "\n".join(generated.get("member_vars", [])) + "\n"
	src += "\n".join(generated.get("methods", [])) + "\n"
	src += "var active := true\nfunc _ready():\n\tpass\n"
	for l in generated.get("ready_code", []):
		src += "\t" + l + "\n"
	src += "func _physics_process(delta):\n\tvar _delta = delta\n"
	for l in generated.get("pre_process_code", []):
		src += "\t" + l + "\n"
	src += "\tif active:\n"
	for l in generated.actuator_code.split("\n"):
		src += "\t\t" + l + "\n"
	for l in generated.get("post_process_code", []):
		src += "\t" + l + "\n"
	return src

func compile(src: String, label: String) -> GDScript:
	var s := GDScript.new()
	s.source_code = src
	var err = s.reload()
	if err != OK:
		print(src)
	assert(err == OK, "compile failed: " + label)
	return s

func box(parent: Node, size: Vector3, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	b.add_child(mi)
	parent.add_child(b)
	b.global_position = pos

func run() -> void:
	# 1) Compile check every mode combination.
	for nav in [false, true]:
		for mode in ["loop", "ping_pong", "once", "move_to_point"]:
			for pm in ["sequential", "random"]:
				var n := CharacterBody3D.new()
				root.add_child(n)
				var a = PathAction.new()
				a.set_property("waypoints", ["0,0,0", "5,0,0"])
				a.set_property("loop_mode", mode)
				a.set_property("path_mode", pm)
				a.set_property("use_navigation", nav)
				var g = a.generate_code(n, "c0")
				compile(build_source(g, "CharacterBody3D"), "%s %s %s" % [nav, mode, pm])
				compile(build_source(g, "Node3D"), "node3d %s %s %s" % [nav, mode, pm])
				n.free()
	for tm in ["group", "vector_variable"]:
		var n := CharacterBody3D.new()
		root.add_child(n)
		var s = SteerAction.new()
		s.set_property("behavior", "path_follow")
		s.set_property("target_mode", tm)
		s.set_property("target_name", "player")
		s.set_property("target_variable", "goal")
		var g = s.generate_code(n, "c1")
		var src = build_source(g, "CharacterBody3D").replace("var active := true", "var active := true\nvar goal := Vector3.ZERO")
		compile(src, "steer " + tm)
		n.free()
	print("compile checks ok")

	# 2) Runtime: wall between enemy and waypoints.
	var level := Node3D.new()
	root.add_child(level)
	current_scene = level
	var region := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.4
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	region.navigation_mesh = nm
	level.add_child(region)
	box(region, Vector3(30, 1, 30), Vector3(0, -0.5, 0))          # floor
	box(region, Vector3(12, 3, 1), Vector3(0, 1.5, 0))            # wall across the middle
	region.bake_navigation_mesh(false)
	await physics_frame
	assert(region.navigation_mesh.get_polygon_count() > 0, "navmesh baked")

	var results := {}
	for nav in [false, true]:
		var enemy := CharacterBody3D.new()
		enemy.name = "Enemy_%s" % nav
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
		enemy.add_child(cs)
		var agent := NavigationAgent3D.new()
		agent.name = "NavigationAgent3D"
		enemy.add_child(agent)
		level.add_child(enemy)
		enemy.global_position = Vector3(0, 0, -4)
		var a = PathAction.new()
		a.set_property("waypoints", ["0,0,4", "-4,0,6"])
		a.set_property("loop_mode", "once")
		a.set_property("speed", "5")
		a.set_property("use_navigation", nav)
		var g = a.generate_code(enemy, "c0")
		enemy.set_script(compile(build_source(g, "CharacterBody3D"), "runtime"))
		enemy.set_physics_process(true)
		var reached := false
		for i in range(600):
			await physics_frame
			if Vector2(enemy.global_position.x, enemy.global_position.z).distance_to(Vector2(0, 4)) < 0.6:
				reached = true
				break
		results[nav] = reached
		print("use_navigation=%s reached waypoint behind wall: %s (pos %s)" % [nav, reached, enemy.global_position])
		enemy.queue_free()
	assert(results[false] == false, "direct mode should be blocked by the wall (sanity)")
	assert(results[true] == true, "navigation mode must route around the wall")

	# 3) Nearest-waypoint resume: reset vars like a state re-entry.
	var e2 := CharacterBody3D.new()
	var ag2 := NavigationAgent3D.new()
	ag2.name = "NavigationAgent3D"
	e2.add_child(ag2)
	level.add_child(e2)
	e2.global_position = Vector3(8, 0, 8)
	var a2 = PathAction.new()
	a2.set_property("waypoints", ["-8,0,-8", "8,0,7", "-8,0,8"])
	a2.set_property("loop_mode", "loop")
	a2.set_property("use_navigation", true)
	var g2 = a2.generate_code(e2, "c2")
	e2.set_script(compile(build_source(g2, "CharacterBody3D"), "nearest"))
	e2.set_physics_process(true)
	await physics_frame
	await physics_frame
	assert(e2.get("_wp_idx_c2") == 1, "should start at nearest waypoint (1), got %s" % e2.get("_wp_idx_c2"))
	print("nearest resume ok, idx=", e2.get("_wp_idx_c2"))
	print("ALL TESTS PASSED")
	quit(0)
