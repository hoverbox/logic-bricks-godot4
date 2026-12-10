extends RefCounted

## LBKart: the driving model behind the Vehicle Physics action (kart racing).
##
## The physics body is a CharacterBody3D. It only turns left and right, so it
## stays upright and never tips over. The Facing Node (the kart's mesh) is what
## tilts to match the ground, leans into drifts and spins when hit, the same
## way Lock-On only turns the mesh.
##
## The state of each kart (speed, drift, charge) is kept as metadata on the
## body, so the Drift trigger, cameras, Follow Path and Race bricks can read it.
##
## Generated scripts use this file as:
##     const LBKart = preload("res://addons/logic_bricks/runtime/kart.gd")
##     LBKart.drive(self, delta, {"max_speed": 20.0, ...})   # every physics frame
##     speed = LBKart.speed(self)
##
## Inputs come from Input Map actions, or from Path Follow when an AI drives
## (it calls set_ai_input() every frame), so AI karts drive by the same rules
## as the player.

const LBStatus = preload("res://addons/logic_bricks/runtime/status_effect.gd")
const LBRank = preload("res://addons/logic_bricks/runtime/rank.gd")
const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")

const STATE_META := "_lb_kart"
const AI_META := "_lb_kart_ai"
const SURFACE_META := "_lb_kart_surface"

## Defaults for every setting drive() reads (the brick's fields).
const DEFAULTS := {
	"accelerate_action": "ui_up", "brake_action": "ui_down",
	"steer_left_action": "ui_left", "steer_right_action": "ui_right",
	"drift_action": "", "enabled": true,
	"max_speed": 20.0, "acceleration": 12.0, "brake": 30.0, "coast_friction": 4.8, "reverse_speed": 6.0,
	"turn_rate": 100.0, "grip": 8.0, "gravity": 30.0, "forward_axis": "-z",
	"hop": 4.0, "drift_min_speed": 6.0, "drift_tight": 1.4, "drift_wide": 0.5,
	"drift_grip": 0.35, "charge_time": 0.8, "mini_turbo": true,
	"turbo_strength": 0.35, "turbo_time": 0.5,
	"facing_node": "", "align_to_ground": true, "tilt_speed": 8.0, "drift_lean": 20.0,
	"spark_nodes": "", "spark_color_1": Color(0.3, 0.6, 1.0), "spark_color_2": Color(1.0, 0.55, 0.1),
	"spark_color_3": Color(0.85, 0.3, 1.0),
}


# --- State --------------------------------------------------------------------

static func state(node: Object) -> Dictionary:
	if not node.has_meta(STATE_META):
		node.set_meta(STATE_META, {
			"speed": 0.0, "drifting": false, "drift_dir": 0, "drift_time": 0.0,
			"drift_pending": false, "charge": 0, "boost_releases": 0, "last_boost_level": 0,
			"max_speed": 20.0, "spin_angle": 0.0, "mesh_rest": null, "ground_normal": Vector3.UP,
			"on_floor": false, "warned": false,
		})
	return node.get_meta(STATE_META)


static func is_kart(node: Object) -> bool:
	return is_instance_valid(node) and node.has_meta(STATE_META)


## Forward speed in units per second (negative while reversing).
static func speed(node: Object) -> float:
	return float(state(node)["speed"]) if is_kart(node) else 0.0


## Speed as a fraction of the kart's top speed (0 to 1, can go over 1 while boosting).
static func speed_ratio(node: Object) -> float:
	if not is_kart(node):
		return 0.0
	var s := state(node)
	return absf(float(s["speed"])) / maxf(0.01, float(s["max_speed"]))


static func is_drifting(node: Object) -> bool:
	return is_kart(node) and bool(state(node)["drifting"])


## Mini-turbo charge while drifting: 0 (not charged yet) to 3.
static func charge_level(node: Object) -> int:
	return int(state(node)["charge"]) if is_kart(node) else 0


## How many times a drift has been let go with a charge (for the Drift trigger).
static func boost_release_count(node: Object) -> int:
	return int(state(node)["boost_releases"]) if is_kart(node) else 0


static func last_boost_level(node: Object) -> int:
	return int(state(node)["last_boost_level"]) if is_kart(node) else 0


