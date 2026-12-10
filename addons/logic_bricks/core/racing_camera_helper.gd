@tool
extends RefCounted

## Shared Racing options for the camera bricks (Smooth Follow, 3rd Person):
## field of view that widens with speed, and a Look Behind button.
## The work is done at runtime by LBKart.camera_before()/camera_after().

const KART_CONST := "const LBKart = preload(\"res://addons/logic_bricks/runtime/kart.gd\")"

const DEFAULTS := {
	"speed_fov": "0.0",
	"fov_full_speed": "0.0",
	"look_behind_action": "",
}


static func property_definitions() -> Array:
	return [
		{"name": "racing_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Racing", "collapsed": true},
		{"name": "speed_fov", "type": TYPE_STRING, "default": "0.0"},
		{"name": "fov_full_speed", "type": TYPE_STRING, "default": "0.0"},
		{"name": "look_behind_action", "type": TYPE_STRING, "default": "", "input_action_picker": true, "placeholder": "optional"},
	]


static func tooltips() -> Dictionary:
	return {
		"speed_fov": "Degrees the field of view widens at full speed, so going fast feels fast (try 15). 0 = off.\nUses the kart's speed (Vehicle Physics), or the body's velocity.",
		"fov_full_speed": "The speed that gives the full extra field of view. 0 = the kart's top speed (or 20 without Vehicle Physics).",
		"look_behind_action": "Input Map action: while it's held, the camera looks back from the front of the followed node. Blank = off.",
	}


static func is_used(brick) -> bool:
	return not brick._is_literal_zero(brick.properties.get("speed_fov", "0.0")) \
		or not str(brick.properties.get("look_behind_action", "")).strip_edges().is_empty()


## Wrap a camera brick's generated code: undo last frame's Look Behind first,
## apply the speed FOV and Look Behind after. camera/target are code expressions.
static func wrap(brick, result: Dictionary, camera_expr: String, target_expr: String) -> Dictionary:
	if not is_used(brick):
		return result
	var before := "if is_instance_valid(%s): LBKart.camera_before(%s)" % [camera_expr, camera_expr]
	var after := "if is_instance_valid(%s) and is_instance_valid(%s): LBKart.camera_after(%s, %s, _delta, %s, %s, \"%s\")" % [
		camera_expr, target_expr, camera_expr, target_expr,
		brick._num("speed_fov", 0.0), brick._num("fov_full_speed", 0.0),
		str(brick.properties.get("look_behind_action", "")).strip_edges().c_escape()]
	result["actuator_code"] = "# Racing camera: undo last frame's Look Behind\n%s\n%s\n# Racing camera: speed FOV and Look Behind\n%s" % [before, str(result.get("actuator_code", "")), after]
	var members: Array[String] = []
	for item in result.get("member_vars", []):
		members.append(str(item))
	if not members.has(KART_CONST):
		members.append(KART_CONST)
	result["member_vars"] = members
	return result
