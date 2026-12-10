@tool
extends RefCounted

## Runtime registry for Logic Brick scripts.
##
## New bricks can be added by dropping a single .gd file anywhere under:
##   res://addons/logic_bricks/bricks/sensors/
##   res://addons/logic_bricks/bricks/controllers/
##   res://addons/logic_bricks/bricks/actuators/
##
## Minimum brick file requirements:
##   - extends res://addons/logic_bricks/core/logic_brick.gd
##   - _init() sets brick_type and brick_name
##
## Optional per-brick metadata:
##   func get_brick_info() -> Dictionary:
##       return {
##           "class": "GridMapActuator",
##           "name": "Grid Map",
##           "type": "actuator",
##           "category": "Grid",
##           "description": "Set, clear, or read cells in a GridMap.",
##           "menu_order": 360,
##           "aliases": []
##       }
##
## Brick packs: other addons can add bricks (see "Writing a Brick Pack" in the
## docs). An enabled pack's plugin.gd adds its logic_bricks_pack.cfg path to
## Engine metadata "logic_bricks_packs"; the bricks under its bricks_dir are
## registered with the class "<pack_id>:<Class>", e.g. "vr_bricks:GrabActuator".

const BRICK_ROOT := "res://addons/logic_bricks/bricks"
const CORE_ROOT := "res://addons/logic_bricks/"

## Version of the public brick pack API (the Stable API in the pack docs).
## Bump only when something on that list changes in a breaking way.
const PACK_API_VERSION := 1
## Engine metadata key: Array of manifest paths announced by enabled packs.
const PACKS_META := "logic_bricks_packs"
const PACK_MANIFEST_FILE := "logic_bricks_pack.cfg"

static var _scanned: bool = false
static var _bricks_by_class: Dictionary = {}
static var _bricks_by_type: Dictionary = {"sensor": [], "controller": [], "actuator": []}
static var _aliases: Dictionary = {}
static var _next_menu_id: int = 1000
## pack_id -> pack info (see read_pack_manifest()) for packs registered this scan.
static var _packs: Dictionary = {}
## script path -> registered class, so serialize() can ask for a brick's full id.
static var _class_by_script: Dictionary = {}
## The announced-pack list the current scan was built from. When a pack is
## enabled or disabled the list changes and ensure_scanned() rescans.
static var _scanned_pack_signature: String = ""
## Warnings already printed this session (one per pack per problem).
static var _warned: Dictionary = {}


static var _class_overrides: Dictionary = {
}

static var _legacy_aliases: Dictionary = {
	# Legacy 2D shared bricks now resolve to the common implementation.
	"Always2DSensor": "AlwaysSensor",
	"Delay2DSensor": "DelaySensor",
	"InputMap2DSensor": "InputMapSensor",
	"Message2DSensor": "MessageSensor",
	"Mouse2DSensor": "MouseSensor",
	"Random2DSensor": "RandomSensor",
	"Variable2DSensor": "VariableSensor",
	"Animation2DActuator": "SpriteAnimation2DActuator",
	"Audio2D2DActuator": "Audio2DActuator",
	"Game2DActuator": "GameActuator",
	"HitStop2DActuator": "HitStopActuator",
	"Message2DActuator": "MessageActuator",
	"Modulate2DActuator": "ModulateActuator",
	"Music2DActuator": "MusicActuator",
	"Preload2DActuator": "PreloadActuator",
	"Property2DActuator": "PropertyActuator",
	"Random2DActuator": "RandomActuator",
	"Rumble2DActuator": "RumbleActuator",
	"Scene2DActuator": "SceneActuator",
	"ScreenFlash2DActuator": "ScreenFlashActuator",
	"State2DActuator": "StateActuator",
	"TweenAnimation2DActuator": "Tween2DActuator",
	"Variable2DActuator": "VariableActuator",
	"Visibility2DActuator": "VisibilityActuator",
	# UI Button was briefly serialized from its file name before UI bricks
	# were taught to serialize with their registry class name.
	"ButtonSensor": "UIButtonSensor",
	# UI actuator files serialize from their file names unless the base class
	# uses get_brick_info(). Keep these aliases so saved scenes and metadata
	# written as FocusActuator/ButtonActuator/etc. resolve correctly.
	"FocusActuator": "UIFocusActuator",
	"ButtonActuator": "UIButtonActuator",
	"PopupActuator": "UIPopupActuator",
	"ScrollActuator": "UIScrollActuator",
	"TabActuator": "UITabActuator",
	"SliderActuator": "UISliderActuator",
	"WindowActuator": "UIWindowActuator",
	"ANDController": "Controller",
	"LocationActuator": "MotionActuator",
	# Ghost classes produced by panel_script_rebuild_helper pattern detection.
	# These bricks no longer exist; map to the nearest current equivalent so that
	# "Rebuild from Script" does not write unresolvable class names into metadata.
	"CameraActuator": "SetCameraActuator",
	"Set2DCameraActuator": "SetCamera2DActuator",
	"ShaderParamActuator": "PropertyActuator",
	"SaveGameActuator": "SaveLoadActuator",
}

