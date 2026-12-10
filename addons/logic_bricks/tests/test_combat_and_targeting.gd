extends SceneTree

# Targeted Signal Send with a value, Knockback, Lock-On (+ camera framing) and Interact.
# godot --headless --path . --script res://addons/logic_bricks/tests/test_combat_and_targeting.gd

const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const SignalSend = preload("res://addons/logic_bricks/bricks/actuators/common/message_actuator.gd")
const LBSignals = preload("res://addons/logic_bricks/runtime/signals.gd")
const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")
const ThirdPersonRig = preload("res://addons/logic_bricks/runtime/third_person_camera.gd")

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
	# set_script() on a node already in the tree would skip _ready(), so re-add it.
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
	current_scene = null
	level.free()


func area(parent: Node, area_name: String, pos: Vector3, size: float = 1.0) -> Area3D:
	var a := Area3D.new()
	a.name = area_name
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * size
	shape.shape = box
	a.add_child(shape)
	parent.add_child(a)
	a.global_position = pos
	return a


func floor_body(parent: Node) -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	ground.add_child(shape)
	parent.add_child(ground)
	ground.position = Vector3(0, -0.5, 0)


func character(parent: Node, char_name: String, pos: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = char_name
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	parent.add_child(body)
	body.global_position = pos
	return body


func run() -> void:
	print("Compile every new option")
	var cases := [
		["Node3D", "AlwaysSensor", brick("MessageActuator", {"signal_name": "hit", "send_to": "everyone", "value": "2"})],
		["Node3D", "AlwaysSensor", brick("MessageActuator", {"signal_name": "hit", "send_to": "group", "target_group": "enemies", "value": "damage"})],
		["Node3D", "AlwaysSensor", brick("MessageActuator", {"signal_name": "hit", "send_to": "node_name", "target_name": "Boss", "value": "\"fire\""})],
		["Node3D", "AlwaysSensor", brick("MessageActuator", {"signal_name": "hit", "send_to": "Last Collided Object"})],
		["Node3D", "AlwaysSensor", brick("MessageActuator", {"signal_name": "hit", "send_to": "Lock-On Target", "value": "true"})],
		["Node3D", "AlwaysSensor", brick("MessageActuator", {"signal_name": "hit", "send_to": "reply_to_sender", "value": "some text"})],
		["CharacterBody3D", "AlwaysSensor", brick("KnockbackActuator", {"away_from": "signal_sender", "strength": "speed"})],
		["CharacterBody3D", "AlwaysSensor", brick("KnockbackActuator", {"away_from": "nearest_in_group", "group_name": "enemies"})],
		["CharacterBody3D", "AlwaysSensor", brick("KnockbackActuator", {"away_from": "node_name", "node_name": "Boss", "lift": "3"})],
		["CharacterBody3D", "AlwaysSensor", brick("KnockbackActuator", {"away_from": "backward"})],
		["RigidBody3D", "AlwaysSensor", brick("KnockbackActuator", {"away_from": "direction"})],
		["CharacterBody2D", "AlwaysSensor", brick("Knockback2DActuator", {"away_from": "last_collided_object"})],
		["CharacterBody2D", "AlwaysSensor", brick("Knockback2DActuator", {"away_from": "direction"})],
		["CharacterBody3D", "AlwaysSensor", brick("LockOnActuator", {"action": "toggle", "facing_node": "Body", "marker_node": "LockMarker"})],
		["CharacterBody3D", "AlwaysSensor", brick("LockOnActuator", {"action": "next_target"})],
		["CharacterBody3D", "AlwaysSensor", brick("LockOnActuator", {"action": "release"})],
		["Node3D", "AlwaysSensor", brick("RotateTowardsActuator", {"target_mode": "Lock-On Target", "axes": "y_only", "speed": 0.0})],
		["Camera3D", "AlwaysSensor", brick("SmoothFollowCameraActuator", {"target_node_name": "Player", "frame_lock_on_target": true})],
		["CharacterBody3D", "AlwaysSensor", brick("ThirdPersonCameraActuator", {"lock_on_framing": true, "lock_on_turn_speed": 8.0})],
	]
	for case in cases:
		var node: Node = ClassDB.instantiate(case[0])
		check(apply(case[0], node, [chain("c", [brick(case[1])], [case[2]])], "var speed: float = 3.0\nvar damage: int = 2"), "%s %s" % [case[2].type, case[2].properties])
		node.free()
	for sensor in [brick("InteractSensor"), brick("InteractSensor", {"fire_when": "in_reach", "prompt_node": "Prompt"}),
			brick("LockOnSensor"), brick("LockOnSensor", {"check": "lost_target", "store_target_name_in": "target_name"}), brick("LockOnSensor", {"check": "just_locked_on"}),
			brick("MessageSensor", {"signal_name": "hit", "store_value_in": "damage"}), brick("CollisionSensor", {"detection_mode": "overlapping", "filter_type": "group", "filter_value": "enemies"})]:
		var node := Node3D.new()
		check(apply("Node3D", node, [chain("c", [sensor], [brick("VisibilityActuator")])], "var damage: int = 0\nvar target_name: String = \"\""), "%s %s" % [sensor.type, sensor.properties])
		node.free()

	print("Old Signal Send bricks")
	var old_send = SignalSend.new()
	old_send.deserialize({"properties": {"signal_name": "x", "target_group": "enemies"}})
	check(old_send.properties.send_to == "group", "a saved group still sends to that group")
	old_send = SignalSend.new()
	old_send.deserialize({"properties": {"signal_name": "x"}})
	check(old_send.properties.send_to == "everyone", "no group: everyone")

	print("Signal values convert to the receiving variable's type")
	check(LBSignals.convert_like(0, "2") is int and LBSignals.convert_like(0, "2") == 2, "int")
	check(is_equal_approx(LBSignals.convert_like(0.0, "2.5"), 2.5), "float")
	check(LBSignals.convert_like(false, "true") == true, "bool")
	check(LBSignals.convert_like(Vector3.ZERO, LBSignals.encode(Vector3(1, 2, 3))) == Vector3(1, 2, 3), "Vector3")
	check(LBSignals.convert_like("", "hello") == "hello", "String")

	print("Sword hits one enemy's hitbox; that enemy stores the damage and replies")
	var level := new_level()
	var sword := area(level, "Sword", Vector3(20, 1, 0))
	sword.collision_layer = 0
	apply("Area3D", sword, [
		chain("strike", [brick("CollisionSensor", {"detection_mode": "entered", "detect_bodies": false, "detect_areas": true, "filter_type": "group", "filter_value": "enemies"})],
			[brick("MessageActuator", {"signal_name": "hit", "send_to": "last_collided_object", "value": "damage"})]),
		chain("heard_back", [brick("MessageSensor", {"signal_name": "ouch", "store_value_in": "reply"})], [brick("VisibilityActuator", {"target_node_name": "self", "action": "show"})]),
	], "var damage: int = 2\nvar reply: String = \"\"")
	var enemies: Array[Node3D] = []
	for i in 2:
		var enemy := Node3D.new()
		enemy.name = "Enemy%d" % i
		level.add_child(enemy)
		enemy.global_position = Vector3(i * 6, 0, 0)
		apply("Node3D", enemy, [chain("hurt", [brick("MessageSensor", {"signal_name": "hit", "store_value_in": "damage_taken"})],
			[brick("MessageActuator", {"signal_name": "ouch", "send_to": "reply_to_sender", "value": "\"argh\""})])], "var damage_taken: int = 0")
		var hurtbox := area(enemy, "Hurtbox", enemy.global_position + Vector3(0, 1, 0))
		hurtbox.add_to_group("enemies")
		enemies.append(enemy)
	await frames(3)
	sword.global_position = Vector3(0, 1, 0)   # touch Enemy0's hurtbox only
	await frames(4)
	check(enemies[0].damage_taken == 2, "the enemy whose hitbox was touched got 2 damage (an int)")
	check(enemies[1].damage_taken == 0, "the other enemy got nothing")
	check(sword.reply == "argh", "Reply To Sender reached the sword")
	end_level(level)

	print("Knockback with Character Physics")
	level = new_level()
	floor_body(level)
	var player := character(level, "Player", Vector3(0, 0.05, 0))
	apply("CharacterBody3D", player, [
		chain("physics", [brick("AlwaysSensor")], [brick("CharacterActuator", {"gravity_strength": "9.8", "friction": 30.0})]),
		chain("hurt", [brick("MessageSensor", {"signal_name": "push"})], [brick("KnockbackActuator", {"away_from": "signal_sender", "strength": "8.0", "duration": "0.25"})]),
	])
	var attacker := Node3D.new()
	level.add_child(attacker)
	attacker.global_position = Vector3(-2, 0, 0)
	await frames(10)
	var start := player.global_position
	LBSignals.send(attacker, "push", "", player)
	await frames(30)
	var pushed := player.global_position - start
	check(pushed.x > 0.6 and absf(pushed.z) < 0.05, "pushed away from the sender (%.2f m)" % pushed.x)
	var settled := player.global_position
	await frames(20)
	check(player.global_position.distance_to(settled) < 0.02, "the push stops after its duration")
	end_level(level)

	print("Lock-On")
	level = new_level()
	player = character(level, "Player", Vector3.ZERO)
	var body := Node3D.new()
	body.name = "Body"
	player.add_child(body)
	body.rotation.y = 0.0   # Look At Input "-Z" convention: rotation 0 faces north (-Z)
	var marker := Node3D.new()
	marker.name = "LockMarker"
	marker.visible = false
	level.add_child(marker)
	apply("CharacterBody3D", player, [
		chain("lock", [brick("MessageSensor", {"signal_name": "lock"})], [brick("LockOnActuator", {"action": "toggle", "target_group": "enemies", "range": "12.0", "facing_node": "Body", "turn_speed": "30.0", "marker_node": "LockMarker", "marker_height": "2.0"})]),
		chain("next", [brick("MessageSensor", {"signal_name": "next"})], [brick("LockOnActuator", {"action": "next_target", "target_group": "enemies", "facing_node": "Body"})]),
		chain("lost", [brick("LockOnSensor", {"check": "lost_target"})], [brick("VariableActuator", {"variable_name": "lost", "mode": "add", "value": "1"})]),
	], "var lost: int = 0")
	var targets := {}
	for spec in [["Front", Vector3(0, 0, -5)], ["Behind", Vector3(0, 0, 3)], ["Side", Vector3(6, 0, -1)], ["Far", Vector3(0, 0, -30)]]:
		var t := Node3D.new()
		t.name = spec[0]
		level.add_child(t)
		t.global_position = spec[1]
		t.add_to_group("enemies")
		targets[spec[0]] = t
	await frames(2)
	LBSignals.send(level, "lock", "", player)
	await frames(10)
	check(LBLockOn.target(player) == targets["Front"], "locks the enemy in front, even though one behind is closer")
	check(marker.visible and marker.global_position.is_equal_approx(targets["Front"].global_position + Vector3(0, 2, 0)), "marker floats over the target")
	LBSignals.send(level, "next", "", player)
	await frames(10)
	check(LBLockOn.target(player) == targets["Side"], "Next Target switches to the next one by distance")
	var to_target: Vector3 = targets["Side"].global_position - body.global_position
	to_target.y = 0
	check(LBLockOn.facing_direction(body, "-z").dot(to_target.normalized()) > 0.95, "Body (the mesh) turned to face the target")
	check(is_zero_approx(player.rotation.y), "the physics body itself never turns")
	targets["Side"].free()
	await frames(3)
	check(LBLockOn.target(player) == null and not marker.visible, "removing the target lets go and hides the marker")
	check(player.lost == 1, "Lost Target fired once")
	LBSignals.send(level, "lock", "", player)
	await frames(2)
	LBSignals.send(level, "lock", "", player)
	await frames(2)
	check(LBLockOn.target(player) == null, "Toggle lets go when already locked")
	end_level(level)

	print("Strafing: Look At Input pauses while locked on")
	level = new_level()
	floor_body(level)
	player = character(level, "Player", Vector3(0, 0.05, 0))
	body = Node3D.new()
	body.name = "Body"
	player.add_child(body)
	var strafe_target := Node3D.new()
	level.add_child(strafe_target)
	strafe_target.global_position = Vector3(0, 0, -6)
	strafe_target.add_to_group("enemies")
	for action in ["move_forward", "move_backward", "move_left", "move_right"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	apply("CharacterBody3D", player, [
		chain("physics", [brick("AlwaysSensor")], [
			brick("CharacterActuator", {"gravity_strength": "9.8", "friction": 30.0}),
			brick("LookAtInputActuator", {"target_node_name": "Body", "forward_action": "move_forward", "backward_action": "move_backward", "left_action": "move_left", "right_action": "move_right", "forward_axis": "-z", "smoothing": 0.0}),
		]),
		chain("right", [brick("InputMapSensor", {"action_name": "move_right", "input_mode": "pressed"})], [brick("PositionActuator", {"movement_method": "character_velocity", "space": "local", "x": "5", "y": "0", "z": "0"})]),
		chain("lock", [brick("MessageSensor", {"signal_name": "lock"})], [brick("LockOnActuator", {"action": "toggle", "target_group": "enemies", "facing_node": "Body", "forward_axis": "-z", "turn_speed": "30.0"})]),
	])
	await frames(5)
	Input.action_press("move_right")
	await frames(5)
	check(LBLockOn.facing_direction(body, "-z").dot(Vector3.RIGHT) > 0.95, "unlocked: Look At Input turns the mesh toward the input (+X)")
	Input.action_release("move_right")
	LBSignals.send(level, "lock", "", player)
	await frames(10)
	var strafe_start := player.global_position
	Input.action_press("move_right")
	await frames(20)
	Input.action_release("move_right")
	var to_strafe_target: Vector3 = strafe_target.global_position - body.global_position
	to_strafe_target.y = 0
	check(player.global_position.x > strafe_start.x + 0.5, "locked: D still moves the player right")
	check(LBLockOn.facing_direction(body, "-z").dot(to_strafe_target.normalized()) > 0.95, "locked: the mesh keeps facing the target while strafing")
	end_level(level)

	print("Lock-On with Facing Node left blank")
	level = new_level()
	player = character(level, "Player", Vector3.ZERO)
	var side_target := Node3D.new()
	level.add_child(side_target)
	side_target.global_position = Vector3(5, 0, 0)
	side_target.add_to_group("enemies")
	apply("CharacterBody3D", player, [chain("lock", [brick("AlwaysSensor")], [brick("LockOnActuator", {"action": "lock_nearest", "target_group": "enemies"})])])
	await frames(10)
	check(LBLockOn.target(player) == side_target and is_zero_approx(player.rotation.y), "locks on but does not turn the physics body")
	var blank_facing = preload("res://addons/logic_bricks/bricks/actuators/3d/lock_on_actuator.gd").new()
	check(blank_facing.get_configuration_warnings().any(func(w): return "Facing Node" in w), "Apply Code warns to set Facing Node")
	end_level(level)
	level = new_level()
	player = character(level, "Player", Vector3.ZERO)
	targets = {}
	for spec in [["Front", Vector3(0, 0, -5)], ["Side", Vector3(6, 0, -1)]]:
		var t := Node3D.new()
		t.name = spec[0]
		level.add_child(t)
		t.global_position = spec[1]
		t.add_to_group("enemies")
		targets[spec[0]] = t

	print("Rotate Towards > Lock-On Target")
	var turret := Node3D.new()
	level.add_child(turret)
	apply("Node3D", turret, [chain("aim", [brick("AlwaysSensor")], [brick("RotateTowardsActuator", {"target_mode": "lock_on_target", "axes": "y_only", "forward_axis": "negative_z", "speed": 0.0})])])
	turret.global_position = Vector3(-4, 0, 0)
	turret.set_meta("_lb_lock_target", targets["Front"])
	await frames(2)
	var to_side: Vector3 = targets["Front"].global_position - turret.global_position
	to_side.y = 0
	check((-turret.global_basis.z).dot(to_side.normalized()) > 0.99, "turret faces its lock-on target")

	print("Camera framing")
	player.set_meta("_lb_lock_target", targets["Front"])
	var follow := Camera3D.new()
	follow.name = "FollowCam"
	level.add_child(follow)
	follow.global_position = player.global_position + Vector3(0, 8, 8)
	apply("Camera3D", follow, [chain("f", [brick("AlwaysSensor")], [brick("SmoothFollowCameraActuator", {"target_node_name": "Player", "frame_lock_on_target": true, "follow_speed": 50.0})])])
	await frames(40)
	var midpoint: Vector3 = (player.global_position + targets["Front"].global_position) * 0.5
	check(follow.global_position.distance_to(midpoint + Vector3(0, 8, 8)) < 0.3, "Smooth Follow aims halfway to the target")
	var pivot := Node3D.new()
	pivot.name = "CameraPivot"
	level.add_child(pivot)
	pivot.global_position = player.global_position + Vector3(0, 1.5, 0)
	var tp_camera := Camera3D.new()
	tp_camera.name = "TPCamera"
	level.add_child(tp_camera)
	tp_camera.global_position = pivot.global_position + Vector3(0, 0, 4)
	var rig = ThirdPersonRig.new()
	rig.use_mouse = false
	rig.capture_mouse = false
	rig.smooth_physics_motion = false
	rig.lock_on_framing = true
	rig.lock_on_turn_speed = 50.0
	rig.setup(player, "CameraPivot", "TPCamera")
	for i in 30:
		rig.update(1.0 / 60.0)
	var cam_forward := -tp_camera.global_basis.z
	cam_forward.y = 0
	var player_to_target: Vector3 = targets["Front"].global_position - player.global_position
	player_to_target.y = 0
	check(cam_forward.normalized().dot(player_to_target.normalized()) > 0.98, "3rd person camera swings behind the player to face the target")
	end_level(level)

	print("Interact")
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
	level = new_level()
	player = character(level, "Player", Vector3.ZERO)
	player.add_to_group("player")
	body = Node3D.new()
	body.name = "Body"
	player.add_child(body)
	body.rotation.y = 0.0   # facing north (-Z), Look At Input "-Z" convention
	var chests: Array[Node3D] = []
	for spec in [["Facing", Vector3(0, 0, -1.5)], ["Beside", Vector3(1.6, 0, 0.2)], ["TooFar", Vector3(0, 0, -6)]]:
		var chest := Node3D.new()
		chest.name = spec[0]
		var prompt := Label3D.new()
		prompt.name = "Prompt"
		prompt.visible = false
		chest.add_child(prompt)
		level.add_child(chest)
		chest.global_position = spec[1]
		apply("Node3D", chest, [chain("open", [brick("InteractSensor", {"action_name": "interact", "player_facing_node": "Body", "range": 2.0, "max_angle": 70.0, "prompt_node": "Prompt"})],
			[brick("VariableActuator", {"variable_name": "opened", "mode": "add", "value": "1"})])], "var opened: int = 0")
		chests.append(chest)
	await frames(3)
	check(chests[0].get_node("Prompt").visible and not chests[1].get_node("Prompt").visible and not chests[2].get_node("Prompt").visible, "only the chest the player faces shows its prompt")
	Input.action_press("interact")
	await frames(1)
	Input.action_release("interact")
	await frames(2)
	check(chests[0].opened == 1 and chests[1].opened == 0 and chests[2].opened == 0, "pressing interact opens only that chest, once")
	body.rotation.y = -PI / 2   # turn to face +X (the chest beside); -Z convention: -90 degrees faces +X
	await frames(3)
	check(chests[1].get_node("Prompt").visible and not chests[0].get_node("Prompt").visible, "turning to the other chest moves the prompt")
	end_level(level)

	if failures == 0:
		print("Logic Bricks combat and targeting checks passed")
	else:
		printerr("Logic Bricks combat and targeting checks: %d failed" % failures)
	quit(1 if failures > 0 else 0)
