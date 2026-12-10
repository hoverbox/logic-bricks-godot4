extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## 3D object / camera / game-feel bricks and common utility actions.

const BULLET := "res://addons/logic_bricks/tests/behaviour/assets/bullet.tscn"
const COIN := "res://addons/logic_bricks/tests/behaviour/assets/coin.tscn"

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


# ---------------- Edit Object ----------------
func t_EditObjectActuator__add_object() -> void:
	new_level3d()
	var o := obj("Gun", Vector3(0, 1, 0))
	var sp := Marker3D.new(); sp.name = "Muzzle"; sp.position = Vector3(0, 0, -1)
	o.add_child(sp)
	apply(o, [chain("a", [once()], [b("EditObjectActuator", {"edit_type": "add_object", "spawn_object": BULLET, "spawn_point": NodePath("Muzzle"), "velocity_z": -10.0, "velocity_local": true})])])
	await frames(3)
	var bullets := get_tree().get_nodes_in_group("bullets")
	check(bullets.size() == 1, "spawns one object", bullets.size())
	if bullets.size() == 1:
		check(vnear(bullets[0].global_position, Vector3(0, 1, -1), 0.3), "at spawn point", bullets[0].global_position)

func t_EditObjectActuator__placement_and_lifespan() -> void:
	new_level3d()
	var o := obj("Gun", Vector3(0, 1, 0))
	apply(o, [chain("a", [once()], [b("EditObjectActuator", {"edit_type": "add_object", "spawn_object": BULLET, "placement": "in_front", "spawn_distance": "3.0", "forward_axis": "-z", "lifespan": 0.3})])])
	await frames(3)
	var bullets := get_tree().get_nodes_in_group("bullets")
	check(bullets.size() == 1 and vnear(bullets[0].global_position, Vector3(0, 1, -3), 0.3), "in front at distance 3", bullets.map(func(x): return x.global_position))
	await seconds(0.5)
	check(get_tree().get_nodes_in_group("bullets").filter(func(x): return not x.is_queued_for_deletion()).size() == 0, "lifespan removes it", get_tree().get_nodes_in_group("bullets").size())

func t_EditObjectActuator__projectile() -> void:
	new_level3d()
	var o := obj("Gun", Vector3(0, 1, 0))
	apply(o, [chain("a", [once()], [b("EditObjectActuator", {"edit_type": "add_object", "spawn_object": BULLET, "placement": "in_front", "spawn_distance": "1.0", "projectile": true, "projectile_speed": "10"})])])
	await frames(3)
	var bl := get_tree().get_nodes_in_group("bullets")
	if not check(bl.size() == 1, "projectile spawned", bl.size()):
		return
	var p0: Vector3 = bl[0].global_position
	await seconds(0.5)
	check(bl[0].global_position.distance_to(p0) > 3.0, "projectile flies forward", [p0, bl[0].global_position])

func t_EditObjectActuator__end_object() -> void:
	new_level3d()
	var o := obj("Thing", Vector3(0, 1, 0))
	apply(o, [chain("a", [once()], [b("EditObjectActuator", {"edit_type": "end_object"})])])
	await frames(4)
	check(not is_instance_valid(o) or o.is_queued_for_deletion(), "end object removes self")
	new_level3d()
	o = obj("Thing2", Vector3(0, 1, 0))
	apply(o, [chain("a", [once()], [b("EditObjectActuator", {"edit_type": "end_object", "end_delay": 0.3})])])
	await frames(4)
	check(is_instance_valid(o), "end_delay keeps it briefly")
	await seconds(0.5)
	check(not is_instance_valid(o), "end_delay then removes")

func t_EditObjectActuator__replace_mesh() -> void:
	new_level3d()
	var o := obj("Thing", Vector3(0, 1, 0))
	var mesh_res := SphereMesh.new()
	ResourceSaver.save(mesh_res, "user://lb_test_sphere.tres")
	apply(o, [chain("a", [once()], [b("EditObjectActuator", {"edit_type": "replace_mesh", "mesh_path": "user://lb_test_sphere.tres"})])])
	await frames(3)
	var mi: MeshInstance3D = o.get_node("MeshInstance3D")
	check(mi.mesh is SphereMesh, "mesh replaced", mi.mesh)


# ---------------- Object Pool ----------------
func t_ObjectPoolActuator__spawn_despawn() -> void:
	new_level3d()
	var o := obj("Spawner", Vector3(2, 1, 0), "Node3D", [["go", "bool", false], ["clear", "bool", false]])
	apply(o, [chain("a", [when_var("go")], [b("ObjectPoolActuator", {"action": "spawn", "scenes": [COIN], "pool_sizes": [3], "spawn_amount": "2"}), b("VariableActuator", {"variable_name": "go", "mode": "assign", "value": "false"})]),
		chain("b", [when_var("clear")], [b("ObjectPoolActuator", {"action": "despawn_all", "scenes": [COIN]})])])
	await frames(3)
	o.go = true
	await frames(4)
	var visible_coins := get_tree().get_nodes_in_group("coins").filter(func(c): return c.is_inside_tree() and c.visible)
	check(visible_coins.size() == 2, "spawn_amount 2 -> 2 active coins", visible_coins.size())
	if visible_coins.size() > 0:
		check(vnear(visible_coins[0].global_position, Vector3(2, 1, 0), 0.1), "spawn at self", visible_coins[0].global_position)
	o.go = true
	await frames(4)
	o.go = true
	await frames(4)
	visible_coins = get_tree().get_nodes_in_group("coins").filter(func(c): return c.is_inside_tree() and c.visible)
	check(visible_coins.size() <= 3, "pool size 3 caps active objects", visible_coins.size())
	o.clear = true
	await frames(4)
	visible_coins = get_tree().get_nodes_in_group("coins").filter(func(c): return c.is_inside_tree() and c.visible)
	check(visible_coins.size() == 0, "despawn all", visible_coins.size())


