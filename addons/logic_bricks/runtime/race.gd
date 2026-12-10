extends RefCounted

## LBRace: laps, checkpoints, countdown, race positions and lap times, used by
## the Race action and trigger, the Checkpoint trigger, Race Position,
## Teleport > Last Checkpoint, Follow Path's rubber-banding and Item Box.
##
## The race is kept as metadata on the current scene, so a new scene starts a
## new race. Each racer's progress is kept as metadata on the racer.
##
## Checkpoints: the children of one node (default name "Checkpoints"), in
## order. The first child is the start/finish line. Area3D children are passed
## by driving through them; any other Node3D counts within 4 units.
## Racers start just behind the start line; their first checkpoint to reach is
## child 2, so crossing the line at the start doesn't count as a lap.
##
## Generated scripts use this file as:
##     const LBRace = preload("res://addons/logic_bricks/runtime/race.gd")
##     LBRace.start(self, 3, "Checkpoints", "racers", 3.0)
##     LBRace.update(self, delta, "Checkpoints")      # every physics frame
##     place = LBRace.place(self)

const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")

const RACE_META := "_lb_race"
const RACER_META := "_lb_racer"
const NEAR_DISTANCE := 4.0
const WRONG_WAY_SECONDS := 1.0

## Best times per track (the scene's file path):
## {track: {"best_lap": seconds, "best_race": seconds}}. Saved and loaded by
## Save/Load > Best Times.
static var records: Dictionary = {}
static var _next_race_id: int = 0


# --- Race ---------------------------------------------------------------------

static func holder(node: Node) -> Node:
	if node == null or not node.is_inside_tree():
		return null
	var scene := node.get_tree().current_scene
	return scene if scene else node.get_tree().root


static func race(node: Node) -> Dictionary:
	var h := holder(node)
	if h == null or not h.has_meta(RACE_META):
		return {}
	return h.get_meta(RACE_META)


static func track_key(node: Node) -> String:
	var h := holder(node)
	if h == null:
		return ""
	return h.scene_file_path if not h.scene_file_path.is_empty() else str(h.name)


static func _new_race(node: Node, laps: int, checkpoints_name: String, group: String, countdown: float) -> Dictionary:
	_next_race_id += 1
	var r := {
		"id": _next_race_id,
		"laps": laps, "checkpoints": checkpoints_name, "group": group,
		"phase": "countdown" if countdown > 0.0 else "racing",
		"countdown_left": countdown, "count_number": int(ceil(countdown)), "count_ticks": 0,
		"go_count": 0 if countdown > 0.0 else 1, "over_count": 0,
		"time": 0.0, "frame": -1, "finish_order": [], "registered": [],
	}
	if countdown > 0.0:
		r["count_ticks"] = 1  # the first number shows right away
	holder(node).set_meta(RACE_META, r)
	return r


## Start a race once (later calls do nothing while it is set up). Use restart()
## to start again. countdown: seconds before Go (0 = go at once).
static func start(node: Node, laps: int, checkpoints_name: String, group: String, countdown: float) -> void:
	var r := race(node)
	if not r.is_empty() and bool(r.get("started", false)):
		return
	restart(node, laps, checkpoints_name, group, countdown)


static func restart(node: Node, laps: int, checkpoints_name: String, group: String, countdown: float) -> void:
	if holder(node) == null:
		return
	var r := _new_race(node, maxi(0, laps), checkpoints_name, group, maxf(0.0, countdown))
	r["started"] = true
	for racer in _racers(node, r):
		reset_racer(racer)


static func reset_racer(racer: Node) -> void:
	if racer.has_meta(RACER_META):
		racer.remove_meta(RACER_META)


static func phase(node: Node) -> String:
	return str(race(node).get("phase", ""))


## True while the countdown runs (racers can't drive yet).
static func driving_locked(node: Node) -> bool:
	var r := race(node)
	if r.is_empty() or str(r.get("phase", "")) != "countdown":
		return false
	var group := str(r.get("group", ""))
	return group.is_empty() or node.is_in_group(group)


## The number the countdown shows (3, 2, 1), 0 after Go.
static func countdown_number(node: Node) -> int:
	var r := race(node)
	return int(r.get("count_number", 0)) if str(r.get("phase", "")) == "countdown" else 0


static func race_time(node: Node) -> float:
	return float(race(node).get("time", 0.0))


