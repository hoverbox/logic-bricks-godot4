extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## Logic / timing bricks: Always, Controller (all modes, states), Delay,
## Compare Variable, Modify Variable, Signal Send/Receive, Random (trigger +
## action), Input Map, Group trigger/action, Get Variable, Action Active.

func counter_node(extra_vars: Array = []) -> Node3D:
	var l := new_level3d()
	var n := body3d("Node3D", "Obj")
	var vl: Array = [["n", "int", 0]]
	vl.append_array(extra_vars)
	vars(n, vl)
	l.add_child(n)
	return n

func inc(var_name: String = "n") -> Dictionary:
	return b("VariableActuator", {"variable_name": var_name, "mode": "add", "value": "1"})


# ---------------- Always ----------------
func t_AlwaysSensor__enabled() -> void:
	var n := counter_node()
	apply(n, [chain("c", [b("AlwaysSensor", {"enabled": true})], [inc()])])
	await frames(10)
	check(n.n >= 9, "enabled=true fires every frame", n.n)

func t_AlwaysSensor__disabled() -> void:
	var n := counter_node()
	apply(n, [chain("c", [b("AlwaysSensor", {"enabled": false})], [inc()])])
	await frames(10)
	check(n.n == 0, "enabled=false never fires", n.n)


# ---------------- Controller ----------------
## Truth table: sensors are Compare Variable on bools a,b.
func _ctrl_case(mode: String, a: bool, bb: bool) -> int:
	var n := counter_node([["a", "bool", a], ["bb", "bool", bb]])
	var sa := b("VariableSensor", {"variable_name": "a", "evaluation_type": "equal", "value": "true"})
	var sb := b("VariableSensor", {"variable_name": "bb", "evaluation_type": "equal", "value": "true"})
	apply(n, [chain("c", [sa, sb], [inc()], ctrl(mode))])
	await frames(3)
	var r: int = n.n
	_reset()
	return r

func t_Controller__truth_tables() -> void:
	var expect := {
		"and": [false, false, false, true],
		"or": [false, true, true, true],
		"nand": [true, true, true, false],
		"nor": [true, false, false, false],
		"xor": [false, true, true, false],
	}
	var combos := [[false, false], [false, true], [true, false], [true, true]]
	for mode in expect:
		for i in 4:
			var got := await _ctrl_case(mode, combos[i][0], combos[i][1]) > 0
			check(got == expect[mode][i], "%s(%s,%s)" % [mode, combos[i][0], combos[i][1]], "fired=%s" % got)

func t_Controller__xor_three_inputs() -> void:
	# XOR is documented as 'exactly one sensor active'.
	var n := counter_node([["a", "bool", true], ["bb", "bool", true], ["cc", "bool", true]])
	var s := []
	for v in ["a", "bb", "cc"]:
		s.append(b("VariableSensor", {"variable_name": v, "evaluation_type": "equal", "value": "true"}))
	apply(n, [chain("c", s, [inc()], ctrl("xor"))])
	await frames(3)
	check(n.n == 0, "XOR with 3 active inputs must NOT fire (exactly-one semantics)", n.n)

func t_Controller__states() -> void:
	var n := counter_node([["m", "int", 0], ["go", "bool", false]])
	var states := [{"id": "idle", "name": "Idle"}, {"id": "run", "name": "Run"}]
	var go_s := b("VariableSensor", {"variable_name": "go", "evaluation_type": "equal", "value": "true"})
	apply(n, [
		chain("idle_count", [always()], [inc("n")], ctrl("and", {"state_id": "idle"})),
		chain("run_count", [always()], [inc("m")], ctrl("and", {"state_id": "run"})),
		chain("switch", [go_s], [b("StateActuator", {"state_id": "run"})], ctrl("and", {"all_states": true})),
	], states)
	await frames(5)
	check(n.n > 0 and n.m == 0, "only first state's chains run initially", [n.n, n.m])
	n.go = true
	await frames(2)
	var n_at: int = n.n
	await frames(5)
	check(n.n == n_at and n.m > 0, "after State action, only 'run' chains run", [n.n, n.m])
	check(n._logic_brick_get_state_signature() == "run", "state signature is run")


