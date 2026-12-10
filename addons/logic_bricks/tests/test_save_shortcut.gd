extends SceneTree

# godot --headless --path . --script res://addons/logic_bricks/tests/test_save_shortcut.gd
const LogicPanel = preload("res://addons/logic_bricks/ui/logic_brick_panel.gd")

class TestEditor extends RefCounted:
	var scene: Node
	var saves := 0
	var operations: Array[String] = []
	func get_edited_scene_root() -> Node:
		return scene
	func save_scene() -> Error:
		saves += 1
		operations.append("save")
		return OK

class TestApply extends RefCounted:
	var panel
	var calls := 0
	func _on_apply_code_pressed() -> void:
		calls += 1
		panel.editor_interface.operations.append("apply")
		await panel.get_tree().process_frame
		panel.editor_interface.operations.append("applied")

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	root.gui_embed_subwindows = true
	var panel := LogicPanel.new()
	root.add_child(panel)
	var scene := Node.new()
	scene.scene_file_path = "res://shortcut-test-scene.tscn"
	var script := GDScript.new()
	script.source_code = "extends Node\n"
	assert(script.reload() == OK)
	scene.set_script(script)
	root.add_child(scene)
	var editor := TestEditor.new()
	editor.scene = scene
	panel.editor_interface = editor
	panel.manager = RefCounted.new()
	panel.current_node = scene
	var apply := TestApply.new()
	apply.panel = panel
	panel._apply_helper = apply
	var key := InputEventKey.new()
	key.keycode = KEY_S
	key.pressed = true
	key.ctrl_pressed = true
	var edit := LineEdit.new()
	panel.add_child(edit)
	edit.grab_focus()
	root.push_input(key)
	assert(apply.calls == 1 and editor.saves == 0, "Apply must run before the scene is saved")
	panel._input(key)
	assert(apply.calls == 1, "A second save must not overlap an Apply already running")
	await process_frame
	await process_frame
	assert(editor.operations == ["apply", "applied", "save"], "The scene must be saved after Apply completes")
	key.echo = true
	panel._input(key)
	key.echo = false
	key.shift_pressed = true
	panel._input(key)
	key.shift_pressed = false
	key.alt_pressed = true
	panel._input(key)
	key.alt_pressed = false
	key.ctrl_pressed = false
	panel._input(key)
	key.ctrl_pressed = true
	key.pressed = false
	panel._input(key)
	key.pressed = true
	assert(apply.calls == 1, "Repeats, release, plain S and other modified shortcuts must not Apply")
	panel.hide()
	panel._input(key)
	assert(apply.calls == 1, "Hidden Logic Bricks must leave normal saving alone")
	panel.show()
	panel.current_node = null
	panel._input(key)
	assert(apply.calls == 1, "No selection must leave normal saving alone")
	panel.current_node = scene
	panel._window_helper._popout_window_open()
	panel.hide()
	panel._popout_window.window_input.emit(key)
	assert(apply.calls == 2, "The floating window must receive Ctrl+S even when the dock is hidden")
	await process_frame
	await process_frame
	assert(editor.saves == 2)
	panel._window_helper._dock_window()
	panel.show()
	editor.operations.clear()
	panel._input(key)
	var other_scene := Node.new()
	root.add_child(other_scene)
	editor.scene = other_scene
	await process_frame
	await process_frame
	assert(editor.saves == 2, "Switching scenes during Apply must not save the new scene")
	panel.free()
	scene.free()
	other_scene.free()
	apply.panel = null
	print("Logic Bricks save shortcut checks passed")
	quit(0)
