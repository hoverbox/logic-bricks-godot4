extends Node
## Settings sweep: for every registered brick, generate code for every
## setting variant, check it compiles on each host type, then run it for a few
## physics frames and capture any runtime errors.

const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const Registry = preload("res://addons/logic_bricks/core/brick_registry.gd")
const ErrLogger = preload("res://addons/logic_bricks/tests/behaviour/lb_error_logger.gd")

## Set from game_eval before calling start(): which domains to sweep.
var domains: Array = ["3d", "common"]
var only_classes: Array = []
var run_runtime := true
var runtime_frames := 6
var pairwise := true
## Runtime host for common-domain bricks ("" = the 3D default).
var common_host := ""
## Duplicate mode: only the default variant, with the brick twice in one chain
## and once more in a second chain (checks name clashes in generated code).
var dup := false

var manager
var logger
var results: Array = []
var progress := {"done": 0, "total": 0, "current": "", "finished": false}
var _baseline_root_children: Array = []

const HOSTS := {
	"3d": ["CharacterBody3D", "RigidBody3D", "Node3D", "Area3D"],
	"common": ["CharacterBody3D", "Node3D", "CharacterBody2D", "Node2D"],
	"2d": ["CharacterBody2D", "RigidBody2D", "Node2D", "Area2D"],
	"ui": ["Button", "Control"],
}

# Bricks whose runtime would end/replace the test session.
# SaveLoad: "go to saved scene" on Load would reload this sweep scene.
const NO_RUNTIME := ["SceneActuator", "GameActuator", "SaveLoadActuator", "SaveLoad2DActuator"]


var out_tag := "manual"
var autostart := false

func _ready() -> void:
	manager = Manager.new()
	logger = ErrLogger.new()
	OS.add_logger(logger)
	# Child-process mode (no debugger attached, so runtime errors don't break):
	#   godot --path <proj> res://addons/logic_bricks/tests/behaviour/lb_sweep.tscn -- lb_domains=3d,common lb_tag=x [lb_classes=A,B] [lb_frames=6] [lb_pairwise=0]
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"lb_domains": domains = Array(kv[1].split(",")); autostart = true
			"lb_tag": out_tag = kv[1]
			"lb_classes": only_classes = Array(kv[1].split(","))
			"lb_frames": runtime_frames = int(kv[1])
			"lb_pairwise": pairwise = kv[1] != "0"
			"lb_runtime": run_runtime = kv[1] != "0"
			"lb_common_host": common_host = kv[1]
			"lb_dup": dup = kv[1] != "0"
	if autostart:
		start()


static func spawn(args: Array) -> int:
	var full: Array = ["--path", ProjectSettings.globalize_path("res://"), "res://addons/logic_bricks/tests/behaviour/lb_sweep.tscn", "--"]
	full.append_array(args)
	return OS.create_process(OS.get_executable_path(), full)


func _write_progress() -> void:
	DirAccess.make_dir_recursive_absolute("user://logic_bricks_tests")
	var f := FileAccess.open("user://logic_bricks_tests/progress_%s.json" % out_tag, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"progress": progress, "findings": results.size()}))
		f.close()


func start() -> String:
	results.clear()
	progress = {"done": 0, "total": 0, "current": "", "finished": false}
	_run.call_deferred()
	return "started"


func _flatten_defs(defs: Array) -> Array:
	var out: Array = []
	var pending: Array = defs.duplicate()
	while not pending.is_empty():
		var d = pending.pop_front()
		if not (d is Dictionary):
			continue
		if str(d.get("name", "")) != "":
			out.append(d)
		for key in ["properties", "children", "items"]:
			if d.get(key) is Array:
				pending.append_array(d[key])
	return out