# ---------------- Delay ----------------
func t_DelaySensor__one_shot() -> void:
	var n := counter_node()
	apply(n, [chain("c", [b("DelaySensor", {"delay": "0.3", "duration": "0.0", "repeat": false})], [inc()])])
	await seconds(0.15)
	check(n.n == 0, "not fired before delay", n.n)
	await seconds(0.4)
	check(n.n == 1, "fires exactly once after delay (duration 0)", n.n)

func t_DelaySensor__duration() -> void:
	var n := counter_node()
	apply(n, [chain("c", [b("DelaySensor", {"delay": "0.1", "duration": "0.3", "repeat": false})], [inc()])])
	await seconds(0.7)
	# ~0.3s at 60fps ~= 18 frames active (process or physics)
	check(n.n >= 12 and n.n <= 24, "active for ~duration", n.n)
	var after: int = n.n
	await seconds(0.3)
	check(n.n == after, "stays off after duration (no repeat)", n.n)

func t_DelaySensor__repeat() -> void:
	var n := counter_node()
	apply(n, [chain("c", [b("DelaySensor", {"delay": "0.2", "duration": "0.0", "repeat": true})], [inc()])])
	await seconds(1.1)
	check(n.n >= 4 and n.n <= 6, "repeat with 0.2s delay fires ~5 times in 1.1s", n.n)

func t_DelaySensor__variable_delay() -> void:
	var n := counter_node([["wait", "float", 0.2]])
	apply(n, [chain("c", [b("DelaySensor", {"delay": "wait", "duration": "0.0"})], [inc()])])
	await seconds(0.5)
	check(n.n == 1, "delay from variable works", n.n)


# ---------------- Compare Variable ----------------
func _vs(eval: String, var_type: String, cur, props: Dictionary) -> bool:
	var n := counter_node([["x", var_type, cur]])
	var p := {"variable_name": "x", "evaluation_type": eval}
	p.merge(props, true)
	apply(n, [chain("c", [b("VariableSensor", p)], [inc()])])
	await frames(3)
	var r: bool = n.n > 0
	_reset()
	return r

func t_VariableSensor__comparisons() -> void:
	var cases := [
		["equal", "int", 5, {"value": "5"}, true], ["equal", "int", 4, {"value": "5"}, false],
		["not_equal", "int", 4, {"value": "5"}, true], ["not_equal", "int", 5, {"value": "5"}, false],
		["greater_than", "float", 5.5, {"value": "5"}, true], ["greater_than", "float", 5.0, {"value": "5"}, false],
		["less_than", "int", 4, {"value": "5"}, true], ["less_than", "int", 5, {"value": "5"}, false],
		["greater_or_equal", "int", 5, {"value": "5"}, true], ["greater_or_equal", "int", 4, {"value": "5"}, false],
		["less_or_equal", "int", 5, {"value": "5"}, true], ["less_or_equal", "int", 6, {"value": "5"}, false],
		["interval", "int", 5, {"min_value": "1", "max_value": "10"}, true], ["interval", "int", 11, {"min_value": "1", "max_value": "10"}, false],
		["equal", "String", "hello", {"value": "hello"}, true], ["equal", "String", "hi", {"value": "hello"}, false],
		["equal", "bool", true, {"value": "true"}, true],
	]
	for c in cases:
		var got := await _vs(c[0], c[1], c[2], c[3])
		check(got == c[4], "%s %s=%s %s" % [c[0], c[1], c[2], c[3]], "fired=%s" % got)

func t_VariableSensor__changed() -> void:
	var n := counter_node([["x", "int", 0]])
	apply(n, [chain("c", [b("VariableSensor", {"variable_name": "x", "evaluation_type": "changed"})], [inc()])])
	await frames(5)
	var base: int = n.n
	check(base <= 1, "changed: does not fire repeatedly while unchanged", base)
	n.x = 3
	await frames(5)
	check(n.n == base + 1, "changed: fires once on change", n.n - base)

func t_VariableSensor__array_modes() -> void:
	var cases := [
		["contains", ["a", "b"], {"value": "a", "item_type": "String"}, true],
		["does_not_contain", ["a", "b"], {"value": "z", "item_type": "String"}, true],
		["is_empty", [], {}, true],
		["is_not_empty", ["a"], {}, true],
		["size_equals", [1, 2], {"value": "2"}, true],
		["size_greater_than", [1, 2], {"value": "1"}, true],
		["size_less_than", [1, 2], {"value": "1"}, false],
	]
	for c in cases:
		var got := await _vs(c[0], "Array", c[1], c[2])
		check(got == c[3], "array %s %s" % [c[0], c[1]], "fired=%s" % got)