static func _racers(node: Node, r: Dictionary) -> Array:
	var list: Array = []
	var group := str(r.get("group", ""))
	if not group.is_empty() and node.is_inside_tree():
		for racer in node.get_tree().get_nodes_in_group(group):
			if racer is Node3D:
				list.append(racer)
	for ref in r.get("registered", []):
		var racer = (ref as WeakRef).get_ref() if ref is WeakRef else null
		if racer is Node3D and not list.has(racer):
			list.append(racer)
	return list


static func checkpoints(node: Node, checkpoints_name: String) -> Array:
	var h := holder(node)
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


## Every physics frame: count the countdown down and follow every racer through
## the checkpoints. Several bricks may call it; it runs once per frame.
## With no race started yet, a race with no lap limit is made so the Checkpoint
## trigger works on its own (time trials).
static func update(node: Node, delta: float, checkpoints_name: String = "Checkpoints") -> void:
	if holder(node) == null:
		return
	var r := race(node)
	if r.is_empty():
		r = _new_race(node, 0, checkpoints_name, "", 0.0)
	if str(r.get("group", "")).is_empty() and not _is_registered(r, node):
		(r["registered"] as Array).append(weakref(node))
	var frame := Engine.get_physics_frames()
	if int(r["frame"]) == frame:
		return
	r["frame"] = frame
	match str(r["phase"]):
		"countdown":
			r["countdown_left"] = float(r["countdown_left"]) - delta
			var number := int(ceil(float(r["countdown_left"])))
			if float(r["countdown_left"]) <= 0.0:
				r["phase"] = "racing"
				r["count_number"] = 0
				r["go_count"] = int(r["go_count"]) + 1
			elif number != int(r["count_number"]):
				r["count_number"] = number
				r["count_ticks"] = int(r["count_ticks"]) + 1
		"racing":
			r["time"] = float(r["time"]) + delta
	if str(r["phase"]) == "countdown":
		return
	var cps := checkpoints(node, str(r.get("checkpoints", checkpoints_name)))
	var racers := _racers(node, r)
	for racer in racers:
		_track(racer, cps, r, delta)
	_rank(racers, cps, r)


static func _is_registered(r: Dictionary, node: Node) -> bool:
	for ref in r.get("registered", []):
		if ref is WeakRef and (ref as WeakRef).get_ref() == node:
			return true
	return false


# --- Racers -------------------------------------------------------------------

static func racer(node: Node) -> Dictionary:
	if not node.has_meta(RACER_META):
		node.set_meta(RACER_META, {
			"lap": 1, "next": 1, "last": 0, "passed": 0, "lap_start": 0.0,
			"lap_times": [], "best_lap": -1.0, "last_lap": -1.0, "finished": false, "finish_time": -1.0,
			"finish_place": 0, "place": 1, "total": 1, "wrong_way": false, "wrong_time": 0.0,
			"pass_events": 0, "lap_events": 0, "wrong_events": 0, "finish_events": 0,
			"best_events": 0, "record_events": 0, "last_pos": null, "frame": -1,
		})
	return node.get_meta(RACER_META)


static func _contains(checkpoint: Node3D, racer_node: Node3D) -> bool:
	if checkpoint is Area3D and (checkpoint as Area3D).monitoring and racer_node is PhysicsBody3D:
		if (checkpoint as Area3D).overlaps_body(racer_node):
			return true
	return checkpoint.global_position.distance_to(racer_node.global_position) <= NEAR_DISTANCE and not (checkpoint is Area3D and racer_node is PhysicsBody3D)


