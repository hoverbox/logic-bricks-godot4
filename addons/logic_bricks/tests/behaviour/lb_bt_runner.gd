extends Node
## Loads a behaviour suite (from command-line args) and runs it.

func _ready() -> void:
	var suite_path := ""
	var tag := "bt"
	var only := ""
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() != 2: continue
		match kv[0]:
			"lb_suite": suite_path = kv[1]
			"lb_tag": tag = kv[1]
			"lb_only": only = kv[1]
	if suite_path.is_empty():
		return
	var suite: Node = load(suite_path).new()
	suite.name = "Suite"
	suite.out_tag = tag
	add_child(suite)
	await suite.run_all(only)
	suite.write_results()
	get_tree().quit()


static func spawn(suite: String, tag: String, only: String = "") -> int:
	var args: Array = ["--path", ProjectSettings.globalize_path("res://"), "res://addons/logic_bricks/tests/behaviour/lb_bt_runner.tscn", "--", "lb_suite=" + suite, "lb_tag=" + tag]
	if not only.is_empty():
		args.append("lb_only=" + only)
	return OS.create_process(OS.get_executable_path(), args)
