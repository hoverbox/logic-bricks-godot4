extends SceneTree

# Point and click: Move To Mouse Click (straight, WalkTo markers, NavMesh,
# Ignore Clicks On UI), the Arrived trigger, Hover Object over Area3D hotspots,
# the Cursor action and the Highlight action.
# godot --headless --path . --script res://addons/logic_bricks/tests/test_point_and_click.gd

const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const LBPointClick = preload("res://addons/logic_bricks/runtime/point_click.gd")
const LBCursor = preload("res://addons/logic_bricks/runtime/cursor.gd")
const LBHighlight = preload("res://addons/logic_bricks/runtime/highlight.gd")
const MouseActuator = preload("res://addons/logic_bricks/bricks/actuators/3d/mouse_actuator.gd")

var manager := Manager.new()
var failures := 0
var camera: Camera3D
var view: SubViewport   # headless Godot only tracks the mouse inside a SubViewport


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


func wait_msec(msec: int) -> void:
	var until := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < until:
		await process_frame


func new_level() -> Node3D:
	var holder := Node.new()
	holder.name = "Holder"
	root.add_child(holder)
	current_scene = holder
	view = SubViewport.new()
	view.size = Vector2i(1152, 648)
	view.own_world_3d = false  # navigation maps of a separate World3D are not processed headless
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(view)
	var level := Node3D.new()
	level.name = "Level"
	view.add_child(level)
	camera = Camera3D.new()
	camera.name = "Camera"
	level.add_child(camera)
	camera.global_position = Vector3(0, 20, 0.01)
	camera.look_at(Vector3.ZERO, Vector3.FORWARD)
	camera.current = true
	return level


func end_level(_level: Node) -> void:
	release_mouse()
	var holder := current_scene
	current_scene = null
	holder.free()


