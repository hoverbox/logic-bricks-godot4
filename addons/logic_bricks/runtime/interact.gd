extends RefCounted

## Helpers for the Interact trigger.
##
## Every object with an Interact trigger registers itself (with its range and
## facing angle). Each frame, for each player, only ONE object is "the one the
## player would interact with": the closest one in range that the player is
## facing. So two chests side by side never open together, and only one prompt
## shows at a time.
##
## Generated scripts use this file as:
##     const LBInteract = preload("res://addons/logic_bricks/runtime/interact.gd")
##     LBInteract.register(self, "player", 2.0, 70.0, "Body", "-z", "chain_key")   # once, in _ready()
##
## Which way the player faces uses the same Forward Axis settings and math as
## Look At Input, so the object in front of the player's mesh is the one chosen.
##     if LBInteract.is_current(self, "chain_key"): ...

const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")

const GROUP := "_lb_interactables"
const SETTINGS_META := "_lb_interact"

static var _frame := -1
static var _current: Dictionary = {}   # player group -> current object (this frame)


## Register one Interact trigger. trigger_key keeps several Interact triggers on
## the same object apart (e.g. "talk" at range 3 and "pick up" at range 1, or one
## per player group), so each keeps its own range, angle and player group.
static func register(node: Node3D, player_group: String, max_range: float, max_angle: float, facing_name: String, forward_axis: String = "-z", trigger_key: String = "") -> void:
	node.add_to_group(GROUP)
	var all: Dictionary = node.get_meta(SETTINGS_META, {}) if _is_keyed(node) else {}
	all[trigger_key] = {
		"player_group": player_group,
		"range": max_range,
		"angle": max_angle,
		"facing": facing_name,
		"forward_axis": forward_axis,
	}
	node.set_meta(SETTINGS_META, all)
	_frame = -1  # recompute with the new object


## True when this object is the one its player would interact with right now
## AND this particular trigger's own range and angle are met.
static func is_current(node: Node3D, trigger_key: String = "") -> bool:
	if not _is_keyed(node):
		return false
	var all: Dictionary = node.get_meta(SETTINGS_META)
	if not all.has(trigger_key):
		return false
	var settings: Dictionary = all[trigger_key]
	var frame := Engine.get_physics_frames() * 2 + 1 if Engine.is_in_physics_frame() else Engine.get_process_frames() * 2
	if frame != _frame:
		_frame = frame
		_current.clear()
	var group_name: String = settings["player_group"]
	if not _current.has(group_name):
		_current[group_name] = _find_current(node.get_tree(), group_name)
	if _current[group_name] != node:
		return false
	return _score(node, settings) < INF


## Settings are stored as {trigger_key: settings}. Older saves stored a single
## settings dictionary directly; treat those as not registered (re-registered on _ready).
static func _is_keyed(node: Node) -> bool:
	if not node.has_meta(SETTINGS_META):
		return false
	var all = node.get_meta(SETTINGS_META)
	if not (all is Dictionary):
		return false
	for value in all.values():
		if not (value is Dictionary):
			return false
	return true


## The player in a group closest to node (or null).
static func nearest_player(node: Node3D, group_name: String) -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for player in node.get_tree().get_nodes_in_group(group_name):
		if player is Node3D and player != node:
			var distance: float = player.global_position.distance_squared_to(node.global_position)
			if distance < best_distance:
				best_distance = distance
				best = player
	return best


static func _facing_node(player: Node3D, facing_name: String) -> Node3D:
	if facing_name.is_empty():
		return player
	var found := player.find_child(facing_name, true, false)
	return found if found is Node3D else player


static func _find_current(tree: SceneTree, group_name: String) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	for candidate in tree.get_nodes_in_group(GROUP):
		if not (candidate is Node3D) or not candidate.is_visible_in_tree() or not _is_keyed(candidate):
			continue
		# An object competes with its best-scoring trigger for this player group.
		for settings in (candidate.get_meta(SETTINGS_META) as Dictionary).values():
			if settings["player_group"] != group_name:
				continue
			var score := _score(candidate, settings)
			if score < best_score:
				best_score = score
				best = candidate
	return best


## How good a target this object is for one trigger's settings (lower is better),
## or INF when the player is out of range or not facing it.
static func _score(candidate: Node3D, settings: Dictionary) -> float:
	var player := nearest_player(candidate, settings["player_group"])
	if player == null:
		return INF
	var offset: Vector3 = candidate.global_position - player.global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance > float(settings["range"]):
		return INF
	var facing := _facing_node(player, settings["facing"])
	var forward := LBLockOn.facing_direction(facing, settings["forward_axis"])
	var angle := 0.0
	if distance > 0.05 and forward.length() > 0.001:
		angle = rad_to_deg(forward.normalized().angle_to(offset / distance))
	if angle > float(settings["angle"]) + 0.001:  # tolerance so 180 really means any direction
		return INF
	# Mostly the closest; looking more directly at something breaks ties.
	return distance * (1.0 + angle / 90.0)


## Show the prompt (a child such as a Label3D "Prompt") only while current.
static func show_prompt(node: Node, prompt_name: String, visible: bool) -> void:
	if prompt_name.is_empty():
		return
	var prompt := node.find_child(prompt_name, true, false)
	if prompt and "visible" in prompt:
		prompt.visible = visible
