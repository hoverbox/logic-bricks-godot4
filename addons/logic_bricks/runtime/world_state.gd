extends RefCounted

## World state that has to survive scene changes, used by:
##   Scene action ........ Entry Point (where the player arrives in the next scene)
##   Teleport ............ Scene Entry Point mode (moves the player there)
##   Remember action ..... marks an object or a named flag as done
##   Remembered trigger .. fires when an object or flag was marked done
##   Save / Load ......... Global Variables scope (saves globals, flags and the scene)
##
## Everything is kept as metadata on the GlobalVars autoload, which is never
## freed when the scene changes. (If GlobalVars is missing, the scene tree's
## root window is used instead, which also lives for the whole game.)
##
## Generated scripts use this file as:
##     const LBWorld = preload("res://addons/logic_bricks/runtime/world_state.gd")
##     LBWorld.set_entry_point(get_tree(), "FromCave")

const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")

const ENTRY_META := "_lb_entry_point"
const FLAGS_META := "_lb_world_flags"
const ARRIVED_META := "_lb_arrived_at_entry"
const SAVE_FORMAT := 1


## The node that keeps the world state.
static func _store(tree: SceneTree) -> Node:
	var global_vars := tree.root.get_node_or_null("GlobalVars")
	return global_vars if global_vars else tree.root


# --- Entry points ---------------------------------------------------------------

## Remember which node the player should arrive at in the next scene.
## An empty name clears it, so the player stays where it was placed.
static func set_entry_point(tree: SceneTree, entry_name: String) -> void:
	_store(tree).set_meta(ENTRY_META, entry_name.strip_edges())


static func get_entry_point(tree: SceneTree) -> String:
	return str(_store(tree).get_meta(ENTRY_META, ""))


## Move node to the entry point chosen by the last Scene action.
## Runs once per node: later calls do nothing, so it is safe under Always.
## With no entry point (the scene was started directly, or the Scene action left
## Entry Point blank) the node stays where it was placed in the editor.
## move_camera shifts the current camera by the same amount, so a follow camera
## does not fly across the level. Returns true when the node moved.
## facing_name: the mesh inside node (the one Look At Input turns) that should
## face the way the marker faces (the marker's -Z). Only the mesh turns.
static func move_to_entry_point(node: Node, copy_rotation: bool = true, move_camera: bool = true, facing_name: String = "", forward_axis: String = "-z") -> bool:
	if node.has_meta(ARRIVED_META):
		return false
	node.set_meta(ARRIVED_META, true)
	var entry_name := get_entry_point(node.get_tree())
	if entry_name.is_empty():
		return false
	var scene := node.get_tree().current_scene
	var marker: Node = scene.find_child(entry_name, true, false) if scene else null
	if marker == null:
		push_warning("Teleport: there is no node named '%s' in this scene, so '%s' stays where it was placed. Add a Marker3D (or Marker2D) with that name where the player should arrive." % [entry_name, node.name])
		return false
	if node is Node3D and marker is Node3D:
		_move_3d(node, marker, copy_rotation, move_camera)
		face_like(node, marker, facing_name, forward_axis)
		return true
	if node is Node2D and marker is Node2D:
		_move_2d(node, marker, copy_rotation, move_camera)
		return true
	push_warning("Teleport: entry point '%s' must be the same kind of node as '%s' (both 3D or both 2D)." % [entry_name, node.name])
	return false


## Turn node's facing mesh (found by name inside node) to face the way target
## faces: target's -Z, flat on the ground. Uses Look At Input's Forward Axis
## convention, so Look At Input carries on smoothly from there. The body itself
## is not turned.
static func face_like(node: Node, target: Node3D, facing_name: String, forward_axis: String = "-z") -> void:
	var facing := LBLockOn.find_facing(node, facing_name)
	if facing == null or target == null:
		return
	var direction := -target.global_basis.z
	direction.y = 0.0
	if direction.length() < 0.001:
		return
	LBLockOn.turn_toward(facing, facing.global_position + direction, forward_axis, 1.0)
	facing.reset_physics_interpolation()


static func _move_3d(node: Node3D, marker: Node3D, copy_rotation: bool, move_camera: bool) -> void:
	var old_position := node.global_position
	node.global_position = marker.global_position
	if copy_rotation:
		node.global_rotation = marker.global_rotation
	if "velocity" in node:
		node.set("velocity", Vector3.ZERO)
	node.reset_physics_interpolation()
	if move_camera:
		var camera := node.get_viewport().get_camera_3d()
		# A camera inside the player already moved with it.
		if camera and camera != node and not node.is_ancestor_of(camera):
			camera.global_position += node.global_position - old_position
			camera.reset_physics_interpolation()


