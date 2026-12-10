extends "res://addons/logic_bricks/tests/behaviour/lb_bt_base.gd"
## UI pass: UI bricks on Control nodes, plus a smoke test of common bricks on Controls.

var ui: Control

func uilvl() -> Control:
	new_level2d()
	var layer := CanvasLayer.new(); layer.name = "Layer"
	level.add_child(layer)
	ui = Control.new(); ui.name = "UI"
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	return ui

func add_ui(n: Node, name: String, parent: Node = null, vl: Array = []) -> Node:
	n.name = name
	if not vl.is_empty():
		vars(n, vl)
	(parent if parent else ui).add_child(n)
	return n

func once() -> Dictionary:
	return b("UIDelaySensor", {})

func inc(v: String = "n") -> Dictionary:
	return b("VariableActuator", {"variable_name": v, "mode": "add", "value": "1"})

func uvar(v: String) -> Dictionary:
	return b("UIVariableSensor", {"variable_name": v, "evaluation_type": "equal", "value": "true"})

func clear_var(v: String) -> Dictionary:
	return b("VariableActuator", {"variable_name": v, "mode": "assign", "value": "false"})

func button(name: String, pos := Vector2(100, 100), toggle := false, parent: Node = null, vl: Array = []) -> Button:
	var bt := Button.new(); bt.text = name; bt.position = pos; bt.size = Vector2(120, 40); bt.toggle_mode = toggle
	return add_ui(bt, name, parent, vl)

func click_at(p: Vector2, same_frame := false) -> void:
	var mv := InputEventMouseMotion.new(); mv.position = p; mv.global_position = p
	Input.parse_input_event(mv)
	await frames(2)
	var d := InputEventMouseButton.new(); d.button_index = MOUSE_BUTTON_LEFT; d.pressed = true; d.position = p; d.global_position = p
	Input.parse_input_event(d)
	if not same_frame:
		await frames(4)
	var u := InputEventMouseButton.new(); u.button_index = MOUSE_BUTTON_LEFT; u.pressed = false; u.position = p; u.global_position = p
	Input.parse_input_event(u)
	await frames(4)

