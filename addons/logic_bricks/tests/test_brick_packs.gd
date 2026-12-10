extends SceneTree

# godot --headless --path . --script res://addons/logic_bricks/tests/test_brick_packs.gd
#
# Brick packs, part 1: a pack announced in Engine metadata has its bricks
# registered as "<pack_id>:<Class>", saved with that id, and its generated code
# still loads when the pack's runtime file is missing.
#
# Builds a throwaway pack under res://addons/lb_test_pack_tmp/ and deletes it
# afterwards. Its bricks live in "ui/bricks" so the path contains "/ui/": the
# registry must infer type/domain only from below the pack's bricks folder.

const Registry = preload("res://addons/logic_bricks/core/brick_registry.gd")
const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")
const MissingPackBrick = preload("res://addons/logic_bricks/core/missing_pack_brick.gd")
const OutdatedScripts = preload("res://addons/logic_bricks/core/outdated_scripts.gd")
const PacksHelper = preload("res://addons/logic_bricks/ui/panel_packs_helper.gd")
const SCRIPTS_DIR := "res://_lb_pack_test_scripts"

const PACK_DIR := "res://addons/lb_test_pack_tmp"
const MANIFEST := PACK_DIR + "/logic_bricks_pack.cfg"
const DUP_DIR := "res://addons/lb_test_pack_tmp_dup"
const DUP_MANIFEST := DUP_DIR + "/logic_bricks_pack.cfg"
const RUNTIME := PACK_DIR + "/runtime/ping.gd"
const MISSING_RUNTIME := PACK_DIR + "/runtime/not_installed.gd"

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run_checks")


func check(condition: bool, message: String, detail = null) -> void:
	if not condition:
		_failures.append(message + ("" if detail == null else "\n      " + str(detail)))
		push_error("FAIL: " + message)


