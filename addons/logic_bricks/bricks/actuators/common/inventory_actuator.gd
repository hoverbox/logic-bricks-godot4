@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Inventory Actuator - adds, removes and moves items in an inventory, and shows
## the inventory in a grid of slots (UI Builder's Inventory Grid works as-is).
##
## The inventory is an Array variable (a global one lets the player, pickups and
## the UI share it). Each slot is {} when empty or {"item": "Coin", "count": 3}.
## Item icons, stack sizes and descriptions come from an LBItemList resource.
## The work is done by res://addons/logic_bricks/runtime/inventory.gd.

const InventoryHelpers = preload("res://addons/logic_bricks/core/inventory_brick_helpers.gd")


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Inventory"


func get_brick_info() -> Dictionary:
	return {
		"class": "InventoryActuator",
		"name": "Inventory",
		"type": "actuator",
		"category": "Player Systems",
		"description": "Adds, removes or moves items in an inventory, or shows it in a grid of slots.",
		"menu_order": 10,
		"domain": "common"
	}


func _initialize_properties() -> void:
	properties = {
		"inventory_variable": "inventory",
		"action": "add_item",
		"item": "",
		"amount": 1,
		"slots": 20,
		"from_slot": 1,
		"to_slot": 2,
		"grid_node_name": "ItemGrid",
		"store_used_item": "",
		"item_list": InventoryHelpers.DEFAULT_ITEM_LIST,
		"random_items": [
			{"item": "", "weight": "1", "min": "", "max": ""},
		],
		"odds_variable": "",
		"only_if_empty": false,
		"store_given_item": "",
	}