func center_of(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


# ================= Button sensor =================
func _btn_sensor(event: String, toggle := false) -> Button:
	uilvl()
	var bt := button("PlayButton", Vector2(100, 100), toggle, null, [["n", "int", 0], ["held", "bool", false]])
	apply(bt, [chain("b", [b("UIButtonSensor", {"event": event, "store_pressed": "held"})], [inc()])])
	return bt

func t_UIButtonSensor__just_pressed_click() -> void:
	var bt := _btn_sensor("just_pressed")
	await frames(3)
	check(bt.n == 0, "nothing before a click", bt.n)
	await click_at(center_of(bt))
	check(bt.n == 1, "a mouse click fires Just Pressed once", bt.n)
	await click_at(center_of(bt))
	check(bt.n == 2, "second click fires again", bt.n)

func t_UIButtonSensor__fast_click_same_frame() -> void:
	# Press and release arrive in the same frame (fast taps, low frame rate, touch).
	var bt := _btn_sensor("just_pressed")
	var got := [0]
	bt.pressed.connect(func(): got[0] += 1)
	await frames(3)
	await click_at(center_of(bt), true)
	check(got[0] == 1, "engine registered the click (pressed signal)", got[0])
	check(bt.n == 1, "Just Pressed fires for a click that starts and ends in one frame", bt.n)

func t_UIButtonSensor__keyboard_accept() -> void:
	# Keyboard / gamepad: focus the button and press ui_accept.
	var bt := _btn_sensor("just_pressed")
	var got := [0]
	bt.pressed.connect(func(): got[0] += 1)
	await frames(3)
	bt.grab_focus()
	await frames(2)
	var k := InputEventAction.new(); k.action = "ui_accept"; k.pressed = true
	Input.parse_input_event(k)
	await frames(3)
	var k2 := InputEventAction.new(); k2.action = "ui_accept"; k2.pressed = false
	Input.parse_input_event(k2)
	await frames(4)
	check(got[0] == 1, "engine registered the keyboard press (pressed signal)", got[0])
	check(bt.n == 1, "Just Pressed fires for keyboard/gamepad activation", bt.n)

func t_UIButtonSensor__emit_pressed_from_actuator() -> void:
	# A Button actuator 'Emit Pressed' on a button with a Button sensor.
	uilvl()
	var bt := button("PlayButton", Vector2(100, 100), false, null, [["n", "int", 0]])
	var host: Control = add_ui(Control.new(), "Menu", null, [["go", "bool", false]])
	apply(bt, [chain("b", [b("UIButtonSensor", {"event": "just_pressed"})], [inc()])])
	apply(host, [chain("p", [uvar("go")], [b("UIButtonActuator", {"target_node_name": "PlayButton", "action": "emit_pressed"}), clear_var("go")])])
	await frames(3)
	host.go = true
	await frames(5)
	check(bt.n == 1, "Button sensor reacts to Emit Pressed from a Button actuator", bt.n)

func t_UIButtonSensor__pressed_released_hover_focus() -> void:
	var bt := _btn_sensor("pressed")
	await frames(2)
	var p := center_of(bt)
	var mv := InputEventMouseMotion.new(); mv.position = p; mv.global_position = p
	Input.parse_input_event(mv)
	await frames(2)
	var d := InputEventMouseButton.new(); d.button_index = MOUSE_BUTTON_LEFT; d.pressed = true; d.position = p; d.global_position = p
	Input.parse_input_event(d)
	await frames(6)
	check(bt.n >= 4 and bt.held, "Pressed fires every frame while held; store_pressed = true", [bt.n, bt.held])
	var u := InputEventMouseButton.new(); u.button_index = MOUSE_BUTTON_LEFT; u.pressed = false; u.position = p; u.global_position = p
	Input.parse_input_event(u)
	await frames(3)
	var c: int = bt.n
	await frames(4)
	check(bt.n == c and not bt.held, "stops after release; store_pressed = false", [c, bt.n, bt.held])
	_reset()
	bt = _btn_sensor("just_released")
	await frames(2)
	await click_at(center_of(bt))
	check(bt.n == 1, "Just Released fires once per click", bt.n)
	_reset()
	bt = _btn_sensor("hovering")
	await frames(2)
	var away := InputEventMouseMotion.new(); away.position = Vector2(600, 500); away.global_position = away.position
	Input.parse_input_event(away)
	await frames(3)
	var h0: int = bt.n
	var mv2 := InputEventMouseMotion.new(); mv2.position = center_of(bt); mv2.global_position = mv2.position
	Input.parse_input_event(mv2)
	await frames(5)
	check(h0 == 0 and bt.n >= 3, "Hovering fires while the mouse is over it", [h0, bt.n])
	_reset()
	bt = _btn_sensor("focused")
	await frames(3)
	var f0: int = bt.n
	bt.grab_focus()
	await frames(4)
	check(f0 == 0 and bt.n >= 3, "Focused fires while focused", [f0, bt.n])

func t_UIButtonSensor__toggled() -> void:
	var bt := _btn_sensor("toggled_on", true)
	await frames(3)
	check(bt.n == 0, "toggle off: Toggled On idle", bt.n)
	await click_at(center_of(bt))
	await frames(3)
	check(bt.button_pressed and bt.n >= 3, "after a click it is on and Toggled On fires", [bt.button_pressed, bt.n])
	_reset()
	bt = _btn_sensor("toggled_off", true)
	await frames(4)
	check(bt.n >= 3, "Toggled Off fires while off", bt.n)

func t_UIButtonSensor__named_target_own_copy() -> void:
	# Two copies of a menu panel, each with a child "OK" button; the sensor on each panel
	# should watch its own button.
	uilvl()
	var p1: Control = add_ui(Control.new(), "Panel1", null, [["n", "int", 0]])
	var p2: Control = add_ui(Control.new(), "Panel2", null, [["n", "int", 0]])
	var b1 := button("OK", Vector2(50, 50), false, p1)
	var b2 := button("OK", Vector2(300, 50), false, p2)
	apply(p2, [chain("b", [b("UIButtonSensor", {"target_node_name": "OK", "event": "just_pressed"})], [inc()])])
	await frames(3)
	await click_at(center_of(b1))
	check(p2.n == 0, "clicking the other copy's OK does nothing", p2.n)
	await click_at(center_of(b2))
	check(p2.n == 1, "clicking its own OK fires", p2.n)


# ================= Button actuator =================
func t_UIButtonActuator__actions() -> void:
	uilvl()
	var bt := button("Opt", Vector2(100, 100), true)
	var host: Control = add_ui(Control.new(), "Menu")
	var pressed_count := [0]
	bt.pressed.connect(func(): pressed_count[0] += 1)
	apply(host, [chain("a", [once()], [b("UIButtonActuator", {"target_node_name": "Opt", "action": "emit_pressed"})])])
	await frames(3)
	check(pressed_count[0] == 1, "Emit Pressed fires the pressed signal once", pressed_count[0])
	apply(host, [chain("a", [once()], [b("UIButtonActuator", {"target_node_name": "Opt", "action": "press"})])])
	await frames(3)
	check(bt.button_pressed, "Press (toggle button) -> on", bt.button_pressed)
	apply(host, [chain("a", [once()], [b("UIButtonActuator", {"target_node_name": "Opt", "action": "toggle"})])])
	await frames(3)
	check(not bt.button_pressed, "Toggle -> off", bt.button_pressed)
	apply(host, [chain("a", [once()], [b("UIButtonActuator", {"target_node_name": "Opt", "action": "toggle"})])])
	await frames(3)
	apply(host, [chain("a", [once()], [b("UIButtonActuator", {"target_node_name": "Opt", "action": "release"})])])
	await frames(3)
	check(not bt.button_pressed, "Release -> off", bt.button_pressed)

func t_UIButtonActuator__press_normal_button() -> void:
	# Press on a plain (non-toggle) Button: what does the user get?
	uilvl()
	var bt := button("Go", Vector2(100, 100), false)
	var host: Control = add_ui(Control.new(), "Menu")
	var pressed_count := [0]
	bt.pressed.connect(func(): pressed_count[0] += 1)
	apply(host, [chain("a", [once()], [b("UIButtonActuator", {"target_node_name": "Go", "action": "press"})])])
	await frames(3)
	check(bt.button_pressed or pressed_count[0] > 0, "Press on a normal Button has a visible effect (pressed state or pressed signal)", [bt.button_pressed, pressed_count[0]])

func t_UIButtonActuator__self_default() -> void:
	uilvl()
	var bt := button("Self", Vector2(100, 100), true)
	apply(bt, [chain("a", [once()], [b("UIButtonActuator", {"action": "press"})])])
	await frames(3)
	check(bt.button_pressed, "self (default target)", bt.button_pressed)


# ================= Focus / Popup / Window =================
func t_UIFocusActuator__grab_release() -> void:
	uilvl()
	var bt := button("Field", Vector2(100, 100))
	var host: Control = add_ui(Control.new(), "Menu")
	apply(host, [chain("f", [once()], [b("UIFocusActuator", {"target_node_name": "Field"})])])
	await frames(3)
	check(bt.has_focus(), "grab focus", bt.has_focus())
	apply(host, [chain("f", [once()], [b("UIFocusActuator", {"target_node_name": "Field", "action": "release_focus"})])])
	await frames(3)
	check(not bt.has_focus(), "release focus", bt.has_focus())

func t_UIPopupActuator__control_and_popup() -> void:
	uilvl()
	var panel: Panel = add_ui(Panel.new(), "Box")
	panel.visible = false
	var host: Control = add_ui(Control.new(), "Menu")
	for step in [["show", true], ["toggle", false], ["toggle", true], ["hide", false], ["popup_centered", true]]:
		apply(host, [chain("p", [once()], [b("UIPopupActuator", {"target_node_name": "Box", "action": step[0]})])])
		await frames(3)
		check(panel.visible == step[1], "Panel: %s -> visible %s" % step, panel.visible)
	var pp := PopupPanel.new(); pp.size = Vector2i(200, 100)
	add_ui(pp, "Pop")
	apply(host, [chain("p", [once()], [b("UIPopupActuator", {"target_node_name": "Pop", "action": "popup_centered"})])])
	await frames(3)
	check(pp.visible, "PopupPanel: popup centered shows it", pp.visible)
	apply(host, [chain("p", [once()], [b("UIPopupActuator", {"target_node_name": "Pop", "action": "hide"})])])
	await frames(3)
	check(not pp.visible, "PopupPanel: hide", pp.visible)

func t_UIWindowActuator__actions() -> void:
	uilvl()
	var w := Window.new(); w.size = Vector2i(200, 120); w.visible = false
	add_ui(w, "Win")
	var host: Control = add_ui(Control.new(), "Menu")
	for step in [["show", true], ["toggle", false], ["popup_centered", true], ["hide", false]]:
		apply(host, [chain("w", [once()], [b("UIWindowActuator", {"target_node_name": "Win", "action": step[0]})])])
		await frames(3)
		check(w.visible == step[1], "Window: %s -> visible %s" % step, w.visible)


# ================= Scroll / Tab / Slider =================
func _scroller() -> ScrollContainer:
	var sc := ScrollContainer.new(); sc.size = Vector2(200, 200); sc.position = Vector2(50, 50)
	add_ui(sc, "Scroll")
	var big := Control.new(); big.custom_minimum_size = Vector2(1000, 1000)
	sc.add_child(big)
	return sc

func t_UIScrollActuator__set_add_axes() -> void:
	uilvl()
	var sc := _scroller()
	var host: Control = add_ui(Control.new(), "Menu", null, [["amt", "int", 30]])
	await frames(3)
	apply(host, [chain("s", [once()], [b("UIScrollActuator", {"target_node_name": "Scroll", "y": "120"})])])
	await frames(3)
	check(sc.scroll_vertical == 120 and sc.scroll_horizontal == 0, "set vertical 120", [sc.scroll_horizontal, sc.scroll_vertical])
	apply(host, [chain("s", [once()], [b("UIScrollActuator", {"target_node_name": "Scroll", "mode": "add", "y": "amt"})])])
	await frames(3)
	check(sc.scroll_vertical == 150, "add vertical from a variable (+30)", sc.scroll_vertical)
	apply(host, [chain("s", [once()], [b("UIScrollActuator", {"target_node_name": "Scroll", "axis": "horizontal", "x": "70"})])])
	await frames(3)
	check(sc.scroll_horizontal == 70 and sc.scroll_vertical == 150, "set horizontal only", [sc.scroll_horizontal, sc.scroll_vertical])
	apply(host, [chain("s", [once()], [b("UIScrollActuator", {"target_node_name": "Scroll", "axis": "both", "x": "10", "y": "20"})])])
	await frames(3)
	check(sc.scroll_horizontal == 10 and sc.scroll_vertical == 20, "set both", [sc.scroll_horizontal, sc.scroll_vertical])

func t_UITabActuator__set_next_prev() -> void:
	uilvl()
	var tc := TabContainer.new(); tc.size = Vector2(300, 200)
	add_ui(tc, "Tabs")
	for i in 3:
		var p := Control.new(); p.name = "Tab%d" % i
		tc.add_child(p)
	var host: Control = add_ui(Control.new(), "Menu")
	await frames(2)
	apply(host, [chain("t", [once()], [b("UITabActuator", {"target_node_name": "Tabs", "tab_index": "2"})])])
	await frames(3)
	check(tc.current_tab == 2, "set tab 2", tc.current_tab)
	apply(host, [chain("t", [once()], [b("UITabActuator", {"target_node_name": "Tabs", "action": "next"})])])
	await frames(3)
	check(tc.current_tab == 0, "next wraps 2 -> 0", tc.current_tab)
	apply(host, [chain("t", [once()], [b("UITabActuator", {"target_node_name": "Tabs", "action": "previous"})])])
	await frames(3)
	check(tc.current_tab == 2, "previous wraps 0 -> 2", tc.current_tab)
	apply(host, [chain("t", [once()], [b("UITabActuator", {"target_node_name": "Tabs", "tab_index": "9"})])])
	await frames(3)
	check(tc.current_tab == 2, "out-of-range index clamps to last", tc.current_tab)

func t_UISliderActuator__set_add() -> void:
	uilvl()
	var s := HSlider.new(); s.min_value = 0; s.max_value = 10; s.step = 0.5; s.size = Vector2(200, 20)
	add_ui(s, "Volume")
	var host: Control = add_ui(Control.new(), "Menu")
	apply(host, [chain("s", [once()], [b("UISliderActuator", {"target_node_name": "Volume", "value": "4"})])])
	await frames(3)
	check(near(s.value, 4.0), "set 4", s.value)
	apply(host, [chain("s", [once()], [b("UISliderActuator", {"target_node_name": "Volume", "mode": "add", "value": "1.5"})])])
	await frames(3)
	check(near(s.value, 5.5), "add 1.5", s.value)
	apply(host, [chain("s", [once()], [b("UISliderActuator", {"target_node_name": "Volume", "value": "99"})])])
	await frames(3)
	check(near(s.value, 10.0), "clamped to max", s.value)


# ================= Text / Progress Bar =================
func t_UITextActuator__modes_formats() -> void:
	uilvl()
	var lb: Label = add_ui(Label.new(), "Score", null, [["score", "int", 7], ["t", "float", 83.5], ["place", "int", 2], ["f", "float", 3.6], ["who", "String", "Score"]])
	apply(lb, [chain("t", [b("UIAlwaysSensor", {})], [b("UITextActuator", {"variable_name": "score", "prefix": "Pts: ", "suffix": "!"})])])
	await frames(3)
	check(lb.text == "Pts: 7!", "self, variable with prefix/suffix", lb.text)
	lb.score = 12
	await frames(2)
	check(lb.text == "Pts: 12!", "updates when the variable changes", lb.text)
	for fmt in [["time", "t", ""], ["ordinal", "place", "2nd"], ["whole_number", "f", "4"]]:
		apply(lb, [chain("t", [b("UIAlwaysSensor", {})], [b("UITextActuator", {"variable_name": fmt[1], "format": fmt[0]})])])
		await frames(3)
		if fmt[0] == "time":
			check(lb.text.begins_with("01:23"), "format time (83.5 s)", lb.text)
		else:
			check(lb.text == fmt[2], "format %s" % fmt[0], lb.text)
	apply(lb, [chain("t", [once()], [b("UITextActuator", {"mode": "static", "static_text": "Game Over"})])])
	await frames(3)
	check(lb.text == "Game Over", "static text", lb.text)

func t_UITextActuator__targets() -> void:
	uilvl()
	var host: Control = add_ui(Control.new(), "HUD", null, [["score", "int", 5], ["which", "String", "Rich"]])
	var lb: Label = add_ui(Label.new(), "ScoreLabel")
	var rt: RichTextLabel = add_ui(RichTextLabel.new(), "Rich")
	var btn: Button = add_ui(Button.new(), "Btn")
	var le: LineEdit = add_ui(LineEdit.new(), "Field")
	apply(host, [chain("t", [once()], [b("UITextActuator", {"target_node_name": "ScoreLabel", "variable_name": "score"}),
		b("UITextActuator", {"target_node_name": "which", "node_name_source": "string_variable", "variable_name": "score"})])])
	await frames(3)
	check(lb.text == "5", "named Label", lb.text)
	check(rt.text == "5", "RichTextLabel chosen through a String variable", rt.text)
	apply(host, [chain("t", [once()], [b("UITextActuator", {"target_node_name": "Btn", "mode": "static", "static_text": "Play"}),
		b("UITextActuator", {"target_node_name": "Field", "mode": "static", "static_text": "Name"})])])
	await frames(3)
	check(btn.text == "Play", "Button text (\"other text UI node\" per description)", btn.text)
	check(le.text == "Name", "LineEdit text (\"other text UI node\" per description)", le.text)

func t_UIProgressBarActuator__value_bounds_transition() -> void:
	uilvl()
	var pb: ProgressBar = add_ui(ProgressBar.new(), "ProgressBar", null, [])
	var host: Control = add_ui(Control.new(), "HUD", null, [["hp", "float", 40.0], ["go", "bool", false]])
	apply(host, [chain("p", [once()], [b("UIProgressBarActuator", {"value": "hp"})])])
	await frames(3)
	check(near(pb.value, 40.0), "value from variable (default target name ProgressBar)", pb.value)
	apply(host, [chain("p", [once()], [b("UIProgressBarActuator", {"set_value": false, "set_min": true, "min_value": "500", "set_max": true, "max_value": "200"})])])
	await frames(3)
	check(near(pb.min_value, 200.0) and near(pb.max_value, 500.0), "min and max set together are ordered", [pb.min_value, pb.max_value])
	pb.min_value = 0; pb.max_value = 100; pb.value = 0
	apply(host, [chain("p", [b("UIAlwaysSensor", {})], [b("UIProgressBarActuator", {"value": "100", "transition": true, "transition_speed": "5"})])])
	await seconds(0.1)
	var mid := pb.value
	await seconds(1.5)
	check(mid > 5.0 and mid < 90.0 and pb.value > 98.0, "transition eases toward the value", [mid, pb.value])

func t_UIProgressBarActuator__self() -> void:
	uilvl()
	var pb: ProgressBar = add_ui(ProgressBar.new(), "HealthBar", null, [["hp", "float", 30.0]])
	apply(pb, [chain("p", [once()], [b("UIProgressBarActuator", {"target_node_name": "self", "value": "hp"})])])
	await frames(3)
	check(near(pb.value, 30.0), "target 'self' works like the other UI bricks", pb.value)

func t_UIProgressBarActuator__store_value() -> void:
	uilvl()
	var pb: ProgressBar = add_ui(ProgressBar.new(), "ProgressBar", null, [])
	pb.value = 65.0
	var host: Control = add_ui(Control.new(), "HUD", null, [["bar_now", "float", 0.0]])
	apply(host, [chain("p", [once()], [b("UIProgressBarActuator", {"set_value": false, "store_value": true, "store_as": "bar_now"})])])
	await frames(3)
	check(near(host.get("bar_now"), 65.0) and near(pb.value, 65.0), "read-only: stores the bar's value without changing it", [host.get("bar_now"), pb.value])
	apply(host, [chain("p", [once()], [b("UIProgressBarActuator", {"value": "20", "store_value": true, "store_as": "fresh_var"})])])
	await frames(3)
	var fresh = host.get("fresh_var")
	check(fresh != null and near(float(fresh), 20.0), "stores after setting, declaring an undeclared variable", fresh)


# ================= Color / Visibility / Tween / Flash / Audio =================
func t_UIModulateActuator__modes() -> void:
	uilvl()
	var p: Panel = add_ui(Panel.new(), "Card")
	var host: Control = add_ui(Control.new(), "HUD")
	apply(host, [chain("m", [once()], [b("UIModulateActuator", {"target_node_name": "Card", "color": Color(1, 0, 0, 0.5)}),
		b("UIModulateActuator", {"target_node_name": "HUD", "target_modulate": "modulate", "color": Color(0, 0, 1, 1)})])])
	await frames(3)
	check(p.self_modulate.is_equal_approx(Color(1, 0, 0, 0.5)), "self_modulate on a named Panel", p.self_modulate)
	check(host.modulate.is_equal_approx(Color(0, 0, 1, 1)), "modulate on itself by name", host.modulate)
	apply(host, [chain("m", [b("UIAlwaysSensor", {})], [b("UIModulateActuator", {"target_node_name": "Card", "color": Color(0, 1, 0, 1), "transition": true, "transition_speed": "4"})])])
	await seconds(0.1)
	var mid := p.self_modulate
	await seconds(1.5)
	check(mid.g > 0.05 and mid.g < 0.9 and p.self_modulate.g > 0.97, "transition", [mid, p.self_modulate])

func t_UIVisibilityActuator__actions() -> void:
	uilvl()
	var p: Panel = add_ui(Panel.new(), "Card")
	for step in [["hide", false], ["show", true], ["toggle", false], ["toggle", true]]:
		apply(p, [chain("v", [once()], [b("UIVisibilityActuator", {"action": step[0]})])])
		await frames(3)
		check(p.visible == step[1], "self: %s -> %s" % step, p.visible)
	var host: Control = add_ui(Control.new(), "HUD")
	apply(host, [chain("v", [once()], [b("UIVisibilityActuator", {"target_node_name": "Card", "action": "hide"})])])
	await frames(3)
	check(not p.visible, "named target", p.visible)

func t_UITweenActuator__control() -> void:
	uilvl()
	var p: Panel = add_ui(Panel.new(), "Card")
	p.position = Vector2(10, 200)
	apply(p, [chain("t", [once()], [b("UITweenActuator", {"target_value": "50", "duration": "0.2"})])])
	await seconds(0.4)
	check(near(p.position.y, 50.0, 0.5), "default property position:y on a Control", p.position.y)
	var host: Control = add_ui(Control.new(), "HUD")
	apply(host, [chain("t", [once()], [b("UITweenActuator", {"target_mode": "node", "target_node_name": "Card", "property": "modulate:a", "target_value": "0.0", "duration": "0.2"})])])
	await seconds(0.4)
	check(near(p.modulate.a, 0.0, 0.01), "fade a named Control (modulate:a)", p.modulate.a)
	p.modulate.a = 1.0
	apply(host, [chain("t", [once()], [b("UITweenActuator", {"target_mode": "node", "target_node_name": "Card", "property": "scale:x", "target_value": "2.0", "duration": "0.1", "loop": true})])])
	var lows := 0
	var last := 1.0
	for i in 30:
		await get_tree().process_frame
		if p.scale.x < last - 0.3:
			lows += 1
		last = p.scale.x
	check(lows >= 1, "loop restarts", lows)

func t_UIScreenFlashActuator__flash() -> void:
	uilvl()
	var host: Control = add_ui(Control.new(), "HUD")
	apply(host, [chain("f", [once()], [b("UIScreenFlashActuator", {"duration": "0.3"})])])
	var seen := 0.0
	for i in 10:
		await get_tree().process_frame
		for r in get_tree().root.find_children("*", "ColorRect", true, false):
			if r.visible and r.get_global_rect().size.x >= get_viewport().get_visible_rect().size.x - 1.0:
				seen = maxf(seen, r.color.a * r.modulate.a)
	await seconds(0.6)
	var left := 0.0
	for r in get_tree().root.find_children("*", "ColorRect", true, false):
		if r.visible:
			left = maxf(left, r.color.a * r.modulate.a)
	check(seen > 0.3, "a full-screen overlay appears", seen)
	check(left < 0.01, "and fades out", left)

func t_UIAudio2DActuator__play_stop() -> void:
	ResourceSaver.save(AudioStreamWAV.new(), "user://lbt_ui_silence.tres")
	uilvl()
	var host: Control = add_ui(Control.new(), "HUD")
	apply(host, [chain("a", [once()], [b("UIAudio2DActuator", {"sound_file": "user://lbt_ui_silence.tres", "sound_name": "click"})])])
	await frames(3)
	var players := host.find_children("*", "AudioStreamPlayer", true, false)
	check(players.size() >= 1, "creates an AudioStreamPlayer on a Control", host.get_children().map(func(c): return c.get_class()))


# ================= Two copies of a UI scene =================
func t_UILookup__two_copies() -> void:
	# Two copies of a HUD panel (e.g. split-screen players), each with the same child names.
	uilvl()
	var hud: Array = []
	for i in 2:
		var h: Control = add_ui(Control.new(), "HUD%d" % (i + 1), null, [["score", "int", 10 * (i + 1)]])
		add_ui(Label.new(), "Score", h)
		add_ui(ProgressBar.new(), "Bar", h)
		var t := TabContainer.new(); add_ui(t, "Tabs", h)
		for k in 2:
			var c := Control.new(); c.name = "T%d" % k; t.add_child(c)
		var s := HSlider.new(); s.max_value = 10; add_ui(s, "Slider", h)
		add_ui(Panel.new(), "Card", h)
		var tg := Button.new(); tg.toggle_mode = true; add_ui(tg, "Toggle", h)
		add_ui(Panel.new(), "Pop", h)
		var w := Window.new(); w.size = Vector2i(80, 60); w.visible = false; add_ui(w, "Win", h)
		var sc := ScrollContainer.new(); sc.size = Vector2(100, 100); add_ui(sc, "Scroll", h)
		var big := Control.new(); big.custom_minimum_size = Vector2(500, 500); sc.add_child(big)
		hud.append(h)
	await frames(2)
	var h2: Control = hud[1]
	apply(h2, [chain("x", [once()], [
		b("UITextActuator", {"target_node_name": "Score", "variable_name": "score"}),
		b("UIProgressBarActuator", {"target_node_name": "Bar", "value": "77"}),
		b("UITabActuator", {"target_node_name": "Tabs", "tab_index": "1"}),
		b("UISliderActuator", {"target_node_name": "Slider", "value": "6"}),
		b("UIVisibilityActuator", {"target_node_name": "Card", "action": "hide"}),
		b("UIModulateActuator", {"target_node_name": "Card", "color": Color(1, 0, 0, 1)}),
		b("UIButtonActuator", {"target_node_name": "Toggle", "action": "press"}),
		b("UIScrollActuator", {"target_node_name": "Scroll", "y": "40"}),
		b("UIFocusActuator", {"target_node_name": "Toggle"}),
		b("UIPopupActuator", {"target_node_name": "Pop", "action": "hide"}),
		b("UIWindowActuator", {"target_node_name": "Win", "action": "show"})])])
	await frames(4)
	var h1: Control = hud[0]
	var cases := [
		["Text", h2.get_node("Score").text == "20", h1.get_node("Score").text == ""],
		["Progress Bar", near(h2.get_node("Bar").value, 77.0), near(h1.get_node("Bar").value, 0.0)],
		["Tab", h2.get_node("Tabs").current_tab == 1, h1.get_node("Tabs").current_tab == 0],
		["Slider", near(h2.get_node("Slider").value, 6.0), near(h1.get_node("Slider").value, 0.0)],
		["Visibility", not h2.get_node("Card").visible, h1.get_node("Card").visible],
		["Color", h2.get_node("Card").self_modulate == Color(1, 0, 0, 1), h1.get_node("Card").self_modulate == Color.WHITE],
		["Button", h2.get_node("Toggle").button_pressed, not h1.get_node("Toggle").button_pressed],
		["Scroll", h2.get_node("Scroll").scroll_vertical == 40, h1.get_node("Scroll").scroll_vertical == 0],
		["Focus", h2.get_node("Toggle").has_focus(), not h1.get_node("Toggle").has_focus()],
		["Popup", not h2.get_node("Pop").visible, h1.get_node("Pop").visible],
		["Window", h2.get_node("Win").visible, not h1.get_node("Win").visible],
	]
	for c in cases:
		check(c[1] and c[2], "%s: second HUD changes its own child, first HUD untouched" % c[0], {"own_changed": c[1], "other_untouched": c[2]})


# ================= Common bricks on Controls (smoke) =================
func t_UICommon__sensors() -> void:
	uilvl()
	if not InputMap.has_action("lb_ui_ok"):
		InputMap.add_action("lb_ui_ok")
	var c: Control = add_ui(Control.new(), "HUD", null, [["a", "int", 0], ["d", "int", 0], ["v", "int", 0], ["flag", "bool", false], ["msg", "int", 0], ["got", "String", ""], ["inp", "int", 0], ["rnd", "int", 0], ["tm", "int", 0], ["grp", "int", 0]])
	c.add_to_group("hud")
	apply(c, [chain("a", [b("UIAlwaysSensor", {})], [inc("a")]),
		chain("d", [b("UIDelaySensor", {"delay": "0.2"})], [inc("d")]),
		chain("v", [uvar("flag")], [inc("v")]),
		chain("m", [b("UIMessageSensor", {"signal_name": "ping", "store_value_in": "got"})], [inc("msg")]),
		chain("i", [b("UIInputMapSensor", {"input_mode": "just_pressed", "action_name": "lb_ui_ok"})], [inc("inp")]),
		chain("r", [b("UIRandomSensor", {"chance_percent": "100"})], [inc("rnd")]),
		chain("t", [b("TimerSensor", {"timer_name": "hudt", "check": "finished"})], [inc("tm")]),
		chain("g", [b("GroupSensor", {"check": "in_group", "group_name": "hud"})], [inc("grp")]),
		chain("ts", [once()], [b("TimerActuator", {"timer_name": "hudt", "seconds": "0.2"})])])
	var sender: Control = add_ui(Control.new(), "Sender")
	apply(sender, [chain("s", [b("UIDelaySensor", {"delay": "0.1"})], [b("MessageActuator", {"signal_name": "ping", "value": "\"hello\""})])])
	await frames(3)
	check(c.a >= 2, "Always", c.a)
	check(c.d == 0, "Delay: not before 0.2 s", c.d)
	c.flag = true
	Input.action_press("lb_ui_ok")
	await frames(2)
	Input.action_release("lb_ui_ok")
	await seconds(0.45)
	check(c.d == 1, "Delay fires once after 0.2 s", c.d)
	check(c.v >= 2, "Variable", c.v)
	check(c.msg == 1 and c.got == "hello", "Signal Receive with stored value", [c.msg, c.got])
	check(c.inp == 1, "Input Just Pressed", c.inp)
	check(c.rnd >= 2, "Random 100%", c.rnd)
	check(c.tm == 1, "Timer finished", c.tm)
	check(c.grp >= 2, "Group In Group", c.grp)

func t_UICommon__actuators() -> void:
	uilvl()
	var lb: Label = add_ui(Label.new(), "Title", null, [["copy", "int", 0], ["st", "int", 0]])
	var other: Control = add_ui(Control.new(), "Store", null, [["coins", "int", 42]])
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new(); var an := Animation.new(); an.length = 0.2
	var tr := an.add_track(Animation.TYPE_VALUE); an.track_set_path(tr, NodePath(".:modulate:a")); an.track_insert_key(tr, 0.0, 1.0); an.track_insert_key(tr, 0.2, 0.0)
	lib.add_animation("fade", an); ap.add_animation_library("", lib)
	lb.add_child(ap)
	apply(other, [chain("idle", [b("UIDelaySensor", {"delay": "99"})], [inc("coins")])])
	apply(lb, [chain("x", [once()], [b("PropertyActuator", {"property_name": "text", "value": "Hello"}),
		b("GetVariableActuator", {"source_node_name": "Store", "variable_name": "coins", "store_as": "copy"}),
		b("AnimationActuator", {"animation_name": "fade"})])])
	await frames(3)
	check(lb.text == "Hello", "Inspector Properties sets Label.text", lb.text)
	check(lb.copy == 42, "Get Variable from another Control", lb.copy)
	await seconds(0.4)
	check(near(lb.modulate.a, 0.0, 0.05), "Animation plays on a Control", lb.modulate.a)
	apply(lb, [chain("g", [once()], [b("GameActuator", {"action": "pause"})])])
	await frames(3)
	check(get_tree().paused, "Game: pause", get_tree().paused)
	get_tree().paused = false


func t_UIButtonSensor__two_triggers_one_button_and_fast_pressed() -> void:
	uilvl()
	var bt := button("PlayButton", Vector2(100, 100), false, null, [["a", "int", 0], ["c", "int", 0], ["held", "int", 0], ["rel", "int", 0]])
	apply(bt, [chain("a", [b("UIButtonSensor", {"event": "just_pressed"})], [inc("a")]),
		chain("c", [b("UIButtonSensor", {"event": "just_pressed"})], [inc("c")]),
		chain("h", [b("UIButtonSensor", {"event": "pressed"})], [inc("held")]),
		chain("r", [b("UIButtonSensor", {"event": "just_released"})], [inc("rel")])])
	await frames(3)
	await click_at(center_of(bt), true)
	check(bt.a == 1 and bt.c == 1, "two triggers on one button each fire once", [bt.a, bt.c])
	check(bt.held >= 1, "Pressed is on for at least one frame even for a one-frame click", bt.held)
	check(bt.rel == 1, "Just Released fires once for a one-frame click", bt.rel)
	var a0: int = bt.a
	await frames(6)
	check(bt.a == a0, "no repeat fires afterwards", [a0, bt.a])

func t_UIMenu__each_trigger_once() -> void:
	var R = load("res://addons/logic_bricks/core/brick_registry.gd")
	R.refresh()
	var names: Dictionary = {}
	for i in R.get_bricks_by_type("sensor", "ui"):
		var nm := str(i["name"]).replace("Compare ", "")
		names[nm] = names.get(nm, []) + [str(i["class"])]
	var dups: Dictionary = {}
	for k in names:
		if names[k].size() > 1:
			dups[k] = names[k]
	check(dups.is_empty(), "each trigger appears once in the UI menu", dups)
	check(R.get_script_path("AlwaysSensor") != "" and R.get_script_path("UIAlwaysSensor") != "", "both classes still load for old graphs")