func _enum_values(d: Dictionary) -> Array:
	var hs := str(d.get("hint_string", ""))
	if int(d.get("hint", 0)) != PROPERTY_HINT_ENUM or hs.is_empty() or hs.begins_with("__"):
		return []
	var out: Array = []
	var parts := hs.split(",")
	for i in parts.size():
		var p := parts[i].strip_edges()
		if int(d.get("type", TYPE_STRING)) == TYPE_INT:
			out.append(i)
		else:
			var v := p.to_lower().replace(" ", "_")
			if ":" in p:
				v = p.split(":")[1]
			out.append(v)
	return out


## Alternative values for one field (excluding its current value).
func _alternatives(d: Dictionary, current) -> Array:
	var t := int(d.get("type", TYPE_NIL))
	var ev := _enum_values(d)
	if not ev.is_empty():
		var out: Array = []
		for v in ev:
			if str(v).to_lower() != str(current).to_lower():
				out.append(v)
		return out
	if t == TYPE_BOOL:
		return [not bool(current)]
	return []


func _make_brick(cls: String):
	var path := Registry.get_script_path(cls)
	if path.is_empty():
		return null
	return load(path).new()


func _variants(cls: String) -> Array:
	var inst = _make_brick(cls)
	var defs := _flatten_defs(inst.get_property_definitions())
	var base_props: Dictionary = inst.properties.duplicate(true)
	var out: Array = [{"label": "default", "props": {}}]
	var seen := {"{}": true}
	for d in defs:
		var n := str(d["name"])
		for v in _alternatives(d, base_props.get(n, d.get("default"))):
			var props := {n: v}
			var key := var_to_str(props)
			if seen.has(key):
				continue
			seen[key] = true
			out.append({"label": "%s=%s" % [n, v], "props": props, "single": true})
			if not pairwise or _enum_values(d).is_empty():
				continue
			# Pairwise: with this enum value chosen, vary every other
			# enum/bool field that is visible under it.
			var probe = _make_brick(cls)
			for k in props:
				probe.properties[k] = props[k]
			var vis: Dictionary = probe.get_field_visibility(null) if probe.has_method("get_field_visibility") else {}
			for d2 in defs:
				var n2 := str(d2["name"])
				if n2 == n or not bool(vis.get(n2, true)):
					continue
				for v2 in _alternatives(d2, base_props.get(n2, d2.get("default"))):
					var p2 := {n: v, n2: v2}
					var k2 := var_to_str(p2)
					var k2r := var_to_str({n2: v2, n: v})
					if seen.has(k2) or seen.has(k2r):
						continue
					seen[k2] = true
					out.append({"label": "%s=%s, %s=%s" % [n, v, n2, v2], "props": p2, "single": false})
	return out


func _brick(cls: String, props: Dictionary) -> Dictionary:
	return {"type": cls, "properties": props}


func _chain_for(cls: String, btype: String, props: Dictionary) -> Dictionary:
	var ctrl := _brick("Controller", {"logic_mode": "and"})
	var filler_act := _brick("VariableActuator", {})
	match btype:
		"sensor":
			return {"name": "t", "sensors": [_brick(cls, props)], "controllers": [ctrl], "actuators": [filler_act]}
		"controller":
			return {"name": "t", "sensors": [_brick("AlwaysSensor", {})], "controllers": [_brick(cls, props)], "actuators": [filler_act]}
		_:
			return {"name": "t", "sensors": [_brick("AlwaysSensor", {})], "controllers": [ctrl], "actuators": [_brick(cls, props)]}


func _primary_host(cls: String, domain: String) -> String:
	if domain == "common" and common_host != "":
		return common_host
	if domain == "ui":
		return "Button"
	var is2d := domain == "2d"
	if cls.contains("Vehicle"):
		return "VehicleBody3D"
	if cls.contains("SoftBody"):
		return "SoftBody3D"
	for k in ["Force", "Torque", "Impulse", "LinearVelocity", "PhysicsActuator", "PhysicsSensor", "Physics2D"]:
		if cls.contains(k):
			return "RigidBody2D" if is2d else "RigidBody3D"
	return "CharacterBody2D" if is2d else "CharacterBody3D"


