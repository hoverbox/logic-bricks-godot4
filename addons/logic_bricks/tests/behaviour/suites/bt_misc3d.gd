extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## Remaining 3D / common bricks.

func once() -> Dictionary:
	return b("DelaySensor", {})

func when_var(v: String) -> Dictionary:
	return b("VariableSensor", {"variable_name": v, "evaluation_type": "equal", "value": "true"})

func inc(v: String = "n") -> Dictionary:
	return b("VariableActuator", {"variable_name": v, "mode": "add", "value": "1"})

func obj(name: String = "Obj", pos := Vector3(0, 1, 0), cls: String = "Node3D", extra: Array = []) -> Node3D:
	if level == null:
		new_level3d()
	var o: Node3D = body3d(cls, name, pos)
	var vl: Array = [["n", "int", 0]]
	vl.append_array(extra)
	vars(o, vl)
	level.add_child(o)
	return o


# ---------------- Waypoint Path ----------------
func _wp(props: Dictionary, secs: float) -> Array:
	new_level3d()
	var o := obj("Walker", Vector3(0, 1, 0))
	var p := {"path_source": "node_positions", "waypoints": ["4,1,0", "4,1,4"], "speed": "8.0", "arrival_distance": "0.3"}
	p.merge(props, true)
	apply(o, [chain("w", [always()], [b("WaypointPathActuator", p)])])
	var trace: Array = []
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		trace.append(o.global_position)
	_reset()
	return trace

func _visited(trace: Array, pt: Vector3, eps := 0.5) -> bool:
	return trace.any(func(v): return Vector3(v).distance_to(pt) < eps)

func t_WaypointPathActuator__loop_modes() -> void:
	var tr := await _wp({"loop_mode": "once"}, 2.5)
	check(_visited(tr, Vector3(4, 1, 0)) and _visited(tr, Vector3(4, 1, 4)), "once visits both", [tr.front(), tr.back()])
	check(Vector3(tr.back()).distance_to(Vector3(4, 1, 4)) < 0.5, "once stops at last", tr.back())
	tr = await _wp({"loop_mode": "loop"}, 3.0)
	var back_to_first := false
	var seen_second := false
	for v in tr:
		if Vector3(v).distance_to(Vector3(4, 1, 4)) < 0.5:
			seen_second = true
		elif seen_second and Vector3(v).distance_to(Vector3(4, 1, 0)) < 0.5:
			back_to_first = true
	check(back_to_first, "loop returns to first waypoint", tr.back())
	tr = await _wp({"loop_mode": "ping_pong", "waypoints": ["4,1,0", "4,1,4", "0,1,4"]}, 3.5)
	check(_visited(tr, Vector3(0, 1, 4)), "ping pong reaches end", tr.back())

func t_WaypointPathActuator__move_to_point() -> void:
	var tr := await _wp({"loop_mode": "move_to_point", "point_index": "1"}, 1.5)
	check(Vector3(tr.back()).distance_to(Vector3(4, 1, 4)) < 0.5, "move to point index 1", tr.back())

func t_WaypointPathActuator__face_direction() -> void:
	new_level3d()
	var o := obj("Walker", Vector3(0, 1, 0))
	apply(o, [chain("w", [always()], [b("WaypointPathActuator", {"waypoints": ["10,1,0"], "speed": "3", "face_direction": true, "loop_mode": "once"})])])
	await seconds(0.5)
	var f1: Vector3 = -o.global_transform.basis.z
	var f2: Vector3 = o.global_transform.basis.z
	check(f1.dot(Vector3.RIGHT) > 0.9 or f2.dot(Vector3.RIGHT) > 0.9, "faces travel direction (some axis)", [f1, f2])
	check(f1.dot(Vector3.RIGHT) > 0.9, "-Z (Godot forward) faces travel direction", f1)

