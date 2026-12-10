@tool
extends RefCounted

## Keeps the brick graphs of recently viewed nodes alive so re-selecting them
## is nearly instant.
##
## Building a graph is slow mostly because every brick control has to enter
## the editor's scene tree (~0.1ms per text field, no matter how it is added).
## So instead of freeing a node's bricks when you click away, its whole
## GraphEdit is hidden and kept, and a different (empty) GraphEdit takes its
## place. Clicking back shows the kept GraphEdit again - nothing is rebuilt.
##
## A kept graph is only reused when the node's saved graph metadata is still
## exactly what it was when you left (undo, renames, Rebuild from Script and
## so on change it, and then the graph is rebuilt normally).
##
## Only `panel.graph_edit` is ever visible or edited; hidden graphs do nothing.

const LogicGraphEdit = preload("res://addons/logic_bricks/ui/logic_graph_edit.gd")
const BrickRegistry = preload("res://addons/logic_bricks/core/brick_registry.gd")

## How many hidden graphs to keep. Each holds one node's bricks in memory.
const MAX_KEPT := 4

var panel = null
## node instance id -> {graph, node (WeakRef), graph_meta, used}
var _kept: Dictionary = {}
## One empty, hidden GraphEdit ready to take over when a graph is kept.
var _spare: GraphEdit = null
var _use_counter := 0


func setup(owner_panel) -> void:
	panel = owner_panel


## All GraphEdits the panel owns (shown one first), for settings that apply to
## every graph such as zoom and colors.
func all_graphs() -> Array[GraphEdit]:
	var graphs: Array[GraphEdit] = []
	if is_instance_valid(panel.graph_edit):
		graphs.append(panel.graph_edit)
	for key in _kept:
		var graph: GraphEdit = _kept[key]["graph"]
		if is_instance_valid(graph):
			graphs.append(graph)
	if is_instance_valid(_spare):
		graphs.append(_spare)
	return graphs


## Called when leaving `node`, right after its graph was saved to metadata.
## Keeps the shown graph for later and puts an empty graph in its place.
func keep_current(node: Node) -> void:
	if MAX_KEPT <= 0 or node == null or not is_instance_valid(node) or not node.has_meta("logic_bricks_graph"):
		return
	if not _has_bricks(panel.graph_edit):
		return
	_drop_invalid()
	var key := node.get_instance_id()
	if _kept.has(key):
		_discard(_kept[key]["graph"])
		_kept.erase(key)
	_use_counter += 1
	_kept[key] = {
		"graph": panel.graph_edit,
		"node": weakref(node),
		"graph_meta": (node.get_meta("logic_bricks_graph") as Dictionary).duplicate(true),
		# Which brick packs were enabled when the graph was built: a pack turned
		# on or off since means its placeholders (or pack bricks) are stale.
		"packs": str(panel.graph_edit.get_meta("lb_pack_signature", "")),
		"used": _use_counter,
	}
	_show(_take_empty_graph())


