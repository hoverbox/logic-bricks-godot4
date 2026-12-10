@tool
extends RefCounted

const BrickGraphNode = preload("res://addons/logic_bricks/ui/brick_graph_node.gd")
const BrickRegistry = preload("res://addons/logic_bricks/core/brick_registry.gd")
const DocumentationHelper = preload("res://addons/logic_bricks/core/documentation_helper.gd")
const MissingPackBrick = preload("res://addons/logic_bricks/core/missing_pack_brick.gd")

var panel = null


func setup(owner_panel) -> void:
	panel = owner_panel


func apply_brick_visual_style(graph_node: GraphNode, brick_type: String) -> void:
	var header_color := Color.WHITE
	match brick_type:
		"sensor": header_color = panel._brick_sensor_color
		"controller": header_color = panel._brick_controller_color
		"actuator": header_color = panel._brick_actuator_color
		_: return

	var titlebar := StyleBoxFlat.new()
	titlebar.bg_color = header_color
	titlebar.corner_radius_top_left = 4
	titlebar.corner_radius_top_right = 4
	titlebar.content_margin_left = 10.0
	var titlebar_selected := titlebar.duplicate()
	titlebar_selected.bg_color = header_color.lightened(0.12)
	titlebar_selected.border_width_left = 3
	titlebar_selected.border_width_top = 3
	titlebar_selected.border_width_right = 3
	titlebar_selected.border_color = Color.WHITE
	graph_node.add_theme_stylebox_override("titlebar", titlebar)
	graph_node.add_theme_stylebox_override("titlebar_selected", titlebar_selected)
	var titlebar_hbox := graph_node.get_titlebar_hbox()
	if titlebar_hbox.get_child_count() > 0 and titlebar_hbox.get_child(0) is Label:
		var title_label := titlebar_hbox.get_child(0) as Label
		title_label.add_theme_color_override("font_color", panel._brick_header_text_color)
		title_label.add_theme_color_override("font_outline_color", Color.TRANSPARENT)
		title_label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		title_label.add_theme_constant_override("outline_size", 0)

	var body := StyleBoxFlat.new()
	body.bg_color = panel._brick_body_color
	body.corner_radius_bottom_left = 4
	body.corner_radius_bottom_right = 4
	var body_selected := body.duplicate()
	body_selected.bg_color = panel._brick_body_color.lightened(0.08)
	body_selected.border_width_left = 3
	body_selected.border_width_right = 3
	body_selected.border_width_bottom = 3
	body_selected.border_color = Color.WHITE
	graph_node.add_theme_stylebox_override("panel", body)
	graph_node.add_theme_stylebox_override("panel_selected", body_selected)


func apply_brick_connection_ports(graph_node: GraphNode, brick_type: String) -> void:
	var connection_row = graph_node.get_node_or_null("BrickConnectionRow")
	if connection_row == null:
		return
	var slot_index = connection_row.get_index()
	if brick_type == "sensor":
		graph_node.set_slot(slot_index, false, 0, Color.WHITE, true, 0, panel._brick_sensor_color)
	elif brick_type == "controller":
		graph_node.set_slot(slot_index, true, 0, panel._brick_sensor_color, true, 0, panel._brick_actuator_color)
	else:
		graph_node.set_slot(slot_index, true, 0, panel._brick_actuator_color, false, 0, Color.WHITE)


func _font_with_graph_oversampling(source: Font) -> Font:
	if source == null:
		return null
	var copy := source.duplicate(true) as Font
	if copy == null:
		return source
	for property in copy.get_property_list():
		if property.get("name", "") == "oversampling":
			copy.set("oversampling", 3.0)
			break
	return copy


func apply_crisp_brick_fonts(graph_node: GraphNode) -> void:
	if panel._crisp_brick_font == null:
		panel._crisp_brick_font = _font_with_graph_oversampling(graph_node.get_theme_font("font"))
	if panel._crisp_brick_title_font == null:
		panel._crisp_brick_title_font = _font_with_graph_oversampling(graph_node.get_theme_font("title_font", "GraphNode"))
	if panel._crisp_brick_title_font != null:
		graph_node.add_theme_font_override("title_font", panel._crisp_brick_title_font)
	if panel._crisp_brick_font == null:
		return
	graph_node.add_theme_font_override("font", panel._crisp_brick_font)
	for child in graph_node.find_children("*", "Control", true, false):
		if child is Control:
			(child as Control).add_theme_font_override("font", panel._crisp_brick_font)


