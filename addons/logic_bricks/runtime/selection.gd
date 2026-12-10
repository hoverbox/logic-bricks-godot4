extends RefCounted

## RTS selection helpers used by:
##   Select action ....... click / drag-box selection, select all, clear, select self
##   Mouse action ........ Move To Mouse Click > Selected Units Only (group orders;
##                         the formation is worked out in point_click.gd)
##
## The selection is a plain group (default "selected"), so every brick that
## works with groups also works with the selection: the Group trigger (is this
## unit selected? how many are selected?), Signal Send > Group, and the Group
## action.
##
## Generated scripts use this file as:
##     const LBSelection = preload("res://addons/logic_bricks/runtime/selection.gd")
##     LBSelection.update_click_box(self, options)   # every frame (Click And Box)
##     LBSelection.select(self, "selected", false)

const LBPointClick = preload("res://addons/logic_bricks/runtime/point_click.gd")

## How far (in pixels) the mouse must move with the button down before a click
## becomes a drag box.
const DRAG_PIXELS := 6.0
const STATE_META := "_lb_selection_state"
const BOX_META := "_lb_selection_box"


# ------------------------------------------------------------ simple edits ---

## Select node. keep_others = false clears the rest of the selection first.
static func select(node: Node, group: String, keep_others: bool = true) -> void:
	if node == null or group.is_empty() or not node.is_inside_tree():
		return
	if not keep_others:
		clear(node.get_tree(), group, node)
	node.add_to_group(group)


static func deselect(node: Node, group: String) -> void:
	if node != null and not group.is_empty() and node.is_in_group(group):
		node.remove_from_group(group)


static func toggle(node: Node, group: String) -> void:
	if node == null or group.is_empty():
		return
	if node.is_in_group(group):
		node.remove_from_group(group)
	elif node.is_inside_tree():
		node.add_to_group(group)


## Empty the selection. keep = one node to leave selected (or null).
static func clear(tree: SceneTree, group: String, keep: Node = null) -> void:
	if tree == null or group.is_empty():
		return
	for member in tree.get_nodes_in_group(group):
		if member != keep:
			member.remove_from_group(group)


## Select every node in the selectable group. on_screen_only = only the ones
## the camera can see right now. keep_others = false clears the selection first.
static func select_all(viewport: Viewport, selectable: String, group: String, on_screen_only: bool, keep_others: bool) -> void:
	if viewport == null or selectable.is_empty() or group.is_empty():
		return
	var tree := viewport.get_tree()
	if not keep_others:
		clear(tree, group)
	var screen := viewport.get_visible_rect()
	for unit in tree.get_nodes_in_group(selectable):
		if not _is_pickable(unit):
			continue
		if on_screen_only:
			var at = screen_position(viewport, unit)
			if at == null or not screen.has_point(at):
				continue
		unit.add_to_group(group)


# ------------------------------------------------------- click and box ---

## Every frame while the chain is active: a click selects the unit under the
## mouse (or empties the selection when it hits nothing selectable), a drag
## draws a box and selects every unit inside it. Holding Shift adds to the
## selection instead (a Shift-click on a selected unit deselects it).
##
## Safe to put on many nodes: only the first call each frame does the work.
static func update_click_box(owner: Node, opts: Dictionary) -> void:
	if owner == null or not owner.is_inside_tree():
		return
	var viewport := owner.get_viewport()
	var group := str(opts.get("group", "selected"))
	var st := _state(viewport, group)
	var tick := "%d/%d" % [Engine.get_process_frames(), Engine.get_physics_frames()]
	if st.tick == tick:
		return  # another Select action already handled this frame
	st.tick = tick

	var button: int = int(opts.get("button", MOUSE_BUTTON_LEFT))
	var down := Input.is_mouse_button_pressed(button)
	var mouse := viewport.get_mouse_position()

	if down and not st.down:
		st.ignored = bool(opts.get("ignore_ui", true)) and LBPointClick.mouse_over_ui(viewport)
		st.start = mouse
		st.dragging = false
	elif down and st.down and not st.ignored:
		if not st.dragging and mouse.distance_to(st.start) > DRAG_PIXELS and bool(opts.get("box", true)):
			st.dragging = true
		if st.dragging:
			_show_box(viewport, Rect2(st.start, mouse - st.start).abs(), opts.get("box_color", Color(0.3, 1.0, 0.4)))
	elif not down and st.down and not st.ignored:
		var additive := Input.is_key_pressed(KEY_SHIFT) and bool(opts.get("shift_adds", true))
		if st.dragging:
			_box_select(viewport, Rect2(st.start, mouse - st.start).abs(), opts, additive)
		else:
			_click_select(viewport, opts, additive)
		st.dragging = false

	if not down or st.ignored:
		_hide_box(viewport)
	st.down = down