static func _track(racer_node: Node3D, cps: Array, r: Dictionary, delta: float) -> void:
	var rs := racer(racer_node)
	var frame := Engine.get_physics_frames()
	if int(rs["frame"]) == frame:
		return
	rs["frame"] = frame
	var count := cps.size()
	if count < 2 or bool(rs["finished"]):
		rs["wrong_way"] = false
		return
	if int(rs["next"]) >= count:
		rs["next"] = 0
	var next_cp: Node3D = cps[int(rs["next"])]
	if _contains(next_cp, racer_node):
		rs["last"] = int(rs["next"])
		rs["next"] = (int(rs["next"]) + 1) % count
		rs["passed"] = int(rs["passed"]) + 1
		rs["pass_events"] = int(rs["pass_events"]) + 1
		if int(rs["last"]) == 0:
			_complete_lap(racer_node, rs, r)
	# Wrong way: driving against the direction from the last checkpoint to the next
	var pos := racer_node.global_position
	var moved := Vector3.ZERO
	if "velocity" in racer_node:
		moved = racer_node.get("velocity")
	elif rs["last_pos"] is Vector3 and delta > 0.0:
		moved = (pos - (rs["last_pos"] as Vector3)) / delta
	rs["last_pos"] = pos
	moved.y = 0.0
	var track_dir: Vector3 = (cps[int(rs["next"])] as Node3D).global_position - (cps[int(rs["last"])] as Node3D).global_position
	track_dir.y = 0.0
	var backwards := moved.length() > 2.0 and track_dir.length() > 0.01 and moved.normalized().dot(track_dir.normalized()) < -0.5
	rs["wrong_time"] = float(rs["wrong_time"]) + delta if backwards else 0.0
	var wrong := float(rs["wrong_time"]) >= WRONG_WAY_SECONDS
	if wrong and not bool(rs["wrong_way"]):
		rs["wrong_events"] = int(rs["wrong_events"]) + 1
	rs["wrong_way"] = wrong


static func _complete_lap(racer_node: Node, rs: Dictionary, r: Dictionary) -> void:
	var now := float(r.get("time", 0.0))
	var lap_time := now - float(rs["lap_start"])
	rs["lap_start"] = now
	rs["last_lap"] = lap_time
	(rs["lap_times"] as Array).append(lap_time)
	rs["lap_events"] = int(rs["lap_events"]) + 1
	if float(rs["best_lap"]) < 0.0 or lap_time < float(rs["best_lap"]):
		rs["best_lap"] = lap_time
		rs["best_events"] = int(rs["best_events"]) + 1
	var human := not racer_node.has_meta("_lb_kart_ai")
	var key := track_key(racer_node)
	if human and not key.is_empty():
		var rec: Dictionary = records.get(key, {})
		if float(rec.get("best_lap", -1.0)) < 0.0 or lap_time < float(rec.get("best_lap", -1.0)):
			rec["best_lap"] = lap_time
			rs["record_events"] = int(rs["record_events"]) + 1
		records[key] = rec
	rs["lap"] = int(rs["lap"]) + 1
	var laps := int(r.get("laps", 0))
	if laps > 0 and int(rs["lap"]) > laps:
		rs["lap"] = laps
		rs["finished"] = true
		rs["finish_time"] = now
		var order: Array = r["finish_order"]
		order.append(weakref(racer_node))
		rs["finish_place"] = order.size()
		rs["finish_events"] = int(rs["finish_events"]) + 1
		if human and not key.is_empty():
			var rec: Dictionary = records.get(key, {})
			if float(rec.get("best_race", -1.0)) < 0.0 or now < float(rec.get("best_race", -1.0)):
				rec["best_race"] = now
				rs["record_events"] = int(rs["record_events"]) + 1
			records[key] = rec


static func _rank(racers: Array, cps: Array, r: Dictionary) -> void:
	var scored: Array = []
	for racer_node in racers:
		var rs := racer(racer_node)
		var score := 0.0
		if bool(rs["finished"]):
			score = 1.0e12 - float(rs["finish_place"])
		else:
			score = float(rs["passed"]) * 1.0e6
			if cps.size() >= 2:
				score -= (racer_node as Node3D).global_position.distance_to((cps[int(rs["next"]) % cps.size()] as Node3D).global_position)
		scored.append([score, racer_node])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	for i in scored.size():
		var rs := racer(scored[i][1])
		rs["place"] = i + 1
		rs["total"] = scored.size()
	if not racers.is_empty() and str(r["phase"]) == "racing" and int(r.get("laps", 0)) > 0:
		var all_done := true
		for racer_node in racers:
			if not bool(racer(racer_node)["finished"]):
				all_done = false
				break
		if all_done:
			r["phase"] = "finished"
			r["over_count"] = int(r["over_count"]) + 1


# --- Reading a racer ------------------------------------------------------------

static func place(node: Node) -> int:
	return int(racer(node)["place"])


static func total(node: Node) -> int:
	return int(racer(node)["total"])


static func lap(node: Node) -> int:
	return int(racer(node)["lap"])


static func laps(node: Node) -> int:
	return int(race(node).get("laps", 0))


static func is_finished(node: Node) -> bool:
	return bool(racer(node)["finished"])


