@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Spawn Item Action - drops an item behind the kart, or fires it forward or at
## the Lock-On target. When it touches a racer it sends that racer a signal
## (Hit Signal, e.g. spin_out): the racer's Signal Receive -> Status Effect
## decides what happens. The item's scene is just its looks.

const RUNTIME_CONST := "const LBRaceItems = preload(\"res://addons/logic_bricks/runtime/race_items.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "SpawnItemActuator",
		"name": "Spawn Item",
		"type": "actuator",
		"category": "Racing",
		"description": "Drop an item behind, fire it forward, or fire it at the Lock-On target. Hits send a signal.",
		"menu_order": 70,
		"domain": "3d",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Spawn Item"


func _initialize_properties() -> void:
	properties = {
		"item_scene": "",
		"mode": "drop_behind",   # drop_behind, fire_forward, fire_at_lock_on_target
		"speed": "30.0",
		"distance": "2.0",
		"bounces": 3,
		"lifetime": "10.0",
		"hit_group": "racers",
		"hit_radius": "1.2",
		"hit_signal": "spin_out",
		"forward_axis": "-z",
	}


func get_property_definitions() -> Array:
	var firing := {"mode": ["fire_forward", "fire_at_lock_on_target"]}
	return [
		{"name": "item_scene", "type": TYPE_STRING, "hint": PROPERTY_HINT_FILE, "hint_string": "*.tscn,*.scn", "default": "", "required": true, "required_label": "the item's scene"},
		{"name": "mode", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Drop Behind,Fire Forward,Fire At Lock-On Target", "default": "drop_behind"},
		{"name": "speed", "type": TYPE_STRING, "default": "30.0", "visible_if": firing},
		{"name": "distance", "type": TYPE_STRING, "default": "2.0"},
		{"name": "bounces", "type": TYPE_INT, "default": 3, "min": 0, "visible_if": firing},
		{"name": "lifetime", "type": TYPE_STRING, "default": "10.0"},
		{"name": "hit_group", "type": TYPE_STRING, "default": "racers", "group_picker": true},
		{"name": "hit_radius", "type": TYPE_STRING, "default": "1.2"},
		{"name": "hit_signal", "type": TYPE_STRING, "default": "spin_out"},
		{"name": "forward_axis", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "-Z (Godot Default),+Z,+X,-X", "default": "-z"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Drops an item behind the kart, or fires it forward or at the Lock-On target.\nWhen it touches a racer it sends that racer the Hit Signal and disappears. On every kart: Signal Receive (spin_out) -> Status Effect (Spin Out).\nTypical use: Input (use item) + Inventory (has Banana) -> Spawn Item + Inventory (remove Banana).",
		"item_scene": "The item's scene (a Node3D: a banana, a shell). It only needs to look right; this brick moves it.",
		"mode": "Drop Behind: leave it on the track behind the kart.\nFire Forward: shoot it ahead; it bounces off walls.\nFire At Lock-On Target: shoot it at this kart's Lock-On target, curving toward it (forward if nothing is locked).",
		"speed": "How fast a fired item travels (units per second).",
		"distance": "How far behind or in front of the kart the item appears.",
		"bounces": "How many times a fired item bounces off walls before it breaks.",
		"lifetime": "Seconds before the item disappears by itself. 0 = never.",
		"hit_group": "Group of the racers it can hit.",
		"hit_radius": "How close a racer has to get to be hit.",
		"hit_signal": "Signal sent to the racer that is hit (Signal Receive on the racer). The thrower is the sender, so Reply To Sender can give it points.",
		"forward_axis": "Which way the kart drives (the same as Vehicle Physics' Forward Axis).",
	}


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var mode := str(properties.get("mode", "drop_behind")).to_lower().replace(" ", "_").replace("-", "_")
	var axis := str(properties.get("forward_axis", "-z")).to_lower().replace(" ", "_").split("_")[0].strip_edges()
	var entries: Array[String] = [
		"\"mode\": \"%s\"" % _gd_string(mode),
		"\"speed\": %s" % _num("speed", 30.0),
		"\"distance\": %s" % _num("distance", 2.0),
		"\"bounces\": %s" % _int_num("bounces", 3),
		"\"lifetime\": %s" % _num("lifetime", 10.0),
		"\"hit_group\": \"%s\"" % _gd_string(str(properties.get("hit_group", "racers")).strip_edges()),
		"\"hit_radius\": %s" % _num("hit_radius", 1.2),
		"\"hit_signal\": \"%s\"" % _gd_string(str(properties.get("hit_signal", "spin_out")).strip_edges()),
		"\"forward_axis\": \"%s\"" % _gd_string(axis),
	]
	return {
		"actuator_code": "# Spawn Item\nLBRaceItems.spawn(self, \"%s\", {%s})" % [_gd_string(str(properties.get("item_scene", "")).strip_edges()), ", ".join(entries)],
		"member_vars": [RUNTIME_CONST] as Array[String],
	}