## Stop the kart (after a respawn): no speed, no drift.
static func stop(node: Object) -> void:
	if not is_kart(node):
		return
	var s := state(node)
	s["speed"] = 0.0
	_end_drift(node, s, false)
	if node is CharacterBody3D:
		(node as CharacterBody3D).velocity = Vector3.ZERO


# --- Inputs -------------------------------------------------------------------

## Follow Path drives the kart through this, every frame.
## throttle: -1 (reverse) to 1, steer: -1 (left) to 1 (right),
## speed_scale: top speed multiplier (rubber-banding, speed variation).
static func set_ai_input(node: Object, throttle: float, steer: float, speed_scale: float = 1.0, drift: bool = false) -> void:
	node.set_meta(AI_META, {"throttle": throttle, "steer": steer, "speed_scale": speed_scale, "drift": drift, "frame": Engine.get_physics_frames()})


static func is_ai_driven(node: Object) -> bool:
	if not node.has_meta(AI_META):
		return false
	return Engine.get_physics_frames() - int(node.get_meta(AI_META).get("frame", -10)) <= 2


static func _action_strength(action: String) -> float:
	if action.is_empty() or not InputMap.has_action(action):
		return 0.0
	return Input.get_action_strength(action)


static func _read_inputs(node: Object, cfg: Dictionary) -> Dictionary:
	if is_ai_driven(node):
		var ai: Dictionary = node.get_meta(AI_META)
		return {"throttle": clampf(float(ai["throttle"]), -1.0, 1.0), "steer": clampf(float(ai["steer"]), -1.0, 1.0),
			"drift_pressed": false, "drift_held": bool(ai.get("drift", false)), "speed_scale": float(ai.get("speed_scale", 1.0))}
	var drift_action := str(cfg["drift_action"])
	var has_drift := not drift_action.is_empty() and InputMap.has_action(drift_action)
	return {
		"throttle": _action_strength(str(cfg["accelerate_action"])) - _action_strength(str(cfg["brake_action"])),
		"steer": _action_strength(str(cfg["steer_right_action"])) - _action_strength(str(cfg["steer_left_action"])),
		"drift_pressed": has_drift and Input.is_action_just_pressed(drift_action),
		"drift_held": has_drift and Input.is_action_pressed(drift_action),
		"speed_scale": 1.0,
	}


# --- Surfaces -----------------------------------------------------------------

## Surface Check tells the kart what it is driving on (grass slows, dirt slides).
## Lasts for this physics frame and the next.
static func set_surface(node: Object, speed_multiplier: float, grip_multiplier: float) -> void:
	node.set_meta(SURFACE_META, {"speed": speed_multiplier, "grip": grip_multiplier, "frame": Engine.get_physics_frames()})


## True when the floor under this CharacterBody3D (or one of its parents) is in the group.
static func floor_in_group(body: Object, group: String) -> bool:
	if not body is CharacterBody3D or group.is_empty():
		return false
	var b := body as CharacterBody3D
	for i in b.get_slide_collision_count():
		var col := b.get_slide_collision(i)
		if col == null or col.get_normal().dot(b.up_direction) <= cos(b.floor_max_angle):
			continue
		var hit = col.get_collider()
		var depth := 0
		while hit is Node and depth < 4:
			if (hit as Node).is_in_group(group):
				return true
			hit = (hit as Node).get_parent()
			depth += 1
	return false


static func _surface(node: Object) -> Dictionary:
	if node.has_meta(SURFACE_META):
		var surf: Dictionary = node.get_meta(SURFACE_META)
		if Engine.get_physics_frames() - int(surf.get("frame", -10)) <= 1:
			return surf
	return {"speed": 1.0, "grip": 1.0}


# --- Driving ------------------------------------------------------------------

static func _forward(body: Node3D, forward_axis: String) -> Vector3:
	var b := body.global_basis
	var dir: Vector3
	match forward_axis.to_lower().replace(" ", "_").split("_")[0].strip_edges():
		"+z":
			dir = b.z
		"+x":
			dir = b.x
		"-x":
			dir = -b.x
		_:
			dir = -b.z
	dir.y = 0.0
	return dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD


## One physics frame of driving. cfg holds the brick's settings (see DEFAULTS).
static func drive(node: Node, delta: float, cfg: Dictionary) -> void:
	var s := state(node)
	if not node is CharacterBody3D:
		if not s["warned"]:
			s["warned"] = true
			push_warning("Vehicle Physics: '%s' must be a CharacterBody3D." % node.name)
		return
	for key in DEFAULTS:
		if not cfg.has(key):
			cfg[key] = DEFAULTS[key]
	var body := node as CharacterBody3D
	delta = maxf(delta, 0.0)
	LBStatus.update(body, delta)

	var inputs := _read_inputs(body, cfg)
	var throttle: float = inputs["throttle"]
	var steer: float = inputs["steer"]
	var locked := not bool(cfg["enabled"])  # Can Drive off: e.g. until a countdown ends
	var spinning := LBStatus.is_active(body, "stunned")
	if locked or spinning:
		throttle = 0.0
		steer = 0.0
		inputs["drift_pressed"] = false
		inputs["drift_held"] = false

	var on_floor := body.is_on_floor()
	var surface := _surface(body)
	var max_forward := float(cfg["max_speed"]) * float(surface["speed"]) * float(inputs["speed_scale"])
	if LBStatus.is_active(body, "speed_up"):
		max_forward *= 1.0 + LBStatus.strength(body, "speed_up")
	if LBStatus.is_active(body, "slow_down"):
		max_forward *= maxf(0.0, 1.0 - LBStatus.strength(body, "slow_down"))
	s["max_speed"] = float(cfg["max_speed"])
	s["forward_axis"] = str(cfg["forward_axis"]).to_lower().replace(" ", "_").split("_")[0].strip_edges()
	var accel := float(cfg["acceleration"])
	var brake := float(cfg["brake"])
	var spd := float(s["speed"])

	# Gas, brake and reverse
	if LBStatus.is_active(body, "speed_up") and not spinning:
		spd = move_toward(spd, max_forward, accel * 4.0 * delta)
	elif throttle > 0.01:
		if spd < 0.0:
			spd = move_toward(spd, 0.0, brake * delta)
		else:
			spd = move_toward(spd, max_forward * throttle, accel * delta)
	elif throttle < -0.01:
		if spd > 0.1:
			spd = move_toward(spd, 0.0, brake * delta)
		else:
			spd = move_toward(spd, -float(cfg["reverse_speed"]) * -throttle, accel * 0.6 * delta)
	else:
		# No pedal: roll to a stop at Coast Friction (spinning out stops harder).
		var coast := maxf(0.0, float(cfg["coast_friction"]))
		spd = move_toward(spd, 0.0, (maxf(brake * 0.5, coast) if spinning else coast) * delta)
	if spd > max_forward:
		spd = move_toward(spd, max_forward, brake * delta)  # off the boost, onto grass

	# Drift: hop on press; steering while it's held starts the drift.
	var drift_on := not str(cfg["drift_action"]).is_empty() or is_ai_driven(body)
	if drift_on:
		if inputs["drift_pressed"] and on_floor:
			body.velocity.y = float(cfg["hop"])
			on_floor = false
			s["drift_pending"] = true
		if not inputs["drift_held"]:
			s["drift_pending"] = false
			if s["drifting"]:
				_end_drift(body, s, bool(cfg["mini_turbo"]), float(cfg["turbo_strength"]), float(cfg["turbo_time"]))
		elif s["drift_pending"] and absf(steer) > 0.3 and spd >= float(cfg["drift_min_speed"]):
			s["drift_pending"] = false
			s["drifting"] = true
			s["drift_dir"] = 1 if steer > 0.0 else -1
			s["drift_time"] = 0.0
			s["charge"] = 0
	if s["drifting"] and (spd < float(cfg["drift_min_speed"]) * 0.5 or spinning or locked):
		_end_drift(body, s, false)

	# Steering
	var steer_amount := steer
	if s["drifting"]:
		var into := clampf(steer * float(s["drift_dir"]), -1.0, 1.0)
		var turn_scale := lerpf(float(cfg["drift_wide"]), float(cfg["drift_tight"]), (into + 1.0) * 0.5)
		steer_amount = float(s["drift_dir"]) * turn_scale
		var charge_rate := lerpf(0.5, 1.5, (into + 1.0) * 0.5)
		s["drift_time"] = float(s["drift_time"]) + delta * charge_rate
		var charge_time := maxf(0.05, float(cfg["charge_time"]))
		s["charge"] = clampi(int(float(s["drift_time"]) / charge_time), 0, 3)
	var speed_factor := clampf(absf(spd) / maxf(0.1, float(cfg["max_speed"]) * 0.25), 0.0, 1.0)
	var yaw := -steer_amount * deg_to_rad(float(cfg["turn_rate"])) * speed_factor * delta
	if spd < -0.1:
		yaw = -yaw
	if not on_floor:
		yaw *= 0.6
	body.global_rotation.y += yaw

	# Velocity: slide toward the way the kart points (grip)
	var forward := _forward(body, str(cfg["forward_axis"]))
	var grip := float(cfg["grip"]) * float(surface["grip"])
	if s["drifting"]:
		grip *= float(cfg["drift_grip"])
	if spinning:
		grip *= 0.3
	var hvel := Vector3(body.velocity.x, 0.0, body.velocity.z)
	hvel = hvel.lerp(forward * spd, 1.0 - exp(-maxf(grip, 0.0) * delta))
	body.velocity.x = hvel.x
	body.velocity.z = hvel.z
	if on_floor and body.velocity.y <= 0.0:
		body.velocity.y = -0.5  # keep touching the ground
	else:
		body.velocity.y -= float(cfg["gravity"]) * delta
	body.floor_snap_length = maxf(body.floor_snap_length, 0.5)
	body.move_and_slide()

	# Hitting a wall costs speed
	if body.is_on_wall():
		var real_forward := body.get_real_velocity().dot(forward)
		if spd > 0.0:
			spd = minf(spd, maxf(real_forward, 0.0) + 1.0)
		elif spd < 0.0:
			spd = maxf(spd, minf(real_forward, 0.0) - 1.0)
	s["speed"] = spd
	s["on_floor"] = body.is_on_floor()

	_update_mesh(body, s, cfg, delta, spinning)
	_update_sparks(body, s, cfg)