static func is_wrong_way(node: Node) -> bool:
	return bool(racer(node)["wrong_way"])


## Seconds on the lap being driven.
static func lap_time(node: Node) -> float:
	var rs := racer(node)
	if bool(rs["finished"]):
		return float(rs["last_lap"])
	return maxf(0.0, race_time(node) - float(rs["lap_start"]))


static func best_lap(node: Node) -> float:
	return float(racer(node)["best_lap"])


## The racer's whole race time (frozen when it finishes).
static func racer_time(node: Node) -> float:
	var rs := racer(node)
	return float(rs["finish_time"]) if bool(rs["finished"]) else race_time(node)


static func record_lap(node: Node) -> float:
	return float(records.get(track_key(node), {}).get("best_lap", -1.0))


static func record_race(node: Node) -> float:
	return float(records.get(track_key(node), {}).get("best_race", -1.0))


static func event_count(node: Node, event: String) -> int:
	return int(racer(node).get(event + "_events", 0))


static func last_checkpoint_index(node: Node) -> int:
	return int(racer(node)["last"])


## Where to put a racer back on the track: the last checkpoint it passed,
## looking toward the next one. Returns {} when there are no checkpoints.
static func respawn_point(node: Node, checkpoints_name: String = "") -> Dictionary:
	var r := race(node)
	var name := checkpoints_name if not checkpoints_name.is_empty() else str(r.get("checkpoints", "Checkpoints"))
	var cps := checkpoints(node, name)
	if cps.is_empty():
		return {}
	var rs := racer(node)
	var last: Node3D = cps[clampi(int(rs["last"]), 0, cps.size() - 1)]
	var next: Node3D = cps[(int(rs["last"]) + 1) % cps.size()]
	var dir := next.global_position - last.global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = -last.global_basis.z
		dir.y = 0.0
	return {"position": last.global_position, "direction": dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD}


## Teleport > Last Checkpoint: put the racer on its last checkpoint, facing the
## way the track goes. A kart (Vehicle Physics) turns its body and stops; any
## other node turns only its Facing Node (the mesh). Returns false without checkpoints.
static func respawn(node: Node3D, checkpoints_name: String = "", facing_name: String = "", forward_axis: String = "-z", height: float = 0.5) -> bool:
	var point := respawn_point(node, checkpoints_name)
	if point.is_empty():
		push_warning("Teleport: no checkpoints found for Last Checkpoint (set Checkpoints Node, or start a race).")
		return false
	var dir: Vector3 = point["direction"]
	node.global_position = (point["position"] as Vector3) + Vector3.UP * height
	if node.has_meta("_lb_kart"):
		var kart_state: Dictionary = node.get_meta("_lb_kart")
		var axis := str(kart_state.get("forward_axis", "-z"))
		var b := node.global_basis
		var forward := -b.z
		match axis:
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
	var rs := racer(node)
	rs["wrong_time"] = 0.0
	rs["wrong_way"] = false
	return true


# --- Text helpers (Text action > Format) ---------------------------------------

## 83.456 -> "01:23.456". Negative (no time yet) -> "--:--.---".
static func format_time(seconds) -> String:
	var value := float(seconds)
	if value < 0.0:
		return "--:--.---"
	var total_ms := int(round(value * 1000.0))
	@warning_ignore("integer_division")
	var minutes := total_ms / 60000
	@warning_ignore("integer_division")
	var secs := (total_ms / 1000) % 60
	var ms := total_ms % 1000
	return "%02d:%02d.%03d" % [minutes, secs, ms]


## 1 -> "1st", 2 -> "2nd", 11 -> "11th", 23 -> "23rd".
static func ordinal(number) -> String:
	var n := int(number)
	var suffix := "th"
	if not (n % 100 in [11, 12, 13]):
		match n % 10:
			1:
				suffix = "st"
			2:
				suffix = "nd"
			3:
				suffix = "rd"
	return "%d%s" % [n, suffix]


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
	for track in data:
		if not data[track] is Dictionary:
			continue
		var rec: Dictionary = records.get(track, {})
		for key in ["best_lap", "best_race"]:
			var saved := float(data[track].get(key, -1.0))
			if saved >= 0.0 and (float(rec.get(key, -1.0)) < 0.0 or saved < float(rec.get(key, -1.0))):
				rec[key] = saved
		records[track] = rec
	return true