static var _ui_actuator_whitelist: Array[String] = [
	"AnimationActuator",
	"UIAudio2DActuator",
	"AudioFXActuator",
	"MusicActuator",
	"MessageActuator",
	"StateActuator",
	"PropertyActuator",
	"UIVisibilityActuator",
	"UITextActuator",
	"UIProgressBarActuator",
	"UIModulateActuator",
	"UITweenActuator",
	"UIScreenFlashActuator",
	"GetVariableActuator",
	"VariableActuator",
	"UIFocusActuator",
	"UIButtonActuator",
	"UIPopupActuator",
	"UIScrollActuator",
	"UITabActuator",
	"UISliderActuator",
	"UIWindowActuator",
	"InventoryActuator",
	"DialogActuator",
	# Menus need to change scenes / quit / pause without routing through a 3D node.
	"SceneActuator",
	"GameActuator",
	# A title screen's New Game button can clear remembered objects and flags.
	"RememberActuator",
	# Menus and the inventory can set or clear the mouse cursor.
	"CursorActuator",
	# HUD countdowns and level timers can live on UI nodes.
	"TimerActuator",
]

static var _fallback_categories: Dictionary = {
	"MotionActuator": "Motion", "CharacterActuator": "Physics", "JumpActuator": "Motion", "PositionActuator": "Motion", "RotationActuator": "Motion", "ScaleActuator": "Motion",
	"LookAtMovementActuator": "Motion", "LookAtInputActuator": "Motion", "RotateTowardsActuator": "Motion",
	"WaypointPathActuator": "Motion", "MoveTowardsActuator": "Motion", "TeleportActuator": "Motion",
	"MouseActuator": "Motion", "Mouse2DActuator": "Motion", "JoystickLookActuator": "Motion",
	"PhysicsActuator": "Physics", "ForceActuator": "Physics", "GravityActuator": "Physics",
	"TorqueActuator": "Physics", "LinearVelocityActuator": "Physics", "ImpulseActuator": "Physics",
	"CollisionActuator": "Physics", "EditObjectActuator": "Object", "ObjectPoolActuator": "Object",
	"ParentActuator": "Object", "GroupActuator": "Object", "PropertyActuator": "Object", "GetTransformsActuator": "Object", "TransformsActuator": "Object", "VisibilityActuator": "Object",
	"LightActuator": "Game Feel", "SetCameraActuator": "Camera",
	"SmoothFollowCameraActuator": "Camera", "CameraZoomActuator": "Camera", "ThirdPersonCameraActuator": "Camera",
	"SetCamera2DActuator": "Camera", "SmoothFollowCamera2DActuator": "Camera", "CameraZoom2DActuator": "Camera",
	"SplitScreenActuator": "Camera", "SoundActuator": "Audio", "Audio2DActuator": "Audio",
	"MusicActuator": "Audio", "ScreenFlashActuator": "Game Feel", "ScreenShakeActuator": "Game Feel",
	"ObjectFlashActuator": "Game Feel", "ObjectShakeActuator": "Game Feel", "HitStopActuator": "Game Feel",
	"RumbleActuator": "Game Feel",
	# Text drives Label3D on 3D nodes; Tween animates any property; Modulate tints
	# 2D sprites. Their UI-graph versions are the separate UI* classes.
	"TextActuator": "Object", "ModulateActuator": "Game Feel", "TweenActuator": "Animation",
	"ProgressBarActuator": "UI", "StateActuator": "Logic",
	"RandomActuator": "Logic", "MessageActuator": "Logic", "VariableActuator": "Logic",
	"GameActuator": "Game", "SceneActuator": "Game", "SaveLoadActuator": "Game", "PreloadActuator": "Game",
	"AnimationActuator": "Animation", "AnimationTreeActuator": "Animation", "SpriteFramesActuator": "Animation", "SpriteAnimation2DActuator": "Animation",
	# Trigger (sensor) submenus. 3D and 2D share the same groups so a trigger is
	# in the same place in both. UI graphs keep a flat Triggers menu.
	# Always is also pinned to the top of the Triggers menu (see panel_add_menu_helper.gd).
	"InputMapSensor": "Input", "MouseSensor": "Input", "InteractSensor": "Input",
	"CollisionSensor": "Detection", "ProximitySensor": "Detection", "RaycastSensor": "Detection",
	"PhysicsSensor": "Detection", "LockOnSensor": "Detection",
	"Collision2DSensor": "Detection", "Proximity2DSensor": "Detection", "Raycast2DSensor": "Detection",
	"Physics2DSensor": "Detection",
	"MovementSensor": "Movement", "Movement2DSensor": "Movement", "ArrivedSensor": "Movement",
	"AnimationTreeSensor": "Movement",
	"AlwaysSensor": "Timing", "DelaySensor": "Timing", "RandomSensor": "Timing",
	"VariableSensor": "Logic", "MessageSensor": "Logic", "GroupSensor": "Logic",
	"RememberedSensor": "Logic", "ActuatorSensor": "Logic",
}