func _build_host(host_class: String) -> Node:
	var host: Node = ClassDB.instantiate(host_class)
	host.name = "Host"
	if host is Node3D:
		var cs := CollisionShape3D.new(); cs.name = "CollisionShape3D"; cs.shape = BoxShape3D.new(); host.add_child(cs)
		var mi := MeshInstance3D.new(); mi.name = "MeshInstance3D"; mi.mesh = BoxMesh.new(); host.add_child(mi)
		host.position = Vector3(0, 1, 0)
	elif host is Node2D:
		var cs2 := CollisionShape2D.new(); cs2.name = "CollisionShape2D"; cs2.shape = RectangleShape2D.new(); host.add_child(cs2)
		var sp := Sprite2D.new(); sp.name = "Sprite2D"; host.add_child(sp)
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"; host.add_child(ap)
	return host


func _compile(host_class: String, chains: Array, node: Node) -> Dictionary:
	var code: String = manager._generate_code_for_chains(node, chains, "")
	var script := GDScript.new()
	script.source_code = "extends %s\n%s" % [host_class, code]
	logger.take()
	logger.enabled = true
	var err := script.reload()
	logger.enabled = false
	var errs: Array = logger.take()
	return {"ok": err == OK, "script": script, "errors": errs, "code": code}


func _reset_world() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for c in get_tree().root.get_children():
		if not _baseline_root_children.has(c):
			c.queue_free()
	# Bricks spawn into current_scene (this node): keep only the Level.
	for c in get_children():
		if c.name != "Level":
			c.queue_free()


func _record(cls: String, domain: String, variant: Dictionary, host: String, stage: String, msg, warnings: Array = []) -> void:
	results.append({"cls": cls, "domain": domain, "variant": variant["label"], "props": variant["props"], "host": host, "stage": stage, "msg": msg, "warnings": warnings})