func t_VariableSensor__global() -> void:
	var gv := get_tree().root.get_node_or_null("GlobalVars")
	if not check(gv != null, "GlobalVars autoload present"):
		return
	var props := gv.get_property_list().filter(func(p): return p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE)
	check(true, "global vars available", props.map(func(p): return p["name"]))


# ---------------- Modify Variable ----------------
func _va(var_type: String, cur, props: Dictionary, frames_n: int = 1) -> Variant:
	var n := counter_node([["x", var_type, cur], ["src", var_type, cur]])
	var p := {"variable_name": "x"}
	p.merge(props, true)
	var once := b("DelaySensor", {"delay": "0", "duration": "0"})
	apply(n, [chain("c", [once], [b("VariableActuator", p)])])
	await frames(4)
	var r = n.x
	_reset()
	return r

func t_VariableActuator__modes() -> void:
	check(await _va("int", 1, {"mode": "assign", "value": "7"}) == 7, "assign int")
	check(await _va("int", 1, {"mode": "add", "value": "2"}) == 3, "adjust by +2")
	check(await _va("int", 5, {"mode": "add", "value": "-2"}) == 3, "adjust by -2")
	check(near(await _va("float", 1.0, {"mode": "add", "value": "0.5"}), 1.5), "adjust float")
	check(await _va("bool", false, {"mode": "toggle"}) == true, "toggle bool")
	check(await _va("bool", true, {"mode": "assign", "value": "false"}) == false, "assign bool false")
	var r = await _va("String", "mid", {"mode": "replace", "value": "new"})
	check(r == "new", "string replace", r)
	r = await _va("String", "mid", {"mode": "prepend", "value": "pre-"})
	check(r == "pre-mid", "string prepend", r)
	r = await _va("String", "mid", {"mode": "append", "value": "-post"})
	check(r == "mid-post", "string append", r)
	r = await _va("String", "mid", {"mode": "assign", "value": "hello world"})
	check(r == "hello world", "string assign plain text (no quotes)", r)
	r = await _va("int", 2, {"mode": "assign", "value": "x * 3 + 1"})
	check(r == 7, "assign math expression using itself", r)

func t_VariableActuator__copy() -> void:
	var n := counter_node([["x", "int", 0], ["y", "int", 42]])
	apply(n, [chain("c", [b("DelaySensor", {})], [b("VariableActuator", {"variable_name": "x", "mode": "copy", "source_variable": "y"})])])
	await frames(3)
	check(n.x == 42, "copy from y", n.x)

func t_VariableActuator__array_modes() -> void:
	var r = await _va("Array", ["a"], {"mode": "add_item", "value": "b", "item_type": "String"})
	check(r == ["a", "b"], "add_item", r)
	r = await _va("Array", ["a", "b"], {"mode": "remove_item", "value": "a", "item_type": "String"})
	check(r == ["b"], "remove_item", r)
	r = await _va("Array", [1, 2, 3], {"mode": "remove_at_index", "index": "1"})
	check(r == [1, 3], "remove_at_index", r)
	r = await _va("Array", [1, 2, 3], {"mode": "set_item_at_index", "index": "0", "value": "9", "item_type": "int"})
	check(r == [9, 2, 3], "set_item_at_index", r)
	r = await _va("Array", [1, 2], {"mode": "clear"})
	check(r == [], "clear", r)
	r = await _va("Array", [], {"mode": "add_item", "value": "Vector3(1,2,3)", "item_type": "Vector3"})
	check(r == [Vector3(1, 2, 3)], "add Vector3 item", r)

func t_VariableActuator__global() -> void:
	var gv := get_tree().root.get_node_or_null("GlobalVars")
	var names: Array = []
	for p in gv.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["type"] == TYPE_INT:
			names.append(p["name"])
	if names.is_empty():
		check(true, "no int GlobalVars to test (skipped)")
		return
	var g: String = names[0]
	var before: int = gv.get(g)
	var n := counter_node()
	apply(n, [chain("c", [b("DelaySensor", {})], [b("VariableActuator", {"variable_name": g, "mode": "add", "value": "5"})])])
	await frames(3)
	check(gv.get(g) == before + 5, "modifies GlobalVars when not local", [g, before, gv.get(g)])
	gv.set(g, before)


