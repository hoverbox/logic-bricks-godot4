@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Preload Actuator - Preload resources into memory to prevent runtime hitching.
##
## Triggers background (threaded) or immediate loading of materials, scenes, textures,
## audio streams, meshes, and any other Godot resource. Once loaded, resources are
## held in a cache on the host node so the engine does not unload them between frames.
##
## Use this before a loading screen ends, before spawning a boss, or anywhere a
## sudden resource load would cause a visible stutter.


const SIGNALS_CONST := "const LBSignals = preload(\"res://addons/logic_bricks/runtime/signals.gd\")"

## Polls background loads every frame, moves finished resources into the node's
## cache (so they stay resident), and optionally messages a group when the
## whole set is done. Identical text in every brick, so it is written once.
const PRELOAD_MONITOR_METHOD := """func _lb_preload_monitor(paths: Array[String], group_name: String, message: String) -> void:
	var remaining: Array[String] = paths.duplicate()
	while not remaining.is_empty():
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var cache: Dictionary = get_meta("_preload_cache", {})
		var in_flight: Dictionary = get_meta("_preload_in_flight", {})
		for path in remaining.duplicate():
			var status := ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				cache[path] = ResourceLoader.load_threaded_get(path)
			elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_warning("Preload Actuator: failed to load '" + path + "'")
			else:
				continue
			in_flight.erase(path)
			remaining.erase(path)
		set_meta("_preload_cache", cache)
	if not group_name.is_empty():
		LBSignals.send_to_group(self, message, "", group_name)
	else:
		LBSignals.broadcast(self, message, "")"""


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Preload"