static func _end_drift(node: Object, s: Dictionary, give_boost: bool, strength: float = 0.35, time_per_level: float = 0.5) -> void:
	var level := int(s["charge"])
	s["drifting"] = false
	s["drift_pending"] = false
	s["drift_time"] = 0.0
	s["charge"] = 0
	if give_boost and level >= 1:
		s["boost_releases"] = int(s["boost_releases"]) + 1
		s["last_boost_level"] = level
		LBStatus.apply(node, "speed_up", time_per_level * level, strength, "refresh")


# --- Look: mesh tilt, drift lean, spin, sparks ---------------------------------

static func find_facing(node: Node, facing_name: String) -> Node3D:
	if facing_name.is_empty():
		return null
	var found := node.find_child(facing_name, true, false)
	return found if found is Node3D and found != node else null


static func _update_mesh(body: CharacterBody3D, s: Dictionary, cfg: Dictionary, delta: float, spinning: bool) -> void:
	var mesh := find_facing(body, str(cfg["facing_node"]))
	if mesh == null:
		return
	if s["mesh_rest"] == null or not s.has("mesh_rest_node") or s["mesh_rest_node"] != mesh.get_instance_id():
		s["mesh_rest"] = mesh.transform.basis
		s["mesh_rest_node"] = mesh.get_instance_id()
	var normal := Vector3.UP
	if bool(cfg["align_to_ground"]) and body.is_on_floor():
		normal = body.get_floor_normal()
	s["ground_normal"] = (s["ground_normal"] as Vector3).slerp(normal, 1.0 - exp(-float(cfg["tilt_speed"]) * delta)).normalized()
	if spinning:
		s["spin_angle"] = fmod(float(s["spin_angle"]) + TAU * 2.0 * delta, TAU)
	else:
		var angle := float(s["spin_angle"])
		s["spin_angle"] = 0.0 if absf(angle) < 0.01 else lerp_angle(angle, 0.0, 1.0 - exp(-10.0 * delta))
	var lean := deg_to_rad(float(cfg["drift_lean"])) * float(s["drift_dir"]) if s["drifting"] else 0.0
	var tilt := Basis(Quaternion(Vector3.UP, s["ground_normal"]))
	var turn := Basis(Vector3.UP, -lean + float(s["spin_angle"]))
	var parent_basis: Basis = (mesh.get_parent() as Node3D).global_basis if mesh.get_parent() is Node3D else Basis()
	var body_yaw := Basis(Vector3.UP, body.global_rotation.y)
	var wanted: Basis = tilt * body_yaw * turn * (body.global_basis.orthonormalized().inverse() * parent_basis.orthonormalized()) * (s["mesh_rest"] as Basis)
	mesh.global_basis = wanted.orthonormalized().scaled(mesh.global_basis.get_scale())


