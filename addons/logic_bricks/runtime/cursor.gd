extends Node

## Custom mouse cursors for the Cursor action.
##
## Several things can want a cursor at once (a default arrow, a hand while
## hovering a hotspot, the item the player is holding). Each one asks this
## node, and once per frame it shows the winner:
##   held item  >  "While Active" (hover)  >  default  >  the normal OS arrow
##
## One LBCursor node is added to the scene tree's root the first time it is
## needed; it stays for the whole game (cursors survive scene changes).
##
## Generated scripts use this file as:
##     const LBCursor = preload("res://addons/logic_bricks/runtime/cursor.gd")
##     LBCursor.set_default(get_tree(), "res://ui/arrow.png", Vector2(0, 0), 32, "arrow")
##     LBCursor.show_while_active(get_tree(), "hover_0", "res://ui/hand.png", Vector2(8, 0), 32, "pointing_hand")
##     LBCursor.hold_item(get_tree(), "Key", "res://item_list.tres", 48)

const NODE_NAME := "LBCursor"
## A "While Active" request lasts this long after the chain last ran, so a
## chain that runs on physics ticks doesn't flicker.
const ACTIVE_MSEC := 100
const MAX_SIZE := 256  # Godot refuses custom cursors larger than this

const SHAPES := {
	"arrow": Input.CURSOR_ARROW, "pointing_hand": Input.CURSOR_POINTING_HAND,
	"cross": Input.CURSOR_CROSS, "move": Input.CURSOR_MOVE, "help": Input.CURSOR_HELP,
	"forbidden": Input.CURSOR_FORBIDDEN, "drag": Input.CURSOR_DRAG, "can_drop": Input.CURSOR_CAN_DROP,
	"ibeam": Input.CURSOR_IBEAM, "wait": Input.CURSOR_WAIT, "busy": Input.CURSOR_BUSY,
}

var default_look: Dictionary = {}     # {} = OS arrow
var held_look: Dictionary = {}        # {} = nothing held
var held_item: String = ""
var active_looks: Dictionary = {}     # key -> {look, msec}
var _shown_key: String = "<none>"
var _textures: Dictionary = {}        # cache: "path|size" -> Texture2D


static func get_manager(tree: SceneTree) -> Node:
	if tree == null:
		return null
	var found := tree.root.get_node_or_null(NODE_NAME)
	if found == null:
		found = new()
		found.name = NODE_NAME
		found.process_mode = Node.PROCESS_MODE_ALWAYS
		found.process_priority = 1000  # after every Logic Bricks script
		tree.root.add_child.call_deferred(found)
		# Usable right away (before the deferred add): keep it in a meta.
		tree.root.set_meta("_lb_cursor_pending", found)
	return found


static func _manager(tree: SceneTree) -> Node:
	if tree == null:
		return null
	var found := tree.root.get_node_or_null(NODE_NAME)
	if found:
		return found
	if tree.root.has_meta("_lb_cursor_pending"):
		var pending = tree.root.get_meta("_lb_cursor_pending")
		if is_instance_valid(pending):
			return pending
	return get_manager(tree)


## A look: an image (optional) or a built-in cursor shape.
static func make_look(image_path: String, hotspot: Vector2, size: int, shape: String) -> Dictionary:
	return {"image": image_path.strip_edges(), "hotspot": hotspot, "size": clampi(size, 0, MAX_SIZE), "shape": shape.to_lower().replace(" ", "_")}


static func set_default(tree: SceneTree, image_path: String, hotspot: Vector2, size: int, shape: String) -> void:
	var m := _manager(tree)
	if m:
		m.default_look = make_look(image_path, hotspot, size, shape)


static func show_while_active(tree: SceneTree, key: String, image_path: String, hotspot: Vector2, size: int, shape: String) -> void:
	var m := _manager(tree)
	if m:
		m.active_looks[key] = {"look": make_look(image_path, hotspot, size, shape), "msec": Time.get_ticks_msec()}


