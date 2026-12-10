extends SceneTree

const Installer = preload("res://addons/logic_bricks/core/addon_update_installer.gd")
var base := "res://tmp/addon-update-test-%s" % Time.get_ticks_usec()

func _initialize() -> void:
	var target := ProjectSettings.globalize_path(base.path_join("addons/logic_bricks"))
	var work := ProjectSettings.globalize_path(base.path_join("cache"))
	DirAccess.make_dir_recursive_absolute(target)
	write(target.path_join("obsolete.gd"), "old addon")
	var zip := ProjectSettings.globalize_path(base.path_join("update.zip"))
	var files := {
		"plugin.cfg": '[plugin]\nname="Logic Bricks"\nscript="plugin.gd"\nversion="test"\n',
		"plugin.gd": "@tool\nextends EditorPlugin\n",
		"ui/logic_brick_panel.gd": "extends Control\n",
		"core/logic_brick_manager.gd": "extends RefCounted\n",
		"logic_bricks_debugger.gd": "extends Node\n",
		"empty.txt": "",
		"docs/info.txt": "new documentation"
	}
	for prefix in ["logic_bricks/", "release/addons/logic_bricks/", ""]:
		pack(zip, files, prefix)
		var result := Installer.install_archive(zip, target, work)
		assert(result.error == "", result.error)
		assert(FileAccess.get_file_as_string(target.path_join("docs/info.txt")) == "new documentation")
		assert(not FileAccess.file_exists(target.path_join("obsolete.gd")), "Old files must not survive the replacement")
		assert(DirAccess.dir_exists_absolute(result.backup), "Backup must be retained")
		write(target.path_join("obsolete.gd"), "old addon")
	var unsafe := files.duplicate()
	unsafe["../escaped.txt"] = "unsafe"
	pack(zip, unsafe, "logic_bricks/")
	assert(Installer.install_archive(zip, target, work).error != "")
	assert(FileAccess.file_exists(target.path_join("obsolete.gd")))
	assert(not FileAccess.file_exists(base.path_join("escaped.txt")))
	var incomplete := files.duplicate()
	incomplete.erase("plugin.gd")
	pack(zip, incomplete, "logic_bricks/")
	assert(Installer.install_archive(zip, target, work).error != "")
	var duplicate := files.duplicate()
	duplicate["PLUGIN.GD"] = "duplicate"
	pack(zip, duplicate, "logic_bricks/")
	assert(Installer.install_archive(zip, target, work).error != "")
	write(zip, "not a zip")
	assert(Installer.install_archive(zip, target, work).error != "")
	assert(FileAccess.file_exists(target.path_join("obsolete.gd")), "Invalid ZIPs must leave the install intact")
	print("PASS: addon ZIP replacement, backup, supported layouts, invalid archives, missing files, traversal and duplicates")
	quit()

func write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null)
	file.store_string(text)
	file.close()

func pack(path: String, files: Dictionary, prefix: String) -> void:
	var zip := ZIPPacker.new()
	assert(zip.open(path) == OK)
	for relative in files:
		assert(zip.start_file(prefix + relative) == OK)
		assert(zip.write_file(str(files[relative]).to_utf8_buffer()) == OK)
		zip.close_file()
	zip.close()
