@tool
extends RefCounted

const DOC_ROOT := "res://addons/logic_bricks/documentation"

const BRICK_DOCS: Dictionary = {
	"VehiclePhysicsActuator": {"3d": "racing-games.html#vehicle-physics-3d"},
	"StatusEffectActuator": {"2d": "racing-games.html#status-effect-common", "3d": "racing-games.html#status-effect-common"},
	"StatusEffectSensor": {"2d": "racing-games.html#status-effect-trigger-common", "3d": "racing-games.html#status-effect-trigger-common"},
	"CheckpointSensor": {"3d": "racing-games.html#checkpoint-3d"},
	"RankActuator": {"2d": "racing-games.html#rank-common", "3d": "racing-games.html#rank-common"},
	"TimerActuator": {"2d": "racing-games.html#timer-common", "3d": "racing-games.html#timer-common", "ui": "racing-games.html#timer-common"},
	"TimerSensor": {"2d": "racing-games.html#timer-trigger-common", "3d": "racing-games.html#timer-trigger-common", "ui": "racing-games.html#timer-trigger-common"},
	"ANDController": {"2d": "controllers-2d.html#controller-controller-gd", "3d": "controllers-3d.html#controller-controller-gd", "ui": "controllers-ui.html#controller-controller-gd"},
	"ActuatorSensor": {"3d": "sensors-3d.html#actuator-3d"},
	"Always2DSensor": {"2d": "sensors-2d.html#always-common", "3d": "sensors-3d.html#always-common", "ui": "sensors-ui.html#always-ui"},
	"AlwaysSensor": {"2d": "sensors-2d.html#always-common", "3d": "sensors-3d.html#always-common"},
	"Animation2DActuator": {"2d": "actuators-2d.html#sprite-animation-2d"},
	"AnimationActuator": {"3d": "actuators-3d.html#animation-3d", "ui": "actuators-ui.html#animation-ui"},
	"AnimationTreeActuator": {"3d": "actuators-3d.html#animation-state-3d"},
	"AnimationTreeSensor": {"3d": "sensors-3d.html#animation-tree-3d"},
	"Audio2D2DActuator": {"2d": "actuators-2d.html#2d-audio-2d", "3d": "actuators-3d.html#2d-audio-3d", "ui": "actuators-ui.html#2d-audio-ui"},
	"Audio2DActuator": {"2d": "actuators-2d.html#2d-audio-2d", "3d": "actuators-3d.html#2d-audio-3d"},
	"AudioFXActuator": {"2d": "actuators-2d.html#audio-fx-2d", "3d": "actuators-3d.html#audio-fx-3d", "ui": "actuators-ui.html#audio-fx-ui"},
	"ButtonActuator": {"ui": "actuators-ui.html#button-ui"},
	"ButtonSensor": {"ui": "sensors-ui.html#button-ui"},
	"CameraActuator": {"3d": "actuators-3d.html#set-camera-3d"},
	"CameraZoom2DActuator": {"2d": "actuators-2d.html#camera-zoom-2d"},
	"CameraZoomActuator": {"3d": "actuators-3d.html#camera-zoom-3d"},
	"Character2DActuator": {"2d": "actuators-2d.html#character-2d-physics-2d"},
	"CharacterActuator": {"3d": "actuators-3d.html#character-physics-3d"},
	"Collision2DActuator": {"2d": "actuators-2d.html#collisions-2d"},
	"Collision2DSensor": {"2d": "sensors-2d.html#collision-2d-2d"},
	"CollisionActuator": {"3d": "actuators-3d.html#collision-3d"},
	"CollisionSensor": {"3d": "sensors-3d.html#collision-3d"},
	"Controller": {"2d": "controllers-2d.html#controller-controller-gd", "3d": "controllers-3d.html#controller-controller-gd", "ui": "controllers-ui.html#controller-controller-gd"},
	"Delay2DSensor": {"2d": "sensors-2d.html#delay-common", "3d": "sensors-3d.html#delay-common", "ui": "sensors-ui.html#delay-ui"},
	"DelaySensor": {"2d": "sensors-2d.html#delay-common", "3d": "sensors-3d.html#delay-common"},
	"EditObjectActuator": {"3d": "actuators-3d.html#edit-object-3d"},
	"FocusActuator": {"ui": "actuators-ui.html#focus-ui"},
	"Force2DActuator": {"2d": "actuators-2d.html#force-2d-2d"},
	"ForceActuator": {"3d": "actuators-3d.html#force-3d"},
	"Game2DActuator": {"2d": "actuators-2d.html#game-2d", "3d": "actuators-3d.html#game-3d"},
	"GameActuator": {"2d": "actuators-2d.html#game-2d", "3d": "actuators-3d.html#game-3d"},
	"GetTransformsActuator": {"2d": "actuators-2d.html#get-transforms-2d", "3d": "actuators-3d.html#get-transforms-3d"},
	"GetVariableActuator": {"2d": "actuators-2d.html#get-variable-2d", "3d": "actuators-3d.html#get-variable-3d", "ui": "actuators-ui.html#get-variable-ui"},
	"Gravity2DActuator": {"2d": "actuators-2d.html#gravity-2d"},
	"GravityActuator": {"3d": "actuators-3d.html#gravity-3d"},
	"HighlightActuator": {"3d": "actuators-3d.html#highlight-3d"},
	"GroupActuator": {"2d": "actuators-2d.html#group-2d", "3d": "actuators-3d.html#group-3d"},
	"HitStop2DActuator": {"2d": "actuators-2d.html#hit-stop-2d", "3d": "actuators-3d.html#hit-stop-3d"},
	"HitStopActuator": {"2d": "actuators-2d.html#hit-stop-2d", "3d": "actuators-3d.html#hit-stop-3d"},
	"Impulse2DActuator": {"2d": "actuators-2d.html#impulse-2d-2d"},
	"ImpulseActuator": {"3d": "actuators-3d.html#impulse-3d"},
	"InputMap2DSensor": {"2d": "sensors-2d.html#input-map-common", "3d": "sensors-3d.html#input-map-common", "ui": "sensors-ui.html#input-map-ui"},
	"InputMapSensor": {"2d": "sensors-2d.html#input-map-common", "3d": "sensors-3d.html#input-map-common"},
	"InteractSensor": {"3d": "sensors-3d.html#interact-3d"},
	"Jump2DActuator": {"2d": "actuators-2d.html#character-jump-2d-2d"},
	"JumpActuator": {"3d": "actuators-3d.html#character-jump-3d"},
	"Knockback2DActuator": {"2d": "actuators-2d.html#knockback-2d-2d"},
	"JoystickLookActuator": {"3d": "actuators-3d.html#joystick-look-3d"},
	"KnockbackActuator": {"3d": "actuators-3d.html#knockback-3d"},
	"LightActuator": {"3d": "actuators-3d.html#light-3d"},
	"LinearVelocity2DActuator": {"2d": "actuators-2d.html#linear-velocity-2d-2d"},
	"LinearVelocityActuator": {"3d": "actuators-3d.html#linear-velocity-3d"},
	"LocationActuator": {"3d": "actuators-3d.html#position-3d"},
	"LockOnActuator": {"3d": "actuators-3d.html#lock-on-3d"},
	"LockOnSensor": {"3d": "sensors-3d.html#lock-on-3d"},
	"ArrivedSensor": {"3d": "sensors-3d.html#arrived-3d"},
	"CursorActuator": {"2d": "actuators-2d.html#cursor-2d", "3d": "actuators-3d.html#cursor-3d", "ui": "actuators-ui.html#cursor-ui"},
	"LookAtInputActuator": {"3d": "actuators-3d.html#look-at-input-3d"},
	"LookAtMovementActuator": {"3d": "actuators-3d.html#look-at-movement-3d"},
	"Message2DActuator": {"2d": "actuators-2d.html#signal-2d", "3d": "actuators-3d.html#signal-3d"},
	"Message2DSensor": {"2d": "sensors-2d.html#signal-common", "3d": "sensors-3d.html#signal-common", "ui": "sensors-ui.html#signal-ui"},
	"MessageActuator": {"2d": "actuators-2d.html#signal-2d", "3d": "actuators-3d.html#signal-3d", "ui": "actuators-ui.html#signal-ui"},
	"MessageSensor": {"2d": "sensors-2d.html#signal-common", "3d": "sensors-3d.html#signal-common"},
	"Modulate2DActuator": {"ui": "actuators-ui.html#modulate-ui"},
	"ModulateActuator": {"ui": "actuators-ui.html#modulate-ui"},
	"Motion2DActuator": {"2d": "actuators-2d.html#position-2d"},
	"MotionActuator": {"3d": "actuators-3d.html#position-3d"},
	"Mouse2DActuator": {"2d": "actuators-2d.html#mouse-2d"},
	"Mouse2DSensor": {"2d": "sensors-2d.html#mouse-common", "3d": "sensors-3d.html#mouse-common"},
	"MouseActuator": {"3d": "actuators-3d.html#mouse-3d"},
	"MouseSensor": {"2d": "sensors-2d.html#mouse-common", "3d": "sensors-3d.html#mouse-common", "ui": "sensors-ui.html#mouse-ui"},
	"MoveTowards2DActuator": {"2d": "actuators-2d.html#steering-2d"},
	"MoveTowardsActuator": {"3d": "actuators-3d.html#steering-3d"},
	"Movement2DSensor": {"2d": "sensors-2d.html#movement-2d-2d"},
	"MovementSensor": {"3d": "sensors-3d.html#movement-3d"},
	"Music2DActuator": {"2d": "actuators-2d.html#music-2d", "3d": "actuators-3d.html#music-3d"},
	"MusicActuator": {"2d": "actuators-2d.html#music-2d", "3d": "actuators-3d.html#music-3d", "ui": "actuators-ui.html#music-ui"},
	"ObjectFlash2DActuator": {"2d": "actuators-2d.html#object-flash-2d"},
	"ObjectFlashActuator": {"3d": "actuators-3d.html#object-flash-3d"},
	"ObjectPoolActuator": {"3d": "actuators-3d.html#object-pool-3d"},
	"ObjectShake2DActuator": {"2d": "actuators-2d.html#object-shake-2d"},
	"ObjectShakeActuator": {"3d": "actuators-3d.html#object-shake-3d"},
	"Parent2DActuator": {"2d": "actuators-2d.html#parent-2d"},
	"ParentActuator": {"3d": "actuators-3d.html#parent-3d"},
	"ParticlesActuator": {"2d": "actuators-2d.html#particles-2d", "3d": "actuators-3d.html#particles-3d"},
	"Physics2DSensor": {"2d": "sensors-2d.html#physics-2d-2d"},
	"PhysicsActuator": {"3d": "actuators-3d.html#physics-3d"},
	"PhysicsSensor": {"3d": "sensors-3d.html#physics-3d"},
	"PopupActuator": {"ui": "actuators-ui.html#popup-ui"},
	"Position2DActuator": {"2d": "actuators-2d.html#position-2d"},
	"PositionActuator": {"3d": "actuators-3d.html#position-3d"},
	"Preload2DActuator": {"2d": "actuators-2d.html#preload-2d", "3d": "actuators-3d.html#preload-3d"},
	"PreloadActuator": {"2d": "actuators-2d.html#preload-2d", "3d": "actuators-3d.html#preload-3d"},
	"ProgressBar2DActuator": {"ui": "actuators-ui.html#progress-bar-ui"},
	"ProgressBarActuator": {"ui": "actuators-ui.html#progress-bar-ui"},
	"Property2DActuator": {"2d": "actuators-2d.html#property-2d", "3d": "actuators-3d.html#property-3d"},
	"PropertyActuator": {"2d": "actuators-2d.html#property-2d", "3d": "actuators-3d.html#property-3d", "ui": "actuators-ui.html#property-ui"},
	"Proximity2DSensor": {"2d": "sensors-2d.html#proximity-2d-2d"},
	"ProximitySensor": {"3d": "sensors-3d.html#proximity-3d"},
	"Random2DActuator": {"2d": "actuators-2d.html#random-2d", "3d": "actuators-3d.html#random-3d"},
	"Random2DSensor": {"2d": "sensors-2d.html#random-common", "3d": "sensors-3d.html#random-common", "ui": "sensors-ui.html#random-ui"},
	"RandomActuator": {"2d": "actuators-2d.html#random-2d", "3d": "actuators-3d.html#random-3d"},
	"RandomSensor": {"2d": "sensors-2d.html#random-common", "3d": "sensors-3d.html#random-common"},
	"Raycast2DSensor": {"2d": "sensors-2d.html#raycast-2d-2d"},
	"RaycastSensor": {"3d": "sensors-3d.html#raycast-3d"},
	"RememberActuator": {"2d": "actuators-2d.html#remember-2d", "3d": "actuators-3d.html#remember-3d", "ui": "actuators-ui.html#remember-ui"},
	"RememberedSensor": {"2d": "sensors-2d.html#remembered-common", "3d": "sensors-3d.html#remembered-common", "ui": "sensors-ui.html#remembered-ui"},
	"RotateTowards2DActuator": {"2d": "actuators-2d.html#rotate-towards-2d"},
	"RotateTowardsActuator": {"3d": "actuators-3d.html#rotate-towards-3d"},
	"Rotation2DActuator": {"2d": "actuators-2d.html#rotation-2d"},
	"RotationActuator": {"3d": "actuators-3d.html#rotation-3d"},
	"Rumble2DActuator": {"2d": "actuators-2d.html#rumble-2d", "3d": "actuators-3d.html#rumble-3d"},
	"RumbleActuator": {"2d": "actuators-2d.html#rumble-2d", "3d": "actuators-3d.html#rumble-3d"},
	"SaveGameActuator": {"3d": "actuators-3d.html#save-load-3d"},
	"SaveLoad2DActuator": {"2d": "actuators-2d.html#save-load-2d"},
	"SaveLoadActuator": {"3d": "actuators-3d.html#save-load-3d"},
	"Scale2DActuator": {"2d": "actuators-2d.html#scale-2d"},
	"ScaleActuator": {"3d": "actuators-3d.html#set-transforms-3d"},
	"Scene2DActuator": {"2d": "actuators-2d.html#scene-2d", "3d": "actuators-3d.html#scene-3d"},
	"SceneActuator": {"2d": "actuators-2d.html#scene-2d", "3d": "actuators-3d.html#scene-3d"},
	"ScreenFlash2DActuator": {"2d": "actuators-2d.html#screen-flash-2d", "3d": "actuators-3d.html#screen-flash-3d", "ui": "actuators-ui.html#screen-flash-ui"},
	"ScreenFlashActuator": {"2d": "actuators-2d.html#screen-flash-2d", "3d": "actuators-3d.html#screen-flash-3d"},
	"ScreenShake2DActuator": {"2d": "actuators-2d.html#camera-shake-2d"},
	"ScreenShakeActuator": {"3d": "actuators-3d.html#screen-shake-3d"},
	"ScriptController": {"2d": "controllers-2d.html#script-controller-script-controller-gd", "3d": "controllers-3d.html#script-controller-script-controller-gd", "ui": "controllers-ui.html#script-controller-script-controller-gd"},
	"ScrollActuator": {"ui": "actuators-ui.html#scroll-ui"},
	"Set2DCameraActuator": {"2d": "actuators-2d.html#set-camera-2d"},
	"SetCamera2DActuator": {"2d": "actuators-2d.html#set-camera-2d"},
	"SetCameraActuator": {"3d": "actuators-3d.html#set-camera-3d"},
	"ShaderParamActuator": {"2d": "actuators-2d.html#property-2d", "3d": "actuators-3d.html#property-3d"},
	"SliderActuator": {"ui": "actuators-ui.html#slider-ui"},
	"SmoothFollowCamera2DActuator": {"2d": "actuators-2d.html#smooth-follow-camera-2d"},
	"SmoothFollowCameraActuator": {"3d": "actuators-3d.html#smooth-follow-camera-3d"},
	"SoftBodyPointForceActuator": {"3d": "actuators-3d.html#soft-body-point-force-3d"},
	"SoftBodyPointImpulseActuator": {"3d": "actuators-3d.html#soft-body-point-impulse-3d"},
	"SoundActuator": {"3d": "actuators-3d.html#3d-audio-3d"},
	"SplitScreen2DActuator": {"2d": "actuators-2d.html#split-screen-2d"},
	"SplitScreenActuator": {"3d": "actuators-3d.html#split-screen-3d"},
	"SpriteAnimation2DActuator": {"2d": "actuators-2d.html#sprite-animation-2d"},
	"SpriteFramesActuator": {"3d": "actuators-3d.html#sprite-frames-3d"},
	"State2DActuator": {"2d": "actuators-2d.html#state-2d", "3d": "actuators-3d.html#state-3d"},
	"StateActuator": {"2d": "actuators-2d.html#state-2d", "3d": "actuators-3d.html#state-3d", "ui": "actuators-ui.html#state-ui"},
	"SurfaceAttachmentActuator": {"2d": "actuators-2d.html#surface-attachment-2d", "3d": "actuators-3d.html#surface-attachment-3d"},
	"TabActuator": {"ui": "actuators-ui.html#tab-ui"},
	"Teleport2DActuator": {"2d": "actuators-2d.html#teleport-2d-2d"},
	"TeleportActuator": {"3d": "actuators-3d.html#teleport-3d"},
	"Text2DActuator": {"ui": "actuators-ui.html#text-ui"},
	"TextActuator": {"ui": "actuators-ui.html#text-ui"},
	"ThirdPersonCameraActuator": {"3d": "actuators-3d.html#3rd-person-camera-3d"},
	"TorqueActuator": {"3d": "actuators-3d.html#torque-3d"},
	"TransformsActuator": {"2d": "actuators-2d.html#set-transforms-2d", "3d": "actuators-3d.html#set-transforms-3d"},
	"Tween2DActuator": {"2d": "actuators-2d.html#tween-animation-2d"},
	"TweenActuator": {"ui": "actuators-ui.html#tween-ui"},
	"UIAlwaysSensor": {"ui": "sensors-ui.html#always-ui"},
	"UIAudio2DActuator": {"ui": "actuators-ui.html#2d-audio-ui"},
	"UIButtonActuator": {"ui": "actuators-ui.html#button-ui"},
	"UIButtonSensor": {"ui": "sensors-ui.html#button-ui"},
	"UIDelaySensor": {"ui": "sensors-ui.html#delay-ui"},
	"UIFocusActuator": {"ui": "actuators-ui.html#focus-ui"},
	"UIInputMapSensor": {"ui": "sensors-ui.html#input-map-ui"},
	"UIMessageSensor": {"ui": "sensors-ui.html#signal-ui"},
	"UIModulateActuator": {"ui": "actuators-ui.html#modulate-ui"},
	"UIPopupActuator": {"ui": "actuators-ui.html#popup-ui"},
	"UIProgressBarActuator": {"ui": "actuators-ui.html#progress-bar-ui"},
	"UIRandomSensor": {"ui": "sensors-ui.html#random-ui"},
	"UIScreenFlashActuator": {"ui": "actuators-ui.html#screen-flash-ui"},
	"UIScrollActuator": {"ui": "actuators-ui.html#scroll-ui"},
	"UISliderActuator": {"ui": "actuators-ui.html#slider-ui"},
	"UITabActuator": {"ui": "actuators-ui.html#tab-ui"},
	"UITextActuator": {"ui": "actuators-ui.html#text-ui"},
	"UITweenActuator": {"ui": "actuators-ui.html#tween-ui"},
	"UIVariableSensor": {"ui": "sensors-ui.html#variable-ui"},
	"UIVisibilityActuator": {"ui": "actuators-ui.html#visibility-ui"},
	"UIWindowActuator": {"ui": "actuators-ui.html#window-ui"},
	"Variable2DActuator": {"2d": "actuators-2d.html#modify-variable-2d", "3d": "actuators-3d.html#modify-variable-3d"},
	"Variable2DSensor": {"2d": "sensors-2d.html#compare-variable-common", "3d": "sensors-3d.html#compare-variable-common"},
	"VariableActuator": {"2d": "actuators-2d.html#modify-variable-2d", "3d": "actuators-3d.html#modify-variable-3d", "ui": "actuators-ui.html#modify-variable-ui"},
	"VariableSensor": {"2d": "sensors-2d.html#compare-variable-common", "3d": "sensors-3d.html#compare-variable-common", "ui": "sensors-ui.html#compare-variable-ui"},
	"Visibility2DActuator": {"2d": "actuators-2d.html#visibility-2d", "3d": "actuators-3d.html#visibility-3d", "ui": "actuators-ui.html#visibility-ui"},
	"VisibilityActuator": {"2d": "actuators-2d.html#visibility-2d", "3d": "actuators-3d.html#visibility-3d"},
	"WaypointPath2DActuator": {"2d": "actuators-2d.html#waypoint-path-2d"},
	"WaypointPathActuator": {"3d": "actuators-3d.html#waypoint-path-3d"},
	"WindowActuator": {"ui": "actuators-ui.html#window-ui"},
}

