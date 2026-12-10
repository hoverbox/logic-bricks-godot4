@tool
@icon("res://addons/logic_bricks/runtime/lb_item.svg")
class_name LBItem
extends Resource

## One kind of item for the Logic Bricks Inventory bricks.
## Make these inside an LBItemList (one list for the whole game).

## The name the Inventory bricks use, e.g. "Coin". Capital letters don't matter.
@export var name: String = "":
	set(value):
		name = value
		resource_name = value  # shows the name in the Inspector's list
		emit_changed()

## The picture shown in inventory slots.
@export var icon: Texture2D

## How many fit in one slot. 1 = never stacks (swords, keys).
@export_range(1, 9999) var max_stack: int = 99

## Shown when the mouse rests on the item in an inventory.
@export_multiline var description: String = ""