static func _update_sparks(body: Node, s: Dictionary, cfg: Dictionary) -> void:
	var names := str(cfg["spark_nodes"])
	if names.strip_edges().is_empty():
		return
	var level := int(s["charge"]) if s["drifting"] else 0
	var color: Color = cfg["spark_color_%d" % clampi(level, 1, 3)]
	for raw in names.split(",", false):
		var spark := body.find_child(raw.strip_edges(), true, false)
		if spark == null:
			continue
		if "emitting" in spark:
			spark.set("emitting", level >= 1)
		if level >= 1:
			set_particle_color(spark, color)


## Colour a GPUParticles/CPUParticles node (its material is made unique once).
static func set_particle_color(spark: Node, color: Color) -> void:
	if spark is CPUParticles3D or spark is CPUParticles2D:
		spark.set("color", color)
	elif spark is GPUParticles3D or spark is GPUParticles2D:
		var material = spark.get("process_material")
		if material is ParticleProcessMaterial:
			if not spark.has_meta("_lb_unique_material"):
				material = material.duplicate()
				spark.set("process_material", material)
				spark.set_meta("_lb_unique_material", true)
			(material as ParticleProcessMaterial).color = color


# --- Cameras: FOV by speed and Look Behind --------------------------------------

## Before a camera brick moves the camera: undo last frame's Look Behind, so the
## camera's own smoothing continues from where it really was.
static func camera_before(camera: Node3D) -> void:
	if camera and camera.has_meta("_lb_look_behind_saved"):
		camera.global_transform = camera.get_meta("_lb_look_behind_saved")
		camera.remove_meta("_lb_look_behind_saved")


## After a camera brick moves the camera: widen the field of view with speed,
## and swing it to the front while the Look Behind action is held.
## extra_fov: degrees added at top speed (0 = off). full_speed: the speed that
## gives the full extra (0 = the kart's top speed).
static func camera_after(camera: Node3D, target: Node3D, delta: float, extra_fov: float, full_speed: float, look_behind_action: String) -> void:
	if camera == null or target == null:
		return
	if extra_fov != 0.0 and camera is Camera3D:
		var cam := camera as Camera3D
		if not cam.has_meta("_lb_base_fov"):
			cam.set_meta("_lb_base_fov", cam.fov)
		var ratio := 0.0
		if is_kart(target):
			ratio = absf(speed(target)) / (full_speed if full_speed > 0.0 else maxf(0.01, float(state(target)["max_speed"])))
		elif "velocity" in target:
			var v: Vector3 = target.get("velocity")
			ratio = Vector2(v.x, v.z).length() / (full_speed if full_speed > 0.0 else 20.0)
		var wanted := float(cam.get_meta("_lb_base_fov")) + extra_fov * clampf(ratio, 0.0, 1.5)
		cam.fov = clampf(lerpf(cam.fov, wanted, 1.0 - exp(-6.0 * delta)), 1.0, 179.0)
	if not look_behind_action.is_empty() and InputMap.has_action(look_behind_action) and Input.is_action_pressed(look_behind_action):
		camera.set_meta("_lb_look_behind_saved", camera.global_transform)
		var center := target.global_position
		var flipped := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		var local := camera.global_transform
		local.origin -= center
		local = flipped * local
		local.origin += center
		camera.global_transform = local