# ---------------- Parent ----------------
func t_ParentActuator__set_remove() -> void:
	new_level3d()
	var holder := obj("Hand", Vector3(5, 1, 0))
	holder.add_to_group("hands")
	var o := obj("Sword", Vector3(0, 1, 0))
	apply(o, [chain("a", [once()], [b("ParentActuator", {"mode": "set_parent", "parent_target_mode": "node_name", "parent_node": "Hand", "keep_transform": true})])])
	await frames(4)
	check(o.get_parent() == holder, "set parent by name", o.get_parent())
	check(vnear(o.global_position, Vector3(0, 1, 0)), "keep_transform keeps world position", o.global_position)
	_reset()
	new_level3d()
	holder = obj("Hand", Vector3(5, 1, 0))
	holder.add_to_group("hands")
	o = obj("Sword", Vector3(0, 1, 0))
	apply(o, [chain("a", [once()], [b("ParentActuator", {"mode": "set_parent", "parent_target_mode": "group", "parent_group": "hands", "keep_transform": false})])])
	await frames(4)
	check(o.get_parent() == holder, "set parent by group", o.get_parent())
	check(vnear(o.global_position, Vector3(5, 2, 0)), "keep_transform off keeps local offset", o.global_position)
	_reset()
	new_level3d()
	holder = obj("Hand", Vector3(5, 1, 0))
	var o2: Node3D = body3d("Node3D", "Sword", Vector3(1, 0, 0))
	holder.add_child(o2)
	apply(o2, [chain("a", [once()], [b("ParentActuator", {"mode": "remove_parent", "keep_transform": true})])])
	await frames(4)
	check(o2.get_parent() != holder and vnear(o2.global_position, Vector3(6, 1, 0)), "remove parent keeps world position", [o2.get_parent(), o2.global_position])


# ---------------- Property / Visibility ----------------
func t_PropertyActuator__set() -> void:
	new_level3d()
	var o := obj()
	var lbl := Label3D.new(); lbl.name = "Tag"
	o.add_child(lbl)
	apply(o, [chain("a", [once()], [
		b("PropertyActuator", {"target_node": "self", "property_name": "visible", "value": "false"}),
		b("PropertyActuator", {"target_node": "Tag", "property_name": "text", "value": "hello"}),
		b("PropertyActuator", {"target_node": "Tag", "property_name": "font_size", "value": "64"}),
		b("PropertyActuator", {"target_node": "self", "property_name": "position", "value": "Vector3(1, 2, 3)"}),
	])])
	await frames(3)
	check(not o.visible, "bool property on self", o.visible)
	check(lbl.text == "hello", "String property on child", lbl.text)
	check(lbl.font_size == 64, "int property", lbl.font_size)
	check(vnear(o.position, Vector3(1, 2, 3)), "Vector3 property", o.position)

func t_VisibilityActuator__actions() -> void:
	new_level3d()
	var o := obj("O", Vector3(0, 1, 0), "Node3D", [["t", "bool", false]])
	apply(o, [chain("a", [once()], [b("VisibilityActuator", {"action": "hide"})]),
		chain("b", [when_var("t")], [b("VisibilityActuator", {"target_node_name": "MeshInstance3D", "action": "toggle"}), b("VariableActuator", {"variable_name": "t", "mode": "assign", "value": "false"})])])
	await frames(3)
	check(not o.visible, "hide self", o.visible)
	o.visible = true
	var mi: Node3D = o.get_node("MeshInstance3D")
	o.t = true
	await frames(3)
	check(not mi.visible, "toggle child -> hidden", mi.visible)
	o.t = true
	await frames(3)
	check(mi.visible, "toggle again -> shown", mi.visible)


# ---------------- Get / Set Transforms ----------------
func t_GetTransformsActuator__get() -> void:
	new_level3d()
	var src := obj("Src", Vector3(3, 4, 5))
	src.rotation_degrees = Vector3(0, 90, 0)
	src.scale = Vector3(2, 2, 2)
	src.add_to_group("srcs")
	var o := obj("O", Vector3.ZERO, "Node3D", [["pos", "Vector3", Vector3.ZERO], ["rot", "Vector3", Vector3.ZERO], ["scl", "Vector3", Vector3.ZERO]])
	apply(o, [chain("a", [once()], [b("GetTransformsActuator", {"target_mode": "node_name", "target_name": "Src", "get_position": true, "position_variable": "pos", "get_rotation": true, "rotation_variable": "rot", "get_scale": true, "scale_variable": "scl"})])])
	await frames(3)
	check(vnear(o.pos, Vector3(3, 4, 5)), "position stored", o.pos)
	check(vnear(o.rot, Vector3(0, 90, 0), 0.1) or vnear(o.rot, Vector3(0, PI / 2, 0), 0.01), "rotation stored (degrees or radians)", o.rot)
	check(vnear(o.scl, Vector3(2, 2, 2)), "scale stored", o.scl)

