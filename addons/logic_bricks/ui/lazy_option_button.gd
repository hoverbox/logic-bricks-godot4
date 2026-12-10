@tool
extends Button

## Drop-in stand-in for OptionButton used inside bricks.
## A real OptionButton builds a PopupMenu (a Window with ~10 internal nodes)
## when it is created, and every add_item() updates that menu. With dozens of
## dropdowns per graph this was a large part of the time it took to select a
## node. This button keeps its items in plain arrays and only builds the menu
## the first time it is opened.
##
## Supports the OptionButton API the bricks use: add_item, add_separator,
## clear, selected, select, item_count, get/set_item_metadata, get_item_text,
## set_item_text, get_item_id, get_item_index, set/is_item_disabled,
## get_selected_id, get_selected_metadata, get_popup, item_selected.

signal item_selected(index: int)

var _texts: PackedStringArray = []
var _ids: PackedInt32Array = []
var _metadata: Array = []
var _disabled_items: Array[bool] = []
var _separators: Array[bool] = []
var _selected := -1
var _popup: PopupMenu = null
var _base_min_width := -1.0

var item_count: int:
	get:
		return _texts.size()

var selected: int:
	get:
		return _selected
	set(value):
		select(value)


func _init() -> void:
	theme_type_variation = &"OptionButton"
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func add_item(label: String, id: int = -1) -> void:
	_texts.append(label)
	_ids.append(id if id >= 0 else _texts.size() - 1)
	_metadata.append(null)
	_disabled_items.append(false)
	_separators.append(false)
	if _texts.size() == 1 and _selected < 0:
		# OptionButton selects the first item it gets.
		_select_internal(0)
	_queue_fit()


func add_separator(label: String = "") -> void:
	_texts.append(label)
	_ids.append(_texts.size() - 1)
	_metadata.append(null)
	_disabled_items.append(true)
	_separators.append(true)
	_queue_fit()


func clear() -> void:
	_texts.clear()
	_ids.clear()
	_metadata.clear()
	_disabled_items.clear()
	_separators.clear()
	_selected = -1
	text = ""
	_queue_fit()


func select(index: int) -> void:
	_select_internal(index if index >= 0 and index < _texts.size() else -1)


func _select_internal(index: int) -> void:
	_selected = index
	text = _texts[index] if index >= 0 else ""


func get_selected_id() -> int:
	return _ids[_selected] if _selected >= 0 else -1


func get_selected_metadata() -> Variant:
	return _metadata[_selected] if _selected >= 0 else null


func get_item_text(index: int) -> String:
	return _texts[index] if index >= 0 and index < _texts.size() else ""


func set_item_text(index: int, label: String) -> void:
	if index < 0 or index >= _texts.size():
		return
	_texts[index] = label
	if index == _selected:
		text = label
	_queue_fit()


func get_item_id(index: int) -> int:
	return _ids[index] if index >= 0 and index < _ids.size() else -1


func get_item_index(id: int) -> int:
	return _ids.find(id)


func get_item_metadata(index: int) -> Variant:
	return _metadata[index] if index >= 0 and index < _metadata.size() else null


func set_item_metadata(index: int, value: Variant) -> void:
	if index >= 0 and index < _metadata.size():
		_metadata[index] = value


func set_item_disabled(index: int, value: bool) -> void:
	if index >= 0 and index < _disabled_items.size():
		_disabled_items[index] = value


func is_item_disabled(index: int) -> bool:
	return _disabled_items[index] if index >= 0 and index < _disabled_items.size() else false


## The real PopupMenu. Created on first use; joins the tree when first opened.
## Theme overrides set on it are kept for every later opening.
func get_popup() -> PopupMenu:
	if _popup == null:
		_popup = PopupMenu.new()
		_popup.id_pressed.connect(_on_popup_id_pressed)
	return _popup


