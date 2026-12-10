extends RefCounted

## LBCheckpoints: checkpoints passed in order, laps, lap times and best times,
## and progress for ranking. Used by the Checkpoint trigger, the Rank action
## (Checkpoint Progress), Teleport > Last Checkpoint, Path Follow's
## rubber-banding and Save/Load > Best Times.
##
## Works for race tracks, time trials, flying through rings, parkour courses or
## platformer respawn points.
##
## Checkpoints: the children of one node (e.g. "Checkpoints"), in order. The
## first child is the start (and finish) line. Area3D children are passed by
## going through them; any other Node3D counts within 4 units.
## Movers start just behind the first checkpoint; the first one to reach is
## child 2, so crossing the start line at the start doesn't count as a lap.
##
## Each mover's progress is kept as metadata on that node. The finish order is
## kept on the current scene, so a new scene starts fresh.
##
## Generated scripts use this file as:
##     const LBCheckpoints = preload("res://addons/logic_bricks/runtime/checkpoints.gd")
##     LBCheckpoints.update(self, delta, "Checkpoints", 3, true)   # every physics frame
##     lap = LBCheckpoints.lap(self)

const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")

const SCENE_META := "_lb_checkpoints"
const MOVER_META := "_lb_checkpoint_progress"
const NEAR_DISTANCE := 4.0
const WRONG_WAY_SECONDS := 1.0

## Best times per course (scene file path + checkpoints node name):
## {course: {"best_lap": seconds, "best_total": seconds}}. Saved and loaded by
## Save/Load > Best Times.
static var records: Dictionary = {}


static func _scene_holder(node: Node) -> Node:
	if node == null or not node.is_inside_tree():
		return null
	var scene := node.get_tree().current_scene
	return scene if scene else node.get_tree().root


static func _scene_state(node: Node) -> Dictionary:
	var h := _scene_holder(node)
	if h == null:
		return {}
	if not h.has_meta(SCENE_META):
		h.set_meta(SCENE_META, {"finish_order": []})
	return h.get_meta(SCENE_META)


static func course_key(node: Node) -> String:
	var h := _scene_holder(node)
	if h == null:
		return ""
	var scene_name := h.scene_file_path if not h.scene_file_path.is_empty() else str(h.name)
	return "%s:%s" % [scene_name, str(progress(node).get("checkpoints", ""))]


static func checkpoint_nodes(node: Node, checkpoints_name: String) -> Array:
	var h := _scene_holder(node)
	if h == null or checkpoints_name.is_empty():
		return []
	var parent := h.find_child(checkpoints_name, true, false)
	if parent == null and h.name == checkpoints_name:
		parent = h
	var list: Array = []
	if parent:
		for child in parent.get_children():
			if child is Node3D:
				list.append(child)
	return list


# --- Progress -------------------------------------------------------------------

static func progress(node: Node) -> Dictionary:
	if not node.has_meta(MOVER_META):
		node.set_meta(MOVER_META, {
			"checkpoints": "", "laps": 0, "lap": 1, "next": 1, "last": 0, "passed": 0,
			"timing": false, "time": 0.0, "lap_start": 0.0, "lap_times": [], "best_lap": -1.0,
			"last_lap": -1.0, "finished": false, "finish_time": -1.0, "finish_place": 0,
			"wrong_way": false, "wrong_time": 0.0, "pass_events": 0, "lap_events": 0,
			"finish_events": 0, "best_events": 0, "record_events": 0,
			"last_pos": null, "start_pos": null, "frame": -1,
		})
	return node.get_meta(MOVER_META)


static func reset(node: Node) -> void:
	if node.has_meta(MOVER_META):
		node.remove_meta(MOVER_META)


static func _contains(checkpoint: Node3D, mover: Node3D) -> bool:
	if checkpoint is Area3D and mover is PhysicsBody3D:
		return (checkpoint as Area3D).monitoring and (checkpoint as Area3D).overlaps_body(mover)
	return checkpoint.global_position.distance_to(mover.global_position) <= NEAR_DISTANCE


