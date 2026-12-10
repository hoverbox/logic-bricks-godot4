extends SceneTree

# Racing bricks (3.13 - 3.15): Vehicle Physics, Drift, Status Effect, surfaces,
# racing cameras, Checkpoint, Race, Race Position, Respawn, text formats,
# best times, Follow Path, engine pitch, sparks.
# godot --headless --path . --script res://addons/logic_bricks/tests/test_racing.gd

const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const LBKart = preload("res://addons/logic_bricks/runtime/kart.gd")
const LBStatus = preload("res://addons/logic_bricks/runtime/status_effect.gd")
const LBCheckpoints = preload("res://addons/logic_bricks/runtime/checkpoints.gd")
const LBRank = preload("res://addons/logic_bricks/runtime/rank.gd")
const LBFormat = preload("res://addons/logic_bricks/runtime/text_format.gd")
const LBTimer = preload("res://addons/logic_bricks/runtime/timer.gd")

var manager := Manager.new()
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		failures += 1


func brick(type: String, props: Dictionary = {}) -> Dictionary:
	return {"type": type, "properties": props}


func chain(chain_name: String, sensors: Array, actuators: Array) -> Dictionary:
	return {"name": chain_name, "sensors": sensors, "controllers": [brick("Controller", {"logic_mode": "and"})], "actuators": actuators}


func apply(base_class: String, node: Node, chains: Array, variables_code: String = "") -> bool:
	var script := GDScript.new()
	script.source_code = "extends %s\n%s" % [base_class, manager._generate_code_for_chains(node, chains, variables_code)]
	var err := script.reload()
	if err != OK:
		print(script.source_code)
		return false
	var parent := node.get_parent()
	var index := node.get_index() if parent else -1
	var transform_3d: Transform3D = node.global_transform if node is Node3D and node.is_inside_tree() else Transform3D()
	if parent:
		parent.remove_child(node)
	node.set_script(script)
	if parent:
		node.request_ready()
		parent.add_child(node)
		parent.move_child(node, index)
		if node is Node3D:
			node.global_transform = transform_3d
	return true


func frames(count: int = 3) -> void:
	for i in count:
		await physics_frame
		await process_frame


func new_level() -> Node3D:
	var level := Node3D.new()
	level.name = "Level"
	root.add_child(level)
	current_scene = level
	return level


