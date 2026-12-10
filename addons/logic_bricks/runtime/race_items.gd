extends RefCounted

## Item boxes and thrown items for kart racing, used by the Item Box and Spawn
## Item actions.
##
## Item Box: picks an item from a weighted table (different odds for racers in
## front, in the middle and at the back) and puts it in a one-slot inventory.
## Spawn Item: drops an item behind the kart or fires it forward or at the
## Lock-On target. When it hits a racer it sends that racer a signal (for
## example spin_out); the racer's Signal Receive -> Status Effect does the rest.
##
## Generated scripts use this file as:
##     const LBRaceItems = preload("res://addons/logic_bricks/runtime/race_items.gd")
##     LBRaceItems.item_box(self, inventory, table, "res://item_list.tres", 2.0)
##     LBRaceItems.spawn(self, "res://banana.tscn", {"mode": "drop_behind", ...})

const LBInventory = preload("res://addons/logic_bricks/runtime/inventory.gd")
const LBRace = preload("res://addons/logic_bricks/runtime/race.gd")
const LBSignals = preload("res://addons/logic_bricks/runtime/signals.gd")
const LBLockOn = preload("res://addons/logic_bricks/runtime/lock_on.gd")
const MOVER_SCRIPT := preload("res://addons/logic_bricks/runtime/race_item_mover.gd")


## "front", "middle" or "back" for this racer's place (no race: "middle").
static func band(node: Node) -> String:
	if LBRace.race(node).is_empty():
		return "middle"
	var total := LBRace.total(node)
	if total <= 1:
		return "front"
	var fraction := float(LBRace.place(node) - 1) / float(total - 1)
	if fraction < 0.34:
		return "front"
	if fraction < 0.67:
		return "middle"
	return "back"


## Pick an item name from the table rows {"item", "front", "middle", "back"}
## (weights; bigger = more likely). "" when every weight is 0.
static func pick(table: Array, which_band: String, rng: RandomNumberGenerator = null) -> String:
	var total := 0.0
	var weights: Array = []
	for row in table:
		if not row is Dictionary or str(row.get("item", "")).strip_edges().is_empty():
			weights.append(0.0)
			continue
		var w := maxf(0.0, str(row.get(which_band, "0")).to_float())
		weights.append(w)
		total += w
	if total <= 0.0:
		return ""
	var roll := (rng.randf() if rng else randf()) * total
	for i in table.size():
		roll -= float(weights[i])
		if roll < 0.0 and float(weights[i]) > 0.0:
			return str(table[i].get("item", "")).strip_edges()
	for i in range(table.size() - 1, -1, -1):
		if float(weights[i]) > 0.0:
			return str(table[i].get("item", "")).strip_edges()
	return ""


## Touching an item box: if the one-slot inventory is empty, fill it from the
## table and hide the box (it comes back after hide_seconds; 0 = it stays).
## Returns the item given, or "".
static func item_box(node: Node, inventory: Array, table: Array, list_path: String, hide_seconds: float, box: Node = null) -> String:
	if box == null:
		box = LBSignals.last_collided(node)
	if box is Node3D and not (box as Node3D).visible:
		return ""  # already taken; waiting to come back
	LBInventory.ensure_size(inventory, 1)
	if not LBInventory.is_slot_empty(inventory, 0):
		return ""
	var item := pick(table, band(node))
	if item.is_empty():
		return ""
	LBInventory.add(inventory, item, 1, 1, list_path)
	if box is Node3D and box != node and hide_seconds > 0.0:
		hide_box(box as Node3D, hide_seconds)
	return item


static func hide_box(box: Node3D, seconds: float) -> void:
	box.visible = false
	var old_mode := box.process_mode
	box.process_mode = Node.PROCESS_MODE_DISABLED  # no collisions while hidden
	box.get_tree().create_timer(seconds, false).timeout.connect(func():
		if is_instance_valid(box):
			box.process_mode = old_mode
			box.visible = true)


## Spawn an item scene. cfg: mode ("drop_behind", "fire_forward",
## "fire_at_lock_on_target"), speed, distance, lifetime, hit_group, hit_radius,
## hit_signal, bounces, forward_axis. Returns the new item.
static func spawn(node: Node3D, scene_path: String, cfg: Dictionary) -> Node3D:
	var scene = load(scene_path) if not scene_path.is_empty() and ResourceLoader.exists(scene_path) else null
	if not scene is PackedScene:
		push_warning("Spawn Item: '%s' is not a scene." % scene_path)
		return null
	var item = (scene as PackedScene).instantiate()
	if not item is Node3D:
		push_warning("Spawn Item: the scene's root must be a Node3D.")
		if item:
			item.free()
		return null
	var mode := str(cfg.get("mode", "drop_behind"))
	var forward := _forward_of(node, str(cfg.get("forward_axis", "-z")))
	var distance := float(cfg.get("distance", 2.0))
	var parent := node.get_tree().current_scene if node.get_tree().current_scene else node.get_parent()
	parent.add_child(item)
	var start := node.global_position + Vector3.UP * float(cfg.get("height", 0.5))
	var dir := forward
	var target: Node3D = null
	if mode == "drop_behind":
		start -= forward * distance
		dir = Vector3.ZERO
	else:
		start += forward * distance
		if mode == "fire_at_lock_on_target":
			target = LBLockOn.target(node)
	item.global_position = start
	if dir.length() > 0.001:
		item.look_at(start + dir, Vector3.UP)
	var mover = MOVER_SCRIPT.new()
	mover.name = "LBItemMover"
	mover.owner_racer = node
	mover.direction = dir
	mover.speed = float(cfg.get("speed", 30.0)) if dir.length() > 0.001 else 0.0
	mover.target = target
	mover.lifetime = float(cfg.get("lifetime", 10.0))
	mover.hit_group = str(cfg.get("hit_group", "racers"))
	mover.hit_radius = float(cfg.get("hit_radius", 1.2))
	mover.hit_signal = str(cfg.get("hit_signal", "spin_out"))
	mover.bounces = int(cfg.get("bounces", 0))
	mover.owner_grace = float(cfg.get("owner_grace", 0.5))
	item.add_child(mover)
	return item


static func _forward_of(node: Node3D, forward_axis: String) -> Vector3:
	var b := node.global_basis
	var dir := -b.z
	match forward_axis.to_lower().replace(" ", "_").split("_")[0].strip_edges():
		"+z":
			dir = b.z
		"+x":
			dir = b.x
		"-x":
			dir = -b.x
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
