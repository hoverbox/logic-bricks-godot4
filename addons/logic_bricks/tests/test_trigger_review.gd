extends SceneTree

# Regression checks for the Nov 30 2026 trigger review (Compare Variable, Delay,
# Surface Check, Button, Proximity, Input, Signal Receive, shared labels,
# Movement, Interact, Inventory clicks) plus a compile sweep of every trigger.
# godot --headless --path . --script res://addons/logic_bricks/tests/test_trigger_review.gd

const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const BrickRegistry = preload("res://addons/logic_bricks/core/brick_registry.gd")
const LBInventory = preload("res://addons/logic_bricks/runtime/inventory.gd")

var manager := Manager.new()
var failures := 0
var compile_failures: Array = []


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		failures += 1


func brick(type: String, props: Dictionary = {}, inst: String = "") -> Dictionary:
	return {"type": type, "properties": props, "instance_name": inst}


func counter_chain(chain_name: String, sensors: Array, var_name: String = "hits") -> Dictionary:
	return {"name": chain_name, "sensors": sensors, "controllers": [brick("Controller", {"logic_mode": "and"})],
		"actuators": [brick("VariableActuator", {"variable_name": var_name, "mode": "add", "value": "1"})]}


func build(base_class: String, node: Node, chains: Array, variables_code: String = "") -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends %s\n%s" % [base_class, manager._generate_code_for_chains(node, chains, variables_code)]
	if script.reload() != OK:
		return null
	return script


func apply(base_class: String, node: Node, chains: Array, variables_code: String = "") -> bool:
	var script := build(base_class, node, chains, variables_code)
	if script == null:
		return false
	var parent := node.get_parent()
	if parent:
		parent.remove_child(node)
	node.set_script(script)
	if parent:
		node.request_ready()
		parent.add_child(node)
	return true


func frames(count: int = 3) -> void:
	for i in count:
		await physics_frame
		await process_frame


func new_level(cls = Node3D) -> Node:
	var level: Node = cls.new()
	level.name = "Level"
	root.add_child(level)
	current_scene = level
	return level


func end_level(level: Node) -> void:
	current_scene = null
	level.free()


func run() -> void:
	await compile_sweep()
	await behavior_probes()
	print("COMPILE_FAILURES %d" % compile_failures.size())
	for f in compile_failures:
		print("  compile: ", f)
	print("PROBE_FAILURES %d" % failures)
	if failures == 0 and compile_failures.is_empty():
		print("Logic Bricks trigger review checks passed")
	quit(1 if failures > 0 or not compile_failures.is_empty() else 0)


# --- Compile sweep: every sensor, every enum value, on several host types ---------
func compile_sweep() -> void:
	var hosts := {"Node2D": Node2D, "Node3D": Node3D, "CharacterBody2D": CharacterBody2D, "CharacterBody3D": CharacterBody3D, "Control": Control, "Button": Button}
	for info in BrickRegistry.get_bricks_by_type("sensor"):
		var cls := str(info.get("class", ""))
		var path := BrickRegistry.get_script_path(cls)
		if path.is_empty():
			continue
		var domain := str(info.get("domain", ""))
		var proto = load(path).new()
		var variants: Array = [{}]
		for d in proto.get_property_definitions():
			if d.get("hint", 0) == PROPERTY_HINT_ENUM:
				for opt in str(d.get("hint_string", "")).split(","):
					variants.append({d.name: opt.to_lower().replace(" ", "_")})
		# Fill text fields the sweep would otherwise leave blank.
		var fill := {"variable_name": "score", "value": "idle", "action_name": "ui_accept", "signal_name": "hit",
			"target_group": "enemies", "flag_name": "door", "item": "key", "object_name": "Door", "walker": "Player",
			"negative_action": "ui_left", "positive_action": "ui_right", "condition_name": "jump", "parameter_path": "parameters/x",
			"min_value": "1", "max_value": "5", "actuator_name": "Move"}
		for host_name in hosts:
			# Triggers only offered for one domain are only checked on hosts of that domain.
			if domain == "3d" and not host_name in ["Node3D", "CharacterBody3D"]:
				continue
			if domain == "2d" and not host_name in ["Node2D", "CharacterBody2D"]:
				continue
			for v in variants:
				var props: Dictionary = fill.duplicate()
				props.merge(v, true)
				var node: Node = hosts[host_name].new()
				var chains := [counter_chain("c", [brick(cls, props)])]
				var vars := "var hits: int = 0\nvar score = 0\nvar inventory: Array = []"
				if build(host_name, node, chains, vars) == null:
					compile_failures.append("%s on %s %s" % [cls, host_name, v])
				node.free()


