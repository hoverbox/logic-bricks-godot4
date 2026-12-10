@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Stands in for a brick whose pack is not installed or not enabled.
##
## The graph shows it greyed out ("Missing: Grab") with its ports and wires, so
## nothing is rewired. Its saved data (class, name, properties, debug flags and
## the "pack" block) is kept exactly as loaded and written back on every save,
## so enabling or reinstalling the pack brings the real brick back with its
## settings. Apply Code skips any chain that contains one (see
## LogicBrickManager._split_missing_pack_chains()).
##
## Not in bricks/, so the registry never offers it in the Add menu.

const BrickRegistry = preload("res://addons/logic_bricks/core/brick_registry.gd")

## The saved class, e.g. "vr_bricks:GrabActuator".
var missing_class: String = ""
## {"id", "name", "url"}; filled from the class prefix when the save has none.
var pack_info: Dictionary = {}


## Builds the placeholder from a saved graph node entry or a chain brick entry.
func setup_missing(data: Dictionary) -> void:
	missing_class = str(data.get("brick_class", data.get("type", "")))
	match str(data.get("brick_type", data.get("brick_role", "actuator"))):
		"sensor": brick_type = BrickType.SENSOR
		"controller": brick_type = BrickType.CONTROLLER
		_: brick_type = BrickType.ACTUATOR
	var saved_pack = data.get("pack", {})
	pack_info = saved_pack.duplicate(true) if saved_pack is Dictionary else {}
	if str(pack_info.get("id", "")).is_empty():
		pack_info["id"] = missing_class.get_slice(":", 0)
	if str(pack_info.get("name", "")).is_empty():
		pack_info["name"] = str(pack_info["id"])
	if not pack_info.has("url"):
		pack_info["url"] = ""
	instance_name = str(data.get("instance_name", ""))
	debug_enabled = bool(data.get("debug_enabled", false))
	debug_message = str(data.get("debug_message", ""))
	var saved_props = data.get("properties", {})
	properties = saved_props.duplicate(true) if saved_props is Dictionary else {}
	brick_name = "Missing: " + display_name()


## "GrabActuator" -> "Grab".
func display_name() -> String:
	var local := missing_class.get_slice(":", missing_class.get_slice_count(":") - 1)
	return BrickRegistry._display_name_from_class(local)


func pack_name() -> String:
	return str(pack_info.get("name", pack_info.get("id", "")))


func pack_url() -> String:
	return str(pack_info.get("url", ""))


func pack_id() -> String:
	return str(pack_info.get("id", ""))


## Writes back what was loaded, under the original class.
func serialize() -> Dictionary:
	return {
		"type": missing_class,
		"instance_name": instance_name,
		"debug_enabled": debug_enabled,
		"debug_message": debug_message,
		"properties": properties.duplicate(true),
		"pack": pack_info.duplicate(true),
		"missing_pack": true,
	}


## Settings stay hidden (their editors live in the missing pack) but are kept.
func get_property_definitions() -> Array:
	return []


func get_tooltip_definitions() -> Dictionary:
	return {"_description": "This brick comes from %s, which is not installed or not enabled.\nIts settings are kept. Install or enable the pack and the brick comes back.\nChains that use it are skipped by Apply Code." % pack_name()}


func get_configuration_warnings(_node: Node = null) -> Array[String]:
	return ["Needs %s (not installed or not enabled). This chain is skipped." % pack_name()]


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	return {}
