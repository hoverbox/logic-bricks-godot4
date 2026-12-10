extends Node

## Shared coordinator for the Hit Stop action.
##
## Engine.time_scale is global, so every Hit Stop on every node goes through one
## coordinator. It remembers the time scale from before the first stop began and
## puts it back only when the last running stop has ended. While several stops
## overlap, the strongest one (the lowest time scale) wins.
##
## The coordinator lives under the SceneTree root and counts real time, so a stop
## still ends when the node that started it is freed, changes state, or the
## scene changes.
##
## Generated scripts use this file as:
##     const LBHitStop = preload("res://addons/logic_bricks/runtime/hit_stop.gd")
##     LBHitStop.start(self, "label", 0.06, 0.0, false)

const META := "_lb_hit_stop_coordinator"

var _base_time_scale := 1.0
var _stops := {}  # key -> {"end": int (usec), "scale": float}


## Start (or restart) a stop. With restart off, a stop that is still running
## for this node and key is left alone.
static func start(owner: Node, key: String, duration: float, stopped_time_scale: float, restart: bool) -> void:
	if owner == null or not owner.is_inside_tree():
		return
	var coordinator = _coordinator(owner.get_tree())
	if coordinator:
		coordinator._begin("%d:%s" % [owner.get_instance_id(), key], duration, stopped_time_scale, restart)


static func is_active(owner: Node, key: String) -> bool:
	if owner == null or not Engine.has_meta(META):
		return false
	var coordinator = Engine.get_meta(META)
	return is_instance_valid(coordinator) and coordinator._stops.has("%d:%s" % [owner.get_instance_id(), key])


static func _coordinator(tree: SceneTree):
	if tree == null:
		return null
	if Engine.has_meta(META):
		var existing = Engine.get_meta(META)
		if is_instance_valid(existing):
			return existing
	var coordinator = load("res://addons/logic_bricks/runtime/hit_stop.gd").new()
	coordinator.name = "LogicBricksHitStop"
	coordinator.process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.set_meta(META, coordinator)
	# Deferred: the root may be busy adding/removing children this frame.
	tree.root.add_child.call_deferred(coordinator)
	return coordinator


func _begin(key: String, duration: float, stopped_time_scale: float, restart: bool) -> void:
	if _stops.has(key) and not restart:
		return
	if _stops.is_empty():
		_base_time_scale = Engine.time_scale
	_stops[key] = {
		"end": Time.get_ticks_usec() + int(maxf(duration, 0.001) * 1000000.0),
		"scale": clampf(stopped_time_scale, 0.0, 1.0),
	}
	_apply()


func _apply() -> void:
	if _stops.is_empty():
		Engine.time_scale = _base_time_scale
		return
	var lowest := 1.0
	for stop in _stops.values():
		lowest = minf(lowest, stop["scale"])
	Engine.time_scale = lowest


func _process(_delta: float) -> void:
	if _stops.is_empty():
		return
	var now := Time.get_ticks_usec()
	var ended := false
	for key in _stops.keys():
		if int(_stops[key]["end"]) <= now:
			_stops.erase(key)
			ended = true
	if ended:
		_apply()


func _exit_tree() -> void:
	# Never leave the game frozen if the coordinator itself goes away.
	if not _stops.is_empty():
		_stops.clear()
		Engine.time_scale = _base_time_scale
	if Engine.has_meta(META) and Engine.get_meta(META) == self:
		Engine.remove_meta(META)