func behavior_probes() -> void:
	print("Compare Variable")
	var level := new_level(Node)
	for spec in [["idle", true], ["\"idle\"", true], ["walk", false]]:
		var n := Node.new()
		level.add_child(n)
		var ok := apply("Node", n, [counter_chain("c", [brick("VariableSensor", {"variable_name": "state", "evaluation_type": "equal", "value": spec[0]})])],
			"var hits: int = 0\nvar state: String = \"idle\"")
		check(ok, "String compare with value %s compiles" % spec[0])
		if ok:
			await frames(2)
			check((n.hits > 0) == spec[1], "value %s %s" % [spec[0], "fires" if spec[1] else "does not fire"])
	var other := Node.new()
	level.add_child(other)
	var ok_ref := apply("Node", other, [counter_chain("c", [brick("VariableSensor", {"variable_name": "state", "evaluation_type": "equal", "value": "target"})])],
		"var hits: int = 0\nvar state: String = \"run\"\nvar target: String = \"run\"")
	check(ok_ref, "bare word that names a variable compiles")
	if ok_ref:
		await frames(2)
		check(other.hits > 0, "bare word that names a variable still compares to that variable")
	var blank := Node.new()
	level.add_child(blank)
	check(apply("Node", blank, [counter_chain("c", [brick("VariableSensor", {"variable_name": "state", "evaluation_type": "equal", "value": ""})])],
		"var hits: int = 0\nvar state: String = \"idle\""), "blank comparison value compiles")
	end_level(level)

	print("Delay with a zero-duration variable fires once")
	level = new_level(Node)
	var d := Node.new()
	level.add_child(d)
	check(apply("Node", d, [counter_chain("c", [brick("DelaySensor", {"delay": "0.0", "duration": "dur", "repeat": false})])],
		"var hits: int = 0\nvar dur: float = 0.0"), "compiles")
	await frames(6)
	check(d.hits == 1, "fired %d time(s), expected 1" % d.hits)
	var d2 := Node.new()
	level.add_child(d2)
	apply("Node", d2, [counter_chain("c", [brick("DelaySensor", {"delay": "0.0", "duration": "0.0", "repeat": false})])], "var hits: int = 0")
	await frames(6)
	check(d2.hits == 1, "literal zero duration fires once (%d)" % d2.hits)
	end_level(level)

	print("Surface Check on non-CharacterBody hosts")
	for host in [["Node2D", Node2D, "Physics2DSensor"], ["Node3D", Node3D, "PhysicsSensor"]]:
		level = new_level(Node)
		var s: Node = host[1].new()
		level.add_child(s)
		var ok_s := apply(host[0], s, [counter_chain("c", [brick(host[2], {"contact_type": "floor"})])], "var hits: int = 0")
		check(ok_s, "%s host compiles" % host[0])
		if ok_s:
			await frames(2)
			check(s.hits == 0, "%s host stays inactive" % host[0])
		end_level(level)

	print("Button: two Just Pressed chains on one toggle button")
	level = new_level(Control)
	var b := Button.new()
	b.name = "Btn"
	b.toggle_mode = true
	level.add_child(b)
	var watcher := Control.new()
	level.add_child(watcher)
	check(apply("Control", watcher, [counter_chain("a", [brick("UIButtonSensor", {"target_node_name": "Btn", "event": "just_pressed"})], "hits_a"),
		counter_chain("b", [brick("UIButtonSensor", {"target_node_name": "Btn", "event": "just_pressed"})], "hits_b")],
		"var hits_a: int = 0\nvar hits_b: int = 0"), "compiles")
	await frames(2)
	b.button_pressed = true
	await frames(3)
	check(watcher.hits_a == 1 and watcher.hits_b == 1, "both chains saw the press (a=%d b=%d)" % [watcher.hits_a, watcher.hits_b])
	b.button_pressed = false
	await frames(3)
	check(watcher.hits_a == 1, "switching it off by code is not a press (a=%d)" % watcher.hits_a)
	# A real click on a toggle button: button_down, toggled, pressed, button_up.
	b.button_down.emit()
	b.button_pressed = true
	b.pressed.emit()
	b.button_up.emit()
	await frames(3)
	check(watcher.hits_a == 2 and watcher.hits_b == 2, "a click that toggles it on counts once (a=%d b=%d)" % [watcher.hits_a, watcher.hits_b])
	end_level(level)

	print("Button: a button group turning the others off is not a press")
	level = new_level(Control)
	var group := ButtonGroup.new()
	var radio_a := Button.new()
	radio_a.name = "RadioA"
	radio_a.toggle_mode = true
	radio_a.button_group = group
	level.add_child(radio_a)
	var radio_b := Button.new()
	radio_b.name = "RadioB"
	radio_b.toggle_mode = true
	radio_b.button_group = group
	level.add_child(radio_b)
	radio_a.button_pressed = true
	var radio_watch := Control.new()
	level.add_child(radio_watch)
	apply("Control", radio_watch, [counter_chain("a", [brick("UIButtonSensor", {"target_node_name": "RadioA", "event": "just_pressed"})], "hits_a"),
		counter_chain("b", [brick("UIButtonSensor", {"target_node_name": "RadioB", "event": "just_pressed"})], "hits_b")],
		"var hits_a: int = 0\nvar hits_b: int = 0")
	await frames(2)
	radio_b.button_pressed = true
	await frames(3)
	check(radio_watch.hits_b == 1 and radio_watch.hits_a == 0, "only the button switched on fires (a=%d b=%d)" % [radio_watch.hits_a, radio_watch.hits_b])
	end_level(level)

	print("Proximity")
	level = new_level(Node3D)
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	level.add_child(enemies)
	var e := Node3D.new()
	e.name = "Enemy"
	enemies.add_child(e)
	var deeper := Node3D.new()
	deeper.name = "Group"
	enemies.add_child(deeper)
	var e2 := Node3D.new()
	e2.name = "Deep"
	deeper.add_child(e2)
	e2.position = Vector3(50, 0, 0)
	var near := Node3D.new()
	near.name = "Near"
	deeper.add_child(near)
	near.position = Vector3(2, 0, 0)
	var obs := Node3D.new()
	level.add_child(obs)
	obs.position = Vector3(0, 0, 0)
	e.position = Vector3(60, 0, 0)
	apply("Node3D", obs, [counter_chain("c", [brick("ProximitySensor", {"target_group": "", "distance": 5.0, "detection_mode": "any"})])], "var hits: int = 0")
	await frames(2)
	check(obs.hits > 0, "blank group finds a node nested 3 levels deep")
	for n in [e, e2, near]:
		n.add_to_group("targets")
	e.position = Vector3(1, 0, 0)
	e2.position = Vector3(-1, 0, 0)
	var obs2 := Node3D.new()
	level.add_child(obs2)
	obs2.add_to_group("targets")
	apply("Node3D", obs2, [counter_chain("c", [brick("ProximitySensor", {"target_group": "targets", "distance": 5.0, "detection_mode": "all"})])], "var hits: int = 0")
	await frames(2)
	check(obs2.hits > 0, "All mode succeeds when the observer is in the target group")
	end_level(level)

	print("Input with a missing action")
	level = new_level(Node)
	var inp := Node.new()
	level.add_child(inp)
	check(apply("Node", inp, [counter_chain("c", [brick("InputMapSensor", {"action_name": "no_such_action", "input_mode": "pressed", "invert": true})])], "var hits: int = 0"), "compiles")
	await frames(3)
	check(inp.hits == 0, "inverted Pressed on a missing action stays off (%d)" % inp.hits)
	end_level(level)

	print("Signal Receive with a response delay keeps every signal")
	level = new_level(Node)
	var rx := Node.new()
	level.add_child(rx)
	check(apply("Node", rx, [counter_chain("c", [brick("MessageSensor", {"signal_name": "ping", "response_delay": "0.05", "store_value_in": "last"})])], "var hits: int = 0\nvar last: String = \"\""), "compiles")
	await frames(1)
	for i in 5:
		rx._on_message_received("ping", str(i), null)
		await frames(1)
	await frames(10)
	check(rx.hits == 5, "5 signals -> %d responses" % rx.hits)
	check(rx.last == "4", "last stored value is the last signal's (%s)" % rx.last)
	end_level(level)

	print("Remembered: same-label custom names don't share a latch")
	var a_node := Node.new()
	var code := manager._generate_code_for_chains(a_node, [counter_chain("one", [brick("RememberedSensor", {"what": "named_flag", "flag_name": "x"}, "Door")]),
		counter_chain("two", [brick("RememberedSensor", {"what": "named_flag", "flag_name": "y"}, "door")])], "var hits: int = 0")
	var rx_var := RegEx.new()
	rx_var.compile("var (_lb_remembered_fired_\\w+)")
	var names := {}
	for m in rx_var.search_all(code):
		names[m.get_string(1)] = true
	check(names.size() == 2, "two distinct latch variables %s" % [names.keys()])
	a_node.free()

	print("Movement 3D: a still object spawned away from the origin")
	level = new_level(Node3D)
	var mv := Node3D.new()
	level.add_child(mv)
	mv.position = Vector3(10, 0, 0)
	apply("Node3D", mv, [counter_chain("c", [brick("MovementSensor", {"all_axis": true, "threshold": "0.1"})])], "var hits: int = 0")
	mv.position = Vector3(10, 0, 0)
	await frames(3)
	check(mv.hits == 0, "no movement reported (%d)" % mv.hits)
	end_level(level)

	print("Interact: two triggers on one object keep their own range")
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
	level = new_level(Node3D)
	var player := Node3D.new()
	player.name = "Player"
	player.add_to_group("player")
	level.add_child(player)
	var chest := Node3D.new()
	chest.name = "Chest"
	level.add_child(chest)
	chest.position = Vector3(0, 0, -2)
	apply("Node3D", chest, [counter_chain("far", [brick("InteractSensor", {"fire_when": "in_reach", "range": 3.0, "max_angle": 180.0})], "far_hits"),
		counter_chain("close", [brick("InteractSensor", {"fire_when": "in_reach", "range": 1.0, "max_angle": 180.0})], "close_hits")],
		"var far_hits: int = 0\nvar close_hits: int = 0")
	await frames(3)
	check(chest.far_hits > 0 and chest.close_hits == 0, "at 2m only the 3m trigger fires (far=%d close=%d)" % [chest.far_hits, chest.close_hits])
	end_level(level)

	print("Inventory click history")
	var grid := Control.new()
	LBInventory._clicked(grid, 3)
	LBInventory._clicked(grid, 7)
	var inv_script: GDScript = LBInventory
	var has_api := false
	for m in inv_script.get_script_method_list():
		if m.name == "clicked_slot_for":
			has_api = true
	if has_api:
		check(inv_script.call("clicked_slot_for", grid, 1) == 3 and inv_script.call("clicked_slot_for", grid, 2) == 7, "both clicks are remembered")
	else:
		check(false, "both clicks are remembered (no history API)")
	grid.free()
