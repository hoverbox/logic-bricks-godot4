extends SceneTree

# Apply Code's two-way sync (generated code edits read back into the bricks).
# Bricks whose code nobody edited must never change, and the code parsers must
# read untouched code back as the values it was generated from.
# godot --headless --path . --script res://addons/logic_bricks/tests/test_script_sync.gd

const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const BrickRegistry = preload("res://addons/logic_bricks/core/brick_registry.gd")
const RebuildHelper = preload("res://addons/logic_bricks/ui/panel_script_rebuild_helper.gd")
const SCRIPT_PATH := "user://lb_sync_test_player.gd"

var failures := 0


## Just enough of the Logic Bricks panel for the sync helper.
class FakePanel:
	extends RefCounted
	var current_node: Node = null
	var manager = null
	var _frames_helper = self
	var _graph_helper = self
	func _mark_scene_modified() -> void:
		pass
	func _load_graph_from_metadata() -> void:
		pass
	func _load_variables_from_metadata() -> void:
		pass
	func _load_states_from_metadata(_keep := false) -> void:
		pass
	func load_frames_from_metadata(_panel) -> void:
		pass
	func get_tree() -> SceneTree:
		return Engine.get_main_loop()
	func sync_graph_ui_to_bricks() -> void:
		pass
	func extract_chains_from_graph(_exact := false) -> Array:
		return manager.get_chains(current_node)


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		failures += 1
		printerr("  FAIL ", label)


func brick(id: String, type: String, props: Dictionary, role: String) -> Dictionary:
	return {"type": type, "graph_node_id": id, "brick_role": role, "instance_name": "", "debug_enabled": false, "debug_message": "", "properties": props}


func run() -> void:
	var manager := Manager.new()
	var chains := [
		{"name": "always_text", "sensors": [brick("n1", "AlwaysSensor", {"enabled": true}, "sensor")],
			"controllers": [brick("n2", "Controller", {"logic_mode": "and", "all_states": true, "state_id": ""}, "controller")],
			"actuators": [brick("n3", "TextActuator", {"mode": "static", "static_text": "Hello \"there\"", "node_name": "Status"}, "actuator")]},
		{"name": "hurt", "sensors": [brick("n4", "CollisionSensor", {"area_node_name": "Hurtbox", "detect_areas": true, "detect_bodies": false, "detection_mode": "entered", "filter_type": "group", "filter_value": "enemies", "invert": false}, "sensor")],
			"controllers": [brick("n5", "Controller", {"logic_mode": "and", "all_states": true, "state_id": ""}, "controller")],
			"actuators": [brick("n6", "PositionActuator", {"x": "0", "y": "0", "z": "-5"}, "actuator")]},
	]
	var graph_nodes: Array = []
	for c in chains:
		for role in ["sensors", "controllers", "actuators"]:
			for b in c[role]:
				# Like the editor, the graph keeps every property (defaults included).
				var full: Dictionary = load(BrickRegistry.get_script_path(b.type)).new().properties.duplicate(true)
				full.merge(b.properties, true)
				b.properties = full
				graph_nodes.append({"id": b.graph_node_id, "brick_class": b.type, "brick_type": b.brick_role, "properties": full.duplicate(true)})

	var node := CharacterBody3D.new()
	node.name = "Player"
	var hurtbox := Area3D.new()
	hurtbox.name = "Hurtbox"
	node.add_child(hurtbox)
	var f := FileAccess.open(SCRIPT_PATH, FileAccess.WRITE)
	f.store_string("extends CharacterBody3D\n")
	f.close()
	node.set_script(load(SCRIPT_PATH))
	node.set_meta("logic_bricks_graph", {"nodes": graph_nodes, "connections": [], "next_id": 7})
	manager.save_chains(node, chains.duplicate(true))
	check(manager.regenerate_script(node), "script generated")
	var source := ""

	var panel := FakePanel.new()
	panel.current_node = node
	panel.manager = manager
	var helper = RebuildHelper.new()
	helper.setup(panel)

	print("Untouched generated code reads back as the values it came from")
	var block: String = helper._read_generated_block(node)
	var by_id := {}
	for nd in graph_nodes:
		by_id[nd.id] = nd.properties
	var mismatches: Array = []
	for record in helper._extract_sync_records(block):
		var meta: Dictionary = record.meta
		var recovered: Dictionary = helper._filter_to_declared_properties(str(meta.type), helper._recover_sync_properties(meta, record.code, block, record.chain_name))
		for key in recovered:
			if not helper._same_value(by_id[meta.graph_node_id].get(key), recovered[key]):
				mismatches.append("%s.%s: %s -> %s" % [meta.type, key, by_id[meta.graph_node_id].get(key), recovered[key]])
	check(mismatches.is_empty(), "no brick changes when its code is untouched %s" % [mismatches])

	print("A script last applied without per-brick hashes only sets a baseline")
	node.set_meta(RebuildHelper.SCRIPT_SYNC_HASH_META, "an old hash from another version")
	var imported: bool = await helper.sync_from_script_if_changed()
	check(not imported, "nothing is imported")
	check(node.get_meta("logic_bricks_graph").nodes[0].properties.enabled == true, "Always stays enabled")
	check(node.has_meta(RebuildHelper.SCRIPT_SYNC_RECORD_HASHES_META), "per-brick hashes recorded")

	print("Editing one brick's code imports only that brick")
	source = FileAccess.get_file_as_string(SCRIPT_PATH).replace("\"Hello \\\"there\\\"\"", "\"Goodbye\"")
	f = FileAccess.open(SCRIPT_PATH, FileAccess.WRITE)
	f.store_string(source)
	f.close()
	await helper.sync_from_script_if_changed()
	var props_by_id := {}
	for nd in node.get_meta("logic_bricks_graph").nodes:
		props_by_id[nd.id] = nd.properties
	check(props_by_id.n3.static_text == "Goodbye" and props_by_id.n3.mode == "static", "edited Text brick: static text imported, still Static mode")
	check(props_by_id.n1.enabled == true, "Always brick untouched")
	check(props_by_id.n4.invert == false, "Collision brick untouched")
	check(str(props_by_id.n6.z) == "-5", "Position brick untouched")

	node.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRIPT_PATH))
	if failures == 0:
		print("Logic Bricks script sync checks passed")
	else:
		printerr("Logic Bricks script sync checks: %d failed" % failures)
	quit(1 if failures else 0)
