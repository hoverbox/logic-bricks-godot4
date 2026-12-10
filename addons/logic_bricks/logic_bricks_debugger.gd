extends CanvasLayer
## Runtime-only Logic Bricks watch overlay.
## This script inspects watched node metadata and script properties. It does not
## require debug statements to be added to generated gameplay scripts.

const SCAN_INTERVAL := 0.5
const UPDATE_INTERVAL := 0.1
const TOGGLE_KEY := KEY_F8
const GLOBAL_VARS_SETTING: String = "logic_bricks/global_vars"

var _panel: PanelContainer
var _label: Label
var _nodes: Array[Node] = []
var _scan_elapsed := 0.0
var _update_elapsed := 0.0
var _overlay_visible := true

# Live graph debugging uses low-frequency state snapshots instead of reporting
# every brick execution. Generated scripts register once, then this autoload
# polls their compact chain-state arrays four times per second.
const GRAPH_SNAPSHOT_INTERVAL := 0.25
var _graph_snapshot_elapsed := 0.0
var _debug_nodes: Array[WeakRef] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	layer = 1000
	_build_overlay()
	_scan_nodes()
	_refresh_text()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == TOGGLE_KEY:
		_overlay_visible = not _overlay_visible
		if is_instance_valid(_panel):
			_panel.visible = _overlay_visible
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_scan_elapsed += delta
	_update_elapsed += delta
	_graph_snapshot_elapsed += delta
	if _graph_snapshot_elapsed >= GRAPH_SNAPSHOT_INTERVAL:
		_graph_snapshot_elapsed = 0.0
		_send_graph_snapshot()
	if _scan_elapsed >= SCAN_INTERVAL:
		_scan_elapsed = 0.0
		_scan_nodes()
	if _update_elapsed >= UPDATE_INTERVAL:
		_update_elapsed = 0.0
		_refresh_text()



## Generated Logic Bricks scripts call this once from _ready(). We keep WeakRef
## entries so scenes can be reloaded/freed without explicit unregister traffic.
func register_debug_node(node: Node) -> void:
	if not EngineDebugger.is_active() or node == null:
		return
	for existing_ref in _debug_nodes:
		var existing = existing_ref.get_ref()
		if existing == node:
			return
	_debug_nodes.append(weakref(node))


func _send_graph_snapshot() -> void:
	if not EngineDebugger.is_active():
		return
	var batch: Array = []
	var live_refs: Array[WeakRef] = []
	for node_ref in _debug_nodes:
		var node = node_ref.get_ref()
		if node == null or not is_instance_valid(node):
			continue
		live_refs.append(node_ref)
		if not node.has_method("_logic_bricks_get_debug_snapshot"):
			continue
		var active_ids = node.call("_logic_bricks_get_debug_snapshot")
		if not (active_ids is Array):
			active_ids = []
		batch.append([str(node.get_path()), active_ids])
	_debug_nodes = live_refs
	if not batch.is_empty():
		EngineDebugger.send_message("logic_bricks:graph_snapshot_batch", batch)


func _build_overlay() -> void:
	_panel = PanelContainer.new()
	_panel.name = "LogicBricksDebugOverlay"
	_panel.position = Vector2(12, 12)
	_panel.custom_minimum_size = Vector2(300, 0)
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title := Label.new()
	title.text = "🐞 Logic Bricks Debugger"
	title.add_theme_font_size_override("font_size", 18)
	box.add_child(title)

	_label = Label.new()
	_label.text = "No watched variables or states."
	_label.add_theme_font_size_override("font_size", 15)
	box.add_child(_label)


func _scan_nodes() -> void:
	_nodes.clear()
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	_collect_watched_nodes(tree.current_scene)


func _collect_watched_nodes(node: Node) -> void:
	if _node_has_watches(node):
		_nodes.append(node)
	for child in node.get_children():
		_collect_watched_nodes(child)


func _node_has_watches(node: Node) -> bool:
	if node.has_meta("logic_bricks_variables"):
		var vars = node.get_meta("logic_bricks_variables")
		if vars is Array:
			for data in vars:
				if data is Dictionary and _is_watch_enabled(data.get("debug_watch", false)):
					return true
	if _is_watch_enabled(node.get_meta("logic_bricks_debug_watch_state", false)):
		return true
	return false


