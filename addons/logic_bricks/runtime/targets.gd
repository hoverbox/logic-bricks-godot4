extends RefCounted

## How Logic Bricks finds the node a brick names. Every brick uses this one
## rule, so a brick on one copy of an enemy never acts on another copy's child.
##
##   ""                 -> null
##   "Self" (any case)  -> the node running the brick
##   A path: "Body/Ray", "../Door", "%HealthBar", "/root/Main/Hud"
##                      -> that path from the node, then from its scene instance
##                         (owner), then from the level. If the path no longer
##                         exists, its last part is searched for as a name.
##   A name             -> the node itself and its own children first, then
##                         outwards one parent at a time: the parent and the
##                         rest of its children (the other parts of the same
##                         copy), then the grandparent's, and so on up to the
##                         level and the autoloads. Nearest wins.
##
## type_name ("Camera3D", "AnimationTree"...) skips same-named nodes of other
## types. Names may use * and ? wildcards, like Node.find_child().
##
## Generated scripts use this file through their _lb_find_target() helper
## (LogicBrick._append_target_finder()), which also caches the result:
##     const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")
##     var door := LBTargets.search(self, "Door")
## Runtime helpers (Lock-On, Knockback, Signals...) call search() directly.


## top: stop widening the search after this ancestor (the editor passes the
## edited scene root, so it never searches the editor's own UI).
static func search(from: Node, target: String, type_name: String = "", top: Node = null) -> Node:
	target = target.strip_edges()
	if from == null or target.is_empty() or (top == null and not from.is_inside_tree()):
		return null
	if target.to_lower() == "self":
		return from if _type_ok(from, type_name) else null
	if "/" in target or target.begins_with("%"):
		for root in path_roots(from, top):
			var by_path := root.get_node_or_null(NodePath(target))
			if by_path and _type_ok(by_path, type_name):
				return by_path
		target = target.get_file().trim_prefix("%")
		if target.is_empty() or target == ".." or target == ".":
			return null
	# The node and everything under it.
	var found := _match_in(from, target, type_name)
	if found:
		return found
	# Then outwards: each ancestor, and the branches beside the way we came up.
	# Each part of the tree is searched once.
	var came_from := from
	var ancestor := from.get_parent()
	while ancestor:
		if String(ancestor.name).match(target) and _type_ok(ancestor, type_name):
			return ancestor
		for branch in ancestor.get_children():
			if branch != came_from:
				found = _match_in(branch, target, type_name)
				if found:
					return found
		if ancestor == top:
			break
		came_from = ancestor
		ancestor = ancestor.get_parent()
	return null


## True when found is the node itself or under it: the brick's own part of the
## tree. A target found further out can be replaced by a nearer one later, so
## callers that cache a result check those again from time to time.
static func is_own(from: Node, found: Node) -> bool:
	return found == from or from.is_ancestor_of(found)


## Where a typed path is tried from, in order: the node, its scene instance,
## the level, the tree root (or only the node and top, when top is given).
static func path_roots(from: Node, top: Node = null) -> Array[Node]:
	var roots: Array[Node] = [from]
	if top:
		roots.append(top)
		return roots
	var tree := from.get_tree()
	if from.owner and from.owner != tree.current_scene:
		roots.append(from.owner)
	if tree.current_scene:
		roots.append(tree.current_scene)
	roots.append(tree.root)
	return roots


static func _match_in(root: Node, pattern: String, type_name: String) -> Node:
	if String(root.name).match(pattern) and _type_ok(root, type_name):
		return root
	var matches := root.find_children(pattern, type_name, true, false)
	return matches[0] if not matches.is_empty() else null


## What a brick field should store to point at node: its name when the name
## alone leads search() back to it, otherwise the path from the brick's node.
## Used by the editor when a node is dropped or picked (scene_root is the
## edited scene, so the search stays inside it).
static func reference_for(brick_node: Node, node: Node, scene_root: Node) -> String:
	if node == null:
		return ""
	if brick_node == null or scene_root == null:
		return str(node.name)
	if search(brick_node, str(node.name), "", scene_root) == node:
		return str(node.name)
	return str(brick_node.get_path_to(node))


## Every node in root's tree a name matches (for the editor's warning that a
## name is ambiguous). Not used at runtime.
static func count_matches(root: Node, node_name: String) -> int:
	if root == null or node_name.strip_edges().is_empty():
		return 0
	var pattern := node_name.strip_edges().get_file().trim_prefix("%")
	var count := 1 if String(root.name).match(pattern) else 0
	return count + root.find_children(pattern, "", true, false).size()


static func _type_ok(node: Node, type_name: String) -> bool:
	if type_name.is_empty() or node.is_class(type_name):
		return true
	var script: Script = node.get_script()
	while script:
		if script.get_global_name() == type_name:
			return true
		script = script.get_base_script()
	return false
