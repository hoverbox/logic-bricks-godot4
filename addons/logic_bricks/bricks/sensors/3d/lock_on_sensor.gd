@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Lock-On Trigger - Reports this node's Lock-On state (see the Lock-On action).
## Use it to switch to a strafing state, show a "locked" HUD, or react when the
## target is defeated (Lost Target).

const RUNTIME_CONST := "const LBLockOn = preload(\"res://addons/logic_bricks/runtime/lock_on.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "LockOnSensor",
		"name": "Lock-On",
		"type": "sensor",
		"menu_order": 190,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Lock-On"


func _initialize_properties() -> void:
	properties = {
		"check": "is_locked_on",   # is_locked_on, not_locked_on, locked_on, lost_target
		"store_target_name_in": "",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "check",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Is Locked On,Not Locked On,Just Locked On,Lost Target",
			"default": "is_locked_on"
		},
		{
			"name": "store_target_name_in",
			"type": TYPE_STRING,
			"default": "",
			"variable_picker": true,
			"variable_types": ["String"],
			"placeholder": "optional String variable"
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Checks this node's Lock-On target (set by the Lock-On action).",
		"check": "Is Locked On: every frame while locked.\nNot Locked On: every frame while not locked.\nJust Locked On: once, when a lock starts or switches to a new target.\nLost Target: once, when the lock ends (released, target removed or too far).",
		"store_target_name_in": "Optional String variable that gets the target's name (empty when not locked), e.g. to show it on the HUD.",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var check := str(properties.get("check", "is_locked_on")).to_lower().replace(" ", "_")
	var last_var := "_lb_lock_last_%s" % _unique_label(chain_name)
	var member_vars: Array[String] = [RUNTIME_CONST, "var %s: int = 0" % last_var]
	var code_lines: Array[String] = ["# Lock-On trigger", "var _lock_target = LBLockOn.target(self)", "var _lock_id: int = _lock_target.get_instance_id() if _lock_target else 0"]
	match check:
		"not_locked_on":
			code_lines.append("var sensor_active = _lock_target == null")
		"just_locked_on":
			code_lines.append("var sensor_active = _lock_id != 0 and _lock_id != %s" % last_var)
		"lost_target":
			code_lines.append("var sensor_active = _lock_id == 0 and %s != 0" % last_var)
		_:
			code_lines.append("var sensor_active = _lock_target != null")
	code_lines.append("%s = _lock_id" % last_var)
	var store := str(properties.get("store_target_name_in", "")).strip_edges()
	if store.is_valid_identifier():
		code_lines.append("%s = str(_lock_target.name) if _lock_target else \"\"" % store)
	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}
