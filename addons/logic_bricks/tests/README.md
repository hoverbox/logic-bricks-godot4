# Logic Bricks tests

Run the whole release check before giving a new version to students:

```
godot --headless --path <your project> --script res://addons/logic_bricks/tests/run_release_check.gd
```

It prints a summary and ends with `RESULT: OK, nothing new failed` or
`RESULT: NEW FAILURES` (exit code 1). The summary is also saved to
`user://logic_bricks_tests/release_check.txt`, next to each run's results and
log. On Windows, `user://` is
`%APPDATA%\Godot\app_userdata\<project name>\`. A full run takes about
10 to 25 minutes, depending on the machine.

Options, after `--`:

| Option | Meaning |
| --- | --- |
| `jobs=4` | How many tests run at the same time (default: half the CPU cores). Fewer is slower but steadier for the timing tests. |
| `only=behaviour` | Run only some parts: `behaviour`, `sweep`, `unit`, `packs` (comma-separated). |
| `update_known=1` | Save the current failures as the accepted list. Only after reading them, and only on a full run: parts skipped with `only=` are saved as empty. |

## What runs

- **Behaviour** (`behaviour/suites/bt_*.gd`): each brick doing its job in a
  running scene: things move, hide, spawn, fire once, and so on. About 860
  checks. `bt_targets.gd` covers the shared node lookup (two copies of one
  scene must each use their own child).
- **Sweep** (`behaviour/lb_sweep.gd`): every setting of every brick, on every
  kind of node it can sit on, is generated, compiled and run for a few frames.
  About 3,000 variants. The `dup` runs put each brick in a chain twice, which
  catches name clashes in generated code.
- **Unit** (`test_*.gd`): core systems such as two-way script sync, the ZIP
  updater, racing, world state and finding outdated scripts.

- **Packs** (`<pack>/tests/test_*.gd`): tests shipped by brick packs that
  are enabled in Project Settings > Plugins, reported under each pack's name.
  A pack keeps its accepted failures in its own `tests/known_failures.json`
  (`{"unit": ["test_x.gd | message"]}`); `update_known=1` never writes to it.
  See "Brick Packs" in the documentation for how to write one.

## Facing convention

Every brick that turns a mesh (Look At Input, Lock-On, Interact, Teleport's
Facing Node, Move To Mouse Click's Face On Arrival) uses the same rule: with
Forward Axis `-Z` (Godot's default), a mesh at rotation 0 faces north (-Z), and
rotation -90 degrees faces +X. Tests that check which way a mesh faces should
use `-node.global_basis.z` (or `LBLockOn.facing_direction()`), not `+Z`.

## Known failures

`known_failures.json` lists the failures the check accepts, so only new ones
are reported:

- Mouse, cursor and button-click behaviour tests need a real mouse and fail
  with `--headless`. Run without `--headless` (a window opens) to check them.
- Timing tests that sample only a few frames (Delay, Random 50%, degrees per
  frame, Object Flash 2D, Tween 2D loop) fail on some runs and not others.
  They are in the `flaky` list, which is ignored either way. Any other
  behaviour test that fails is run again on its own; if it passes then, it is
  reported as flaky, not failed.
- Sweep findings for bricks placed on node types they do not support (they
  show an in-brick warning), default settings that need a variable, and soft
  bodies with no physics space.
- Unit tests: none. Every `test_*.gd` file should pass.

When a known failure starts passing, the check says so. Remove it from the
list, or run once with `update_known=1` after reviewing the output.

## Running one suite

```
godot --headless --path . res://addons/logic_bricks/tests/behaviour/lb_bt_runner.tscn -- lb_suite=res://addons/logic_bricks/tests/behaviour/suites/bt_targets.gd lb_tag=mine [lb_only=t_Targets__rule]
godot --headless --path . --script res://addons/logic_bricks/tests/test_script_sync.gd
```

Behaviour results are written to `user://logic_bricks_tests/bt_results_<tag>.json`.
