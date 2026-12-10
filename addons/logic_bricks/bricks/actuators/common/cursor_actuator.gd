@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Cursor Actuator - custom mouse cursors.
##   Set Default ...... the normal cursor for the game (an image, or a built-in shape)
##   While Active ..... a cursor shown only while this chain is active, e.g. a
##                      hand while Mouse > Hover Object is on a hotspot
##   Held Item ........ the icon of an inventory item, until cleared
##   Clear Held Item .. back to the hover/default cursor
##   Reset ............ back to the normal system arrow
## When several want the cursor at once: held item > While Active > default.
## The work is done by res://addons/logic_bricks/runtime/cursor.gd.

const InventoryHelpers = preload("res://addons/logic_bricks/core/inventory_brick_helpers.gd")
const RUNTIME_CONST := "const LBCursor = preload(\"res://addons/logic_bricks/runtime/cursor.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Cursor"


func get_brick_info() -> Dictionary:
	return {
		"class": "CursorActuator",
		"name": "Cursor",
		"type": "actuator",
		"category": "Game",
		"description": "Custom mouse cursor: a default image, one while hovering, or the held item's icon.",
		"menu_order": 45,
		"domain": "common",
	}


func _initialize_properties() -> void:
	properties = {
		"action": "set_default",     # set_default, while_active, held_item, clear_held_item, reset
		"image": "",                 # optional picture; blank = use Shape
		"shape": "arrow",            # built-in cursor when there is no picture
		"size": 32,                  # longest side in pixels (0 = picture's own size, max 256)
		"hotspot_x": 0,              # the pixel that clicks, from the picture's top-left
		"hotspot_y": 0,
		"item_from": "item_name",    # item_name, string_variable
		"item": "",
		"item_variable": "",
		"item_size": 48,
		"item_list": InventoryHelpers.DEFAULT_ITEM_LIST,
	}


func get_property_definitions() -> Array:
	var look_actions := ["set_default", "while_active"]
	return [
		{"name": "action", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Set Default,While Active,Held Item,Clear Held Item,Reset", "default": "set_default"},
		{"name": "image", "type": TYPE_STRING, "default": "", "image_picker": true, "visible_if": {"action": look_actions}},
		{"name": "shape", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Arrow,Pointing Hand,Cross,Move,Help,Forbidden,Drag,Can Drop,IBeam,Wait,Busy", "default": "arrow", "visible_if": {"action": look_actions}},
		{"name": "size", "type": TYPE_INT, "default": 32, "min": 0, "max": 256, "visible_if": {"action": look_actions}},
		{"name": "hotspot_x", "type": TYPE_INT, "default": 0, "min": 0, "max": 255, "visible_if": {"action": look_actions}},
		{"name": "hotspot_y", "type": TYPE_INT, "default": 0, "min": 0, "max": 255, "visible_if": {"action": look_actions}},
		{"name": "item_from", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Item Name,String Variable", "default": "item_name", "visible_if": {"action": "held_item"}},
		{"name": "item", "type": TYPE_STRING, "default": "", "item_picker": true, "placeholder": "Item name, e.g. Key", "visible_if": {"action": "held_item", "item_from": "item_name"}},
		{"name": "item_variable", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "String variable with the item name", "visible_if": {"action": "held_item", "item_from": "string_variable"}},
		{"name": "item_size", "type": TYPE_INT, "default": 48, "min": 8, "max": 256, "visible_if": {"action": "held_item"}},
		{"name": "item_list", "type": TYPE_STRING, "hint": PROPERTY_HINT_FILE, "hint_string": "*.tres,*.res", "default": InventoryHelpers.DEFAULT_ITEM_LIST, "visible_if": {"action": "held_item"}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Changes the mouse cursor. When several Cursor actions want it at once, the held item wins, then While Active (hover), then the default.",
		"action": "Set Default: the normal cursor for the whole game (stays after scene changes).\nWhile Active: only while this chain is active. Pair with Mouse > Hover Object to show a hand over a hotspot; it goes back by itself when the mouse leaves.\nHeld Item: show an inventory item's icon until Clear Held Item (e.g. after Inventory > Use Clicked Slot).\nClear Held Item: stop showing the item.\nReset: back to the normal system arrow.",
		"image": "The cursor picture (PNG, SVG...). Click to choose one, drag one here from the FileSystem dock, right-click to remove it.\nNo picture = use the built-in Shape below.",
		"shape": "Built-in system cursor used when there is no picture, e.g. Pointing Hand over hotspots.",
		"size": "Longest side of the cursor in pixels; big pictures are shrunk to fit. 0 = the picture's own size. Godot can't show cursors bigger than 256.",
		"hotspot_x": "The pixel that does the clicking, counted from the cursor's left edge (after Size). 0, 0 = the top-left corner, right for an arrow; use the middle for a crosshair.",
		"hotspot_y": "The pixel that does the clicking, counted from the cursor's top edge (after Size).",
		"item_from": "Item Name: always this item.\nString Variable: the item named in a variable, e.g. the one Inventory > Use Clicked Slot stores. An empty variable clears the held item.",
		"item": "The item whose icon becomes the cursor.",
		"item_variable": "String variable holding the item's name.",
		"item_size": "Size of the item cursor in pixels. Its middle does the clicking.",
		"item_list": "The shared item list with the item icons (the same one the Inventory bricks use).",
	}


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var action := str(properties.get("action", "set_default")).to_lower().replace(" ", "_")
	var image := _gd_string(str(properties.get("image", "")).strip_edges())
	var shape := str(properties.get("shape", "arrow")).to_lower().replace(" ", "_")
	var size := clampi(int(properties.get("size", 32)), 0, 256)
	var hotspot := "Vector2(%d, %d)" % [int(properties.get("hotspot_x", 0)), int(properties.get("hotspot_y", 0))]
	var label := _unique_label(chain_name)
	var code_lines: Array[String] = ["# Cursor"]
	match action:
		"while_active":
			code_lines.append("LBCursor.show_while_active(get_tree(), \"%s:\" + str(get_instance_id()), \"%s\", %s, %d, \"%s\")" % [label, image, hotspot, size, shape])
		"held_item":
			var list_path := _gd_string(str(properties.get("item_list", InventoryHelpers.DEFAULT_ITEM_LIST)).strip_edges())
			var item_size := clampi(int(properties.get("item_size", 48)), 8, 256)
			var item_expr := "\"%s\"" % _gd_string(str(properties.get("item", "")).strip_edges())
			if str(properties.get("item_from", "item_name")).to_lower().replace(" ", "_") == "string_variable":
				var variable := str(properties.get("item_variable", "")).strip_edges()
				if not variable.is_valid_identifier():
					code_lines.append("push_warning(\"Cursor > Held Item: choose the String variable that holds the item name.\")")
					return {"actuator_code": "\n".join(code_lines)}
				item_expr = "str(%s)" % variable
			code_lines.append("LBCursor.hold_item(get_tree(), %s, \"%s\", %d)" % [item_expr, list_path, item_size])
		"clear_held_item":
			code_lines.append("LBCursor.clear_held(get_tree())")
		"reset":
			code_lines.append("LBCursor.reset(get_tree())")
		_:
			code_lines.append("LBCursor.set_default(get_tree(), \"%s\", %s, %d, \"%s\")" % [image, hotspot, size, shape])
	return {"actuator_code": "\n".join(code_lines), "member_vars": [RUNTIME_CONST]}
