@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Line Between Action - keeps a line the student made stretched between two
## points: a hookshot chain, rope, laser beam, tether or leash.
## With Constrain on it is also a real rope: this node can't go farther than
## the rope's length from the To end, and swings from it.
## Use it with an Always trigger. The work is done by
## res://addons/logic_bricks/runtime/line_between.gd.

const RUNTIME_CONST := "const LBLine = preload(\"res://addons/logic_bricks/runtime/line_between.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Line Between"


func get_brick_info() -> Dictionary:
	return {
		"class": "LineBetweenActuator",
		"name": "Line Between",
		"type": "actuator",
		"category": "Object",
		"description": "Stretch a line (a thin mesh or a Line2D) between two nodes every frame: a hookshot chain, rope, laser beam or tether. Constrain makes it a rope this node can swing from.",
		"menu_order": 40,
		"domain": "common"
	}


func _initialize_properties() -> void:
	properties = {
		"line_node": "",
		"from_node": "",
		"to_mode": "node_name",
		"to_node": "",
		"length_axis": "y",
		"hide_when_missing": true,
		"constrain": false,
		"length_mode": "when_attached",
		"rope_length": "5.0",
		"rope_type": "rope",
		"stiffness": 100.0,
		"swing_control": "1.0",
		"sag": true,
		"sag_segments": 12,
	}