func _pressed() -> void:
	var popup := get_popup()
	if popup.get_parent() == null:
		add_child(popup, false, Node.INTERNAL_MODE_FRONT)
	if popup.visible:
		popup.hide()
		return
	popup.clear()
	for i in _texts.size():
		if _separators[i]:
			popup.add_separator(_texts[i], i)
			continue
		popup.add_radio_check_item(_texts[i], i)
		popup.set_item_checked(popup.get_item_count() - 1, i == _selected)
		popup.set_item_disabled(popup.get_item_count() - 1, _disabled_items[i])
	var scale := get_global_transform_with_canvas().get_scale()
	popup.position = Vector2i(get_screen_position() + Vector2(0.0, size.y * scale.y))
	popup.size = Vector2i(int(size.x * scale.x), 0)
	if _selected >= 0:
		popup.set_focused_item(popup.get_item_index(_selected))
	popup.popup()


func _on_popup_id_pressed(index: int) -> void:
	if index < 0 or index >= _texts.size() or index == _selected:
		return
	_select_internal(index)
	item_selected.emit(index)


## Like OptionButton's fit_to_longest_item: wide enough for the longest item,
## so the brick does not change width when another item is picked.
func _queue_fit() -> void:
	if is_inside_tree():
		_fit_to_longest_item()


func _fit_to_longest_item() -> void:
	if _base_min_width < 0.0:
		_base_min_width = custom_minimum_size.x
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	var longest := 0.0
	if font != null:
		for i in _texts.size():
			if not _separators[i]:
				longest = maxf(longest, font.get_string_size(_texts[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var style := get_theme_stylebox(&"normal")
	var style_width := style.get_minimum_size().x if style != null else 0.0
	var arrow := _get_arrow_icon()
	var arrow_width := float(arrow.get_width()) if arrow != null else _FALLBACK_ARROW_SIZE.x
	var width := longest + style_width + arrow_width + float(get_theme_constant(&"arrow_margin")) + float(get_theme_constant(&"h_separation"))
	custom_minimum_size.x = maxf(_base_min_width, ceilf(width))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_THEME_CHANGED:
			_fit_to_longest_item()
		NOTIFICATION_PREDELETE:
			# A popup that was never opened has no parent, so free it here.
			if _popup != null and is_instance_valid(_popup) and _popup.get_parent() == null:
				_popup.free()


## The dropdown arrow. get_theme_icon() returns Godot's red "missing icon"
## placeholder (a broken page) instead of null when the theme has no such icon,
## so always ask has_theme_icon() first. Order: this button's theme, the
## OptionButton type, the editor's own option arrow. null = draw a plain arrow.
func _get_arrow_icon() -> Texture2D:
	if has_theme_icon(&"arrow"):
		return get_theme_icon(&"arrow")
	if has_theme_icon(&"arrow", &"OptionButton"):
		return get_theme_icon(&"arrow", &"OptionButton")
	if Engine.is_editor_hint():
		var editor_theme := EditorInterface.get_editor_theme()
		if editor_theme:
			if editor_theme.has_icon(&"arrow", &"OptionButton"):
				return editor_theme.get_icon(&"arrow", &"OptionButton")
			if editor_theme.has_icon(&"GuiOptionArrow", &"EditorIcons"):
				return editor_theme.get_icon(&"GuiOptionArrow", &"EditorIcons")
	return null


const _FALLBACK_ARROW_SIZE := Vector2(10.0, 6.0)


func _draw() -> void:
	var margin := float(get_theme_constant(&"arrow_margin"))
	var color := get_theme_color(&"font_disabled_color") if disabled else get_theme_color(&"font_color")
	var arrow := _get_arrow_icon()
	if arrow != null:
		var pos := Vector2(size.x - arrow.get_width() - margin, (size.y - arrow.get_height()) * 0.5)
		draw_texture(arrow, pos, color)
		return
	# No arrow icon anywhere: draw a small down-pointing triangle instead.
	var s := _FALLBACK_ARROW_SIZE
	var right := size.x - maxf(margin, 4.0)
	var top := (size.y - s.y) * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(right - s.x, top), Vector2(right, top), Vector2(right - s.x * 0.5, top + s.y)
	]), color)
