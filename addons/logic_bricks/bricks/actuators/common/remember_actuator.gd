@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Remember Action - Marks this object (or a named flag) as done, so it stays
## done after the player leaves the scene and comes back.
## Pair it with the Remembered trigger: a chest remembers it was opened, a boss
## remembers it was defeated, a cracked wall remembers it was bombed.
## The flags live on the GlobalVars autoload (see runtime/world_state.gd) and are
## saved by Save / Load's Global Variables scope.

const RUNTIME_CONST := "const LBWorld = preload(\"res://addons/logic_bricks/runtime/world_state.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "RememberActuator",
		"name": "Remember",
		"type": "actuator",
		"category": "Game",
		"menu_order": 710,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Remember"


func _initialize_properties() -> void:
	properties = {
		"action": "remember",     # remember, forget, forget_everything
		"what": "this_object",    # this_object, named_flag
		"flag_name": "",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "action",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Remember,Forget,Forget Everything",
			"default": "remember"
		},
		{
			"name": "what",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "This Object,Named Flag",
			"default": "this_object",
			"visible_if": {"action": ["remember", "forget"]}
		},
		{
			"name": "flag_name", "required": true, "required_label": "a flag name", "required_if": {"what": "named_flag", "action": ["remember", "forget"]},
			"type": TYPE_STRING,
			"default": "",
			"placeholder": "e.g. boss_defeated",
			"visible_if": {"what": "named_flag", "action": ["remember", "forget"]}
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Marks this object, or a named flag, as done. It stays done when the player leaves the scene and comes back.\nUse the Remembered trigger to react to it (for example, an opened chest starts open).\nSave / Load with the Global Variables scope saves it.",
		"action": "Remember: mark it as done.\nForget: unmark it.\nForget Everything: unmark every object and flag (for a New Game button).",
		"what": "This Object: only this object, in this scene (a chest, a key, a cracked wall).\nNamed Flag: a name any object in any scene can check, such as boss_defeated.\nObjects spawned while the game runs should use a Named Flag.",
		"flag_name": "The flag's name. Use the same name in the Remembered trigger.",
	}


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var action := str(properties.get("action", "remember")).to_lower().replace(" ", "_")
	var what := str(properties.get("what", "this_object")).to_lower().replace(" ", "_")
	var flag_name := str(properties.get("flag_name", "")).strip_edges() if what == "named_flag" else ""
	var target := "this object" if flag_name.is_empty() else "flag '%s'" % flag_name
	var code_lines: Array[String] = []

	match action:
		"forget":
			if what == "named_flag" and flag_name.is_empty():
				# An empty name would forget this object instead of the intended flag.
				code_lines.append("push_warning(\"Remember: Named Flag needs a flag name\")")
			else:
				code_lines.append("# Forget %s" % _gd_string(target))
				code_lines.append("LBWorld.forget(self, \"%s\")" % _gd_string(flag_name))
		"forget_everything":
			code_lines.append("# Forget every remembered object and flag")
			code_lines.append("LBWorld.forget_all(get_tree())")
		_:
			if what == "named_flag" and flag_name.is_empty():
				code_lines.append("push_warning(\"Remember: Named Flag needs a flag name\")")
			else:
				code_lines.append("# Remember %s (it stays done when the scene loads again)" % _gd_string(target))
				code_lines.append("LBWorld.remember(self, \"%s\")" % _gd_string(flag_name))

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": [RUNTIME_CONST] as Array[String],
	}
