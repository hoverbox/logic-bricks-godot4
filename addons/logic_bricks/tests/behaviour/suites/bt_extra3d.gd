extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## Script Controller, Checkpoint trigger + Rank (checkpoint progress), Dialog,
## Scene action (code only), Surface Attachment.

func once() -> Dictionary:
	return b("DelaySensor", {})

func inc(v: String = "n") -> Dictionary:
	return b("VariableActuator", {"variable_name": v, "mode": "add", "value": "1"})

func t_ScriptController__runs_and_actuators() -> void:
	new_level3d()
	var o: Node3D = body3d("Node3D", "O")
	vars(o, [["n", "int", 0], ["m", "int", 0], ["go", "bool", false]])
	level.add_child(o)
	var sc := b("ScriptController", {"logic_mode": "and", "script_path": "res://addons/logic_bricks/tests/behaviour/assets/sc_counter.gd"})
	apply(o, [{"name": "c", "sensors": [b("VariableSensor", {"variable_name": "go", "evaluation_type": "equal", "value": "true"})], "controllers": [sc], "actuators": [inc("m")]}])
	await frames(4)
	check(o.n == 0, "script not run while sensor off", o.n)
	o.go = true
	await frames(5)
	check(o.n >= 4, "script run() called while active", o.n)
	check(o.m >= 4, "actuators connected to a Script Controller also run", o.m)

func _checkpoints(count: int) -> Node3D:
	var cps := Node3D.new(); cps.name = "Checkpoints"
	level.add_child(cps)
	for i in count:
		var a := Area3D.new(); a.name = "CP%d" % i
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1, 4, 6); cs.shape = bs; a.add_child(cs)
		a.position = Vector3(i * 10, 1, 0)
		cps.add_child(a)
	return cps

func t_CheckpointSensor__passed_lap_finished() -> void:
	new_level3d()
	_checkpoints(3)
	var r: CharacterBody3D = body3d("CharacterBody3D", "Racer", Vector3(-2, 1, 0))
	vars(r, [["passed", "int", 0], ["laps", "int", 0], ["fin", "int", 0], ["num", "int", -1], ["lapn", "int", -1], ["wrong", "int", 0]])
	r.add_to_group("racers")
	level.add_child(r)
	apply(r, [chain("a", [b("CheckpointSensor", {"check": "passed", "store_number_in": "num", "store_lap_in": "lapn", "laps": 2})], [inc("passed")]),
		chain("b", [b("CheckpointSensor", {"check": "lap_complete", "laps": 2})], [inc("laps")]),
		chain("c", [b("CheckpointSensor", {"check": "finished", "laps": 2})], [inc("fin")]),
		chain("d", [b("CheckpointSensor", {"check": "wrong_way", "laps": 2})], [inc("wrong")])])
	await frames(3)
	# Drive the course twice: 0 -> 1 -> 2 -> back to 0 (start/finish)
	var route := [Vector3(0, 1, 0), Vector3(10, 1, 0), Vector3(20, 1, 0), Vector3(30, 1, 0), Vector3(-5, 1, 0), Vector3(0, 1, 0), Vector3(10, 1, 0), Vector3(20, 1, 0), Vector3(30, 1, 0), Vector3(-5, 1, 0), Vector3(0, 1, 0)]
	for p in route:
		r.global_position = p
		await frames(4)
	check(r.passed >= 6, "passed fires per checkpoint", r.passed)
	check(r.laps == 2, "lap complete x2", r.laps)
	check(r.fin == 1, "finished after 2 laps", r.fin)

func t_RankActuator__checkpoint_progress() -> void:
	new_level3d()
	_checkpoints(3)
	var racers: Array = []
	for i in 2:
		var r: CharacterBody3D = body3d("CharacterBody3D", "R%d" % i, Vector3(-2, 1, 3 * i))
		vars(r, [["place", "int", 0]])
		r.add_to_group("racers")
		level.add_child(r)
		apply(r, [chain("cp", [b("CheckpointSensor", {"check": "passed"})], [b("VariableActuator", {"variable_name": "place", "mode": "add", "value": "0"})]),
			chain("rk", [always()], [b("RankActuator", {"group": "racers", "rank_by": "checkpoint_progress", "store_place_in": "place"})])])
		racers.append(r)
	await frames(3)
	racers[1].global_position = Vector3(0, 1, 0)
	await frames(3)
	racers[1].global_position = Vector3(10, 1, 0)
	await frames(4)
	check(racers[1].place == 1 and racers[0].place == 2, "racer further along is 1st", [racers[0].place, racers[1].place])

func t_DialogActuator__lines() -> void:
	if not InputMap.has_action("lb_next"):
		InputMap.add_action("lb_next")
	new_level3d()
	var cl := CanvasLayer.new(); cl.name = "NPCDialog"; level.add_child(cl)
	var txt := Label.new(); txt.name = "DialogueText"; cl.add_child(txt)
	var spk := Label.new(); spk.name = "SpeakerName"; cl.add_child(spk)
	cl.visible = false
	var o: Node3D = body3d("Node3D", "NPC")
	vars(o, [["done", "bool", false]])
	level.add_child(o)
	apply(o, [chain("d", [b("InputMapSensor", {"input_mode": "just_pressed", "action_name": "lb_next"})], [b("DialogActuator", {"lines": [
		{"box": "NPCDialog", "speaker": "Bob", "text": "Hello", "portrait": "", "goto": "", "has_responses": false, "answer_box": "", "responses": []},
		{"box": "NPCDialog", "speaker": "Bob", "text": "Bye", "portrait": "", "goto": "", "has_responses": false, "answer_box": "", "responses": []}],
		"set_true_at_end": "done", "hide_boxes_at_end": true})])])
	await frames(2)
	for i in 3:
		Input.action_press("lb_next"); await frames(2); Input.action_release("lb_next"); await frames(2)
		if i == 0:
			check(cl.visible and txt.text == "Hello" and spk.text == "Bob", "line 1 shown", [cl.visible, txt.text, spk.text])
		elif i == 1:
			check(txt.text == "Bye", "line 2 shown", txt.text)
	check(o.done and not cl.visible, "end: flag set and box hidden", [o.done, cl.visible])

func t_SceneActuator__code() -> void:
	new_level3d()
	var o: Node3D = body3d("Node3D", "O")
	level.add_child(o)
	var src := apply(o, [chain("s", [b("AlwaysSensor", {"enabled": false})], [b("SceneActuator", {"mode": "set_scene", "scene_path": "res://addons/logic_bricks/tests/behaviour/lb_bt_runner.tscn", "delay": 0.5})]),
		chain("r", [b("AlwaysSensor", {"enabled": false})], [b("SceneActuator", {"mode": "restart"})])])
	check(src.contains("change_scene") or src.contains("LBWorld") or src.contains("reload_current_scene"), "scene change code generated", src.length())

func t_SurfaceAttachmentActuator__attach() -> void:
	new_level3d()
	var wall := StaticBody3D.new(); wall.name = "Wall"; wall.position = Vector3(0, 3, -1.1)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(6, 6, 1); cs.shape = bs; wall.add_child(cs)
	level.add_child(wall)
	var p: CharacterBody3D = body3d("CharacterBody3D", "P", Vector3(0, 3, 0))
	level.add_child(p)
	apply(p, [chain("phys", [always()], [b("CharacterActuator", {})]), chain("s", [once()], [b("SurfaceAttachmentActuator", {"mode": "attach"})])])
	await seconds(1.0)
	check(p.position.y > 2.0, "attached to wall: does not fall", p.position)