func t_WaypointPathActuator__path3d() -> void:
	new_level3d()
	var o := obj("Walker", Vector3(0, 1, 0))
	var path := Path3D.new(); path.name = "WaypointPath3D"
	var c := Curve3D.new()
	c.add_point(Vector3(0, 0, 0)); c.add_point(Vector3(5, 0, 0)); c.add_point(Vector3(5, 0, 5))
	path.curve = c
	o.add_child(path)
	apply(o, [chain("w", [always()], [b("WaypointPathActuator", {"path_source": "path3d", "speed": "8", "loop_mode": "once"})])])
	await seconds(2.0)
	check(o.global_position.distance_to(Vector3(5, 1, 5)) < 0.6, "follows Path3D to end", o.global_position)


# ---------------- Interact ----------------
func t_InteractSensor__reach_and_press() -> void:
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
	new_level3d()
	var chest := obj("Chest", Vector3(0, 0.5, -1.5), "Node3D", [["opened", "int", 0], ["near", "int", 0]])
	var player: Node3D = body3d("CharacterBody3D", "Player", Vector3(0, 0.5, 0))
	player.add_to_group("player")
	level.add_child(player)
	var prompt := Label3D.new(); prompt.name = "Prompt"; prompt.visible = false; chest.add_child(prompt)
	apply(chest, [chain("a", [b("InteractSensor", {"action_name": "interact", "fire_when": "pressed", "range": 2.0, "max_angle": 70.0, "prompt_node": "Prompt"})], [inc("opened")]),
		chain("b", [b("InteractSensor", {"action_name": "interact", "fire_when": "in_reach", "range": 2.0, "max_angle": 70.0})], [inc("near")])])
	await frames(4)
	check(chest.near > 0, "in reach while facing (player -Z toward chest)", chest.near)
	check(prompt.visible, "prompt shown in reach", prompt.visible)
	Input.action_press("interact")
	await frames(3)
	Input.action_release("interact")
	await frames(2)
	check(chest.opened == 1, "press fires once", chest.opened)
	player.rotation.y = PI  # face away
	var n0: int = chest.near
	await frames(4)
	check(chest.near == n0, "facing away: out of reach", [n0, chest.near])
	player.rotation.y = 0
	player.position = Vector3(0, 0.5, 5)
	await frames(4)
	check(not prompt.visible, "prompt hidden when far", prompt.visible)


# ---------------- Rank ----------------
func t_RankActuator__variable() -> void:
	new_level3d()
	var racers: Array = []
	for i in 3:
		var r := obj("R%d" % i, Vector3(i, 1, 0), "Node3D", [["score", "int", [5, 20, 10][i]], ["place", "int", 0], ["ptxt", "String", ""], ["tot", "int", 0]])
		r.add_to_group("racers")
		racers.append(r)
	for r in racers:
		apply(r, [chain("k", [always()], [b("RankActuator", {"group": "racers", "rank_by": "variable", "variable_name": "score", "highest_first": true, "store_place_in": "place", "store_place_text_in": "ptxt", "store_total_in": "tot"})])])
	await frames(4)
	check(racers[1].place == 1 and racers[2].place == 2 and racers[0].place == 3, "places by score (highest first)", racers.map(func(r): return r.place))
	check(racers[1].ptxt == "1st" and racers[0].tot == 3, "place text and total", [racers[1].ptxt, racers[0].tot])