func add_brick_bottom_padding(graph_node: GraphNode) -> void:
	var spacer := Control.new()
	spacer.name = "BrickBottomPadding"
	spacer.custom_minimum_size = Vector2(0, 8)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graph_node.add_child(spacer)


func create_graph_node(brick_type: String, brick_class: String, position: Vector2) -> void:
	var brick_instance = create_brick_instance(brick_class)
	if not brick_instance:
		push_error("Logic Bricks: Failed to create brick instance for: " + brick_class)
		return

	if panel.current_node and brick_instance.has_method("apply_context_defaults"):
		brick_instance.call("apply_context_defaults", panel.current_node)
	if brick_type == "controller" and not panel._states_helper.view_state_id.is_empty():
		brick_instance.set_property("state_id", panel._states_helper.view_state_id)

	var graph_node = BrickGraphNode.new()
	graph_node.name = "brick_node_%d" % panel.next_node_id
	panel.next_node_id += 1
	graph_node.position_offset = position
	graph_node.title = brick_instance.get_brick_name()
	graph_node.set_meta("brick_data", {
		"brick_type": brick_type,
		"brick_class": brick_class,
		"brick_instance": brick_instance
	})

	apply_brick_visual_style(graph_node, brick_type)
	add_pack_badge(graph_node, str(brick_class))
	panel._create_brick_ui(graph_node, brick_instance)
	apply_brick_connection_ports(graph_node, brick_type)
	_add_controller_view_button(graph_node, brick_type, brick_instance)
	add_brick_bottom_padding(graph_node)
	apply_crisp_brick_fonts(graph_node)
	setup_graph_node_context_menu(graph_node)
	graph_node.dragged.connect(panel._on_brick_node_dragged.bind(graph_node))
	panel.graph_edit.add_child(graph_node)
	panel._save_graph_to_metadata("Add Logic Brick", false)


func create_graph_node_from_data(node_data: Dictionary) -> GraphNode:
	if node_data.get("is_reroute", false):
		var port_color = node_data.get("color", Color.WHITE)
		var reroute = panel._create_reroute_node(node_data["position"] + Vector2(4, 4), port_color, false)
		reroute.name = node_data["id"]
		reroute.position_offset = node_data["position"]
		return reroute

	var brick_type = node_data["brick_type"]
	var brick_class = node_data["brick_class"]
	# A brick from a pack that is missing or disabled: keep it as a placeholder
	# (same ports, wires and saved settings) instead of dropping it.
	if BrickRegistry.is_pack_class(str(brick_class)) and BrickRegistry.get_script_path(str(brick_class)).is_empty():
		return create_missing_pack_node(node_data)
	var brick_instance = create_brick_instance(brick_class)
	if not brick_instance:
		return null

	var instance_name = node_data.get("instance_name", "")
	if not instance_name.is_empty():
		brick_instance.set_instance_name(instance_name)
	brick_instance.debug_enabled = node_data.get("debug_enabled", false)
	brick_instance.debug_message = node_data.get("debug_message", "")
	var properties: Dictionary = node_data.get("properties", {})
	for prop_name in properties:
		brick_instance.set_property(prop_name, properties[prop_name])

	_sync_waypoint_nodes(brick_class, brick_instance)

	var graph_node = BrickGraphNode.new()
	graph_node.name = node_data["id"]
	graph_node.position_offset = node_data["position"]
	graph_node.title = brick_instance.get_brick_name()
	graph_node.set_meta("brick_data", {
		"brick_type": brick_type,
		"brick_class": brick_class,
		"brick_instance": brick_instance
	})

	apply_brick_visual_style(graph_node, brick_type)
	add_pack_badge(graph_node, str(brick_class))
	panel._create_brick_ui(graph_node, brick_instance)
	apply_brick_connection_ports(graph_node, brick_type)
	_add_controller_view_button(graph_node, brick_type, brick_instance)
	add_brick_bottom_padding(graph_node)
	apply_crisp_brick_fonts(graph_node)
	setup_graph_node_context_menu(graph_node)
	graph_node.dragged.connect(panel._on_brick_node_dragged.bind(graph_node))
	panel.graph_edit.add_child(graph_node)
	return graph_node


