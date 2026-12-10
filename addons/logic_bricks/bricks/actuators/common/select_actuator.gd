@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Select Action - RTS-style unit selection.
## Click And Box: put it on ONE node (a game manager, the camera) with an Always
## trigger. A click selects the unit under the mouse, a drag draws a box and
## selects every unit inside it, Shift adds to the selection.
## The other modes select or deselect this node, select everything, or clear.
## The selection is a plain group (default "selected"), so the Group trigger,
## Signal Send > Group and the Group action all work with it.
## The work is done by res://addons/logic_bricks/runtime/selection.gd.

const RUNTIME_CONST := "const LBSelection = preload(\"res://addons/logic_bricks/runtime/selection.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "SelectActuator",
		"name": "Select",
		"type": "actuator",
		"category": "Object",
		"domain": "common",
		"description": "RTS selection: click or drag a box to select units, select all, clear.",
		"menu_order": 255,
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Select"


func _initialize_properties() -> void:
	properties = {
		"mode": "click_and_box",          # click_and_box, select_self, deselect_self, toggle_self, select_all, clear
		"selectable_group": "units",      # which nodes can be selected
		"selected_group": "selected",     # the group selected nodes are put in
		"click_button": "left",
		"drag_box": true,
		"box_color": Color(0.3, 1.0, 0.4, 1.0),
		"shift_adds": true,
		"ignore_ui": true,
		"keep_others": false,             # Select Self / Select All: keep what was already selected
		"on_screen_only": true,           # Select All
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Click And Box:click_and_box,Select Self:select_self,Deselect Self:deselect_self,Toggle Self:toggle_self,Select All:select_all,Clear Selection:clear",
			"default": "click_and_box",
		},
		{
			"name": "selectable_group",
			"type": TYPE_STRING,
			"default": "units",
			"placeholder": "e.g. units",
			"group_picker": true,
			"required": true,
			"required_label": "the group of units that can be selected",
			"required_if": {"mode": ["click_and_box", "select_all"]},
			"visible_if": {"mode": ["click_and_box", "select_all"]},
		},
		{
			"name": "selected_group",
			"type": TYPE_STRING,
			"default": "selected",
			"placeholder": "e.g. selected",
			"group_picker": true,
			"required": true,
			"required_label": "the selected group",
		},
		{"name": "click_button", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Left,Right,Middle", "default": "left", "visible_if": {"mode": "click_and_box"}},
		{"name": "drag_box", "type": TYPE_BOOL, "default": true, "visible_if": {"mode": "click_and_box"}},
		{"name": "box_color", "type": TYPE_COLOR, "default": Color(0.3, 1.0, 0.4, 1.0), "visible_if": {"mode": "click_and_box", "drag_box": true}},
		{"name": "shift_adds", "type": TYPE_BOOL, "default": true, "visible_if": {"mode": "click_and_box"}},
		{"name": "ignore_ui", "type": TYPE_BOOL, "default": true, "visible_if": {"mode": "click_and_box"}},
		{"name": "keep_others", "type": TYPE_BOOL, "default": false, "visible_if": {"mode": ["select_self", "select_all"]}},
		{"name": "on_screen_only", "type": TYPE_BOOL, "default": true, "visible_if": {"mode": "select_all"}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "RTS-style selection. Selected units are put in a group (\"selected\").\nClick And Box: put this on ONE node (a game manager or the camera) with an Always trigger.\nOn each unit: Group trigger (In Group: selected) -> Highlight (While Active) shows what is selected.",
		"mode": "Click And Box: a click selects the unit under the mouse (clicking empty ground clears the selection), a drag selects every unit inside the box. Needs to run every frame: use an Always trigger.\nSelect Self: select this node (e.g. a unit's portrait button).\nDeselect Self: e.g. when the unit dies.\nToggle Self: select or deselect this node.\nSelect All: select every unit (e.g. on a hotkey).\nClear Selection: deselect everything (e.g. Escape).",
		"selectable_group": "Only nodes in this group can be selected, e.g. put your own units in \"units\" and the enemy's in \"enemies\".\nA click on any part of a unit (a child mesh or collision shape) selects the unit.\nIn 3D the unit needs a collision shape (a body or an Area3D) for clicking; box select uses its position.",
		"selected_group": "The group selected units are put in. Other bricks read it: Group trigger, Signal Send > Group, Mouse > Move To Mouse Click > Selected Units Only.",
		"click_button": "Mouse button used to select. RTS games usually select with Left and give orders with Right.",
		"drag_box": "Drag with the button down to draw a box and select every unit inside it.",
		"box_color": "Color of the drag box.",
		"shift_adds": "Hold Shift to add to the selection (Shift-clicking a selected unit deselects it).",
		"ignore_ui": "Clicks on UI (buttons, panels) don't change the selection.",
		"keep_others": "Off: everything else is deselected first.\nOn: add to what is already selected.",
		"on_screen_only": "Only select the units the camera can see right now.",
	}


func generate_code(node: Node, _chain_name: String) -> Dictionary:
	var mode := str(properties.get("mode", "click_and_box")).to_lower().replace(" ", "_")
	var selectable := _gd_string(str(properties.get("selectable_group", "units")).strip_edges())
	var group := _gd_string(str(properties.get("selected_group", "selected")).strip_edges())
	var keep := str(bool(properties.get("keep_others", false))).to_lower()
	var code_lines: Array[String] = ["# Select"]
	if group.is_empty():
		code_lines.append("push_warning(\"Select: no Selected Group set\")")
		return {"actuator_code": "\n".join(code_lines)}
	match mode:
		"click_and_box":
			var color = properties.get("box_color", Color(0.3, 1.0, 0.4, 1.0))
			if typeof(color) != TYPE_COLOR:
				color = Color(0.3, 1.0, 0.4, 1.0)
			var opts := "{\"group\": \"%s\", \"selectable\": \"%s\", \"button\": %s" % [group, selectable, _mouse_button_code(str(properties.get("click_button", "left")))]
			opts += ", \"box\": %s, \"box_color\": Color(%.3f, %.3f, %.3f, %.3f)" % [str(bool(properties.get("drag_box", true))).to_lower(), color.r, color.g, color.b, color.a]
			opts += ", \"shift_adds\": %s, \"ignore_ui\": %s, \"is_2d\": %s}" % [str(bool(properties.get("shift_adds", true))).to_lower(), str(bool(properties.get("ignore_ui", true))).to_lower(), str(node is Node2D).to_lower()]
			code_lines.append("LBSelection.update_click_box(self, %s)" % opts)
		"select_self":
			code_lines.append("LBSelection.select(self, \"%s\", %s)" % [group, keep])
		"deselect_self":
			code_lines.append("LBSelection.deselect(self, \"%s\")" % group)
		"toggle_self":
			code_lines.append("LBSelection.toggle(self, \"%s\")" % group)
		"select_all":
			code_lines.append("LBSelection.select_all(get_viewport(), \"%s\", \"%s\", %s, %s)" % [selectable, group, str(bool(properties.get("on_screen_only", true))).to_lower(), keep])
		"clear":
			code_lines.append("LBSelection.clear(get_tree(), \"%s\")" % group)
		_:
			code_lines.append("push_warning(\"Select: unknown mode\")")
	return {"actuator_code": "\n".join(code_lines), "member_vars": [RUNTIME_CONST]}


func _mouse_button_code(button: String) -> String:
	match button.to_lower():
		"right":
			return "MOUSE_BUTTON_RIGHT"
		"middle":
			return "MOUSE_BUTTON_MIDDLE"
	return "MOUSE_BUTTON_LEFT"