func end_level(level: Node) -> void:
	for action in ["ui_up", "ui_down", "ui_left", "ui_right", "lb_drift", "lb_look_back", "lb_use"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	current_scene = null
	level.free()


func floor_body(parent: Node, pos: Vector3 = Vector3(0, -0.5, 0), size: Vector3 = Vector3(400, 1, 400), group: String = "") -> StaticBody3D:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	ground.add_child(shape)
	parent.add_child(ground)
	ground.position = pos
	if not group.is_empty():
		ground.add_to_group(group)
	return ground


func kart(parent: Node, kart_name: String, pos: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = kart_name
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 0.6, 1.8)
	shape.shape = box
	shape.position.y = 0.3
	body.add_child(shape)
	var mesh := Node3D.new()
	mesh.name = "Body"
	body.add_child(mesh)
	parent.add_child(body)
	body.global_position = pos
	return body


func drive_chain(props: Dictionary = {}) -> Dictionary:
	var p := {"facing_node": "Body"}
	p.merge(props, true)
	return chain("drive", [brick("AlwaysSensor")], [brick("VehiclePhysicsActuator", p)])


func ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func run() -> void:
	ensure_action("lb_drift")
	ensure_action("lb_look_back")
	ensure_action("lb_use")
	await test_compile()
	await test_driving()
	await test_drift()
	await test_status_effects()
	await test_surface()
	await test_cameras()
	await test_align_and_sparks()
	test_text_helpers()
	await test_race()
	await test_wrong_way_and_respawn()
	await test_items()
	await test_edit_object_velocity()
	await test_character_status()
	await test_timer()
	await test_engine_pitch()
	test_best_times()
	print("Logic Bricks racing checks: %s" % ("all passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures > 0 else 0)


func test_compile() -> void:
	print("Compile the racing bricks")
	var vars := "var speed: float = 0.0\nvar drifting: bool = false\nvar charge: int = 0\nvar boost_left: float = 0.0\nvar place_text: String = \"\"\nvar bag: Array = []"
	var cases := [
		["CharacterBody3D", brick("AlwaysSensor"), brick("VehiclePhysicsActuator", {"facing_node": "Body", "drift_action": "lb_drift", "store_speed_in": "speed", "store_drifting_in": "drifting", "store_charge_in": "charge", "spark_nodes": "SparkL, SparkR", "max_speed": "speed + 10"})],
		["CharacterBody3D", brick("CheckpointSensor", {"check": "finished", "laps": 3, "store_lap_in": "charge", "store_best_lap_in": "boost_left", "store_record_in": "boost_left"}), brick("RankActuator", {"store_place_in": "charge", "store_place_text_in": "place_text"})],
		["Node2D", brick("TimerSensor", {"timer_name": "level", "check": "second", "store_whole_seconds_in": "charge", "timer_node": "Manager"}), brick("RankActuator", {"rank_by": "variable", "variable_name": "charge", "highest_first": false, "store_total_text_in": "place_text"})],
		["Control", brick("TimerSensor", {"check": "running"}), brick("TimerActuator", {"action": "add_time", "seconds": "-2"})],
		["Node3D", brick("AlwaysSensor"), brick("TimerActuator", {"action": "start_stopwatch", "store_time_in": "boost_left", "store_whole_seconds_in": "charge", "store_best_lap_in": "boost_left"})],
		["Node3D", brick("AlwaysSensor"), brick("EditObjectActuator", {"edit_type": "add_object", "spawn_object": "res://x.tscn", "placement": "behind", "projectile": true, "aim": "nearest_in_group", "aim_group": "racers", "homing": true, "bounces": 2, "follow_ground": true, "hit_group": "racers", "hit_signal": "hit"})],
		["Node3D", brick("AlwaysSensor"), brick("InventoryActuator", {"inventory_variable": "bag", "action": "give_random_item", "random_items": [{"item": "A", "weight": "2", "min": "1", "max": "3"}], "odds_variable": "charge", "only_if_empty": true, "store_given_item": "place_text"})],
		["CharacterBody3D", brick("AlwaysSensor"), brick("WaypointPathActuator", {"path_source": "path3d", "drive_vehicle": true, "path_node": "RacingLine", "rubber_band": true})],
		["CharacterBody3D", brick("AlwaysSensor"), brick("CharacterActuator", {"can_move": "boost_left > 0"})],
		["Node3D", brick("StatusEffectSensor", {"effect": "stunned", "check": "ended", "store_time_left_in": "boost_left"}), brick("StatusEffectActuator", {"effect": "invincible", "target": "last_collided"})],
		["Node2D", brick("StatusEffectSensor", {"effect": "speed_up", "check": "started"}), brick("StatusEffectActuator", {"action": "remove", "effect": "slow_down", "target": "lock_on_target"})],
		["CharacterBody3D", brick("PhysicsSensor", {"contact_type": "On Floor", "floor_group": "grass", "speed_multiplier": "0.5", "grip_multiplier": "0.4"}), brick("StatusEffectActuator")],
		["Node3D", brick("PhysicsSensor", {"contact_type": "On Floor", "speed_multiplier": "0.5"}), brick("StatusEffectActuator")],
		["Camera3D", brick("AlwaysSensor"), brick("SmoothFollowCameraActuator", {"target_node_name": "Kart", "speed_fov": "15", "look_behind_action": "lb_look_back"})],
		["CharacterBody3D", brick("AlwaysSensor"), brick("SmoothFollowCameraActuator", {"camera_node_name": "Cam", "speed_fov": "10"})],
		["CharacterBody3D", brick("AlwaysSensor"), brick("ThirdPersonCameraActuator", {"speed_fov": "12", "look_behind_action": "lb_look_back"})],
	]
	for case in cases:
		var node: Node = ClassDB.instantiate(case[0])
		check(apply(case[0], node, [chain("c", [case[1]], [case[2]])], vars), "%s + %s %s" % [case[1].type, case[2].type, case[2].properties])
		node.free()


func test_driving() -> void:
	print("Vehicle Physics")
	var level := new_level()
	floor_body(level)
	var car := kart(level, "Kart", Vector3(0, 0.1, 0))
	check(apply("CharacterBody3D", car, [drive_chain({"max_speed": "20", "acceleration": "40"})], "var speed: float = 0.0"), "applies")
	await frames(10)
	Input.action_press("ui_up")
	await frames(90)
	check(LBKart.speed(car) > 15.0, "gas: reaches near top speed (%.1f)" % LBKart.speed(car))
	check(LBKart.speed(car) <= 20.01, "never over Max Speed")
	check(car.global_position.z < -10.0, "drives forward (-Z) (z = %.1f)" % car.global_position.z)
	check(absf(car.global_rotation.x) < 0.001 and absf(car.global_rotation.z) < 0.001, "the body stays level")
	Input.action_press("ui_right")
	var yaw_before := car.global_rotation.y
	await frames(20)
	check(car.global_rotation.y < yaw_before - 0.3, "steer right turns right")
	Input.action_release("ui_right")
	Input.action_release("ui_up")
	Input.action_press("ui_down")
	await frames(60)
	check(LBKart.speed(car) < 0.0, "brake, then reverse (%.1f)" % LBKart.speed(car))
	check(LBKart.speed(car) >= -6.01, "reverse stays under Reverse Speed")
	Input.action_release("ui_down")
	end_level(level)

	print("Coast Friction")
	for friction in ["4.8", "20"]:
		level = new_level()
		floor_body(level)
		car = kart(level, "Kart", Vector3(0, 0.1, 0))
		check(apply("CharacterBody3D", car, [drive_chain({"max_speed": "20", "acceleration": "60", "coast_friction": friction})]), "applies (coast %s)" % friction)
		await frames(10)
		Input.action_press("ui_up")
		await frames(60)
		Input.action_release("ui_up")
		await frames(60)  # about one second with no pedal
		if friction == "20":
			check(absf(LBKart.speed(car)) < 0.5, "high Coast Friction stops within a second (%.1f)" % LBKart.speed(car))
		else:
			check(LBKart.speed(car) > 10.0, "low Coast Friction keeps rolling (%.1f)" % LBKart.speed(car))
		end_level(level)

	print("Can Drive + Timer countdown")
	level = new_level()
	floor_body(level)
	car = kart(level, "Kart", Vector3(0, 0.1, 0))
	check(apply("CharacterBody3D", car, [
		drive_chain({"can_drive": "can_drive"}),
		chain("countdown", [brick("DelaySensor", {"delay": "0"})], [brick("TimerActuator", {"timer_name": "start", "action": "start_countdown", "seconds": "2"})]),
		chain("ticks", [brick("TimerSensor", {"timer_name": "start", "check": "second", "store_whole_seconds_in": "count"})], [brick("VariableActuator", {"variable_name": "ticks", "mode": "add", "value": "1"})]),
		chain("go", [brick("TimerSensor", {"timer_name": "start", "check": "finished"})], [brick("VariableActuator", {"variable_name": "can_drive", "mode": "assign", "value": "true"})]),
	], "var can_drive: bool = false\nvar count: int = 0\nvar ticks: int = 0"), "applies")
	Input.action_press("ui_up")
	await frames(30)
	check(absf(LBKart.speed(car)) < 0.01, "can't drive while Can Drive is false")
	check(int(car.get("count")) == 2, "Timer Each Second shows 2 first (%d)" % int(car.get("count")))
	await frames(100)
	check(int(car.get("ticks")) == 2, "Each Second fires for 2 and 1 (%d)" % int(car.get("ticks")))
	check(bool(car.get("can_drive")), "Timer Finished sets can_drive")
	await frames(30)
	check(LBKart.speed(car) > 5.0, "drives after the countdown")
	end_level(level)


func test_drift() -> void:
	print("Drift")
	var level := new_level()
	floor_body(level)
	var car := kart(level, "Kart", Vector3(0, 0.1, 0))
	var chains := [
		drive_chain({"drift_action": "lb_drift", "charge_time": "0.3", "acceleration": "60"}),
		# Without a Drift trigger: the mini-turbo is a Boost that starts, and the charge is a variable.
		chain("released", [brick("StatusEffectSensor", {"effect": "speed_up", "check": "started"})], [brick("VariableActuator", {"variable_name": "releases", "mode": "add", "value": "1"})]),
		chain("charged", [brick("VariableSensor", {"variable_name": "charge", "evaluation_type": "greater_or_equal", "value": "2"})], [brick("VariableActuator", {"variable_name": "charged_frames", "mode": "add", "value": "1"})]),
	]
	chains[0]["actuators"][0]["properties"]["store_charge_in"] = "charge"
	check(apply("CharacterBody3D", car, chains, "var charge: int = 0\nvar releases: int = 0\nvar charged_frames: int = 0"), "applies")
	await frames(5)
	Input.action_press("ui_up")
	await frames(60)
	Input.action_press("lb_drift")
	await frames(2)
	check(car.velocity.y > 0.5 or not car.is_on_floor(), "pressing drift hops")
	Input.action_press("ui_left")
	await frames(10)
	check(LBKart.is_drifting(car), "steering while held starts a drift")
	await frames(70)
	check(LBKart.charge_level(car) >= 2, "charge builds while drifting (level %d)" % LBKart.charge_level(car))
	Input.action_release("lb_drift")
	await frames(3)
	check(not LBKart.is_drifting(car), "letting go ends the drift")
	check(LBStatus.is_active(car, "speed_up"), "a charged drift gives a mini-turbo Boost")
	check(int(car.get("releases")) == 1, "Status Effect (Boost, Started) fires once on release (%d)" % int(car.get("releases")))
	check(int(car.get("charged_frames")) > 0, "Compare Variable on the stored charge sees level 2+")
	end_level(level)


func test_status_effects() -> void:
	print("Status Effect")
	var level := new_level()
	var node := Node3D.new()
	node.name = "Thing"
	level.add_child(node)
	check(LBStatus.apply(node, "speed_up", 0.5, 0.5), "apply boost")
	check(LBStatus.is_active(node, "speed_up"), "boost active")
	LBStatus.apply(node, "speed_up", 0.2, 0.2, "refresh")
	check(is_equal_approx(LBStatus.strength(node, "speed_up"), 0.5) and LBStatus.time_left(node, "speed_up") > 0.4, "refresh keeps the stronger and the longer")
	LBStatus.apply(node, "speed_up", 0.2, 0.2, "replace")
	check(is_equal_approx(LBStatus.strength(node, "speed_up"), 0.2) and LBStatus.time_left(node, "speed_up") <= 0.21, "replace uses the new values")
	LBStatus.apply(node, "invincible", 1.0)
	check(not LBStatus.apply(node, "stunned", 1.0), "spin out is blocked while invincible")
	LBStatus.remove(node, "invincible")
	LBStatus.apply(node, "stunned", 1.0)
	check(not LBStatus.is_active(node, "speed_up"), "spin out ends a boost")
	node.free()

	var car := kart(level, "Kart", Vector3(0, 0.1, 0))
	floor_body(level)
	var chains := [
		drive_chain({"acceleration": "60"}),
		chain("started", [brick("StatusEffectSensor", {"effect": "speed_up", "check": "started"})], [brick("VariableActuator", {"variable_name": "starts", "mode": "add", "value": "1"})]),
		chain("ended", [brick("StatusEffectSensor", {"effect": "speed_up", "check": "ended"})], [brick("VariableActuator", {"variable_name": "ends", "mode": "add", "value": "1"})]),
		chain("active", [brick("StatusEffectSensor", {"effect": "speed_up", "check": "active", "store_time_left_in": "left"})], [brick("VariableActuator", {"variable_name": "active_frames", "mode": "add", "value": "1"})]),
	]
	check(apply("CharacterBody3D", car, chains, "var starts: int = 0\nvar ends: int = 0\nvar active_frames: int = 0\nvar left: float = 0.0"), "trigger applies")
	await frames(3)
	Input.action_press("ui_up")
	await frames(90)
	var cruising := LBKart.speed(car)
	LBStatus.apply(car, "speed_up", 0.5, 0.5)
	await frames(15)
	check(LBKart.speed(car) > cruising + 3.0, "boost raises the speed (%.1f -> %.1f)" % [cruising, LBKart.speed(car)])
	check(int(car.get("starts")) == 1, "Started fires once")
	check(int(car.get("active_frames")) > 5 and float(car.get("left")) > 0.0, "Active every frame, stores time left")
	await frames(40)
	check(int(car.get("ends")) == 1, "Ended fires once when it runs out (%d)" % int(car.get("ends")))
	LBStatus.apply(car, "stunned", 1.0)
	await frames(20)
	check(absf(angle_difference(car.get_node("Body").global_rotation.y, car.global_rotation.y)) > 0.3, "spin out spins the mesh only")
	await frames(10)
	check(LBKart.speed(car) < cruising - 3.0, "spin out slows the kart")
	end_level(level)


func test_surface() -> void:
	print("Surface Check speed and grip")
	var level := new_level()
	floor_body(level, Vector3(0, -0.5, 0), Vector3(400, 1, 400), "grass")
	var car := kart(level, "Kart", Vector3(0, 0.1, 0))
	var chains := [
		drive_chain({"acceleration": "60"}),
		chain("grass", [brick("PhysicsSensor", {"contact_type": "On Floor", "floor_group": "grass", "speed_multiplier": "0.5"})], [brick("VariableActuator", {"variable_name": "on_grass", "mode": "assign", "value": "true"})]),
	]
	check(apply("CharacterBody3D", car, chains, "var on_grass: bool = false"), "applies")
	await frames(3)
	Input.action_press("ui_up")
	await frames(100)
	check(bool(car.get("on_grass")), "Floor Group finds the grass")
	check(LBKart.speed(car) <= 10.5 and LBKart.speed(car) > 7.0, "grass halves the top speed (%.1f)" % LBKart.speed(car))
	end_level(level)


func test_cameras() -> void:
	print("Racing cameras")
	var level := new_level()
	floor_body(level)
	var car := kart(level, "Kart", Vector3(0, 0.1, 0))
	var cam := Camera3D.new()
	cam.name = "Cam"
	level.add_child(cam)
	cam.global_position = Vector3(0, 3, 6)
	cam.fov = 70.0
	apply("CharacterBody3D", car, [drive_chain({"acceleration": "60"})])
	check(apply("Camera3D", cam, [chain("follow", [brick("AlwaysSensor")], [brick("SmoothFollowCameraActuator", {"target_node_name": "Kart", "speed_fov": "20", "look_behind_action": "lb_look_back", "follow_speed": "50"})])]), "applies")
	await frames(5)
	Input.action_press("ui_up")
	await frames(90)
	check(cam.fov > 82.0, "FOV widens with speed (%.1f)" % cam.fov)
	var behind := cam.global_position.z - car.global_position.z
	Input.action_press("lb_look_back")
	await frames(3)
	var front := cam.global_position.z - car.global_position.z
	check(behind > 3.0 and front < -3.0, "Look Behind swings to the front (%.1f -> %.1f)" % [behind, front])
	Input.action_release("lb_look_back")
	await frames(3)
	check(cam.global_position.z - car.global_position.z > 3.0, "and back again")
	end_level(level)


func test_align_and_sparks() -> void:
	print("Align To Ground and drift sparks")
	var level := new_level()
	var ramp := floor_body(level, Vector3(0, -0.5, 0), Vector3(40, 1, 400))
	ramp.rotation.x = deg_to_rad(10.0)  # uphill toward -Z
	var car := kart(level, "Kart", Vector3(0, 0.6, 0))
	var spark := CPUParticles3D.new()
	spark.name = "Spark"
	spark.emitting = false
	car.add_child(spark)
	check(apply("CharacterBody3D", car, [drive_chain({"drift_action": "lb_drift", "spark_nodes": "Spark", "charge_time": "0.2", "acceleration": "60"})]), "applies")
	await frames(60)
	var mesh_up: Vector3 = car.get_node("Body").global_basis.y.normalized()
	check(mesh_up.angle_to(ramp.global_basis.y) < deg_to_rad(3.0), "the mesh tilts to the slope (%.1f deg off)" % rad_to_deg(mesh_up.angle_to(ramp.global_basis.y)))
	check(car.global_basis.y.angle_to(Vector3.UP) < 0.001, "the body stays upright")
	ramp.rotation.x = 0.0
	car.global_position = Vector3(0, 0.6, 0)
	await frames(10)
	Input.action_press("ui_up")
	await frames(60)
	Input.action_press("lb_drift")
	await frames(2)
	Input.action_press("ui_right")
	await frames(20)
	check(not spark.emitting or LBKart.charge_level(car) >= 1, "sparks wait for a charge")
	await frames(40)
	check(spark.emitting, "sparks emit once charged (level %d)" % LBKart.charge_level(car))
	check(spark.color.is_equal_approx(Color(0.85, 0.3, 1.0)) if LBKart.charge_level(car) == 3 else spark.color.is_equal_approx(Color(1.0, 0.55, 0.1)), "spark colour follows the level")
	Input.action_release("lb_drift")
	await frames(3)
	check(not spark.emitting, "sparks stop when the drift ends")
	end_level(level)


func test_text_helpers() -> void:
	print("Text formats")
	check(LBFormat.time(83.4561) == "01:23.456", "format_time 83.456 -> %s" % LBFormat.time(83.4561))
	check(LBFormat.time(-1) == "--:--.---", "format_time with no time yet")
	check(LBFormat.ordinal(1) == "1st" and LBFormat.ordinal(2) == "2nd" and LBFormat.ordinal(3) == "3rd" and LBFormat.ordinal(4) == "4th", "ordinals 1-4")
	check(LBFormat.ordinal(11) == "11th" and LBFormat.ordinal(12) == "12th" and LBFormat.ordinal(22) == "22nd", "ordinals 11, 12, 22")
	for case in [["Label", "time", "lap_time", "01:23.456"], ["Label", "ordinal", "place", "2nd"], ["Label", "whole_number", "speed", "18"]]:
		var label := Label.new()
		label.name = "Hud"
		var holder := Node3D.new()
		var level := new_level()
		level.add_child(label)
		level.add_child(holder)
		var ok := apply("Node3D", holder, [chain("t", [brick("AlwaysSensor")], [brick("TextActuator", {"target_node_name": "Hud", "mode": "variable", "variable_name": case[2], "format": case[1]})])], "var lap_time: float = 83.456\nvar place: int = 2\nvar speed: float = 17.6")
		holder._process(0.016)
		check(ok and label.text == case[3], "Text Format %s -> %s (%s)" % [case[1], case[3], label.text])
		end_level(level)


func track(level: Node3D) -> void:
	floor_body(level)
	var cps := Node3D.new()
	cps.name = "Checkpoints"
	level.add_child(cps)
	var points := [Vector3(-30, 0, 0), Vector3(0, 0, -30), Vector3(30, 0, 0), Vector3(0, 0, 30)]
	for i in points.size():
		var a := Area3D.new()
		a.name = "CP%d" % i
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(16, 6, 16)
		shape.shape = box
		a.add_child(shape)
		cps.add_child(a)
		a.global_position = points[i]
	var path := Path3D.new()
	path.name = "RacingLine"
	var curve := Curve3D.new()
	for p in [Vector3(-30, 0, 30), Vector3(-30, 0, -30), Vector3(30, 0, -30), Vector3(30, 0, 30), Vector3(-30, 0, 30)]:
		curve.add_point(p)
	path.curve = curve
	level.add_child(path)


func test_race() -> void:
	print("Checkpoint, Rank, Path Follow driving Vehicle Physics")
	var level := new_level()
	track(level)
	var racers: Array = []
	for i in 3:
		var car := kart(level, "Kart%d" % i, Vector3(-30 + (i - 1) * 3.0, 0.1, 8 + i * 3.0))
		car.add_to_group("racers")
		if i == 0:
			car.add_to_group("player")
		racers.append(car)
	var vars := "var place: int = 0\nvar place_text: String = \"\"\nvar of_text: String = \"\"\nvar passed: int = 0\nvar cp_number: int = -1\nvar laps_done: int = 0\nvar finished: int = 0\nvar lap: int = 0\nvar best: float = 0.0\nvar total: float = 0.0\nvar lap_time: float = 0.0"
	for i in racers.size():
		var chains := [
			drive_chain({"max_speed": "16", "acceleration": "30", "turn_rate": "140"}),
			chain("ai", [brick("AlwaysSensor")], [brick("WaypointPathActuator", {"path_source": "path3d", "drive_vehicle": true, "path_node": "RacingLine", "lane_offset": str((i - 1) * 1.5), "speed_variation": "0.0", "look_ahead": "7"})]),
			chain("cp", [brick("CheckpointSensor", {"check": "passed", "laps": 2, "store_number_in": "cp_number"})], [brick("VariableActuator", {"variable_name": "passed", "mode": "add", "value": "1"})]),
		]
		if i == 0:
			chains.append_array([
				chain("pos", [brick("AlwaysSensor")], [brick("RankActuator", {"group": "racers", "store_place_in": "place", "store_place_text_in": "place_text", "store_total_text_in": "of_text"})]),
				chain("lapdone", [brick("CheckpointSensor", {"check": "lap_complete", "laps": 2, "store_lap_in": "lap", "store_best_lap_in": "best", "store_total_time_in": "total", "store_lap_time_in": "lap_time"})], [brick("VariableActuator", {"variable_name": "laps_done", "mode": "add", "value": "1"})]),
				chain("fin", [brick("CheckpointSensor", {"check": "finished", "laps": 2})], [brick("VariableActuator", {"variable_name": "finished", "mode": "add", "value": "1"})]),
			])
		check(apply("CharacterBody3D", racers[i], chains, vars), "kart %d applies" % i)
	var player: CharacterBody3D = racers[0]
	var done := 0
	for i in 3000:
		await frames(1)
		var all_done := true
		for car in racers:
			if not LBCheckpoints.is_finished(car):
				all_done = false
		if all_done:
			done = i
			break
	check(done > 0, "every kart finishes 2 laps (%d frames)" % done)
	await frames(2)
	check(int(player.get("laps_done")) == 2, "Lap Complete fires once per lap (%d)" % int(player.get("laps_done")))
	check(int(player.get("passed")) == 8, "Passed fires for every checkpoint, in order (%d)" % int(player.get("passed")))
	check(int(player.get("cp_number")) == 0, "stores the checkpoint number (finish line = 0)")
	check(int(player.get("finished")) == 1, "Finished fires once")
	var places := []
	for car in racers:
		places.append(LBRank.place(car, "racers"))
	places.sort()
	check(places == [1, 2, 3], "Rank by progress gives 1, 2, 3 (%s)" % [places])
	check(LBRank.place(player, "racers") == LBCheckpoints.finish_place(player), "the finished ranking follows the finish order")
	check(str(player.get("place_text")) == LBFormat.ordinal(LBRank.place(player, "racers")) and str(player.get("of_text")) == "of 3", "Rank stores %s %s" % [player.get("place_text"), player.get("of_text")])
	check(float(player.get("best")) > 5.0 and float(player.get("total")) > float(player.get("best")), "lap timer: best %.2f, total %.2f" % [float(player.get("best")), float(player.get("total"))])
	check(LBCheckpoints.record_lap(player) < 0.0, "AI-driven karts don't set records")
	end_level(level)

	print("Rank by a variable")
	level = new_level()
	var scores := [5, 12, 8]
	var members: Array = []
	for i in 3:
		var n := Node3D.new()
		n.name = "P%d" % i
		level.add_child(n)
		n.add_to_group("players")
		apply("Node3D", n, [chain("rank", [brick("AlwaysSensor")], [brick("RankActuator", {"group": "players", "rank_by": "variable", "variable_name": "score", "store_place_in": "place"})])], "var score: int = %d\nvar place: int = 0" % scores[i])
		members.append(n)
	await frames(2)
	check(int(members[1].get("place")) == 1 and int(members[2].get("place")) == 2 and int(members[0].get("place")) == 3, "highest score is 1st")
	end_level(level)

	print("Rubber-banding")
	level = new_level()
	track(level)
	var human := kart(level, "Human", Vector3(-30, 0.1, -10))
	human.add_to_group("racers")
	human.add_to_group("player")
	var ai := kart(level, "AI", Vector3(-30, 0.1, 12))
	ai.add_to_group("racers")
	apply("CharacterBody3D", human, [chain("cp", [brick("CheckpointSensor", {"check": "passed"})], [brick("VariableActuator", {"variable_name": "x", "mode": "assign", "value": "1"})])], "var x: int = 0")
	apply("CharacterBody3D", ai, [drive_chain(), chain("cp", [brick("CheckpointSensor", {"check": "passed"})], [brick("StatusEffectActuator", {"action": "clear_all"})]), chain("ai", [brick("AlwaysSensor")], [brick("WaypointPathActuator", {"path_source": "path3d", "drive_vehicle": true, "path_node": "RacingLine", "rubber_band": true, "rubber_band_strength": "0.3", "speed_variation": "0"})])])
	await frames(20)
	check(LBRank.place(ai, "racers") == 2, "AI is behind the player")
	check(LBKart.rubber_band(ai, "racers", "player", 0.3) > 0.05, "so it gets extra top speed (%.2f)" % LBKart.rubber_band(ai, "racers", "player", 0.3))
	end_level(level)


func test_wrong_way_and_respawn() -> void:
	print("Wrong Way and Teleport > Last Checkpoint")
	var level := new_level()
	track(level)
	var car := kart(level, "Kart", Vector3(-30, 0.1, -6))
	check(apply("CharacterBody3D", car, [
		drive_chain(),
		chain("wrong", [brick("CheckpointSensor", {"check": "wrong_way"})], [brick("VariableActuator", {"variable_name": "wrong", "mode": "assign", "value": "true"})]),
		chain("respawn", [brick("InputMapSensor", {"action_name": "lb_use", "input_mode": "just_pressed"})], [brick("TeleportActuator", {"mode": "last_checkpoint", "checkpoints_node": "Checkpoints", "move_camera": false})]),
	], "var wrong: bool = false"), "applies")
	await frames(10)
	Input.action_press("ui_down")
	await frames(120)
	check(bool(car.get("wrong")), "driving backwards is Wrong Way")
	Input.action_release("ui_down")
	car.global_position = Vector3(10, 0.1, 20)
	car.rotation.y = 1.0
	await frames(2)
	Input.action_press("lb_use")
	await frames(2)
	Input.action_release("lb_use")
	var forward := -car.global_basis.z
	check(car.global_position.distance_to(Vector3(-30, 0.5, 0)) < 1.0, "back on the last checkpoint passed (%s)" % car.global_position)
	check(forward.dot(Vector3(0, 0, -1).normalized().slerp(Vector3(1, 0, -1).normalized(), 0.5)) > 0.8 or forward.dot((Vector3(0, 0, -30) - Vector3(-30, 0, 0)).normalized()) > 0.95, "facing along the track")
	check(absf(LBKart.speed(car)) < 0.01, "and stopped")
	end_level(level)


func test_engine_pitch() -> void:
	print("Engine pitch from a variable")
	var wav := AudioStreamWAV.new()
	wav.data = PackedByteArray()
	wav.data.resize(4410)
	ResourceSaver.save(wav, "user://lb_test_tone.tres")
	var level := new_level()
	var node := Node3D.new()
	node.name = "Engine"
	level.add_child(node)
	check(apply("Node3D", node, [chain("engine", [brick("AlwaysSensor")], [brick("SoundActuator", {"sound_file": "user://lb_test_tone.tres", "loop": true, "play_mode": "ignore_if_playing", "pitch_variable": "speed", "pitch_at_zero": "0.8", "pitch_at_max": "2.0", "variable_max": "20"})])], "var speed: float = 0.0"), "applies")
	await frames(2)
	var players := node.find_children("*", "AudioStreamPlayer", true, false)
	check(players.size() == 1 and is_equal_approx((players[0] as AudioStreamPlayer).pitch_scale, 0.8), "idle pitch 0.8")
	node.set("speed", 10.0)
	await frames(2)
	check(players.size() == 1 and is_equal_approx((players[0] as AudioStreamPlayer).pitch_scale, 1.4), "half speed -> 1.4 (%.2f)" % (players[0] as AudioStreamPlayer).pitch_scale)
	node.set("speed", 40.0)
	await frames(2)
	check(is_equal_approx((players[0] as AudioStreamPlayer).pitch_scale, 2.0), "capped at Pitch At Max")
	end_level(level)


func test_best_times() -> void:
	print("Save/Load > Best Times")
	LBCheckpoints.records = {"res://track.tscn:Checkpoints": {"best_lap": 31.5, "best_total": 99.0}}
	var node := Node3D.new()
	root.add_child(node)
	check(apply("Node3D", node, [chain("save", [brick("AlwaysSensor")], [brick("SaveLoadActuator", {"mode": "save", "scope": "best_times", "slot": "lbtest"})])]), "save applies")
	node._process(0.016)
	LBCheckpoints.records = {"res://track.tscn:Checkpoints": {"best_lap": 35.0}}
	var loader := Node3D.new()
	root.add_child(loader)
	check(apply("Node3D", loader, [chain("load", [brick("AlwaysSensor")], [brick("SaveLoadActuator", {"mode": "load", "scope": "best_times", "slot": "lbtest"})])]), "load applies")
	loader._process(0.016)
	check(is_equal_approx(float(LBCheckpoints.records["res://track.tscn:Checkpoints"]["best_lap"]), 31.5) and is_equal_approx(float(LBCheckpoints.records["res://track.tscn:Checkpoints"]["best_total"]), 99.0), "loads saved best times; the faster time wins")
	node.free()
	loader.free()
	LBCheckpoints.records = {}


func make_item_scene() -> String:
	var item := Node3D.new()
	item.name = "Shell"
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	item.add_child(mesh)
	mesh.owner = item
	var packed := PackedScene.new()
	packed.pack(item)
	ResourceSaver.save(packed, "user://lb_test_shell.tscn")
	item.free()
	return "user://lb_test_shell.tscn"


func test_items() -> void:
	print("Inventory > Give Random Item")
	var level := new_level()
	var holder := Node3D.new()
	level.add_child(holder)
	var table := [{"item": "Banana", "weight": "1", "min": "1", "max": "3"}, {"item": "Star", "weight": "1", "min": "6", "max": ""}]
	check(apply("Node3D", holder, [chain("give", [brick("InputMapSensor", {"action_name": "lb_use", "input_mode": "just_pressed"})], [brick("InventoryActuator", {"inventory_variable": "item", "action": "give_random_item", "slots": 1, "random_items": table, "odds_variable": "place", "only_if_empty": true, "store_given_item": "got"})])], "var item: Array = []\nvar place: int = 2\nvar got: String = \"\""), "applies")
	Input.action_press("lb_use")
	await frames(1)
	Input.action_release("lb_use")
	await frames(1)
	check(str(holder.get("got")) == "Banana" and str((holder.get("item") as Array)[0].get("item", "")) == "Banana", "the If/to range picks the row for place 2 (%s)" % holder.get("got"))
	Input.action_press("lb_use")
	await frames(1)
	Input.action_release("lb_use")
	await frames(1)
	check(str(holder.get("got")) == "" and int((holder.get("item") as Array)[0].get("count", 0)) == 1, "Only If Empty: nothing more while holding one")
	var inv: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var counts := {"A": 0, "B": 0}
	for i in 400:
		inv.clear()
		var got := preload("res://addons/logic_bricks/runtime/inventory.gd").give_random(inv, [{"item": "A", "weight": "3"}, {"item": "B", "weight": "1"}], 0.0, 1, "", false, rng)
		counts[got] += 1
	check(counts["A"] > 250 and counts["A"] < 350, "weights 3 to 1 give about 75%% (%d of 400)" % counts["A"])
	end_level(level)

	print("Edit Object > Add Object as a projectile")
	var scene_path := make_item_scene()
	level = new_level()
	floor_body(level)
	var thrower := kart(level, "Thrower", Vector3(0, 0.1, 0))
	thrower.add_to_group("racers")
	var victim := kart(level, "Victim", Vector3(6, 0.1, -20))
	victim.add_to_group("racers")
	check(apply("CharacterBody3D", thrower, [chain("fire", [brick("InputMapSensor", {"action_name": "lb_use", "input_mode": "just_pressed"})], [brick("EditObjectActuator", {"edit_type": "add_object", "spawn_object": scene_path, "placement": "in_front", "projectile": true, "projectile_speed": "40", "aim": "nearest_in_group", "aim_group": "racers", "homing": true, "hit_group": "racers", "hit_signal": "hit"})])]), "thrower applies")
	check(apply("CharacterBody3D", victim, [drive_chain(), chain("hit", [brick("MessageSensor", {"signal_name": "hit"})], [brick("StatusEffectActuator", {"effect": "stunned", "duration": "1.0"})])]), "victim applies")
	await frames(3)
	Input.action_press("lb_use")
	await frames(1)
	Input.action_release("lb_use")
	await frames(40)
	check(LBStatus.is_active(victim, "stunned"), "aimed at the nearest racer, it hits: signal -> Stunned")
	check(level.find_children("Shell*", "", false, false).is_empty(), "End On Hit removes it")
	var dropper := kart(level, "Dropper", Vector3(-10, 0.1, 0))
	apply("CharacterBody3D", dropper, [chain("drop", [brick("InputMapSensor", {"action_name": "lb_use", "input_mode": "just_pressed"})], [brick("EditObjectActuator", {"edit_type": "add_object", "spawn_object": scene_path, "placement": "behind", "spawn_distance": "3"})])])
	thrower.free()
	await frames(2)
	Input.action_press("lb_use")
	await frames(1)
	Input.action_release("lb_use")
	await frames(2)
	var dropped := level.find_children("Shell*", "", false, false)
	check(dropped.size() == 1 and (dropped[0] as Node3D).global_position.z > 2.5, "Placement Behind puts it behind")
	end_level(level)


func test_character_status() -> void:
	print("Character Physics reacts to Status Effects and Can Move")
	var level := new_level()
	floor_body(level)
	var body := kart(level, "Walker", Vector3(0, 0.1, 0))
	check(apply("CharacterBody3D", body, [
		chain("physics", [brick("AlwaysSensor")], [brick("CharacterActuator", {"can_move": "can_move"})]),
		chain("walk", [brick("AlwaysSensor")], [brick("LinearVelocityActuator", {"velocity_z": "-5"})]),
	], "var can_move: bool = true"), "applies")
	await frames(20)
	var z0 := body.global_position.z
	await frames(30)
	var normal := z0 - body.global_position.z
	LBStatus.apply(body, "speed_up", 5.0, 1.0)
	z0 = body.global_position.z
	await frames(30)
	var fast := z0 - body.global_position.z
	check(fast > normal * 1.7, "Speed Up 1.0 walks twice as far (%.2f -> %.2f)" % [normal, fast])
	LBStatus.apply(body, "stunned", 5.0)
	z0 = body.global_position.z
	await frames(30)
	check(absf(z0 - body.global_position.z) < 0.05, "Stunned can't walk")
	LBStatus.clear(body)
	body.set("can_move", false)
	z0 = body.global_position.z
	await frames(30)
	check(absf(z0 - body.global_position.z) < 0.05, "Can Move false can't walk")
	end_level(level)


func test_timer() -> void:
	print("Timer")
	var level := new_level()
	var n := Node3D.new()
	level.add_child(n)
	check(apply("Node3D", n, [
		chain("start", [brick("InputMapSensor", {"action_name": "lb_use", "input_mode": "just_pressed"})], [brick("TimerActuator", {"timer_name": "run", "action": "start_stopwatch", "store_time_in": "t", "store_best_lap_in": "best"})]),
		chain("lap", [brick("InputMapSensor", {"action_name": "lb_drift", "input_mode": "just_pressed"})], [brick("TimerActuator", {"timer_name": "run", "action": "lap"})]),
		chain("pause", [brick("InputMapSensor", {"action_name": "lb_look_back", "input_mode": "just_pressed"})], [brick("TimerActuator", {"timer_name": "run", "action": "pause"})]),
		chain("best", [brick("TimerSensor", {"timer_name": "run", "check": "new_best_lap"})], [brick("VariableActuator", {"variable_name": "bests", "mode": "add", "value": "1"})]),
	], "var t: float = 0.0\nvar best: float = 0.0\nvar bests: int = 0"), "applies")
	await press("lb_use")
	await frames(60)
	check(float(n.get("t")) > 0.9 and float(n.get("t")) < 1.1, "a stopwatch counts up, stored every frame (%.2f)" % float(n.get("t")))
	await press("lb_drift")
	await frames(30)
	await press("lb_drift")
	check(float(n.get("best")) > 0.4 and float(n.get("best")) < 0.6, "Lap keeps the best lap (%.2f)" % float(n.get("best")))
	check(int(n.get("bests")) == 2, "New Best Lap fires for each faster lap (%d)" % int(n.get("bests")))
	await press("lb_look_back")
	var paused := float(n.get("t"))
	await frames(30)
	check(is_equal_approx(float(n.get("t")), paused), "Pause stops it")
	LBTimer.add_time(n, "run", -100.0)
	check(LBTimer.time(n, "run") == 0.0, "Add Time never goes below 0")
	end_level(level)


func press(action: String) -> void:
	Input.action_press(action)
	await frames(1)
	Input.action_release(action)
	await frames(1)


func test_edit_object_velocity() -> void:
	print("Edit Object: velocity lives in the Projectile section")
	var EditObject = load("res://addons/logic_bricks/bricks/actuators/3d/edit_object_actuator.gd")
	var b = EditObject.new()
	b.set_property("edit_type", "add_object")
	var shown: Dictionary = b.get_field_visibility(null)
	check(shown.get("velocity_x", true) == false and shown.get("velocity_local", true) == false, "velocity hidden while Projectile is off")
	b.set_property("projectile", true)
	shown = b.get_field_visibility(null)
	check(shown.get("velocity_x", false) == true and shown.get("velocity_local", false) == true, "velocity shown with Projectile on")
	var old = EditObject.new()
	old.deserialize({"properties": {"edit_type": "Add Object", "spawn_object": "res://x.tscn", "velocity_z": "-12", "velocity_local": true}})
	check(bool(old.get_property("projectile")) and float(old.get_property("projectile_speed")) == 0.0, "an old brick with a velocity turns Projectile on with Speed 0")
	var plain = EditObject.new()
	plain.deserialize({"properties": {"edit_type": "Add Object", "spawn_object": "res://x.tscn"}})
	check(not bool(plain.get_property("projectile")), "an old brick without velocity stays a plain Add Object")
	# A RigidBody3D thrown by Velocity with Speed 0 keeps its physics push.
	var rb := RigidBody3D.new()
	rb.name = "Ball"
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	rb.add_child(shape)
	shape.owner = rb
	var packed := PackedScene.new()
	packed.pack(rb)
	ResourceSaver.save(packed, "user://lb_test_ball.tscn")
	rb.free()
	var level := new_level()
	var thrower := Node3D.new()
	level.add_child(thrower)
	check(apply("Node3D", thrower, [chain("throw", [brick("DelaySensor", {"delay": "0"})], [brick("EditObjectActuator", {"edit_type": "add_object", "spawn_object": "user://lb_test_ball.tscn", "projectile": true, "projectile_speed": "0", "velocity_y": "5", "velocity_z": "-8"})])]), "applies")
	await frames(3)
	var balls := level.find_children("Ball*", "RigidBody3D", false, false)
	check(balls.size() == 1 and (balls[0] as RigidBody3D).linear_velocity.z < -6.0 and not (balls[0] as RigidBody3D).freeze, "velocity throws a RigidBody3D (physics keeps it)")
	end_level(level)
