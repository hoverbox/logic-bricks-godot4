@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Screen Flash Actuator - One-shot color flash over the screen.
## When you press "Apply Code", the plugin automatically creates the required
## CanvasLayer + ColorRect in the scene — no manual setup needed.
##
## At runtime the actuator checks whether the current viewport is a SubViewport
## (i.e. the scene is running in split-screen). If it is, it finds the
## SubViewportContainer and its parent CanvasLayer, then places a sized
## ColorRect directly in that CanvasLayer at the container's exact pixel rect —
## so only that camera's region flashes. If no SubViewport is detected it falls
## back to the pre-created full-screen CanvasLayer as normal.
##
## Camera Node Name (optional) picks whose screen flashes instead of "the
## viewport this node is in". This is how a flash reaches one player's half of a
## Split Screen: Split Screen renders through proxy cameras and tags each real
## camera with the SubViewport it is shown in ("_lb_split_viewport" meta).


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Screen Flash"


func _initialize_properties() -> void:
	properties = {
		"camera_node_name": "",
		"color":    Color(1, 0, 0, 0.8),
		"duration": "0.3",
		"fade_in":  "0.05",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name":        "camera_node_name",
			"type":        TYPE_STRING,
			"default":     "",
			"placeholder": "Auto (this node's screen)",
		},
		{
			"name":    "color",
			"type":    TYPE_COLOR,
			"default": Color(1, 0, 0, 0.8)
		},
		{
			"name":    "duration",
			"type":    TYPE_STRING,
			"default": "0.3"
		},
		{
			"name":    "fade_in",
			"type":    TYPE_STRING,
			"default": "0.05"
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Flashes a color over the screen.\nPress \"Apply Code\" and the plugin creates the required nodes automatically.\nLeave Camera Node Name empty to flash this node's own screen, or name a camera to flash only that camera's view (e.g. one player's half of a split screen).",
		"camera_node_name": "Optional. Camera3D or Camera2D whose view should flash.\nEmpty = the screen this node is drawn in (the whole window in a normal game).\nIn Split Screen, name the player's camera so only that player's part of the screen flashes.\nThe nearest camera with this name is used, so on a player scene \"Camera3D\" means that player's own camera.",
		"color":    "Flash color. Use alpha to control intensity.\nRed = damage flash, White = hit, Black = fade to black.",
		"duration": "Total duration of the flash in seconds.",
		"fade_in":  "Time to reach full color. Keep short for snappy flashes.",
	}


