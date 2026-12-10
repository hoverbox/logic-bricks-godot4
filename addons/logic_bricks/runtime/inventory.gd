extends RefCounted

## Inventory helpers used by the Logic Bricks Inventory bricks.
##
## An inventory is a plain Array with one entry per slot:
##     {}                              an empty slot
##     {"item": "Coin", "count": 12}   a slot holding 12 coins
## Slots keep their place, so the player can drag items around and leave gaps.
##
## Item details (icon, how many fit in one slot, description) come from an
## LBItemList resource, e.g. res://item_list.tres.
##
## Generated scripts use this file as:
##     const LBInventory = preload("res://addons/logic_bricks/runtime/inventory.gd")
##     LBInventory.add(inventory, "Coin", 1, 20, "res://item_list.tres")

## Used when an item isn't in the item list.
const DEFAULT_MAX_STACK := 99

static var _lists: Dictionary = {}    # item list path -> LBItemList (or null if missing)
static var _warned: Dictionary = {}   # warnings already printed


# --- Item list ----------------------------------------------------------------

## The LBItemList at this path (loaded once), or null.
static func item_list(list_path: String) -> Resource:
	if list_path.is_empty():
		return null
	if not _lists.has(list_path):
		var list: Resource = null
		if ResourceLoader.exists(list_path):
			list = load(list_path)
		if list == null or not list.has_method("find"):
			list = null
			_warn_once("list:" + list_path, "Inventory: no item list at '%s'. Items will have no icons. Make one with Create New > Resource > LBItemList." % list_path)
		_lists[list_path] = list
	return _lists[list_path]


## The LBItem with this name in the list, or null.
static func find_item(list_path: String, item_name: String) -> Resource:
	var list := item_list(list_path)
	return list.find(item_name) if list != null else null


## How many of this item fit in one slot.
static func max_stack(list_path: String, item_name: String) -> int:
	var item := find_item(list_path, item_name)
	return maxi(1, int(item.max_stack)) if item != null else DEFAULT_MAX_STACK


# --- Reading ------------------------------------------------------------------

## True when the slot has nothing in it.
static func is_slot_empty(inv: Array, slot: int) -> bool:
	return slot < 0 or slot >= inv.size() or not (inv[slot] is Dictionary) or inv[slot].is_empty()


## The item name in a slot ("" if empty).
static func slot_item(inv: Array, slot: int) -> String:
	return "" if is_slot_empty(inv, slot) else str(inv[slot].get("item", ""))


## How many are in a slot (0 if empty).
static func slot_count(inv: Array, slot: int) -> int:
	return 0 if is_slot_empty(inv, slot) else int(inv[slot].get("count", 1))


## How many of an item the inventory holds in total.
static func count(inv: Array, item_name: String) -> int:
	var key := _key(item_name)
	var total := 0
	for i in inv.size():
		if not is_slot_empty(inv, i) and _key(inv[i].get("item", "")) == key:
			total += int(inv[i].get("count", 1))
	return total


## True when the inventory holds at least `amount` of the item.
static func has(inv: Array, item_name: String, amount: int = 1) -> bool:
	return count(inv, item_name) >= maxi(1, amount)


## True when every slot is used. An inventory that has never been filled
## (no slots yet) is not full.
static func is_full(inv: Array) -> bool:
	if inv.is_empty():
		return false
	for i in inv.size():
		if is_slot_empty(inv, i):
			return false
	return true


## True when no slot holds anything.
static func is_empty(inv: Array) -> bool:
	for i in inv.size():
		if not is_slot_empty(inv, i):
			return false
	return true


## True when `amount` more of the item would fit.
static func has_room(inv: Array, item_name: String, amount: int, slots: int, list_path: String) -> bool:
	var stack := max_stack(list_path, item_name)
	var key := _key(item_name)
	var room := 0
	for i in maxi(inv.size(), slots):
		if is_slot_empty(inv, i):
			room += stack
		elif _key(inv[i].get("item", "")) == key:
			room += maxi(0, stack - int(inv[i].get("count", 1)))
		if room >= amount:
			return true
	return room >= amount


# --- Changing -----------------------------------------------------------------

