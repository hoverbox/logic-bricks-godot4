extends SceneTree

## Release check: runs every Logic Bricks test and compares the results with
## the failures already known (known_failures.json). Run it before giving a new
## version to students:
##
##   godot --headless --path <project> --script res://addons/logic_bricks/tests/run_release_check.gd
##
## Options (after --):
##   jobs=4                  tests run in parallel (default: half the CPU cores)
##   only=behaviour,sweep,unit,packs
##   update_known=1          write the current failures as the known list
##                           (only after reviewing them!). The "flaky" list in
##                           known_failures.json is kept as it is.
##
## What it runs:
##   behaviour  tests/behaviour/suites/bt_*.gd: each brick doing its job in a
##              running scene (about 860 checks)
##   sweep      tests/behaviour/lb_sweep.gd: every setting of every brick on
##              every kind of node it can sit on, compiled and run (about 3,000
##              variants), plus the same with each brick used twice
##   unit       tests/test_*.gd: the core systems (sync, updater, racing...)
##   packs      <pack>/<tests_dir>/test_*.gd for each brick pack enabled in
##              Project Settings > Plugins, reported under the pack's name and
##              checked against the pack's own known_failures.json (its "unit"
##              list, written as "test_x.gd | message"). update_known never
##              writes to a pack's file.
##
## Exit code 0: nothing new failed. 1: something new failed. The tests' own
## output scrolls past first; the summary is printed last, between ===== lines,
## and saved to user://logic_bricks_tests/release_check.txt next to each run's
## results and log.
##
## A behaviour test that fails and is not known is run again on its own once;
## if it passes then, it is reported as flaky (timing under load), not failed.

const OUT := "user://logic_bricks_tests"
const TESTS := "res://addons/logic_bricks/tests"
const KNOWN_PATH := TESTS + "/known_failures.json"
const BEHAVIOUR_RUNNER := TESTS + "/behaviour/lb_bt_runner.tscn"
const SWEEP_SCENE := TESTS + "/behaviour/lb_sweep.tscn"
const SWEEP_DOMAINS := ["3d,common", "2d", "ui"]
const TAG := "rc"