static func refresh() -> void:
	_scanned = false
	_bricks_by_class.clear()
	_bricks_by_type = {"sensor": [], "controller": [], "actuator": []}
	_aliases.clear()
	_packs.clear()
	_class_by_script.clear()
	_next_menu_id = 1000
	ensure_scanned()

static func ensure_scanned() -> void:
	if _scanned:
		if _announced_pack_signature() == _scanned_pack_signature:
			return
		# A pack was enabled or disabled since the last scan.
		_scanned = false
		_bricks_by_class.clear()
		_bricks_by_type = {"sensor": [], "controller": [], "actuator": []}
		_aliases.clear()
		_packs.clear()
		_class_by_script.clear()
		_next_menu_id = 1000
	_scanned = true
	_scan_dir(BRICK_ROOT)
	# Rotation and Scale are intentionally pinned to their new dedicated scripts.
	# This runs after discovery so obsolete files left behind by an in-place addon update cannot override them.
	_register_script("res://addons/logic_bricks/bricks/actuators/3d/rotation_xyz_actuator.gd")
	_register_script("res://addons/logic_bricks/bricks/actuators/3d/scale_tween_actuator.gd")
	_scan_announced_packs()
	for alias_name in _legacy_aliases.keys():
		var target = _legacy_aliases[alias_name]
		if _bricks_by_class.has(target):
			_aliases[alias_name] = target
			var alias_info: Dictionary = _bricks_by_class[target].duplicate(true)
			alias_info["class"] = alias_name
			alias_info["alias_for"] = target
			_bricks_by_class[alias_name] = alias_info
	for t in _bricks_by_type.keys():
		_bricks_by_type[t].sort_custom(func(a, b):
			var ac: String = str(a.get("category", ""))
			var bc: String = str(b.get("category", ""))
			if ac == bc:
				var ao: int = int(a.get("menu_order", 9999))
				var bo: int = int(b.get("menu_order", 9999))
				if ao == bo:
					return str(a.get("name", "")) < str(b.get("name", ""))
				return ao < bo
			return ac < bc
		)

static func _scan_dir(path: String, pack: Dictionary = {}) -> void:
	var dir = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if file_name.begins_with("."):
			file_name = dir.get_next()
			continue
		var child_path = path.path_join(file_name)
		if dir.current_is_dir():
			_scan_dir(child_path, pack)
		elif file_name.ends_with(".gd"):
			_register_script(child_path, pack)
		file_name = dir.get_next()
	dir.list_dir_end()

## Brick files that were removed from the add-on. Updating by copying the new
## add-on over the old one leaves them behind, so they are skipped here and
## never show up in the menus. Delete them by hand when convenient.
const REMOVED_BRICK_FILES: Array[String] = [
	"res://addons/logic_bricks/bricks/actuators/3d/race_actuator.gd",
	"res://addons/logic_bricks/bricks/actuators/3d/race_position_actuator.gd",
	"res://addons/logic_bricks/bricks/actuators/3d/item_box_actuator.gd",
	"res://addons/logic_bricks/bricks/actuators/3d/spawn_item_actuator.gd",
	"res://addons/logic_bricks/bricks/actuators/3d/follow_path_actuator.gd",
	"res://addons/logic_bricks/bricks/sensors/3d/race_sensor.gd",
	"res://addons/logic_bricks/bricks/sensors/3d/drift_sensor.gd",
]


