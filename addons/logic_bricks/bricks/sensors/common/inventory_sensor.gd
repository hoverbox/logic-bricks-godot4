@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Inventory Sensor - checks an inventory (an Array variable used by the
## Inventory actuator): does it hold an item, is there room, is it full or
## empty, did the player click a slot, did anything change?

const InventoryHelpers = preload("res://addons/logic_bricks/core/inventory_brick_helpers.gd")


func _init() -> void:
	super._init()
	brick_type = BrickType.SENSOR
	brick_name = "Inventory"


func get_brick_info() -> Dictionary:
	return {
		"class": "InventorySensor",
		"name": "Inventory",
		"type": "sensor",
		"category": "Player Systems",
		"description": "Checks an inventory: has an item, has room, full, empty, a slot clicked, or changed.",
		"menu_order": 60,
		"domain": "common"
	}


func _initialize_properties() -> void:
	properties = {
		"inventory_variable": "inventory",
		"check": "has_item",
		"item": "",
		"amount": 1,
		"slots": 20,
		"grid_node_name": "ItemGrid",
		"store_count": "",
		"store_slot": "",
		"store_item": "",
		"item_list": InventoryHelpers.DEFAULT_ITEM_LIST,
	}


func get_property_definitions() -> Array:
	return [
		{"name": "inventory_variable", "type": TYPE_STRING, "default": "inventory", "variable_picker": true, "variable_types": ["Array"], "required": true, "required_label": "the inventory's Array variable"},
		{"name": "check", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Has Item,Has Room For,Is Full,Is Empty,Slot Clicked,Changed", "default": "has_item"},
		{"name": "item", "type": TYPE_STRING, "default": "", "item_picker": true, "placeholder": "Item name (blank = any item)",
			"visible_if": {"check": ["has_item", "has_room_for", "slot_clicked"]}, "required": true, "required_label": "an item name", "required_if": {"check": ["has_item", "has_room_for"]}},
		{"name": "amount", "type": TYPE_INT, "default": 1, "min": 1, "visible_if": {"check": ["has_item", "has_room_for"]}},
		{"name": "slots", "type": TYPE_INT, "default": 20, "min": 1, "visible_if": {"check": "has_room_for"}},
		{"name": "grid_node_name", "type": TYPE_STRING, "default": "ItemGrid", "node_reference": true, "accepted_node_types": ["Container", "Control"], "placeholder": "Grid node name",
			"visible_if": {"check": "slot_clicked"}},
		{"name": "store_count", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int", "float"], "visible_if": {"check": "has_item"}},
		{"name": "store_slot", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int", "float"], "visible_if": {"check": "slot_clicked"}},
		{"name": "store_item", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "visible_if": {"check": "slot_clicked"}},
		{"name": "item_list", "type": TYPE_STRING, "hint": PROPERTY_HINT_FILE, "hint_string": "*.tres,*.res", "default": InventoryHelpers.DEFAULT_ITEM_LIST,
			"visible_if": {"check": "has_room_for"}},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Checks an inventory (the Array variable the Inventory action uses).\n• Has Item: holds at least Amount of the item\n• Has Room For: Amount more of the item would fit\n• Is Full / Is Empty: every slot used / no slot used\n• Slot Clicked: the player clicked a slot in the grid (one frame per click)\n• Changed: anything in the inventory changed (one frame, and once at the start)",
		"inventory_variable": "The Array variable that holds the inventory.",
		"check": "What to check.",
		"item": "The item's name, as written in the item list. For Slot Clicked, leave blank to react to any slot, or type a name to react only to slots holding that item.",
		"amount": "How many. A number or a variable.",
		"slots": "How many slots the inventory has (the same number as on the Inventory action's Add Item).",
		"grid_node_name": "The grid of slots, e.g. UI Builder's ItemGrid. Its Show In Grid action must be running. Type its name, or Ctrl-drag the grid here from the Scene dock.",
		"store_count": "Optional number variable that always gets how many of the item the inventory holds. Handy with a Text action: Coins: 12.",
		"store_slot": "Optional number variable that gets the clicked slot (1 is the first slot).",
		"store_item": "Optional String variable that gets the name of the clicked item (blank for an empty slot).",
		"item_list": "The LBItemList with every item's stack size.",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	warnings.append_array(InventoryHelpers.inventory_variable_warnings(node, str(properties.get("inventory_variable", "")).strip_edges()))
	if _check() == "slot_clicked" and InventoryHelpers.clean_node_name(properties.get("grid_node_name", "")).is_empty():
		warnings.append("Enter the grid's node name (for example ItemGrid).")
	return warnings


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var inv := str(properties.get("inventory_variable", "inventory")).strip_edges()
	var item := str(properties.get("item", "")).strip_edges()
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = [InventoryHelpers.RUNTIME_CONST]
	var code_lines: Array[String] = ["# Inventory Sensor"]

	if inv.is_empty() or not inv.is_valid_identifier():
		code_lines.append("var sensor_active = false")
		return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}

	match _check():
		"has_item":
			var store := str(properties.get("store_count", "")).strip_edges()
			if store.is_valid_identifier():
				code_lines.append("%s = LBInventory.count(%s, \"%s\")" % [store, inv, item.c_escape()])
			code_lines.append("var sensor_active = LBInventory.has(%s, \"%s\", %s)" % [inv, item.c_escape(), _int_num("amount", 1)])
		"has_room_for":
			var list_path := str(properties.get("item_list", InventoryHelpers.DEFAULT_ITEM_LIST)).strip_edges()
			code_lines.append("var sensor_active = LBInventory.has_room(%s, \"%s\", %s, %s, \"%s\")" % [inv, item.c_escape(), _int_num("amount", 1), _int_num("slots", 20), list_path.c_escape()])
		"is_full":
			code_lines.append("var sensor_active = LBInventory.is_full(%s)" % inv)
		"is_empty":
			code_lines.append("var sensor_active = LBInventory.is_empty(%s)" % inv)
		"changed":
			var last_var := "_lb_inventory_last_%s" % label
			member_vars.append("var %s = null" % last_var)
			code_lines.append("var _inventory_now = %s.hash()" % inv)
			code_lines.append("var sensor_active = _inventory_now != %s" % last_var)
			code_lines.append("%s = _inventory_now" % last_var)
		"slot_clicked":
			var grid_name := InventoryHelpers.clean_node_name(properties.get("grid_node_name", "ItemGrid"))
			var seen_var := "_lb_inventory_clicks_%s" % label
			member_vars.append("var %s: int = -1" % seen_var)
			_append_find_node_helpers(member_vars)
			code_lines.append("var sensor_active = false")
			InventoryHelpers.append_grid_lookup(code_lines, "_grid", grid_name)
			code_lines.append("if _grid:")
			code_lines.append("\tvar _clicks = LBInventory.click_number(_grid)")
			code_lines.append("\tif %s < 0:" % seen_var)
			code_lines.append("\t\t%s = _clicks  # ignore clicks from before this started" % seen_var)
			code_lines.append("\telif _clicks != %s:" % seen_var)
			# Walk every click since the last check so two quick clicks in one
			# frame can't hide the one this brick is looking for.
			code_lines.append("\t\tvar _first_click = maxi(%s + 1, _clicks - 15) if _clicks > %s else _clicks + 1" % [seen_var, seen_var])
			code_lines.append("\t\t%s = _clicks" % seen_var)
			# The grid's own inventory, so a chest grid reports the chest's item.
			code_lines.append("\t\tvar _grid_inv = _grid.get_meta(\"_lb_inventory\", %s)" % inv)
			code_lines.append("\t\tvar _slot = -1")
			code_lines.append("\t\tvar _clicked_item = \"\"")
			code_lines.append("\t\tfor _lb_click_n in range(_first_click, _clicks + 1):")
			code_lines.append("\t\t\tvar _try_slot = LBInventory.clicked_slot_for(_grid, _lb_click_n)")
			code_lines.append("\t\t\tif _try_slot < 0:")
			code_lines.append("\t\t\t\tcontinue")
			code_lines.append("\t\t\tvar _try_item = LBInventory.slot_item(_grid_inv, _try_slot)")
			if item.is_empty():
				code_lines.append("\t\t\t_slot = _try_slot")
				code_lines.append("\t\t\t_clicked_item = _try_item")
				code_lines.append("\t\t\tsensor_active = true")
			else:
				code_lines.append("\t\t\tif _try_item.to_lower() == \"%s\":" % item.to_lower().c_escape())
				code_lines.append("\t\t\t\t_slot = _try_slot")
				code_lines.append("\t\t\t\t_clicked_item = _try_item")
				code_lines.append("\t\t\t\tsensor_active = true")
			var store_slot := str(properties.get("store_slot", "")).strip_edges()
			var store_item := str(properties.get("store_item", "")).strip_edges()
			if store_slot.is_valid_identifier() or store_item.is_valid_identifier():
				code_lines.append("\t\tif sensor_active:")
				if store_slot.is_valid_identifier():
					code_lines.append("\t\t\t%s = _slot + 1" % store_slot)
				if store_item.is_valid_identifier():
					code_lines.append("\t\t\t%s = _clicked_item" % store_item)
		_:
			code_lines.append("var sensor_active = false")

	return {"sensor_code": "\n".join(code_lines), "member_vars": member_vars}


func _check() -> String:
	return str(properties.get("check", "has_item")).to_lower().replace(" ", "_")
