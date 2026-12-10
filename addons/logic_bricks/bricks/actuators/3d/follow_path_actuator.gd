@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Follow Path Action - an AI driver. It follows a Path3D racing line by looking
## ahead on the line and steering toward that point, and presses Vehicle
## Physics' pedals, so AI karts drive by the same rules as the player.
## Lane Offset spreads karts out, Speed Variation makes each one a little
## different, and Rubber-Banding (from Race Position) keeps the pack close.
## Use it with Always, on a kart that also has Vehicle Physics.

const RUNTIME_CONST := "const LBKart = preload(\"res://addons/logic_bricks/runtime/kart.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "FollowPathActuator",
		"name": "Follow Path",
		"type": "actuator",
		"category": "Racing",
		"description": "AI driver: follows a Path3D racing line by pressing Vehicle Physics' pedals.",
		"menu_order": 50,
		"domain": "3d",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Follow Path"


func _initialize_properties() -> void:
	properties = {
		"path_node": "RacingLine",
		"look_ahead": "6.0",
		"lane_offset": "0.0",
		"max_steer_angle": "35.0",
		"corner_slowdown": "0.4",
		"speed_variation": "0.1",
		"rubber_band": false,
		"rubber_band_strength": "0.15",
		"player_group": "player",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "path_node", "type": TYPE_STRING, "default": "RacingLine", "required": true, "required_label": "the racing line (a Path3D)", "node_reference": true, "accepted_node_types": ["Path3D"]},
		{"name": "look_ahead", "type": TYPE_STRING, "default": "6.0"},
		{"name": "lane_offset", "type": TYPE_STRING, "default": "0.0"},
		{"name": "max_steer_angle", "type": TYPE_STRING, "default": "35.0"},
		{"name": "corner_slowdown", "type": TYPE_STRING, "default": "0.4"},
		{"name": "speed_variation", "type": TYPE_STRING, "default": "0.1"},
		{"name": "rubber_band", "type": TYPE_BOOL, "default": false},
		{"name": "rubber_band_strength", "type": TYPE_STRING, "default": "0.15", "visible_if": {"rubber_band": true}},
		{"name": "player_group", "type": TYPE_STRING, "default": "player", "group_picker": true, "visible_if": {"rubber_band": true}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "An AI driver for a kart with Vehicle Physics. It follows a Path3D racing line and presses the gas and steers, so it drives by the same rules as the player.\nUse it with Always. Draw the racing line as a Path3D around the track, in the direction of the race.",
		"path_node": "The Path3D racing line to follow. Type its name or Ctrl-drag it here.",
		"look_ahead": "How far ahead on the line it aims (units). Bigger = smoother, cuts corners; smaller = follows the line tightly.",
		"lane_offset": "Drive this far to the right of the line (negative = left), so AI karts don't all drive in one file.",
		"max_steer_angle": "Degrees off the line at which it steers all the way. Smaller = turns harder.",
		"corner_slowdown": "How much it lets off the gas in sharp turns (0 = never, 1 = a lot).",
		"speed_variation": "Each AI kart gets a random top speed up to this much faster or slower (0.1 = 10%).",
		"rubber_band": "AI karts behind the player go a little faster and karts ahead a little slower, keeping the race close. Needs the Race action.",
		"rubber_band_strength": "Most extra (or less) top speed from rubber-banding: 0.15 = 15%, reached 3 places away from the player.",
		"player_group": "Group of the human player(s), whose Race Position the AI compares itself to.",
	}


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var entries: Array[String] = [
		"\"path\": \"%s\"" % _gd_string(str(properties.get("path_node", "RacingLine")).strip_edges().trim_prefix("%")),
		"\"look_ahead\": %s" % _num("look_ahead", 6.0),
		"\"lane_offset\": %s" % _num("lane_offset", 0.0),
		"\"max_steer_angle\": %s" % _num("max_steer_angle", 35.0),
		"\"corner_slowdown\": %s" % _num("corner_slowdown", 0.4),
		"\"speed_variation\": %s" % _num("speed_variation", 0.1),
		"\"rubber_band\": %s" % str(bool(properties.get("rubber_band", false))).to_lower(),
		"\"rubber_band_strength\": %s" % _num("rubber_band_strength", 0.15),
		"\"player_group\": \"%s\"" % _gd_string(str(properties.get("player_group", "player")).strip_edges()),
	]
	return {
		"actuator_code": "# Follow Path: AI drives along the racing line\nLBKart.follow_path(self, {%s})" % ", ".join(entries),
		"member_vars": [RUNTIME_CONST] as Array[String],
	}