static func _register_script(script_path: String, pack: Dictionary = {}) -> void:
	# Keep the legacy 2D Inspector Properties script loadable for old projects, but do not register it as a second brick.
	if script_path == "res://addons/logic_bricks/bricks/actuators/2d/property_actuator.gd":
		return
	if REMOVED_BRICK_FILES.has(script_path):
		return
	var script = load(script_path)
	if script == null or not script.can_instantiate():
		return
	var instance = script.new()
	if instance == null:
		return
	var info := _build_info_from_instance(instance, script_path, pack)
	if info.is_empty():
		if not pack.is_empty():
			_warn_once("bad_brick:" + script_path, "Logic Bricks: %s (%s pack) is not a brick: get_brick_info() needs \"type\" (sensor, controller or actuator)." % [script_path, pack.get("name", "")])
		return
	_register_info(info)

static func _build_info_from_instance(instance, script_path: String, pack: Dictionary = {}) -> Dictionary:
	var info: Dictionary = {}
	if instance.has_method("get_brick_info"):
		var custom = instance.call("get_brick_info")
		if typeof(custom) == TYPE_DICTIONARY:
			info = custom.duplicate(true)

	# Core bricks infer type/domain from their folder anywhere in the path. A
	# pack infers only from the part below its own bricks folder, so a pack
	# installed at res://addons/ui_stuff/ or my_3d_pack/ is not misread.
	var infer_path := script_path
	if not pack.is_empty():
		infer_path = "/" + script_path.trim_prefix(str(pack.get("bricks_root", ""))).trim_prefix("/")

	var brick_type := str(info.get("type", ""))
	if brick_type.is_empty():
		brick_type = _infer_type_from_path(infer_path)
	if not ["sensor", "controller", "actuator"].has(brick_type):
		return {}

	var brick_class_name: String = str(info.get("class", ""))
	if brick_class_name.is_empty() and pack.is_empty():
		brick_class_name = str(_class_overrides.get(script_path.get_file(), ""))
	if brick_class_name.is_empty():
		brick_class_name = _class_name_from_file(script_path, brick_type)
	# A pack author writes "GrabActuator"; the saved id is "vr_bricks:GrabActuator".
	var local_class := brick_class_name.get_slice(":", brick_class_name.get_slice_count(":") - 1)
	if not pack.is_empty():
		brick_class_name = pack_class_id(str(pack.get("id", "")), local_class)

	var display_name := str(info.get("name", ""))
	if display_name.is_empty():
		var bn = instance.get("brick_name")
		if bn != null:
			display_name = str(bn)
	if display_name.is_empty():
		display_name = _display_name_from_class(brick_class_name)

	var tooltips: Dictionary = {}
	if instance.has_method("get_tooltip_definitions"):
		var tip_defs = instance.call("get_tooltip_definitions")
		if typeof(tip_defs) == TYPE_DICTIONARY:
			tooltips = tip_defs

	var category := str(info.get("category", ""))
	if category.is_empty():
		category = "General" if not pack.is_empty() else str(_fallback_categories.get(brick_class_name, "General"))
	if brick_type != "actuator" and category == "General":
		category = ""

	var description := str(info.get("description", ""))
	if description.is_empty() and tooltips.has("_description"):
		description = str(tooltips["_description"])

	var aliases: Array = []
	for alias_name in info.get("aliases", []):
		var alias_text := str(alias_name)
		if not pack.is_empty() and not alias_text.contains(":"):
			# A pack can only rename its own bricks, never claim a core id.
			alias_text = pack_class_id(str(pack.get("id", "")), alias_text)
		aliases.append(alias_text)

	var result := {
		"class": brick_class_name,
		"name": display_name,
		"type": brick_type,
		"category": category,
		"description": description,
		"menu_order": int(info.get("menu_order", 9999)),
		"hidden_menu": bool(info.get("hidden_menu", false)),
		"script_path": script_path,
		# Packs get menu ids from the allocator only, so they never clash with core.
		"menu_id": int(info.get("menu_id", _allocate_menu_id())) if pack.is_empty() else _allocate_menu_id(),
		"aliases": aliases,
		"domain": str(info.get("domain", _infer_domain_from_path(infer_path))),
		# Lets an actuator appear in UI graphs without being on the core whitelist.
		"ui_allowed": bool(info.get("ui_allowed", false)),
	}
	if not pack.is_empty():
		result["local_class"] = local_class
		result["pack_id"] = str(pack.get("id", ""))
		result["pack_name"] = str(pack.get("name", ""))
		result["pack_author"] = str(pack.get("author", ""))
		result["pack_tag"] = str(pack.get("tag", pack.get("name", "")))
		result["pack_url"] = str(pack.get("download_url", ""))
	return result