func generate_code(node: Node, chain_name: String) -> Dictionary:
	# -- Resolve property values
	var color = properties.get("color", Color(1, 0, 0, 0.8))
	if typeof(color) != TYPE_COLOR:
		color = Color(1, 0, 0, 0.8)

	var color_str = "Color(%.4f, %.4f, %.4f, %.4f)" % [color.r, color.g, color.b, color.a]
	var clear_str = "Color(%.4f, %.4f, %.4f, 0.0)"  % [color.r, color.g, color.b]
	var camera_node_name = str(properties.get("camera_node_name", "")).strip_edges()
	var duration  = _expr(properties.get("duration", "0.3"))
	var fade_in   = _expr(properties.get("fade_in",  "0.05"))

	# -- Build a unique sanitized variable stem
	var _label = instance_name if not instance_name.is_empty() else brick_name
	_label = _label.to_lower().replace(" ", "_")
	var _regex = RegEx.new()
	_regex.compile("[^a-z0-9_]")
	_label = _regex.sub(_label, "", true)
	if _label.is_empty():
		_label = chain_name
	var flash_var  = "_%s_rect"  % _label
	var layer_name = "__FlashLayer_%s" % flash_var
	var overlay_name = "__FlashOverlay_%s" % _label

	# Unique per-chain helper var names to avoid collisions if multiple
	# flash actuators exist in the same generated script.
	var vp_var   = "_fvp_%s"   % chain_name
	var svc_var  = "_fsvc_%s"  % chain_name
	var cl_var   = "_fcl_%s"   % chain_name
	var rect_var = "_frect_%s" % chain_name
	var tw_var   = "_flash_tw_%s" % chain_name

	var code_lines: Array[String] = []
	code_lines.append("# Screen Flash Actuator")

	# Detect whether this node is running inside a SubViewport (split-screen).
	# get_viewport() on a node inside a SubViewport returns that SubViewport,
	# so we check if it IS a SubViewport to know we're in split-screen.
	code_lines.append("var %s = get_viewport()" % vp_var)
	if not camera_node_name.is_empty():
		# A named camera decides which screen flashes. Split Screen cameras are
		# shown through a proxy, so prefer the SubViewport Split Screen tagged
		# them with; otherwise the camera's own viewport (the full window).
		var cam_var = "_fcam_%s" % chain_name
		var tag_var = "_fsplit_%s" % chain_name
		code_lines.append("%s = null" % vp_var)
		code_lines.append("var %s = _lb_find_target(\"%s\")" % [cam_var, _gd_string(camera_node_name)])
		code_lines.append("if %s is Camera3D or %s is Camera2D:" % [cam_var, cam_var])
		code_lines.append("\tvar %s = %s.get_meta(\"_lb_split_viewport\") if %s.has_meta(\"_lb_split_viewport\") else null" % [tag_var, cam_var, cam_var])
		code_lines.append("\t%s = %s if is_instance_valid(%s) else %s.get_viewport()" % [vp_var, tag_var, tag_var, cam_var])
		code_lines.append("else:")
		code_lines.append("\tpush_warning(\"Screen Flash Actuator: could not find a Camera3D or Camera2D named '%s'\")" % _gd_string(camera_node_name))
	code_lines.append("if %s == null:" % vp_var)
	code_lines.append("\tpass")
	code_lines.append("elif %s is SubViewport:" % vp_var)

	# --- Split-screen path ---
	# Walk up from the SubViewport to find its SubViewportContainer, then
	# find the CanvasLayer that owns the container. Place a ColorRect in that
	# CanvasLayer at the container's exact pixel position and size.
	code_lines.append("\t# Split-screen: overlay only this viewport's region")
	code_lines.append("\tvar %s: SubViewportContainer = null" % svc_var)
	code_lines.append("\tvar _fp_%s = %s.get_parent()" % [chain_name, vp_var])
	code_lines.append("\twhile is_instance_valid(_fp_%s):" % chain_name)
	code_lines.append("\t\tif _fp_%s is SubViewportContainer:" % chain_name)
	code_lines.append("\t\t\t%s = _fp_%s as SubViewportContainer" % [svc_var, chain_name])
	code_lines.append("\t\t\tbreak")
	code_lines.append("\t\t_fp_%s = _fp_%s.get_parent()" % [chain_name, chain_name])
	code_lines.append("\tvar %s: CanvasLayer = null" % cl_var)
	code_lines.append("\tif is_instance_valid(%s):" % svc_var)
	code_lines.append("\t\tvar _fclp_%s = %s.get_parent()" % [chain_name, svc_var])
	code_lines.append("\t\twhile is_instance_valid(_fclp_%s):" % chain_name)
	code_lines.append("\t\t\tif _fclp_%s is CanvasLayer:" % chain_name)
	code_lines.append("\t\t\t\t%s = _fclp_%s as CanvasLayer" % [cl_var, chain_name])
	code_lines.append("\t\t\t\tbreak")
	code_lines.append("\t\t\t_fclp_%s = _fclp_%s.get_parent()" % [chain_name, chain_name])
	code_lines.append("\tif is_instance_valid(%s) and not %s.is_visible_in_tree():" % [svc_var, svc_var])
	code_lines.append("\t\tpass  # that view is not on screen right now (inactive split-screen slot)")
	code_lines.append("\telif is_instance_valid(%s) and is_instance_valid(%s):" % [svc_var, cl_var])
	# Reuse or create the overlay ColorRect as a sibling of the container
	# inside the same CanvasLayer. One overlay per container: all split-screen
	# containers share one CanvasLayer, so a shared name would make flashing
	# player 1 and then player 2 move a single rect between them.
	var ovn_var = "_fovn_%s" % chain_name
	code_lines.append("\t\tvar %s = \"%s_\" + String(%s.name)" % [ovn_var, _gd_string(str(overlay_name)), svc_var])
	code_lines.append("\t\tvar %s = %s.get_node_or_null(NodePath(%s)) as ColorRect" % [rect_var, cl_var, ovn_var])
	code_lines.append("\t\tif not is_instance_valid(%s):" % rect_var)
	code_lines.append("\t\t\t%s = ColorRect.new()" % rect_var)
	code_lines.append("\t\t\t%s.name = %s" % [rect_var, ovn_var])
	code_lines.append("\t\t\t%s.mouse_filter = Control.MOUSE_FILTER_IGNORE" % rect_var)
	code_lines.append("\t\t\t%s.z_index = 100" % rect_var)
	code_lines.append("\t\t\t%s.add_child(%s)" % [cl_var, rect_var])
	# Use explicit position + size — NOT anchors. Inside a CanvasLayer,
	# anchors always resolve to the full viewport, not the container's bounds.
	code_lines.append("\t\t%s.anchor_left   = 0.0" % rect_var)
	code_lines.append("\t\t%s.anchor_top    = 0.0" % rect_var)
	code_lines.append("\t\t%s.anchor_right  = 0.0" % rect_var)
	code_lines.append("\t\t%s.anchor_bottom = 0.0" % rect_var)
	code_lines.append("\t\t%s.position = %s.position" % [rect_var, svc_var])
	code_lines.append("\t\t%s.size     = %s.size" % [rect_var, svc_var])
	# One flash per overlay: a new flash replaces the running one, so an older
	# flash's finished callback can never hide a newer flash.
	code_lines.append("\t\tvar _old_flash_tween_%s = %s.get_meta(\"_lb_flash_tween\") if %s.has_meta(\"_lb_flash_tween\") else null" % [chain_name, rect_var, rect_var])
	code_lines.append("\t\tif _old_flash_tween_%s is Tween and _old_flash_tween_%s.is_valid():" % [chain_name, chain_name])
	code_lines.append("\t\t\t_old_flash_tween_%s.kill()" % chain_name)
	code_lines.append("\t\tvar %s = create_tween()" % tw_var)
	code_lines.append("\t\t%s.set_meta(\"_lb_flash_tween\", %s)" % [rect_var, tw_var])
	code_lines.append("\t\t%s.color = %s" % [rect_var, clear_str])
	code_lines.append("\t\t%s.visible = true" % rect_var)
	code_lines.append("\t\t%s.tween_property(%s, \"color\", %s, maxf(0.0, float(%s)))" % [tw_var, rect_var, color_str, fade_in])
	code_lines.append("\t\t%s.tween_property(%s, \"color\", %s, maxf(0.0, float(%s) - float(%s)))" % [tw_var, rect_var, clear_str, duration, fade_in])
	code_lines.append("\t\t%s.finished.connect(func(): %s.visible = false)" % [tw_var, rect_var])
	code_lines.append("\telse:")
	code_lines.append("\t\tpush_warning(\"Screen Flash Actuator: could not find SubViewportContainer or its CanvasLayer\")")

	# --- Standard / full-screen path ---
	code_lines.append("else:")
	code_lines.append("\t# Standard: resolve or create a full-screen flash layer at runtime.")
	code_lines.append("\t# This makes Screen Flash work from instanced player scenes too, even")
	code_lines.append("\t# if the editor-created helper nodes were not saved into this scene.")
	code_lines.append("\tvar %s: ColorRect = null" % flash_var)
	code_lines.append("\tvar _flash_layer_%s: CanvasLayer = null" % chain_name)
	code_lines.append("\tvar _flash_own_root_%s = get_owner() if is_instance_valid(get_owner()) else self" % chain_name)
	code_lines.append("\t# The helper layer may live inside an instanced scene root.")
	code_lines.append("\t_flash_layer_%s = _lb_find_target(\"%s\", \"CanvasLayer\") as CanvasLayer" % [chain_name, _gd_string(str(layer_name))])
	code_lines.append("\t# Runtime self-heal: create the layer/rect if Apply Code did not place them where this instance can see them.")
	code_lines.append("\tif not is_instance_valid(_flash_layer_%s):" % chain_name)
	code_lines.append("\t\tvar _flash_parent_%s: Node = get_tree().current_scene if is_instance_valid(get_tree().current_scene) else _flash_own_root_%s" % [chain_name, chain_name])
	code_lines.append("\t\tif is_instance_valid(_flash_parent_%s):" % chain_name)
	code_lines.append("\t\t\t_flash_layer_%s = CanvasLayer.new()" % chain_name)
	code_lines.append("\t\t\t_flash_layer_%s.name = \"%s\"" % [chain_name, _gd_string(str(layer_name))])
	code_lines.append("\t\t\t_flash_layer_%s.layer = 128" % chain_name)
	code_lines.append("\t\t\t_flash_parent_%s.add_child(_flash_layer_%s)" % [chain_name, chain_name])
	code_lines.append("\t\t\t_lb_target_cache.clear()  # forget the cached 'not found'")
	code_lines.append("\tif is_instance_valid(_flash_layer_%s):" % chain_name)
	code_lines.append("\t\t%s = _flash_layer_%s.get_node_or_null(\"ColorRect\") as ColorRect" % [flash_var, chain_name])
	code_lines.append("\t\tif not is_instance_valid(%s):" % flash_var)
	code_lines.append("\t\t\t%s = ColorRect.new()" % flash_var)
	code_lines.append("\t\t\t%s.name = \"ColorRect\"" % flash_var)
	code_lines.append("\t\t\t_flash_layer_%s.add_child(%s)" % [chain_name, flash_var])
	code_lines.append("\tif is_instance_valid(%s):" % flash_var)
	code_lines.append("\t\t%s.anchor_left   = 0.0" % flash_var)
	code_lines.append("\t\t%s.anchor_top    = 0.0" % flash_var)
	code_lines.append("\t\t%s.anchor_right  = 1.0" % flash_var)
	code_lines.append("\t\t%s.anchor_bottom = 1.0" % flash_var)
	code_lines.append("\t\t%s.offset_left   = 0.0" % flash_var)
	code_lines.append("\t\t%s.offset_top    = 0.0" % flash_var)
	code_lines.append("\t\t%s.offset_right  = 0.0" % flash_var)
	code_lines.append("\t\t%s.offset_bottom = 0.0" % flash_var)
	code_lines.append("\t\t%s.mouse_filter  = Control.MOUSE_FILTER_IGNORE" % flash_var)
	# One flash per overlay: a new flash replaces the running one, so an older
	# flash's finished callback can never hide a newer flash.
	code_lines.append("\t\tvar _old_flash_tween_%s = %s.get_meta(\"_lb_flash_tween\") if %s.has_meta(\"_lb_flash_tween\") else null" % [chain_name, flash_var, flash_var])
	code_lines.append("\t\tif _old_flash_tween_%s is Tween and _old_flash_tween_%s.is_valid():" % [chain_name, chain_name])
	code_lines.append("\t\t\t_old_flash_tween_%s.kill()" % chain_name)
	code_lines.append("\t\tvar %s = create_tween()" % tw_var)
	code_lines.append("\t\t%s.set_meta(\"_lb_flash_tween\", %s)" % [flash_var, tw_var])
	code_lines.append("\t\t%s.color = %s" % [flash_var, clear_str])
	code_lines.append("\t\t%s.visible = true" % flash_var)
	code_lines.append("\t\t%s.tween_property(%s, \"color\", %s, maxf(0.0, float(%s)))" % [tw_var, flash_var, color_str, fade_in])
	code_lines.append("\t\t%s.tween_property(%s, \"color\", %s, maxf(0.0, float(%s) - float(%s)))" % [tw_var, flash_var, clear_str, duration, fade_in])
	code_lines.append("\t\t%s.finished.connect(func(): %s.visible = false)" % [tw_var, flash_var])
	code_lines.append("\telse:")
	code_lines.append("\t\tpush_warning(\"Screen Flash Actuator: could not create or find '%s/ColorRect'\")" % _gd_string(str(layer_name)))

	var member_vars: Array[String] = []
	_append_target_finder(member_vars)
	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars":   member_vars,
		"scene_setup": {
			"type":        "ScreenFlash",
			"flash_var":   flash_var,
			"camera_name": "",
			"full_screen": true,
		},
	}