## Makes sure the inventory has at least `slots` slots, and tidies entries
## (numbers loaded from a save file come back as decimals).
static func ensure_size(inv: Array, slots: int) -> void:
	while inv.size() < slots:
		inv.append({})
	for i in inv.size():
		var entry = inv[i]
		if not (entry is Dictionary):
			inv[i] = {}
		elif not entry.is_empty():
			var n := int(entry.get("count", 1))
			if n <= 0 or str(entry.get("item", "")).is_empty():
				inv[i] = {}
			elif typeof(entry.get("count")) != TYPE_INT:
				entry["count"] = n


## Adds items: first onto stacks of the same item, then into empty slots.
## Returns how many did NOT fit (0 = all added).
static func add(inv: Array, item_name: String, amount: int, slots: int, list_path: String) -> int:
	ensure_size(inv, slots)
	var left := maxi(0, amount)
	if left == 0 or item_name.strip_edges().is_empty():
		return 0
	var item := find_item(list_path, item_name)
	var name: String = str(item.name).strip_edges() if item != null else item_name.strip_edges()
	if item == null and item_list(list_path) != null:
		_warn_once("item:" + _key(item_name), "Inventory: '%s' isn't in the item list %s." % [item_name, list_path])
	var stack := max_stack(list_path, name)
	var key := _key(name)
	for i in inv.size():
		if left == 0:
			break
		if not is_slot_empty(inv, i) and _key(inv[i].get("item", "")) == key:
			var put := mini(left, stack - int(inv[i].get("count", 1)))
			if put > 0:
				inv[i]["count"] = int(inv[i].get("count", 1)) + put
				left -= put
	for i in inv.size():
		if left == 0:
			break
		if is_slot_empty(inv, i):
			var put := mini(left, stack)
			inv[i] = {"item": name, "count": put}
			left -= put
	return left


## Removes up to `amount` of an item (from the last slots first).
## Returns how many were removed.
static func remove(inv: Array, item_name: String, amount: int) -> int:
	ensure_size(inv, 0)
	var key := _key(item_name)
	var left := maxi(0, amount)
	for i in range(inv.size() - 1, -1, -1):
		if left == 0:
			break
		if not is_slot_empty(inv, i) and _key(inv[i].get("item", "")) == key:
			var take := mini(left, int(inv[i].get("count", 1)))
			_take(inv, i, take)
			left -= take
	return amount - left


## Removes up to `amount` from one slot. Returns the item name that was in it.
static func remove_from_slot(inv: Array, slot: int, amount: int) -> String:
	ensure_size(inv, 0)
	if is_slot_empty(inv, slot):
		return ""
	var name := slot_item(inv, slot)
	_take(inv, slot, mini(maxi(0, amount), slot_count(inv, slot)))
	return name


## Picks an item from a weighted table and adds it (loot chests, enemy drops,
## item boxes). Rows: {"item", "weight", "min", "max"}; a row only counts when
## odds_value is between min and max (blank = no limit), so the odds can depend
## on a level, a luck stat or a race place. only_if_empty: give nothing while the
## inventory holds anything. Returns the item given, or "".
static func give_random(inv: Array, rows: Array, odds_value: float, slots: int, list_path: String, only_if_empty: bool = false, rng: RandomNumberGenerator = null) -> String:
	ensure_size(inv, slots)
	if only_if_empty and not is_empty(inv):
		return ""
	var picks: Array = []
	var total := 0.0
	for row in rows:
		if not row is Dictionary or str(row.get("item", "")).strip_edges().is_empty():
			continue
		var low := str(row.get("min", "")).strip_edges()
		var high := str(row.get("max", "")).strip_edges()
		if low.is_valid_float() and odds_value < low.to_float():
			continue
		if high.is_valid_float() and odds_value > high.to_float():
			continue
		var weight := maxf(0.0, str(row.get("weight", "1")).to_float())
		if weight <= 0.0:
			continue
		picks.append([weight, str(row.get("item", "")).strip_edges()])
		total += weight
	if total <= 0.0:
		return ""
	var roll := (rng.randf() if rng else randf()) * total
	var chosen: String = picks[picks.size() - 1][1]
	for pick in picks:
		roll -= float(pick[0])
		if roll < 0.0:
			chosen = pick[1]
			break
	if not has_room(inv, chosen, 1, slots, list_path):
		return ""
	add(inv, chosen, 1, slots, list_path)
	return chosen


## Empties every slot (the inventory keeps its size).
static func clear(inv: Array) -> void:
	for i in inv.size():
		inv[i] = {}


