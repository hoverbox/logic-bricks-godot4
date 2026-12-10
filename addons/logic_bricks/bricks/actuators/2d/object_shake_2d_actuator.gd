@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

func get_brick_info() -> Dictionary:
	return {
		"class": "ObjectShake2DActuator",
		"name": "Object Shake",
		"type": "actuator",
		"category": "Game Feel",
		"domain": "2d",
		"menu_order": 510,
	}

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Object Shake"

func _initialize_properties() -> void:
	properties = {
		"shake_type": "translate",
		"target_node_name": "self",
		"preset": "medium",
		"x": "8.0",
		"y": "8.0",
		"rotation_degrees": "8.0",
	}

func get_property_definitions() -> Array:
	return [
		{"name":"shake_type","type":TYPE_STRING,"hint":PROPERTY_HINT_ENUM,"hint_string":"Translate,Rotate,Scale","default":"translate"},
		{"name":"target_node_name","type":TYPE_STRING,"default":"self","node_reference":true,"node_picker_scope":"scene","accepted_node_types":["Node2D"]},
		{"name":"preset","type":TYPE_STRING,"hint":PROPERTY_HINT_ENUM,"hint_string":"Tiny,Light,Medium,Heavy,Side Hit,Vertical Hit,Scale Pop","default":"medium"},
		{"name":"x","type":TYPE_STRING,"default":"8.0"},
		{"name":"y","type":TYPE_STRING,"default":"8.0"},
		{"name":"rotation_degrees","type":TYPE_STRING,"default":"8.0"},
	]

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Shakes a Node2D by position, rotation, or scale, then takes the shake back out. The shake is added on top of other movement, so a walking character keeps walking.",
		"shake_type": "Translate shakes position. Rotate shakes the single 2D rotation axis. Scale shakes X/Y scale.",
		"target_node_name": "Node2D to shake. Use self for the node running the brick chain, or select another Node2D anywhere in the scene.",
		"preset": "Fills the shake amount fields with useful starting values. You can edit them afterward.",
		"x": "Translate: horizontal pixel offset. Scale: temporary X scale offset.",
		"y": "Translate: vertical pixel offset. Scale: temporary Y scale offset.",
		"rotation_degrees": "Maximum temporary rotation in degrees.",
	}

const PRESETS_BY_TYPE = {
	"translate": {
		"tiny": ["2.0", "2.0"], "light": ["4.0", "4.0"], "medium": ["8.0", "8.0"], "heavy": ["16.0", "16.0"],
		"side_hit": ["12.0", "2.0"], "vertical_hit": ["2.0", "12.0"], "scale_pop": ["8.0", "8.0"],
	},
	"rotate": {
		"tiny": ["2.0"], "light": ["4.0"], "medium": ["8.0"], "heavy": ["16.0"],
		"side_hit": ["10.0"], "vertical_hit": ["10.0"], "scale_pop": ["8.0"],
	},
	"scale": {
		"tiny": ["0.01", "0.01"], "light": ["0.025", "0.025"], "medium": ["0.05", "0.05"], "heavy": ["0.12", "0.12"],
		"side_hit": ["0.08", "0.01"], "vertical_hit": ["0.01", "0.08"], "scale_pop": ["0.15", "0.15"],
	},
}

func get_preset_values(preset_name: String) -> Array:
	var shake_type := str(properties.get("shake_type", "translate")).to_lower().replace(" ", "_")
	var preset_key := preset_name.to_lower().replace(" ", "_")
	if not PRESETS_BY_TYPE.has(shake_type):
		shake_type = "translate"
	return PRESETS_BY_TYPE[shake_type].get(preset_key, [])

## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var shake_type = str(properties.get("shake_type", "translate")).to_lower().replace(" ", "_")
	for child in _get_field_names():
		if true:
			var prop_name = child
			if prop_name in ["x", "y"]:
				shown[child] = shake_type in ["translate", "scale"]
			elif prop_name == "rotation_degrees":
				shown[child] = shake_type == "rotate"
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var shake_type := str(properties.get("shake_type", "translate")).to_lower().replace(" ", "_")
	var target_name := str(properties.get("target_node_name", "self")).strip_edges()
	var x_expr := _expr(properties.get("x", "8.0"))
	var y_expr := _expr(properties.get("y", "8.0"))
	var rotation_expr := _expr(properties.get("rotation_degrees", "8.0"))
	if shake_type not in ["translate", "rotate", "scale"]:
		shake_type = "translate"
	if target_name.is_empty():
		target_name = "self"

	var stem := instance_name if not instance_name.is_empty() else "%s_%s_%s" % [brick_name, chain_name, str(abs(str(properties).hash()))]
	stem = stem.to_lower().replace(" ", "_")
	var regex := RegEx.new()
	regex.compile("[^a-z0-9_]")
	stem = regex.sub(stem, "", true)
	var suffix := "%s_%s" % [stem, chain_name]
	var tween_var := "_object_shake_2d_tween_%s" % suffix
	var baseline_var := "_object_shake_2d_baselines_%s" % suffix
	var target_var := "_object_shake_2d_target_%s" % suffix

	var methods: Array[String] = []
	methods.append(('''
func _resolve_object_shake_2d_target_{suffix}(target_name: String) -> Node2D:
	if target_name.is_empty() or target_name == "self":
		return self as Node2D
	return _lb_find_target(target_name) as Node2D
''').format({"suffix":suffix}).strip_edges())

	methods.append(('''
func _run_object_shake_2d_{suffix}(target: Node2D, shake_mode: String, amount: Vector2, rotation_amount_degrees: float) -> void:
	if not is_instance_valid(target):
		return
	# The shake is layered on top of whatever else moves the node: each step only
	# applies the CHANGE in shake offset, so a walking body keeps walking and ends
	# where its own movement took it.
	if is_instance_valid({tween_var}):
		{tween_var}.kill()
	for _old_key in {baseline_var}.keys():
		var _old = {baseline_var}[_old_key]
		_object_shake_2d_apply_{suffix}(_old["node"], _old["mode"], _old_key, 0.0 if _old["mode"] == "rotate" else Vector2.ZERO)
	var target_key = str(target.get_instance_id()) + ":" + shake_mode
	var zero = 0.0 if shake_mode == "rotate" else Vector2.ZERO
	var keys: Array = [zero]
	var steps := 8
	for i in range(steps):
		var falloff := 1.0 - float(i) / float(steps)
		if shake_mode == "rotate":
			keys.append(deg_to_rad(randf_range(-rotation_amount_degrees, rotation_amount_degrees) * falloff))
		else:
			keys.append(Vector2(randf_range(-amount.x, amount.x), randf_range(-amount.y, amount.y)) * falloff)
	keys.append(zero)
	var step_time := 0.035
	var step_fn := func(t: float) -> void:
		var k := clampi(int(floor(t)), 0, keys.size() - 2)
		_object_shake_2d_apply_{suffix}(target, shake_mode, target_key, lerp(keys[k], keys[k + 1], t - float(k)))
	var end_fn := func() -> void:
		_object_shake_2d_apply_{suffix}(target, shake_mode, target_key, zero)
	{tween_var} = create_tween()
	{tween_var}.tween_method(step_fn, 0.0, float(keys.size() - 1), step_time * float(keys.size() - 1))
	{tween_var}.tween_callback(end_fn)

func _object_shake_2d_apply_{suffix}(target, shake_mode: String, target_key: String, off) -> void:
	var prev = 0.0 if shake_mode == "rotate" else Vector2.ZERO
	if {baseline_var}.has(target_key):
		prev = {baseline_var}[target_key]["off"]
	if is_instance_valid(target):
		match shake_mode:
			"rotate": target.rotation += float(off) - float(prev)
			"scale": target.scale += off - prev
			_: target.position += off - prev
	var at_rest: bool = is_zero_approx(float(off)) if shake_mode == "rotate" else (off as Vector2).is_zero_approx()
	if at_rest or not is_instance_valid(target):
		{baseline_var}.erase(target_key)
	else:
		var entry := {}
		entry["node"] = target
		entry["mode"] = shake_mode
		entry["off"] = off
		{baseline_var}[target_key] = entry
''').format({"suffix":suffix,"tween_var":tween_var,"baseline_var":baseline_var}).strip_edges())

	var lines: Array[String] = []
	lines.append("var %s = _resolve_object_shake_2d_target_%s(\"%s\")" % [target_var, suffix, target_name.c_escape()])
	lines.append("if is_instance_valid(%s):" % target_var)
	lines.append("\t_run_object_shake_2d_%s(%s, \"%s\", Vector2(float(%s), float(%s)), float(%s))" % [suffix,target_var,_gd_string(str(shake_type)),x_expr,y_expr,rotation_expr])
	lines.append("else:")
	lines.append("\tpush_warning(\"Object Shake 2D: target Node2D not found\")")
	return {
		"actuator_code":"\n".join(lines),
		"member_vars":["var %s: Tween = null" % tween_var, "var %s: Dictionary = {}" % baseline_var],
		"methods":methods,
	}
