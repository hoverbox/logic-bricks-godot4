@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Timer Trigger - reacts to a timer started by the Timer action: each whole
## second (3, 2, 1...), Finished (a countdown reached 0), Running, Started, and
## Lap / New Best Lap for stopwatches.

const RUNTIME_CONST := "const LBTimer = preload(\"res://addons/logic_bricks/runtime/timer.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "TimerSensor",
		"name": "Timer",
		"type": "sensor",
		"category": "Timing",
		"menu_order": 30,
		"domain": "common",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Timer"


func _initialize_properties() -> void:
	properties = {
		"timer_name": "timer",
		"check": "finished",   # second, finished, running, started, lap, new_best_lap
		"timer_node": "",
		"store_whole_seconds_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "timer_name", "type": TYPE_STRING, "default": "timer", "required": true, "required_label": "a timer name"},
		{"name": "check", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Each Second:second,Finished:finished,Running:running,Started:started,Lap:lap,New Best Lap:new_best_lap", "default": "finished"},
		{"name": "timer_node", "type": TYPE_STRING, "default": "", "placeholder": "blank = this node", "node_reference": true},
		{"name": "store_whole_seconds_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Reacts to a timer started by the Timer action.\nCountdown: Each Second -> Text shows 3, 2, 1; Finished -> 'GO!' and let the players move.",
		"timer_name": "The timer's name, as in the Timer action.",
		"check": "Each Second: once each time the whole number changes (3, 2, 1 for a countdown; also once when it starts).\nFinished: once, when a countdown reaches 0.\nRunning: every frame while it counts.\nStarted: once, when it's started.\nLap: once per Lap (stopwatch).\nNew Best Lap: once, when a lap beats the best.",
		"timer_node": "The node with the Timer action. Blank = this node.",
		"store_whole_seconds_in": "Optional int variable: the whole seconds (3, 2, 1 for a countdown).",
	}


## Long-lived: the "last event seen" counter must survive state changes.
## Reset on state entry, it made an old event count as new: a Finished from the
## previous countdown fired again the moment its state was entered (e.g. a
## hookshot's Pulled state ending after one frame on the second use).
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_lb_timer_seen_*"])


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var timer_name := _gd_string(str(properties.get("timer_name", "timer")).strip_edges())
	var check := str(properties.get("check", "finished")).to_lower().replace(" ", "_")
	var node_name := str(properties.get("timer_node", "")).strip_edges().trim_prefix("%")
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = [RUNTIME_CONST]
	var code_lines: Array[String] = ["# Timer trigger: %s" % timer_name]
	if node_name.is_empty() or node_name.to_lower() == "self":
		code_lines.append("var _timer_owner: Node = self")
	else:
		_append_find_node_helpers(member_vars)
		code_lines.append("var _timer_owner: Node = _lb_find_target(\"%s\")" % _gd_string(node_name))
	if check == "running":
		code_lines.append("var sensor_active = _timer_owner != null and LBTimer.is_running(_timer_owner, \"%s\")" % timer_name)
	else:
		var event: String = {"second": "tick", "finished": "finish", "started": "start", "lap": "lap", "new_best_lap": "best"}.get(check, "finish")
		var seen := "_lb_timer_seen_%s" % label
		member_vars.append("var %s: int = 0" % seen)
		code_lines.append("var _timer_count = LBTimer.event_count(_timer_owner, \"%s\", \"%s\") if _timer_owner else 0" % [timer_name, event])
		code_lines.append("if _timer_count < %s:" % seen)
		code_lines.append("\t%s = 0" % seen)
		code_lines.append("var sensor_active = _timer_count > %s" % seen)
		code_lines.append("%s = _timer_count" % seen)
	var store := str(properties.get("store_whole_seconds_in", "")).strip_edges()
	if not store.is_empty() and _destination_identifier_problem(store).is_empty():
		code_lines.append("if _timer_owner:")
		code_lines.append("\t%s = LBTimer.whole_seconds(_timer_owner, \"%s\")" % [store, timer_name])
	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}