# ---------------- Signal Send / Receive ----------------
func _receiver(l: Node, name: String, sig: String, mode: String = "exact", delay: float = 0.0, store: String = "") -> Node3D:
	var r := body3d("Node3D", name)
	vars(r, [["n", "int", 0], ["got", "String", ""], ["gotn", "int", 0]])
	l.add_child(r)
	apply(r, [chain("rx", [b("MessageSensor", {"signal_name": sig, "match_mode": mode, "response_delay": delay, "store_value_in": store})], [inc()])])
	return r

func _sender(l: Node, props: Dictionary, sensor: Dictionary = {}) -> Node3D:
	var s := body3d("Node3D", "Sender")
	vars(s, [["dmg", "int", 12]])
	l.add_child(s)
	apply(s, [chain("tx", [sensor if not sensor.is_empty() else b("DelaySensor", {})], [b("MessageActuator", props)])])
	return s

func t_MessageActuator__everyone() -> void:
	var l := new_level3d()
	var r1 := _receiver(l, "R1", "hit")
	var r2 := _receiver(l, "R2", "hit")
	var r3 := _receiver(l, "R3", "other")
	_sender(l, {"signal_name": "hit", "send_to": "everyone"})
	await frames(4)
	check(r1.n == 1 and r2.n == 1, "everyone: both 'hit' receivers fire once", [r1.n, r2.n])
	check(r3.n == 0, "receiver for other signal ignores it", r3.n)

func t_MessageActuator__group() -> void:
	var l := new_level3d()
	var r1 := _receiver(l, "R1", "hit")
	var r2 := _receiver(l, "R2", "hit")
	r1.add_to_group("enemies")
	_sender(l, {"signal_name": "hit", "send_to": "group", "target_group": "enemies"})
	await frames(4)
	check(r1.n == 1 and r2.n == 0, "group: only group member fires", [r1.n, r2.n])

func t_MessageActuator__node_name() -> void:
	var l := new_level3d()
	var r1 := _receiver(l, "R1", "hit")
	var r2 := _receiver(l, "R2", "hit")
	_sender(l, {"signal_name": "hit", "send_to": "node_name", "target_name": "R2"})
	await frames(4)
	check(r1.n == 0 and r2.n == 1, "node_name: only R2 fires", [r1.n, r2.n])

func t_MessageActuator__value_store() -> void:
	var l := new_level3d()
	var r1 := _receiver(l, "R1", "hit", "exact", 0.0, "gotn")
	var r2 := _receiver(l, "R2", "hit", "exact", 0.0, "got")
	_sender(l, {"signal_name": "hit", "send_to": "everyone", "value": "dmg"})
	await frames(4)
	check(r1.gotn == 12, "variable value stored into int", r1.gotn)
	check(r2.got == "12", "variable value stored into String", r2.got)

func t_MessageActuator__reply_to_sender() -> void:
	var l := new_level3d()
	# A pings B; B replies 'pong' to sender; A counts pongs.
	var a := body3d("Node3D", "A")
	vars(a, [["n", "int", 0]])
	l.add_child(a)
	apply(a, [chain("tx", [b("DelaySensor", {})], [b("MessageActuator", {"signal_name": "ping", "send_to": "node_name", "target_name": "B"})]),
		chain("rx", [b("MessageSensor", {"signal_name": "pong"})], [inc()])])
	var bnode := body3d("Node3D", "B")
	l.add_child(bnode)
	apply(bnode, [chain("rx", [b("MessageSensor", {"signal_name": "ping"})], [b("MessageActuator", {"signal_name": "pong", "send_to": "reply_to_sender"})])])
	var c := body3d("Node3D", "C")
	vars(c, [["n", "int", 0]])
	l.add_child(c)
	apply(c, [chain("rx", [b("MessageSensor", {"signal_name": "pong"})], [inc()])])
	await frames(6)
	check(a.n == 1, "sender receives the reply", a.n)
	check(c.n == 0, "bystander does not receive reply", c.n)