static func open_home() -> void:
	_open_local_page("index.html")

static func open_brick(brick_class: String, domain: String) -> void:
	# Pack bricks ("pack_id:Class") open the pack's own page when it has one:
	# <pack>/<docs_dir>/<local_class_snake>.html.
	if brick_class.contains(":"):
		_open_pack_brick_page(brick_class)
		return
	var entries: Dictionary = BRICK_DOCS.get(brick_class, {})
	var relative_path: String = str(entries.get(domain, ""))
	if relative_path.is_empty():
		for fallback_domain in ["3d", "2d", "ui"]:
			if entries.has(fallback_domain):
				relative_path = str(entries[fallback_domain])
				break
	if relative_path.is_empty():
		relative_path = "brick-reference.html"
	_open_local_page(relative_path)

static func _open_pack_brick_page(brick_class: String) -> void:
	var registry = load("res://addons/logic_bricks/core/brick_registry.gd")
	var info: Dictionary = registry.get_brick_info(brick_class)
	var pack: Dictionary = registry.get_pack_for_script(str(info.get("script_path", "")))
	var local_class := str(info.get("local_class", brick_class.get_slice(":", 1)))
	if not pack.is_empty():
		var page := str(pack.get("docs_root", "")).path_join(local_class.to_snake_case() + ".html")
		if FileAccess.file_exists(page):
			var err: int = OS.shell_open(_file_url(ProjectSettings.globalize_path(page).replace("\\", "/")))
			if err == OK:
				return
	# No page from the pack: build one from what the brick says about itself
	# (description and tooltips), so every pack brick has some documentation.
	var generated := write_generated_pack_page(brick_class)
	if not generated.is_empty():
		OS.shell_open(_file_url(ProjectSettings.globalize_path(generated).replace("\\", "/")))
		return
	_open_local_page("brick-reference.html")


