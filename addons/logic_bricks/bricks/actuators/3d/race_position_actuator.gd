@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Race Position Action - puts this racer's place in variables: a number (1),
## text like "1st" and "of 8". Racers are ranked by lap, then checkpoint, then
## how close they are to the next checkpoint (the Race action keeps this up to
## date). Show the text with Text actions or UI Builder labels.

const RUNTIME_CONST := "const LBRace = preload(\"res://addons/logic_bricks/runtime/race.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "RacePositionActuator",
		"name": "Race Position",
		"type": "actuator",
		"category": "Racing",
		"description": "Store this racer's place (1, \"1st\", \"of 8\") in variables.",
		"menu_order": 40,
		"domain": "3d",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Race Position"


func _initialize_properties() -> void:
	properties = {
		"store_place_in": "",
		"store_place_text_in": "",
		"store_total_text_in": "",
		"store_total_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "store_place_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
		{"name": "store_place_text_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "optional String variable"},
		{"name": "store_total_text_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "optional String variable"},
		{"name": "store_total_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Puts this racer's place in variables, ranked by lap, then checkpoint, then distance to the next checkpoint.\nNeeds the Race action (Start Race) and this node in the racer group. Use with Always.",
		"store_place_in": "Optional int variable: the place, 1 = first.",
		"store_place_text_in": "Optional String variable: the place as text, e.g. 1st, 2nd, 3rd.",
		"store_total_text_in": "Optional String variable: how many race, e.g. of 8.",
		"store_total_in": "Optional int variable: how many racers there are.",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	var any := false
	for key in properties:
		if str(properties[key]).strip_edges() != "":
			any = true
	if not any:
		warnings.append("Choose at least one variable to store the place in.")
	return warnings


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var code_lines: Array[String] = ["# Race Position"]
	var stores := {
		"store_place_in": "LBRace.place(self)",
		"store_place_text_in": "LBRace.ordinal(LBRace.place(self))",
		"store_total_text_in": "\"of %d\" % LBRace.total(self)",
		"store_total_in": "LBRace.total(self)",
	}
	for key in stores:
		var target := str(properties.get(key, "")).strip_edges()
		if not target.is_empty() and _destination_identifier_problem(target).is_empty():
			code_lines.append("%s = %s" % [target, stores[key]])
	if code_lines.size() == 1:
		code_lines.append("pass  # choose a variable to store the place in")
	return {"actuator_code": "\n".join(code_lines), "member_vars": [RUNTIME_CONST] as Array[String]}