# --- Path Follow driving a kart (AI drivers) ---------------------------------------------------

const AI_SPEED_META := "_lb_kart_ai_variation"

## One frame of AI driving along a Path3D racing line: look ahead on the line,
## steer toward that point (shifted sideways by the lane offset), ease off in
## corners, and press the pedals through set_ai_input(), so Vehicle Physics
## drives the AI kart by the same rules as the player.
## cfg: path, look_ahead, lane_offset, max_steer_angle, corner_slowdown,
## speed_variation, rubber_band, rubber_band_strength, player_group.
static func follow_path(node: Node3D, cfg: Dictionary) -> void:
	var path := _find_path(node, str(cfg.get("path", "RacingLine")))
	if path == null or path.curve == null or path.curve.get_baked_length() <= 0.01:
		if not node.has_meta("_lb_follow_path_warned"):
			node.set_meta("_lb_follow_path_warned", true)
			push_warning("Path Follow: no Path3D named '%s' with a curve was found." % str(cfg.get("path", "")))
		set_ai_input(node, 0.0, 0.0)
		return
	var curve := path.curve
	var length := curve.get_baked_length()
	var local := path.to_local(node.global_position)
	var here := curve.get_closest_offset(local)
	var ahead := fposmod(here + maxf(0.5, float(cfg.get("look_ahead", 6.0))), length)
	var target := path.to_global(curve.sample_baked(ahead, true))
	var target_next := path.to_global(curve.sample_baked(fposmod(ahead + 0.5, length), true))
	var tangent := target_next - target
	tangent.y = 0.0
	var lane := float(cfg.get("lane_offset", 0.0))
	if absf(lane) > 0.001 and tangent.length() > 0.001:
		target += tangent.normalized().cross(Vector3.UP) * lane
	var forward := _forward(node, str(state(node).get("forward_axis", "-z")))
	var wanted := target - node.global_position
	wanted.y = 0.0
	var steer := 0.0
	if wanted.length() > 0.01:
		var angle := forward.signed_angle_to(wanted.normalized(), Vector3.UP)
		steer = clampf(-angle / deg_to_rad(maxf(1.0, float(cfg.get("max_steer_angle", 35.0)))), -1.0, 1.0)
	var throttle := 1.0 - absf(steer) * clampf(float(cfg.get("corner_slowdown", 0.4)), 0.0, 1.0)
	# Speed: this kart's own variation, plus rubber-banding against the player.
	if not node.has_meta(AI_SPEED_META):
		var variation := absf(float(cfg.get("speed_variation", 0.1)))
		node.set_meta(AI_SPEED_META, randf_range(-variation, variation))
	var scale := 1.0 + float(node.get_meta(AI_SPEED_META))
	if bool(cfg.get("rubber_band", false)):
		scale += rubber_band(node, str(cfg.get("racer_group", "racers")), str(cfg.get("player_group", "player")), float(cfg.get("rubber_band_strength", 0.15)))
	set_ai_input(node, throttle, steer, maxf(0.1, scale))


## Rubber-banding by checkpoint progress: behind the best-placed player = faster
## (up to +strength, 3 places or more behind), ahead = slower (down to -strength).
static func rubber_band(node: Node, racer_group: String, player_group: String, strength: float) -> float:
	if player_group.is_empty() or racer_group.is_empty():
		return 0.0
	var order := LBRank.order(node, racer_group, "progress")
	var mine := order.find(node)
	if mine < 0:
		return 0.0
	var best_player := -1
	for i in order.size():
		if (order[i] as Node).is_in_group(player_group):
			best_player = i
			break
	if best_player < 0:
		return 0.0
	return strength * clampf(float(mine - best_player) / 3.0, -1.0, 1.0)


static func _find_path(node: Node, path_name: String) -> Path3D:
	if path_name.is_empty():
		return null
	var cached = node.get_meta("_lb_follow_path_node") if node.has_meta("_lb_follow_path_node") else null
	if is_instance_valid(cached) and cached is Path3D and cached.name == path_name:
		return cached
	var found: Node = LBTargets.search(node, path_name, "Path3D")
	if found is Path3D:
		node.set_meta("_lb_follow_path_node", found)
		return found
	return null
