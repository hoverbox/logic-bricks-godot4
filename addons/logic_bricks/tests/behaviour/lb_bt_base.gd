extends Node
## Behaviour-test base. Suites extend this and define async methods named t_*.
## Run in a child process (no debugger) via lb_bt_runner.tscn:
##   -- lb_suite=res://addons/logic_bricks/tests/behaviour/suites/bt_xxx.gd lb_tag=xxx [lb_only=t_name]

const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const ErrLogger = preload("res://addons/logic_bricks/tests/behaviour/lb_error_logger.gd")

var manager
var logger
var results: Array = []       # {test, brick, label, ok, detail}
var cur_test := ""
var cur_brick := ""
var level: Node = null
var baseline_root: Array = []


# ---------- building blocks ----------

func b(type: String, props: Dictionary = {}) -> Dictionary:
	return {"type": type, "properties": props}

func ctrl(mode: String = "and", extra: Dictionary = {}) -> Dictionary:
	var p := {"logic_mode": mode}
	p.merge(extra, true)
	return b("Controller", p)

func chain(name: String, sensors: Array, actuators: Array, controller: Dictionary = {}) -> Dictionary:
	return {"name": name, "sensors": sensors, "controllers": [controller if not controller.is_empty() else ctrl()], "actuators": actuators}

func always() -> Dictionary:
	return b("AlwaysSensor")

## Declare logic-brick variables on a node: [[name, type, value], ...]
func vars(node: Node, list: Array) -> void:
	var data: Array = []
	for v in list:
		data.append({"name": v[0], "type": v[1], "value": v[2]})
	node.set_meta("logic_bricks_variables", data)

## Generate the node's script with the real generator and attach it.
## Returns the generated source (empty string when it fails to compile).
func apply(node: Node, chains: Array, states: Array = []) -> String:
	if not states.is_empty():
		node.set_meta("logic_bricks_states", states)
	var vcode := ""
	if node.has_meta("logic_bricks_variables"):
		vcode = manager._get_variables_code_from_metadata(node)
	var code: String = manager._generate_code_for_chains(node, chains, vcode)
	var script := GDScript.new()
	script.source_code = "extends %s\n%s" % [node.get_class(), code]
	logger.take(); logger.enabled = true
	var err := script.reload()
	logger.enabled = false
	var errs: Array = logger.take()
	if err != OK:
		var msgs: Array = errs.map(func(e): return "L%d %s" % [int(e["line"]), e["text"]])
		fail("compile", str(msgs))
		return ""
	# Scripts must be attached before the node enters the tree, otherwise
	# _ready() never runs and processing is never enabled. Re-insert it.
	var parent := node.get_parent()
	var idx := node.get_index() if parent else -1
	if parent:
		parent.remove_child(node)
	node.set_script(script)
	node.request_ready()
	if parent:
		parent.add_child(node)
		parent.move_child(node, idx)
	return script.source_code


# ---------- scene helpers ----------

func new_level3d() -> Node3D:
	var l := Node3D.new(); l.name = "Level"
	add_child(l)
	level = l
	var floor_body := StaticBody3D.new(); floor_body.name = "Floor"
	var fcs := CollisionShape3D.new(); fcs.shape = WorldBoundaryShape3D.new(); floor_body.add_child(fcs)
	l.add_child(floor_body)
	var cam := Camera3D.new(); cam.name = "MainCamera"; cam.position = Vector3(0, 5, 12); l.add_child(cam); cam.current = true
	return l

func new_level2d() -> Node2D:
	var l := Node2D.new(); l.name = "Level"
	add_child(l)
	level = l
	return l

func body3d(cls: String = "CharacterBody3D", name: String = "Player", pos := Vector3(0, 1, 0), size := Vector3.ONE) -> Node3D:
	var n: Node3D = ClassDB.instantiate(cls)
	n.name = name
	n.position = pos
	if n is CollisionObject3D:
		var cs := CollisionShape3D.new(); cs.name = "CollisionShape3D"
		var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs
		n.add_child(cs)
	var mi := MeshInstance3D.new(); mi.name = "MeshInstance3D"; var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	n.add_child(mi)
	return n

