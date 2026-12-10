@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Remembered Trigger - Fires when this object (or a named flag) was marked with
## the Remember action, even in an earlier visit to this scene.
## Typical use: when a chest's scene loads, Remembered -> set the chest's state to
## Opened; when a boss is remembered as defeated, Remembered -> End Object.

const RUNTIME_CONST := "const LBWorld = preload(\"res://addons/logic_bricks/runtime/world_state.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "RememberedSensor",
		"name": "Remembered",
		"type": "sensor",
		"menu_order": 710,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Remembered"


func _initialize_properties() -> void:
	properties = {
		"what": "this_object",   # this_object, named_flag
		"flag_name": "",
		"fire_once": true,       # Fire once when it is (or becomes) remembered
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "what",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "This Object,Named Flag",
			"default": "this_object"
		},
		{
			"name": "flag_name", "required": true, "required_label": "a flag name", "required_if": {"what": "named_flag"},
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "e.g. boss_defeated",
			"visible_if": {"what": "named_flag"}
		},
		{
			"name": "fire_once",
			"type": TYPE_BOOL,
			"default": true
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Fires when this object, or a named flag, was marked by the Remember action, even on an earlier visit to this scene.\nExample: an opened chest uses Remembered to start open when the player comes back.",
		"what": "This Object: was this object remembered?\nNamed Flag: was a flag with this name remembered (by any object, in any scene)?",
		"flag_name": "The flag's name, the same one used in the Remember action.",
		"fire_once": "On: fires once, as soon as it is remembered (right away when the scene loads, or later when another object remembers the flag).\nOff: fires every frame while it is remembered.",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var what := str(properties.get("what", "this_object")).to_lower().replace(" ", "_")
	var flag_name := str(properties.get("flag_name", "")).strip_edges() if what == "named_flag" else ""
	var fire_once := bool(properties.get("fire_once", true))
	var member_vars: Array[String] = [RUNTIME_CONST]
	var code_lines: Array[String] = []

	if what == "named_flag" and flag_name.is_empty():
		code_lines.append("var sensor_active = false  # Remembered: Named Flag needs a flag name")
		return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}

	var check := "LBWorld.is_remembered(self, \"%s\")" % _gd_string(flag_name)
	code_lines.append("# Remembered: %s" % ("was this object remembered?" if flag_name.is_empty() else "was flag '%s' remembered?" % _gd_string(flag_name)))
	if fire_once:
		var fired_var := "_lb_remembered_fired_%s" % _unique_label(chain_name)
		member_vars.append("var %s: bool = false" % fired_var)
		code_lines.append("var sensor_active = false")
		code_lines.append("if not %s and %s:" % [fired_var, check])
		code_lines.append("\t%s = true" % fired_var)
		code_lines.append("\tsensor_active = true")
	else:
		code_lines.append("var sensor_active = %s" % check)

	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}