func _refresh_text() -> void:
	if not is_instance_valid(_label):
		return
	var sections: Array[String] = []
	for node in _nodes:
		if not is_instance_valid(node):
			continue
		var lines: Array[String] = []
		_append_state_watch(node, lines)
		_append_variable_watches(node, lines)
		if not lines.is_empty():
			sections.append("[ %s ]\n%s" % [str(node.name), "\n".join(lines)])
	# Globals belong to the project, not to whichever scene is running, so they
	# get their own section that shows in every scene.
	var global_lines: Array[String] = []
	_append_global_watches(global_lines)
	if not global_lines.is_empty():
		sections.append("[ Globals ]\n%s" % "\n".join(global_lines))
	var has_watches := not sections.is_empty()
	_label.text = "No watched variables or states." if not has_watches else "\n\n".join(sections)
	if is_instance_valid(_panel):
		_panel.visible = _overlay_visible and has_watches


func _append_variable_watches(node: Node, lines: Array[String]) -> void:
	if not node.has_meta("logic_bricks_variables"):
		return
	var vars = node.get_meta("logic_bricks_variables")
	if not (vars is Array):
		return
	var property_names := _get_property_names(node)
	for data in vars:
		if not (data is Dictionary) or not _is_watch_enabled(data.get("debug_watch", false)):
			continue
		var variable_name := str(data.get("name", ""))
		if variable_name.is_empty():
			continue
		if property_names.has(variable_name):
			lines.append("%s: %s" % [variable_name, _format_value(node.get(variable_name))])
		else:
			lines.append("%s: <not found; apply code>" % variable_name)


func _append_global_watches(lines: Array[String]) -> void:
	var globals := _get_global_definitions()
	if globals.is_empty():
		return
	var global_node := get_node_or_null("/root/GlobalVars")
	var property_names := _get_property_names(global_node) if global_node else {}
	for data in globals:
		if not (data is Dictionary) or not _is_watch_enabled(data.get("debug_watch", false)):
			continue
		var variable_name := str(data.get("name", "")).strip_edges().replace(" ", "_")
		if variable_name.is_empty():
			continue
		if global_node and property_names.has(variable_name):
			lines.append("%s: %s" % [variable_name, _format_value(global_node.get(variable_name))])
		else:
			lines.append("%s: <not found in GlobalVars>" % variable_name)


## Global variable definitions (including their debug-watch flags) are saved
## project-wide in project.godot, so they are readable in any running scene.
## Older projects kept them on the edited scene's root; use that as a fallback.
func _get_global_definitions() -> Array:
	if ProjectSettings.has_setting(GLOBAL_VARS_SETTING):
		var project_globals = ProjectSettings.get_setting(GLOBAL_VARS_SETTING, [])
		if project_globals is Array:
			return project_globals
	var tree := get_tree()
	if tree and tree.current_scene and tree.current_scene.has_meta("logic_bricks_global_vars"):
		var scene_globals = tree.current_scene.get_meta("logic_bricks_global_vars")
		if scene_globals is Array:
			return scene_globals
	return []


func _append_state_watch(node: Node, lines: Array[String]) -> void:
	if not node.has_meta("logic_bricks_states"):
		return
	var states = node.get_meta("logic_bricks_states")
	if not (states is Array):
		return
	if not _is_watch_enabled(node.get_meta("logic_bricks_debug_watch_state", false)):
		return
	var names_by_id := {}
	for data in states:
		if not (data is Dictionary):
			continue
		names_by_id[str(data.get("id", ""))] = str(data.get("name", data.get("id", "")))
	var state_id := ""
	if node.has_method("_logic_brick_get_state_signature"):
		state_id = str(node.call("_logic_brick_get_state_signature"))
	else:
		var property_names := _get_property_names(node)
		if not property_names.has("_logic_brick_state"):
			lines.append("State: <not found; apply code>")
			return
		state_id = str(node.get("_logic_brick_state"))
	lines.append("State: %s" % str(names_by_id.get(state_id, state_id if not state_id.is_empty() else "None")))


func _get_property_names(object: Object) -> Dictionary:
	var result := {}
	if object == null:
		return result
	for property_data in object.get_property_list():
		result[str(property_data.get("name", ""))] = true
	return result


func _is_watch_enabled(value: Variant) -> bool:
	# Be deliberately strict. Older metadata or text serialization may contain
	# the strings "true"/"false"; bool("false") evaluates to true in GDScript.
	# Only an actual true value (or an explicitly true string for migration)
	# should enable a runtime watch.
	if value is bool:
		return value
	if value is String:
		return value.strip_edges().to_lower() == "true"
	if value is int:
		return value == 1
	return false


func _format_value(value) -> String:
	if value is Array:
		if value.is_empty():
			return "[]"
		var lines: Array[String] = ["Array (%d items)" % value.size()]
		for i in range(value.size()):
			lines.append("  [%d] %s" % [i, _format_value(value[i])])
		return "\n".join(lines)
	if value is float:
		return "%.3f" % value
	if value is String:
		return '"%s"' % value
	return str(value)