# ---------------- Select ----------------
func t_SelectActuator__self_modes() -> void:
	new_level3d()
	var u := obj("Unit", Vector3.ZERO, "Node3D", [["cmd", "int", 0]])
	u.add_to_group("units")
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	var c := func(v): return b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": str(v)})
	apply(u, [chain("a", [c.call(1)], [b("SelectActuator", {"mode": "select_self"}), clr]),
		chain("b", [c.call(2)], [b("SelectActuator", {"mode": "deselect_self"}), clr]),
		chain("t", [c.call(3)], [b("SelectActuator", {"mode": "toggle_self"}), clr]),
		chain("all", [c.call(4)], [b("SelectActuator", {"mode": "select_all"}), clr]),
		chain("clr", [c.call(5)], [b("SelectActuator", {"mode": "clear"}), clr])])
	var u2 := obj("Unit2", Vector3.ZERO)
	u2.add_to_group("units")
	u.cmd = 1; await frames(3)
	check(u.is_in_group("selected"), "select self")
	u.cmd = 2; await frames(3)
	check(not u.is_in_group("selected"), "deselect self")
	u.cmd = 3; await frames(3)
	check(u.is_in_group("selected"), "toggle self on")
	u.cmd = 4; await frames(3)
	check(u2.is_in_group("selected"), "select all")
	u.cmd = 5; await frames(3)
	check(get_tree().get_nodes_in_group("selected").is_empty(), "clear selection")


# ---------------- Inventory ----------------
func t_InventoryActuator__add_remove_sensor() -> void:
	new_level3d()
	var o := obj("Bag", Vector3.ZERO, "Node3D", [["inventory", "Array", []], ["cmd", "int", 0], ["has", "int", 0], ["cnt", "int", 0], ["empty", "int", 0], ["chg", "int", 0]])
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	var c := func(v): return b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": str(v)})
	apply(o, [chain("a", [c.call(1)], [b("InventoryActuator", {"action": "add_item", "item": "apple", "amount": 3}), clr]),
		chain("r", [c.call(2)], [b("InventoryActuator", {"action": "remove_item", "item": "apple", "amount": 2}), clr]),
		chain("x", [c.call(3)], [b("InventoryActuator", {"action": "clear"}), clr]),
		chain("s1", [b("InventorySensor", {"check": "has_item", "item": "apple", "amount": 2, "store_count": "cnt"})], [inc("has")]),
		chain("s2", [b("InventorySensor", {"check": "is_empty"})], [inc("empty")]),
		chain("s3", [b("InventorySensor", {"check": "changed"})], [inc("chg")])])
	await frames(3)
	var chg0: int = o.chg
	check(o.empty > 0 and o.has == 0, "empty at start", [o.empty, o.has])
	o.cmd = 1; await frames(3)
	check(o.has > 0 and o.cnt == 3, "has 3 apples", [o.has, o.cnt, o.inventory])
	check(o.chg == chg0 + 1, "changed fires once", [chg0, o.chg])
	o.cmd = 2; await frames(3)
	var h: int = o.has
	await frames(2)
	check(o.has == h and o.cnt == 1, "after removing 2: 1 left, has>=2 false", [o.cnt, o.inventory])
	o.cmd = 3; await frames(3)
	check(o.inventory.filter(func(s): return s != null and not (s is Dictionary and s.is_empty())).is_empty(), "clear empties", o.inventory)


# ---------------- Game / Preload / Cursor / Mouse ----------------
func t_GameActuator__pause_toggle_screenshot() -> void:
	new_level3d()
	var o := obj("Mgr", Vector3.ZERO, "Node3D", [["cmd", "int", 0]])
	o.process_mode = Node.PROCESS_MODE_ALWAYS
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	var c := func(v): return b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": str(v)})
	apply(o, [chain("p", [c.call(1)], [b("GameActuator", {"action": "pause"}), clr]),
		chain("u", [c.call(2)], [b("GameActuator", {"action": "unpause"}), clr]),
		chain("t", [c.call(3)], [b("GameActuator", {"action": "toggle_pause"}), clr]),
		chain("s", [c.call(4)], [b("GameActuator", {"action": "screenshot", "screenshot_path": "user://lb_shot.png"}), clr])])
	o.process_mode = Node.PROCESS_MODE_ALWAYS
	o.cmd = 1; await frames(3)
	check(get_tree().paused, "pause")
	o.cmd = 2; await frames(3)
	check(not get_tree().paused, "unpause")
	o.cmd = 3; await frames(3)
	check(get_tree().paused, "toggle -> paused")
	o.cmd = 3; await frames(3)
	check(not get_tree().paused, "toggle -> unpaused")
	get_tree().paused = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://lb_shot.png"))
	o.cmd = 4; await frames(5)
	check(FileAccess.file_exists("user://lb_shot.png"), "screenshot saved")

