extends RefCounted

## LBTimer: countdowns and stopwatches for the Timer action and trigger.
## A 3, 2, 1, Go before a race, a 60-second level timer, a bomb fuse, a speedrun
## clock with lap times.
##
## Timers are kept by name as metadata on the node that has the Timer action.
## They count while that node processes, so they stop when the game is paused.
##
## Generated scripts use this file as:
##     const LBTimer = preload("res://addons/logic_bricks/runtime/timer.gd")
##     LBTimer.start_countdown(self, "start", 3.0)
##     LBTimer.update(self, delta)          # every frame (Timer action)
##     seconds = LBTimer.time(self, "start")

const META := "_lb_timers"


static func _timers(node: Object) -> Dictionary:
	if not node.has_meta(META):
		node.set_meta(META, {})
	return node.get_meta(META)


static func timer(node: Object, timer_name: String) -> Dictionary:
	if not is_instance_valid(node):
		return {}
	var timers := _timers(node)
	if not timers.has(timer_name):
		timers[timer_name] = {
			"mode": "stopwatch", "time": 0.0, "running": false, "whole": 0,
			"tick_events": 0, "finish_events": 0, "start_events": 0, "lap_events": 0,
			"lap_start": 0.0, "last_lap": -1.0, "best_lap": -1.0, "best_events": 0,
		}
	return timers[timer_name]


static func _whole(t: Dictionary) -> int:
	if t["mode"] == "countdown":
		return 0 if float(t["time"]) <= 0.0 else maxi(1, int(ceil(float(t["time"]) - 0.0001)))
	return int(floor(float(t["time"])))


static func start_countdown(node: Object, timer_name: String, seconds: float) -> void:
	var t := timer(node, timer_name)
	t["mode"] = "countdown"
	t["time"] = maxf(0.0, seconds)
	t["running"] = seconds > 0.0
	t["start_events"] = int(t["start_events"]) + 1
	t["whole"] = _whole(t)
	t["tick_events"] = int(t["tick_events"]) + 1  # the first number shows right away
	if seconds <= 0.0:
		t["finish_events"] = int(t["finish_events"]) + 1


static func start_stopwatch(node: Object, timer_name: String) -> void:
	var t := timer(node, timer_name)
	t["mode"] = "stopwatch"
	t["time"] = 0.0
	t["lap_start"] = 0.0
	t["running"] = true
	t["whole"] = 0
	t["start_events"] = int(t["start_events"]) + 1


static func pause(node: Object, timer_name: String) -> void:
	timer(node, timer_name)["running"] = false


static func resume(node: Object, timer_name: String) -> void:
	var t := timer(node, timer_name)
	if t["mode"] == "stopwatch" or float(t["time"]) > 0.0:
		t["running"] = true


static func stop(node: Object, timer_name: String) -> void:
	var t := timer(node, timer_name)
	t["running"] = false
	t["time"] = 0.0
	t["lap_start"] = 0.0
	t["whole"] = 0


## Add (or with a negative number, take away) seconds: bonus time, penalties.
static func add_time(node: Object, timer_name: String, seconds: float) -> void:
	var t := timer(node, timer_name)
	t["time"] = maxf(0.0, float(t["time"]) + seconds)


## Stopwatch: finish a lap (keeps the lap time and the best lap).
static func lap(node: Object, timer_name: String) -> void:
	var t := timer(node, timer_name)
	var lap_time := float(t["time"]) - float(t["lap_start"])
	t["lap_start"] = float(t["time"])
	t["last_lap"] = lap_time
	t["lap_events"] = int(t["lap_events"]) + 1
	if float(t["best_lap"]) < 0.0 or lap_time < float(t["best_lap"]):
		t["best_lap"] = lap_time
		t["best_events"] = int(t["best_events"]) + 1


## Count every running timer on this node. Called every frame by the Timer action.
static func update(node: Object, delta: float) -> void:
	if not is_instance_valid(node) or not node.has_meta(META):
		return
	for timer_name in _timers(node):
		var t: Dictionary = _timers(node)[timer_name]
		if not bool(t["running"]):
			continue
		if t["mode"] == "countdown":
			t["time"] = float(t["time"]) - delta
			if float(t["time"]) <= 0.0:
				t["time"] = 0.0
				t["running"] = false
				t["whole"] = 0
				t["finish_events"] = int(t["finish_events"]) + 1
				continue
		else:
			t["time"] = float(t["time"]) + delta
		var whole := _whole(t)
		if whole != int(t["whole"]):
			t["whole"] = whole
			t["tick_events"] = int(t["tick_events"]) + 1


static func time(node: Object, timer_name: String) -> float:
	return float(timer(node, timer_name).get("time", 0.0))


## Whole seconds: a countdown shows 3, 2, 1 (rounded up); a stopwatch rounds down.
static func whole_seconds(node: Object, timer_name: String) -> int:
	return int(timer(node, timer_name).get("whole", 0))


static func is_running(node: Object, timer_name: String) -> bool:
	return bool(timer(node, timer_name).get("running", false))


static func best_lap(node: Object, timer_name: String) -> float:
	return float(timer(node, timer_name).get("best_lap", -1.0))


static func last_lap(node: Object, timer_name: String) -> float:
	return float(timer(node, timer_name).get("last_lap", -1.0))


static func event_count(node: Object, timer_name: String, event: String) -> int:
	return int(timer(node, timer_name).get(event + "_events", 0))
