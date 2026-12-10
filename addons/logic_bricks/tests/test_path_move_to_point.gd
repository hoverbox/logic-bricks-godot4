extends SceneTree

# godot --headless --path . --script res://addons/logic_bricks/tests/test_path_move_to_point.gd
const PathAction = preload("res://addons/logic_bricks/bricks/actuators/3d/waypoint_path_actuator.gd")

func _initialize() -> void:
	call_deferred("run_checks")

func make_mover(curve: bool, mode: String = "move_to_point"):
	var node = Node3D.new()
	root.add_child(node)
	if curve:
		var path := Path3D.new()
		path.name = "WaypointPath3D"
		path.curve = Curve3D.new()
		path.curve.add_point(Vector3.ZERO)
		path.curve.add_point(Vector3(10, 0, 0))
		node.add_child(path)
	var action = PathAction.new()
	action.set_property("path_source", "path3d" if curve else "node_positions")
	action.set_property("waypoints", ["0,0,0", "5,0,0", "10,0,0"])
	action.set_property("loop_mode", mode)
	action.set_property("point_index", "destination")
	action.set_property("speed", "10")
	action.set_property("arrival_distance", "0.001")
	var generated = action.generate_code(node, "check_0")
	var source := "extends Node3D\nvar destination: int = 2\n" + "\n".join(generated.member_vars) + "\n"
	source += "\n".join(generated.get("methods", [])) + "\n"
	source += "func initialize_path():\n"
	for line in generated.ready_code:
		source += "\t" + line + "\n"
	source += "func step(active: bool, delta: float):\n\tvar _delta = delta\n"
	for line in generated.get("pre_process_code", []):
		source += "\t" + line + "\n"
	source += "\tif active:\n"
	for line in generated.actuator_code.split("\n"):
		source += "\t\t" + line + "\n"
	for line in generated.get("post_process_code", []):
		source += "\t" + line + "\n"
	var script := GDScript.new()
	script.source_code = source
	assert(script.reload() == OK, "Generated path action must compile: " + mode)
	node.set_script(script)
	node.initialize_path()
	return node

func run_checks() -> void:
	for curve in [false, true]:
		var node = make_mover(curve)
		node.step(false, 0.1)
		assert(node.position == Vector3.ZERO)
		for destination in [2, 0, 1, 0, 2]:
			node.destination = destination if not curve else mini(destination, 1)
			node.step(true, 0.1)
			for i in range(40):
				node.step(false, 0.1)
			var expected: float = float(node.destination) * (10.0 if curve else 5.0)
			assert(is_equal_approx(node.position.x, expected), "Must reach the requested point and stop after release")
			node.step(false, 10.0)
			assert(is_equal_approx(node.position.x, expected))
		node.destination = 0
		node.step(true, 0.1)
		node.step(false, 0.1)
		var before: float = node.position.x
		node.destination = 1 if curve else 2
		node.step(true, 0.1)
		assert(node.position.x > before and node.position.x - before <= 1.001, "Retarget from the current position")
		node.free()
		for mode in ["loop", "ping_pong", "once"]:
			node = make_mover(curve, mode)
			node.free()
	print("Path Follow Move to Point checks passed")
	quit(0)
