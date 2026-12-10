@tool
extends HBoxContainer

## Base for custom inspector widgets in brick packs.
##
## A property definition can name a widget script, and the brick panel then
## builds that widget instead of its usual field:
##
##   {"name": "hand", "type": TYPE_STRING, "default": "right",
##    "widget": "res://addons/my_pack/widgets/hand_picker.gd"}
##
## The widget script extends this file and overrides set_value() and
## get_value(). Call emit_value(v) whenever the user changes the value; the
## panel stores it on the brick and saves the graph. The label with the
## property's name is added by the panel, to the left of the widget.
##
## If the widget script is missing or fails to load, the panel shows its
## normal field for the property instead (and says so once in Output), so a
## broken widget never hides a setting.
##
## Part of the pack Stable API (see "Brick Pack API" in the docs).

signal value_changed(value)

## The brick this widget edits (a LogicBrick). Read its other properties with
## brick.get_property(); don't set them from here.
var brick = null
## The property this widget edits.
var property_name: String = ""
## Its property definition, including any extra keys the pack added.
var definition: Dictionary = {}
## The node whose bricks are shown (can be null). Useful for pickers.
var context_node: Node = null


## Called once by the panel before set_value(). Override to build children
## that depend on the brick or node; call super.setup(...) first.
func setup(owner_brick, prop_name: String, prop_definition: Dictionary, node: Node) -> void:
	brick = owner_brick
	property_name = prop_name
	definition = prop_definition
	context_node = node


## Show this value (the property's saved value, or its default).
func set_value(_value) -> void:
	pass


## The value to save. Override.
func get_value():
	return definition.get("default")


## Call when the user changes the value.
func emit_value(value) -> void:
	value_changed.emit(value)