var jobs_limit := maxi(1, OS.get_processor_count() / 2)
var only: PackedStringArray = ["behaviour", "sweep", "unit", "packs"]
var update_known := false
var headless := false


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"jobs": jobs_limit = maxi(1, int(kv[1]))
			"only": only = kv[1].split(",")
			"update_known": update_known = kv[1] == "1"
	headless = DisplayServer.get_name() == "headless"
	DirAccess.make_dir_recursive_absolute(OUT)
	var started := Time.get_ticks_msec()

	var jobs: Array = []
	if only.has("behaviour"):
		for file in DirAccess.get_files_at(TESTS + "/behaviour/suites"):
			if file.ends_with(".gd"):
				var suite := file.get_basename()
				jobs.append(_job("behaviour", suite, [BEHAVIOUR_RUNNER, "--", "lb_suite=%s/behaviour/suites/%s" % [TESTS, file], "lb_tag=%s_%s" % [TAG, suite]]))
	if only.has("sweep"):
		for domain in SWEEP_DOMAINS:
			var t: String = domain.replace(",", "")
			jobs.append(_job("sweep", "sw" + t, [SWEEP_SCENE, "--", "lb_domains=" + domain, "lb_tag=%s_sw%s" % [TAG, t]]))
			jobs.append(_job("sweep", "dup" + t, [SWEEP_SCENE, "--", "lb_domains=" + domain, "lb_tag=%s_dup%s" % [TAG, t], "lb_dup=1"]))
	if only.has("unit"):
		for file in DirAccess.get_files_at(TESTS):
			if file.ends_with(".gd") and file != "run_release_check.gd":
				jobs.append(_job("unit", file, ["--script", TESTS + "/" + file]))

	var packs: Array = []
	if only.has("packs"):
		packs = _enabled_packs()
		for pack in packs:
			var tests_root := str(pack["tests_root"])
			if not DirAccess.dir_exists_absolute(tests_root):
				continue
			for file in DirAccess.get_files_at(tests_root):
				if file.begins_with("test_") and file.ends_with(".gd"):
					var job := _job("pack", "%s_%s" % [pack["id"], file.get_basename()], ["--script", tests_root.path_join(file)])
					job["pack_id"] = str(pack["id"])
					job["file"] = file
					jobs.append(job)

	print("Logic Bricks release check: %d test runs, %d at a time" % [jobs.size(), jobs_limit])
	await _run_jobs(jobs)

	var failures := {"behaviour": [], "sweep": [], "unit": []}
	var pack_failures := {}  # pack id -> ["test_x.gd | message"]
	var crashed: Array = []
	var counts := {"behaviour": 0, "sweep": 0}
	for job in jobs:
		match job["kind"]:
			"behaviour": _collect_behaviour(job, failures, crashed, counts)
			"sweep": _collect_sweep(job, failures, crashed, counts)
			"unit": _collect_unit(job, failures, crashed)
			"pack": _collect_pack(job, pack_failures)

	var known := _load_known()
	# "flaky": timing-sensitive checks that fail on some runs and not others.
	# Ignored either way: never reported as new, never as fixed.
	var flaky_known: Array = known.get("flaky", [])
	var new_failures := {}
	var fixed := {}
	for kind in failures:
		var current: Array = failures[kind]
		var known_list: Array = known.get(kind, [])
		new_failures[kind] = current.filter(func(f): return not known_list.has(f) and not flaky_known.has(f))
		if only.has(kind):
			fixed[kind] = known_list.filter(func(f): return not current.has(f))

	# Re-run unknown behaviour failures alone, once.
	var flaky: Array = []
	if not new_failures["behaviour"].is_empty():
		var retry_tests := {}
		for f in new_failures["behaviour"]:
			retry_tests[str(f).get_slice(" | ", 0)] = true
		var retry_jobs: Array = []
		for test in retry_tests:
			var suite := _suite_of(test)
			if suite.is_empty():
				continue
			retry_jobs.append(_job("behaviour", suite, [BEHAVIOUR_RUNNER, "--", "lb_suite=%s/behaviour/suites/%s.gd" % [TESTS, suite], "lb_tag=%s_retry_%s" % [TAG, test], "lb_only=" + test], test))
		await _run_jobs(retry_jobs)
		var retry_failures := {"behaviour": [], "sweep": [], "unit": []}
		for job in retry_jobs:
			_collect_behaviour(job, retry_failures, [], {"behaviour": 0})
		var still: Array = []
		for f in new_failures["behaviour"]:
			if retry_failures["behaviour"].has(f):
				still.append(f)
			else:
				flaky.append(f)
		new_failures["behaviour"] = still

	var lines := PackedStringArray()
	lines.append("Logic Bricks %s release check (%s), %d s" % [_addon_version(), Time.get_datetime_string_from_system(), (Time.get_ticks_msec() - started) / 1000])
	lines.append("Behaviour checks: %d   Sweep findings: %d   Unit test files: %d   Pack test files: %d" % [counts["behaviour"], counts["sweep"], jobs.filter(func(j): return j["kind"] == "unit").size(), jobs.filter(func(j): return j["kind"] == "pack").size()])
	var any_new := not crashed.is_empty()
	var pack_lines := _pack_report(packs, pack_failures, jobs)
	if not pack_lines["new"].is_empty():
		any_new = true
	for kind in ["behaviour", "sweep", "unit"]:
		if new_failures.get(kind, []).is_empty():
			continue
		any_new = true
		lines.append("")
		lines.append("NEW %s failures (%d):" % [kind, new_failures[kind].size()])
		for f in new_failures[kind]:
			lines.append("  " + str(f))
	if not crashed.is_empty():
		lines.append("")
		lines.append("Runs that produced no results (crashed or timed out; see their logs in %s):" % ProjectSettings.globalize_path(OUT))
		for c in crashed:
			lines.append("  " + str(c))
	lines.append_array(pack_lines["lines"])
	if not flaky.is_empty():
		lines.append("")
		lines.append("Flaky (failed in the full run, passed when run alone; usually timing under load):")
		for f in flaky:
			lines.append("  " + str(f))
	var any_fixed := false
	for kind in fixed:
		if not fixed[kind].is_empty():
			if not any_fixed:
				lines.append("")
				lines.append("Known failures that now pass (remove them from known_failures.json, or run with update_known=1):")
				any_fixed = true
			for f in fixed[kind]:
				lines.append("  %s: %s" % [kind, f])
	lines.append("")
	lines.append("RESULT: " + ("NEW FAILURES" if any_new else "OK, nothing new failed"))
	var report := "\n".join(lines)
	# The tests' own output scrolls past above (their logs are also saved), so
	# mark where the summary starts.
	print("\n" + "=".repeat(72) + "\n" + report + "\n" + "=".repeat(72))
	var f := FileAccess.open(OUT + "/release_check.txt", FileAccess.WRITE)
	if f:
		f.store_string(report + "\n")
		f.close()

	if update_known:
		var data := {"_note": known.get("_note", ""), "flaky": flaky_known,
			"behaviour": failures["behaviour"].filter(func(f): return not flaky_known.has(f)),
			"sweep": failures["sweep"], "unit": failures["unit"]}
		var kf := FileAccess.open(KNOWN_PATH, FileAccess.WRITE)
		kf.store_string(JSON.stringify(data, "\t") + "\n")
		kf.close()
		print("Wrote the current failures to " + KNOWN_PATH)
	quit(1 if any_new else 0)