static func _register_info(info: Dictionary) -> void:
	var brick_class_name: String = str(info.get("class", ""))
	var brick_type := str(info.get("type", ""))
	if brick_class_name.is_empty() or brick_type.is_empty():
		return

	# The registry scans every .gd file under bricks/. During refactors, users can
	# temporarily have both an old domain-specific file and the new common file
	# with the same brick class, which used to create duplicate right-click menu
	# entries. Keep the most recently registered script for the class, but remove
	# the older menu entry first. This keeps legacy files from showing duplicate
	# bricks while still allowing saved graphs to resolve through aliases.
	if _bricks_by_class.has(brick_class_name):
		var previous: Dictionary = _bricks_by_class.get(brick_class_name, {})
		if info.has("pack_id"):
			_warn_once("dup:" + brick_class_name, "Logic Bricks: the %s pack has two bricks with the class %s (%s and %s). The last one is used." % [info.get("pack_name", ""), info.get("local_class", ""), previous.get("script_path", ""), info.get("script_path", "")])
		var previous_type := str(previous.get("type", ""))
		if _bricks_by_type.has(previous_type):
			var list: Array = _bricks_by_type[previous_type]
			for i in range(list.size() - 1, -1, -1):
				if str(list[i].get("class", "")) == brick_class_name:
					list.remove_at(i)

	_bricks_by_class[brick_class_name] = info
	_class_by_script[str(info.get("script_path", ""))] = brick_class_name
	if _bricks_by_type.has(brick_type) and not bool(info.get("hidden_menu", false)):
		_bricks_by_type[brick_type].append(info)
	for alias_name in info.get("aliases", []):
		_aliases[str(alias_name)] = brick_class_name

static func get_script_path(brick_class: String) -> String:
	ensure_scanned()
	var resolved = str(_aliases.get(brick_class, brick_class))
	var info: Dictionary = _bricks_by_class.get(resolved, _bricks_by_class.get(brick_class, {}))
	return str(info.get("script_path", ""))

static func get_brick_info(brick_class: String) -> Dictionary:
	ensure_scanned()
	var resolved = str(_aliases.get(brick_class, brick_class))
	return _bricks_by_class.get(resolved, _bricks_by_class.get(brick_class, {})).duplicate(true)

static func get_bricks_by_type(brick_type: String, domain: String = "") -> Array:
	ensure_scanned()
	var bricks: Array = _bricks_by_type.get(brick_type, [])
	if domain.is_empty():
		return bricks.duplicate(true)
	var filtered: Array = []
	for info in bricks:
		var brick_class := str(info.get("class", ""))
		# 2D uses Sprite Animation and Tween Animation instead of the generic
		# AnimationPlayer/Tween entries from the common folder.
		if domain == "2d" and ["AnimationActuator", "TweenActuator"].has(brick_class):
			continue
		# Modulate only affects CanvasItems (UI/2D); it has no effect on 3D nodes.
		if brick_type == "actuator" and domain == "3d" and brick_class == "ModulateActuator":
			continue
		# UI nodes should only restrict the actuator list. Sensors and controllers
		# still need their normal common/UI-compatible entries.
		# This also removes duplicate common/UI actuator entries such as Visibility,
		# Screen Flash, 2D Audio, Modulate, and Tween.
		if brick_type == "actuator" and domain == "ui" and not _ui_actuator_whitelist.has(brick_class) and not bool(info.get("ui_allowed", false)):
			continue
		# Several common triggers have a UI copy with the same code (Always, Delay,
		# Input, Signal Receive, Random Chance, Variable). Show only the UI copy in
		# UI graphs so each trigger appears once. Both classes stay registered, so
		# saved graphs using either one still load.
		if brick_type == "sensor" and domain == "ui" and str(info.get("domain", "")) == "common":
			var ui_copy: Dictionary = _bricks_by_class.get("UI" + brick_class, {})
			if not ui_copy.is_empty() and str(ui_copy.get("domain", "")) == "ui" and not bool(ui_copy.get("hidden_menu", false)):
				continue
		# Dedicated UI graphs now own UI-facing actuators; keep the 3D add menu focused
		# on 3D/gameplay bricks instead of showing a redundant UI category.
		if brick_type == "actuator" and domain in ["2d", "3d"] and str(info.get("category", "")) == "UI":
			continue
		if _is_domain_compatible(str(info.get("domain", "common")), domain):
			filtered.append(info)
	return filtered

