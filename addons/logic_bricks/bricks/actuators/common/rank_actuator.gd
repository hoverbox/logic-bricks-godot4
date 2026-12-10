@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Rank Action - this node's place in a group: 1, "1st" and "of 8".
## Rank by Checkpoint Progress (a race) or by any number variable (score,
## coins, kills), highest or lowest first. Use with Always for a live HUD.
## The work is done by runtime/rank.gd (LBRank).

const RUNTIME_CONST := "const LBRank = preload(\"res://addons/logic_bricks/runtime/rank.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "RankActuator",
		"name": "Rank",
		"type": "actuator",
		"category": "Logic",
		"description": "This node's place in a group (1, \"1st\", \"of 8\") by checkpoint progress or a number variable.",
		"menu_order": 60,
		"domain": "common",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Rank"


func _initialize_properties() -> void:
	properties = {
		"group": "racers",
		"rank_by": "checkpoint_progress",   # checkpoint_progress, variable
		"variable_name": "score",
		"highest_first": true,
		"store_place_in": "",
		"store_place_text_in": "",
		"store_total_text_in": "",
		"store_total_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "group", "type": TYPE_STRING, "default": "racers", "group_picker": true, "required": true, "required_label": "the group to rank"},
		{"name": "rank_by", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Checkpoint Progress:checkpoint_progress,Variable:variable", "default": "checkpoint_progress"},
		{"name": "variable_name", "type": TYPE_STRING, "default": "score", "visible_if": {"rank_by": "variable"}, "required": true, "required_label": "the number variable to rank by", "required_if": {"rank_by": "variable"}},
		{"name": "highest_first", "type": TYPE_BOOL, "default": true, "visible_if": {"rank_by": "variable"}},
		{"name": "store_place_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
		{"name": "store_place_text_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "optional String variable"},
		{"name": "store_total_text_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "optional String variable"},
		{"name": "store_total_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int"], "placeholder": "optional int variable"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Works out this node's place in a group and stores it: 1, \"1st\", \"of 8\".\nRace positions: Checkpoint Progress (needs a Checkpoint trigger on every racer). Scoreboards: a number variable.\nUse with Always to keep it up to date.",
		"group": "The group to rank, e.g. racers or players. This node should be in it.",
		"rank_by": "Checkpoint Progress: by laps, then checkpoints, then distance to the next checkpoint (finished racers first, in finish order).\nVariable: by a number variable every member has, e.g. score.",
		"variable_name": "The number variable on each member to rank by. The name must be the same on every member.",
		"highest_first": "On: the highest value is 1st (score). Off: the lowest is 1st (time, deaths).",
		"store_place_in": "Optional int variable: the place, 1 = first (0 if this node isn't in the group).",
		"store_place_text_in": "Optional String variable: the place as text, e.g. 1st, 2nd, 3rd.",
		"store_total_text_in": "Optional String variable: the group size as text, e.g. of 8.",
		"store_total_in": "Optional int variable: how many are in the group.",
	}


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var group := _gd_string(str(properties.get("group", "racers")).strip_edges())
	var by := "progress" if str(properties.get("rank_by", "checkpoint_progress")).to_lower().begins_with("checkpoint") else "variable"
	var variable := _gd_string(str(properties.get("variable_name", "")).strip_edges())
	var highest := str(bool(properties.get("highest_first", true))).to_lower()
	var code_lines: Array[String] = ["# Rank: this node's place in '%s'" % group]
	code_lines.append("var _rank_place = LBRank.place(self, \"%s\", \"%s\", \"%s\", %s)" % [group, by, variable, highest])
	var stores := {
		"store_place_in": "_rank_place",
		"store_place_text_in": "LBRank.ordinal(_rank_place)",
		"store_total_text_in": "\"of %d\" % LBRank.count(self, \"" + group + "\")",
		"store_total_in": "LBRank.count(self, \"%s\")" % group,
	}
	for key in stores:
		var target := str(properties.get(key, "")).strip_edges()
		if not target.is_empty() and _destination_identifier_problem(target).is_empty():
			code_lines.append("%s = %s" % [target, stores[key]])
	return {"actuator_code": "\n".join(code_lines), "member_vars": [RUNTIME_CONST] as Array[String]}