## Moves a slot onto another slot, in the same inventory or another one
## (a chest and the player, for example). The same item stacks together;
## different items swap places.
static func move(from_inv: Array, from_slot: int, to_inv: Array, to_slot: int, list_path: String) -> void:
	ensure_size(to_inv, to_slot + 1)
	if is_slot_empty(from_inv, from_slot) or (is_same(from_inv, to_inv) and from_slot == to_slot):
		return
	var moving: Dictionary = from_inv[from_slot]
	var target: Dictionary = to_inv[to_slot] if to_inv[to_slot] is Dictionary else {}
	if not target.is_empty() and _key(target.get("item", "")) == _key(moving.get("item", "")):
		var stack := max_stack(list_path, str(moving.get("item", "")))
		var put := mini(int(moving.get("count", 1)), stack - int(target.get("count", 1)))
		if put > 0:
			target["count"] = int(target.get("count", 1)) + put
			_take(from_inv, from_slot, put)
		return  # a full stack of the same item: nothing to do
	from_inv[from_slot] = target
	to_inv[to_slot] = moving


# --- Showing an inventory in a grid ---------------------------------------------

## Keeps a grid (UI Builder's Inventory Grid, or any container of slot buttons)
## showing the inventory, and lets the player drag items between slots.
## Safe to call every frame: the slots are only redrawn when something changed.
static func show_in_grid(grid: Control, inv: Array, list_path: String) -> void:
	if grid == null or not is_instance_valid(grid):
		return
	var slots := slot_nodes(grid)
	ensure_size(inv, slots.size())
	var same_inventory: bool = grid.has_meta("_lb_inventory") and is_same(grid.get_meta("_lb_inventory"), inv)
	grid.set_meta("_lb_inventory", inv)
	grid.set_meta("_lb_item_list", list_path)
	if not grid.has_meta("_lb_linked"):
		grid.set_meta("_lb_linked", true)
		for i in slots.size():
			_link_slot(grid, slots[i], i)
	var hash_now := inv.hash()
	if not same_inventory or grid.get_meta("_lb_hash", 0) != hash_now:
		grid.set_meta("_lb_hash", hash_now)
		draw_grid(grid, inv, list_path)


## Redraws every slot: icon, count and tooltip.
static func draw_grid(grid: Control, inv: Array, list_path: String) -> void:
	var slots := slot_nodes(grid)
	for i in slots.size():
		var slot: Control = slots[i]
		var name := slot_item(inv, i)
		var amount := slot_count(inv, i)
		var item := find_item(list_path, name) if not name.is_empty() else null
		var icon: Texture2D = item.icon if item != null else null
		_set_icon(slot, icon)
		_set_count(slot, amount)
		if slot is Button:
			# No picture yet? Show the item's name so the slot isn't blank.
			(slot as Button).text = name if icon == null else ""
			(slot as Button).clip_text = true
		var tip := ""
		if not name.is_empty():
			tip = item.name if item != null else name
			if amount > 1:
				tip += " x%d" % amount
			if item != null and not item.description.is_empty():
				tip += "\n" + item.description
		slot.tooltip_text = tip


## The slots of a grid: its child Controls, in order.
static func slot_nodes(grid: Node) -> Array[Control]:
	var result: Array[Control] = []
	if grid == null:
		return result
	for child in grid.get_children():
		if child is Control:
			result.append(child)
	return result


## The slot the player clicked last (-1 if none yet).
static func clicked_slot(grid: Node) -> int:
	return int(grid.get_meta("_lb_clicked_slot", -1)) if grid != null else -1


## Goes up by one on every click, so each brick can tell a new click apart.
static func click_number(grid: Node) -> int:
	return int(grid.get_meta("_lb_click_number", 0)) if grid != null else 0


## The slot that was clicked for a given click number (-1 if it is too old or
## never happened). Lets a brick see every click since it last looked, even when
## several clicks arrive before the brick is evaluated.
static func clicked_slot_for(grid: Node, number: int) -> int:
	if grid == null:
		return -1
	var history: Array = grid.get_meta("_lb_click_history", [])
	var first_number := click_number(grid) - history.size() + 1
	var i := number - first_number
	if i < 0 or i >= history.size():
		return -1
	return int(history[i])


# --- Internal ----------------------------------------------------------------

static func _key(item_name) -> String:
	return str(item_name).strip_edges().to_lower()


