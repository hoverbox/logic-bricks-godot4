@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Scale Actuator
## A dedicated single-purpose actuator that only changes Node3D scale.
## Scale can be applied immediately or tweened to the target values.

func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Scale"

func get_brick_info() -> Dictionary:
	return {
		"class": "ScaleActuator",
		"name": "Scale",
		"type": "actuator",
		"category": "Motion",
		"description": "Changes only a 3D object's scale, instantly or with a tween.",
		"menu_order": 50,
		"domain": "3d",
		"hidden_menu": true
	}

func _initialize_properties() -> void:
	properties = {
		"target_node_name": "",
		"x": "1.0",
		"y": "1.0",
		"z": "1.0",
		"use_tween": false,
		"duration": 1.0,
		"transition": "Sine",
		"ease": "In Out"
	}

func get_property_definitions() -> Array:
	return [
		{"name": "target_node_name", "type": TYPE_STRING, "default": "", "placeholder": "blank = self, or child/node name"},
		{"name": "x", "type": TYPE_STRING, "default": "1.0"},
		{"name": "y", "type": TYPE_STRING, "default": "1.0"},
		{"name": "z", "type": TYPE_STRING, "default": "1.0"},
		{"name": "use_tween", "type": TYPE_BOOL, "default": false},
		{"name": "duration", "type": TYPE_FLOAT, "default": 1.0},
		{"name": "transition", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Linear,Sine,Quad,Cubic,Quart,Quint,Expo,Circ,Back,Elastic,Bounce", "default": "Sine"},
		{"name": "ease", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "In,Out,In Out,Out In", "default": "In Out"}
	]

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Changes only the scale of a 3D object. Enable Tween to animate to the target scale.",
		"target_node_name": "Leave blank to scale this node, or enter a child/node name.",
		"x": "Target X scale.",
		"y": "Target Y scale.",
		"z": "Target Z scale.",
		"use_tween": "Animate smoothly from the current scale to the target scale.",
		"duration": "Tween duration in seconds.",
		"transition": "Tween transition curve.",
		"ease": "Tween easing direction."
	}

## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var use_tween = bool(properties.get("use_tween", false))
	for child in _get_field_names():
		if true:
			var prop_name = child
			if prop_name in ["duration", "transition", "ease"]:
				shown[child] = use_tween
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var lines: Array[String] = []
	var members: Array[String] = []
	var target := _build_target(lines, members, chain_name)
	var scale_value := "Vector3(%s, %s, %s)" % [
		_value_expression(properties.get("x", "1.0"), "1.0"),
		_value_expression(properties.get("y", "1.0"), "1.0"),
		_value_expression(properties.get("z", "1.0"), "1.0")
	]

	var use_tween := bool(properties.get("use_tween", false))
	# Duration may be a number or a variable/math (checked while the game runs);
	# float() at generation time turned a variable into 0 and skipped the tween.
	var duration_literal = _literal_number("duration", 1.0)
	var duration_code := "maxf(%s, 0.0)" % _num("duration", 1.0, 6) if duration_literal == null else "%.6f" % maxf(float(duration_literal), 0.0)
	var tween_lines: Array[String] = []
	if use_tween:
		var label := _unique_label(chain_name)
		var tween_var := "_scale_tween_%s" % label
		members.append("var %s: Tween = null" % tween_var)
		tween_lines.append("\tvar _scale_shake_active_%s := int(%s.get_meta(\"_logic_bricks_scale_shake_count\", 0)) > 0" % [label, target])
		tween_lines.append("\tif _scale_shake_active_%s:" % label)
		tween_lines.append("\t\tvar _scale_base_%s: Vector3 = %s.get_meta(\"_logic_bricks_scale_shake_base\", %s.scale - %s.get_meta(\"_logic_bricks_scale_shake_offset\", Vector3.ZERO))" % [label, target, target, target])
		tween_lines.append("\t\tif not _scale_base_%s.is_equal_approx(%s):" % [label, scale_value])
		tween_lines.append("\t\t\tif not is_instance_valid(%s) or not %s.is_running():" % [tween_var, tween_var])
		tween_lines.append("\t\t\t\t%s = create_tween()" % tween_var)
		tween_lines.append("\t\t\t\t%s.set_trans(%s).set_ease(%s)" % [tween_var, _transition_constant(), _ease_constant()])
		tween_lines.append("\t\t\t\t%s.tween_method(func(_new_base: Vector3):" % tween_var)
		tween_lines.append("\t\t\t\t\t%s.set_meta(\"_logic_bricks_scale_shake_base\", _new_base)" % target)
		tween_lines.append("\t\t\t\t\tvar _offset: Vector3 = %s.get_meta(\"_logic_bricks_scale_shake_offset\", Vector3.ZERO)" % target)
		tween_lines.append("\t\t\t\t\t%s.scale = _new_base + _offset" % target)
		tween_lines.append("\t\t\t\t, _scale_base_%s, %s, %s)" % [label, scale_value, duration_code])
		tween_lines.append("\telse:")
		tween_lines.append("\t\tif not %s.scale.is_equal_approx(%s):" % [target, scale_value])
		tween_lines.append("\t\t\tif not is_instance_valid(%s) or not %s.is_running():" % [tween_var, tween_var])
		tween_lines.append("\t\t\t\t%s = create_tween()" % tween_var)
		tween_lines.append("\t\t\t\t%s.set_trans(%s).set_ease(%s)" % [tween_var, _transition_constant(), _ease_constant()])
		tween_lines.append("\t\t\t\t%s.tween_property(%s, \"scale\", %s, %s)" % [tween_var, target, scale_value, duration_code])
	var instant_lines: Array[String] = []
	instant_lines.append("\tif int(%s.get_meta(\"_logic_bricks_scale_shake_count\", 0)) > 0:" % target)
	instant_lines.append("\t\t%s.set_meta(\"_logic_bricks_scale_shake_base\", %s)" % [target, scale_value])
	instant_lines.append("\t\t%s.scale = %s + %s.get_meta(\"_logic_bricks_scale_shake_offset\", Vector3.ZERO)" % [target, scale_value, target])
	instant_lines.append("\telse:")
	instant_lines.append("\t\t%s.scale = %s" % [target, scale_value])

	if not use_tween or (duration_literal != null and float(duration_literal) <= 0.0):
		lines.append_array(instant_lines)
	elif duration_literal != null:
		lines.append_array(tween_lines)
	else:
		lines.append("\tif %s > 0.0:" % duration_code)
		for line in tween_lines:
			lines.append("\t" + line)
		lines.append("\telse:")
		for line in instant_lines:
			lines.append("\t" + line)

	return {"actuator_code": "\n".join(lines), "member_vars": members}