func t_PreloadActuator__immediate() -> void:
	new_level3d()
	var o := obj("Loader", Vector3.ZERO, "Node3D", [["done", "int", 0]])
	o.add_to_group("listeners")
	apply(o, [chain("p", [once()], [b("PreloadActuator", {"load_mode": "immediate_(blocking)", "resources": ["res://addons/logic_bricks/tests/behaviour/assets/coin.tscn"], "on_complete_signal": true, "signal_group": "listeners", "signal_message": "preload_done"})]),
		chain("r", [b("MessageSensor", {"signal_name": "preload_done"})], [inc("done")])])
	await frames(5)
	check(o.done == 1, "preload_done signal received (immediate)", o.done)
	_reset()
	new_level3d()
	o = obj("Loader", Vector3.ZERO, "Node3D", [["done", "int", 0]])
	o.add_to_group("listeners")
	apply(o, [chain("p", [once()], [b("PreloadActuator", {"load_mode": "background_(threaded)", "resources": ["res://addons/logic_bricks/tests/behaviour/assets/bullet.tscn"], "on_complete_signal": true, "signal_group": "listeners", "signal_message": "preload_done"})]),
		chain("r", [b("MessageSensor", {"signal_name": "preload_done"})], [inc("done")])])
	await seconds(1.0)
	check(o.done == 1, "preload_done signal received (background)", o.done)

func t_MouseActuator__cursor_visibility() -> void:
	new_level3d()
	var o := obj()
	apply(o, [chain("m", [once()], [b("MouseActuator", {"mode": "cursor_visibility", "cursor_visible": false})])])
	await frames(3)
	check(Input.mouse_mode != Input.MOUSE_MODE_VISIBLE, "cursor hidden/captured", Input.mouse_mode)
	_reset()
	new_level3d()
	o = obj()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	apply(o, [chain("m", [once()], [b("MouseActuator", {"mode": "cursor_visibility", "cursor_visible": true})])])
	await frames(3)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "cursor visible", Input.mouse_mode)

func t_MouseActuator__mouse_look() -> void:
	new_level3d()
	var o := obj("Head", Vector3(0, 1, 0))
	apply(o, [chain("m", [always()], [b("MouseActuator", {"mode": "mouse_look", "x_sensitivity": 0.1, "y_sensitivity": 0.1, "recenter_cursor": false})])])
	await frames(3)
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(100, 0)
	ev.screen_relative = Vector2(100, 0)
	Input.parse_input_event(ev)
	await frames(3)
	check(absf(o.rotation.y) > 0.01, "mouse motion turns yaw", o.rotation)