## Show an item's icon (from the item list) as the cursor until cleared.
## An empty item name clears it.
static func hold_item(tree: SceneTree, item_name: String, list_path: String, size: int) -> void:
	var m := _manager(tree)
	if m == null:
		return
	item_name = item_name.strip_edges()
	if item_name.is_empty():
		clear_held(tree)
		return
	if item_name == m.held_item and not m.held_look.is_empty():
		return  # already showing it (this runs every frame under Always)
	var icon_path := ""
	var LBInventory = load("res://addons/logic_bricks/runtime/inventory.gd")
	var item: Resource = LBInventory.find_item(list_path, item_name)
	if item and item.get("icon") is Texture2D:
		icon_path = (item.get("icon") as Texture2D).resource_path
		if icon_path.is_empty():
			# An icon embedded in the item list: keep the texture itself.
			m._textures["item:%s|%d" % [item_name, size]] = _scaled(item.get("icon"), size)
			icon_path = "item:%s" % item_name
	elif not item:
		push_warning("Cursor: no item called \"%s\" in %s." % [item_name, list_path])
	m.held_item = item_name
	var cursor_size := clampi(size, 1, MAX_SIZE)
	m.held_look = make_look(icon_path, Vector2(cursor_size, cursor_size) * 0.5, cursor_size, "arrow")


static func clear_held(tree: SceneTree) -> void:
	var m := _manager(tree)
	if m:
		m.held_look = {}
		m.held_item = ""


static func held(tree: SceneTree) -> String:
	var m := _manager(tree)
	return m.held_item if m else ""


static func reset(tree: SceneTree) -> void:
	var m := _manager(tree)
	if m:
		m.default_look = {}
		m.held_look = {}
		m.held_item = ""
		m.active_looks.clear()


## The look that wins right now (for tests and the debugger).
func current_look() -> Dictionary:
	if not held_look.is_empty():
		return held_look
	var now := Time.get_ticks_msec()
	var newest := {}
	var newest_msec := -1
	for key in active_looks.keys():
		var entry: Dictionary = active_looks[key]
		if now - int(entry.msec) > ACTIVE_MSEC:
			active_looks.erase(key)
		elif int(entry.msec) > newest_msec:
			newest_msec = int(entry.msec)
			newest = entry.look
	if not newest.is_empty():
		return newest
	return default_look


func _process(_delta: float) -> void:
	var look := current_look()
	var key := str(look)
	if key == _shown_key:
		return
	_shown_key = key
	_apply(look)


func _apply(look: Dictionary) -> void:
	# Clear any image first, then show the new one.
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	if look.is_empty():
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		return
	var shape: int = SHAPES.get(str(look.get("shape", "arrow")), Input.CURSOR_ARROW)
	var texture := _texture(str(look.get("image", "")), int(look.get("size", 0)))
	if texture:
		# Hotspot = the pixel that clicks, counted on the cursor as shown (after Size).
		var hotspot: Vector2 = look.get("hotspot", Vector2.ZERO)
		hotspot = hotspot.clamp(Vector2.ZERO, Vector2(texture.get_width() - 1, texture.get_height() - 1))
		Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, hotspot)
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	else:
		Input.set_default_cursor_shape(shape)


func _texture(path: String, size: int) -> Texture2D:
	if path.is_empty():
		return null
	var cache_key := "%s|%d" % [path, size]
	if _textures.has(cache_key):
		return _textures[cache_key]
	if path.begins_with("item:"):
		return null
	if not ResourceLoader.exists(path):
		push_warning("Cursor: image not found: %s" % path)
		_textures[cache_key] = null
		return null
	var source = load(path)
	var texture: Texture2D = _scaled(source, size) if source is Texture2D else null
	_textures[cache_key] = texture
	return texture


## A copy of the texture no bigger than size x size (keeps its shape). size 0 =
## as it is (but never over 256, which Godot won't show).
static func _scaled(source: Texture2D, size: int) -> Texture2D:
	if source == null:
		return null
	var image := source.get_image()
	if image == null:
		return source
	if image.is_compressed():
		image.decompress()
	var limit := MAX_SIZE if size <= 0 else mini(size, MAX_SIZE)
	var longest := maxi(image.get_width(), image.get_height())
	if longest > limit:
		var factor := float(limit) / float(longest)
		image.resize(maxi(1, roundi(image.get_width() * factor)), maxi(1, roundi(image.get_height() * factor)), Image.INTERPOLATE_LANCZOS)
	elif size <= 0:
		return source
	return ImageTexture.create_from_image(image)
