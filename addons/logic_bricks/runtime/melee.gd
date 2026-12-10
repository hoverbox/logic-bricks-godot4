extends Node

## Melee Hitbox runtime used by the Melee Hitbox action: sword swings, punches,
## tail whips, a shield bash. Works with an Area3D or an Area2D.
##
## A swing turns the hitbox Area on for Active Time, shows an optional node
## (the sword mesh) while it is on, and sends Signal Name with Value to every
## thing it touches - each one only once per swing. The attacker (the node
## with the bricks) is the sender, so the receiver's Knockback "Signal Sender"
## pushes away from the attacker and Reply To Sender answers the attacker.
##
## Generated scripts use this file as:
##     const LBMelee = preload("res://addons/logic_bricks/runtime/melee.gd")
##     LBMelee.swing(self, "Sword", 0.2, "enemies", "hit", "1", "SwordMesh")

const LBSignals = preload("res://addons/logic_bricks/runtime/signals.gd")
const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")
const RUNNER_NAME := "LBMeleeHitbox"

var attacker: Node
var area: Node
var show_node: CanvasItem
var show_node_3d: Node3D
var hit_group := ""
var signal_name := "hit"
var value := ""
var time_left := 0.0
var _hit: Array = []


## Starts a swing. Does nothing while the same hitbox is still swinging.
## Returns true when a swing started.
static func swing(attacker_node: Node, area_name: String, active_time: float, group: String,
		signal_text: String, value_text: String, show_name: String = "") -> bool:
	var found := LBTargets.search(attacker_node, area_name)
	if not (found is Area3D or found is Area2D):
		push_warning("Melee Hitbox: could not find an Area3D or Area2D named '%s'." % area_name)
		return false
	var runner = found.get_node_or_null(RUNNER_NAME)
	if runner and runner.time_left > 0.0:
		return false
	if runner == null:
		runner = load("res://addons/logic_bricks/runtime/melee.gd").new()
		runner.name = RUNNER_NAME
		found.add_child(runner)
	runner.attacker = attacker_node
	runner.area = found
	runner.hit_group = group.strip_edges()
	runner.signal_name = signal_text
	runner.value = value_text
	runner.time_left = maxf(active_time, 0.02)
	runner._hit.clear()
	runner.show_node = null
	runner.show_node_3d = null
	if not show_name.strip_edges().is_empty():
		var shown := LBTargets.search(attacker_node, show_name)
		if shown is Node3D:
			runner.show_node_3d = shown
			shown.visible = true
		elif shown is CanvasItem:
			runner.show_node = shown
			shown.visible = true
		else:
			push_warning("Melee Hitbox: could not find a node named '%s' to show." % show_name)
	found.set_deferred("monitoring", true)
	runner.set_physics_process(true)
	return true


## True while this hitbox is swinging (for an Action Active style check).
static func is_swinging(attacker_node: Node, area_name: String) -> bool:
	var found := LBTargets.search(attacker_node, area_name)
	if found == null:
		return false
	var runner = found.get_node_or_null(RUNNER_NAME)
	return runner != null and runner.time_left > 0.0


func _ready() -> void:
	set_physics_process(time_left > 0.0)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(area) or time_left <= 0.0:
		_end()
		return
	if area.monitoring:
		_check_hits()
	time_left -= delta
	if time_left <= 0.0:
		_end()


func _check_hits() -> void:
	var touching: Array = []
	touching.append_array(area.get_overlapping_bodies())
	touching.append_array(area.get_overlapping_areas())
	for other in touching:
		var target := _target_for(other)
		if target == null or _hit.has(target):
			continue
		_hit.append(target)
		if not signal_name.is_empty():
			LBSignals.send(attacker if is_instance_valid(attacker) else area, signal_name, value, target)


## What a touched body/area counts as: never the attacker or its own parts;
## with a Hit Group, the touched node or its nearest parent in that group.
func _target_for(other: Node) -> Node:
	if not is_instance_valid(other):
		return null
	if is_instance_valid(attacker) and (other == attacker or attacker.is_ancestor_of(other) or other.is_ancestor_of(attacker)):
		return null
	if hit_group.is_empty():
		return other
	var scene := get_tree().current_scene
	var node := other
	while node:
		if node.is_in_group(hit_group):
			return node
		if node == scene:
			break
		node = node.get_parent()
	return null


func _end() -> void:
	time_left = 0.0
	set_physics_process(false)
	if is_instance_valid(area):
		area.set_deferred("monitoring", false)
	if is_instance_valid(show_node_3d):
		show_node_3d.visible = false
	if is_instance_valid(show_node):
		show_node.visible = false