func run_checks() -> void:
	_cleanup()
	_write_pack()
	var previous_meta: Array = Engine.get_meta(Registry.PACKS_META, [])

	# --- Not announced: nothing registered -------------------------------
	Engine.set_meta(Registry.PACKS_META, [])
	Registry.refresh()
	check(Registry.get_script_path("lbtest:PingActuator").is_empty(), "Unannounced pack must not register bricks")
	var installed := Registry.scan_installed_packs()
	var found_installed := false
	for pack in installed:
		if str(pack.get("id", "")) == "lbtest":
			found_installed = true
			check(not bool(pack.get("registered", true)), "Scan lists a disabled pack as not registered")
	check(found_installed, "scan_installed_packs() finds packs that are not announced")

	# --- Announced (two packs, same id: second is refused) ----------------
	Engine.set_meta(Registry.PACKS_META, [MANIFEST, DUP_MANIFEST])
	# ensure_scanned() alone must notice the change (no refresh() call).
	Registry.ensure_scanned()

	var info := Registry.get_brick_info("lbtest:PingActuator")
	check(not info.is_empty(), "Pack brick registers as lbtest:PingActuator")
	check(str(info.get("type", "")) == "actuator", "Type comes from get_brick_info()")
	check(str(info.get("domain", "")) == "3d", "Domain is inferred below the pack's bricks folder (not from /ui/ above it), got %s" % info.get("domain", ""))
	check(str(info.get("local_class", "")) == "PingActuator", "local_class is the unprefixed class")
	check(str(info.get("pack_name", "")) == "Test Pack", "pack_name is stored")
	check(str(info.get("category", "")) == "Testing", "Pack picks its own category")
	check(str(info.get("pack_tag", "")) == "TP", "Badge uses the manifest tag")

	# --- Dependencies (Phase 3) ---------------------------------------------
	var problems := Registry.get_pack_requirement_problems("lbtest")
	check(problems.has('addon "lb_no_such_addon" (not installed)'), "Missing addon is reported", problems)
	check(problems.has("setting logic_bricks_test/never_set = true"), "Missing project setting is reported", problems)
	check(problems.size() == 2, "Present addon and matching setting are not reported", problems)
	check(not Registry.get_script_path("lbtest:PingActuator").is_empty(), "A pack with missing requirements still loads")
	check(Registry.get_class_for_script(PACK_DIR + "/ui/bricks/actuators/3d/ping_actuator.gd") == "lbtest:PingActuator", "get_class_for_script() returns the prefixed id")
	check(Registry.get_script_path("lbtest:OldPing") == str(info.get("script_path", "")), "Pack aliases are prefixed and resolve")
	check(Registry.get_script_path("OldPing").is_empty(), "Pack aliases never claim an unprefixed id")

	# A pack brick named like a core brick never replaces it.
	var core_message := Registry.get_script_path("MessageActuator")
	check(core_message.begins_with("res://addons/logic_bricks/"), "Core MessageActuator still comes from core")
	check(not Registry.get_script_path("lbtest:MessageActuator").is_empty(), "Pack MessageActuator registers under its prefix")

	# UI graphs only show pack actuators that opt in.
	var ui_classes: Array = []
	for b in Registry.get_bricks_by_type("actuator", "ui"):
		ui_classes.append(str(b.get("class", "")))
	check(ui_classes.has("lbtest:UiPingActuator"), "ui_allowed pack actuator shows in UI graphs")
	check(not ui_classes.has("lbtest:MessageActuator"), "Pack actuator without ui_allowed is hidden from UI graphs")

	# Duplicate pack id: the second pack is refused.
	check(Registry.get_script_path("lbtest:DupActuator").is_empty(), "Second pack with the same id is not loaded")
	check(Registry.get_registered_packs().size() >= 1, "Registered packs are listed")

	# --- Saving -----------------------------------------------------------
	var brick = load(str(info.get("script_path", ""))).new()
	var saved: Dictionary = brick.serialize()
	check(str(saved.get("type", "")) == "lbtest:PingActuator", "serialize() writes the prefixed id, got %s" % saved.get("type", ""))
	var pack_block: Dictionary = saved.get("pack", {})
	check(str(pack_block.get("id", "")) == "lbtest" and str(pack_block.get("url", "")) == "https://example.com/lbtest", "serialize() writes the pack block")
	var core_saved: Dictionary = load(core_message).new().serialize()
	check(not core_saved.has("pack") and str(core_saved.get("type", "")) == "MessageActuator", "Core bricks serialize unchanged")

	var manager := Manager.new()
	check(manager._instantiate_brick(saved) != null, "Manager instantiates a brick from a prefixed id")

	# --- Generated code: runtime present and missing ----------------------
	check(_run_generated(brick) == "pong", "Pack runtime helper runs when present")
	var ghost = load(Registry.get_script_path("lbtest:GhostActuator")).new()
	check(_run_generated(ghost) == "skipped", "Generated code still loads and skips the call when the runtime file is missing")

	# --- Disabled again -----------------------------------------------------
	Engine.set_meta(Registry.PACKS_META, [])
	Registry.ensure_scanned()
	check(Registry.get_script_path("lbtest:PingActuator").is_empty(), "Un-announcing a pack removes its bricks on the next scan")

	_check_missing_pack(manager, saved)
	_check_installed_packs_window()

	Engine.set_meta(Registry.PACKS_META, previous_meta)
	Registry.refresh()
	_cleanup()
	_remove_tree(ProjectSettings.globalize_path(SCRIPTS_DIR))

	if _failures.is_empty():
		print("Logic Bricks brick pack checks passed")
		quit(0)
	else:
		print("Logic Bricks brick pack checks FAILED (%d)" % _failures.size())
		for f in _failures:
			print("  - " + f)
		quit(1)


