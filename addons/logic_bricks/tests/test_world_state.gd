extends SceneTree

# Scene entry points, Remember / Remembered, and Save / Load's Global Variables scope.
# godot --headless --path . --script res://addons/logic_bricks/tests/test_world_state.gd

const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const LBWorld = preload("res://addons/logic_bricks/runtime/world_state.gd")
const TeleportAction = preload("res://addons/logic_bricks/bricks/actuators/3d/teleport_actuator.gd")

const TEST_GLOBALS := """extends Node
var hearts: int = 3
var inventory: Array = []
var spawn: Vector3 = Vector3.ZERO
"""

var manager := Manager.new()
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		failures += 1
		printerr("  FAIL ", label)


func brick(type: String, props: Dictionary = {}) -> Dictionary:
	return {"type": type, "properties": props}


func chain(chain_name: String, sensors: Array, actuators: Array) -> Dictionary:
	return {"name": chain_name, "sensors": sensors, "controllers": [brick("Controller", {"logic_mode": "and"})], "actuators": actuators}


## Generate the node's script with the real code generator and attach it.
func apply(base_class: String, node: Node, chains: Array, variables_code: String = "") -> bool:
	var script := GDScript.new()
	script.source_code = "extends %s\n%s" % [base_class, manager._generate_code_for_chains(node, chains, variables_code)]
	var err := script.reload()
	if err != OK:
		print(script.source_code)
		return false
	node.set_script(script)
	return true


func frames(count: int = 3) -> void:
	for i in count:
		await physics_frame
		await process_frame


func new_level(level_class: String = "Node3D") -> Node:
	var level: Node = ClassDB.instantiate(level_class)
	level.name = "Level"
	root.add_child(level)
	current_scene = level
	return level


func end_level(level: Node) -> void:
	current_scene = null
	level.free()