func t_TransformsActuator__set() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["v", "Vector3", Vector3.ZERO]])
	apply(o, [chain("a", [once()], [b("TransformsActuator", {"set_position": true, "position_x": 1.0, "position_y": 2.0, "position_z": 3.0, "set_rotation": true, "rotation_y": 45.0, "set_scale": true, "scale_x": 2.0, "scale_y": 2.0, "scale_z": 2.0})])])
	await frames(3)
	check(vnear(o.position, Vector3(1, 2, 3)), "set position values", o.position)
	check(near(o.rotation_degrees.y, 45.0, 0.5), "set rotation degrees", o.rotation_degrees)
	check(vnear(o.scale, Vector3(2, 2, 2)), "set scale values", o.scale)
	_reset()
	new_level3d()
	var t := obj("T", Vector3.ZERO)
	o = obj("O", Vector3.ZERO, "Node3D", [["v", "Vector3", Vector3.ZERO], ["go", "bool", false]])
	o.v = Vector3(7, 8, 9)
	apply(o, [chain("a", [when_var("go")], [b("TransformsActuator", {"target_mode": "node_name", "target_node_name": "T", "set_position": true, "position_mode": "vector_variable", "position_variable": "v", "use_tween": true, "duration": 0.3, "transition": "Linear"})])])
	o.v = Vector3(7, 8, 9)
	o.go = true
	await seconds(0.15)
	var mid: Vector3 = t.position
	await seconds(0.4)
	check(mid.length() > 1.0 and mid.length() < 11.0, "tweened midway", mid)
	check(vnear(t.position, Vector3(7, 8, 9), 0.05), "target node reaches variable position", t.position)


# ---------------- Text (Label3D) ----------------
func t_TextActuator__modes() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["score", "int", 42], ["t", "float", 75.5], ["place", "int", 2]])
	var l1 := Label3D.new(); l1.name = "L1"; o.add_child(l1)
	var l2 := Label3D.new(); l2.name = "L2"; o.add_child(l2)
	var l3 := Label3D.new(); l3.name = "L3"; o.add_child(l3)
	var l4 := Label3D.new(); l4.name = "L4"; o.add_child(l4)
	apply(o, [chain("a", [always()], [
		b("TextActuator", {"target_node_name": "L1", "mode": "variable", "variable_name": "score", "prefix": "Score: ", "suffix": " pts"}),
		b("TextActuator", {"target_node_name": "L2", "mode": "static", "static_text": "Hello"}),
		b("TextActuator", {"target_node_name": "L3", "mode": "variable", "variable_name": "t", "format": "time"}),
		b("TextActuator", {"target_node_name": "L4", "mode": "variable", "variable_name": "place", "format": "ordinal"}),
	])])
	await frames(3)
	check(l1.text == "Score: 42 pts", "variable with prefix/suffix", l1.text)
	check(l2.text == "Hello", "static text", l2.text)
	check(l3.text.begins_with("01:15"), "time format 75.5s -> 01:15.x", l3.text)
	check(l4.text == "2nd", "ordinal", l4.text)
	o.score = 7
	await frames(2)
	check(l1.text == "Score: 7 pts", "updates when variable changes", l1.text)

func t_TextActuator__self_and_string_variable_target() -> void:
	new_level3d()
	var l := Label3D.new(); l.name = "Sign"; l.position = Vector3(0, 1, 0)
	vars(l, [["msg", "String", "hey"], ["which", "String", "Other"]])
	level.add_child(l)
	var other := Label3D.new(); other.name = "Other"; level.add_child(other)
	apply(l, [chain("a", [always()], [b("TextActuator", {"target_node_name": "self", "mode": "variable", "variable_name": "msg"}),
		b("TextActuator", {"target_node_name": "which", "node_name_source": "string_variable", "mode": "static", "static_text": "via var"})])])
	await frames(3)
	check(l.text == "hey", "self Label3D", l.text)
	check(other.text == "via var", "target from String variable", other.text)


# ---------------- Light ----------------
func t_LightActuator__properties() -> void:
	new_level3d()
	var o := obj()
	var lt := OmniLight3D.new(); lt.name = "Lamp"; o.add_child(lt)
	apply(o, [chain("a", [once()], [b("LightActuator", {"target_node_name": "Lamp", "light_type": "omnilight3d", "set_color": true, "color": Color(1, 0, 0), "set_energy": true, "energy": 3.0, "set_range": true, "light_range": 7.0, "set_shadow": true, "shadow_enabled": true, "set_visible": true, "light_visible": false})])])
	await frames(3)
	check(lt.light_color.is_equal_approx(Color(1, 0, 0)), "color", lt.light_color)
	check(near(lt.light_energy, 3.0), "energy", lt.light_energy)
	check(near(lt.omni_range, 7.0), "range", lt.omni_range)
	check(lt.shadow_enabled, "shadow")
	check(not lt.visible, "visible off")