static func _take(inv: Array, slot: int, amount: int) -> void:
	var n := slot_count(inv, slot) - amount
	if n <= 0:
		inv[slot] = {}
	else:
		inv[slot]["count"] = n


static func _warn_once(key: String, message: String) -> void:
	if not _warned.has(key):
		_warned[key] = true
		push_warning(message)


static func _set_icon(slot: Control, icon: Texture2D) -> void:
	var holder := slot.get_node_or_null("Icon")
	if holder is TextureRect:
		holder.texture = icon
	elif slot is TextureRect:
		(slot as TextureRect).texture = icon
	elif slot is Button:
		(slot as Button).icon = icon
		(slot as Button).expand_icon = true
		(slot as Button).icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func _set_count(slot: Control, amount: int) -> void:
	var label := slot.get_node_or_null("Count")
	if label is Label:
		label.text = str(amount) if amount > 1 else ""


static func _link_slot(grid: Control, slot: Control, index: int) -> void:
	slot.mouse_filter = Control.MOUSE_FILTER_STOP  # needed for dragging and tooltips
	slot.set_drag_forwarding(
		func(_at: Vector2) -> Variant: return _drag_start(grid, slot, index),
		func(_at: Vector2, data: Variant) -> bool: return _can_drop(data),
		func(_at: Vector2, data: Variant) -> void: _drop(grid, slot, index, data))
	if slot is BaseButton:
		(slot as BaseButton).pressed.connect(func() -> void: _clicked(grid, index))
	else:
		slot.gui_input.connect(func(event: InputEvent) -> void:
			var mb := event as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_clicked(grid, index))


const _CLICK_HISTORY_SIZE := 16

static func _clicked(grid: Control, index: int) -> void:
	grid.set_meta("_lb_clicked_slot", index)
	var history: Array = grid.get_meta("_lb_click_history", []).duplicate()
	history.append(index)
	while history.size() > _CLICK_HISTORY_SIZE:
		history.pop_front()
	grid.set_meta("_lb_click_history", history)
	grid.set_meta("_lb_click_number", click_number(grid) + 1)


static func _drag_start(grid: Control, slot: Control, index: int) -> Variant:
	var inv = grid.get_meta("_lb_inventory", null)
	if not (inv is Array) or is_slot_empty(inv, index):
		return null
	var list_path := str(grid.get_meta("_lb_item_list", ""))
	var name := slot_item(inv, index)
	var item := find_item(list_path, name)
	# The picture that follows the mouse, centered on it.
	var preview := Control.new()
	var size := slot.size * 0.8
	if item != null and item.icon != null:
		var pic := TextureRect.new()
		pic.texture = item.icon
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size = size
		pic.position = -size / 2.0
		pic.modulate.a = 0.85
		preview.add_child(pic)
	else:
		var text := Label.new()
		text.text = name
		text.position = -size / 2.0
		preview.add_child(text)
	slot.set_drag_preview(preview)
	return {"lb_inventory_grid": grid, "slot": index}


static func _can_drop(data: Variant) -> bool:
	return data is Dictionary and data.has("lb_inventory_grid") and is_instance_valid(data["lb_inventory_grid"])


static func _drop(grid: Control, slot: Control, index: int, data: Variant) -> void:
	var from_grid: Control = data["lb_inventory_grid"]
	var from_slot := int(data["slot"])
	var from_inv = from_grid.get_meta("_lb_inventory", null)
	var to_inv = grid.get_meta("_lb_inventory", null)
	if not (from_inv is Array) or not (to_inv is Array):
		return
	move(from_inv, from_slot, to_inv, index, str(grid.get_meta("_lb_item_list", "")))
	# The selection follows the item that was moved.
	var from_slots := slot_nodes(from_grid)
	if from_grid == grid and from_slot < from_slots.size() and from_slots[from_slot] is BaseButton \
			and (from_slots[from_slot] as BaseButton).button_pressed and slot is BaseButton and (slot as BaseButton).toggle_mode:
		(slot as BaseButton).button_pressed = true
		grid.set_meta("_lb_clicked_slot", index)
	draw_grid(grid, to_inv, str(grid.get_meta("_lb_item_list", "")))
	grid.set_meta("_lb_hash", (to_inv as Array).hash())
	if from_grid != grid:
		draw_grid(from_grid, from_inv, str(from_grid.get_meta("_lb_item_list", "")))
		from_grid.set_meta("_lb_hash", (from_inv as Array).hash())