func box_body(parent: Node, body_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	body.add_child(mesh)
	parent.add_child(body)
	body.global_position = pos
	return body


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


func point_mouse_at(world: Vector3) -> Vector2:
	var screen := camera.unproject_position(world)
	point_mouse_screen(screen)
	return screen


func point_mouse_screen(screen: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	motion.global_position = screen
	view.push_input(motion, true)


func click() -> void:
	var screen := view.get_mouse_position()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = screen
	press.global_position = screen
	Input.parse_input_event(press)
	await frames(2)
	release_mouse()
	await frames(1)


func release_mouse() -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = view.get_mouse_position() if is_instance_valid(view) else Vector2.ZERO
	Input.parse_input_event(release)


func walker(level: Node, mouse_props: Dictionary, extra_chains: Array = [], variables := "") -> CharacterBody3D:
	var player := character(level, "Player", Vector3(0, 0.05, 0))
	var props := {"mode": "move_to_mouse_click", "mouse_velocity": "6.0", "mouse_arrival_distance": "0.15"}
	props.merge(mouse_props, true)
	var chains := [
		chain("physics", [brick("AlwaysSensor")], [brick("CharacterActuator", {"gravity_strength": "9.8"})]),
		chain("walk", [brick("AlwaysSensor")], [brick("MouseActuator", props)]),
	]
	chains.append_array(extra_chains)
	apply("CharacterBody3D", player, chains, variables)
	return player


func walk_until_stopped(player: Node, max_frames: int = 400) -> void:
	await frames(3)
	for i in max_frames:
		if not LBPointClick.is_walking(player):
			break
		await physics_frame
	await frames(2)


func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func run() -> void:
	print("Compile every new option")
	var actuators := [
		["CharacterBody3D", brick("MouseActuator", {"mode": "move_to_mouse_click"})],
		["CharacterBody3D", brick("MouseActuator", {"mode": "move_to_mouse_click", "use_navmesh": true, "walk_to_markers": false, "ignore_ui": false, "mouse_velocity": "speed"})],
		["CharacterBody3D", brick("MouseActuator", {"mode": "move_to_mouse_click", "face_on_arrival": true, "facing_node": "Body", "forward_axis": "-z_(godot_default)", "mouse_target": "Player"})],
		["CharacterBody2D", brick("Mouse2DActuator", {"mode": "move_to_mouse_click"})],
		["CharacterBody2D", brick("Mouse2DActuator", {"mode": "move_to_mouse_click", "ignore_ui": false})],
		["Node3D", brick("CursorActuator", {"action": "set_default", "image": "res://icon.svg", "size": 32})],
		["Node3D", brick("CursorActuator", {"action": "while_active", "shape": "pointing_hand"})],
		["Node3D", brick("CursorActuator", {"action": "held_item", "item": "Key"})],
		["Node3D", brick("CursorActuator", {"action": "held_item", "item_from": "string_variable", "item_variable": "held"})],
		["Node3D", brick("CursorActuator", {"action": "clear_held_item"})],
		["Control", brick("CursorActuator", {"action": "reset"})],
		["Node2D", brick("CursorActuator", {"action": "while_active", "image": "res://icon.svg", "hotspot_x": 16, "hotspot_y": 16})],
		["Node3D", brick("HighlightActuator", {})],
		["Node3D", brick("HighlightActuator", {"mode": "on", "target": "Door", "style": "outline_+_glow", "pulse": true})],
		["Node3D", brick("HighlightActuator", {"mode": "off", "target": "Door"})],
		["Node3D", brick("HighlightActuator", {"style": "tint", "color": Color.RED})],
	]
	for case in actuators:
		var node: Node = ClassDB.instantiate(case[0])
		check(apply(case[0], node, [chain("c", [brick("AlwaysSensor")], [case[1]])], "var speed: float = 3.0\nvar held: String = \"\""), "%s %s" % [case[1].type, case[1].properties])
		node.free()
	var sensors := [
		["Node3D", brick("ArrivedSensor", {})],
		["Node3D", brick("ArrivedSensor", {"walker": "Player", "check": "arrived_at", "object_name": "Door", "store_object_name_in": "where"})],
		["Node3D", brick("ArrivedSensor", {"walker": "Player", "check": "arrived_anywhere"})],
		["Node3D", brick("ArrivedSensor", {"walker": "Player", "check": "walking_here"})],
		["Node3D", brick("ArrivedSensor", {"check": "is_walking"})],
		["Node3D", brick("MouseSensor", {"detection_type": "hover_object"})],
		["Node3D", brick("MouseSensor", {"detection_type": "hover_object", "ignore_ui": false, "target_node_name": "Door"})],
		["Node3D", brick("MouseSensor", {"detection_type": "hover_any"})],
		["Node3D", brick("MouseSensor", {"detection_type": "button", "button_state": "released"})],
		["Node3D", brick("MouseSensor", {"detection_type": "button", "button_state": "held"})],
		["Node2D", brick("MouseSensor", {"detection_type": "hover_object"})],
		["Node2D", brick("MouseSensor", {"detection_type": "button"})],
		["Control", brick("MouseSensor", {"detection_type": "button"})],
	]
	for case in sensors:
		var node: Node = ClassDB.instantiate(case[0])
		check(apply(case[0], node, [chain("c", [case[1]], [brick("VisibilityActuator")])], "var where: String = \"\""), "%s %s" % [case[1].type, case[1].properties])
		node.free()

	print("UI detection")
	var level := new_level()
	var ui := CanvasLayer.new()
	view.add_child(ui)
	var full := Control.new()   # a plain full-screen root, like UI Builder scenes
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(full)
	var button := Button.new()
	button.position = Vector2(10, 10)
	button.size = Vector2(200, 80)
	full.add_child(button)
	await frames(3)
	point_mouse_screen(Vector2(50, 40))
	await frames(2)
	check(LBPointClick.mouse_over_ui(view), "the mouse over a button is over UI")
	point_mouse_screen(Vector2(600, 400))
	await frames(2)
	check(not LBPointClick.mouse_over_ui(view), "a plain full-screen Control doesn't count as UI")
	var bar := PanelContainer.new()
	bar.position = Vector2(0, 560)
	bar.size = Vector2(1152, 80)
	full.add_child(bar)
	var help := Label.new()
	help.text = "help"
	bar.add_child(help)
	var grid := GridContainer.new()
	grid.position = Vector2(800, 20)
	grid.size = Vector2(200, 200)
	grid.mouse_filter = Control.MOUSE_FILTER_STOP
	full.add_child(grid)
	await frames(2)
	point_mouse_screen(Vector2(500, 600))
	await frames(2)
	check(LBPointClick.mouse_over_ui(view), "a PanelContainer bar (under a Label) counts as UI")
	point_mouse_screen(Vector2(900, 100))
	await frames(2)
	check(LBPointClick.mouse_over_ui(view), "a small grid (an inventory) counts as UI, gaps too")
	end_level(level)

	print("Click the floor: walk there in a straight line, Arrived Anywhere fires once")
	level = new_level()
	box_body(level, "Floor", Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	var player := walker(level, {}, [chain("arrived", [brick("ArrivedSensor", {"check": "arrived_anywhere", "store_object_name_in": "where"})], [brick("VariableActuator", {"variable_name": "arrivals", "operation": "add", "value": "1"})])], "var arrivals: int = 0\nvar where: String = \"\"")
	await frames(5)
	point_mouse_at(Vector3(4, 0, 3))
	await frames(1)
	await click()
	check(LBPointClick.is_walking(player), "a click starts a walk")
	await walk_until_stopped(player)
	check(flat(player.global_position).distance_to(Vector2(4, 3)) < 0.3, "the player reached the clicked spot (%s)" % player.global_position)
	check(player.arrivals == 1, "Arrived Anywhere fired exactly once (%d)" % player.arrivals)
	check(player.where == "Floor", "the arrived object's name is stored (%s)" % player.where)
	await frames(10)
	check(player.arrivals == 1, "and not again while standing still")
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.01, "the player stopped")

	print("A click on a button does not walk")
	ui = CanvasLayer.new()
	view.add_child(ui)
	button = Button.new()
	button.size = Vector2(160, 160)
	ui.add_child(button)
	await frames(2)
	button.position = camera.unproject_position(Vector3(-4, 0, -3)) - Vector2(80, 80)
	await frames(2)
	var before := player.global_position
	point_mouse_at(Vector3(-4, 0, -3))
	await frames(1)
	await click()
	await frames(20)
	check(not LBPointClick.is_walking(player) and player.global_position.distance_to(before) < 0.05, "clicking the button didn't move the player")
	ui.free()
	end_level(level)

	print("Click a door: walk to its WalkTo marker, turn to face it; the door's Arrived Here fires")
	level = new_level()
	box_body(level, "Floor", Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	var door := Node3D.new()
	door.name = "Door"
	level.add_child(door)
	door.global_position = Vector3(5, 0, -5)
	var door_body := box_body(door, "StaticBody3D", Vector3(5, 1, -5), Vector3(2, 2, 0.4))
	var marker := Marker3D.new()
	marker.name = "WalkTo"
	door.add_child(marker)
	marker.global_position = Vector3(5, 0, -3.5)
	marker.look_at(Vector3(5, 0, -10))   # -Z points at the door
	var body_mesh := Node3D.new()
	body_mesh.name = "Body"
	player = walker(level, {"face_on_arrival": true, "facing_node": "Body"}, [chain("where", [brick("ArrivedSensor", {"check": "arrived_anywhere", "store_object_name_in": "where"})], [brick("VariableActuator", {"variable_name": "arrivals", "operation": "add", "value": "1"})])], "var where: String = \"\"\nvar arrivals: int = 0")
	player.add_child(body_mesh)
	apply("Node3D", door, [
		chain("opened", [brick("ArrivedSensor", {"walker": "Player", "check": "arrived_here"})], [brick("VariableActuator", {"variable_name": "opened", "operation": "add", "value": "1"})]),
		chain("coming", [brick("ArrivedSensor", {"walker": "Player", "check": "walking_here"})], [brick("VariableActuator", {"variable_name": "coming", "operation": "assign", "value": "true"})]),
	], "var opened: int = 0\nvar coming: bool = false")
	await frames(5)
	point_mouse_at(door_body.global_position + Vector3(0, 1, 0))
	await frames(1)
	await click()
	await frames(3)
	check(door.coming, "Walking Here is on while the player heads for the door")
	await walk_until_stopped(player)
	check(flat(player.global_position).distance_to(Vector2(5, -3.5)) < 0.3, "the player stands on the WalkTo marker (%s)" % player.global_position)
	check(door.opened == 1, "the door's Arrived Here fired once (%d)" % door.opened)
	check(player.where == "Door", "the clicked object is reported as Door, not StaticBody3D (%s)" % player.where)
	# -Z is forward (Look At Input's default Forward Axis)
	var facing := Vector3(-sin(body_mesh.global_rotation.y), 0, -cos(body_mesh.global_rotation.y))
	check(facing.dot(Vector3(0, 0, -1)) > 0.95, "the Body turned to face the door (Look At Input convention)")
	print("Clicking somewhere else does not fire the door")
	point_mouse_at(Vector3(-3, 0, 2))
	await frames(1)
	await click()
	await walk_until_stopped(player)
	check(door.opened == 1, "the door didn't fire for a floor click")
	print("A new click mid-walk replaces the walk (no arrival for the first one)")
	point_mouse_at(door_body.global_position + Vector3(0, 1, 0))
	await frames(1)
	await click()
	await frames(5)
	point_mouse_at(Vector3(-6, 0, 4))
	await frames(1)
	await click()
	await walk_until_stopped(player)
	check(door.opened == 1, "the interrupted walk to the door didn't count")
	check(flat(player.global_position).distance_to(Vector2(-6, 4)) < 0.3, "the player went to the second click")
	end_level(level)

	print("NavMesh: walk around a wall")
	level = new_level()
	var region := NavigationRegion3D.new()
	level.add_child(region)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.4
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	region.navigation_mesh = nav_mesh
	box_body(region, "Floor", Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	box_body(region, "Wall", Vector3(0, 1, 0), Vector3(1, 2, 12))
	region.bake_navigation_mesh(false)
	await frames(4)
	player = walker(level, {"use_navmesh": true})
	player.global_position = Vector3(-4, 0.05, 0)
	await frames(5)
	point_mouse_at(Vector3(4, 0, 0))
	await frames(1)
	await click()
	var widest := 0.0
	for i in 600:
		if not LBPointClick.is_walking(player):
			break
		widest = maxf(widest, absf(player.global_position.z))
		await physics_frame
	check(flat(player.global_position).distance_to(Vector2(4, 0)) < 0.4, "reached the other side of the wall (%s)" % player.global_position)
	check(widest > 5.5, "went around the end of the wall (max |z| = %.2f)" % widest)
	check(player.get_node_or_null("NavigationAgent3D") is NavigationAgent3D, "a NavigationAgent3D was added for us")
	end_level(level)

	print("NavMesh on without a navmesh: straight line plus a warning")
	level = new_level()
	box_body(level, "Floor", Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	player = walker(level, {"use_navmesh": true})
	await frames(5)
	point_mouse_at(Vector3(3, 0, 2))
	await frames(1)
	await click()
	await walk_until_stopped(player)
	check(flat(player.global_position).distance_to(Vector2(3, 2)) < 0.3, "still walks there")
	end_level(level)

	print("Hover Object: Area3D hotspots, other areas don't block, UI blocks")
	level = new_level()
	box_body(level, "Floor", Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	var lamp := box_body(level, "Lamp", Vector3(2, 0.5, 2), Vector3(1, 1, 1))
	var zone := area(level, "CameraZone", Vector3(0, 2, 0), 12.0)   # big trigger volume over everything
	var sign_node := Node3D.new()
	sign_node.name = "Sign"
	level.add_child(sign_node)
	area(sign_node, "Hotspot", Vector3(-3, 0.5, -3), 1.0)
	apply("StaticBody3D", lamp, [chain("hover", [brick("MouseSensor", {"detection_type": "hover_object"})], [brick("VariableActuator", {"variable_name": "hovered", "operation": "assign", "value": "true"})]),
		chain("reset", [brick("AlwaysSensor")], [])], "var hovered: bool = false")
	apply("Node3D", sign_node, [chain("hover", [brick("MouseSensor", {"detection_type": "hover_object"})], [brick("HighlightActuator", {"target": "self"})])])
	var sign_mesh := MeshInstance3D.new()
	sign_mesh.mesh = BoxMesh.new()
	sign_node.add_child(sign_mesh)
	await frames(3)
	point_mouse_at(Vector3(2, 1.0, 2))
	await frames(3)
	check(lamp.hovered, "the lamp is hovered through the big trigger area")
	check(LBPointClick.is_hovering_3d(view, level.get_world_3d(), lamp), "is_hovering_3d agrees")
	point_mouse_at(Vector3(-3, 0.5, -3))
	await frames(3)
	check(LBPointClick.is_hovering_3d(view, level.get_world_3d(), sign_node), "an Area3D hotspot counts as its parent object")
	check(LBHighlight.is_on(sign_node) and sign_mesh.material_overlay != null, "Highlight (While Active) lit the sign up")
	point_mouse_at(Vector3(8, 0, 8))
	await wait_msec(250)
	await frames(2)
	check(not LBHighlight.is_on(sign_node) and sign_mesh.material_overlay == null, "the highlight went off by itself when the mouse left")
	ui = CanvasLayer.new()
	view.add_child(ui)
	var panel := Panel.new()
	panel.size = Vector2(120, 120)
	ui.add_child(panel)
	panel.position = camera.unproject_position(Vector3(2, 1, 2)) - Vector2(60, 60)
	point_mouse_at(Vector3(2, 1.0, 2))
	await frames(3)
	check(not LBPointClick.is_hovering_3d(view, level.get_world_3d(), lamp, true), "a panel over the lamp blocks the hover")
	end_level(level)

	print("Highlight keeps the mesh's own overlay and handles On / Off")
	level = new_level()
	var crate := Node3D.new()
	crate.name = "Crate"
	level.add_child(crate)
	var crate_mesh := MeshInstance3D.new()
	crate_mesh.mesh = BoxMesh.new()
	var own_overlay := StandardMaterial3D.new()
	crate_mesh.material_overlay = own_overlay
	crate.add_child(crate_mesh)
	LBHighlight.turn_on(crate, {"style": "outline_+_glow", "color": Color.CYAN, "width": 4.0, "strength": 1.0, "pulse": false}, true)
	check(crate_mesh.material_overlay is ShaderMaterial and crate_mesh.material_overlay.next_pass is ShaderMaterial, "Outline + Glow = outline with a glow pass")
	await wait_msec(250)
	await frames(2)
	check(LBHighlight.is_on(crate), "an On highlight stays on")
	LBHighlight.while_active(crate, {"style": "glow"})
	await wait_msec(250)
	await frames(2)
	check(LBHighlight.is_on(crate), "a While Active chain stopping doesn't turn off an On highlight")
	LBHighlight.turn_off(crate)
	check(crate_mesh.material_overlay == own_overlay, "Off puts the mesh's own overlay back")
	end_level(level)

	print("Cursor priorities")
	LBCursor.reset(self)
	await frames(2)
	var manager_node: Node = root.get_node_or_null("LBCursor")
	check(manager_node != null, "the cursor manager lives on the root")
	LBCursor.set_default(self, "res://icon.svg", Vector2.ZERO, 32, "arrow")
	await frames(2)
	check(manager_node.current_look().get("image") == "res://icon.svg", "default cursor")
	var big := ImageTexture.create_from_image(Image.create(128, 64, false, Image.FORMAT_RGBA8))
	var shrunk: Texture2D = LBCursor._scaled(big, 32)
	check(shrunk.get_width() == 32 and shrunk.get_height() == 16, "a big picture is shrunk to Size, keeping its shape")
	check(LBCursor._scaled(big, 0).get_width() == 128, "Size 0 keeps the picture's own size")
	LBCursor.show_while_active(self, "hover", "", Vector2.ZERO, 0, "pointing_hand")
	await frames(1)
	check(manager_node.current_look().get("shape") == "pointing_hand", "While Active beats the default")
	await wait_msec(250)
	await frames(1)
	check(manager_node.current_look().get("image") == "res://icon.svg", "back to the default once the chain stops")
	var list := LBItemList.new()
	var key_item := LBItem.new()
	key_item.name = "Key"
	key_item.icon = load("res://icon.svg")
	list.items.append(key_item)
	ResourceSaver.save(list, "user://test_items.tres")
	LBCursor.hold_item(self, "Key", "user://test_items.tres", 48)
	LBCursor.show_while_active(self, "hover", "", Vector2.ZERO, 0, "pointing_hand")
	await frames(1)
	check(manager_node.held_item == "Key" and manager_node.current_look().get("image") == "res://icon.svg" and manager_node.current_look().get("size") == 48, "the held item's icon beats hover")
	check(manager_node.current_look().get("hotspot") == Vector2(24, 24), "an item cursor clicks with its middle")
	LBCursor.hold_item(self, "", "user://test_items.tres", 48)
	check(manager_node.held_item == "", "an empty item name clears the held item")
	LBCursor.reset(self)
	await frames(1)
	check(manager_node.current_look().is_empty(), "Reset = system arrow")

	print("Cursor action chain: Hover Object -> Cursor While Active")
	level = new_level()
	box_body(level, "Floor", Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	var chest := box_body(level, "Chest", Vector3(0, 0.5, 0), Vector3(1, 1, 1))
	apply("StaticBody3D", chest, [chain("hover", [brick("MouseSensor", {"detection_type": "hover_object"})], [brick("CursorActuator", {"action": "while_active", "shape": "pointing_hand"})])])
	await frames(3)
	point_mouse_at(Vector3(0, 1, 0))
	await frames(3)
	check(manager_node.current_look().get("shape") == "pointing_hand", "hand over the chest")
	point_mouse_at(Vector3(6, 0, 6))
	await wait_msec(250)
	await frames(2)
	check(manager_node.current_look().is_empty(), "arrow again off the chest")
	end_level(level)

	print("Old Mouse bricks still load")
	var old_mouse = MouseActuator.new()
	old_mouse.deserialize({"properties": {"mode": "move_to_mouse_click", "mouse_velocity": "3.0"}})
	check(old_mouse.properties.ignore_ui == true and old_mouse.properties.use_navmesh == false, "new options get their defaults")

	print("")
	if failures == 0:
		print("Logic Bricks point-and-click checks passed")
	else:
		print("Logic Bricks point-and-click checks FAILED: %d" % failures)
	quit(1 if failures > 0 else 0)
