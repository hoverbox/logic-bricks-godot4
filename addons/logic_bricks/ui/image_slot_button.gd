@tool
extends Button

## A square button that shows a picture. Click it to choose an image file,
## drag a picture onto it from the FileSystem dock, or right-click to clear it.

signal texture_chosen(texture: Texture2D)

const FileDropLineEdit = preload("res://addons/logic_bricks/ui/file_drop_line_edit.gd")
const IMAGE_FILTERS := ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.svg", "*.bmp", "*.tga"]

## Where the file dialog is added (the Logic Bricks panel).
var dialog_parent: Node = null


func _init() -> void:
	custom_minimum_size = Vector2(44, 44)
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tooltip_text = "Picture: click to choose one, or drag one here from the FileSystem dock.\nRight-click to remove it."
	pressed.connect(_choose_file)
	gui_input.connect(_on_gui_input)


func show_texture(texture: Texture2D) -> void:
	icon = texture
	text = "" if texture else "+"


func _choose_file() -> void:
	var dialog := EditorFileDialog.new()
	dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	dialog.access = EditorFileDialog.ACCESS_RESOURCES
	dialog.add_filter(", ".join(IMAGE_FILTERS), "Images")
	var parent := dialog_parent if dialog_parent else self
	parent.add_child(dialog)
	dialog.file_selected.connect(func(path: String):
		_use_file(path)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_file_dialog()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		show_texture(null)
		texture_chosen.emit(null)
		accept_event()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return not FileDropLineEdit.dropped_file(data, PackedStringArray(IMAGE_FILTERS)).is_empty()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_use_file(FileDropLineEdit.dropped_file(data, PackedStringArray(IMAGE_FILTERS)))


func _use_file(path: String) -> void:
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var texture := load(path) as Texture2D
	if texture:
		show_texture(texture)
		texture_chosen.emit(texture)
