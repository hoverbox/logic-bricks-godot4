@tool
extends RefCounted

## Options > Installed Packs: every brick pack found in res://addons/ (enabled
## or not) with its author, brick count and status, plus the packs bricks in
## the open scene need but this project doesn't have.
##
## Finding packs is BrickRegistry.scan_installed_packs(); this file is only
## the window. Opening it scans once; Scan for Packs scans again (after
## copying a pack into addons/ while the window is open).

const BrickRegistry = preload("res://addons/logic_bricks/core/brick_registry.gd")

const COLUMNS := ["Pack", "Author", "Bricks", "Status", ""]

var panel = null
var _dialog: AcceptDialog = null
var _content: VBoxContainer = null


func setup(owner_panel) -> void:
	panel = owner_panel


func show_installed_packs() -> void:
	if _dialog == null or not is_instance_valid(_dialog):
		_dialog = AcceptDialog.new()
		_dialog.title = "Installed Brick Packs"
		_dialog.ok_button_text = "Close"
		_dialog.min_size = Vector2i(760, 360)
		_dialog.add_button("Scan for Packs", true, "scan")
		_dialog.custom_action.connect(_on_custom_action)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(740, 300)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_content = VBoxContainer.new()
		_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_theme_constant_override("separation", 10)
		scroll.add_child(_content)
		_dialog.add_child(scroll)
		panel._popup_host().add_child(_dialog)
	refresh()
	_dialog.popup_centered()


func _on_custom_action(action: StringName) -> void:
	if action == &"scan":
		refresh()


## Rebuilds the window's contents from a fresh scan.
func refresh() -> void:
	if _content == null or not is_instance_valid(_content):
		return
	for child in _content.get_children():
		child.queue_free()
	BrickRegistry.refresh()
	var packs := BrickRegistry.scan_installed_packs()
	_content.add_child(_heading("Installed packs"))
	if packs.is_empty():
		_content.add_child(_note("No brick packs in res://addons/. A pack is an addon folder with a logic_bricks_pack.cfg file."))
	else:
		var grid := GridContainer.new()
		grid.name = "PackGrid"
		grid.columns = COLUMNS.size()
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 6)
		for title in COLUMNS:
			var header := Label.new()
			header.text = title
			header.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
			grid.add_child(header)
		for pack in packs:
			_add_pack_row(grid, pack)
		_content.add_child(grid)

	var used := missing_packs_in_scene(packs)
	if not used.is_empty():
		_content.add_child(HSeparator.new())
		_content.add_child(_heading("Used in this scene but not installed"))
		for entry in used:
			_content.add_child(_missing_row(entry))
	_content.add_child(_note("Pack API version: %d. Packs are separate addons: install one into res://addons/, then enable it here or in Project Settings > Plugins." % BrickRegistry.PACK_API_VERSION))