func _run() -> void:
	Registry.refresh()
	_baseline_root_children = get_tree().root.get_children()
	var jobs: Array = []
	for btype in ["sensor", "controller", "actuator"]:
		for info in Registry._bricks_by_type.get(btype, []):
			var cls := str(info["class"])
			var domain := str(info.get("domain", "common"))
			if btype == "controller":
				domain = "common"
			if not domains.has(domain):
				continue
			if not only_classes.is_empty() and not only_classes.has(cls):
				continue
			var vlist: Array = [{"label": "dup", "props": {}}] if dup else _variants(cls)
			for v in vlist:
				jobs.append({"cls": cls, "btype": btype, "domain": domain, "variant": v})
	progress["total"] = jobs.size()
	# Harness self-test: the logger must see both a parse error and a runtime error.
	var bad := GDScript.new()
	bad.source_code = "extends Node\nfunc x(:\n"
	logger.take(); logger.enabled = true
	bad.reload()
	var rt := GDScript.new()
	rt.source_code = "extends Node\nfunc _physics_process(_d):\n\tvar a = null\n\ta.foo()\n"
	rt.reload()
	var rn := Node.new(); rn.set_script(rt); add_child(rn)
	await get_tree().physics_frame
	await get_tree().physics_frame
	rn.free()
	logger.enabled = false
	var st: Array = logger.take()
	progress["selftest"] = st.size()
	progress["selftest_msgs"] = st.map(func(e): return e["text"])
	var level := Node3D.new()
	level.name = "Level"
	add_child(level)
	var floor_body := StaticBody3D.new()
	var fcs := CollisionShape3D.new(); fcs.shape = WorldBoundaryShape3D.new(); floor_body.add_child(fcs)
	level.add_child(floor_body)
	var cam := Camera3D.new(); cam.position = Vector3(0, 3, 8); level.add_child(cam); cam.current = true
	# 2D floor (y-down) and camera for 2D hosts.
	var floor2d := StaticBody2D.new()
	floor2d.position = Vector2(0, 100)
	var fcs2 := CollisionShape2D.new(); fcs2.shape = WorldBoundaryShape2D.new(); floor2d.add_child(fcs2)
	level.add_child(floor2d)
	var cam2 := Camera2D.new(); level.add_child(cam2); cam2.make_current()
	var t0 := Time.get_ticks_msec()
	for job in jobs:
		var cls: String = job["cls"]
		var domain: String = job["domain"]
		var variant: Dictionary = job["variant"]
		progress["current"] = "%s [%s]" % [cls, variant["label"]]
		var chain := _chain_for(cls, job["btype"], variant["props"])
		var chains: Array = [chain]
		if dup:
			var key := "actuators" if job["btype"] == "actuator" else ("sensors" if job["btype"] == "sensor" else "controllers")
			chain[key] = [chain[key][0], chain[key][0].duplicate(true)]
			if key == "controllers":
				chain[key] = [chain[key][0]]
			var c2 := _chain_for(cls, job["btype"], variant["props"])
			c2["name"] = "t2"
			chains.append(c2)
		var primary := _primary_host(cls, domain)
		var hosts: Array = HOSTS.get(domain, HOSTS["3d"]).duplicate()
		if not hosts.has(primary):
			hosts.push_front(primary)
		var primary_script = null
		for host_class in hosts:
			var probe_node: Node = _build_host(host_class)
			var inst = _make_brick(cls)
			for k in variant["props"]:
				inst.properties[k] = variant["props"][k]
			var warns: Array = []
			if inst.has_method("get_configuration_warnings"):
				warns = inst.get_configuration_warnings(probe_node)
			var c := _compile(host_class, chains, probe_node)
			probe_node.free()
			if not c["ok"]:
				var msgs: Array = []
				for e in c["errors"]:
					msgs.append("L%d: %s" % [int(e["line"]), e["text"]])
				_record(cls, domain, variant, host_class, "compile", msgs, warns)
			elif host_class == primary:
				primary_script = c["script"]
		# Runtime on the primary host.
		if run_runtime and primary_script != null and not NO_RUNTIME.has(cls):
			var host := _build_host(primary)
			host.set_script(primary_script)
			logger.take()
			logger.enabled = true
			level.add_child(host)
			for i in runtime_frames:
				await get_tree().physics_frame
			await get_tree().process_frame
			logger.enabled = false
			var rerrs: Array = logger.take()
			if is_instance_valid(host):
				host.queue_free()
			_reset_world()
			var real: Array = []
			for e in rerrs:
				if int(e["type"]) != 1:  # skip warnings
					real.append("%s:%d %s" % [str(e["file"]).get_file(), int(e["line"]), e["text"]])
			if not real.is_empty():
				_record(cls, domain, variant, primary, "runtime", real)
			await get_tree().process_frame
		elif progress["done"] % 20 == 0:
			await get_tree().process_frame
		progress["done"] += 1
		if progress["done"] % 25 == 0:
			_write_progress()
	level.queue_free()
	progress["finished"] = true
	progress["elapsed_s"] = (Time.get_ticks_msec() - t0) / 1000.0
	DirAccess.make_dir_recursive_absolute("user://logic_bricks_tests")
	var f := FileAccess.open("user://logic_bricks_tests/results_%s.json" % out_tag, FileAccess.WRITE)
	f.store_string(JSON.stringify(results, "\t"))
	f.close()
	_write_progress()
	print("LB SWEEP DONE: %d jobs, %d findings" % [progress["total"], results.size()])
	if autostart:
		get_tree().quit()


## Compact summary grouped by class/stage for reading through game_eval.
func summary(max_per_class: int = 3) -> Dictionary:
	var by := {}
	for r in results:
		var key := "%s|%s" % [r["cls"], r["stage"]]
		if not by.has(key):
			by[key] = {"count": 0, "samples": []}
		by[key]["count"] += 1
		if by[key]["samples"].size() < max_per_class:
			by[key]["samples"].append({"v": r["variant"], "host": r["host"], "msg": r["msg"]})
	return {"progress": progress, "groups": by}