static func _move_2d(node: Node2D, marker: Node2D, copy_rotation: bool, move_camera: bool) -> void:
	var old_position := node.global_position
	node.global_position = marker.global_position
	if copy_rotation:
		node.global_rotation = marker.global_rotation
	if "velocity" in node:
		node.set("velocity", Vector2.ZERO)
	node.reset_physics_interpolation()
	if move_camera:
		var camera := node.get_viewport().get_camera_2d()
		if camera:
			if camera != node and not node.is_ancestor_of(camera):
				camera.global_position += node.global_position - old_position
			# Skip position smoothing so the camera does not glide from the old spot.
			camera.reset_smoothing()
			camera.reset_physics_interpolation()


# --- Remember / Remembered --------------------------------------------------------

## The key an object is remembered under: its scene file plus its path in that
## scene, e.g. "res://levels/cave.tscn::Chests/Chest2". The same object gets the
## same key every time the scene loads. Objects spawned while the game runs get
## a new name each time, so they should use a Flag Name instead.
static func object_key(node: Node) -> String:
	var scene := node.get_tree().current_scene
	if scene == null or not (scene == node or scene.is_ancestor_of(node)):
		return str(node.get_path())
	var scene_id := scene.scene_file_path if not scene.scene_file_path.is_empty() else str(scene.name)
	return "%s::%s" % [scene_id, scene.get_path_to(node)]


## flag_name is blank for "this object", otherwise a shared name such as boss_defeated.
static func _flag_key(node: Node, flag_name: String) -> String:
	flag_name = flag_name.strip_edges()
	return object_key(node) if flag_name.is_empty() else flag_name


static func _flags(tree: SceneTree) -> Dictionary:
	var store := _store(tree)
	var flags = store.get_meta(FLAGS_META) if store.has_meta(FLAGS_META) else null
	if not (flags is Dictionary):
		flags = {}
		store.set_meta(FLAGS_META, flags)
	return flags


static func remember(node: Node, flag_name: String = "") -> void:
	_flags(node.get_tree())[_flag_key(node, flag_name)] = true


static func forget(node: Node, flag_name: String = "") -> void:
	_flags(node.get_tree()).erase(_flag_key(node, flag_name))


static func is_remembered(node: Node, flag_name: String = "") -> bool:
	return _flags(node.get_tree()).has(_flag_key(node, flag_name))


## Forget every remembered object and flag (for a New Game button).
static func forget_all(tree: SceneTree) -> void:
	_store(tree).set_meta(FLAGS_META, {})


# --- Save / Load progress ---------------------------------------------------------

## Save every global variable, every remembered flag, the current scene and the
## last entry point. Values keep their exact type (5 stays an int, Vector3 stays
## a Vector3), so an inventory or a spawn position loads back unchanged.
static func save_progress(tree: SceneTree, path: String) -> bool:
	var scene := tree.current_scene
	var data := {
		"format": SAVE_FORMAT,
		"scene": scene.scene_file_path if scene else "",
		"entry_point": get_entry_point(tree),
		"remembered": _flags(tree).keys(),
		"globals": {},
	}
	var global_vars := tree.root.get_node_or_null("GlobalVars")
	for variable_name in _global_variable_names(global_vars):
		data["globals"][variable_name] = JSON.from_native(global_vars.get(variable_name))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Save / Load: could not write the save file %s" % path)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


## Load what save_progress wrote. With go_to_saved_scene the game then changes to
## the scene that was saved, and the player arrives at the saved entry point
## (when it has Teleport > Scene Entry Point). Returns false when there is no save.
static func load_progress(tree: SceneTree, path: String, go_to_saved_scene: bool = true) -> bool:
	if not FileAccess.file_exists(path):
		push_warning("Save / Load: there is no save file at %s yet." % path)
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		push_error("Save / Load: the save file %s could not be read." % path)
		return false

	var global_vars := tree.root.get_node_or_null("GlobalVars")
	var saved_globals = data.get("globals", {})
	if saved_globals is Dictionary:
		var known := _global_variable_names(global_vars)
		for variable_name in saved_globals:
			if known.has(variable_name):
				global_vars.set(variable_name, JSON.to_native(saved_globals[variable_name]))

	var flags := {}
	for key in data.get("remembered", []):
		flags[str(key)] = true
	_store(tree).set_meta(FLAGS_META, flags)
	set_entry_point(tree, str(data.get("entry_point", "")))

	var scene_path := str(data.get("scene", ""))
	if go_to_saved_scene and not scene_path.is_empty():
		if ResourceLoader.exists(scene_path):
			tree.change_scene_to_file(scene_path)
		else:
			push_warning("Save / Load: the saved scene %s no longer exists." % scene_path)
	return true


static func has_save(path: String) -> bool:
	return FileAccess.file_exists(path)


## Names of the variables declared in the GlobalVars script (the Globals tab).
static func _global_variable_names(global_vars: Node) -> Array[String]:
	var names: Array[String] = []
	if global_vars == null or global_vars.get_script() == null:
		return names
	for property in global_vars.get_script().get_script_property_list():
		var property_name := str(property.get("name", ""))
		if property_name.begins_with("_") or property_name.begins_with("@"):
			continue
		if int(property.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(property_name)
	return names