## Every physics frame: follow this node through the checkpoints. Safe to call
## from several bricks: it runs once per frame.
## laps: 0 = no limit. time_from_start: true = the timer runs from the first
## frame; false = it starts when the node first moves (after a countdown).
static func update(node: Node3D, delta: float, checkpoints_name: String, laps: int = 0, time_from_start: bool = false) -> void:
	var p := progress(node)
	var frame := Engine.get_physics_frames()
	if int(p["frame"]) == frame:
		return
	p["frame"] = frame
	p["checkpoints"] = checkpoints_name
	p["laps"] = maxi(0, laps)
	var pos := node.global_position
	if p["start_pos"] == null:
		p["start_pos"] = pos
	if not bool(p["timing"]) and (time_from_start or pos.distance_to(p["start_pos"]) > 0.05):
		p["timing"] = true
	if bool(p["timing"]) and not bool(p["finished"]):
		p["time"] = float(p["time"]) + delta
	var cps := checkpoint_nodes(node, checkpoints_name)
	var count := cps.size()
	if count < 2 or bool(p["finished"]):
		p["wrong_way"] = false
		p["last_pos"] = pos
		return
	if int(p["next"]) >= count:
		p["next"] = 0
	if _contains(cps[int(p["next"])], node):
		p["last"] = int(p["next"])
		p["next"] = (int(p["next"]) + 1) % count
		p["passed"] = int(p["passed"]) + 1
		p["pass_events"] = int(p["pass_events"]) + 1
		if int(p["last"]) == 0:
			_complete_lap(node, p)
	# Wrong way: moving against the direction from the last checkpoint to the next
	var moved := Vector3.ZERO
	if "velocity" in node:
		moved = node.get("velocity")
	elif p["last_pos"] is Vector3 and delta > 0.0:
		moved = (pos - (p["last_pos"] as Vector3)) / delta
	p["last_pos"] = pos
	moved.y = 0.0
	var dir: Vector3 = (cps[int(p["next"])] as Node3D).global_position - (cps[int(p["last"])] as Node3D).global_position
	dir.y = 0.0
	var backwards := moved.length() > 2.0 and dir.length() > 0.01 and moved.normalized().dot(dir.normalized()) < -0.5
	p["wrong_time"] = float(p["wrong_time"]) + delta if backwards else 0.0
	var wrong := float(p["wrong_time"]) >= WRONG_WAY_SECONDS
	p["wrong_way"] = wrong


static func _complete_lap(node: Node, p: Dictionary) -> void:
	var now := float(p["time"])
	var lap_time := now - float(p["lap_start"])
	p["lap_start"] = now
	p["last_lap"] = lap_time
	(p["lap_times"] as Array).append(lap_time)
	p["lap_events"] = int(p["lap_events"]) + 1
	if float(p["best_lap"]) < 0.0 or lap_time < float(p["best_lap"]):
		p["best_lap"] = lap_time
		p["best_events"] = int(p["best_events"]) + 1
	var counts := _counts_for_records(node)
	var key := course_key(node)
	if counts:
		_record(key, "best_lap", lap_time, p)
	p["lap"] = int(p["lap"]) + 1
	var laps := int(p["laps"])
	if laps > 0 and int(p["lap"]) > laps:
		p["lap"] = laps
		p["finished"] = true
		p["finish_time"] = now
		var order: Array = _scene_state(node).get("finish_order", [])
		order.append(weakref(node))
		p["finish_place"] = order.size()
		p["finish_events"] = int(p["finish_events"]) + 1
		if counts:
			_record(key, "best_total", now, p)


## AI drivers (Path Follow driving Vehicle Physics) don't set records.
static func _counts_for_records(node: Node) -> bool:
	return not node.has_meta("_lb_kart_ai")


static func _record(key: String, field: String, value: float, p: Dictionary) -> void:
	if key.is_empty():
		return
	var rec: Dictionary = records.get(key, {})
	if float(rec.get(field, -1.0)) < 0.0 or value < float(rec.get(field, -1.0)):
		rec[field] = value
		p["record_events"] = int(p["record_events"]) + 1
	records[key] = rec


## How far along the course: laps and checkpoints passed, minus the distance to
## the next checkpoint. Finished movers are ahead of everyone, in finish order.
static func progress_score(node: Node3D) -> float:
	var p := progress(node)
	if bool(p["finished"]):
		return 1.0e12 - float(p["finish_place"])
	var score := float(p["passed"]) * 1.0e6
	var cps := checkpoint_nodes(node, str(p["checkpoints"]))
	if cps.size() >= 2:
		score -= node.global_position.distance_to((cps[int(p["next"]) % cps.size()] as Node3D).global_position)
	return score


# --- Reading progress -------------------------------------------------------------

static func lap(node: Node) -> int:
	return int(progress(node)["lap"])