static func get_all_bricks(domain: String = "") -> Array:
	ensure_scanned()
	var result: Array = []
	for t in ["sensor", "controller", "actuator"]:
		result.append_array(get_bricks_by_type(t, domain))
	return result

static func _is_domain_compatible(brick_domain: String, target_domain: String) -> bool:
	if brick_domain.is_empty():
		brick_domain = "common"
	if target_domain.is_empty():
		return true
	if brick_domain == "common":
		return true
	return brick_domain == target_domain

static func _infer_type_from_path(path: String) -> String:
	if path.find("/sensors/") >= 0:
		return "sensor"
	if path.find("/controllers/") >= 0:
		return "controller"
	if path.find("/actuators/") >= 0:
		return "actuator"
	return ""


static func _infer_domain_from_path(path: String) -> String:
	if path.find("/ui/") >= 0:
		return "ui"
	if path.find("/2d/") >= 0:
		return "2d"
	if path.find("/3d/") >= 0:
		return "3d"
	return "common"

static func _class_name_from_file(path: String, brick_type: String) -> String:
	var base := path.get_file().get_basename()
	var parts := base.split("_")
	var result := ""
	for p in parts:
		if p.is_empty():
			continue
		result += p.substr(0, 1).to_upper() + p.substr(1)
	if brick_type == "controller" and not result.ends_with("Controller"):
		result += "Controller"
	return result

static func _display_name_from_class(cls_name: String) -> String:
	var s := cls_name
	for suffix in ["Sensor", "Controller", "Actuator"]:
		if s.ends_with(suffix):
			s = s.substr(0, s.length() - suffix.length())
	var out := ""
	for i in range(s.length()):
		var c := s.substr(i, 1)
		if i > 0 and c == c.to_upper() and c != c.to_lower():
			out += " "
		out += c
	return out

static func _allocate_menu_id() -> int:
	_next_menu_id += 1
	return _next_menu_id


# ---------------------------------------------------------------------------
# Brick packs
# ---------------------------------------------------------------------------

## The saved id of a pack brick: "<pack_id>:<LocalClass>".
static func pack_class_id(pack_id: String, local_class: String) -> String:
	return "%s:%s" % [pack_id, local_class]


## True for a class id that belongs to a pack ("vr_bricks:GrabActuator").
static func is_pack_class(brick_class: String) -> bool:
	return brick_class.contains(":")


## "vr_bricks:GrabActuator" -> "vr_bricks__GrabActuator". Use wherever a class
## id becomes an identifier, file name, node name or doc anchor.
static func class_to_identifier(brick_class: String) -> String:
	return brick_class.replace(":", "__")


## The registered class for a brick script, e.g. "vr_bricks:GrabActuator".
## Empty when the script is not registered (for example its pack is disabled).
static func get_class_for_script(script_path: String) -> String:
	ensure_scanned()
	return str(_class_by_script.get(script_path, ""))


## The pack a brick script belongs to, or {} for core bricks. Works for a pack
## that is installed but not enabled too (it reads the manifest above the file).
static func get_pack_for_script(script_path: String) -> Dictionary:
	if script_path.is_empty() or script_path.begins_with(CORE_ROOT):
		return {}
	ensure_scanned()
	for pack in _packs.values():
		if script_path.begins_with(str(pack.get("folder", "")) + "/"):
			return pack.duplicate(true)
	var manifest := _find_manifest_above(script_path)
	if manifest.is_empty():
		return {}
	return read_pack_manifest(manifest)


