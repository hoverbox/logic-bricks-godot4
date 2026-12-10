@tool
extends Node

const Installer = preload("res://addons/logic_bricks/core/addon_update_installer.gd")
var plugin: EditorPlugin
var picker: FileDialog
var confirmation: ConfirmationDialog
var message: AcceptDialog
var selected_zip := ""
var installing := false


func setup(owner_plugin: EditorPlugin) -> void:
	plugin = owner_plugin
	picker = FileDialog.new()
	picker.title = "Choose Logic Bricks Update ZIP"
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.filters = PackedStringArray(["*.zip ; ZIP archives"])
	picker.file_selected.connect(_selected)
	add_child(picker)
	confirmation = ConfirmationDialog.new()
	confirmation.title = "Update Logic Bricks"
	confirmation.ok_button_text = "Install & Restart"
	confirmation.confirmed.connect(_install)
	add_child(confirmation)
	message = AcceptDialog.new()
	message.title = "Logic Bricks Update"
	add_child(message)


func open() -> void:
	if installing:
		return
	if plugin.get_editor_interface().is_playing_scene():
		show_message("Stop the running game before updating Logic Bricks.")
		return
	var downloads_dir := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if not downloads_dir.is_empty() and DirAccess.dir_exists_absolute(downloads_dir):
		picker.current_dir = downloads_dir
	_sort_updates_newest_first()
	picker.popup_centered_ratio(0.7)


func _sort_updates_newest_first() -> void:
	# FileDialog has no public sort setter. Activate its built-in menu option
	# so the file order and checked menu item stay in sync.
	var labels := ["Sort by Modified Time (Newest First)", "Sort by Last Modified"]
	for node in picker.get_vbox().find_children("*", "MenuButton", true, false):
		var button := node as MenuButton
		var menu := button.get_popup()
		for index in range(menu.item_count):
			var caption := menu.get_item_text(index)
			for label in labels:
				if caption == label or caption == TranslationServer.translate(label):
					menu.id_pressed.emit(menu.get_item_id(index))
					return
	push_warning("Logic Bricks: Could not find the file picker's newest-first sorting option.")


func _selected(path: String) -> void:
	selected_zip = path
	confirmation.dialog_text = "Install %s?\n\nThis replaces every file in addons/logic_bricks. Custom files in that folder move to a backup in .godot/logic_bricks_updates.\n\nSave your work first, including unnamed scenes. Godot will save open scenes and restart after installation." % path.get_file()
	confirmation.popup_centered(Vector2i(620, 260))


func _install() -> void:
	if installing:
		return
	if plugin.get_editor_interface().is_playing_scene():
		show_message("Stop the running game before updating Logic Bricks.")
		return
	installing = true
	plugin.panel._variables_helper.flush_pending_typing()
	plugin.get_editor_interface().save_all_scenes()
	var result := Installer.install_archive(selected_zip, ProjectSettings.globalize_path("res://addons/logic_bricks"), ProjectSettings.globalize_path("res://.godot/logic_bricks_updates"))
	if not result.error.is_empty():
		installing = false
		show_message(result.error)
		return
	print("Logic Bricks updated to %s. Previous addon: %s" % [result.version, result.backup])
	plugin.get_editor_interface().restart_editor.call_deferred(false)


func show_message(text: String) -> void:
	message.dialog_text = text
	message.popup_centered(Vector2i(620, 200))