func _job(kind: String, name: String, args: Array, only_test: String = "") -> Dictionary:
	var log_path := "%s/%s_%s%s.log" % [OUT, kind, name, ("_" + only_test) if not only_test.is_empty() else ""]
	var tag := ""
	for a in args:
		if str(a).begins_with("lb_tag="):
			tag = str(a).trim_prefix("lb_tag=")
	return {"kind": kind, "name": name, "args": args, "log": log_path, "tag": tag, "exit": -1}


func _run_jobs(jobs: Array) -> void:
	var queue := jobs.duplicate()
	var running: Array = []
	for job in jobs:
		# Stale results from an earlier run must not be read as this run's.
		for stale in ["bt_results_%s.json", "results_%s.json"]:
			var path: String = OUT + "/" + (stale % job["tag"])
			if not str(job["tag"]).is_empty() and FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	while not queue.is_empty() or not running.is_empty():
		while running.size() < jobs_limit and not queue.is_empty():
			var job: Dictionary = queue.pop_front()
			var args: Array = []
			if headless:
				args.append("--headless")
			args.append_array(["--log-file", ProjectSettings.globalize_path(job["log"]), "--path", ProjectSettings.globalize_path("res://")])
			args.append_array(job["args"])
			job["pid"] = OS.create_process(OS.get_executable_path(), PackedStringArray(args))
			running.append(job)
		for job in running.duplicate():
			if not OS.is_process_running(job["pid"]):
				job["exit"] = OS.get_process_exit_code(job["pid"])
				running.erase(job)
				print("  done: %s %s" % [job["kind"], job["name"]])
		await create_timer(0.25).timeout


func _collect_behaviour(job: Dictionary, failures: Dictionary, crashed: Array, counts: Dictionary) -> void:
	var path := "%s/bt_results_%s.json" % [OUT, job["tag"]]
	var results = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not (results is Array):
		crashed.append("behaviour %s (log: %s)" % [job["name"], job["log"]])
		return
	counts["behaviour"] += results.size()
	for r in results:
		if not bool(r.get("ok", false)):
			var key := "%s | %s" % [r.get("test", ""), r.get("label", "")]
			if not failures["behaviour"].has(key):
				failures["behaviour"].append(key)


func _collect_sweep(job: Dictionary, failures: Dictionary, crashed: Array, counts: Dictionary) -> void:
	var path := "%s/results_%s.json" % [OUT, job["tag"]]
	var results = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not (results is Array):
		crashed.append("sweep %s (log: %s)" % [job["name"], job["log"]])
		return
	counts["sweep"] += results.size()
	for r in results:
		var messages = r.get("msg", [])
		var first := str(messages[0]) if messages is Array and not messages.is_empty() else str(messages)
		var key := "%s | %s | %s | %s | %s" % [job["name"], r.get("cls", ""), r.get("host", ""), r.get("stage", ""), _normalize(first)]
		if not failures["sweep"].has(key):
			failures["sweep"].append(key)


