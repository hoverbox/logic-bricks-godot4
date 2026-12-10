@tool
extends RefCounted

## Extract first, then swap whole folders. Keep the previous addon as a backup.
static func install_archive(zip_path: String, target: String, work_root: String) -> Dictionary:
	var reader := ZIPReader.new()
	if reader.open(zip_path) != OK:
		return {"error": "Could not open this ZIP archive."}
	var result := _install(reader, target, work_root)
	reader.close()
	return result


static func _install(reader: ZIPReader, target: String, work_root: String) -> Dictionary:
	var entries := reader.get_files()
	var roots: Array[String] = []
	for entry in entries:
		if entry == "plugin.cfg" or entry == "logic_bricks/plugin.cfg" or entry.ends_with("/logic_bricks/plugin.cfg"):
			roots.append(entry.trim_suffix("plugin.cfg"))
	if roots.size() != 1:
		return {"error": "Choose a ZIP containing exactly one Logic Bricks addon folder with plugin.cfg."}
	var prefix := roots[0]
	var files: Dictionary = {}
	var destinations: Dictionary = {}
	for entry in entries:
		if not entry.begins_with(prefix):
			continue
		var relative := entry.trim_prefix(prefix)
		if relative.is_empty():
			continue
		if relative.begins_with("/") or "\\" in relative or ":" in relative:
			return {"error": "Unsafe ZIP path: " + entry}
		for part in relative.trim_suffix("/").split("/"):
			if part in ["", ".", ".."] or part.ends_with(".") or part.ends_with(" "):
				return {"error": "Unsafe ZIP path: " + entry}
		if relative.ends_with("/"):
			continue
		var key := relative.to_lower()
		if destinations.has(key):
			return {"error": "Duplicate ZIP path: " + relative}
		destinations[key] = true
		files[relative] = entry
	for required in ["plugin.cfg", "plugin.gd", "ui/logic_brick_panel.gd", "core/logic_brick_manager.gd", "logic_bricks_debugger.gd"]:
		if not files.has(required) or reader.read_file(files[required]).is_empty():
			return {"error": "Missing required Logic Bricks file: " + required}
	var config := ConfigFile.new()
	if config.parse(reader.read_file(files["plugin.cfg"]).get_string_from_utf8()) != OK:
		return {"error": "Invalid plugin.cfg in ZIP."}
	if config.get_value("plugin", "name", "") != "Logic Bricks" or config.get_value("plugin", "script", "") != "plugin.gd":
		return {"error": "This is not a Logic Bricks addon ZIP."}
	# Outside addons: Godot must not discover another copy of the plugin.
	var session := work_root.path_join("%s-%s" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()])
	var stage := session.path_join("new")
	var backup := session.path_join("previous")
	var err := DirAccess.make_dir_recursive_absolute(stage)
	if err != OK:
		return {"error": "Could not create staging folder: " + error_string(err)}
	for relative in files:
		var destination := stage.path_join(relative)
		err = DirAccess.make_dir_recursive_absolute(destination.get_base_dir())
		if err != OK:
			return {"error": "Could not extract " + relative}
		var bytes := reader.read_file(files[relative])
		if bytes.is_empty() and relative.get_extension() in ["gd", "cfg"]:
			return {"error": "Could not read addon script/config: " + relative}
		var file := FileAccess.open(destination, FileAccess.WRITE)
		if file == null:
			return {"error": "Could not write " + relative}
		file.store_buffer(bytes)
		file.flush()
		err = file.get_error()
		file.close()
		if err != OK:
			return {"error": "Could not finish writing " + relative}
	if not DirAccess.dir_exists_absolute(target):
		return {"error": "Installed Logic Bricks folder not found."}
	err = DirAccess.rename_absolute(target, backup)
	if err != OK:
		return {"error": "Could not back up the current addon: " + error_string(err)}
	err = DirAccess.rename_absolute(stage, target)
	if err != OK:
		if DirAccess.rename_absolute(backup, target) != OK:
			return {"error": "Update failed. Restore the previous addon from: " + backup}
		return {"error": "Could not install update. The previous addon was restored."}
	return {"error": "", "backup": backup, "version": str(config.get_value("plugin", "version", "unknown"))}