static func laps(node: Node) -> int:
	return int(progress(node)["laps"])


static func is_finished(node: Node) -> bool:
	return bool(progress(node)["finished"])


static func is_wrong_way(node: Node) -> bool:
	return bool(progress(node)["wrong_way"])


static func lap_time(node: Node) -> float:
	var p := progress(node)
	if bool(p["finished"]):
		return float(p["last_lap"])
	return maxf(0.0, float(p["time"]) - float(p["lap_start"]))


static func best_lap(node: Node) -> float:
	return float(progress(node)["best_lap"])


## Time since the timer started (stops at the finish).
static func total_time(node: Node) -> float:
	var p := progress(node)
	return float(p["finish_time"]) if bool(p["finished"]) else float(p["time"])


static func finish_place(node: Node) -> int:
	return int(progress(node)["finish_place"])


static func record_lap(node: Node) -> float:
	return float(records.get(course_key(node), {}).get("best_lap", -1.0))


static func record_total(node: Node) -> float:
	return float(records.get(course_key(node), {}).get("best_total", -1.0))


static func event_count(node: Node, event: String) -> int:
	return int(progress(node).get(event + "_events", 0))


static func last_checkpoint_index(node: Node) -> int:
	return int(progress(node)["last"])


## Where to put a mover back on the course: the last checkpoint it passed,
## facing toward the next one. {} when there are no checkpoints.
static func respawn_point(node: Node, checkpoints_name: String = "") -> Dictionary:
	var p := progress(node)
	var name := checkpoints_name if not checkpoints_name.is_empty() else str(p["checkpoints"])
	var cps := checkpoint_nodes(node, name)
	if cps.is_empty():
		return {}
	var last: Node3D = cps[clampi(int(p["last"]), 0, cps.size() - 1)]
	var next: Node3D = cps[(int(p["last"]) + 1) % cps.size()]
	var dir := next.global_position - last.global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = -last.global_basis.z
		dir.y = 0.0
	return {"position": last.global_position, "direction": dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD}


## Teleport > Last Checkpoint: put the node on its last checkpoint, facing the
## way the course goes. A Vehicle Physics kart turns its body and stops;
## anything else turns only its Facing Node (the mesh).
static func respawn(node: Node3D, checkpoints_name: String = "", facing_name: String = "", forward_axis: String = "-z", height: float = 0.5) -> bool:
	var point := respawn_point(node, checkpoints_name)
	if point.is_empty():
		push_warning("Teleport: no checkpoints found for Last Checkpoint (set Checkpoints Node, or add a Checkpoint trigger).")
		return false
	var dir: Vector3 = point["direction"]
	node.global_position = (point["position"] as Vector3) + Vector3.UP * height
	if node.has_meta("_lb_kart"):
		var kart_state: Dictionary = node.get_meta("_lb_kart")
		var b := node.global_basis
		var forward := -b.z
		match str(kart_state.get("forward_axis", "-z")):
			"+z":
				forward = b.z
			"+x":
				forward = b.x
			"-x":
				forward = -b.x
		forward.y = 0.0
		if forward.length() > 0.001:
			node.rotate_y(forward.normalized().signed_angle_to(dir, Vector3.UP))
		kart_state["speed"] = 0.0
		kart_state["drifting"] = false
		kart_state["drift_pending"] = false
		kart_state["charge"] = 0
	elif not facing_name.is_empty():
		var facing := node.find_child(facing_name, true, false)
		if facing is Node3D:
			LBLockOn.turn_toward(facing, (facing as Node3D).global_position + dir, forward_axis, 1.0)
	var p := progress(node)
	p["wrong_time"] = 0.0
	p["wrong_way"] = false
	return true


# --- Best times (Save/Load > Best Times) ----------------------------------------

static func save_best_times(path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Save/Load: could not write best times to %s" % path)
		return false
	file.store_string(JSON.stringify(records))
	file.close()
	return true


## Merge saved best times into the records (the faster time wins).
static func load_best_times(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return false
	for course in data:
		if not data[course] is Dictionary:
			continue
		var rec: Dictionary = records.get(course, {})
		for key in ["best_lap", "best_total"]:
			var saved := float(data[course].get(key, -1.0))
			if saved >= 0.0 and (float(rec.get(key, -1.0)) < 0.0 or saved < float(rec.get(key, -1.0))):
				rec[key] = saved
		records[course] = rec
	return true