func _initialize_properties() -> void:
	properties = {
		"load_mode":          "background", # background, immediate
		"resource_type":      "Any",        # Any, Scene, Material, Texture, AudioStream, Mesh, Shader
		"resources":          [],           # Array of resource paths
		"on_complete_signal": true,         # Emit a message when all loads finish
		"signal_group":       "",           # Group to message on completion
		"signal_message":     "preload_done", # Message body sent to group
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "load_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Background (Threaded),Immediate (Blocking)",
			"default": "background"
		},
		{
			"name": "resource_type",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Any,Scene,Material,Texture,AudioStream,Mesh,Shader",
			"default": "Any"
		},
		{
			"name": "resources", "required": true, "required_label": "at least one resource to preload",
			"type": TYPE_ARRAY,
			"default": [],
			"item_hint": PROPERTY_HINT_FILE,
			"item_hint_string": "*.tres,*.res,*.tscn,*.scn,*.material,*.png,*.jpg,*.webp,*.ogg,*.mp3,*.wav,*.mesh,*.obj,*.glsl",
			"item_label": "Resource"
		},
		{
			"name": "on_complete_signal",
			"type": TYPE_BOOL,
			"default": true
		},
		{
			"name": "signal_group",
			"group_picker": true,
			"type": TYPE_STRING,
			"default": "",
			"visible_if": {"on_complete_signal": true}
		},
		{
			"name": "signal_message",
			"type": TYPE_STRING,
			"default": "preload_done",
			"visible_if": {"on_complete_signal": true}
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Preloads resources (materials, scenes, textures, audio, meshes) into memory before they are needed, preventing runtime hitches and frame drops.",
		"load_mode": "Background: loads on a thread without blocking gameplay (recommended). Immediate: blocks the main thread until done — use only on loading screens.",
		"resource_type": "Filter hint for the file picker. Choose 'Any' to mix resource types freely.",
		"resources": "List of resource paths to preload. Add as many as needed.",
		"on_complete_signal": "When all resources finish loading, send a signal (received by Signal Receive triggers) to a group. Useful to hide loading screens or trigger the next event. Resources are cached either way.",
		"signal_group": "The node group that will receive the completion message. Leave blank to send it to every Signal Receive trigger.",
		"signal_message": "The signal name sent to the group when loading is complete (match it in a Signal Receive trigger).",
	}


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var load_mode        = properties.get("load_mode", "background")
	var resources: Array = properties.get("resources", [])
	var on_complete      = properties.get("on_complete_signal", true)
	var signal_group     = properties.get("signal_group", "")
	var signal_message   = properties.get("signal_message", "preload_done")

	# Normalise enum display label to code key
	if typeof(load_mode) == TYPE_STRING:
		load_mode = load_mode.to_lower()
		if "background" in load_mode or "thread" in load_mode:
			load_mode = "background"
		else:
			load_mode = "immediate"

	# Filter out blank entries
	var valid_resources: Array[String] = []
	for r in resources:
		var rs = str(r).strip_edges()
		if not rs.is_empty():
			valid_resources.append(rs)

	if valid_resources.is_empty():
		return {"actuator_code": "pass # Preload Actuator: no resources configured"}

	var lines: Array[String] = []

	# Initialise the resource cache dict on the node (idempotent across triggers)
	lines.append("# Preload Actuator: cache keeps resources resident so GC cannot collect them")
	lines.append("if not has_meta(\"_preload_cache\"):")
	lines.append("\tset_meta(\"_preload_cache\", {})")
	lines.append("var _preload_cache: Dictionary = get_meta(\"_preload_cache\")")
	lines.append("")

	# Blank group = send to every Signal Receive trigger (like Signal Send: Everyone).
	var notify: bool = on_complete
	var group_code := "\"%s\"" % _gd_string(str(signal_group).strip_edges())
	var message_code := "\"%s\"" % _gd_string(str(signal_message))
	var methods: Array[String] = []
	var member_vars: Array[String] = []

	if load_mode == "background":
		# Build the pending list. Paths already loading (started by an earlier
		# trigger) are skipped, so a held trigger starts one monitor, not one per frame.
		lines.append("if not has_meta(\"_preload_in_flight\"):")
		lines.append("\tset_meta(\"_preload_in_flight\", {})")
		lines.append("var _preload_in_flight: Dictionary = get_meta(\"_preload_in_flight\")")
		lines.append("var _to_load: Array[String] = []")
		for path in valid_resources:
			lines.append("if not _preload_cache.has(\"%s\") and not _preload_in_flight.has(\"%s\"):" % [_gd_string(str(path)), _gd_string(str(path))])
			lines.append("\t_to_load.append(\"%s\")" % _gd_string(str(path)))
		lines.append("")
		lines.append("if not _to_load.is_empty():")
		lines.append("\tfor _path in _to_load:")
		lines.append("\t\t_preload_in_flight[_path] = true")
		lines.append("\t\tif ResourceLoader.load_threaded_get_status(_path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:")
		lines.append("\t\t\tResourceLoader.load_threaded_request(_path)")
		# Completed loads are always collected into the cache; the completion
		# message is optional.
		if notify:
			lines.append("\t_lb_preload_monitor(_to_load, %s, %s)" % [group_code, message_code])
		else:
			lines.append("\t_lb_preload_monitor(_to_load, \"\", \"\")")
		methods.append(PRELOAD_MONITOR_METHOD)
		member_vars.append(SIGNALS_CONST)

	else:
		# Immediate / blocking load
		lines.append("# Immediately load all resources (blocks the main thread)")
		for path in valid_resources:
			var v = _safe_var(path)
			lines.append("if not _preload_cache.has(\"%s\"):" % _gd_string(str(path)))
			lines.append("\tvar _res_%s = load(\"%s\")" % [v, _gd_string(str(path))])
			lines.append("\tif _res_%s:" % v)
			lines.append("\t\t_preload_cache[\"%s\"] = _res_%s" % [_gd_string(str(path)), v])
			lines.append("\telse:")
			lines.append("\t\tpush_warning(\"Preload Actuator: failed to load '%s'\")" % _gd_string(str(path)))
		if notify:
			# Uses the Signal Send/Receive contract (LBSignals -> _on_message_received)
			if str(signal_group).strip_edges().is_empty():
				lines.append("LBSignals.broadcast(self, %s, \"\")" % message_code)
			else:
				lines.append("LBSignals.send_to_group(self, %s, \"\", %s)" % [message_code, group_code])
			member_vars.append(SIGNALS_CONST)

	return {"actuator_code": "\n".join(lines), "methods": methods, "member_vars": member_vars}


## Convert a resource path into a safe GDScript variable suffix
func _safe_var(path: String) -> String:
	var base = path.get_file().get_basename() if "/" in path or "\\" in path else path
	var result = ""
	for ch in base:
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			result += ch
		else:
			result += "_"
	return result if not result.is_empty() else "resource"
