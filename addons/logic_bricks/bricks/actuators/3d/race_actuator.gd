@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Race Action - sets up a race: laps, checkpoints, which group races, and a
## 3, 2, 1, Go countdown (racers can't drive until Go). It also keeps the lap
## timer, best lap and race time, and ranks the racers; Store Race Info puts a
## racer's place ("1st", "of 8"), lap and times in variables.
## Pair it with the Race trigger (Countdown, Go, Finished...).
## The work is done by runtime/race.gd (LBRace).

const RUNTIME_CONST := "const LBRace = preload(\"res://addons/logic_bricks/runtime/race.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "RaceActuator",
		"name": "Race",
		"type": "actuator",
		"category": "Racing",
		"description": "Start a race (laps, checkpoints, countdown), or store a racer's place, lap and times.",
		"menu_order": 30,
		"domain": "3d",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Race"


func _initialize_properties() -> void:
	properties = {
		"action": "start_race",   # start_race, restart_race, store_lap_info
		"laps": 3,
		"checkpoints_node": "Checkpoints",
		"racer_group": "racers",
		"countdown": "3.0",
		"store_lap_in": "",
		"store_laps_in": "",
		"store_lap_time_in": "",
		"store_best_lap_in": "",
		"store_race_time_in": "",
		"store_record_lap_in": "",
		"store_place_in": "",
		"store_place_text_in": "",
		"store_total_text_in": "",
		"store_total_in": "",
	}


func get_property_definitions() -> Array:
	var setup := {"action": ["start_race", "restart_race"]}
	var info := {"action": "store_lap_info"}
	return [
		{"name": "action", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Start Race:start_race,Restart Race:restart_race,Store Race Info:store_lap_info", "default": "start_race"},
		{"name": "laps", "type": TYPE_INT, "default": 3, "min": 0, "visible_if": setup},
		{"name": "checkpoints_node", "type": TYPE_STRING, "default": "Checkpoints", "node_reference": true, "accepted_node_types": ["Node3D"], "visible_if": setup, "required": true, "required_label": "the node that holds the checkpoints", "required_if": setup},
		{"name": "racer_group", "type": TYPE_STRING, "default": "racers", "group_picker": true, "visible_if": setup, "required": true, "required_label": "the racers' group", "required_if": setup},
		{"name": "countdown", "type": TYPE_STRING, "default": "3.0", "visible_if": setup},
		{"name": "store_place_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable", "visible_if": info},
		{"name": "store_place_text_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "optional String variable", "visible_if": info},
		{"name": "store_total_text_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "optional String variable", "visible_if": info},
		{"name": "store_total_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable", "visible_if": info},
		{"name": "store_lap_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable", "visible_if": info},
		{"name": "store_laps_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable", "visible_if": info},
		{"name": "store_lap_time_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable", "visible_if": info},
		{"name": "store_best_lap_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable", "visible_if": info},
		{"name": "store_race_time_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable", "visible_if": info},
		{"name": "store_record_lap_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable", "visible_if": info},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Starts a race: laps, checkpoints, which group races and a 3, 2, 1, Go countdown (racers in the group can't drive until Go).\nKeeps each racer's lap timer, best lap and race time, and ranks the racers by lap, then checkpoint, then distance to the next checkpoint.\nStart Race on any one node (e.g. the player) with Always: it only starts once.\nStore Race Info on a racer (with Always) puts its place, lap and times in variables; show them with Text (Format: Time or Ordinal).",
		"action": "Start Race: set up and start the race once (later frames do nothing).\nRestart Race: start again from the countdown (e.g. a Retry button).\nStore Race Info: put this racer's place, lap and times in variables.",
		"store_place_in": "Optional int variable: the place, 1 = first.",
		"store_place_text_in": "Optional String variable: the place as text, e.g. 1st, 2nd, 3rd.",
		"store_total_text_in": "Optional String variable: how many race, e.g. of 8.",
		"store_total_in": "Optional int variable: how many racers there are.",
		"laps": "Laps to finish. 0 = no limit (free practice).",
		"checkpoints_node": "The node whose children are the checkpoints, in order. The first child is the start/finish line.",
		"racer_group": "Group of every racer (player and AI karts). Race Position ranks this group.",
		"countdown": "Seconds of countdown before Go. 3 shows 3, 2, 1. 0 = start at once.",
		"store_lap_in": "Optional int variable: the lap being driven (1 = first lap).",
		"store_laps_in": "Optional int variable: how many laps the race has.",
		"store_lap_time_in": "Optional float variable: seconds on this lap.",
		"store_best_lap_in": "Optional float variable: this racer's best lap in seconds (-1 before the first lap).",
		"store_race_time_in": "Optional float variable: seconds since Go (stops when this racer finishes).",
		"store_record_lap_in": "Optional float variable: the best lap ever on this track (-1 if none). Keep it with Save/Load > Best Times.",
	}


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var action := str(properties.get("action", "start_race")).to_lower().replace(" ", "_")
	var cps := _gd_string(str(properties.get("checkpoints_node", "Checkpoints")).strip_edges().trim_prefix("%"))
	var group := _gd_string(str(properties.get("racer_group", "racers")).strip_edges())
	var code_lines: Array[String] = []
	var result := {"member_vars": [RUNTIME_CONST] as Array[String]}
	match action:
		"store_lap_info":
			code_lines.append("# Race: this racer's place, lap and times")
			var stores := {
				"store_place_in": "LBRace.place(self)",
				"store_place_text_in": "LBRace.ordinal(LBRace.place(self))",
				"store_total_text_in": "\"of %d\" % LBRace.total(self)",
				"store_total_in": "LBRace.total(self)",
				"store_lap_in": "LBRace.lap(self)", "store_laps_in": "LBRace.laps(self)",
				"store_lap_time_in": "LBRace.lap_time(self)", "store_best_lap_in": "LBRace.best_lap(self)",
				"store_race_time_in": "LBRace.racer_time(self)", "store_record_lap_in": "LBRace.record_lap(self)",
			}
			for key in stores:
				var target := str(properties.get(key, "")).strip_edges()
				if not target.is_empty() and _destination_identifier_problem(target).is_empty():
					code_lines.append("%s = %s" % [target, stores[key]])
			if code_lines.size() == 1:
				code_lines.append("pass  # choose at least one variable to store in")
		_:
			var func_name := "restart" if action == "restart_race" else "start"
			code_lines.append("# Race: %s %s laps" % ["restart with" if action == "restart_race" else "start once with", _int_num("laps", 3)])
			code_lines.append("LBRace.%s(self, %s, \"%s\", \"%s\", %s)" % [func_name, _int_num("laps", 3), cps, group, _num("countdown", 3.0)])
			# Countdown, checkpoints and positions move on every physics frame.
			result["post_process_code"] = ["LBRace.update(self, delta, \"%s\")" % cps] as Array[String]
	result["actuator_code"] = "\n".join(code_lines)
	return result
