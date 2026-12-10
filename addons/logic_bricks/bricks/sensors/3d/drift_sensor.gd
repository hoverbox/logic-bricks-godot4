@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Drift Trigger - reports this kart's drift (see Vehicle Physics).
## Is Drifting: every frame while drifting. Charge Level: while the drift's
## mini-turbo charge is at least Level. Released With Boost: once, when a
## charged drift is let go (the mini-turbo starts).

const RUNTIME_CONST := "const LBKart = preload(\"res://addons/logic_bricks/runtime/kart.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "DriftSensor",
		"name": "Drift",
		"type": "sensor",
		"category": "Racing",
		"menu_order": 20,
		"domain": "3d",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Drift"


func _initialize_properties() -> void:
	properties = {
		"check": "is_drifting",   # is_drifting, charge_level, released_with_boost
		"level": 1,
		"store_level_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "check", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Is Drifting,Charge Level,Released With Boost", "default": "is_drifting"},
		{"name": "level", "type": TYPE_INT, "default": 1, "min": 1, "max": 3, "visible_if": {"check": "charge_level"}},
		{"name": "store_level_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Checks this kart's drift (Vehicle Physics on the same node).\nUse it for sparks, sounds and a charge meter.",
		"check": "Is Drifting: every frame while drifting.\nCharge Level: every frame while the drift's charge is at least Level.\nReleased With Boost: once, when a charged drift is let go and the mini-turbo starts.",
		"level": "Charge level to check for: 1, 2 or 3.",
		"store_level_in": "Optional int variable. Is Drifting / Charge Level: the current charge (0 to 3). Released With Boost: the level that was let go.",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var check := str(properties.get("check", "is_drifting")).to_lower().replace(" ", "_")
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = [RUNTIME_CONST]
	var code_lines: Array[String] = ["# Drift trigger"]
	var store := str(properties.get("store_level_in", "")).strip_edges()
	var can_store := not store.is_empty() and _destination_identifier_problem(store).is_empty()
	match check:
		"charge_level":
			code_lines.append("var sensor_active = LBKart.is_drifting(self) and LBKart.charge_level(self) >= %s" % _int_num("level", 1))
			if can_store:
				code_lines.append("%s = LBKart.charge_level(self)" % store)
		"released_with_boost":
			var seen := "_lb_drift_seen_%s" % label
			member_vars.append("var %s: int = -1" % seen)
			code_lines.append("var _drift_releases = LBKart.boost_release_count(self)")
			code_lines.append("if %s < 0:" % seen)
			code_lines.append("\t%s = _drift_releases" % seen)
			code_lines.append("var sensor_active = _drift_releases != %s" % seen)
			code_lines.append("%s = _drift_releases" % seen)
			if can_store:
				code_lines.append("if sensor_active:")
				code_lines.append("\t%s = LBKart.last_boost_level(self)" % store)
		_:
			code_lines.append("var sensor_active = LBKart.is_drifting(self)")
			if can_store:
				code_lines.append("%s = LBKart.charge_level(self)" % store)
	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}