func t_LightActuator__spot_and_fx() -> void:
	new_level3d()
	var o := obj()
	var sl := SpotLight3D.new(); sl.name = "Spot"; o.add_child(sl)
	apply(o, [chain("a", [once()], [b("LightActuator", {"target_node_name": "Spot", "light_type": "spotlight3d", "set_spot_angle": true, "spot_angle": 30.0, "set_spot_attenuation": true, "spot_attenuation": 2.0})])])
	await frames(3)
	check(near(sl.spot_angle, 30.0) and near(sl.spot_angle_attenuation, 2.0), "spot angle / attenuation", [sl.spot_angle, sl.spot_angle_attenuation])
	for fx in ["flicker", "strobe", "pulse", "fade_out", "fade_in"]:
		_reset()
		new_level3d()
		o = obj()
		var lt := OmniLight3D.new(); lt.name = "Lamp"; o.add_child(lt)
		var lp := {"target_node_name": "Lamp", "light_type": "omnilight3d", "fx": fx, "flicker_idle_min": 0.1, "flicker_idle_max": 0.2}
		if fx == "fade_out":
			lp["fade_target"] = 0.0
		if fx == "fade_in":
			lt.light_energy = 0.0
		apply(o, [chain("a", [always()], [b("LightActuator", lp)])])
		var energies: Array = await sample(lt, "light_energy", 90)
		var distinct := {}
		for e in energies:
			distinct[snappedf(e, 0.01)] = true
		check(distinct.size() >= 2, "fx %s changes energy over time" % fx, [energies.min(), energies.max(), distinct.size()])


# ---------------- Highlight ----------------
func t_HighlightActuator__on_off() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["hl", "bool", false]])
	apply(o, [chain("a", [when_var("hl")], [b("HighlightActuator", {"mode": "while_active", "style": "outline"})])])
	var mi: MeshInstance3D = o.get_node("MeshInstance3D")
	await frames(3)
	var before = mi.material_overlay
	o.hl = true
	await frames(3)
	var during = mi.material_overlay
	o.hl = false
	await seconds(0.3)
	var after = mi.material_overlay
	check(before == null and during != null, "outline overlay applied while active", [before, during])
	check(after == null, "removed when chain stops (while_active)", after)


# ---------------- Object Flash / Shake ----------------
func t_ObjectFlashActuator__effects() -> void:
	for fx in ["single_flash", "strobe", "color_strobe"]:
		new_level3d()
		var o := obj()
		apply(o, [chain("a", [once()], [b("ObjectFlashActuator", {"effect": fx, "speed": "0.05"})])])
		var mi: MeshInstance3D = o.get_node("MeshInstance3D")
		var seen := false
		for i in 30:
			await get_tree().process_frame
			if mi.material_overlay != null or mi.material_override != null or mi.get_surface_override_material_count() > 0 and mi.get_surface_override_material(0) != null:
				seen = true
		check(seen, "%s shows a flash material" % fx)
		await seconds(0.8)
		check(mi.material_overlay == null and mi.material_override == null, "%s restores materials afterwards" % fx, [mi.material_overlay, mi.material_override])
		_reset()

func t_ObjectShakeActuator__types() -> void:
	for st in ["rotate", "translate", "scale"]:
		new_level3d()
		var o := obj("O", Vector3(0, 1, 0))
		apply(o, [chain("a", [once()], [b("ObjectShakeActuator", {"shake_type": st, "preset": "heavy", "x": "8", "y": "8", "z": "8"})])])
		var mi: Node3D = o.get_node("MeshInstance3D")
		var moved := false
		for i in 20:
			await get_tree().process_frame
			if not mi.transform.is_equal_approx(Transform3D.IDENTITY) or not o.transform.is_equal_approx(Transform3D(Basis(), Vector3(0, 1, 0))):
				moved = true
		check(moved, "%s shake changes transform" % st)
		await seconds(1.5)
		check(mi.transform.is_equal_approx(Transform3D.IDENTITY) and vnear(o.position, Vector3(0, 1, 0)) and vnear(o.scale, Vector3.ONE) and vnear(o.rotation, Vector3.ZERO), "%s shake settles back to rest" % st, [o.transform, mi.transform])
		_reset()


# ---------------- Cameras ----------------
func t_SetCameraActuator__switch() -> void:
	new_level3d()
	var c2 := Camera3D.new(); c2.name = "Camera3D"; level.add_child(c2)
	var o := obj()
	apply(o, [chain("a", [once()], [b("SetCameraActuator", {"camera_node_name": "Camera3D"})])])
	await frames(3)
	check(get_viewport().get_camera_3d() == c2, "named camera becomes current", get_viewport().get_camera_3d())

func t_CameraZoomActuator__fov() -> void:
	new_level3d()
	var cam := Camera3D.new(); cam.name = "Camera3D"; cam.fov = 75; level.add_child(cam)
	var o := obj()
	apply(o, [chain("a", [once()], [b("CameraZoomActuator", {"camera_node_name": "Camera3D", "fov": "40", "transition": false})])])
	await frames(3)
	check(near(cam.fov, 40.0, 0.1), "instant fov", cam.fov)
	_reset()
	new_level3d()
	cam = Camera3D.new(); cam.name = "Camera3D"; cam.fov = 75; level.add_child(cam)
	o = obj()
	apply(o, [chain("a", [always()], [b("CameraZoomActuator", {"camera_node_name": "Camera3D", "fov": "40", "transition": true, "transition_speed": "3"})])])
	await frames(3)
	var mid: float = cam.fov
	await seconds(2.0)
	check(mid > 41 and mid < 75, "transition eases", mid)
	check(near(cam.fov, 40.0, 0.5), "reaches target fov", cam.fov)

