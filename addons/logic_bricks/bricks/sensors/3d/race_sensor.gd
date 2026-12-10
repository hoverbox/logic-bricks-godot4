@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Race Trigger - reacts to the race set up by the Race action: each countdown
## number, Go, this racer finishing, the whole race being over, and new best
## laps and records.

const RUNTIME_CONST := "const LBRace = preload(\"res://addons/logic_bricks/runtime/race.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "RaceSensor",
		"name": "Race",
		"type": "sensor",
		"category": "Racing",
		"menu_order": 50,
		"domain": "3d",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Race"


func _initialize_properties() -> void:
	properties = {
		"check": "countdown",  # countdown, go, racing, finished, race_over, new_best_lap, new_record
		"store_number_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "check", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Countdown,Go,Racing,Finished,Race Over,New Best Lap,New Record", "default": "countdown"},
		{"name": "store_number_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable", "visible_if": {"check": ["countdown", "finished"]}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Reacts to the race (see the Race action).\nCountdown -> Text shows 3, 2, 1. Go -> sound and hide the countdown. Finished -> show the results.",
		"check": "Countdown: once for each number (3, 2, 1).\nGo: once, when the countdown ends.\nRacing: every frame between Go and the end of the race.\nFinished: once, when this racer crosses the line on its last lap.\nRace Over: once, when every racer has finished.\nNew Best Lap: once, when this racer beats its best lap.\nNew Record: once, when this racer sets the best lap or race time ever on this track.",
		"store_number_in": "Optional int variable. Countdown: the number (3, 2, 1). Finished: this racer's finishing place (1 = first).",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var check := str(properties.get("check", "countdown")).to_lower().replace(" ", "_")
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = [RUNTIME_CONST]
	var code_lines: Array[String] = ["# Race trigger", "var _race = LBRace.race(self)"]
	var store := str(properties.get("store_number_in", "")).strip_edges()
	var can_store := not store.is_empty() and _destination_identifier_problem(store).is_empty()
	var count_expr := ""
	match check:
		"countdown":
			count_expr = "int(_race.get(\"count_ticks\", 0))"
		"go":
			count_expr = "int(_race.get(\"go_count\", 0))"
		"race_over":
			count_expr = "int(_race.get(\"over_count\", 0))"
		"finished":
			count_expr = "LBRace.event_count(self, \"finish\")"
		"new_best_lap":
			count_expr = "LBRace.event_count(self, \"best\")"
		"new_record":
			count_expr = "LBRace.event_count(self, \"record\")"
	if check == "racing":
		code_lines.append("var sensor_active = str(_race.get(\"phase\", \"\")) == \"racing\"")
	else:
		var seen := "_lb_race_seen_%s" % label
		var race_id := "_lb_race_id_%s" % label
		member_vars.append("var %s: int = 0" % seen)
		member_vars.append("var %s: int = 0" % race_id)
		code_lines.append("var _race_count = %s" % count_expr)
		# A new race (Restart Race) starts counting again from 0.
		code_lines.append("if int(_race.get(\"id\", 0)) != %s:" % race_id)
		code_lines.append("\t%s = int(_race.get(\"id\", 0))" % race_id)
		code_lines.append("\t%s = 0" % seen)
		code_lines.append("var sensor_active = _race_count > %s" % seen)
		code_lines.append("%s = _race_count" % seen)
		if can_store:
			code_lines.append("if sensor_active:")
			if check == "countdown":
				code_lines.append("\t%s = LBRace.countdown_number(self)" % store)
			elif check == "finished":
				code_lines.append("\t%s = int(LBRace.racer(self).get(\"finish_place\", 0))" % store)
	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}