static func _click_select(viewport: Viewport, opts: Dictionary, additive: bool) -> void:
	var group := str(opts.get("group", "selected"))
	var selectable := str(opts.get("selectable", "units"))
	var unit := unit_under_mouse(viewport, selectable, bool(opts.get("is_2d", false)))
	var tree := viewport.get_tree()
	if unit == null:
		if not additive:
			clear(tree, group)
		return
	if additive:
		toggle(unit, group)
	else:
		clear(tree, group, unit)
		unit.add_to_group(group)


static func _box_select(viewport: Viewport, rect: Rect2, opts: Dictionary, additive: bool) -> void:
	var group := str(opts.get("group", "selected"))
	var selectable := str(opts.get("selectable", "units"))
	var tree := viewport.get_tree()
	if not additive:
		clear(tree, group)
	for unit in tree.get_nodes_in_group(selectable):
		if not _is_pickable(unit):
			continue
		var at = screen_position(viewport, unit)
		if at != null and rect.has_point(at):
			unit.add_to_group(group)


## The selectable unit under the mouse: the clicked collider, or the first of
## its parents that is in the selectable group. null when there is none.
static func unit_under_mouse(viewport: Viewport, selectable: String, is_2d: bool) -> Node:
	if viewport == null:
		return null
	if is_2d:
		var world := viewport.find_world_2d()
		if world == null:
			return null
		var query := PhysicsPointQueryParameters2D.new()
		query.position = viewport.get_canvas_transform().affine_inverse() * viewport.get_mouse_position()
		query.collide_with_areas = true
		query.collide_with_bodies = true
		for hit in world.direct_space_state.intersect_point(query, 32):
			var found := selectable_owner(hit.get("collider") as Node, selectable)
			if found:
				return found
		return null
	var picked := LBPointClick.pick_3d(viewport, viewport.find_world_3d())
	if picked.is_empty():
		return null
	return selectable_owner(picked.get("collider") as Node, selectable)


## node, or the first of its parents, that is in the selectable group.
static func selectable_owner(node: Node, selectable: String) -> Node:
	while node != null:
		if node.is_in_group(selectable):
			return node if _is_pickable(node) else null
		node = node.get_parent()
	return null


## Where a unit is on screen (viewport pixels), or null when it is behind the
## camera / not a 2D or 3D node.
static func screen_position(viewport: Viewport, unit: Node):
	if unit is Node3D:
		var camera := viewport.get_camera_3d()
		if camera == null or camera.is_position_behind(unit.global_position):
			return null
		return camera.unproject_position(unit.global_position)
	if unit is Node2D:
		return unit.get_global_transform_with_canvas().origin
	return null


static func _is_pickable(unit) -> bool:
	if not is_instance_valid(unit) or not unit.is_inside_tree():
		return false
	if (unit is Node3D or unit is CanvasItem) and not unit.is_visible_in_tree():
		return false
	return true


static func _state(viewport: Viewport, group: String) -> Dictionary:
	var all: Dictionary = viewport.get_meta(STATE_META, {})
	if not all.has(group):
		all[group] = {"down": false, "start": Vector2.ZERO, "dragging": false, "ignored": false, "tick": ""}
		viewport.set_meta(STATE_META, all)
	return all[group]


# ---------------------------------------------------------------- the box ---

static func _show_box(viewport: Viewport, rect: Rect2, color) -> void:
	if typeof(color) != TYPE_COLOR:
		color = Color(0.3, 1.0, 0.4)
	var box := _box(viewport)
	if box == null:
		return
	var style := box.get_theme_stylebox("panel") as StyleBoxFlat
	if style:
		style.bg_color = Color(color.r, color.g, color.b, 0.15)
		style.border_color = Color(color.r, color.g, color.b, 0.9)
	box.position = rect.position
	box.size = rect.size
	box.visible = true


static func _hide_box(viewport: Viewport) -> void:
	var ref = viewport.get_meta(BOX_META) if viewport.has_meta(BOX_META) else null
	var box = ref.get_ref() if ref is WeakRef else null
	if box is Control:
		box.visible = false


static func _box(viewport: Viewport) -> Panel:
	var ref = viewport.get_meta(BOX_META) if viewport.has_meta(BOX_META) else null
	var box = ref.get_ref() if ref is WeakRef else null
	if box is Panel and is_instance_valid(box):
		return box
	var layer := CanvasLayer.new()
	layer.name = "LBSelectionBox"
	layer.layer = 100
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE  # never steals clicks or counts as UI
	panel.visible = false
	var style := StyleBoxFlat.new()
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	viewport.add_child.call_deferred(layer)
	viewport.set_meta(BOX_META, weakref(panel))
	return panel