func _build_target(lines: Array[String], members: Array[String], chain_name: String) -> String:
	var target_name := str(properties.get("target_node_name", "")).strip_edges()
	if target_name.is_empty():
		lines.append("if not (self is Node3D):")
		lines.append("\tpush_warning(\"Scale Actuator: self is not a Node3D\")")
		lines.append("else:")
		return "self"

	var label := _unique_label(chain_name)
	var target_var := "_scale_target_%s" % label
	members.append("var %s = null" % target_var)
	lines.append("var _scale_target_name_%s = \"%s\"" % [label, _gd_string(target_name)])
	lines.append("%s = _lb_find_target(_scale_target_name_%s)" % [target_var, label])
	lines.append("if %s == null:" % target_var)
	lines.append("\tpush_warning(\"Scale Actuator: target node was not found\")")
	lines.append("elif not (%s is Node3D):" % target_var)
	lines.append("\tpush_warning(\"Scale Actuator: target is not a Node3D\")")
	lines.append("else:")
	return target_var

func _value_expression(value, fallback: String) -> String:
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return str(value)
	var text := str(value).strip_edges()
	if text.is_empty():
		return fallback
	return text

func _transition_constant() -> String:
	var key := str(properties.get("transition", "Sine")).to_lower()
	var values := {
		"linear": "Tween.TRANS_LINEAR",
		"sine": "Tween.TRANS_SINE",
		"quad": "Tween.TRANS_QUAD",
		"cubic": "Tween.TRANS_CUBIC",
		"quart": "Tween.TRANS_QUART",
		"quint": "Tween.TRANS_QUINT",
		"expo": "Tween.TRANS_EXPO",
		"circ": "Tween.TRANS_CIRC",
		"back": "Tween.TRANS_BACK",
		"elastic": "Tween.TRANS_ELASTIC",
		"bounce": "Tween.TRANS_BOUNCE"
	}
	return str(values.get(key, "Tween.TRANS_SINE"))

func _ease_constant() -> String:
	var key := str(properties.get("ease", "In Out")).to_lower().replace(" ", "_")
	var values := {
		"in": "Tween.EASE_IN",
		"out": "Tween.EASE_OUT",
		"in_out": "Tween.EASE_IN_OUT",
		"out_in": "Tween.EASE_OUT_IN"
	}
	return str(values.get(key, "Tween.EASE_IN_OUT"))

func _unique_label(chain_name: String) -> String:
	var raw := "%s_%s" % [chain_name, str(abs(str(properties).hash()))]
	var regex := RegEx.new()
	regex.compile("[^a-zA-Z0-9_]")
	return regex.sub(raw, "", true)
