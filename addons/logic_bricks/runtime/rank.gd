extends RefCounted

## LBRank: places in a group (1st, 2nd...), used by the Rank action and by
## Path Follow's rubber-banding.
##
## Rank by Checkpoint Progress (laps, then checkpoints, then distance to the
## next checkpoint) or by any number variable on the group's nodes (score,
## kills, coins), highest or lowest first.
##
## Generated scripts use this file as:
##     const LBRank = preload("res://addons/logic_bricks/runtime/rank.gd")
##     place = LBRank.place(self, "racers", "progress", "", true)
##     place_text = LBRank.ordinal(place)

const LBCheckpoints = preload("res://addons/logic_bricks/runtime/checkpoints.gd")


static func _score(member: Node, by: String, variable_name: String) -> float:
	if by == "progress":
		return LBCheckpoints.progress_score(member) if member is Node3D else 0.0
	var value = member.get(variable_name) if variable_name in member else null
	if value is int or value is float:
		return float(value)
	if value is String and str(value).is_valid_float():
		return float(value)
	return -INF


## The group's members in order, first place first. Ties keep the scene order.
static func order(node: Node, group: String, by: String = "progress", variable_name: String = "", highest_first: bool = true) -> Array:
	if node == null or not node.is_inside_tree() or group.is_empty():
		return []
	var scored: Array = []
	var members := node.get_tree().get_nodes_in_group(group)
	for i in members.size():
		var s := _score(members[i], by, variable_name)
		if not highest_first and s != -INF:
			s = -s
		scored.append([s, i, members[i]])
	scored.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	return scored.map(func(entry): return entry[2])


## This node's place in the group (1 = first), 0 when it isn't in the group.
static func place(node: Node, group: String, by: String = "progress", variable_name: String = "", highest_first: bool = true) -> int:
	return order(node, group, by, variable_name, highest_first).find(node) + 1


static func count(node: Node, group: String) -> int:
	return node.get_tree().get_nodes_in_group(group).size() if node and node.is_inside_tree() and not group.is_empty() else 0


## 1 -> "1st", 2 -> "2nd", 11 -> "11th", 23 -> "23rd".
static func ordinal(number) -> String:
	var n := int(number)
	var suffix := "th"
	if not (n % 100 in [11, 12, 13]):
		match n % 10:
			1:
				suffix = "st"
			2:
				suffix = "nd"
			3:
				suffix = "rd"
	return "%d%s" % [n, suffix]
