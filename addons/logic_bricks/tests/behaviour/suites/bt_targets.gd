extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## The shared node lookup (runtime/targets.gd, generated _lb_find_target()).
## Every brick that names another node goes through it, so these tests pin the
## rule down: Self, paths, %Unique names, own children first, then the scene
## instance, then the level, and never the other copy's child.

const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")


func once() -> Dictionary:
	return b("DelaySensor", {})


## An "Enemy" scene, packed and instanced like a real spawned scene:
##   Enemy (Node3D)
##     Body (Node3D)
##       Mesh (MeshInstance3D)
##     Hud (Node3D)
##       Tag (Node3D, unique name %Tag)
func enemy_scene() -> PackedScene:
	var root := Node3D.new(); root.name = "Enemy"
	var body := Node3D.new(); body.name = "Body"; root.add_child(body); body.owner = root
	var mesh := MeshInstance3D.new(); mesh.name = "Mesh"; mesh.mesh = BoxMesh.new(); body.add_child(mesh); mesh.owner = root
	var hud := Node3D.new(); hud.name = "Hud"; root.add_child(hud); hud.owner = root
	var tag := Node3D.new(); tag.name = "Tag"; hud.add_child(tag); tag.owner = root; tag.unique_name_in_owner = true
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


func two_enemies() -> Array:
	if level == null:
		new_level3d()
	var packed := enemy_scene()
	var e1: Node3D = packed.instantiate(); e1.name = "Enemy1"; e1.position = Vector3(-3, 0, 0)
	var e2: Node3D = packed.instantiate(); e2.name = "Enemy2"; e2.position = Vector3(3, 0, 0)
	level.add_child(e1)
	level.add_child(e2)
	return [e1, e2]


# ================= the rule itself (runtime/targets.gd) =================

func t_Targets__rule() -> void:
	var es := two_enemies()
	var e1: Node3D = es[0]
	var e2: Node3D = es[1]
	var body2: Node = e2.get_node("Body")
	check(LBTargets.search(e2, "") == null, "blank -> null")
	check(LBTargets.search(e2, "Self") == e2, "Self -> the node itself")
	check(LBTargets.search(e2, "self") == e2, "self (lower case) -> the node itself")
	check(LBTargets.search(e2, "Enemy2") == e2, "its own name -> the node itself")
	check(LBTargets.search(e2, "Mesh") == e2.get_node("Body/Mesh"), "a name -> its OWN child, not the first copy's", LBTargets.search(e2, "Mesh"))
	check(LBTargets.search(e1, "Mesh") == e1.get_node("Body/Mesh"), "the first copy finds its own child too")
	check(LBTargets.search(body2, "Hud") == e2.get_node("Hud"), "from a child node: a sibling in the same copy (scene instance) wins", LBTargets.search(body2, "Hud"))
	check(LBTargets.search(e2, "Body/Mesh") == e2.get_node("Body/Mesh"), "a relative path")
	check(LBTargets.search(body2, "../Hud") == e2.get_node("Hud"), "a ../ path")
	check(LBTargets.search(body2, "%Tag") == e2.get_node("Hud/Tag"), "a %Unique name, own copy", LBTargets.search(body2, "%Tag"))
	check(LBTargets.search(e2, "Floor") == level.get_node("Floor"), "a name not in this copy -> found in the level")
	check(LBTargets.search(e2, "MainCam*") == level.get_node("MainCamera"), "wildcards still work")
	check(LBTargets.search(e2, "Nope") == null, "missing -> null")
	check(LBTargets.search(e2, "Gone/Mesh") == e2.get_node("Body/Mesh"), "a stale path falls back to its last part as a name")


## What the editor stores when a node is dropped or picked: the name when it is
## enough, otherwise the path. Built off-tree, like an edited scene.
func t_Targets__editor_reference_for() -> void:
	var level_root := Node3D.new(); level_root.name = "Level"
	var packed := enemy_scene()
	var e1: Node3D = packed.instantiate(); e1.name = "Enemy1"; level_root.add_child(e1)
	var e2: Node3D = packed.instantiate(); e2.name = "Enemy2"; level_root.add_child(e2)
	var player := Node3D.new(); player.name = "Player"; level_root.add_child(player)
	check(LBTargets.reference_for(e2, e2.get_node("Body/Mesh"), level_root) == "Mesh", "its own child: the name is enough", LBTargets.reference_for(e2, e2.get_node("Body/Mesh"), level_root))
	check(LBTargets.reference_for(e2, player, level_root) == "Player", "a unique node elsewhere: the name", LBTargets.reference_for(e2, player, level_root))
	var other := LBTargets.reference_for(player, e2.get_node("Body/Mesh"), level_root)
	check(other == "../Enemy2/Body/Mesh", "a name shared by two copies, from outside: the path", other)
	var other_copy := LBTargets.reference_for(e2, e1.get_node("Hud"), level_root)
	check(other_copy == "../Enemy1/Hud", "the OTHER copy's child: the path, since the name would find its own", other_copy)
	check(LBTargets.count_matches(level_root, "Mesh") == 2, "two nodes named Mesh", LBTargets.count_matches(level_root, "Mesh"))
	level_root.free()