## Called instead of building `node`'s graph. Returns true when a kept graph
## was shown; false means the caller must build the graph as usual.
func restore(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var key := node.get_instance_id()
	if not _kept.has(key):
		return false
	var entry: Dictionary = _kept[key]
	_kept.erase(key)
	var graph: GraphEdit = entry["graph"]
	if not is_instance_valid(graph):
		return false
	var current_meta = node.get_meta("logic_bricks_graph") if node.has_meta("logic_bricks_graph") else null
	if not (current_meta is Dictionary) or current_meta != entry["graph_meta"] or str(entry.get("packs", "")) != BrickRegistry._announced_pack_signature():
		# The bricks changed while the node was not shown; rebuild instead.
		_discard(graph)
		return false

	var empty := panel.graph_edit as GraphEdit
	_show(graph)
	if empty != graph:
		_discard(empty)

	# Same bookkeeping _load_graph_from_metadata() does after building.
	panel._graph_loaded_for = node
	panel.selected_frame = null
	if panel.frame_settings_container:
		panel.frame_settings_container.visible = false
	if panel.frames_list:
		panel.frames_list.clear()
	panel._apply_connection_style(str(current_meta.get("connection_style", "bezier")))
	panel.next_node_id = current_meta.get("next_id", 0)
	for child in graph.get_children():
		if child is GraphNode and child.has_meta("brick_data"):
			var brick = child.get_meta("brick_data").get("brick_instance")
			if brick:
				panel._property_helper._refresh_compatibility_ui(child, brick)
	panel._states_helper.apply_view_filter.call_deferred()
	return true


## Frees every hidden graph (used before the panel is popped out or docked,
## since moving many kept graphs to a new window would be slow).
func clear() -> void:
	var graphs: Array = []
	for key in _kept:
		graphs.append(_kept[key]["graph"])
	graphs.append(_spare)
	_kept.clear()
	_spare = null
	for graph in graphs:
		if is_instance_valid(graph) and graph != panel.graph_edit:
			# Take it out of the tree now so it is not moved along with the
			# graph column; the freeing itself can wait until the frame ends.
			if graph.get_parent():
				graph.get_parent().remove_child(graph)
			var menu: Control = graph.get_meta("lb_menu", null)
			if is_instance_valid(menu):
				menu.queue_free()
			graph.queue_free()


func _has_bricks(graph: GraphEdit) -> bool:
	if not is_instance_valid(graph):
		return false
	for child in graph.get_children():
		if child is GraphNode:
			return true
	return false


func _drop_invalid() -> void:
	for key in _kept.keys():
		var entry: Dictionary = _kept[key]
		var node = entry["node"].get_ref()
		if node == null or not is_instance_valid(node) or not is_instance_valid(entry["graph"]):
			_discard(entry["graph"])
			_kept.erase(key)


## Returns an empty graph to show: the spare, the oldest kept graph (emptied)
## when the cache is full, or a new one.
func _take_empty_graph() -> GraphEdit:
	if is_instance_valid(_spare):
		var spare := _spare
		_spare = null
		return spare
	if _kept.size() > MAX_KEPT:
		var oldest_key = null
		for key in _kept:
			if oldest_key == null or int(_kept[key]["used"]) < int(_kept[oldest_key]["used"]):
				oldest_key = key
		var graph: GraphEdit = _kept[oldest_key]["graph"]
		_kept.erase(oldest_key)
		if is_instance_valid(graph):
			_empty_graph(graph)
			return graph
	return create_graph()


## A graph that is no longer needed becomes the spare, or is freed.
func _discard(graph: GraphEdit) -> void:
	if not is_instance_valid(graph) or graph == panel.graph_edit:
		return
	if not is_instance_valid(_spare):
		_empty_graph(graph)
		_spare = graph
	else:
		var menu: Control = graph.get_meta("lb_menu", null)
		if is_instance_valid(menu):
			menu.queue_free()
		graph.queue_free()


func _empty_graph(graph: GraphEdit) -> void:
	graph.clear_connections()
	var to_free: Array[Node] = []
	for child in graph.get_children():
		if child is GraphNode or child is GraphFrame:
			to_free.append(child)
	for child in to_free:
		graph.remove_child(child)
		child.free()


## Makes `graph` the panel's graph: shown in place of the current one, with
## the zoom/minimap bar and the "Script Required" overlay moved over to it.
func _show(graph: GraphEdit) -> void:
	var old := panel.graph_edit as GraphEdit
	if old == graph:
		return
	var was_visible := is_instance_valid(old) and old.visible
	if is_instance_valid(old):
		old.visible = false
		old.set_process(false)
		var old_menu: Control = old.get_meta("lb_menu", null)
		if is_instance_valid(old_menu):
			old_menu.visible = false
	var overlay: Control = panel._script_required_overlay
	if is_instance_valid(overlay) and overlay.get_parent() != graph:
		if overlay.get_parent():
			overlay.get_parent().remove_child(overlay)
		graph.add_child(overlay)
	panel.graph_edit = graph
	graph.set_process(true)
	var menu: Control = graph.get_meta("lb_menu", null)
	if is_instance_valid(menu):
		menu.visible = true
	graph.visible = was_visible
	if panel._graph_toolbar:
		panel._graph_toolbar.visible = graph.visible


## Creates a GraphEdit set up exactly like the panel's first one, inside the
## graph column, hidden.
func create_graph() -> GraphEdit:
	var graph := LogicGraphEdit.new()
	graph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph.right_disconnects = true
	graph.show_zoom_label = true
	graph.minimap_enabled = true
	graph.minimap_size = Vector2(200, 150)
	# Mouse wheel zooms, drag pans.
	graph.panning_scheme = GraphEdit.SCROLL_ZOOMS
	graph.zoom = panel._brick_size_scale
	var graph_style := StyleBoxFlat.new()
	graph_style.bg_color = panel._graph_background_color
	graph.add_theme_stylebox_override("panel", graph_style)

	graph.connection_request.connect(panel._on_connection_request)
	graph.disconnection_request.connect(panel._on_disconnection_request)
	graph.delete_nodes_request.connect(panel._on_delete_nodes_request)
	graph.popup_request.connect(panel._on_popup_request)
	graph.gui_input.connect(panel._on_graph_edit_input)
	graph.visible = false

	# The zoom/minimap bar lives in the shared toolbar above the graphs;
	# only the shown graph's bar is visible.
	var menu := graph.get_menu_hbox()
	menu.reparent(panel._graph_menus, false)
	menu.visible = false
	graph.show_menu = false
	graph.set_meta("lb_menu", menu)
	graph.visibility_changed.connect(func():
		if graph == panel.graph_edit and panel._graph_toolbar:
			panel._graph_toolbar.visible = graph.visible
	)
	panel._graph_column.add_child(graph)
	graph.set_process(false)
	return graph
