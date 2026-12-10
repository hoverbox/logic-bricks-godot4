@tool
extends LineEdit

## LineEdit that accepts a file dragged from Godot's FileSystem dock.
## filters uses the same patterns as file dialogs ("*.tres,*.res" or
## ["*.png", "*.jpg"]); empty accepts any file. Dropping emits file_dropped.

signal file_dropped(path: String)

var filters: PackedStringArray = []


func set_filters(value) -> void:
	filters = parse_filters(value)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return not dropped_file(data, filters).is_empty()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var path := dropped_file(data, filters)
	if not path.is_empty():
		# Applied deferred so LineEdit's own text drop can't add to it.
		call_deferred("_apply_drop", path)


func _apply_drop(path: String) -> void:
	file_dropped.emit(path)


## The single file in a FileSystem-dock drag that matches filters, or "".
static func dropped_file(data: Variant, file_filters: PackedStringArray) -> String:
	if typeof(data) != TYPE_DICTIONARY or str(data.get("type", "")) != "files":
		return ""
	var files = data.get("files", [])
	if not (files is Array or files is PackedStringArray) or files.size() != 1:
		return ""
	var path := str(files[0])
	if file_filters.is_empty():
		return path
	for pattern in file_filters:
		if path.to_lower().match(pattern.strip_edges().to_lower()):
			return path
	return ""


## "*.png,*.jpg ; Images" or ["*.png"] -> ["*.png", "*.jpg"]
static func parse_filters(value) -> PackedStringArray:
	var out := PackedStringArray()
	var parts: Array = value if value is Array or value is PackedStringArray else str(value).split(",")
	for part in parts:
		for piece in str(part).split(";")[0].split(","):
			var pattern := piece.strip_edges()
			if pattern.begins_with("*"):
				out.append(pattern)
	return out
