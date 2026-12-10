@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Arrived Trigger - fires when a walk started by Mouse > Move To Mouse Click
## ends. Put it on the player ("Arrived Anywhere") or on the object that was
## clicked, e.g. a door ("Arrived Here" with Walker = Player), to make things
## happen once the character gets there: open the door, start a dialog, pick
## up an item.

const RUNTIME_CONST := "const LBPointClick = preload(\"res://addons/logic_bricks/runtime/point_click.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "ArrivedSensor",
		"name": "Arrived",
		"type": "sensor",
		"description": "Fires when a Move To Mouse Click walk ends, anywhere or at a clicked object.",
		"menu_order": 195,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Arrived"


func _initialize_properties() -> void:
	properties = {
		"walker": "self",            # node moved by Move To Mouse Click (self or a name, e.g. Player)
		"check": "arrived_here",     # arrived_here, arrived_at, arrived_anywhere, walking_here, is_walking
		"object_name": "",           # for Arrived At
		"store_object_name_in": "",  # optional String variable
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "walker",
			"type": TYPE_STRING,
			"default": "self",
			"placeholder": "self, or the player's name",
		},
		{
			"name": "check",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Arrived Here,Arrived At,Arrived Anywhere,Walking Here,Is Walking",
			"default": "arrived_here",
		},
		{
			"name": "object_name",
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "Object name, e.g. Door",
			"visible_if": {"check": "arrived_at"},
		},
		{
			"name": "store_object_name_in",
			"type": TYPE_STRING,
			"default": "",
			"variable_picker": true,
			"variable_types": ["String"],
			"placeholder": "optional String variable",
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Fires once when a walk started by Mouse > Move To Mouse Click ends.\nOn a door: Walker = Player, Arrived Here, then open the door.",
		"walker": "The node that walks (the one with Move To Mouse Click), e.g. Player. self = this node.",
		"check": "Arrived Here: once, when the walker reaches this object (it clicked this object, or something inside it, or its WalkTo marker).\nArrived At: once, when the walker reaches the object named below.\nArrived Anywhere: once, at the end of every walk.\nWalking Here: every frame while the walker is on its way to this object.\nIs Walking: every frame while the walker is walking.\nA walk that is interrupted by a new click, or gets stuck, does not count as arriving.",
		"object_name": "Name of the clicked object, e.g. Door. Clicking any part of it counts.",
		"store_object_name_in": "Optional String variable that gets the name of the clicked object the walk went to (when the floor was clicked, that's the floor's name).",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var check := str(properties.get("check", "arrived_here")).to_lower().replace(" ", "_")
	var label := _unique_label(chain_name)
	var seen_var := "_lb_arrived_seen_%s" % label
	var member_vars: Array[String] = [RUNTIME_CONST, "var %s: int = -1" % seen_var]
	var code_lines: Array[String] = ["# Arrived trigger"]
	var walker := str(properties.get("walker", "self")).strip_edges().trim_prefix("%")
	if walker.is_empty() or walker == "self":
		code_lines.append("var _walker: Node = self")
	else:
		var walker_var := "_lb_arrived_walker_%s" % label
		member_vars.append("var %s: Node = null" % walker_var)
		code_lines.append("if not is_instance_valid(%s) or not %s.is_inside_tree():" % [walker_var, walker_var])
		code_lines.append("\t%s = LBPointClick.LBLockOn.find_in_scene(self, \"%s\")" % [walker_var, _gd_string(walker)])
		code_lines.append("var _walker: Node = %s" % walker_var)
	code_lines.append("var sensor_active = false")
	code_lines.append("if _walker:")
	match check:
		"is_walking":
			code_lines.append("\tsensor_active = LBPointClick.is_walking(_walker)")
		"walking_here":
			code_lines.append("\tsensor_active = LBPointClick.walking_to(_walker, self)")
		_:
			# Fire once per finished walk. The first look only remembers the count,
			# so a walk that ended before this object loaded doesn't fire.
			code_lines.append("\tvar _arrivals: int = LBPointClick.arrival_count(_walker)")
			# A new walker (the old one was freed and replaced) has its own count:
			# start over from its count instead of comparing with the old walker's.
			var walker_id_var := "_lb_arrived_walker_id_%s" % label
			member_vars.append("var %s: int = 0" % walker_id_var)
			code_lines.append("\tif _walker.get_instance_id() != %s:" % walker_id_var)
			code_lines.append("\t\t%s = _walker.get_instance_id()" % walker_id_var)
			code_lines.append("\t\t%s = -1" % seen_var)
			code_lines.append("\tif %s >= 0 and _arrivals != %s:" % [seen_var, seen_var])
			match check:
				"arrived_at":
					var object_name := str(properties.get("object_name", "")).strip_edges().trim_prefix("%")
					if object_name.is_empty():
						code_lines.append("\t\tsensor_active = false  # Arrived At: no object name set")
					else:
						code_lines.append("\t\tvar _arrived_target = LBPointClick.LBLockOn.find_in_scene(self, \"%s\")" % _gd_string(object_name))
						code_lines.append("\t\tsensor_active = LBPointClick.arrived_at(_walker, _arrived_target) if _arrived_target else LBPointClick.arrived_object(_walker) == \"%s\"" % _gd_string(object_name))
				"arrived_anywhere":
					code_lines.append("\t\tsensor_active = true")
				_:
					code_lines.append("\t\tsensor_active = LBPointClick.arrived_at(_walker, self)")
			code_lines.append("\t%s = _arrivals" % seen_var)
	var store := str(properties.get("store_object_name_in", "")).strip_edges()
	if store.is_valid_identifier():
		code_lines.append("if sensor_active and _walker:")
		code_lines.append("\t%s = LBPointClick.arrived_object(_walker) if not LBPointClick.is_walking(_walker) else LBPointClick.walk_object(_walker)" % store)
	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}
