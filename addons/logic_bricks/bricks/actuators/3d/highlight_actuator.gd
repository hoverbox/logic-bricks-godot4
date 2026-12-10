@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Highlight Actuator - outlines, glows or tints a 3D object.
## Made for point-and-click hotspots: Mouse (Hover Object) -> Highlight (While
## Active) lights the object up while the mouse is on it and turns it off by
## itself when the mouse leaves. The object's own materials are not changed.
## The work is done by res://addons/logic_bricks/runtime/highlight.gd.

const RUNTIME_CONST := "const LBHighlight = preload(\"res://addons/logic_bricks/runtime/highlight.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Highlight"


func get_brick_info() -> Dictionary:
	return {
		"class": "HighlightActuator",
		"name": "Highlight",
		"type": "actuator",
		"category": "Game Feel",
		"description": "Outline, glow or tint a 3D object, e.g. the hotspot under the mouse.",
		"menu_order": 15,
		"domain": "3d",
	}


func _initialize_properties() -> void:
	properties = {
		"mode": "while_active",      # while_active, on, off
		"target": "self",
		"style": "outline",          # outline, glow, outline_+_glow, tint
		"color": Color(1.0, 0.85, 0.3, 1.0),
		"width": 3.0,                # outline thickness in screen pixels
		"strength": 1.0,             # glow / tint brightness
		"pulse": false,
	}


func get_property_definitions() -> Array:
	var shown_when_on := ["while_active", "on"]
	return [
		{"name": "mode", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "While Active,On,Off", "default": "while_active"},
		{"name": "target", "type": TYPE_STRING, "default": "self", "node_reference": true, "node_picker_scope": "scene", "accepted_node_types": ["Node3D"], "placeholder": "self, or the object's name"},
		{"name": "style", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Outline,Glow,Outline + Glow,Tint", "default": "outline", "visible_if": {"mode": shown_when_on}},
		{"name": "color", "type": TYPE_COLOR, "default": Color(1.0, 0.85, 0.3, 1.0), "visible_if": {"mode": shown_when_on}},
		{"name": "width", "type": TYPE_FLOAT, "default": 3.0, "min": 0.5, "max": 20.0, "visible_if": {"mode": shown_when_on, "style": ["outline", "outline_+_glow"]}},
		{"name": "strength", "type": TYPE_FLOAT, "default": 1.0, "min": 0.0, "max": 5.0, "visible_if": {"mode": shown_when_on, "style": ["glow", "outline_+_glow", "tint"]}},
		{"name": "pulse", "type": TYPE_BOOL, "default": false, "visible_if": {"mode": shown_when_on}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Lights up a 3D object with an outline, a glow or a tint. Its own materials are not changed.\nHotspots: Mouse (Hover Object) -> Highlight (While Active).",
		"mode": "While Active: on only while this chain is active; turns off by itself when it stops (e.g. the mouse leaves the object).\nOn: turn on and leave it on.\nOff: turn off.",
		"target": "The object to highlight. self = this node. Every mesh inside it lights up.",
		"style": "Outline: a solid line around the object.\nGlow: the edges glow (rim light).\nOutline + Glow: both.\nTint: the whole object gets brighter in the color.",
		"color": "Highlight color.",
		"width": "Outline thickness in pixels on screen (stays the same however far away the object is).\nWhere the object touches a wall or the floor, the outline hides behind it; Glow and Tint always show.",
		"strength": "How bright the glow or tint is.",
		"pulse": "Gently pulse the highlight so it catches the eye.",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var mode := str(properties.get("mode", "while_active")).to_lower().replace(" ", "_")
	var style := str(properties.get("style", "outline")).to_lower().replace(" ", "_")
	var color = properties.get("color", Color(1.0, 0.85, 0.3, 1.0))
	if typeof(color) != TYPE_COLOR:
		color = Color(1.0, 0.85, 0.3, 1.0)
	var target := str(properties.get("target", "self")).strip_edges().trim_prefix("%")
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = [RUNTIME_CONST]
	var code_lines: Array[String] = ["# Highlight"]
	if target.is_empty() or target == "self":
		code_lines.append("var _hl_target: Node = self")
	else:
		var target_var := "_lb_highlight_target_%s" % label
		member_vars.append("var %s: Node = null" % target_var)
		code_lines.append("%s = _lb_find_target(\"%s\")" % [target_var, _gd_string(target)])
		code_lines.append("var _hl_target: Node = %s" % target_var)
	# Width/Strength accept numbers or variables/math, like other number fields.
	var opts := "{\"style\": \"%s\", \"color\": Color(%.4f, %.4f, %.4f, %.4f), \"width\": %s, \"strength\": %s, \"pulse\": %s}" % [
		style, color.r, color.g, color.b, color.a,
		_num("width", 3.0), _num("strength", 1.0), str(bool(properties.get("pulse", false))).to_lower()]
	match mode:
		"on":
			code_lines.append("LBHighlight.turn_on(_hl_target, %s, true)" % opts)
		"off":
			code_lines.append("LBHighlight.turn_off(_hl_target)")
		_:
			code_lines.append("LBHighlight.while_active(_hl_target, %s)" % opts)
	return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}