func t_MouseSensor__button_wheel() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["pr", "int", 0], ["held", "int", 0], ["rel", "int", 0], ["wu", "int", 0], ["mv", "int", 0]])
	apply(o, [chain("a", [b("MouseSensor", {"detection_type": "button", "mouse_button": "left", "button_state": "pressed", "ignore_ui": false})], [inc("pr")]),
		chain("b", [b("MouseSensor", {"detection_type": "button", "mouse_button": "left", "button_state": "held", "ignore_ui": false})], [inc("held")]),
		chain("c", [b("MouseSensor", {"detection_type": "button", "mouse_button": "left", "button_state": "released", "ignore_ui": false})], [inc("rel")]),
		chain("d", [b("MouseSensor", {"detection_type": "wheel", "wheel_direction": "up", "ignore_ui": false})], [inc("wu")]),
		chain("e", [b("MouseSensor", {"detection_type": "movement", "movement_threshold": 0.1})], [inc("mv")])])
	await frames(3)
	var down := InputEventMouseButton.new(); down.button_index = MOUSE_BUTTON_LEFT; down.pressed = true; down.position = Vector2(100, 100)
	Input.parse_input_event(down)
	await frames(5)
	check(o.pr == 1, "pressed fires once", o.pr)
	check(o.held >= 3, "held fires while down", o.held)
	var up := InputEventMouseButton.new(); up.button_index = MOUSE_BUTTON_LEFT; up.pressed = false; up.position = Vector2(100, 100)
	Input.parse_input_event(up)
	await frames(3)
	check(o.rel == 1, "released fires once", o.rel)
	var wh := InputEventMouseButton.new(); wh.button_index = MOUSE_BUTTON_WHEEL_UP; wh.pressed = true
	Input.parse_input_event(wh)
	var wh2 := InputEventMouseButton.new(); wh2.button_index = MOUSE_BUTTON_WHEEL_UP; wh2.pressed = false
	Input.parse_input_event(wh2)
	await frames(3)
	check(o.wu == 1, "wheel up fires once", o.wu)
	get_viewport().warp_mouse(Vector2(300, 200))
	await frames(2)
	get_viewport().warp_mouse(Vector2(400, 260))
	await frames(2)
	check(o.mv >= 1, "movement detected", o.mv)


# ---------------- Tween (common) ----------------
func t_TweenActuator__property() -> void:
	new_level3d()
	var o := obj("O", Vector3(0, 0, 0))
	apply(o, [chain("t", [once()], [b("TweenActuator", {"property": "position:y", "target_value": "3.0", "duration": "0.4"})])])
	await seconds(0.2)
	var mid: float = o.position.y
	await seconds(0.4)
	check(mid > 0.5 and mid < 2.8 and near(o.position.y, 3.0, 0.05), "tween position:y to 3", [mid, o.position.y])

func t_TweenActuator__default_on_3d() -> void:
	new_level3d()
	var o := obj()
	apply(o, [chain("t", [once()], [b("TweenActuator", {})])])
	await frames(5)
	check(true, "default Tween (modulate:a) on a 3D node: see runtime errors")


# ---------------- Sprite Frames (AnimatedSprite3D) ----------------
func t_SpriteFramesActuator__play_stop() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["cmd", "int", 0]])
	var spr := AnimatedSprite3D.new(); spr.name = "AnimatedSprite3D"
	var sf := SpriteFrames.new()
	sf.add_animation("run")
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	sf.add_frame("run", ImageTexture.create_from_image(img))
	sf.add_frame("run", ImageTexture.create_from_image(img))
	spr.sprite_frames = sf
	o.add_child(spr)
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	var c := func(v): return b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": str(v)})
	apply(o, [chain("p", [c.call(1)], [b("SpriteFramesActuator", {"mode": "play", "animation_name": "run", "speed_scale": "2.0", "target_node": "AnimatedSprite3D"}), clr]),
		chain("s", [c.call(2)], [b("SpriteFramesActuator", {"mode": "stop", "target_node": "AnimatedSprite3D"}), clr]),
		chain("z", [c.call(3)], [b("SpriteFramesActuator", {"mode": "pause", "target_node": "AnimatedSprite3D"}), clr])])
	o.cmd = 1; await frames(3)
	check(spr.is_playing() and spr.animation == "run" and near(spr.speed_scale, 2.0), "play run x2", [spr.is_playing(), spr.animation, spr.speed_scale])
	o.cmd = 3; await frames(3)
	check(not spr.is_playing(), "pause")
	o.cmd = 1; await frames(3)
	o.cmd = 2; await frames(3)
	check(not spr.is_playing(), "stop")


