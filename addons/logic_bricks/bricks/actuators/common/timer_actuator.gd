@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Timer Action - countdowns and stopwatches: a 3, 2, 1, Go before a race, a
## 60-second level timer, a bomb fuse, a speedrun clock with lap times.
## Start it from any trigger (a button, a door, a signal, the scene starting),
## and react with the Timer trigger. Each timer has a name, so a node can have
## several. The work is done by runtime/timer.gd (LBTimer).

const RUNTIME_CONST := "const LBTimer = preload(\"res://addons/logic_bricks/runtime/timer.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "TimerActuator",
		"name": "Timer",
		"type": "actuator",
		"category": "Game",
		"description": "Start, pause or stop a countdown or stopwatch; add time; record laps.",
		"menu_order": 40,
		"domain": "common",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Timer"


func _initialize_properties() -> void:
	properties = {
		"timer_name": "timer",
		"action": "start_countdown",  # start_countdown, start_stopwatch, pause, resume, stop, add_time, lap
		"seconds": "3.0",
		"store_time_in": "",
		"store_whole_seconds_in": "",
		"store_best_lap_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "timer_name", "type": TYPE_STRING, "default": "timer", "required": true, "required_label": "a timer name"},
		{"name": "action", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Start Countdown:start_countdown,Start Stopwatch:start_stopwatch,Pause:pause,Resume:resume,Stop:stop,Add Time:add_time,Lap:lap", "default": "start_countdown"},
		{"name": "seconds", "type": TYPE_STRING, "default": "3.0", "visible_if": {"action": ["start_countdown", "add_time"]}},
		{"name": "store_time_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable"},
		{"name": "store_whole_seconds_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
		{"name": "store_best_lap_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable", "visible_if": {"action": ["start_stopwatch", "lap", "pause", "resume", "stop"]}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Countdowns and stopwatches. Start one from any trigger, then react with the Timer trigger (each second, when it finishes).\nThe timer keeps counting after this action runs once, and the stored variables keep updating, so a HUD can show it.\nExample: Delay (0, runs once when the scene starts) -> Timer (Start Countdown 3). Timer (Second, store in count) -> Text. Timer (Finished) -> Modify Variable (can_drive = true).",
		"timer_name": "Name of the timer, so a node can have several (e.g. start, level, fuse). The Timer trigger uses the same name.",
		"action": "Start Countdown: count down from Seconds to 0.\nStart Stopwatch: count up from 0.\nPause / Resume: stop and continue counting.\nStop: stop and go back to 0.\nAdd Time: add Seconds (negative takes time away): bonus time, penalties.\nLap: (stopwatch) finish a lap: keeps the lap time and the best lap.",
		"seconds": "Seconds to count down from, or to add. A number or a variable.",
		"store_time_in": "Optional float variable: the time in seconds, kept up to date every frame. Show it with Text (Format: Time).",
		"store_whole_seconds_in": "Optional int variable: whole seconds (a countdown shows 3, 2, 1; a stopwatch 0, 1, 2), kept up to date.",
		"store_best_lap_in": "Optional float variable: the best lap (-1 before the first Lap).",
	}


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var timer_name := _gd_string(str(properties.get("timer_name", "timer")).strip_edges())
	var action := str(properties.get("action", "start_countdown")).to_lower().replace(" ", "_")
	var code_lines: Array[String] = ["# Timer '%s'" % timer_name]
	match action:
		"start_stopwatch":
			code_lines.append("LBTimer.start_stopwatch(self, \"%s\")" % timer_name)
		"pause":
			code_lines.append("LBTimer.pause(self, \"%s\")" % timer_name)
		"resume":
			code_lines.append("LBTimer.resume(self, \"%s\")" % timer_name)
		"stop":
			code_lines.append("LBTimer.stop(self, \"%s\")" % timer_name)
		"add_time":
			code_lines.append("LBTimer.add_time(self, \"%s\", %s)" % [timer_name, _num("seconds", 3.0)])
		"lap":
			code_lines.append("LBTimer.lap(self, \"%s\")" % timer_name)
		_:
			code_lines.append("LBTimer.start_countdown(self, \"%s\", %s)" % [timer_name, _num("seconds", 3.0)])
	# Timers count every frame; stored variables follow them every frame too.
	var post: Array[String] = ["LBTimer.update(self, delta)"]
	var stores := {
		"store_time_in": "LBTimer.time(self, \"%s\")" % timer_name,
		"store_whole_seconds_in": "LBTimer.whole_seconds(self, \"%s\")" % timer_name,
		"store_best_lap_in": "LBTimer.best_lap(self, \"%s\")" % timer_name,
	}
	for key in stores:
		var target := str(properties.get(key, "")).strip_edges()
		if not target.is_empty() and _destination_identifier_problem(target).is_empty():
			post.append("%s = %s" % [target, stores[key]])
	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": [RUNTIME_CONST] as Array[String],
		"post_process_code": post,
	}