func _collect_unit(job: Dictionary, failures: Dictionary, crashed: Array) -> void:
	var log_text := FileAccess.get_file_as_string(job["log"])
	var found := false
	for line in log_text.split("\n"):
		var stripped := line.strip_edges()
		if stripped.begins_with("FAIL") or stripped.begins_with("PROBE_FAILURES") and not stripped.ends_with(" 0"):
			var key := "%s | %s" % [job["name"], _normalize(stripped.trim_prefix("FAIL").strip_edges())]
			if not failures["unit"].has(key):
				failures["unit"].append(key)
			found = true
	if int(job["exit"]) != 0 and not found:
		failures["unit"].append("%s | exit code %d (log: %s)" % [job["name"], int(job["exit"]), job["log"]])


## Brick packs enabled in Project Settings > Plugins (plugins don't run in a
## --script process, so "enabled" means listed there), each a manifest
## dictionary from BrickRegistry.read_pack_manifest().
func _enabled_packs() -> Array:
	var registry = load("res://addons/logic_bricks/core/brick_registry.gd")
	var enabled: PackedStringArray = ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray())
	var result: Array = []
	for folder in DirAccess.get_directories_at("res://addons"):
		var manifest := "res://addons".path_join(folder).path_join("logic_bricks_pack.cfg")
		if not FileAccess.file_exists(manifest):
			continue
		if not enabled.has("res://addons/%s/plugin.cfg" % folder):
			continue
		var pack: Dictionary = registry.read_pack_manifest(manifest)
		if not pack.is_empty():
			result.append(pack)
	return result


func _collect_pack(job: Dictionary, pack_failures: Dictionary) -> void:
	var found := {"unit": []}
	_collect_unit(job, found, [])
	var list: Array = pack_failures.get(job["pack_id"], [])
	for f in found["unit"]:
		# _collect_unit keys by job name; a pack's known list uses the file name.
		list.append(str(f).replace(str(job["name"]), str(job["file"])))
	pack_failures[job["pack_id"]] = list


## Report lines for the pack tests, one block per pack that has tests:
## {"lines": [...], "new": [new failure keys]}.
func _pack_report(packs: Array, pack_failures: Dictionary, jobs: Array) -> Dictionary:
	var lines := PackedStringArray()
	var all_new: Array = []
	for pack in packs:
		var id := str(pack["id"])
		var runs := jobs.filter(func(j): return j["kind"] == "pack" and j.get("pack_id", "") == id).size()
		if runs == 0:
			continue
		var known_path := str(pack["tests_root"]).path_join("known_failures.json")
		var known = JSON.parse_string(FileAccess.get_file_as_string(known_path)) if FileAccess.file_exists(known_path) else {}
		var known_list: Array = known.get("unit", []) if known is Dictionary else []
		var current: Array = pack_failures.get(id, [])
		var new_list := current.filter(func(f): return not known_list.has(f))
		var fixed_list := known_list.filter(func(f): return not current.has(f))
		lines.append("")
		lines.append("Pack %s (%s): %d test file(s), %s" % [pack["name"], id, runs, "NEW FAILURES" if not new_list.is_empty() else "nothing new failed"])
		for f in new_list:
			lines.append("  NEW: " + str(f))
			all_new.append("%s | %s" % [id, f])
		for f in fixed_list:
			lines.append("  now passes (remove from %s): %s" % [known_path, f])
	return {"lines": lines, "new": all_new}


## Makes a failure message comparable between runs: drops object ids, line
## numbers and generated script ids, which change every run.
func _normalize(text: String) -> String:
	var out := text
	for pattern in ["#-?\\d+", "gdscript://-?\\d+\\.gd", "\\bL\\d+:", ":\\d+\\b", "\\(a=\\d+ b=\\d+\\)", "-?\\d+\\.\\d{3,}"]:
		var rx := RegEx.create_from_string(pattern)
		out = rx.sub(out, "#", true)
	return out.substr(0, 200)


func _suite_of(test: String) -> String:
	for file in DirAccess.get_files_at(TESTS + "/behaviour/suites"):
		if file.ends_with(".gd") and FileAccess.get_file_as_string(TESTS + "/behaviour/suites/" + file).contains("func %s(" % test):
			return file.get_basename()
	return ""


func _load_known() -> Dictionary:
	if not FileAccess.file_exists(KNOWN_PATH):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(KNOWN_PATH))
	return data if data is Dictionary else {}


func _addon_version() -> String:
	var cfg := ConfigFile.new()
	if cfg.load("res://addons/logic_bricks/plugin.cfg") == OK:
		return str(cfg.get_value("plugin", "version", "?"))
	return "?"