## Phase 2: the pack is gone (not announced). Placeholders keep the saved data,
## Apply Code skips the chain, Find Outdated Scripts lists the script.
func _check_missing_pack(manager, saved: Dictionary) -> void:
	# --- Placeholder keeps everything it was loaded with ------------------
	var graph_entry := {
		"id": "brick_node_7", "position": Vector2(10, 20), "brick_type": "actuator",
		"brick_class": "lbtest:PingActuator", "instance_name": "ping_door",
		"debug_enabled": true, "debug_message": "hi",
		"properties": {"speed": 3.5, "target": "Door", "nested": {"a": [1, 2]}},
		"pack": {"id": "lbtest", "name": "Test Pack", "url": "https://example.com/lbtest"},
	}
	var ph = MissingPackBrick.new()
	ph.setup_missing(graph_entry)
	check(ph.get_brick_name() == "Missing: Ping", "Placeholder title is \"Missing: Ping\", got %s" % ph.get_brick_name())
	check(ph.brick_type == ph.BrickType.ACTUATOR, "Placeholder keeps the brick type (ports)")
	check(ph.get_property_definitions().is_empty(), "Placeholder shows no editable settings")
	check(ph.get_properties() == graph_entry["properties"], "Placeholder keeps the saved properties untouched")
	var round_trip: Dictionary = ph.serialize()
	check(round_trip["type"] == "lbtest:PingActuator" and round_trip["instance_name"] == "ping_door" and round_trip["debug_enabled"] == true and round_trip["debug_message"] == "hi", "Placeholder writes back class, name and debug settings")
	check(round_trip["pack"] == graph_entry["pack"], "Placeholder writes back the pack block")
	var no_block = MissingPackBrick.new()
	no_block.setup_missing({"brick_type": "sensor", "brick_class": "lbtest:ButtonSensor"})
	check(no_block.pack_name() == "lbtest" and no_block.brick_type == no_block.BrickType.SENSOR, "Placeholder without a pack block falls back to the id")
	check(not ph.get_configuration_warnings().is_empty(), "Placeholder shows an in-brick warning")

	# --- Apply Code skips the chain, keeps the rest ------------------------
	var good_chain := {"name": "show_mesh", "sensors": [_brick_entry("AlwaysSensor")],
		"controllers": [_brick_entry("Controller")], "actuators": [_brick_entry("VisibilityActuator")]}
	var pack_chain := {"name": "ping_door_chain", "sensors": [_brick_entry("AlwaysSensor")],
		"controllers": [_brick_entry("Controller")], "actuators": [_brick_entry("VisibilityActuator"), saved]}
	var nested_chain := {"name": "nested", "sensors": [], "controller": _brick_entry("Controller"),
		"controller_inputs": [{"sensors": [{"type": "lbtest:ButtonSensor", "properties": {}}], "controller_inputs": [], "controller": _brick_entry("Controller")}],
		"actuators": [_brick_entry("VisibilityActuator")]}
	var node := Node3D.new()
	var code: String = manager._generate_code_for_chains(node, [good_chain, pack_chain, nested_chain])
	check(code.contains("# Missing pack: Test Pack (lbtest) | chain \"ping_door_chain\" skipped (Ping) | https://example.com/lbtest"), "Skipped chain leaves a comment", code.substr(0, 600))
	check(code.contains("chain \"nested\" skipped (Button)"), "A missing brick nested under controller inputs also skips its chain")
	check(code.contains("func _logic_brick_show_mesh("), "Other chains are still generated")
	check(not code.contains("func _logic_brick_ping_door_chain(") and not code.contains("LBPacks"), "The skipped chain generates no code")
	var script := GDScript.new()
	script.source_code = "extends Node3D\nvar LogicBricksDebugger = null\n" + code.replace("LogicBricksDebugger.register_debug_node(self)", "pass")
	check(script.reload() == OK, "Script with a skipped chain compiles", script.source_code)
	node.free()

	# --- Find Outdated Scripts ----------------------------------------------
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCRIPTS_DIR))
	var current := Manager.addon_version()
	var path := SCRIPTS_DIR + "/door.gd"
	_write(path, "extends Node3D\n%s\n%s%s\n%s\n%s\n" % [Manager.CODE_START_MARKER, Manager.GENERATED_BY_PREFIX, current,
		Manager.missing_pack_comment({"pack_name": "Test Pack", "pack_id": "lbtest", "chain": "ping_door_chain", "bricks": ["Ping"], "url": "https://example.com/lbtest"}),
		Manager.CODE_END_MARKER])
	var missing := OutdatedScripts.missing_pack_scripts(SCRIPTS_DIR)
	check(missing.size() == 1 and missing[0]["path"] == path, "Find Outdated Scripts lists a script that uses a missing pack", missing)
	if missing.size() == 1:
		check(missing[0]["packs"][0]["name"] == "Test Pack" and missing[0]["packs"][0]["url"] == "https://example.com/lbtest", "...with the pack name and link")
		check(missing[0]["chains"] == ["ping_door_chain"], "...and the skipped chain")
	check(OutdatedScripts.outdated_scripts(current, SCRIPTS_DIR).is_empty(), "While the pack is missing, updating would not help, so it is not \"outdated\"")
	# The pack comes back: the script now needs Apply Code.
	Engine.set_meta(Registry.PACKS_META, [MANIFEST])
	Registry.ensure_scanned()
	var outdated := OutdatedScripts.outdated_scripts(current, SCRIPTS_DIR)
	check(outdated.size() == 1 and str(outdated[0].get("reason", "")) == "pack_enabled", "Once the pack is enabled again, the script is listed for updating", outdated)
	check(OutdatedScripts.missing_pack_scripts(SCRIPTS_DIR).is_empty(), "...and no longer as using a missing pack")
	Engine.set_meta(Registry.PACKS_META, [])
	Registry.ensure_scanned()