## Writes user://logic_bricks_pack_docs/<pack>__<Class>.html for a pack brick
## with no page of its own: the brick's description, each setting with its
## tooltip, and where the pack comes from. Returns its path ("" on failure).
static func write_generated_pack_page(brick_class: String) -> String:
	var registry = load("res://addons/logic_bricks/core/brick_registry.gd")
	var info: Dictionary = registry.get_brick_info(brick_class)
	var script_path := str(info.get("script_path", ""))
	if script_path.is_empty():
		return ""
	var script = load(script_path)
	var brick = script.new() if script != null and script.can_instantiate() else null
	if brick == null:
		return ""
	var tooltips: Dictionary = brick.get_tooltip_definitions() if brick.has_method("get_tooltip_definitions") else {}
	var description := str(info.get("description", ""))
	if description.is_empty():
		description = str(tooltips.get("_description", ""))
	var kind: String = str({"sensor": "Trigger", "controller": "Gate", "actuator": "Action"}.get(str(info.get("type", "")), "Brick"))
	var html := PackedStringArray()
	html.append("<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">")
	html.append("<title>%s - %s</title>" % [_html(str(info.get("name", ""))), _html(str(info.get("pack_name", "")))])
	html.append("<style>:root{color-scheme:light dark;--bg:#fff;--fg:#1d1d22;--muted:#666;--line:#ddd}@media (prefers-color-scheme:dark){:root{--bg:#141418;--fg:#e9e9ee;--muted:#9a9aa5;--line:#2c2c34}}")
	html.append("body{font-family:system-ui,sans-serif;max-width:44rem;margin:2rem auto;padding:0 1rem;line-height:1.55;background:var(--bg);color:var(--fg)}.meta{color:var(--muted);font-size:.9rem}dt{font-weight:600;margin-top:1rem}dd{margin:.2rem 0 0 0;white-space:pre-line}.note{border-top:1px solid var(--line);margin-top:2rem;padding-top:1rem;color:var(--muted);font-size:.85rem}</style></head><body>")
	var author := str(info.get("pack_author", ""))
	html.append("<p class=\"meta\">%s · %s%s</p>" % [_html(kind), _html(str(info.get("pack_name", ""))), (" by " + _html(author)) if not author.is_empty() else ""])
	html.append("<h1>%s</h1>" % _html(str(info.get("name", ""))))
	html.append("<p style=\"white-space:pre-line\">%s</p>" % _html(description if not description.is_empty() else "This brick has no description yet."))
	var defs: Array = brick.get_property_definitions()
	var rows := PackedStringArray()
	for d in defs:
		if not (d is Dictionary) or int(d.get("type", TYPE_NIL)) == TYPE_NIL:
			continue
		var prop := str(d.get("name", ""))
		rows.append("<dt>%s</dt><dd>%s</dd>" % [_html(prop.capitalize()), _html(str(tooltips.get(prop, "")))])
	if not rows.is_empty():
		html.append("<h2>Settings</h2><dl>%s</dl>" % "".join(rows))
	var url := str(info.get("pack_url", ""))
	html.append("<p class=\"note\">This page was made by Logic Bricks from the brick's own descriptions, because the %s pack has no page for it.%s</p>" % [_html(str(info.get("pack_name", ""))), (" Pack: <a href=\"%s\">%s</a>" % [_html(url), _html(url)]) if url.begins_with("http") else ""])
	html.append("</body></html>")
	var dir := "user://logic_bricks_pack_docs"
	DirAccess.make_dir_recursive_absolute(dir)
	var out := dir.path_join(registry.class_to_identifier(brick_class) + ".html")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string("\n".join(html))
	f.close()
	return out


static func _html(text: String) -> String:
	return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")


static func _open_local_page(relative_path: String) -> void:
	var anchor: String = ""
	var file_part: String = relative_path
	var hash_pos: int = relative_path.find("#")
	if hash_pos >= 0:
		file_part = relative_path.substr(0, hash_pos)
		anchor = relative_path.substr(hash_pos)

	var local_path: String = ProjectSettings.globalize_path(DOC_ROOT.path_join(file_part)).replace("\\", "/")
	var target_url: String = _file_url(local_path) + anchor

	# Some desktop file handlers drop a URL fragment when OS.shell_open() is
	# given file:///page.html#section directly. Use a tiny local redirect page
	# when deep-linking so the browser itself applies the fragment reliably.
	var open_url: String = target_url
	if not anchor.is_empty():
		var redirect_path: String = ProjectSettings.globalize_path("user://logic_bricks_doc_jump.html").replace("\\", "/")
		var redirect_file: FileAccess = FileAccess.open(redirect_path, FileAccess.WRITE)
		if redirect_file:
			var escaped_target: String = target_url.replace("&", "&amp;").replace("\"", "&quot;").replace("<", "&lt;").replace(">", "&gt;")
			redirect_file.store_string("<!doctype html><html><head><meta charset=\"utf-8\"><meta http-equiv=\"refresh\" content=\"0; url=" + escaped_target + "\"></head><body><p>Opening Logic Bricks documentation...</p><p><a href=\"" + escaped_target + "\">Continue</a></p></body></html>")
			redirect_file.close()
			open_url = _file_url(redirect_path)

	var err: int = OS.shell_open(open_url)
	if err != OK:
		push_warning("Logic Bricks: Could not open documentation: %s" % open_url)


static func _file_url(local_path: String) -> String:
	var encoded_path: String = local_path.replace("%", "%25").replace(" ", "%20").replace("#", "%23").replace("\"", "%22")
	var url: String = "file://"
	if not encoded_path.begins_with("/"):
		url += "/"
	return url + encoded_path