## Small label in a pack brick's title bar: the pack's tag (or name). Core
## bricks get none; menus look the same for both.
func add_pack_badge(graph_node: GraphNode, brick_class: String) -> void:
	if not BrickRegistry.is_pack_class(brick_class):
		return
	var info := BrickRegistry.get_brick_info(brick_class)
	if not info.has("pack_id"):
		return
	var pack_name := str(info.get("pack_name", ""))
	var author := str(info.get("pack_author", ""))
	_add_badge(graph_node, str(info.get("pack_tag", pack_name)), "From: %s%s" % [pack_name, (" by " + author) if not author.is_empty() else ""])


func _add_badge(graph_node: GraphNode, text: String, tooltip: String) -> void:
	if text.is_empty():
		return
	var badge := PanelContainer.new()
	badge.name = "PackBadge"
	badge.tooltip_text = tooltip
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.28)
	style.set_corner_radius_all(3)
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	badge.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", panel._brick_header_text_color)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	badge.add_child(label)
	graph_node.get_titlebar_hbox().add_child(badge)


## Greyed-out stand-in for a brick whose pack is not installed or not enabled.
## See core/missing_pack_brick.gd.
func create_missing_pack_node(node_data: Dictionary) -> GraphNode:
	var brick_type := str(node_data.get("brick_type", "actuator"))
	var placeholder = MissingPackBrick.new()
	placeholder.setup_missing(node_data)

	var graph_node = BrickGraphNode.new()
	graph_node.name = node_data["id"]
	graph_node.position_offset = node_data["position"]
	graph_node.title = placeholder.get_brick_name()
	graph_node.set_meta("brick_data", {
		"brick_type": brick_type,
		"brick_class": str(node_data.get("brick_class", "")),
		"brick_instance": placeholder,
		"missing_pack": true,
	})

	apply_brick_visual_style(graph_node, brick_type)
	_add_badge(graph_node, placeholder.pack_name(), "From: %s (not installed or not enabled)" % placeholder.pack_name())
	panel._create_brick_ui(graph_node, placeholder)
	apply_brick_connection_ports(graph_node, brick_type)
	_add_missing_pack_ui(graph_node, placeholder)
	add_brick_bottom_padding(graph_node)
	apply_crisp_brick_fonts(graph_node)
	setup_graph_node_context_menu(graph_node)
	graph_node.dragged.connect(panel._on_brick_node_dragged.bind(graph_node))
	# Greyed out. The name can't be edited: nothing about the brick changes
	# until its pack is back.
	graph_node.modulate = Color(1, 1, 1, 0.6)
	var name_edit := graph_node.find_child("InstanceNameEdit", true, false) as LineEdit
	if name_edit:
		name_edit.editable = false
	panel.graph_edit.add_child(graph_node)
	return graph_node


func _add_missing_pack_ui(graph_node: GraphNode, placeholder) -> void:
	var box := VBoxContainer.new()
	box.name = "MissingPackInfo"
	var label := Label.new()
	label.text = "From: %s" % placeholder.pack_name()
	label.tooltip_text = "Not installed or not enabled. Its settings are kept.\nChains that use this brick are skipped by Apply Code."
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(label)

	# Installed but disabled: offer to enable it right here. Otherwise link to it.
	var installed := _find_installed_pack(placeholder.pack_id())
	if not installed.is_empty():
		var enable_btn := Button.new()
		enable_btn.text = "Enable %s" % placeholder.pack_name()
		enable_btn.tooltip_text = "Turns on the %s plugin (Project Settings > Plugins)." % placeholder.pack_name()
		enable_btn.pressed.connect(_enable_pack.bind(str(installed.get("folder_name", ""))))
		box.add_child(enable_btn)
	elif not placeholder.pack_url().is_empty():
		var link := LinkButton.new()
		link.text = "Get %s" % placeholder.pack_name()
		link.tooltip_text = placeholder.pack_url()
		link.pressed.connect(func(): OS.shell_open(placeholder.pack_url()))
		box.add_child(link)
	graph_node.add_child(box)


func _find_installed_pack(pack_id: String) -> Dictionary:
	for pack in BrickRegistry.scan_installed_packs():
		if str(pack.get("id", "")) == pack_id:
			return pack
	return {}