## Status lines for one pack, worst first. Also used by tests.
static func pack_status(pack: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var duplicate := str(pack.get("duplicate_of", ""))
	if not duplicate.is_empty():
		lines.append("⚠ Not loaded: %s already uses the id \"%s\"" % [duplicate, pack.get("id", "")])
	elif bool(pack.get("plugin_enabled", false)) and not bool(pack.get("announced", false)):
		lines.append("⚠ Enabled but not connected. Check the pack's plugin.gd")
	elif not bool(pack.get("plugin_enabled", false)):
		lines.append("Disabled")
	if bool(pack.get("api_mismatch", false)):
		lines.append("⚠ Written for pack API %d (current: %d)" % [int(pack.get("api_version", 0)), BrickRegistry.PACK_API_VERSION])
	for problem in pack.get("requirement_problems", []):
		lines.append("⚠ Needs %s" % problem)
	if lines.is_empty():
		lines.append("✓ Enabled")
	return lines


func _add_pack_row(grid: GridContainer, pack: Dictionary) -> void:
	var name_label := Label.new()
	name_label.text = str(pack.get("name", pack.get("id", "")))
	var tip := "%s\nid: %s · %s" % [pack.get("description", ""), pack.get("id", ""), pack.get("folder", "")]
	name_label.tooltip_text = tip.strip_edges()
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_child(name_label)

	var author := Label.new()
	author.text = str(pack.get("author", ""))
	grid.add_child(author)

	var bricks := Label.new()
	bricks.text = str(pack.get("brick_count", 0)) if bool(pack.get("registered", false)) else "–"
	bricks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grid.add_child(bricks)

	var status := Label.new()
	status.name = "Status_" + str(pack.get("id", ""))
	status.text = "\n".join(PackedStringArray(pack_status(pack)))
	if status.text.contains("⚠"):
		status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	grid.add_child(status)

	var action := HBoxContainer.new()
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not bool(pack.get("plugin_enabled", false)) and str(pack.get("duplicate_of", "")).is_empty():
		action.add_child(_enable_button(str(pack.get("folder_name", "")), str(pack.get("name", ""))))
	grid.add_child(action)


func _missing_row(entry: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	var nodes := PackedStringArray(entry.get("nodes", []))
	var shown := ", ".join(nodes.slice(0, 4)) + (", ..." if nodes.size() > 4 else "")
	label.text = "%s   (on %s)" % [entry.get("name", entry.get("id", "")), shown]
	row.add_child(label)
	if not str(entry.get("url", "")).is_empty():
		var link := LinkButton.new()
		link.text = "Get %s" % entry.get("name", "")
		link.tooltip_text = str(entry["url"])
		link.pressed.connect(func(): OS.shell_open(str(entry["url"])))
		row.add_child(link)
	return row


func _enable_button(folder_name: String, pack_name: String) -> Button:
	var button := Button.new()
	button.text = "Enable"
	button.tooltip_text = "Turns on the %s plugin (Project Settings > Plugins)." % pack_name
	button.pressed.connect(func(): _enable(folder_name))
	return button


func _enable(folder_name: String) -> void:
	if folder_name.is_empty() or panel == null or panel.editor_interface == null:
		return
	panel.editor_interface.set_plugin_enabled(folder_name, true)
	# The pack announces itself as its plugin starts.
	await panel.get_tree().process_frame
	refresh()
	if panel.current_node:
		panel._clipboard_helper.reload_graph_deferred(panel.current_node)


## Packs that bricks in the open scene use but that are not installed at all:
## [{"id", "name", "url", "nodes": [node names]}]. (Installed-but-disabled
## packs are already rows above, with an Enable button.)
func missing_packs_in_scene(installed: Array) -> Array:
	var root: Node = panel.editor_interface.get_edited_scene_root() if panel and panel.editor_interface else null
	if root == null:
		return []
	var installed_ids := {}
	for pack in installed:
		installed_ids[str(pack.get("id", ""))] = true
	return missing_packs_under(root, installed_ids)


static func missing_packs_under(root: Node, installed_ids: Dictionary) -> Array:
	var by_id := {}
	var order: Array = []
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for node in nodes:
		if not node.has_meta("logic_bricks_graph"):
			continue
		var graph = node.get_meta("logic_bricks_graph")
		if not (graph is Dictionary):
			continue
		for entry in graph.get("nodes", []):
			if not (entry is Dictionary):
				continue
			var cls := str(entry.get("brick_class", ""))
			if not BrickRegistry.is_pack_class(cls):
				continue
			var pack = entry.get("pack", {})
			if not (pack is Dictionary):
				pack = {}
			var id := str(pack.get("id", cls.get_slice(":", 0)))
			if installed_ids.has(id):
				continue
			if not by_id.has(id):
				by_id[id] = {"id": id, "name": str(pack.get("name", id)), "url": str(pack.get("url", "")), "nodes": []}
				order.append(id)
			var node_name := str(node.name)
			if not by_id[id]["nodes"].has(node_name):
				by_id[id]["nodes"].append(node_name)
	var result: Array = []
	for id in order:
		result.append(by_id[id])
	return result


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	return label