func get_property_definitions() -> Array:
	return [
		{"name": "inventory_variable", "type": TYPE_STRING, "default": "inventory", "variable_picker": true, "variable_types": ["Array"], "required": true, "required_label": "the inventory's Array variable"},
		{"name": "action", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Add Item:add_item,Remove Item:remove_item,Give Random Item:give_random_item,Show In Grid:show_in_grid,Use Clicked Slot:use_clicked_slot,Move Slot:move_slot,Clear:clear", "default": "add_item"},
		{"name": "item", "type": TYPE_STRING, "default": "", "item_picker": true, "placeholder": "Item name, e.g. Coin",
			"visible_if": {"action": ["add_item", "remove_item"]}, "required": true, "required_label": "an item name", "required_if": {"action": ["add_item", "remove_item"]}},
		{"name": "amount", "type": TYPE_INT, "default": 1, "min": 1, "visible_if": {"action": ["add_item", "remove_item", "use_clicked_slot"]}},
		{"name": "slots", "type": TYPE_INT, "default": 20, "min": 1, "visible_if": {"action": ["add_item", "give_random_item"]}},
		{
			"name": "random_items", "type": TYPE_ARRAY, "default": [],
			"visible_if": {"action": "give_random_item"},
			"item_label": "Item",
			"item_default": {"item": "", "weight": "1", "min": "", "max": ""},
			"item_fields": [
				{"key": "item", "row": 0, "expand": true, "placeholder": "Item name, e.g. Potion", "tooltip": "The item's name, as in the item list."},
				{"key": "weight", "row": 0, "width": 44, "label": "Chance", "placeholder": "1", "tooltip": "Chance weight: an item with 4 is twice as likely as one with 2. 0 = never."},
				{"key": "min", "row": 0, "width": 40, "label": "If", "placeholder": "min", "tooltip": "Only when the Odds Variable is at least this. Blank = no lower limit."},
				{"key": "max", "row": 0, "width": 40, "label": "to", "placeholder": "max", "tooltip": "Only when the Odds Variable is at most this. Blank = no upper limit."},
			],
		},
		{"name": "odds_variable", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["int", "float"], "placeholder": "optional, e.g. level or place", "visible_if": {"action": "give_random_item"}},
		{"name": "only_if_empty", "type": TYPE_BOOL, "default": false, "visible_if": {"action": "give_random_item"}},
		{"name": "store_given_item", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "placeholder": "optional String variable", "visible_if": {"action": "give_random_item"}},
		{"name": "from_slot", "type": TYPE_INT, "default": 1, "min": 1, "visible_if": {"action": "move_slot"}},
		{"name": "to_slot", "type": TYPE_INT, "default": 2, "min": 1, "visible_if": {"action": "move_slot"}},
		{"name": "grid_node_name", "type": TYPE_STRING, "default": "ItemGrid", "node_reference": true, "accepted_node_types": ["Container", "Control"], "placeholder": "Grid node name",
			"visible_if": {"action": ["show_in_grid", "use_clicked_slot"]}},
		{"name": "store_used_item", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["String"], "visible_if": {"action": "use_clicked_slot"}},
		{"name": "_items_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Items (shared by every Inventory brick)"},
		{"name": "item_list", "type": TYPE_STRING, "hint": PROPERTY_HINT_FILE, "hint_string": "*.tres,*.res", "default": InventoryHelpers.DEFAULT_ITEM_LIST},
		{"name": "_items", "type": TYPE_NIL, "item_list_editor": true},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Changes an inventory (an Array variable) or shows it in a grid of slots.\n• Add Item: put items in (they stack, then fill empty slots)\n• Remove Item: take items out\n• Show In Grid: keep a grid showing the inventory and let the player drag items around. Use with an Always sensor.\n• Use Clicked Slot: take items from the slot the player clicked\n• Give Random Item: add one item picked at random from a table (loot chests, enemy drops, item boxes)\n• Move Slot: move or swap two slots\n• Clear: empty every slot",
		"inventory_variable": "The Array variable that holds the inventory. Make it a global variable so pickups, the player and the UI all share one inventory.",
		"action": "What to do to the inventory.",
		"item": "The item's name, as written in the item list (capital letters don't matter).",
		"amount": "How many. A number or a variable.",
		"slots": "How many slots the inventory has. A grid with more slots makes it bigger.",
		"from_slot": "The slot to move from. 1 is the first slot.",
		"to_slot": "The slot to move to. 1 is the first slot. Different items swap; the same item stacks.",
		"grid_node_name": "The grid of slots to use, e.g. UI Builder's ItemGrid. Use self when these bricks are on the grid. Type its name, or Ctrl-drag the grid here from the Scene dock.",
		"store_used_item": "Optional String variable that gets the name of the item that was used.",
		"random_items": "The items Give Random Item picks from. Chance is a weight: 4 is twice as likely as 2. If / to limit a row to when the Odds Variable is in that range (blank = always), e.g. better loot at a higher level, or better items for racers further back.",
		"odds_variable": "Optional number variable the If / to ranges compare with, e.g. level, luck or race place. Blank = every row counts.",
		"only_if_empty": "Give nothing while the inventory holds anything. With Slots 1, the player holds one item at a time (kart racing item boxes).",
		"store_given_item": "Optional String variable that gets the name of the item given (empty when nothing was given).",
		"item_list": "The file that holds every item (name, picture, stack size, description). It's made for you when you add the first item below. To use another list, pick it with ... or drag it here from the FileSystem dock.",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	warnings.append_array(InventoryHelpers.inventory_variable_warnings(node, str(properties.get("inventory_variable", "")).strip_edges()))
	var action := _action()
	if action in ["show_in_grid", "use_clicked_slot"] and InventoryHelpers.clean_node_name(properties.get("grid_node_name", "")).is_empty():
		warnings.append("Enter the grid's node name (for example ItemGrid).")
	if action in ["add_item", "show_in_grid", "move_slot"]:
		var list_path := str(properties.get("item_list", "")).strip_edges()
		if list_path.is_empty() or not ResourceLoader.exists(list_path):
			warnings.append("No items yet. Add them under Items (shared by every Inventory brick) with the + button, so they get pictures and stack sizes.")
	return warnings


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var inv := str(properties.get("inventory_variable", "inventory")).strip_edges()
	var action := _action()
	var item := str(properties.get("item", "")).strip_edges()
	var list_path := str(properties.get("item_list", InventoryHelpers.DEFAULT_ITEM_LIST)).strip_edges()
	var label := _unique_label(chain_name)
	var member_vars: Array[String] = [InventoryHelpers.RUNTIME_CONST]
	var code_lines: Array[String] = []

	if inv.is_empty() or not inv.is_valid_identifier():
		return {"actuator_code": "push_warning(\"Inventory Action: choose the inventory's Array variable.\")", "member_vars": member_vars}

	var list_literal := "\"%s\"" % list_path.c_escape()
	match action:
		"add_item":
			code_lines.append("# Inventory: add %s" % item)
			code_lines.append("LBInventory.add(%s, \"%s\", %s, %s, %s)" % [inv, item.c_escape(), _int_num("amount", 1), _int_num("slots", 20), list_literal])
		"remove_item":
			code_lines.append("# Inventory: remove %s" % item)
			code_lines.append("LBInventory.remove(%s, \"%s\", %s)" % [inv, item.c_escape(), _int_num("amount", 1)])
		"give_random_item":
			var rows: Array[String] = []
			for row in properties.get("random_items", []):
				if not row is Dictionary or str(row.get("item", "")).strip_edges().is_empty():
					continue
				rows.append("{\"item\": \"%s\", \"weight\": \"%s\", \"min\": \"%s\", \"max\": \"%s\"}" % [
					str(row.get("item", "")).strip_edges().c_escape(), str(row.get("weight", "1")).c_escape(),
					str(row.get("min", "")).c_escape(), str(row.get("max", "")).c_escape()])
			var odds := str(properties.get("odds_variable", "")).strip_edges()
			var odds_expr := "float(%s)" % odds if odds.is_valid_identifier() else "0.0"
			code_lines.append("# Inventory: give a random item")
			code_lines.append("var _given_item = LBInventory.give_random(%s, [%s], %s, %s, %s, %s)" % [inv, ", ".join(rows), odds_expr, _int_num("slots", 20), list_literal, str(bool(properties.get("only_if_empty", false))).to_lower()])
			var store_given := str(properties.get("store_given_item", "")).strip_edges()
			if store_given.is_valid_identifier():
				code_lines.append("%s = _given_item" % store_given)
		"clear":
			code_lines.append("# Inventory: empty every slot")
			code_lines.append("LBInventory.clear(%s)" % inv)
		"move_slot":
			code_lines.append("# Inventory: move a slot (slot 1 is the first)")
			code_lines.append("LBInventory.move(%s, %s - 1, %s, %s - 1, %s)" % [inv, _int_num("from_slot", 1), inv, _int_num("to_slot", 2), list_literal])
		"show_in_grid", "use_clicked_slot":
			var grid_name := InventoryHelpers.clean_node_name(properties.get("grid_node_name", "ItemGrid"))
			var warned_var := "_lb_inventory_warned_%s" % label
			member_vars.append("var %s: bool = false" % warned_var)
			_append_find_node_helpers(member_vars)
			InventoryHelpers.append_grid_lookup(code_lines, "_grid", grid_name)
			code_lines.append("if _grid is Control:")
			if action == "show_in_grid":
				code_lines.append("\t# Inventory: keep the grid showing the inventory (and allow dragging)")
				code_lines.append("\tLBInventory.show_in_grid(_grid, %s, %s)" % [inv, list_literal])
			else:
				var store := str(properties.get("store_used_item", "")).strip_edges()
				code_lines.append("\t# Inventory: use the slot the player clicked")
				# The grid's own inventory, so clicking in a chest grid uses the chest's item.
				code_lines.append("\tvar _used_item = LBInventory.remove_from_slot(_grid.get_meta(\"_lb_inventory\", %s), LBInventory.clicked_slot(_grid), %s)" % [inv, _int_num("amount", 1)])
				if store.is_valid_identifier():
					code_lines.append("\t%s = _used_item" % store)
			code_lines.append("elif not %s:" % warned_var)
			code_lines.append("\t%s = true" % warned_var)
			code_lines.append("\tpush_warning(\"Inventory Action: could not find a grid named '%s'.\")" % grid_name.c_escape())
		_:
			code_lines.append("push_warning(\"Inventory Action: unknown action '%s'.\")" % action.c_escape())

	return {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}


func _action() -> String:
	return str(properties.get("action", "add_item")).to_lower().replace(" ", "_")