## Packs whose bricks are registered right now (enabled and announced).
static func get_registered_packs() -> Array:
	ensure_scanned()
	var result: Array = []
	for pack in _packs.values():
		result.append(pack.duplicate(true))
	return result


## Every installed pack, enabled or not: each res://addons/*/logic_bricks_pack.cfg.
## Used by Options > Installed Packs. Only lists; registering happens on refresh.
static func scan_installed_packs() -> Array:
	ensure_scanned()
	var result: Array = []
	var dir := DirAccess.open("res://addons")
	if dir == null:
		return result
	var announced: Array = _announced_manifests()
	for folder_name in dir.get_directories():
		var manifest := "res://addons".path_join(folder_name).path_join(PACK_MANIFEST_FILE)
		if not FileAccess.file_exists(manifest):
			continue
		var pack := read_pack_manifest(manifest)
		if pack.is_empty():
			continue
		pack["plugin_enabled"] = _is_plugin_enabled(folder_name)
		pack["announced"] = announced.has(manifest)
		var registered: Dictionary = _packs.get(str(pack.get("id", "")), {})
		pack["registered"] = str(registered.get("manifest_path", "")) == manifest
		pack["brick_count"] = int(registered.get("brick_count", 0))
		# Another installed pack already uses this id (this one is refused).
		pack["duplicate_of"] = str(registered.get("folder", "")) if not registered.is_empty() and not pack["registered"] else ""
		pack["requirement_problems"] = pack_requirement_problems(pack)
		result.append(pack)
	return result


## Reads and checks a pack manifest. Returns {} (with a warning) when unusable.
## Keys: id, name, tag, author, description, api_version, download_url, folder,
## folder_name, bricks_root, docs_root, tests_root, manifest_path,
## requires_addons, requires_settings, api_mismatch.
static func read_pack_manifest(manifest_path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	var err := cfg.load(manifest_path)
	if err != OK:
		_warn_once("manifest:" + manifest_path, "Logic Bricks: could not read brick pack manifest %s (error %d)." % [manifest_path, err])
		return {}
	var folder := manifest_path.get_base_dir()
	if folder + "/" == CORE_ROOT or folder.begins_with(CORE_ROOT):
		_warn_once("manifest_core:" + manifest_path, "Logic Bricks: %s is inside the Logic Bricks folder. Packs must be their own addon folder (the updater replaces addons/logic_bricks/)." % manifest_path)
		return {}
	var pack_id := str(cfg.get_value("pack", "id", "")).strip_edges()
	var rx := RegEx.new()
	rx.compile("^[a-z][a-z0-9_]*$")
	if rx.search(pack_id) == null:
		_warn_once("manifest_id:" + manifest_path, "Logic Bricks: %s needs [pack] id= in lowercase letters, digits and _ (starting with a letter). Got \"%s\"." % [manifest_path, pack_id])
		return {}
	var api_version := int(cfg.get_value("pack", "api_version", 0))
	var requires_addons = cfg.get_value("requires", "addons", [])
	var requires_settings = cfg.get_value("requires", "settings", {})
	return {
		"id": pack_id,
		"name": str(cfg.get_value("pack", "name", pack_id)),
		# Short label for the badge on the pack's bricks (defaults to the name).
		"tag": str(cfg.get_value("pack", "tag", cfg.get_value("pack", "name", pack_id))),
		"author": str(cfg.get_value("pack", "author", "")),
		"description": str(cfg.get_value("pack", "description", "")),
		"api_version": api_version,
		"api_mismatch": api_version != PACK_API_VERSION,
		"download_url": str(cfg.get_value("pack", "download_url", "")),
		"folder": folder,
		"folder_name": folder.get_file(),
		"bricks_root": folder.path_join(str(cfg.get_value("pack", "bricks_dir", "bricks"))),
		"docs_root": folder.path_join(str(cfg.get_value("pack", "docs_dir", "docs"))),
		"tests_root": folder.path_join(str(cfg.get_value("pack", "tests_dir", "tests"))),
		"manifest_path": manifest_path,
		"requires_addons": requires_addons if requires_addons is Array else [],
		"requires_settings": requires_settings if requires_settings is Dictionary else {},
	}


## What a pack's [requires] section asks for that this project doesn't have,
## as readable lines ('addon "godot-xr-tools"', "setting xr/openxr/enabled = true").
## An addon counts when its folder exists and, if it is a plugin, the plugin
## is enabled. Bricks still load either way; this only warns.
static func pack_requirement_problems(pack: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for addon in pack.get("requires_addons", []):
		var folder := str(addon).strip_edges().trim_prefix("res://addons/").trim_suffix("/")
		if folder.is_empty():
			continue
		var addon_dir := "res://addons".path_join(folder)
		if not DirAccess.dir_exists_absolute(addon_dir):
			problems.append('addon "%s" (not installed)' % folder)
		elif FileAccess.file_exists(addon_dir.path_join("plugin.cfg")) and Engine.is_editor_hint() and Engine.has_singleton("EditorInterface") and not _is_plugin_enabled(folder):
			problems.append('addon "%s" (not enabled)' % folder)
	var settings: Dictionary = pack.get("requires_settings", {})
	for key in settings:
		var wanted = settings[key]
		var actual = ProjectSettings.get_setting(str(key), null)
		if actual == null or not _setting_matches(actual, wanted):
			problems.append("setting %s = %s" % [key, var_to_str(wanted)])
	return problems


## Problems for a registered pack (empty when it has none or isn't registered).
static func get_pack_requirement_problems(pack_id: String) -> Array[String]:
	ensure_scanned()
	var pack: Dictionary = _packs.get(pack_id, {})
	var problems: Array[String] = []
	for p in pack.get("requirement_problems", []):
		problems.append(str(p))
	return problems


static func _setting_matches(actual, wanted) -> bool:
	# 1 and 1.0 (or true and 1) from a hand-written manifest should still match.
	if typeof(actual) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL] and typeof(wanted) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]:
		return is_equal_approx(float(actual), float(wanted))
	return actual == wanted


