@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Item Box Action - gives the kart a random item when it drives through an
## item box: a weighted table with different odds for racers in front, in the
## middle and at the back (by Race Position). The item goes in a one-slot
## Inventory (an Array variable), only if that slot is empty, and the box hides
## for a moment. Use with Collision (group item_boxes).

const RUNTIME_CONST := "const LBRaceItems = preload(\"res://addons/logic_bricks/runtime/race_items.gd\")"
const InventoryHelpers = preload("res://addons/logic_bricks/core/inventory_brick_helpers.gd")


func get_brick_info() -> Dictionary:
	return {
		"class": "ItemBoxActuator",
		"name": "Item Box",
		"type": "actuator",
		"category": "Racing",
		"description": "Give a random item (odds by race position) into a one-slot inventory.",
		"menu_order": 60,
		"domain": "3d",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Item Box"


func _initialize_properties() -> void:
	properties = {
		"inventory_variable": "item",
		"items": [
			{"item": "Banana", "front": "40", "middle": "25", "back": "10"},
			{"item": "Shell", "front": "20", "middle": "35", "back": "30"},
			{"item": "Mushroom", "front": "10", "middle": "30", "back": "45"},
		],
		"hide_box_for": "2.0",
		"store_item_in": "",
		"item_list": InventoryHelpers.DEFAULT_ITEM_LIST,
	}


func get_property_definitions() -> Array:
	return [
		{"name": "inventory_variable", "type": TYPE_STRING, "default": "item", "variable_picker": true, "variable_types": ["Array"], "required": true, "required_label": "the kart's item Array variable"},
		{
			"name": "items", "type": TYPE_ARRAY, "default": [],
			"item_label": "Item",
			"item_default": {"item": "", "front": "10", "middle": "10", "back": "10"},
			"item_fields": [
				{"key": "item", "row": 0, "expand": true, "placeholder": "Item name, e.g. Banana", "tooltip": "The item's name, as in the item list."},
				{"key": "front", "row": 0, "width": 44, "label": "Front", "placeholder": "0", "tooltip": "Chance weight for racers in the front third (1st place side)."},
				{"key": "middle", "row": 0, "width": 44, "label": "Mid", "placeholder": "0", "tooltip": "Chance weight for racers in the middle third."},
				{"key": "back", "row": 0, "width": 44, "label": "Back", "placeholder": "0", "tooltip": "Chance weight for racers in the back third."},
			],
		},
		{"name": "hide_box_for", "type": TYPE_STRING, "default": "2.0"},
		{"name": "store_item_in", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "optional String variable"},
		{"name": "item_list", "type": TYPE_STRING, "hint": PROPERTY_HINT_FILE, "hint_string": "*.tres,*.res", "default": InventoryHelpers.DEFAULT_ITEM_LIST},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Gives a random item when the kart drives through an item box.\nOdds change with Race Position: racers at the back get better items.\nThe item goes in a one-slot inventory, and only if it's empty. Show it with Inventory > Show In Grid; use it with Inventory trigger + Spawn Item.\nTypical use: Collision (group item_boxes) -> Item Box.",
		"inventory_variable": "The Array variable that holds the kart's item (one slot). Each kart has its own.",
		"items": "The items a box can give. Front / Mid / Back are chance weights for racers in the front, middle and back third of the race: an item with 40 is twice as likely as one with 20. 0 = never.",
		"hide_box_for": "Seconds the box disappears after it's taken (the box is what the kart last collided with). 0 = it doesn't hide.",
		"store_item_in": "Optional String variable that gets the item's name (empty when nothing was given).",
		"item_list": "The item list with the items' pictures (the same one the Inventory bricks use).",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	warnings.append_array(InventoryHelpers.inventory_variable_warnings(node, str(properties.get("inventory_variable", "")).strip_edges()))
	var any := false
	for row in properties.get("items", []):
		if row is Dictionary and not str(row.get("item", "")).strip_edges().is_empty():
			any = true
	if not any:
		warnings.append("Add at least one item to the table.")
	return warnings


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var inv := str(properties.get("inventory_variable", "item")).strip_edges()
	var member_vars: Array[String] = [RUNTIME_CONST]
	if not inv.is_valid_identifier():
		return {"actuator_code": "push_warning(\"Item Box: choose the kart's item Array variable.\")", "member_vars": member_vars}
	var rows: Array[String] = []
	for row in properties.get("items", []):
		if not row is Dictionary or str(row.get("item", "")).strip_edges().is_empty():
			continue
		rows.append("{\"item\": \"%s\", \"front\": \"%s\", \"middle\": \"%s\", \"back\": \"%s\"}" % [
			_gd_string(str(row.get("item", "")).strip_edges()), _gd_string(str(row.get("front", "0"))),
			_gd_string(str(row.get("middle", "0"))), _gd_string(str(row.get("back", "0")))])
	var code_lines: Array[String] = ["# Item Box: a random item, odds by race position"]
	code_lines.append("var _item_given = LBRaceItems.item_box(self, %s, [%s], \"%s\", %s)" % [inv, ", ".join(rows), _gd_string(str(properties.get("item_list", "")).strip_edges()), _num("hide_box_for", 2.0)])
	var store := str(properties.get("store_item_in", "")).strip_edges()
	if not store.is_empty() and _destination_identifier_problem(store).is_empty():
		code_lines.append("%s = _item_given" % store)
	return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}