func frames(count: int = 1) -> void:
	# Wait for both kinds of tick so _process and _physics_process chains
	# each run at least `count` times (a startup hitch can batch physics ticks).
	for i in count:
		await get_tree().physics_frame
		await get_tree().process_frame

## Sample an expression on a node once per frame.
func sample(node: Object, prop: String, count: int) -> Array:
	var out: Array = []
	for i in count:
		await get_tree().process_frame
		out.append(node.get(prop))
	return out

func seconds(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


# ---------- assertions ----------

func check(cond: bool, label: String, detail = "") -> bool:
	results.append({"test": cur_test, "brick": cur_brick, "label": label, "ok": cond, "detail": str(detail)})
	return cond

func fail(label: String, detail = "") -> void:
	check(false, label, detail)

func near(a: float, b_: float, eps: float = 0.01) -> bool:
	return absf(a - b_) <= eps

func vnear(a: Vector3, b_: Vector3, eps: float = 0.01) -> bool:
	return a.distance_to(b_) <= eps


# ---------- runner ----------

func _reset() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for a in InputMap.get_actions():
		if Input.is_action_pressed(a):
			Input.action_release(a)
	for c in get_children():
		c.free()
	for c in get_tree().root.get_children():
		if not baseline_root.has(c) and c != self:
			c.free()
	# Bricks spawn into current_scene (the runner): clean everything but the suite.
	var cs := get_tree().current_scene
	if cs and cs != self:
		for c in cs.get_children():
			if c != self:
				c.free()
	level = null

func run_all(only: String = "") -> void:
	manager = Manager.new()
	logger = ErrLogger.new()
	OS.add_logger(logger)
	baseline_root = get_tree().root.get_children()
	var names: Array = []
	for m in get_method_list():
		var n := str(m["name"])
		if n.begins_with("t_") and not names.has(n):
			if only.is_empty() or only.split(",").has(n):
				names.append(n)
	for n in names:
		cur_test = n
		cur_brick = n.trim_prefix("t_").split("__")[0]
		write_progress(n, names.size())
		logger.take(); logger.enabled = true
		await call(n)
		await get_tree().process_frame
		logger.enabled = false
		var errs: Array = logger.take()
		var real: Array = []
		for e in errs:
			if int(e["type"]) != 1:
				real.append("%s:%d %s" % [str(e["file"]).get_file(), int(e["line"]), e["text"]])
		if not real.is_empty():
			fail("runtime errors", real.slice(0, 5))
		_reset()
		await get_tree().process_frame

var out_tag := "bt"
func write_progress(cur: String, total: int) -> void:
	DirAccess.make_dir_recursive_absolute("user://logic_bricks_tests")
	var f := FileAccess.open("user://logic_bricks_tests/bt_progress_%s.txt" % out_tag, FileAccess.WRITE)
	if f:
		f.store_string("%s (%d results so far, %d tests)" % [cur, results.size(), total])
		f.close()

func write_results() -> void:
	var f := FileAccess.open("user://logic_bricks_tests/bt_results_%s.json" % out_tag, FileAccess.WRITE)
	f.store_string(JSON.stringify(results, "\t"))
	f.close()
	var fails: Array = results.filter(func(r): return not r["ok"])
	var f2 := FileAccess.open("user://logic_bricks_tests/bt_fails_%s.txt" % out_tag, FileAccess.WRITE)
	var lines: Array = ["%d checks, %d failed" % [results.size(), fails.size()]]
	for r in fails:
		lines.append("%s | %s | %s" % [r["test"], r["label"], r["detail"]])
	f2.store_string("\n".join(lines))
	f2.close()