func t_MessageSensor__match_modes() -> void:
	var l := new_level3d()
	var ex := _receiver(l, "Ex", "player_hit", "exact")
	var co := _receiver(l, "Co", "hit", "contains")
	var sw := _receiver(l, "Sw", "player", "starts_with")
	var sw2 := _receiver(l, "Sw2", "hit", "starts_with")
	var any := _receiver(l, "Any", "", "exact")
	_sender(l, {"signal_name": "player_hit"})
	await frames(4)
	check(ex.n == 1, "exact", ex.n)
	check(co.n == 1, "contains", co.n)
	check(sw.n == 1, "starts_with match", sw.n)
	check(sw2.n == 0, "starts_with non-match", sw2.n)
	check(any.n == 1, "blank name = any signal", any.n)

func t_MessageSensor__response_delay() -> void:
	var l := new_level3d()
	var r := _receiver(l, "R", "hit", "exact", 0.3)
	_sender(l, {"signal_name": "hit"})
	await seconds(0.15)
	check(r.n == 0, "not yet fired before delay", r.n)
	await seconds(0.35)
	check(r.n == 1, "fired once after delay", r.n)

func t_MessageSensor__burst_delay_queue() -> void:
	var l := new_level3d()
	var r := _receiver(l, "R", "hit", "exact", 0.1)
	var s := body3d("Node3D", "Sender")
	vars(s, [["k", "int", 0]])
	l.add_child(s)
	# send 3 signals on 3 consecutive frames
	apply(s, [chain("tx", [b("VariableSensor", {"variable_name": "k", "evaluation_type": "less_than", "value": "3"})],
		[b("MessageActuator", {"signal_name": "hit"}), b("VariableActuator", {"variable_name": "k", "mode": "add", "value": "1"})])])
	await seconds(0.5)
	check(r.n == 3, "each queued signal produces one response", r.n)


# ---------------- Random ----------------
func t_RandomSensor__chance() -> void:
	var n := counter_node([["m", "int", 0]])
	apply(n, [chain("a", [b("RandomSensor", {"trigger_mode": "chance", "chance_percent": 100.0})], [inc("n")]),
		chain("z", [b("RandomSensor", {"trigger_mode": "chance", "chance_percent": 0.0})], [inc("m")])])
	await frames(10)
	check(n.n >= 9, "100% always fires", n.n)
	check(n.m == 0, "0% never fires", n.m)

func t_RandomSensor__chance_50() -> void:
	var n := counter_node()
	apply(n, [chain("a", [b("RandomSensor", {"trigger_mode": "chance", "chance_percent": 50.0})], [inc()])])
	await frames(200)
	check(n.n > 60 and n.n < 140, "50% fires about half the frames", n.n)

func t_RandomSensor__range_and_store() -> void:
	var n := counter_node([["roll", "int", -1]])
	apply(n, [chain("a", [b("RandomSensor", {"trigger_mode": "range", "target_min": 0, "target_max": 100, "store_value": true, "value_variable": "roll"})], [inc()])])
	await frames(10)
	check(n.roll >= 0 and n.roll <= 100, "stored roll within range", n.roll)

func t_RandomSensor__value() -> void:
	var n := counter_node([["roll", "int", -999]])
	apply(n, [chain("a", [b("RandomSensor", {"trigger_mode": "value", "target_value": 3, "store_value": true, "value_variable": "roll"})], [inc()])])
	await frames(300)
	check(n.n > 0 and n.n < 30, "value mode fires occasionally (~1%)", n.n)

func t_RandomSensor__seed_reproducible() -> void:
	var seqs: Array = []
	for rep in 2:
		var n := counter_node([["roll", "int", -1]])
		apply(n, [chain("a", [b("RandomSensor", {"trigger_mode": "range", "target_min": 0, "target_max": 1000, "use_seed": true, "seed_value": 1234, "store_value": true, "value_variable": "roll"})],
			[inc()])])
		var s: Array = await sample(n, "roll", 6)
		seqs.append(s)
		_reset()
	check(seqs[0] == seqs[1] and seqs[0].filter(func(v): return v >= 0).size() >= 4 and seqs[0].slice(1).any(func(v): return v != seqs[0][1]), "same seed -> same (varying) sequence", seqs)

func _ra(dist: String, var_type: String, props: Dictionary) -> Array:
	var n := counter_node([["x", var_type, 0 if var_type != "bool" else false]])
	var p := {"variable_name": "x", "distribution": dist}
	p.merge(props, true)
	apply(n, [chain("a", [always()], [b("RandomActuator", p)])])
	await frames(2)
	var r: Array = await sample(n, "x", 150)
	_reset()
	return r