func get_property_definitions() -> Array:
	return [
		{"name": "line_node", "type": TYPE_STRING, "default": "", "node_reference": true,
			"accepted_node_types": ["Node3D", "Node2D"], "placeholder": "e.g. Chain",
			"required": true, "required_label": "the line node's name"},
		{"name": "from_node", "type": TYPE_STRING, "default": "", "node_reference": true,
			"placeholder": "blank = this node"},
		{"name": "to_mode", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM,
			"hint_string": "Node Name:node_name,Last Spawned Object:last_spawned,Lock-On Target:lock_on_target", "default": "node_name"},
		{"name": "to_node", "type": TYPE_STRING, "default": "", "node_reference": true,
			"placeholder": "e.g. HookPoint", "visible_if": {"to_mode": "node_name"},
			"required": true, "required_label": "the end node's name", "required_if": {"to_mode": "node_name"}},
		{"name": "length_axis", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM,
			"hint_string": "Y (Cylinder/Capsule):y,Z:z,X:x", "default": "y"},
		{"name": "hide_when_missing", "type": TYPE_BOOL, "default": true},
		{"name": "constrain", "type": TYPE_BOOL, "default": false},
		{"name": "length_mode", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM,
			"hint_string": "Length When Attached:when_attached,Fixed Length:fixed", "default": "when_attached",
			"visible_if": {"constrain": true}},
		{"name": "rope_length", "type": TYPE_STRING, "default": "5.0", "placeholder": "number or variable",
			"visible_if": {"constrain": true, "length_mode": "fixed"}},
		{"name": "rope_type", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM,
			"hint_string": "Rope (slack when closer):rope,Rod (always this long):rod", "default": "rope",
			"visible_if": {"constrain": true}},
		{"name": "stiffness", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,100,1",
			"default": 100.0, "visible_if": {"constrain": true}},
		{"name": "swing_control", "type": TYPE_STRING, "default": "1.0", "placeholder": "number or variable",
			"visible_if": {"constrain": true}},
		{"name": "sag", "type": TYPE_BOOL, "default": true, "visible_if": {"constrain": true}},
		{"name": "sag_segments", "type": TYPE_INT, "hint": PROPERTY_HINT_RANGE, "hint_string": "2,64,1",
			"default": 12, "visible_if": {"constrain": true, "sag": true}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Keeps a line stretched between two points: a hookshot chain, rope, laser beam, tether or leash. Use it with an Always trigger.\nMake the line yourself. 3D: a MeshInstance3D with a thin CylinderMesh or BoxMesh (give it any material). 2D: a Line2D, or a Sprite2D whose texture runs along X.\nEvery frame it is moved to the middle, turned to point from From to To, and stretched to the distance between them. Its thickness stays as you made it.",
		"line_node": "The line to stretch: a MeshInstance3D (thin cylinder or box) or, in 2D, a Line2D or Sprite2D. Keep it out of the moving parts of your character (e.g. a child of the level, or of this node), and turn off its collision if it has any.",
		"from_node": "Where the line starts, e.g. Hand or Muzzle. Blank = this node.",
		"to_mode": "Where the line ends.\nNode Name: a node you name (a post, another character).\nLast Spawned Object: the last object this node added with Edit Object > Add Object, e.g. the hookshot tip or a thrown grappling hook.\nLock-On Target: this node's Lock-On target (a tether or targeting beam).",
		"to_node": "The node the line ends at. Type its name, or Ctrl-drag it here from the Scene dock.",
		"length_axis": "Which way the line's mesh is long. A CylinderMesh or CapsuleMesh is long along Y. A BoxMesh made long along Z: pick Z. Line2D doesn't use this.",
		"hide_when_missing": "Hide the line while an end is gone (the hookshot tip was removed, nothing is locked on) and show it again when both ends exist.",
		"constrain": "Off: the line is only a picture.\nOn: it's a real rope. This node can't go farther than the rope's length from the To end, and it swings from it when it's off the ground. The To end doesn't move.\nThis node should be the body: a CharacterBody (with Character Physics for swinging), a RigidBody, or any other node (it is just held in range).\nThe rope lets go when this action stops running or an end is gone. Let go mid-swing and the character flies on until it lands.",
		"length_mode": "Length When Attached: the rope is as long as the distance when it grabs on, e.g. where the hookshot landed.\nFixed Length: always the length you type.",
		"rope_length": "How long the rope is. A number or a variable: change the variable (Variable action) to reel in or let out.",
		"rope_type": "Rope: slack when this node is closer than the length, taut at the length.\nRod: always exactly the length, pushes as well as pulls (a pole, a tetherball, a wrecking ball).",
		"stiffness": "100 = a hard limit, it never stretches.\nLower = stretchy, like a bungee cord: it can stretch past the length and pulls back. Around 30 is very bouncy.",
		"swing_control": "How hard movement input pushes the swing while hanging. 0 = no control, 1 = normal, 3 = strong. A number or a variable.",
		"sag": "Let the rope droop when it's slack (the ends are closer than its length). A Rod never droops.\n3D: your line mesh is copied into a chain of segments that bend along the curve, so it keeps its look and material. 2D: works with a Line2D (a Sprite2D line stays straight).\nTip: for a cable that just hangs between two posts, put this action on one post, set Fixed Length longer than the distance between them, and leave the posts where they are.",
		"sag_segments": "How many pieces the drooping rope is made of. More = smoother curve. 12 is plenty for most ropes; use more for very long ones.",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	if str(properties.get("line_node", "")).strip_edges().is_empty():
		warnings.append("Enter the line node's name (for example Chain).")
	if str(properties.get("to_mode", "node_name")) == "node_name" and str(properties.get("to_node", "")).strip_edges().is_empty():
		warnings.append("Enter the node the line ends at, or pick another To.")
	if bool(properties.get("constrain", false)) and node != null and not (node is Node3D or node is Node2D):
		warnings.append("Constrain needs this node to be a 3D or 2D node (a CharacterBody, RigidBody...).")
	return warnings


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var line := str(properties.get("line_node", "")).strip_edges()
	if line.is_empty():
		return {"actuator_code": "push_warning(\"Line Between: enter the line node's name.\")"}
	var to_mode := str(properties.get("to_mode", "node_name")).to_lower().replace(" ", "_").replace("-", "_")
	if to_mode.begins_with("last"):
		to_mode = "last_spawned"
	elif to_mode.begins_with("lock"):
		to_mode = "lock_on_target"
	elif to_mode != "node_name":
		to_mode = "node_name"
	var axis := str(properties.get("length_axis", "y")).to_lower().left(1)
	if not axis in ["x", "y", "z"]:
		axis = "y"
	var args := "\"%s\", \"%s\", \"%s\", \"%s\", \"%s\", %s" % [
		_gd_string(line),
		_gd_string(str(properties.get("from_node", "")).strip_edges()),
		to_mode,
		_gd_string(str(properties.get("to_node", "")).strip_edges()),
		axis,
		str(bool(properties.get("hide_when_missing", true))).to_lower(),
	]
	var code := ""
	if bool(properties.get("constrain", false)):
		var length_mode := "fixed" if str(properties.get("length_mode", "when_attached")).to_lower().begins_with("fixed") else "when_attached"
		var rope_type := "rod" if str(properties.get("rope_type", "rope")).to_lower().begins_with("rod") else "rope"
		code = "# Line Between: a rope from this node to the other end\n"
		code += "LBLine.rope(self, _delta, %s, {\"length_mode\": \"%s\", \"length\": float(%s), \"rope_type\": \"%s\", \"stiffness\": %s, \"swing_control\": float(%s), \"sag\": %s, \"sag_segments\": %d})" % [
			args,
			length_mode,
			_numeric_expr(properties.get("rope_length", "5.0"), "5.0"),
			rope_type,
			_numeric_expr(clampf(float(properties.get("stiffness", 100.0)), 0.0, 100.0)),
			_numeric_expr(properties.get("swing_control", "1.0"), "1.0"),
			str(bool(properties.get("sag", true))).to_lower(),
			clampi(int(properties.get("sag_segments", 12)), 2, 64),
		]
	else:
		code = "# Line Between: stretch '%s' from one end to the other\n" % _gd_string(line)
		code += "LBLine.update(self, %s)" % args
	return {
		"actuator_code": code,
		"member_vars": [RUNTIME_CONST] as Array[String],
	}
