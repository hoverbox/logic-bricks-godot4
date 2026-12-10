@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Status Effect Trigger - checks a Status Effect on this node (see the Status
## Effect action): Active (every frame), Started or Ended (once each time).

const RUNTIME_CONST := "const LBStatus = preload(\"res://addons/logic_bricks/runtime/status_effect.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "StatusEffectSensor",
		"name": "Status Effect",
		"type": "sensor",
		"category": "Logic",
		"menu_order": 30,
		"domain": "common",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Status Effect"


func _initialize_properties() -> void:
	properties = {
		"effect": "speed_up",
		"check": "active",   # active, not_active, started, ended
		"store_time_left_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "effect", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Speed Up:speed_up,Slow Down:slow_down,Stunned:stunned,Invincible:invincible", "default": "speed_up"},
		{"name": "check", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Active:active,Not Active:not_active,Started:started,Ended:ended", "default": "active"},
		{"name": "store_time_left_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float"], "placeholder": "optional float variable"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Checks a Status Effect on this node (Status Effect action, or a vehicle's mini-turbo).\nExamples: Speed Up Started -> Screen Shake (Boost preset). Invincible Active -> Object Flash. Stunned Ended -> Animation (get up).",
		"effect": "Which effect to check.",
		"check": "Active: every frame while it lasts.\nNot Active: every frame while it doesn't.\nStarted: once, when it starts.\nEnded: once, when it runs out or is removed.",
		"store_time_left_in": "Optional float variable that gets the seconds left (0 when not active).",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var effect := _gd_string(str(properties.get("effect", "speed_up")).to_lower().replace(" ", "_").replace("-", "_"))
	var check := str(properties.get("check", "active")).to_lower().replace(" ", "_")
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = [RUNTIME_CONST]
	var code_lines: Array[String] = ["# Status Effect trigger: %s" % effect]
	match check:
		"started", "ended":
			var seen := "_lb_status_seen_%s" % label
			var count_func := "started_count" if check == "started" else "ended_count"
			member_vars.append("var %s: int = -1" % seen)
			code_lines.append("var _status_count = LBStatus.%s(self, \"%s\")" % [count_func, effect])
			code_lines.append("if %s < 0:" % seen)
			code_lines.append("\t%s = _status_count" % seen)
			code_lines.append("var sensor_active = _status_count != %s" % seen)
			code_lines.append("%s = _status_count" % seen)
		"not_active":
			code_lines.append("var sensor_active = not LBStatus.is_active(self, \"%s\")" % effect)
		_:
			code_lines.append("var sensor_active = LBStatus.is_active(self, \"%s\")" % effect)
	var store := str(properties.get("store_time_left_in", "")).strip_edges()
	if not store.is_empty() and _destination_identifier_problem(store).is_empty():
		code_lines.append("%s = LBStatus.time_left(self, \"%s\")" % [store, effect])
	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}