func run() -> void:
	var global_vars := root.get_node_or_null("GlobalVars")
	if global_vars == null:
		global_vars = Node.new()
		global_vars.name = "GlobalVars"
		root.add_child(global_vars)
	var globals_script := GDScript.new()
	globals_script.source_code = TEST_GLOBALS
	globals_script.reload()
	var original_globals_script = global_vars.get_script()
	global_vars.set_script(globals_script)

	print("Compile every new option")
	var compile_cases := [
		["Node3D", brick("SceneActuator", {"mode": "set_scene", "scene_path": "res://cave.tscn", "entry_point": "FromCave"})],
		["Node3D", brick("SceneActuator", {"mode": "set_scene", "scene_path": "res://cave.tscn", "entry_point": "FromCave", "delay": 1.0})],
		["Node3D", brick("SceneActuator", {"mode": "set_scene", "scene_path": "res://cave.tscn"})],
		["Control", brick("SceneActuator", {"mode": "restart"})],
		["Node3D", brick("SaveLoadActuator", {"scope": "global_variables", "mode": "save"})],
		["Node3D", brick("SaveLoadActuator", {"scope": "global_variables", "mode": "load", "go_to_saved_scene": false})],
		["Node3D", brick("SaveLoadActuator", {"scope": "group", "mode": "load"})],
		["Node2D", brick("SaveLoad2DActuator", {"scope": "global_variables", "mode": "save"})],
		["Node2D", brick("SaveLoad2DActuator", {"scope": "global_variables", "mode": "load"})],
		["Node2D", brick("SaveLoad2DActuator", {"scope": "this_node", "mode": "save"})],
		["Node3D", brick("RememberActuator", {"action": "forget"})],
		["Control", brick("RememberActuator", {"action": "forget_everything"})],
		["Node3D", brick("RememberActuator", {"what": "named_flag", "flag_name": ""})],
		["CharacterBody2D", brick("Teleport2DActuator", {"mode": "scene_entry_point"})],
		["CharacterBody2D", brick("Teleport2DActuator", {"mode": "coordinates"})],
	]
	for mode in ["target_node", "coordinates", "vector_variable", "scene_entry_point"]:
		for move_camera in [true, false]:
			compile_cases.append(["CharacterBody3D", brick("TeleportActuator", {"mode": mode, "move_camera": move_camera, "copy_rotation": true, "vector_variable": "spawn"})])
	for case in compile_cases:
		var node: Node = ClassDB.instantiate(case[0])
		check(apply(case[0], node, [chain("c", [brick("AlwaysSensor")], [case[1]])], "var spawn: Vector3 = Vector3.ZERO"), "%s %s" % [case[1].type, case[1].properties])
		node.free()
	for sensor in [brick("RememberedSensor"), brick("RememberedSensor", {"fire_once": false}), brick("RememberedSensor", {"what": "named_flag", "flag_name": "x"}), brick("RememberedSensor", {"what": "named_flag"})]:
		var node := Node3D.new()
		check(apply("Node3D", node, [chain("c", [sensor, brick("AlwaysSensor")], [brick("VisibilityActuator")])]), "RememberedSensor %s" % sensor.properties)
		node.free()

	print("Old Teleport bricks keep the camera where it was")
	var old_teleport = TeleportAction.new()
	old_teleport.deserialize({"properties": {"mode": "coordinates"}})
	check(old_teleport.properties.move_camera == false, "saved without move_camera -> off")
	var new_teleport = TeleportAction.new()
	check(new_teleport.properties.move_camera == true, "new brick -> on")

	print("Scene Entry Point (3D)")
	var teleport_chain := [chain("arrive", [brick("AlwaysSensor")], [brick("TeleportActuator", {"mode": "scene_entry_point", "copy_rotation": true, "move_camera": true})])]
	LBWorld.set_entry_point(self, "FromCave")
	var level := new_level()
	var marker := Marker3D.new()
	marker.name = "FromCave"
	level.add_child(marker)
	marker.position = Vector3(10, 0, -4)
	marker.rotation.y = PI / 2
	var camera := Camera3D.new()
	level.add_child(camera)
	camera.position = Vector3(0, 3, 6)
	camera.current = true
	var player := CharacterBody3D.new()
	player.name = "Player"
	apply("CharacterBody3D", player, teleport_chain)
	level.add_child(player)
	await frames()
	check(player.global_position.is_equal_approx(marker.global_position), "player arrives at the entry marker")
	check(is_equal_approx(player.global_rotation.y, PI / 2), "player faces the way the marker faces")
	check(camera.global_position.is_equal_approx(Vector3(10, 3, 2)), "separate camera keeps its offset from the player")
	marker.position = Vector3(50, 0, 50)
	player.global_position = Vector3(1, 0, 1)
	await frames()
	check(player.global_position.is_equal_approx(Vector3(1, 0, 1)), "only moves once, so the player can walk away")
	end_level(level)

	print("Facing Node: only the mesh turns to face the way the marker faces")
	# Marker turned 90 degrees, so its forward (-Z) points along world -X.
	var marker_forward := Vector3(-1, 0, 0)
	for case in [["-z", "z"], ["+x", "x"]]:
		for mode in ["scene_entry_point", "target_node"]:
			LBWorld.set_entry_point(self, "FromCave")
			level = new_level()
			marker = Marker3D.new()
			marker.name = "FromCave"
			level.add_child(marker)
			marker.position = Vector3(4, 0, 0)
			marker.rotation.y = PI / 2
			player = CharacterBody3D.new()
			player.name = "Player"
			var body := MeshInstance3D.new()
			body.name = "Body"
			player.add_child(body)
			var props := {"mode": mode, "copy_rotation": false, "move_camera": false, "facing_node": "Body", "forward_axis": case[0], "target_node_name": "FromCave"}
			apply("CharacterBody3D", player, [chain("arrive", [brick("AlwaysSensor")], [brick("TeleportActuator", props)])])
			level.add_child(player)
			await frames()
			# Forward Axis "-z" means the mesh's -Z is its front; "+x" means +X is.
			var mesh_forward: Vector3 = -body.global_basis.z if case[1] == "z" else body.global_basis.x
			check(player.global_position.is_equal_approx(marker.global_position), "%s: arrives at the marker" % mode)
			check(mesh_forward.normalized().dot(marker_forward) > 0.99, "%s, Forward Axis %s: the mesh faces the marker's forward" % [mode, case[0]])
			check(is_zero_approx(player.rotation.y), "%s, Forward Axis %s: the body does not turn" % [mode, case[0]])
			end_level(level)

	LBWorld.set_entry_point(self, "")
	level = new_level()
	player = CharacterBody3D.new()
	apply("CharacterBody3D", player, teleport_chain)
	level.add_child(player)
	player.position = Vector3(3, 0, 3)
	await frames()
	check(player.global_position.is_equal_approx(Vector3(3, 0, 3)), "no entry point: stays where placed")
	end_level(level)

	LBWorld.set_entry_point(self, "NoSuchMarker")
	level = new_level()
	player = CharacterBody3D.new()
	apply("CharacterBody3D", player, teleport_chain)
	level.add_child(player)
	player.position = Vector3(2, 0, 2)
	await frames()
	check(player.global_position.is_equal_approx(Vector3(2, 0, 2)), "missing marker: warns and stays where placed")
	end_level(level)

	print("Scene Entry Point with a Smooth Follow camera")
	for camera_first in [true, false]:
		LBWorld.set_entry_point(self, "FromCave")
		level = new_level()
		marker = Marker3D.new()
		marker.name = "FromCave"
		level.add_child(marker)
		marker.position = Vector3(10, 0, -4)
		var follow_camera := Camera3D.new()
		follow_camera.name = "Cam"
		apply("Camera3D", follow_camera, [chain("follow", [brick("AlwaysSensor")], [brick("SmoothFollowCameraActuator", {"target_node_name": "Player"})])])
		player = CharacterBody3D.new()
		player.name = "Player"
		apply("CharacterBody3D", player, [chain("arrive", [brick("AlwaysSensor")], [brick("TeleportActuator", {"mode": "scene_entry_point", "move_camera": true})])])
		for n in ([follow_camera, player] if camera_first else [player, follow_camera]):
			level.add_child(n)
		follow_camera.position = Vector3(0, 3, 6)
		follow_camera.current = true
		await frames(3)
		check(follow_camera.global_position.distance_to(Vector3(10, 3, 2)) < 0.5, "follow camera is already behind the player (camera %s)" % ("first" if camera_first else "second"))
		end_level(level)

	print("Scene Entry Point (2D)")
	LBWorld.set_entry_point(self, "FromCave")
	level = new_level("Node2D")
	var marker_2d := Marker2D.new()
	marker_2d.name = "FromCave"
	level.add_child(marker_2d)
	marker_2d.position = Vector2(400, 100)
	var camera_2d := Camera2D.new()
	camera_2d.position_smoothing_enabled = true
	level.add_child(camera_2d)
	camera_2d.position = Vector2(0, -50)
	camera_2d.make_current()
	var player_2d := CharacterBody2D.new()
	apply("CharacterBody2D", player_2d, [chain("arrive", [brick("AlwaysSensor")], [brick("Teleport2DActuator", {"mode": "scene_entry_point"})])])
	level.add_child(player_2d)
	await frames()
	check(player_2d.global_position.is_equal_approx(Vector2(400, 100)), "2D player arrives at the entry marker")
	check(camera_2d.global_position.is_equal_approx(Vector2(400, 50)), "2D camera moves along")
	end_level(level)

	print("Remember / Remembered")
	LBWorld.forget_all(self)
	var chest_chains := [chain("opened_before", [brick("RememberedSensor")], [brick("VariableActuator", {"variable_name": "times", "mode": "add", "value": "1"})])]
	level = new_level()
	var chest := Node3D.new()
	chest.name = "Chest"
	apply("Node3D", chest, chest_chains, "var times: int = 0")
	level.add_child(chest)
	await frames()
	check(chest.times == 0, "a new chest is not remembered")
	LBWorld.remember(chest)
	await frames()
	check(chest.times == 1, "fires once when remembered")
	var opener := Node3D.new()
	opener.name = "Chest2"
	apply("Node3D", opener, [chain("open", [brick("AlwaysSensor")], [brick("RememberActuator")])])
	level.add_child(opener)
	await frames()
	check(LBWorld.is_remembered(opener), "Remember action marks this object")
	check(not LBWorld.is_remembered(level), "other objects are not marked")
	end_level(level)

	level = new_level()
	chest = Node3D.new()
	chest.name = "Chest"
	apply("Node3D", chest, chest_chains, "var times: int = 0")
	level.add_child(chest)
	await frames()
	check(chest.times == 1, "the chest is remembered when the scene loads again")
	var boss := Node3D.new()
	apply("Node3D", boss, [chain("defeated", [brick("AlwaysSensor")], [brick("RememberActuator", {"what": "named_flag", "flag_name": "boss_defeated"})])])
	var door := Node3D.new()
	apply("Node3D", door, [chain("open", [brick("RememberedSensor", {"what": "named_flag", "flag_name": "boss_defeated", "fire_once": false})], [brick("VariableActuator", {"variable_name": "times", "mode": "add", "value": "1"})])], "var times: int = 0")
	level.add_child(door)
	await frames()
	check(door.times == 0, "named flag not set yet")
	level.add_child(boss)
	await frames(4)
	check(door.times >= 3, "named flag set by another object; Fire Once off fires every frame")
	var forgetter := Node3D.new()
	apply("Node3D", forgetter, [chain("f", [brick("AlwaysSensor")], [brick("RememberActuator", {"action": "forget", "what": "named_flag", "flag_name": "boss_defeated"})])])
	boss.free()
	level.add_child(forgetter)
	await frames()
	check(not LBWorld.is_remembered(door, "boss_defeated"), "Forget unmarks a named flag")
	end_level(level)

	print("Save / Load: Global Variables")
	var path := "user://saves/lbtest_progress.json"
	DirAccess.remove_absolute(path)
	global_vars.hearts = 5
	global_vars.inventory = [{"item": "Coin", "count": 12}, {}]
	global_vars.spawn = Vector3(1, 2, 3)
	LBWorld.forget_all(self)
	LBWorld.set_entry_point(self, "FromCave")
	level = new_level()
	chest = Node3D.new()
	chest.name = "Chest"
	level.add_child(chest)
	LBWorld.remember(chest)
	LBWorld.remember(chest, "boss_defeated")
	var saver := Node3D.new()
	apply("Node3D", saver, [chain("s", [brick("AlwaysSensor")], [brick("SaveLoadActuator", {"scope": "global_variables", "mode": "save", "slot": "lbtest"})])])
	level.add_child(saver)
	await frames(1)
	saver.free()
	check(FileAccess.file_exists(path), "save file written")
	global_vars.hearts = 1
	global_vars.inventory = []
	global_vars.spawn = Vector3.ZERO
	LBWorld.forget_all(self)
	LBWorld.set_entry_point(self, "")
	var loader := Node3D.new()
	apply("Node3D", loader, [chain("l", [brick("AlwaysSensor")], [brick("SaveLoadActuator", {"scope": "global_variables", "mode": "load", "slot": "lbtest", "go_to_saved_scene": false})])])
	level.add_child(loader)
	await frames(1)
	loader.free()
	check(global_vars.hearts == 5 and typeof(global_vars.hearts) == TYPE_INT, "int global restored as an int")
	check(global_vars.inventory.size() == 2 and typeof(global_vars.inventory[0]["count"]) == TYPE_INT and global_vars.inventory[0]["count"] == 12, "inventory restored exactly")
	check(global_vars.spawn == Vector3(1, 2, 3), "Vector3 global restored")
	check(LBWorld.is_remembered(chest) and LBWorld.is_remembered(chest, "boss_defeated"), "remembered objects and flags restored")
	check(LBWorld.get_entry_point(self) == "FromCave", "entry point restored")
	end_level(level)

	print("Save / Load: Continue goes to the saved scene")
	var room := Node3D.new()
	room.name = "Room"
	var packed := PackedScene.new()
	packed.pack(room)
	ResourceSaver.save(packed, "user://lbtest_room.tscn")
	room.free()
	var other := Node3D.new()
	other.name = "Title"
	packed = PackedScene.new()
	packed.pack(other)
	ResourceSaver.save(packed, "user://lbtest_title.tscn")
	other.free()
	change_scene_to_file("user://lbtest_room.tscn")
	await scene_changed
	LBWorld.save_progress(self, path)
	change_scene_to_file("user://lbtest_title.tscn")
	await scene_changed
	check(current_scene.name == "Title", "on the title scene")
	LBWorld.load_progress(self, path, true)
	await scene_changed
	check(current_scene.scene_file_path == "user://lbtest_room.tscn", "load changed to the saved scene")

	for leftover in [path, "user://lbtest_room.tscn", "user://lbtest_title.tscn"]:
		DirAccess.remove_absolute(leftover)
	global_vars.set_script(original_globals_script)
	if failures == 0:
		print("Logic Bricks world state checks passed")
	else:
		printerr("Logic Bricks world state checks: %d failed" % failures)
	quit(1 if failures > 0 else 0)