func _enable_pack(folder_name: String) -> void:
	if folder_name.is_empty() or panel.editor_interface == null:
		return
	panel.editor_interface.set_plugin_enabled(folder_name, true)
	# The pack announces itself when its plugin starts; reload the graph so the
	# placeholders turn back into real bricks.
	await panel.get_tree().process_frame
	BrickRegistry.refresh()
	if panel.current_node:
		panel._clipboard_helper.reload_graph_deferred(panel.current_node)


func create_brick_instance(brick_class: String):
	var script_path: String = BrickRegistry.get_script_path(brick_class)
	if script_path.is_empty():
		push_error("Logic Bricks: No script registered for brick class: " + brick_class)
		return null
	var base_script = load("res://addons/logic_bricks/core/logic_brick.gd")
	if not base_script:
		push_error("Logic Bricks: could not load base class logic_brick.gd")
		return null
	var brick_script = load(script_path)
	if not brick_script:
		push_error("Logic Bricks: Failed to load script: " + script_path)
		return null
	if not brick_script.can_instantiate():
		push_error("Logic Bricks: Script cannot be instantiated (check for parse errors): " + script_path)
		return null
	return brick_script.new()


## One right-click menu shared by every brick. Each brick used to own its own
## PopupMenu (a Window plus ~10 internal nodes), which made loading a graph slow.
var _brick_context_menu: PopupMenu = null
var _brick_context_target: GraphNode = null


func _get_brick_context_menu() -> PopupMenu:
	if _brick_context_menu != null and is_instance_valid(_brick_context_menu):
		return _brick_context_menu
	_brick_context_menu = PopupMenu.new()
	_brick_context_menu.name = "BrickContextMenu"
	_brick_context_menu.id_pressed.connect(func(id: int):
		var target := _brick_context_target
		if target != null and is_instance_valid(target):
			panel._on_graph_node_context_menu(id, target)
	)
	panel.add_child(_brick_context_menu)
	return _brick_context_menu


func setup_graph_node_context_menu(graph_node: GraphNode) -> void:
	graph_node.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			graph_node.accept_event()
			_show_brick_context_menu(graph_node, graph_node.get_screen_position() + event.position)
	)


func _show_brick_context_menu(graph_node: GraphNode, screen_position: Vector2) -> void:
	var popup_menu := _get_brick_context_menu()
	_brick_context_target = graph_node
	popup_menu.clear()
	popup_menu.add_item("Duplicate", 0)
	popup_menu.add_item("View Documentation", 2)
	popup_menu.add_separator()
	popup_menu.add_item("Delete", 1)
	if not panel._get_selected_framed_bricks().is_empty():
		popup_menu.add_item("Remove From Frame", 3)
	panel._apply_popup_menu_size(popup_menu)
	popup_menu.reset_size()
	popup_menu.position = screen_position
	popup_menu.popup()


func on_graph_node_context_menu(id: int, graph_node: GraphNode) -> void:
	if id == 3:
		panel._on_main_menu_id_pressed(5)
		return
	if id == 2:
		if graph_node.has_meta("brick_data"):
			var brick_data: Dictionary = graph_node.get_meta("brick_data")
			DocumentationHelper.open_brick(str(brick_data.get("brick_class", "")), panel.current_brick_domain)
		return
	await panel._clipboard_helper.on_graph_node_context_menu(id, graph_node)


func _add_controller_view_button(graph_node: GraphNode, brick_type: String, brick_instance) -> void:
	if brick_type != "controller":
		return
	panel._update_controller_title(graph_node, brick_instance)
	var view_code_btn = Button.new()
	view_code_btn.text = "View Code"
	view_code_btn.tooltip_text = "Open the generated script and jump to this chain's code"
	view_code_btn.pressed.connect(panel._on_view_chain_code.bind(graph_node))
	graph_node.add_child(view_code_btn)


func _sync_waypoint_nodes(brick_class: String, brick_instance) -> void:
	if brick_class == "WaypointPathActuator" and panel.current_node is Node3D:
		var waypoint_3d = load("res://addons/logic_bricks/bricks/actuators/3d/waypoint_path_actuator.gd")
		if waypoint_3d:
			waypoint_3d.sync_waypoint_nodes(panel.current_node, brick_instance)
	elif brick_class == "WaypointPath2DActuator" and panel.current_node is Node2D:
		var waypoint_2d = load("res://addons/logic_bricks/bricks/actuators/2d/waypoint_path_2d_actuator.gd")
		if waypoint_2d:
			waypoint_2d.sync_waypoint_nodes(panel.current_node, brick_instance)