func t_VariableActuator__array_item_from_variable() -> void:
	# Tooltip: values "can use variables or math expressions".
	var n := counter_node([["x", "int", 7], ["arr", "Array", []], ["v", "Vector3", "Vector3(1, 2, 3)"], ["arr3", "Array", []]])
	apply(n, [chain("a", [b("DelaySensor", {})], [
		b("VariableActuator", {"variable_name": "arr", "mode": "add_item", "value": "x", "item_type": "int"}),
		b("VariableActuator", {"variable_name": "arr", "mode": "add_item", "value": "x * 2", "item_type": "int"}),
		b("VariableActuator", {"variable_name": "arr3", "mode": "add_item", "value": "v", "item_type": "Vector3"}),
	])])
	await frames(3)
	check(n.arr == [7, 14], "add_item with a variable / math value adds its value", n.arr)
	check(n.arr3 == [Vector3(1, 2, 3)], "add_item with a Vector3 variable", n.arr3)

func t_RandomActuator__distributions() -> void:
	var r := await _ra("bool_constant", "bool", {"bool_value": true})
	check(not r.is_empty() and r.all(func(v): return v == true), "bool constant", r.slice(0, 5))
	r = await _ra("bool_uniform", "bool", {})
	check(r.has(true) and r.has(false), "bool uniform gives both", r.count(true))
	r = await _ra("bool_bernoulli", "bool", {"bool_probability": 0.0})
	check(not r.is_empty() and not r.has(true), "bernoulli p=0 always false", r.count(true))
	r = await _ra("int_constant", "int", {"int_value": 7})
	check(not r.is_empty() and r.all(func(v): return v == 7), "int constant", r.slice(0, 5))
	r = await _ra("int_uniform", "int", {"int_min": 3, "int_max": 5})
	check(not r.is_empty() and r.all(func(v): return v >= 3 and v <= 5) and r.has(3) and r.has(5), "int uniform inclusive 3..5", [r.min(), r.max()])
	r = await _ra("int_poisson", "int", {"int_lambda": 4.0})
	var mean := 0.0
	for v in r: mean += v
	mean /= max(1, r.size())
	check(r.size() > 0 and mean > 2.5 and mean < 5.5 and r.min() >= 0, "poisson mean ~4", mean)
	r = await _ra("float_constant", "float", {"float_value": 2.5})
	check(not r.is_empty() and r.all(func(v): return near(v, 2.5)), "float constant", r.slice(0, 3))
	r = await _ra("float_uniform", "float", {"float_min": 1.0, "float_max": 2.0})
	check(not r.is_empty() and r.min() >= 1.0 and r.max() <= 2.0, "float uniform range", [r.min(), r.max()])
	r = await _ra("float_normal", "float", {"float_mean": 10.0, "float_stddev": 1.0})
	mean = 0.0
	for v in r: mean += v
	mean /= max(1, r.size())
	check(r.size() > 0 and mean > 9.5 and mean < 10.5, "normal mean ~10", mean)
	r = await _ra("float_neg_exp", "float", {"float_lambda": 2.0})
	mean = 0.0
	for v in r: mean += v
	mean /= max(1, r.size())
	check(r.size() > 0 and r.min() >= 0.0 and mean > 0.3 and mean < 0.75, "neg exp mean ~0.5 (rate 2)", mean)


# ---------------- Input Map ----------------
func _ensure_actions() -> void:
	for a in ["lb_a", "lb_left", "lb_right"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)

func t_InputMapSensor__pressed_modes() -> void:
	_ensure_actions()
	var n := counter_node([["jp", "int", 0], ["jr", "int", 0], ["inv", "int", 0]])
	apply(n, [
		chain("p", [b("InputMapSensor", {"input_mode": "pressed", "action_name": "lb_a"})], [inc("n")]),
		chain("jp", [b("InputMapSensor", {"input_mode": "just_pressed", "action_name": "lb_a"})], [inc("jp")]),
		chain("jr", [b("InputMapSensor", {"input_mode": "just_released", "action_name": "lb_a"})], [inc("jr")]),
		chain("inv", [b("InputMapSensor", {"input_mode": "pressed", "action_name": "lb_a", "invert": true})], [inc("inv")]),
	])
	await frames(5)
	check(n.n == 0 and n.jp == 0, "nothing before press", [n.n, n.jp])
	check(n.inv >= 4, "inverted fires while not pressed", n.inv)
	var inv0: int = n.inv
	Input.action_press("lb_a")
	await frames(10)
	check(n.n >= 8, "pressed fires while held", n.n)
	check(n.jp == 1, "just_pressed fires once", n.jp)
	check(n.inv - inv0 <= 1, "inverted stops while pressed", n.inv - inv0)
	Input.action_release("lb_a")
	await frames(5)
	check(n.jr == 1, "just_released fires once", n.jr)