func t_SmoothFollowCameraActuator__follow() -> void:
	new_level3d()
	var cam := Camera3D.new(); cam.name = "Camera3D"; cam.position = Vector3(0, 5, 10); level.add_child(cam)
	var p := obj("Player", Vector3(0, 1, 0), "Node3D", [["go", "bool", false]])
	apply(p, [chain("cam", [always()], [b("SmoothFollowCameraActuator", {"camera_node_name": "Camera3D", "follow_speed": 10.0})]),
		chain("mv", [when_var("go")], [b("PositionActuator", {"movement_method": "translate", "x": "0.2", "space": "global"})])])
	await frames(5)
	var off0: Vector3 = cam.global_position - p.global_position
	p.go = true
	await seconds(0.5)
	p.go = false
	await seconds(1.0)
	var off1: Vector3 = cam.global_position - p.global_position
	check(p.position.x > 3.0 and vnear(off0, off1, 0.3), "camera keeps offset after target moved", [off0, off1, p.position])

func t_ScreenShakeActuator__shakes() -> void:
	new_level3d()
	var cam := Camera3D.new(); cam.name = "Camera3D"; level.add_child(cam); cam.current = true
	var o := obj()
	apply(o, [chain("a", [once()], [b("ScreenShakeActuator", {"camera_node_name": "Camera3D", "preset": "heavy"})])])
	var moved := false
	for i in 30:
		await get_tree().process_frame
		if cam.h_offset != 0.0 or cam.v_offset != 0.0 or not cam.transform.is_equal_approx(Transform3D.IDENTITY):
			moved = true
	check(moved, "camera shakes")
	await seconds(3.0)
	check(near(cam.h_offset, 0.0, 0.01) and near(cam.v_offset, 0.0, 0.01) and cam.transform.is_equal_approx(Transform3D.IDENTITY), "settles back", [cam.h_offset, cam.v_offset, cam.transform])


# ---------------- Hit Stop / Screen Flash ----------------
func t_HitStopActuator__time_scale() -> void:
	new_level3d()
	var o := obj()
	apply(o, [chain("a", [once()], [b("HitStopActuator", {"preset": "custom", "duration": "0.3", "time_scale": "0.1"})])])
	await frames(3)
	check(near(Engine.time_scale, 0.1, 0.01), "time scale lowered during hit stop", Engine.time_scale)
	var t0 := Time.get_ticks_msec()
	while Engine.time_scale < 0.99 and Time.get_ticks_msec() - t0 < 2000:
		await get_tree().process_frame
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	check(near(Engine.time_scale, 1.0) and dt > 0.15 and dt < 0.6, "restores after ~duration (real time)", dt)

func t_ScreenFlashActuator__flash() -> void:
	new_level3d()
	var o := obj()
	var before := get_tree().root.get_child_count()
	apply(o, [chain("a", [once()], [b("ScreenFlashActuator", {"color": Color(1, 1, 1, 1), "duration": "0.2", "fade_in": "0.05"})])])
	var found_rect := false
	for i in 10:
		await get_tree().process_frame
		for n in get_tree().root.find_children("*", "ColorRect", true, false):
			if n.visible and n.color.a > 0.0:
				found_rect = true
	check(found_rect, "a full-screen ColorRect appears")
	await seconds(0.6)
	var still := false
	for n in get_tree().root.find_children("*", "ColorRect", true, false):
		if n.is_visible_in_tree() and n.modulate.a * n.color.a > 0.01:
			still = true
	check(not still, "flash fades out")


# ---------------- Timer action + trigger ----------------
func t_TimerActuator__countdown_sensor() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["secs", "int", -1], ["fin", "int", 0], ["tick", "int", 0], ["run", "int", 0], ["st", "int", 0], ["tleft", "float", -1.0]])
	apply(o, [chain("start", [once()], [b("TimerActuator", {"timer_name": "cd", "action": "start_countdown", "seconds": "1.0", "store_time_in": "tleft"})]),
		chain("f", [b("TimerSensor", {"timer_name": "cd", "check": "finished", "store_whole_seconds_in": "secs"})], [inc("fin")]),
		chain("s", [b("TimerSensor", {"timer_name": "cd", "check": "second"})], [inc("tick")]),
		chain("r", [b("TimerSensor", {"timer_name": "cd", "check": "running"})], [inc("run")]),
		chain("x", [b("TimerSensor", {"timer_name": "cd", "check": "started"})], [inc("st")])])
	await seconds(0.4)
	check(o.run > 5 and o.fin == 0, "running while counting", [o.run, o.fin])
	check(o.st == 1, "started once", o.st)
	await seconds(1.0)
	check(o.fin == 1, "finished once", o.fin)
	check(o.tick >= 1 and o.tick <= 3, "each second fires ~once per whole second", o.tick)
	check(o.secs == 0, "whole seconds 0 at end", o.secs)