func t_Targets__type_filter() -> void:
	new_level3d()
	var host := Node3D.new(); host.name = "Host"; level.add_child(host)
	var plain := Node3D.new(); plain.name = "Lamp"; host.add_child(plain)
	var light := OmniLight3D.new(); light.name = "Lamp"; level.add_child(light)
	check(LBTargets.search(host, "Lamp") == plain, "without a type: the nearest node named Lamp")
	check(LBTargets.search(host, "Lamp", "Light3D") == light, "with a type: skips the plain node and finds the light", LBTargets.search(host, "Lamp", "Light3D"))
	check(LBTargets.search(host, "Self", "Light3D") == null, "Self of the wrong type -> null")


# ================= generated code: two copies of one scene =================

## Inspector Properties used to search from the top of the tree, so both
## copies changed the first copy's mesh.
func t_Targets__property_own_copy() -> void:
	var es := two_enemies()
	var e2: Node3D = es[1]
	apply(e2, [chain("a", [always()], [b("PropertyActuator", {"target_node": "Mesh", "property_name": "visible", "value": "false"})])])
	await frames(3)
	check(es[0].get_node("Body/Mesh").visible, "the other copy's Mesh is untouched")
	check(not e2.get_node("Body/Mesh").visible, "its own Mesh is hidden")


## Transforms searched the level first.
func t_Targets__transforms_own_copy() -> void:
	var es := two_enemies()
	var e2: Node3D = es[1]
	apply(e2, [chain("a", [once()], [b("TransformsActuator", {"target_mode": "node_name", "target_node_name": "Hud", "set_position": true, "position_x": 0.0, "position_y": 7.0, "position_z": 0.0})])])
	await frames(3)
	check(es[0].get_node("Hud").position.y == 0.0, "the other copy's Hud did not move", es[0].get_node("Hud").position)
	check(is_equal_approx(e2.get_node("Hud").position.y, 7.0), "its own Hud moved", e2.get_node("Hud").position)


## A brick on a child (Body) naming a sibling inside the same copy.
func t_Targets__sibling_in_same_copy() -> void:
	var es := two_enemies()
	var body2: Node3D = es[1].get_node("Body")
	apply(body2, [chain("a", [once()], [b("VisibilityActuator", {"target_node_name": "Hud", "action": "hide"})])])
	await frames(3)
	check(es[0].get_node("Hud").visible, "the other copy's Hud is still visible")
	check(not es[1].get_node("Hud").visible, "its own copy's Hud is hidden")


## Paths and %Unique names typed into a brick.
func t_Targets__paths_in_bricks() -> void:
	var es := two_enemies()
	var e2: Node3D = es[1]
	apply(e2, [chain("a", [once()], [
		b("VisibilityActuator", {"target_node_name": "Body/Mesh", "action": "hide"}),
		b("GroupActuator", {"mode": "add", "target_node": "%Tag", "group_name": "tagged"}),
	])])
	await frames(3)
	check(not e2.get_node("Body/Mesh").visible, "a path hides its own Body/Mesh")
	check(es[0].get_node("Body/Mesh").visible, "the other copy's Body/Mesh is untouched")
	check(e2.get_node("Hud/Tag").is_in_group("tagged"), "%Tag is its own copy's Tag")
	check(not es[0].get_node("Hud/Tag").is_in_group("tagged"), "the other copy's Tag is untouched")


## A target that is freed and replaced is found again (the cache does not
## keep a freed node, and a miss is retried).
func t_Targets__cache_follows_replacement() -> void:
	var es := two_enemies()
	var e2: Node3D = es[1]
	apply(e2, [chain("a", [always()], [b("PropertyActuator", {"target_node": "Mesh", "property_name": "visible", "value": "false"})])])
	await frames(3)
	var old_mesh: Node = e2.get_node("Body/Mesh")
	old_mesh.free()
	await frames(2)
	var fresh := MeshInstance3D.new(); fresh.name = "Mesh"
	e2.get_node("Body").add_child(fresh)
	await frames(LBTargets_retry_frames() + 3)
	check(not fresh.visible, "a new Mesh with the same name is found", fresh.visible)


func LBTargets_retry_frames() -> int:
	return preload("res://addons/logic_bricks/core/logic_brick.gd").TARGET_LOOKUP_REFRESH_FRAMES


## Own children are searched first now, so naming one of them as the new
## parent must still be refused (Godot cannot parent a node under its child).
func t_Targets__parent_to_own_child_refused() -> void:
	var es := two_enemies()
	var e2: Node3D = es[1]
	apply(e2, [chain("a", [once()], [b("ParentActuator", {"mode": "set_parent", "parent_target_mode": "node_name", "parent_node": "Hud"})])])
	await frames(3)
	check(e2.get_parent() == level, "the node stays where it was", e2.get_parent())
	logger.take()  # the expected "cannot be parented to itself" warning