func t_InputMapSensor__any() -> void:
	_ensure_actions()
	var n := counter_node([["jp", "int", 0], ["jr", "int", 0]])
	apply(n, [
		chain("p", [b("InputMapSensor", {"input_mode": "any_pressed"})], [inc("n")]),
		chain("jp", [b("InputMapSensor", {"input_mode": "any_just_pressed"})], [inc("jp")]),
		chain("jr", [b("InputMapSensor", {"input_mode": "any_just_released"})], [inc("jr")]),
	])
	await frames(3)
	check(n.n == 0, "any_pressed idle", n.n)
	Input.action_press("lb_right")
	await frames(5)
	check(n.n >= 4 and n.jp == 1, "any pressed / any just pressed", [n.n, n.jp])
	Input.action_release("lb_right")
	await frames(3)
	check(n.jr == 1, "any just released", n.jr)

func t_InputMapSensor__axis() -> void:
	_ensure_actions()
	var n := counter_node([["ax", "float", 0.0], ["idle", "int", 0]])
	apply(n, [
		chain("a", [b("InputMapSensor", {"input_mode": "axis", "negative_action": "lb_left", "positive_action": "lb_right", "store_in": "ax"})], [inc("n")]),
		chain("i", [b("InputMapSensor", {"input_mode": "axis", "negative_action": "lb_left", "positive_action": "lb_right", "invert": true})], [inc("idle")]),
	])
	await frames(3)
	check(n.n == 0 and n.idle >= 2, "axis centred: off, inverted on", [n.n, n.idle])
	Input.action_press("lb_left")
	await frames(3)
	check(near(n.ax, -1.0) and n.n >= 2, "axis left -> -1 stored", n.ax)
	Input.action_release("lb_left")
	Input.action_press("lb_right", 0.05)
	await frames(3)
	var before: int = n.n
	await frames(3)
	check(n.n == before, "deadzone 0.1 ignores 0.05", [n.ax, n.n - before])

func t_InputMapSensor__repeat_every() -> void:
	_ensure_actions()
	var n := counter_node()
	apply(n, [chain("p", [b("InputMapSensor", {"input_mode": "pressed", "action_name": "lb_a", "repeat_every": "0.25"})], [inc()])])
	Input.action_press("lb_a")
	await seconds(1.05)
	check(n.n >= 4 and n.n <= 5, "held 1s with 0.25 repeat -> ~4-5 fires", n.n)

func t_InputMapSensor__missing_action() -> void:
	var n := counter_node()
	apply(n, [chain("p", [b("InputMapSensor", {"input_mode": "pressed", "action_name": "does_not_exist", "invert": true})], [inc()])])
	await frames(5)
	check(n.n == 0, "missing action never fires, even inverted", n.n)


# ---------------- Group trigger / action ----------------
func t_GroupSensor__checks() -> void:
	var l := new_level3d()
	var other := body3d("Node3D", "Other")
	l.add_child(other)
	var n := body3d("Node3D", "Obj")
	vars(n, [["inn", "int", 0], ["notin", "int", 0], ["jj", "int", 0], ["jl", "int", 0], ["cnt", "int", 0], ["cstore", "int", -1], ["oth", "int", 0]])
	l.add_child(n)
	apply(n, [
		chain("a", [b("GroupSensor", {"check": "in_group", "group_name": "g"})], [inc("inn")]),
		chain("b", [b("GroupSensor", {"check": "not_in_group", "group_name": "g"})], [inc("notin")]),
		chain("c", [b("GroupSensor", {"check": "just_joined", "group_name": "g"})], [inc("jj")]),
		chain("d", [b("GroupSensor", {"check": "just_left", "group_name": "g"})], [inc("jl")]),
		chain("e", [b("GroupSensor", {"check": "count", "group_name": "g", "evaluation_type": "equal", "value": "2", "store_count_in": "cstore"})], [inc("cnt")]),
		chain("f", [b("GroupSensor", {"check": "in_group", "group_name": "g", "target_node": "Other"})], [inc("oth")]),
	])
	await frames(3)
	check(n.inn == 0 and n.notin >= 2, "not in group initially", [n.inn, n.notin])
	n.add_to_group("g")
	await frames(3)
	check(n.inn >= 2 and n.jj == 1, "in_group / just_joined", [n.inn, n.jj])
	check(n.cstore == 1 and n.cnt == 0, "count=1 stored, equal 2 false", [n.cstore, n.cnt])
	other.add_to_group("g")
	await frames(3)
	check(n.cnt >= 2 and n.cstore == 2, "count equal 2", [n.cnt, n.cstore])
	check(n.oth >= 2, "target_node checks the other node", n.oth)
	n.remove_from_group("g")
	await frames(3)
	check(n.jl == 1, "just_left", n.jl)

