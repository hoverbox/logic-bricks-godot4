@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Sprite Frames Actuator - Play, stop, or pause AnimatedSprite3D animations
## Works with AnimatedSprite3D nodes (a plain Sprite3D has no SpriteFrames
## playback: no play/stop/pause or speed_scale).
## Automatically finds the target node in the scene tree.


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Sprite3D Animation"


func _initialize_properties() -> void:
	properties = {
		"mode": "play",             # play, stop, pause
		"animation_name": "",       # SpriteFrames animation name
		"speed_scale": "1.0",       # Playback speed multiplier (number or expression)
		"target_node": "",          # Node name to search for (leave empty = self)
		"loop": true,               # Override loop setting on play
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Play,Stop,Pause",
			"default": "play"
		},
		{
			"name": "animation_name",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_NONE,
			"default": ""
		},
		{
			"name": "speed_scale",
			"type": TYPE_STRING,
			"default": "1.0"
		},
		{
			"name": "loop",
			"type": TYPE_BOOL,
			"default": true
		},
		{
			"name": "target_node",
			"type": TYPE_STRING,
			"node_reference": true,
			"node_picker_scope": "scene",
			"accepted_node_types": ["AnimatedSprite3D"],
			"hint": PROPERTY_HINT_NONE,
			"default": ""
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Play, stop, or pause AnimatedSprite3D frame animations.\nFinds the target by name anywhere in the scene tree.\nLeave Target Node empty to use the node this script is on.",
		"mode": "Play: start the animation\nStop: stop playback and reset to frame 0\nPause: freeze at the current frame",
		"animation_name": "Name of the animation in the SpriteFrames resource to play.\nMust match exactly (case-sensitive).",
		"speed_scale": "Playback speed multiplier.\n• A number: 1.0 (normal), 2.0 (double speed), -1.0 (reverse)\n• A variable: my_speed\n• An expression: base_speed * 2",
		"loop": "Whether the animation loops.\nOnly applied when Mode is Play and an Animation Name is set.\nThe SpriteFrames resource is copied for this sprite the first time, so other sprites sharing it are not changed.",
		"target_node": "Name of the AnimatedSprite3D node to control.\nSearches the entire scene tree. Leave empty to target self.",
	}


## Resolve speed value to a GDScript expression string
func _speed_to_expr(val) -> String:
	var s = str(val).strip_edges()
	if s.is_empty():
		return "1.0"
	if s.is_valid_float() or s.is_valid_int():
		return "%.3f" % float(s)
	return s


func _is_literal_speed(val) -> bool:
	var s = str(val).strip_edges()
	return s.is_valid_float() or s.is_valid_int() or s.is_empty()


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var sf_mode = properties.get("mode", "play").to_lower()
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"animation_name", "loop", "speed_scale":
					shown[child] = (sf_mode == "play")
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var mode         = properties.get("mode", "play")
	var anim_name    = properties.get("animation_name", "")
	var speed_raw    = properties.get("speed_scale", "1.0")
	var do_loop      = properties.get("loop", true)
	var target_name  = properties.get("target_node", "").strip_edges()

	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower()

	var speed_expr    = _speed_to_expr(speed_raw)
	var is_literal    = _is_literal_speed(speed_raw)
	var literal_speed = float(speed_raw) if is_literal else 1.0

	var sprite_var = "_sprite_node_%s" % chain_name
	var code_lines: Array[String] = []
	var member_vars: Array[String] = []

	# Inject a shared helper that finds an AnimatedSprite3D by name (blank = self)
	member_vars.append("")
	member_vars.append("func _find_sprite_node(node_name: String) -> Node:")
	member_vars.append("\tif node_name.is_empty():")
	member_vars.append("\t\treturn self")
	member_vars.append("\treturn _lb_find_target(node_name, \"AnimatedSprite3D\")")

	# Resolve target node (untyped local so a non-sprite self still compiles)
	if target_name.is_empty():
		code_lines.append("# Sprite Frames Actuator: target is self")
		code_lines.append("var %s = self" % sprite_var)
	else:
		code_lines.append("# Sprite Frames Actuator: find '%s'" % _gd_string(str(target_name)))
		code_lines.append("var %s = _find_sprite_node(\"%s\")" % [sprite_var, _gd_string(str(target_name))])

	code_lines.append("if %s is AnimatedSprite3D:" % sprite_var)

	match mode:
		"play":
			# Speed is applied once, through speed_scale, and always assigned so a
			# normal-speed action resets an earlier slow/fast one. play()'s second
			# argument is custom_speed and its third is from_end, so neither is
			# used for speed or looping here.
			code_lines.append("\t%s.speed_scale = %s" % [sprite_var, speed_expr if not is_literal else "%.3f" % literal_speed])
			if anim_name.is_empty():
				code_lines.append("\t%s.play()" % sprite_var)
			else:
				var safe_anim := _gd_string(str(anim_name))
				code_lines.append("\tif %s.sprite_frames and %s.sprite_frames.has_animation(\"%s\"):" % [sprite_var, sprite_var, safe_anim])
				code_lines.append("\t\tif %s.sprite_frames.get_animation_loop(\"%s\") != %s:" % [sprite_var, safe_anim, "true" if do_loop else "false"])
				code_lines.append("\t\t\tif not %s.has_meta(\"_lb_own_sprite_frames\"):" % sprite_var)
				code_lines.append("\t\t\t\t%s.sprite_frames = %s.sprite_frames.duplicate()" % [sprite_var, sprite_var])
				code_lines.append("\t\t\t\t%s.set_meta(\"_lb_own_sprite_frames\", true)" % sprite_var)
				code_lines.append("\t\t\t%s.sprite_frames.set_animation_loop(\"%s\", %s)" % [sprite_var, safe_anim, "true" if do_loop else "false"])
				code_lines.append("\t\t%s.play(\"%s\")" % [sprite_var, safe_anim])
				code_lines.append("\telse:")
				code_lines.append("\t\tpush_warning(\"Sprite Frames Actuator: animation '%s' not found\")" % safe_anim)
		"stop":
			code_lines.append("\t%s.stop()" % sprite_var)
		"pause":
			code_lines.append("\t%s.pause()" % sprite_var)

	code_lines.append("else:")
	if target_name.is_empty():
		code_lines.append("\tpush_warning(\"Sprite Frames Actuator: self is not an AnimatedSprite3D\")")
	else:
		code_lines.append("\tpush_warning(\"Sprite Frames Actuator: Could not find AnimatedSprite3D named '%s'\")" % _gd_string(str(target_name)))

	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars
	}