# ---------------- Animation Tree ----------------
func t_AnimationTreeActuator__state_and_param() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["cmd", "int", 0], ["in_run", "int", 0]])
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for nm in ["idle", "run"]:
		var a := Animation.new(); a.length = 1.0; a.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(nm, a)
	ap.add_animation_library("", lib)
	o.add_child(ap)
	var sm := AnimationNodeStateMachine.new()
	var n1 := AnimationNodeAnimation.new(); n1.animation = "idle"
	var n2 := AnimationNodeAnimation.new(); n2.animation = "run"
	sm.add_node("idle", n1); sm.add_node("run", n2)
	var t1 := AnimationNodeStateMachineTransition.new()
	sm.add_transition("Start", "idle", t1)
	sm.add_transition("idle", "run", AnimationNodeStateMachineTransition.new())
	sm.add_transition("run", "idle", AnimationNodeStateMachineTransition.new())
	var tree := AnimationTree.new(); tree.name = "AnimationTree"
	tree.tree_root = sm
	tree.anim_player = NodePath("../AnimationPlayer")
	tree.active = true
	o.add_child(tree)
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	apply(o, [chain("g", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "1"})], [b("AnimationTreeActuator", {"mode": "go_to_state", "state_name": "run"}), clr]),
		chain("s", [b("AnimationTreeSensor", {})], [inc("in_run")])])
	await seconds(0.3)
	o.cmd = 1
	await seconds(0.5)
	var pb: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
	check(pb.get_current_node() == "run", "go to state run", pb.get_current_node())


# ---------------- Progress Bar (3D domain, UI node in scene) ----------------
func t_ProgressBarActuator__value_min_max() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["hp", "float", 30.0]])
	var cl := CanvasLayer.new(); level.add_child(cl)
	var pb := ProgressBar.new(); pb.name = "ProgressBar"; cl.add_child(pb)
	apply(o, [chain("p", [always()], [b("ProgressBarActuator", {"target_node_name": "ProgressBar", "set_value": true, "value": "hp", "set_min": true, "min_value": "10", "set_max": true, "max_value": "50"})])])
	await frames(3)
	check(near(pb.value, 30.0) and near(pb.min_value, 10.0) and near(pb.max_value, 50.0), "value/min/max", [pb.value, pb.min_value, pb.max_value])
	o.hp = 45.0
	await frames(2)
	check(near(pb.value, 45.0), "follows variable", pb.value)

func t_ProgressBarActuator__transition() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["hp", "float", 100.0]])
	var cl := CanvasLayer.new(); level.add_child(cl)
	var pb := ProgressBar.new(); pb.name = "ProgressBar"; pb.value = 0; cl.add_child(pb)
	apply(o, [chain("p", [always()], [b("ProgressBarActuator", {"target_node_name": "ProgressBar", "value": "hp", "transition": true, "transition_speed": "3"})])])
	await frames(3)
	var mid: float = pb.value
	await seconds(2.0)
	check(mid > 0.5 and mid < 99.0 and pb.value > 98.0, "eases to value", [mid, pb.value])


# ---------------- Audio: Audio 2D, Music, Audio FX ----------------
func _wav() -> String:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	var d := PackedByteArray(); d.resize(88200)
	wav.data = d; wav.mix_rate = 44100
	ResourceSaver.save(wav, "user://lb_tone.tres")
	return "user://lb_tone.tres"

func t_Audio2DActuator__play_modes() -> void:
	var path := _wav()
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["cmd", "int", 0]])
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	apply(o, [chain("p", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "1"})], [b("Audio2DActuator", {"sound_file": path, "mode": "play", "sound_name": "s1", "play_mode": "overlap"}), clr]),
		chain("s", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "2"})], [b("Audio2DActuator", {"mode": "stop", "sound_name": "s1"}), clr])])
	o.cmd = 1; await frames(3)
	o.cmd = 1; await frames(3)
	var playing := o.find_children("*", "", true, false).filter(func(x): return x is AudioStreamPlayer or x is AudioStreamPlayer2D).filter(func(p): return p.playing)
	check(playing.size() >= 1, "audio 2D plays", playing.size())
	o.cmd = 2; await frames(3)
	playing = o.find_children("*", "", true, false).filter(func(x): return x is AudioStreamPlayer or x is AudioStreamPlayer2D).filter(func(p): return p.playing)
	check(playing.size() == 0, "stop by name stops overlapped sounds too", playing.size())