func t_GroupActuator__modes() -> void:
	var l := new_level3d()
	var n := body3d("Node3D", "Obj")
	l.add_child(n)
	var t := body3d("Node3D", "Target")
	l.add_child(t)
	t.add_to_group("old")
	apply(n, [chain("a", [b("DelaySensor", {})], [
		b("GroupActuator", {"mode": "add", "group_name": "alpha"}),
		b("GroupActuator", {"mode": "add", "group_name": "beta", "target_node": "Target"}),
		b("GroupActuator", {"mode": "change", "from_group": "old", "to_group": "new", "target_node": "Target"}),
	])])
	await frames(3)
	check(n.is_in_group("alpha"), "add self")
	check(t.is_in_group("beta"), "add named target")
	check(t.is_in_group("new") and not t.is_in_group("old"), "change old->new", t.get_groups())
	_reset()
	l = new_level3d()
	n = body3d("Node3D", "Obj")
	n.add_to_group("alpha")
	l.add_child(n)
	apply(n, [chain("a", [b("DelaySensor", {})], [b("GroupActuator", {"mode": "remove", "group_name": "alpha"})])])
	await frames(3)
	check(not n.is_in_group("alpha"), "remove self")


# ---------------- Get Variable ----------------
func t_GetVariableActuator__sources() -> void:
	var l := new_level3d()
	var src := body3d("Node3D", "Src")
	vars(src, [["hp", "int", 77]])
	l.add_child(src)
	apply(src, [chain("noop", [b("AlwaysSensor", {"enabled": false})], [inc("hp")])])
	var n := body3d("Node3D", "Obj")
	vars(n, [["mine", "int", 5], ["a", "int", 0], ["bb", "int", 0], ["cc", "int", -1]])
	l.add_child(n)
	apply(n, [chain("g", [b("DelaySensor", {})], [
		b("GetVariableActuator", {"source": "node_name", "source_node_name": "Src", "variable_name": "hp", "store_as": "a"}),
		b("GetVariableActuator", {"source": "self", "variable_name": "mine", "store_as": "bb"}),
		b("GetVariableActuator", {"source": "node_name", "source_node_name": "Nope", "variable_name": "hp", "store_as": "cc", "fallback_value": "9"}),
	])])
	await frames(4)
	check(n.a == 77, "get from named node", n.a)
	check(n.bb == 5, "get from self", n.bb)
	check(n.cc == 9, "fallback when node missing", n.cc)


# ---------------- Action Active (ActuatorSensor) ----------------
func t_ActuatorSensor__active_inactive() -> void:
	var n := counter_node([["go", "bool", false], ["on", "int", 0], ["off", "int", 0]])
	var named := b("VariableActuator", {"variable_name": "n", "mode": "add", "value": "1"})
	named["instance_name"] = "Mover"
	apply(n, [
		chain("m", [b("VariableSensor", {"variable_name": "go", "evaluation_type": "equal", "value": "true"})], [named]),
		chain("x", [b("ActuatorSensor", {"actuator_name": "Mover", "trigger_on": "active"})], [inc("on")]),
		chain("y", [b("ActuatorSensor", {"actuator_name": "Mover", "trigger_on": "inactive"})], [inc("off")]),
	])
	await frames(4)
	check(n.on == 0 and n.off >= 3, "inactive while chain off", [n.on, n.off])
	n.go = true
	await frames(4)
	check(n.on >= 3, "active while chain on", n.on)
