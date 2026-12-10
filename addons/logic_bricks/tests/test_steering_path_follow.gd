extends SceneTree
# Steering > Path Follow: compile matrix + corner scenarios (wall end, doorway, pillars, zigzag),
# CharacterBody3D driven by the Character Actuator, body radius at/above the navmesh bake radius,
# static and moving targets. Every run must reach the target.
# godot --headless --fixed-fps 60 --path . --script res://addons/logic_bricks/tests/test_steering_path_follow.gd
const SteerAction = preload("res://addons/logic_bricks/bricks/actuators/3d/move_towards_actuator.gd")
const CharAction = preload("res://addons/logic_bricks/bricks/actuators/3d/character_actuator.gd")

func _initialize() -> void:
	call_deferred("run")

func build_source(gens: Array, base: String) -> String:
	var src := "extends %s\n" % base
	var seen := {}
	for g in gens:
		for m in g.get("member_vars", []):
			if m.begins_with("var ") and seen.has(m):
				continue
			seen[m] = true
			src += m + "\n"
	src += "\nfunc _physics_process(delta):\n\tvar _delta = delta\n"
	for g in gens:
		for l in g.get("pre_process_code", []):
			src += "\t" + l + "\n"
	for g in gens:
		src += "\tif true:\n"
		for l in g.actuator_code.split("\n"):
			src += "\t\t" + l + "\n"
	for g in gens:
		for l in g.get("post_process_code", []):
			src += "\t" + l + "\n"
	return src

func compile(src: String, label: String) -> GDScript:
	var s := GDScript.new()
	s.source_code = src
	var err = s.reload()
	if err != OK:
		var i := 1
		for l in src.split("\n"):
			print("%4d %s" % [i, l]); i += 1
	assert(err == OK, "compile failed: " + label)
	return s

func box(parent: Node, size: Vector3, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	b.global_position = pos

func make_level(kind: String) -> Node3D:
	var level := Node3D.new()
	root.add_child(level)
	current_scene = level
	var region := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.cell_size = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	region.navigation_mesh = nm
	level.add_child(region)
	box(region, Vector3(40, 1, 40), Vector3(0, -0.5, 0))
	match kind:
		"wall_end":
			box(region, Vector3(12, 3, 1), Vector3(0, 1.5, 0))
		"doorway":
			box(region, Vector3(10, 3, 0.5), Vector3(-6.0, 1.5, 0))
			box(region, Vector3(10, 3, 0.5), Vector3(6.0, 1.5, 0))
		"pillars":
			for x in [-3, 0, 3]:
				for z in [-2, 1]:
					box(region, Vector3(1.5, 3, 1.5), Vector3(x + (1.5 if z == 1 else 0.0), 1.5, z))
		"zigzag":
			box(region, Vector3(14, 3, 0.5), Vector3(-3, 1.5, -2))
			box(region, Vector3(14, 3, 0.5), Vector3(3, 1.5, 2))
	region.bake_navigation_mesh(false)
	return level

const CASES = {
	"wall_end": [Vector3(0, 0, -4), Vector3(0, 0, 4)],
	"doorway": [Vector3(-5, 0, -4), Vector3(5, 0, 4)],
	"pillars": [Vector3(0, 0, -5), Vector3(1.5, 0, 4)],
	"zigzag": [Vector3(-6, 0, -5), Vector3(-6, 0, 5)],
}

func run_case(kind: String, radius: float, moving: bool) -> Dictionary:
	var level := make_level(kind)
	await physics_frame
	await physics_frame
	var target := CharacterBody3D.new()
	var tcs := CollisionShape3D.new()
	var tcap := CapsuleShape3D.new()
	tcap.radius = 0.4
	tcs.shape = tcap
	tcs.position.y = 1.0
	target.add_child(tcs)
	target.name = "Player"
	level.add_child(target)
	target.add_to_group("player")
	target.global_position = CASES[kind][1]
	var enemy := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	enemy.add_child(cs)
	var agent := NavigationAgent3D.new()
	agent.name = "NavigationAgent3D"
	enemy.add_child(agent)
	level.add_child(enemy)
	enemy.global_position = CASES[kind][0]
	var s = SteerAction.new()
	s.set_property("behavior", "path_follow")
	s.set_property("target_mode", "group")
	s.set_property("target_name", "player")
	s.set_property("velocity", "5.0")
	s.set_property("arrival_distance", "1.0")
	var c = CharAction.new()
	var gens = [c.generate_code(enemy, "c_char"), s.generate_code(enemy, "c_steer")]
	enemy.set_script(compile(build_source(gens, "CharacterBody3D"), kind))
	enemy.set_physics_process(true)
	var frames := 0
	var stuck := 0
	var reached := false
	var t0 := 0.0
	for i in range(900):  # 15 s
		await physics_frame
		frames += 1
		if moving:
			t0 += 1.0 / 60.0
			target.global_position = CASES[kind][1] + Vector3(sin(t0 * 0.8) * 3.0, 0, 0)
		var hv = Vector2(enemy.get_real_velocity().x, enemy.get_real_velocity().z).length()
		if i > 10 and hv < 1.0:
			stuck += 1
		var d = Vector2(enemy.global_position.x - target.global_position.x, enemy.global_position.z - target.global_position.z).length()
		if d < 1.6:
			reached = true
			break
	var r = {"reached": reached, "time": snappedf(frames / 60.0, 0.01), "slow_frames": stuck, "pos": enemy.global_position.snappedf(0.01)}
	level.queue_free()
	await physics_frame
	return r

func compile_matrix() -> void:
	for base in ["CharacterBody3D", "RigidBody3D", "Node3D"]:
		for tm in ["group", "node_name", "vector_variable"]:
			for face in [false, true]:
				for accel in ["0.0", "12.0", "accel_var"]:
					for lock_y in [true, false]:
						for clearance in ["0.3", "0", "clear_var * 2.0"]:
							var n := CharacterBody3D.new()
							root.add_child(n)
							var s = SteerAction.new()
							s.set_property("behavior", "path_follow")
							s.set_property("target_mode", tm)
							s.set_property("target_name", "player")
							s.set_property("target_variable", "goal")
							s.set_property("face_target", face)
							s.set_property("turn_speed", "180.0")
							s.set_property("acceleration", accel)
							s.set_property("lock_y_velocity", lock_y)
							s.set_property("self_terminate", true)
							s.set_property("corner_clearance", clearance)
							var g = s.generate_code(n, "c1")
							var src = build_source([g], base).replace("\nfunc _physics_process", "\nvar goal := Vector3.ZERO\nvar accel_var := 10.0\nvar clear_var := 0.2\nfunc _physics_process")
							compile(src, "%s %s face=%s accel=%s lock_y=%s clear=%s" % [base, tm, face, accel, lock_y, clearance])
							n.free()
	print("compile checks ok")

func run() -> void:
	compile_matrix()
	var ok := 0
	var total := 0
	for kind in CASES.keys():
		for radius in [0.4, 0.5, 0.6]:
			for moving in [false, true]:
				var r = await run_case(kind, radius, moving)
				total += 1
				if r.reached: ok += 1
				print("%-9s r=%.1f %-7s -> %s" % [kind, radius, "moving" if moving else "static", r])
	print("SCORE %d/%d" % [ok, total])
	assert(ok == total, "every Path Follow run must reach its target")
	print("ALL TESTS PASSED")
	quit(0)
