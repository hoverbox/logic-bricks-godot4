@tool
extends Button

## Drop-in stand-in for MenuButton used inside bricks.
## A real MenuButton builds its PopupMenu (a Window with about ten internal
## nodes) the moment it is created, and every one of those joins the editor
## tree when the brick is shown - a large part of the time it took to select
## a node with many bricks. Here the PopupMenu is only created when
## get_popup() is first called and only joins the tree the first time the
## button is pressed, so unopened pickers cost almost nothing.

var _popup: PopupMenu = null


func _init() -> void:
	theme_type_variation = &"MenuButton"
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS


## Same as MenuButton.get_popup(). Safe to call while building the brick:
## the menu stays out of the scene tree until it is opened.
func get_popup() -> PopupMenu:
	if _popup == null:
		_popup = PopupMenu.new()
	return _popup


func _pressed() -> void:
	var popup := get_popup()
	if popup.get_parent() == null:
		add_child(popup, false, Node.INTERNAL_MODE_FRONT)
	if popup.visible:
		popup.hide()
		return
	var scale := get_global_transform_with_canvas().get_scale()
	popup.position = Vector2i(get_screen_position() + Vector2(0.0, size.y * scale.y))
	popup.size = Vector2i(int(size.x * scale.x), 0)
	popup.popup()


func _notification(what: int) -> void:
	# A popup that was never opened has no parent, so it is not freed with
	# the button; free it here to avoid leaking it.
	if what == NOTIFICATION_PREDELETE and _popup != null and is_instance_valid(_popup) and _popup.get_parent() == null:
		_popup.free()
