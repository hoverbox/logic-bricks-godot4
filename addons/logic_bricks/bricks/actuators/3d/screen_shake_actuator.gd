@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Screen Shake Actuator - Trauma-based camera shake
## Finds the Camera3D by node name anywhere in the current scene tree
## Presets populate the fields below as starting points for fine-tuning
## When export_params is on, tuning vars become @export on the generated script


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Screen Shake"


func _initialize_properties() -> void:
	properties = {
		"camera_node_name": "Camera3D",
		"node_name_source": "literal",
		"export_node_name": false,
		"preset":        "medium",
		"trauma":        "1.5",
		"max_offset":    "18.0",
		"decay":         "1.5",
		"noise_speed":   "8.0",
		"export_params": false,
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "camera_node_name", "required": true, "required_label": "a Camera3D node name",
			"type": TYPE_STRING,
			"default": "Camera3D"
		},
		{
			"name": "node_name_source",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Literal Node Name,String Variable",
			"default": "literal"
		},
		{
			"name": "export_node_name",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "preset",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Light,Medium,Heavy,Explosion,Subtle Idle,Boost",
			"default": "medium"
		},
		{
			"name": "export_params",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "trauma",
			"type": TYPE_STRING,
			"default": "1.5"
		},
		{
			"name": "max_offset",
			"type": TYPE_STRING,
			"default": "18.0"
		},
		{
			"name": "decay",
			"type": TYPE_STRING,
			"default": "1.5"
		},
		{
			"name": "noise_speed",
			"type": TYPE_STRING,
			"default": "8.0"
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Trauma-based camera shake.\nType the Camera3D node name. The generated script searches the whole current scene tree, so this brick can live on any 3D node.",
		"camera_node_name": "Literal Node Name: type the Camera3D node name, usually Camera3D.\nString Variable: type the name of a String variable that stores the camera node name.",
		"node_name_source": "Literal Node Name: use Camera Node Name directly.\nString Variable: treat Camera Node Name as a variable name and read that String at runtime.",
		"export_node_name": "Literal mode only. Adds an @export String to the generated script so the camera node name can be edited in the Inspector without exposing a node reference.",
		"preset":        "Populates the fields below with preset values as a starting point.\nAdjust any field after selecting a preset to fine-tune.",
		"export_params": "When enabled, shake parameters become @export vars on the generated script.\nAllows live tweaking in the Inspector without regenerating.",
		"trauma":        "How much trauma to add per activation.\n1.0 = light, 1.5 = medium, 2.0 = heavy/explosion.",
		"max_offset":    "Maximum camera position offset in world units.\n8.0 = light, 18.0 = medium, 32.0 = heavy, 60.0 = explosion.",
		"decay":         "How fast trauma fades per second. Higher = shorter shake.",
		"noise_speed":   "Speed of noise sampling. Lower = smoother, higher = jittery.",
	}


## Preset values: {preset: [trauma, max_offset, decay, noise_speed]}
## Stronger presets — h_offset/v_offset are in world units; larger values = more visible shake
const PRESETS = {
	"light":       ["1.0",  "8.0",   "2.5", "8.0"],
	"medium":      ["1.5",  "14.0",  "1.5", "8.0"],
	"heavy":       ["2.0",  "20.0",  "1.0", "8.0"],
	"explosion":   ["2.5",  "25.0",  "0.6", "8.0"],
	"subtle_idle": ["0.5",  "3.0",   "0.5", "3.0"],
	"boost":       ["0.8",  "5.0",   "2.0", "14.0"],
}


func get_preset_values(preset_name: String) -> Array:
	var key = preset_name.to_lower().replace(" ", "_")
	return PRESETS.get(key, [])


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var export_params = properties.get("export_params", false)
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"trauma", "max_offset", "decay", "noise_speed":
					shown[child] = not export_params
	return shown


