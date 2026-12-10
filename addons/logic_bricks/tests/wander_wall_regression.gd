# Run from a project with the addon installed:
# godot --headless --path . --script res://addons/logic_bricks/tests/wander_wall_regression.gd
extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene = Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var body = CharacterBody3D.new()
	var shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	scene.add_child(body)
	var wall = StaticBody3D.new()
	var wall_shape = CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	wall.add_child(wall_shape)
	scene.add_child(wall)
	wall.position.x = 1.1
	var brick = load("res://addons/logic_bricks/bricks/actuators/3d/move_towards_actuator.gd").new()
	brick.properties["behavior"] = "wander"
	brick.properties["wander_amount"] = "0.0"
	brick.properties["wander_frequency"] = "10.0"
	var generated = brick.generate_code(body, "test")
	var script = GDScript.new()
	script.source_code = "extends CharacterBody3D\n" + "\n".join(generated.member_vars) + "\nfunc step(_delta: float):\n\t" + generated.actuator_code.replace("\n", "\n\t")
	assert(script.reload() == OK, "Generated 3D Wander must compile")
	body.set_script(script)
	await physics_frame
	await process_frame
	body.set("_steer_wander_dir_test", Vector3.RIGHT)
	body.set("_steer_wander_timer_test", 10.0)
	body.call("step", 0.1)
	assert(body.velocity.x < 0.0, "A wall must turn Wander away before its timer expires")
	body.call("step", 0.1)
	assert(body.velocity.x < 0.0, "Moving away must not trigger another reversal")
	wall.position = Vector3(0.0, -1.0, 0.0)
	wall_shape.shape.size = Vector3(20.0, 1.0, 20.0)
	await physics_frame
	await process_frame
	body.set("_steer_wander_dir_test", Vector3.RIGHT)
	body.call("step", 0.1)
	assert(body.velocity.x > 0.0, "A floor must not reverse horizontal Wander")

	var body2 = CharacterBody2D.new()
	var shape2 = CollisionShape2D.new()
	shape2.shape = RectangleShape2D.new()
	shape2.shape.size = Vector2(10.0, 10.0)
	body2.add_child(shape2)
	scene.add_child(body2)
	var wall2 = StaticBody2D.new()
	var wall_shape2 = CollisionShape2D.new()
	wall_shape2.shape = RectangleShape2D.new()
	wall_shape2.shape.size = Vector2(10.0, 100.0)
	wall2.add_child(wall_shape2)
	scene.add_child(wall2)
	wall2.position.x = 11.0
	var brick2 = load("res://addons/logic_bricks/bricks/actuators/2d/move_towards_2d_actuator.gd").new()
	brick2.properties["behavior"] = "wander"
	brick2.properties["wander_amount"] = "0.0"
	brick2.properties["wander_frequency"] = "10.0"
	var generated2 = brick2.generate_code(body2, "test")
	var script2 = GDScript.new()
	script2.source_code = "extends CharacterBody2D\n" + "\n".join(generated2.member_vars) + "\nfunc step(_delta: float):\n\t" + generated2.actuator_code.replace("\n", "\n\t")
	assert(script2.reload() == OK, "Generated 2D Wander must compile")
	body2.set_script(script2)
	await physics_frame
	await process_frame
	body2.set("_steer2_wander_dir_test", Vector2.RIGHT)
	body2.set("_steer2_wander_timer_test", 10.0)
	body2.call("step", 0.1)
	assert(body2.velocity.x < 0.0, "A 2D wall must turn Wander away")
	print("Wander wall regression passed")
	quit()