## Phase 3: the Installed Packs window's status lines and scene scan.
func _check_installed_packs_window() -> void:
	check(PacksHelper.pack_status({"plugin_enabled": true, "announced": true, "registered": true}) == ["✓ Enabled"], "Status: enabled")
	check(PacksHelper.pack_status({"plugin_enabled": false}) == ["Disabled"], "Status: disabled")
	check(PacksHelper.pack_status({"plugin_enabled": true, "announced": false})[0].begins_with("⚠ Enabled but not connected"), "Status: enabled but not announced")
	var old := PacksHelper.pack_status({"plugin_enabled": true, "announced": true, "api_mismatch": true, "api_version": 0, "requirement_problems": ['addon "x" (not installed)']})
	check(old.size() == 2 and old[0].begins_with("⚠ Written for pack API 0") and old[1] == '⚠ Needs addon "x" (not installed)', "Status: API mismatch and needs", old)
	check(PacksHelper.pack_status({"plugin_enabled": true, "announced": true, "duplicate_of": "res://addons/a"})[0].begins_with("⚠ Not loaded"), "Status: duplicate id")

	# Installed scan sees the requirements of a pack that is not enabled too.
	var found := {}
	for pack in Registry.scan_installed_packs():
		if str(pack.get("folder", "")) == PACK_DIR:
			found = pack
	check(found.get("requirement_problems", []).size() == 2 and found.get("tag", "") == "TP", "scan_installed_packs() includes tag and requirements", found)

	# Scene scan: packs used by bricks in the scene but not installed.
	var root := Node3D.new(); root.name = "Level"
	var a := Node3D.new(); a.name = "Hand"; root.add_child(a)
	a.set_meta("logic_bricks_graph", {"nodes": [
		{"brick_class": "vr_bricks:GrabActuator", "pack": {"id": "vr_bricks", "name": "VR Bricks", "url": "https://example.com/vr"}},
		{"brick_class": "lbtest:PingActuator"},
		{"brick_class": "AlwaysSensor"}]})
	var b := Node3D.new(); b.name = "Door"; root.add_child(b)
	b.set_meta("logic_bricks_graph", {"nodes": [{"brick_class": "vr_bricks:PokeSensor"}]})
	var missing := PacksHelper.missing_packs_under(root, {"lbtest": true})
	check(missing.size() == 1 and missing[0]["name"] == "VR Bricks" and missing[0]["url"] == "https://example.com/vr" and missing[0]["nodes"] == ["Hand", "Door"], "Scene scan lists uninstalled packs and the nodes using them", missing)
	root.free()


func _brick_entry(cls: String) -> Dictionary:
	return {"type": cls, "properties": load(Registry.get_script_path(cls)).new().get_properties()}