## The shake's running state and the camera's resting offsets are kept across
## logic state changes, so a state change mid-shake still restores the camera.
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_shake_trauma_*", "_shake_time_*", "_shake_base_*", "_shake_running_*"])


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var camera_node_name = str(properties.get("camera_node_name", "Camera3D")).strip_edges()
	var node_name_source = str(properties.get("node_name_source", "literal")).to_lower().replace(" ", "_")
	var export_node_name = properties.get("export_node_name", false)
	var export_params = properties.get("export_params", false)
	var trauma        = _expr(properties.get("trauma",       "1.5"))
	var max_offset    = _expr(properties.get("max_offset",   "3.5"))
	var decay         = _expr(properties.get("decay",        "1.5"))
	var noise_speed   = _expr(properties.get("noise_speed",  "8.0"))

	# Use instance name if set; otherwise include the chain name and a settings hash.
	# This prevents multiple Screen Shake actuators from generating the same helper
	# function and runtime variables.
	var _export_label = instance_name if not instance_name.is_empty() else "%s_%s_%s" % [brick_name, chain_name, str(abs(str(properties).hash()))]
	_export_label = _export_label.to_lower().replace(" ", "_")
	var _regex = RegEx.new()
	_regex.compile("[^a-z0-9_]")
	_export_label = _regex.sub(_export_label, "", true)
	if _export_label.is_empty():
		_export_label = chain_name

	var cam_var    = "_%s" % _export_label
	var helper_func = "_process_screen_shake_%s" % _export_label
	var trauma_var = "_shake_trauma_%s" % _export_label
	var noise_var = "_shake_noise_%s" % _export_label
	var time_var = "_shake_time_%s" % _export_label
	var max_offset_var = "_shake_max_offset_%s" % _export_label
	var decay_var = "_shake_decay_%s" % _export_label
	var noise_speed_var = "_shake_noise_speed_%s" % _export_label
	var camera_name_var = "_screen_shake_camera_name_%s" % _export_label
	var prefix     = "@export var" if export_params else "var"
	var member_vars: Array[String] = []
	var code_lines: Array[String] = []

	# Runtime camera cache. The actual Camera3D is resolved by name from the whole current scene tree.
	member_vars.append("var %s: Camera3D = null" % cam_var)
	if export_node_name and node_name_source != "string_variable":
		member_vars.append("@export var %s: String = \"%s\"" % [camera_name_var, _gd_string(camera_node_name)])

	# Shake tuning params
	# A member initializer runs once, before gameplay variables are set up, so
	# only plain numbers go there. Variables/math are read again on every trigger.
	var dynamic_assignments: Array[String] = []
	var defaults := {"max_offset": "3.5", "decay": "1.5", "noise_speed": "8.0"}
	for entry in [["max_offset", max_offset_var, max_offset], ["decay", decay_var, decay], ["noise_speed", noise_speed_var, noise_speed]]:
		var value_text := str(entry[2]).strip_edges()
		var is_number := value_text.is_valid_float() or value_text.is_valid_int()
		member_vars.append("%s %s: float = %s" % [prefix, entry[1], value_text if is_number else defaults[entry[0]]])
		if not is_number and not export_params:
			dynamic_assignments.append("\t%s = float(%s)" % [entry[1], value_text])
	var base_h_var = "_shake_base_h_%s" % _export_label
	var base_v_var = "_shake_base_v_%s" % _export_label
	var shaking_var = "_shake_running_%s" % _export_label
	member_vars.append("var %s: float = 0.0" % base_h_var)
	member_vars.append("var %s: float = 0.0" % base_v_var)
	member_vars.append("var %s: bool = false" % shaking_var)

	# Runtime state
	member_vars.append("var %s: float = 0.0" % trauma_var)
	member_vars.append("var %s: FastNoiseLite = FastNoiseLite.new()" % noise_var)
	member_vars.append("var %s: float = 0.0" % time_var)
	_append_find_node_helpers(member_vars)
	# Helper method — drives h_offset/v_offset so shake never conflicts with transform-based camera scripts
	member_vars.append("")
	member_vars.append("func %s(_delta: float) -> void:" % helper_func)
	var camera_name_expr = "\"%s\"" % _gd_string(camera_node_name)
	if node_name_source == "string_variable" and not camera_node_name.is_empty():
		camera_name_expr = "str(%s)" % camera_node_name
	elif export_node_name and node_name_source != "string_variable":
		camera_name_expr = camera_name_var
	member_vars.append("\tvar _shake_camera_name = %s" % camera_name_expr)
	member_vars.append("\tif _shake_camera_name.is_empty():")
	member_vars.append("\t\tpush_warning(\"Screen Shake Actuator: No camera node name set\")")
	member_vars.append("\t\treturn")
	member_vars.append("\tif not is_instance_valid(%s) or %s.name != _shake_camera_name:" % [cam_var, cam_var])
	member_vars.append("\t\t%s = null  # cleared first so a failed lookup never keeps a stale target" % cam_var)
	member_vars.append("\t\tvar _shake_target = _lb_find_target(_shake_camera_name)")
	member_vars.append("\t\tif _shake_target is Camera3D:")
	member_vars.append("\t\t\t%s = _shake_target" % cam_var)
	member_vars.append("\t\telif _shake_target:")
	member_vars.append("\t\t\tpush_warning(\"Screen Shake Actuator: node '%s' is not a Camera3D\" % _shake_camera_name)")
	member_vars.append("\t\telse:")
	member_vars.append("\t\t\tpush_warning(\"Screen Shake Actuator: could not find Camera3D named '%s' in the current scene\" % _shake_camera_name)")
	member_vars.append("\tif not %s:" % cam_var)
	member_vars.append("\t\treturn")
	# The shake is added on top of the camera's own offsets (remembered when the
	# shake starts) and those are put back afterwards; while idle the offsets are
	# left alone, so other framing is never overridden.
	member_vars.append("\tif %s > 0.0:" % trauma_var)
	member_vars.append("\t\tif not %s:" % shaking_var)
	member_vars.append("\t\t\t%s = true" % shaking_var)
	member_vars.append("\t\t\t%s = %s.h_offset" % [base_h_var, cam_var])
	member_vars.append("\t\t\t%s = %s.v_offset" % [base_v_var, cam_var])
	member_vars.append("\t\t%s += _delta" % time_var)
	member_vars.append("\t\tvar _shake_amount = %s * %s" % [trauma_var, trauma_var])
	member_vars.append("\t\t%s.h_offset = %s + %s * _shake_amount * %s.get_noise_2d(%s * %s, 0.0)" % [cam_var, base_h_var, max_offset_var, noise_var, time_var, noise_speed_var])
	member_vars.append("\t\t%s.v_offset = %s + %s * _shake_amount * %s.get_noise_2d(0.0, %s * %s)" % [cam_var, base_v_var, max_offset_var, noise_var, time_var, noise_speed_var])
	member_vars.append("\t\t%s = maxf(%s - %s * _delta, 0.0)" % [trauma_var, trauma_var, decay_var])
	member_vars.append("\telif %s:" % shaking_var)
	member_vars.append("\t\t%s = false" % shaking_var)
	member_vars.append("\t\t%s.h_offset = %s" % [cam_var, base_h_var])
	member_vars.append("\t\t%s.v_offset = %s" % [cam_var, base_v_var])

	# If this node leaves the tree mid-shake (an enemy that shakes the screen as it
	# dies), put the camera's offsets back so it is not left displaced.
	var restore_func = "_restore_screen_shake_%s" % _export_label
	member_vars.append("")
	member_vars.append("func %s() -> void:" % restore_func)
	member_vars.append("\tif %s and is_instance_valid(%s):" % [shaking_var, cam_var])
	member_vars.append("\t\t%s.h_offset = %s" % [cam_var, base_h_var])
	member_vars.append("\t\t%s.v_offset = %s" % [cam_var, base_v_var])
	member_vars.append("\t%s = false" % shaking_var)

	# Actuator code — only triggers if no shake is currently in progress
	code_lines.append("# Screen Shake: only start if not already shaking")
	code_lines.append("if not tree_exiting.is_connected(%s):" % restore_func)
	code_lines.append("\ttree_exiting.connect(%s)" % restore_func)
	code_lines.append("if %s == 0.0:" % trauma_var)
	code_lines.append("\t%s = %s" % [trauma_var, trauma])
	code_lines.append("\t%s = 0.0" % time_var)
	code_lines.append_array(dynamic_assignments)

	# post_process_code runs unconditionally every frame after all chains,
	# so the shake continues to tick and decay even after the sensor goes inactive.
	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars,
		"post_process_code": ["%s(delta)" % helper_func],
	}