func t_TimerActuator__stopwatch_pause_add_lap() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["t", "float", 0.0], ["cmd", "int", 0], ["laps", "int", 0], ["best", "float", 0.0]])
	var cmd := func(v): return b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": str(v)})
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	apply(o, [chain("a", [cmd.call(1)], [b("TimerActuator", {"timer_name": "sw", "action": "start_stopwatch", "store_time_in": "t"}), clr]),
		chain("b", [cmd.call(2)], [b("TimerActuator", {"timer_name": "sw", "action": "pause"}), clr]),
		chain("c", [cmd.call(3)], [b("TimerActuator", {"timer_name": "sw", "action": "resume"}), clr]),
		chain("d", [cmd.call(4)], [b("TimerActuator", {"timer_name": "sw", "action": "add_time", "seconds": "5"}), clr]),
		chain("e", [cmd.call(5)], [b("TimerActuator", {"timer_name": "sw", "action": "lap", "store_best_lap_in": "best"}), clr]),
		chain("f", [cmd.call(6)], [b("TimerActuator", {"timer_name": "sw", "action": "stop"}), clr]),
		chain("g", [b("TimerSensor", {"timer_name": "sw", "check": "lap"})], [b("VariableActuator", {"variable_name": "laps", "mode": "add", "value": "1"})])])
	o.cmd = 1
	await seconds(0.5)
	var t1: float = o.t
	check(t1 > 0.3 and t1 < 0.7, "stopwatch counts up", t1)
	o.cmd = 2
	await seconds(0.4)
	check(near(o.t, t1 + 0.0, 0.15) or o.t < t1 + 0.2, "pause stops counting", [t1, o.t])
	o.cmd = 3
	await seconds(0.2)
	o.cmd = 4
	await frames(3)
	check(o.t > 5.0, "add time +5", o.t)
	o.cmd = 5
	await frames(3)
	check(o.laps == 1, "lap trigger fires", o.laps)
	o.cmd = 6
	await frames(3)
	var t_stop: float = o.t
	await seconds(0.3)
	check(near(o.t, t_stop, 0.05), "stop freezes", [t_stop, o.t])


# ---------------- Remember / Remembered ----------------
func t_RememberActuator__flags() -> void:
	new_level3d()
	var o := obj("Chest", Vector3.ZERO, "Node3D", [["go", "bool", false], ["seen", "int", 0], ["flag", "int", 0], ["forget", "bool", false]])
	apply(o, [chain("r", [when_var("go")], [b("RememberActuator", {"action": "remember", "what": "this_object"}), b("RememberActuator", {"action": "remember", "what": "named_flag", "flag_name": "boss_done"}), b("VariableActuator", {"variable_name": "go", "mode": "assign", "value": "false"})]),
		chain("s", [b("RememberedSensor", {"what": "this_object", "fire_once": true})], [inc("seen")]),
		chain("t", [b("RememberedSensor", {"what": "named_flag", "flag_name": "boss_done", "fire_once": false})], [inc("flag")]),
		chain("f", [when_var("forget")], [b("RememberActuator", {"action": "forget_everything"}), b("VariableActuator", {"variable_name": "forget", "mode": "assign", "value": "false"})])])
	await frames(3)
	check(o.seen == 0 and o.flag == 0, "nothing remembered yet", [o.seen, o.flag])
	o.go = true
	await frames(5)
	check(o.seen == 1, "this_object fire_once fires once", o.seen)
	check(o.flag >= 3, "named flag fire_once=false fires every frame", o.flag)
	o.forget = true
	await frames(3)
	var f0: int = o.flag
	await frames(4)
	check(o.flag == f0, "forget everything clears flags", [f0, o.flag])


# ---------------- Status Effect ----------------
func t_StatusEffectActuator__apply_and_sensor() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["go", "bool", false], ["act", "int", 0], ["st", "int", 0], ["en", "int", 0], ["left", "float", 0.0]])
	apply(o, [chain("a", [when_var("go")], [b("StatusEffectActuator", {"action": "apply", "effect": "stunned", "duration": "0.5"}), b("VariableActuator", {"variable_name": "go", "mode": "assign", "value": "false"})]),
		chain("b", [b("StatusEffectSensor", {"effect": "stunned", "check": "active", "store_time_left_in": "left"})], [inc("act")]),
		chain("c", [b("StatusEffectSensor", {"effect": "stunned", "check": "started"})], [inc("st")]),
		chain("d", [b("StatusEffectSensor", {"effect": "stunned", "check": "ended"})], [inc("en")])])
	await frames(3)
	o.go = true
	await seconds(0.2)
	check(o.act > 3 and o.st == 1, "active + started", [o.act, o.st])
	check(o.left > 0.1 and o.left < 0.5, "time left stored", o.left)
	await seconds(0.6)
	check(o.en == 1, "ended fires once", o.en)

func t_StatusEffectActuator__speed_affects_character() -> void:
	new_level3d()
	var p: CharacterBody3D = body3d("CharacterBody3D", "P", Vector3(0, 0.5, 0))
	vars(p, [["go", "bool", false]])
	level.add_child(p)
	apply(p, [chain("phys", [always()], [b("CharacterActuator", {})]),
		chain("w", [always()], [b("PositionActuator", {"movement_method": "character_velocity", "x": "4", "space": "global"})]),
		chain("s", [when_var("go")], [b("StatusEffectActuator", {"action": "apply", "effect": "slow_down", "duration": "5", "strength": "0.5"}), b("VariableActuator", {"variable_name": "go", "mode": "assign", "value": "false"})])])
	await seconds(0.3)
	var x0: float = p.position.x
	await seconds(0.5)
	var d_normal: float = p.position.x - x0
	p.go = true
	await frames(2)
	var x1: float = p.position.x
	await seconds(0.5)
	var d_slow: float = p.position.x - x1
	check(d_slow < d_normal * 0.8, "slow down reduces walking distance", [d_normal, d_slow])