func t_MusicActuator__tracks_and_control() -> void:
	var path := _wav()
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["cmd", "int", 0]])
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	apply(o, [chain("t", [once()], [b("MusicActuator", {"music_mode": "tracks", "tracks": [path, path], "sound_name": "bgm"})]),
		chain("p", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "1"})], [b("MusicActuator", {"music_mode": "control", "sound_name": "bgm", "control_action": "play"}), clr]),
		chain("s", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "2"})], [b("MusicActuator", {"music_mode": "control", "sound_name": "bgm", "control_action": "stop"}), clr])])
	await frames(3)
	o.cmd = 1; await frames(4)
	var ps := get_tree().root.find_children("*", "", true, false).filter(func(x): return x is AudioStreamPlayer).filter(func(p): return p.playing)
	check(ps.size() >= 1, "music plays", ps.size())
	o.cmd = 2; await seconds(1.5)
	ps = get_tree().root.find_children("*", "", true, false).filter(func(x): return x is AudioStreamPlayer).filter(func(p): return p.playing)
	check(ps.size() == 0, "music stops", ps.size())

func t_AudioFXActuator__add_remove() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["cmd", "int", 0]])
	var before := AudioServer.get_bus_effect_count(0)
	var bus_count_before := AudioServer.bus_count
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	apply(o, [chain("a", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "1"})], [b("AudioFXActuator", {"mode": "add", "sound_name": "fxs", "effect": "reverb", "fade_time": 0.0}), clr]),
		chain("r", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "2"})], [b("AudioFXActuator", {"mode": "clear_all", "sound_name": "fxs", "fade_time": 0.0}), clr])])
	o.cmd = 1; await frames(4)
	var total := 0
	for i in AudioServer.bus_count:
		total += AudioServer.get_bus_effect_count(i)
	check(total > before, "an effect was added to a bus", [before, total, AudioServer.bus_count])
	o.cmd = 2; await seconds(0.3)
	var total2 := 0
	for i in AudioServer.bus_count:
		total2 += AudioServer.get_bus_effect_count(i)
	check(total2 == before, "clear all removes it", total2)


# ---------------- Rumble / Cursor ----------------
func t_RumbleActuator__runs() -> void:
	new_level3d()
	var o := obj()
	apply(o, [chain("r", [once()], [b("RumbleActuator", {"action": "pattern", "pattern": "heartbeat"}), b("RumbleActuator", {"action": "vibrate"}), b("RumbleActuator", {"action": "stop"})])])
	await seconds(0.5)
	check(true, "rumble actions run without a gamepad (see runtime errors)")

func t_CursorActuator__shape() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["hov", "bool", false]])
	apply(o, [chain("c", [once()], [b("CursorActuator", {"action": "set_default", "shape": "pointing_hand"})])])
	await frames(3)
	check(Input.get_current_cursor_shape() == Input.CURSOR_POINTING_HAND, "default cursor shape set", Input.get_current_cursor_shape())
	_reset()
	new_level3d()
	o = obj("O", Vector3.ZERO, "Node3D", [["hov", "bool", false]])
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	apply(o, [chain("c", [when_var("hov")], [b("CursorActuator", {"action": "while_active", "shape": "cross"})])])
	o.hov = true
	await frames(3)
	var during := Input.get_current_cursor_shape()
	o.hov = false
	await seconds(0.3)
	check(during == Input.CURSOR_CROSS and Input.get_current_cursor_shape() == Input.CURSOR_ARROW, "while_active sets then restores", [during, Input.get_current_cursor_shape()])
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


