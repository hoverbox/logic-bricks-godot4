@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Checkpoint Trigger - follows this node through checkpoints passed in order:
## race tracks, time trials, rings to fly through, parkour courses, platformer
## respawn points. Passed (once per checkpoint), Lap Complete, Finished (after
## Laps laps) and Wrong Way. It also times each lap and keeps the best.
## Checkpoints are the children of one node, in order; the first is the start
## (and finish) line. Area3D checkpoints are passed by going through them.
## The work is done by runtime/checkpoints.gd (LBCheckpoints).

const RUNTIME_CONST := "const LBCheckpoints = preload(\"res://addons/logic_bricks/runtime/checkpoints.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "CheckpointSensor",
		"name": "Checkpoint",
		"type": "sensor",
		"category": "Detection",
		"menu_order": 60,
		"domain": "3d",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Checkpoint"


func _initialize_properties() -> void:
	properties = {
		"check": "passed",   # passed, lap_complete, finished, wrong_way, new_best_lap, new_record
		"checkpoints_node": "Checkpoints",
		"laps": 0,
		"start_timer": "when_it_moves",  # when_it_moves, at_start
		"store_number_in": "",
		"store_lap_in": "",
		"store_lap_time_in": "",
		"store_best_lap_in": "",
		"store_total_time_in": "",
		"store_record_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "check", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Passed:passed,Lap Complete:lap_complete,Finished:finished,Wrong Way:wrong_way,New Best Lap:new_best_lap,New Record:new_record", "default": "passed"},
		{"name": "checkpoints_node", "type": TYPE_STRING, "default": "Checkpoints", "required": true, "required_label": "the node that holds the checkpoints", "node_reference": true, "accepted_node_types": ["Node3D"]},
		{"name": "laps", "type": TYPE_INT, "default": 0, "min": 0},
		{"name": "start_timer", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "When It Moves:when_it_moves,At Start:at_start", "default": "when_it_moves"},
		{"name": "store_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Store In Variables", "collapsed": true},
		{"name": "store_number_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
		{"name": "store_lap_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
		{"name": "store_lap_time_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable"},
		{"name": "store_best_lap_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable"},
		{"name": "store_total_time_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable"},
		{"name": "store_record_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Follows this node through checkpoints passed in order: a race track, a time trial, rings to fly through, a parkour course.\nPut the checkpoints (Area3D) as children of one node, e.g. Checkpoints. The first child is the start/finish line; start just behind it.\nThe stored values update every frame, so a HUD can show the lap timer.",
		"check": "Passed: once, each time the next checkpoint is reached (skipped ones don't count).\nLap Complete: once, crossing the start line after every other checkpoint.\nFinished: once, after the last lap (needs Laps).\nWrong Way: every frame while going backwards along the course (after one second).\nNew Best Lap: once, when a lap beats this node's best.\nNew Record: once, when it sets the best lap or total time ever on this course (keep records with Save/Load > Best Times).",
		"checkpoints_node": "The node whose children are the checkpoints, in order. Type its name or Ctrl-drag it here.",
		"laps": "Laps to finish. 0 = no limit (keeps counting laps). For a course from A to B, use 1 lap and put the finish line first.",
		"start_timer": "When It Moves: the timer starts when this node first moves, so a countdown before the start isn't counted.\nAt Start: the timer starts right away.",
		"store_number_in": "Optional int variable: the last checkpoint passed (0 = the start/finish line).",
		"store_lap_in": "Optional int variable: the lap being done (1 = first).",
		"store_lap_time_in": "Optional float variable: seconds on this lap. Show it with Text (Format: Time).",
		"store_best_lap_in": "Optional float variable: the best lap in seconds (-1 before the first lap).",
		"store_total_time_in": "Optional float variable: seconds since the timer started (stops at the finish).",
		"store_record_in": "Optional float variable: the best lap ever on this course (-1 if none).",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var check := str(properties.get("check", "passed")).to_lower().replace(" ", "_")
	var cps := _gd_string(str(properties.get("checkpoints_node", "Checkpoints")).strip_edges().trim_prefix("%"))
	var at_start := str(properties.get("start_timer", "when_it_moves")).to_lower().begins_with("at")
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = [RUNTIME_CONST]
	var code_lines: Array[String] = ["# Checkpoint trigger", "LBCheckpoints.update(self, _delta, \"%s\", %s, %s)" % [cps, _int_num("laps", 0), str(at_start).to_lower()]]
	if check == "wrong_way":
		code_lines.append("var sensor_active = LBCheckpoints.is_wrong_way(self)")
	else:
		var event: String = {"passed": "pass", "lap_complete": "lap", "finished": "finish", "new_best_lap": "best", "new_record": "record"}.get(check, "pass")
		var seen := "_lb_checkpoint_seen_%s" % label
		member_vars.append("var %s: int = -1" % seen)
		code_lines.append("var _checkpoint_events = LBCheckpoints.event_count(self, \"%s\")" % event)
		code_lines.append("if %s < 0:" % seen)
		code_lines.append("\t%s = _checkpoint_events" % seen)
		code_lines.append("var sensor_active = _checkpoint_events != %s" % seen)
		code_lines.append("%s = _checkpoint_events" % seen)
	var stores := {
		"store_number_in": "LBCheckpoints.last_checkpoint_index(self)",
		"store_lap_in": "LBCheckpoints.lap(self)",
		"store_lap_time_in": "LBCheckpoints.lap_time(self)",
		"store_best_lap_in": "LBCheckpoints.best_lap(self)",
		"store_total_time_in": "LBCheckpoints.total_time(self)",
		"store_record_in": "LBCheckpoints.record_lap(self)",
	}
	for key in stores:
		var target := str(properties.get(key, "")).strip_edges()
		if not target.is_empty() and _destination_identifier_problem(target).is_empty():
			code_lines.append("%s = %s" % [target, stores[key]])
	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}