# ---------------- Save / Load ----------------
func t_SaveLoadActuator__this_node() -> void:
	new_level3d()
	var o := obj("Hero", Vector3(1, 2, 3), "Node3D", [["hp", "int", 10], ["cmd", "int", 0]])
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	apply(o, [chain("s", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "1"})], [b("SaveLoadActuator", {"mode": "save", "scope": "this_node", "slot": "lbtest"}), clr]),
		chain("l", [b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": "2"})], [b("SaveLoadActuator", {"mode": "load", "scope": "this_node", "slot": "lbtest", "go_to_saved_scene": false}), clr])])
	await frames(2)
	o.cmd = 1
	await frames(3)
	o.position = Vector3(9, 9, 9)
	o.hp = 1
	o.cmd = 2
	await frames(4)
	check(vnear(o.position, Vector3(1, 2, 3)), "position restored", o.position)
	check(o.hp == 10, "variable restored", o.hp)


# ---------------- Lock-On ----------------
func t_LockOnActuator__lock_and_sensor() -> void:
	new_level3d()
	var p := obj("Player", Vector3(0, 0.5, 0), "Node3D", [["cmd", "int", 0], ["locked", "int", 0], ["just", "int", 0], ["lost", "int", 0], ["tname", "String", ""]])
	var e1: Node3D = body3d("Node3D", "Front", Vector3(0, 0.5, -5)); e1.add_to_group("enemies"); level.add_child(e1)
	var e2: Node3D = body3d("Node3D", "Behind", Vector3(0, 0.5, 4)); e2.add_to_group("enemies"); level.add_child(e2)
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	var c := func(v): return b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": str(v)})
	apply(p, [chain("lock", [c.call(1)], [b("LockOnActuator", {"action": "lock_nearest", "target_group": "enemies", "range": "12", "facing_node": "MeshInstance3D", "forward_axis": "-z", "turn_speed": "50"}), clr]),
		chain("next", [c.call(2)], [b("LockOnActuator", {"action": "next_target", "target_group": "enemies"}), clr]),
		chain("rel", [c.call(3)], [b("LockOnActuator", {"action": "release"}), clr]),
		chain("s1", [b("LockOnSensor", {"check": "is_locked_on", "store_target_name_in": "tname"})], [inc("locked")]),
		chain("s2", [b("LockOnSensor", {"check": "just_locked_on"})], [inc("just")]),
		chain("s3", [b("LockOnSensor", {"check": "lost_target"})], [inc("lost")])])
	await frames(3)
	p.cmd = 1
	await seconds(0.4)
	check(p.locked > 3 and p.just == 1, "locked on", [p.locked, p.just])
	check(p.tname == "Front", "locks the target in front first (facing -Z)", p.tname)
	var mesh: Node3D = p.get_node("MeshInstance3D")
	var to_t: Vector3 = (Vector3(p.get_meta("_lb_lock_target").global_position) - p.global_position).normalized() if p.has_meta("_lb_lock_target") and is_instance_valid(p.get_meta("_lb_lock_target")) else Vector3.ZERO
	var fwd: Vector3 = -mesh.global_transform.basis.z
	check(fwd.dot(to_t) > 0.9, "facing node (-Z) turns toward the locked target", [fwd, to_t])
	p.cmd = 2
	await frames(4)
	check(p.tname == "Behind", "next target switches", p.tname)
	p.cmd = 3
	await frames(4)
	check(p.lost >= 1, "release -> lost target fires", p.lost)


# ---------------- Animation (AnimationPlayer) ----------------
func _anim_obj() -> Node3D:
	new_level3d()
	var o := obj()
	var ap: AnimationPlayer = AnimationPlayer.new(); ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for nm in ["walk", "jump"]:
		var a := Animation.new(); a.length = 0.5
		var tr := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(tr, NodePath("MeshInstance3D:position:y"))
		a.track_insert_key(tr, 0.0, 0.0); a.track_insert_key(tr, 0.5, 1.0)
		lib.add_animation(nm, a)
	ap.add_animation_library("", lib)
	o.add_child(ap)
	return o

func t_AnimationActuator__modes() -> void:
	var o := _anim_obj()
	var ap: AnimationPlayer = o.get_node("AnimationPlayer")
	vars(o, [["cmd", "int", 0]])
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	var c := func(v): return b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": str(v)})
	apply(o, [chain("p", [c.call(1)], [b("AnimationActuator", {"mode": "play", "animation_name": "walk", "playback_mode": "loop"}), clr]),
		chain("s", [c.call(2)], [b("AnimationActuator", {"mode": "stop", "animation_name": "walk"}), clr]),
		chain("q", [c.call(3)], [b("AnimationActuator", {"mode": "play", "animation_name": "jump", "speed": "2.0", "playback_mode": "play_once"}), clr]),
		chain("r", [c.call(4)], [b("AnimationActuator", {"mode": "pause", "animation_name": "walk"}), clr])])
	await frames(2)
	o.cmd = 1
	await seconds(0.2)
	check(ap.is_playing() and ap.current_animation == "walk", "play walk", [ap.is_playing(), ap.current_animation])
	o.cmd = 4
	await frames(3)
	check(not ap.is_playing(), "pause", ap.is_playing())
	o.cmd = 2
	await frames(3)
	check(not ap.is_playing(), "stop", ap.is_playing())
	o.cmd = 3
	await frames(3)
	check(ap.current_animation == "jump" and near(ap.get_playing_speed(), 2.0, 0.01), "play jump at speed 2", [ap.current_animation, ap.get_playing_speed()])
	await seconds(0.5)
	check(not ap.is_playing(), "play_once ends", ap.is_playing())

func t_AnimationActuator__backwards() -> void:
	var o := _anim_obj()
	var ap: AnimationPlayer = o.get_node("AnimationPlayer")
	apply(o, [chain("p", [once()], [b("AnimationActuator", {"mode": "play", "animation_name": "walk", "play_backwards": true, "playback_mode": "play_once"})])])
	await seconds(0.1)
	var y: float = o.get_node("MeshInstance3D").position.y
	check(y > 0.5, "backwards starts near the end", y)


# ---------------- Sound ----------------
func t_SoundActuator__play_stop() -> void:
	new_level3d()
	var o := obj("O", Vector3.ZERO, "Node3D", [["cmd", "int", 0]])
	var gen := AudioStreamGenerator.new()
	ResourceSaver.save(AudioStreamWAV.new(), "user://lb_test.tres")
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	var data := PackedByteArray(); data.resize(44100)
	wav.data = data
	wav.mix_rate = 44100
	ResourceSaver.save(wav, "user://lb_tone.tres")
	var clr := b("VariableActuator", {"variable_name": "cmd", "mode": "assign", "value": "0"})
	var c := func(v): return b("VariableSensor", {"variable_name": "cmd", "evaluation_type": "equal", "value": str(v)})
	apply(o, [chain("p", [c.call(1)], [b("SoundActuator", {"mode": "play", "sound_file": "user://lb_tone.tres", "sound_name": "beep", "volume": -6.0, "pitch": 1.5})]),
		chain("s", [c.call(2)], [b("SoundActuator", {"mode": "stop", "sound_name": "beep"}), clr])])
	await frames(2)
	o.cmd = 1
	await frames(3)
	o.cmd = 0
	var players := o.find_children("*", "", true, false).filter(func(x): return x is AudioStreamPlayer or x is AudioStreamPlayer3D)
	var playing := players.filter(func(p): return p.playing)
	check(playing.size() >= 1, "a player is playing", players.map(func(p): return [p.name, p.playing]))
	if playing.size() > 0:
		check(near(playing[0].volume_db, -6.0, 0.1) and near(playing[0].pitch_scale, 1.5, 0.01), "volume/pitch applied", [playing[0].volume_db, playing[0].pitch_scale])
	o.cmd = 2
	await frames(3)
	check(o.find_children("*", "", true, false).filter(func(x): return (x is AudioStreamPlayer or x is AudioStreamPlayer3D) and x.playing).size() == 0, "stop by sound name")


func t_AnimationActuator__shared_resource_untouched() -> void:
	# Two instances share one Animation resource; looping one must not change the other.
	new_level3d()
	var shared := Animation.new(); shared.length = 0.5; shared.loop_mode = Animation.LOOP_NONE
	var lib := AnimationLibrary.new(); lib.add_animation("walk", shared)
	var objs: Array = []
	for i in 2:
		var o := obj("O%d" % i, Vector3(i * 3, 1, 0), "Node3D", [["go", "bool", i == 0]])
		var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"
		ap.add_animation_library("", lib)
		o.add_child(ap)
		objs.append(o)
	for o in objs:
		apply(o, [chain("a", [when_var("go")], [b("AnimationActuator", {"mode": "play", "animation_name": "walk", "playback_mode": "loop"})])])
	await seconds(0.8)
	var ap0: AnimationPlayer = objs[0].get_node("AnimationPlayer")
	var ap1: AnimationPlayer = objs[1].get_node("AnimationPlayer")
	check(ap0.is_playing() and ap0.get_animation("walk").loop_mode == Animation.LOOP_LINEAR, "playing instance loops", [ap0.is_playing(), ap0.get_animation("walk").loop_mode])
	check(shared.loop_mode == Animation.LOOP_NONE and ap1.get_animation("walk").loop_mode == Animation.LOOP_NONE, "shared resource / other instance unchanged", [shared.loop_mode, ap1.get_animation("walk").loop_mode])

func t_ObjectPoolActuator__two_spawners_same_scene() -> void:
	new_level3d()
	var o := obj("Spawner", Vector3(2, 1, 0), "Node3D", [["a", "bool", false], ["b2", "bool", false]])
	apply(o, [chain("a", [when_var("a")], [b("ObjectPoolActuator", {"action": "spawn", "scenes": [COIN], "pool_sizes": [2]}), b("VariableActuator", {"variable_name": "a", "mode": "assign", "value": "false"})]),
		chain("c", [when_var("b2")], [b("ObjectPoolActuator", {"action": "spawn", "scenes": [COIN], "pool_sizes": [2]}), b("VariableActuator", {"variable_name": "b2", "mode": "assign", "value": "false"})])])
	await frames(3)
	var total := get_tree().get_nodes_in_group("coins").size()
	check(total == 2, "one pool of 2 for the shared scene (not two)", total)
	o.a = true; await frames(3)
	o.b2 = true; await frames(3)
	var vis := get_tree().get_nodes_in_group("coins").filter(func(c): return c.visible).size()
	check(vis == 2, "both bricks spawn from the shared pool", vis)

func t_TweenActuator__missing_property_warns() -> void:
	new_level3d()
	var o := obj()
	apply(o, [chain("t", [always()], [b("TweenActuator", {"property": "modulate:a"}), b("VariableActuator", {"variable_name": "n", "mode": "add", "value": "1"})])])
	await frames(5)
	check(o.n >= 4, "later actuators in the chain still run", o.n)

func t_ProgressBarActuator__nothing_ticked_compiles() -> void:
	new_level3d()
	var o := obj()
	var src := apply(o, [chain("p", [always()], [b("ProgressBarActuator", {"set_value": false, "set_min": false, "set_max": false})])])
	check(not src.is_empty(), "compiles with Set Value/Min/Max all off")