# ---------------- Third-person camera / split screen ----------------
func t_ThirdPersonCameraActuator__mouse_orbit() -> void:
	new_level3d()
	var p := obj("Player", Vector3(0, 1, 0))
	var pivot := Node3D.new(); pivot.name = "CameraPivot"; p.add_child(pivot)
	var cam := Camera3D.new(); cam.name = "Camera3D"; cam.position = Vector3(0, 0, 4); pivot.add_child(cam)
	apply(p, [chain("c", [always()], [b("ThirdPersonCameraActuator", {"camera_node_name": "Camera3D", "pivot_node_name": "CameraPivot", "input_mode": "mouse", "pitch_min": -60.0, "pitch_max": 30.0})])])
	await frames(3)
	var ev := InputEventMouseMotion.new(); ev.relative = Vector2(200, 400); ev.screen_relative = Vector2(200, 400)
	Input.parse_input_event(ev)
	await frames(3)
	check(absf(pivot.rotation.y) > 0.01 or absf(p.rotation.y) > 0.01, "mouse X orbits", [pivot.rotation, p.rotation])
	var pitch := rad_to_deg(pivot.rotation.x)
	check(pitch >= -60.5 and pitch <= 30.5, "pitch clamped", pitch)

func t_SplitScreenActuator__two_players() -> void:
	new_level3d()
	var o := obj()
	for nm in ["Camera3D", "Camera3D2"]:
		var c := Camera3D.new(); c.name = nm; level.add_child(c)
	apply(o, [chain("s", [once()], [b("SplitScreenActuator", {"player_count": "2", "layout_2": "vertical"})])])
	await frames(5)
	var svps := get_tree().root.find_children("*", "SubViewport", true, false)
	check(svps.size() >= 2, "creates sub viewports", svps.size())
	_reset()
	await frames(3)
	var leftover := get_tree().root.find_children("*", "SubViewport", true, false)
	check(leftover.size() == 0, "viewports cleaned up when the scene goes away", leftover.size())


# ---------------- Surface attachment / Vehicle / Soft body ----------------
func t_VehiclePhysicsActuator__drive() -> void:
	for a in ["lb_acc", "lb_brk", "lb_l", "lb_r"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	new_level3d()
	var car: CharacterBody3D = body3d("CharacterBody3D", "Car", Vector3(0, 0.6, 0))
	level.add_child(car)
	apply(car, [chain("v", [always()], [b("VehiclePhysicsActuator", {"accelerate_action": "lb_acc", "brake_action": "lb_brk", "steer_left_action": "lb_l", "steer_right_action": "lb_r", "max_speed": "10"})])])
	await seconds(0.3)
	var p0: Vector3 = car.global_position
	Input.action_press("lb_acc")
	await seconds(1.0)
	var fwd: Vector3 = car.global_position - p0
	check(fwd.z < -2.0, "accelerates forward (-Z)", fwd)
	Input.action_press("lb_r")
	var r0: float = car.rotation.y
	await seconds(0.5)
	check(car.rotation.y < r0 - 0.1 or absf(car.rotation.y - r0) > 0.1, "steers", [r0, car.rotation.y])
	Input.action_release("lb_acc"); Input.action_release("lb_r")
	Input.action_press("lb_brk")
	await seconds(1.5)
	check(car.velocity.length() < 2.0 or car.velocity.dot(-car.global_transform.basis.z) < 0.0, "brake slows / reverses", car.velocity)
	Input.action_release("lb_brk")

func t_SoftBodyPointForceActuator__in_space() -> void:
	new_level3d()
	var sb := SoftBody3D.new(); sb.name = "Cloth"; sb.position = Vector3(0, 3, 0)
	sb.mesh = BoxMesh.new()
	level.add_child(sb)
	apply(sb, [chain("f", [always()], [b("SoftBodyPointForceActuator", {})]), chain("i", [once()], [b("SoftBodyPointImpulseActuator", {})])])
	await seconds(0.3)
	check(true, "soft body actions run inside a physics space (see runtime errors)")