static func _announced_manifests() -> Array:
	var value = Engine.get_meta(PACKS_META, [])
	if not (value is Array):
		return []
	var result: Array = []
	for item in value:
		var path := str(item)
		if not path.is_empty() and not result.has(path):
			result.append(path)
	return result


static func _announced_pack_signature() -> String:
	return "|".join(PackedStringArray(_announced_manifests()))


static func _scan_announced_packs() -> void:
	var manifests := _announced_manifests()
	_scanned_pack_signature = "|".join(PackedStringArray(manifests))
	for manifest_path in manifests:
		if not FileAccess.file_exists(manifest_path):
			# Pack folder deleted while its plugin was still loaded.
			continue
		var pack := read_pack_manifest(manifest_path)
		if pack.is_empty():
			continue
		var pack_id := str(pack["id"])
		if _packs.has(pack_id):
			var first: Dictionary = _packs[pack_id]
			_warn_once("dup_pack:" + manifest_path, "Logic Bricks: two packs use the id \"%s\" (%s and %s). Only the first is loaded; one of them must change its id." % [pack_id, first.get("folder", ""), pack.get("folder", "")])
			continue
		var problems := pack_requirement_problems(pack)
		pack["requirement_problems"] = problems
		if not problems.is_empty():
			_warn_once("requires:" + pack_id, "Logic Bricks: %s needs: %s. Its bricks are loaded but may not work." % [pack.get("name", pack_id), "; ".join(PackedStringArray(problems))])
		if bool(pack.get("api_mismatch", false)):
			_warn_once("api:" + pack_id, "Logic Bricks: %s was written for pack API %d; this Logic Bricks uses pack API %d. Some bricks may not work." % [pack.get("name", pack_id), int(pack.get("api_version", 0)), PACK_API_VERSION])
		_packs[pack_id] = pack
		var before := _bricks_by_class.size()
		_scan_dir(str(pack["bricks_root"]), pack)
		pack["brick_count"] = _bricks_by_class.size() - before
		pack["registered"] = true


static func _find_manifest_above(script_path: String) -> String:
	var dir := script_path.get_base_dir()
	while dir.begins_with("res://addons/") and dir.length() > "res://addons/".length():
		var candidate := dir.path_join(PACK_MANIFEST_FILE)
		if FileAccess.file_exists(candidate):
			return candidate
		dir = dir.get_base_dir()
	return ""


## Looked up by name so this file still parses outside the editor.
static func _is_plugin_enabled(folder_name: String) -> bool:
	if not Engine.is_editor_hint() or not Engine.has_singleton("EditorInterface"):
		return false
	var editor = Engine.get_singleton("EditorInterface")
	return editor != null and bool(editor.call("is_plugin_enabled", folder_name))


static func _warn_once(key: String, message: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(message)