## Compiles the brick's member_vars + actuator_code into a script and runs it.
## The script's run() returns "pong" when the helper ran, "skipped" otherwise.
func _run_generated(brick) -> String:
	var generated: Dictionary = brick.generate_code(null, "chain_1")
	var lines: Array[String] = ["extends Node", "var result := \"skipped\""]
	for mv in generated.get("member_vars", []):
		lines.append(str(mv))
	lines.append("func run() -> String:")
	for line in str(generated.get("actuator_code", "")).split("\n"):
		lines.append("\t" + line)
	lines.append("\treturn result")
	var script := GDScript.new()
	script.source_code = "\n".join(lines)
	if script.reload() != OK:
		check(false, "Generated pack code compiles:\n" + script.source_code)
		return "compile error"
	var node := Node.new()
	node.set_script(script)
	root.add_child(node)
	var value := str(node.call("run"))
	node.free()
	return value


func _write_pack() -> void:
	_write(MANIFEST, "[pack]\nid=\"lbtest\"\nname=\"Test Pack\"\ntag=\"TP\"\nauthor=\"Tests\"\napi_version=%d\ndownload_url=\"https://example.com/lbtest\"\nbricks_dir=\"ui/bricks\"\n\n[requires]\naddons=[\"lb_no_such_addon\", \"logic_bricks\"]\nsettings={\"logic_bricks_test/never_set\": true, \"application/run/max_fps\": %d}\n" % [Registry.PACK_API_VERSION, int(ProjectSettings.get_setting("application/run/max_fps"))])
	_write(RUNTIME, "static func ping(node: Node) -> void:\n\tnode.set(\"result\", \"pong\")\n")
	_write(PACK_DIR + "/ui/bricks/actuators/3d/ping_actuator.gd", _brick_source("PingActuator", "\"aliases\": [\"OldPing\"],", RUNTIME))
	# Points at a runtime file that never exists (a pack installed without it).
	_write(PACK_DIR + "/ui/bricks/actuators/3d/ghost_actuator.gd", _brick_source("GhostActuator", "", MISSING_RUNTIME))
	_write(PACK_DIR + "/ui/bricks/actuators/common/message_actuator.gd", _brick_source("MessageActuator", "", ""))
	_write(PACK_DIR + "/ui/bricks/actuators/common/ui_ping_actuator.gd", _brick_source("UiPingActuator", "\"ui_allowed\": true,", ""))
	_write(DUP_MANIFEST, "[pack]\nid=\"lbtest\"\nname=\"Duplicate Pack\"\napi_version=%d\n" % Registry.PACK_API_VERSION)
	_write(DUP_DIR + "/bricks/actuators/common/dup_actuator.gd", _brick_source("DupActuator", "", ""))


func _brick_source(cls: String, extra_info: String, runtime_path: String) -> String:
	var gen := "\treturn {\"actuator_code\": \"pass\"}\n"
	if not runtime_path.is_empty():
		gen = "\tvar mv: Array[String] = []\n\tvar rt := _append_pack_runtime(mv, \"%s\", \"Ping\")\n\treturn {\"actuator_code\": \"if %%s:\\n\\t%%s.ping(self)\" %% [rt, rt], \"member_vars\": mv}\n" % runtime_path
	return "extends \"res://addons/logic_bricks/core/logic_brick.gd\"\n\n" \
		+ "func get_brick_info() -> Dictionary:\n" \
		+ "\treturn {\"class\": \"%s\", \"name\": \"%s\", \"type\": \"actuator\", \"category\": \"Testing\", %s}\n\n" % [cls, cls, extra_info] \
		+ "func _init() -> void:\n\tsuper._init()\n\tbrick_type = BrickType.ACTUATOR\n\tbrick_name = \"%s\"\n\n" % cls \
		+ "func generate_code(_node: Node, _chain_name: String) -> Dictionary:\n" + gen


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _cleanup() -> void:
	for dir_path in [PACK_DIR, DUP_DIR]:
		_remove_tree(ProjectSettings.globalize_path(dir_path))


func _remove_tree(abs_path: String) -> void:
	var dir := DirAccess.open(abs_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(abs_path.path_join(sub))
	for file in dir.get_files():
		DirAccess.remove_absolute(abs_path.path_join(file))
	DirAccess.remove_absolute(abs_path)
