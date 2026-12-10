extends Logger
## Captures engine/script errors during a test variant.

var errors: Array = []
var _mutex := Mutex.new()
var enabled := false

func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
	if not enabled:
		return
	var text := rationale if not rationale.is_empty() else code
	# Ignore noise unrelated to the brick under test.
	if file.contains("godot_ai") or file.contains("logic_bricks/tests/behaviour"):
		return
	_mutex.lock()
	errors.append({"type": error_type, "text": text, "file": file, "line": line, "func": function})
	_mutex.unlock()

func _log_message(_message: String, _error: bool) -> void:
	pass

func take() -> Array:
	_mutex.lock()
	var out := errors.duplicate()
	errors.clear()
	_mutex.unlock()
	return out
