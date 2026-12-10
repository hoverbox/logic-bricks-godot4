@tool
@icon("res://addons/logic_bricks/runtime/lb_item.svg")
class_name LBItemList
extends Resource

## Every item in the game, for the Logic Bricks Inventory bricks.
##
## The easy way: add items in an Inventory action's Items list (the file
## res://item_list.tres is made for you). You can also edit this file in the
## Inspector, or make one with Create New > Resource > LBItemList.

@export var items: Array[LBItem] = []


## The item with this name (capital letters don't matter), or null.
func find(item_name: String) -> LBItem:
	var key := item_name.strip_edges().to_lower()
	for item in items:
		if item != null and item.name.strip_edges().to_lower() == key:
			return item
	return null


## All item names, in list order.
func names() -> PackedStringArray:
	var result := PackedStringArray()
	for item in items:
		if item != null and not item.name.strip_edges().is_empty():
			result.append(item.name.strip_edges())
	return result
