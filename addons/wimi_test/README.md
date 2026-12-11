# wimi_test

A dependency-free headless test framework. It replaces GUT and the ad-hoc
`extends SceneTree` test scripts each game used to carry.

## Run

From the project root, in Git Bash (not PowerShell):

```
bash addons/wimi_test/run_tests.sh                       # import, compile check, every suite
bash addons/wimi_test/run_tests.sh --test=storage        # suites whose path contains "storage"
bash addons/wimi_test/run_tests.sh --test=storage::json  # …and methods containing "json"
WIMI_SKIP_IMPORT=1 WIMI_SKIP_COMPILE=1 bash addons/wimi_test/run_tests.sh --test=x
```

Environment:

| Variable | Meaning |
|---|---|
| `GODOT` | Path to the Godot executable. Defaults to the Steam 4.8 build if present, otherwise `godot`. |
| `WIMI_TEST_LOGS` | Log folder. Default `build/test-logs`. |
| `WIMI_TEST_TIMEOUT` | Seconds before a step is killed. |
| `WIMI_GODOT_ARGS` | Extra engine flags. Default `--xr-mode off`. |

Godot's own log goes to `<logs>/godot/` through `--log-file`, so test runs
never push the game's real logs out of `user://logs`.

Run the pieces directly:

```
godot --headless --path . --import
godot --headless --path . --script res://addons/wimi_test/compile_check.gd [-- --root=res://src --no-scenes --all-addons]
godot --headless --path . --script res://addons/wimi_test/run_tests.gd [-- --test=x --dir=res://more_tests --timeout=120]
```

## Write a suite

Name the file `*_test.gd` or `test_*.gd` and put it in `res://tests/` or
`res://addons/wimi_*/tests/`. Folders starting with `_` are skipped.

```gdscript
extends WimiTestCase

func before_each() -> void: ...     # optional, may await
func after_each() -> void: ...      # optional, may await

func test_jump_height() -> void:
    var player: Player = add_node(preload("res://player.tscn").instantiate())  # freed after the test
    await settle()                                   # physics + process frames
    check_near(player.position.y, 0.0, 0.01, "starts on the floor")
    check(await wait_until(func() -> bool: return player.is_on_floor(), 2.0), "lands")
```

Helpers:

- **Checks:** `check`, `check_eq`, `check_ne`, `check_near` (works for floats,
  vectors and colours), `check_has`, `fail`.
- **Timing:** `frames(n)`, `physics_frames(n)`, `settle()`, `wait_until(cond, s)`,
  `wait_signal(sig, s)`.
- **Scratch files:** `temp_dir()` returns a per-run folder under `user://`,
  deleted at the end of the run.

### When a test fails

A test fails if any of these happen:

- a check fails;
- a **SCRIPT ERROR** is logged while it runs (a `Logger` registered with
  `OS.add_logger` catches it);
- it runs past the time limit, 60 s by default. A script error inside a
  coroutine ends up here, because it never returns.

### Rules that come from experience

- Autoloads exist in `_initialize()` but not when a `--script` file is
  compiled. Don't `preload()` scenes whose scripts name autoloads; `load()`
  them inside the test instead.
- `await process_frame` resumes *before* that frame's `_process` calls. Await
  twice, or use `settle()`.
- After adding a `class_name`, import again (the runner does it by default).
- Headless, a game-time timer (`create_timer`) can run ahead of the wall
  clock. When the code under test measures real time (`Time.get_ticks_*`),
  wait on the clock instead:
  `await wait_until(func() -> bool: return Time.get_ticks_msec() >= until)`.
- Send input the way a player does, `Input.parse_input_event(e)` then
  `Input.flush_buffered_events()`: it reaches `_input`, the focused control
  and `_unhandled_input`, and updates the action states.
- A key event to send must come from the keyboard: Godot 4.8 gives keys
  device 16 (what `InputEventKey.new()` starts with), and the default `ui_*`
  key bindings listen to that device only. `WimiInputEvents.key()` builds a
  binding for any device (-1), which presses no `ui_accept` when sent. Set
  both `physical_keycode` and `keycode`, as a real key press has.
- A headless root is 64×64, stretched to the project's window size, so a sent
  mouse motion's `relative` arrives scaled (×20 for a 1280 px project). Set
  and read `screen_relative` for distances in screen pixels.

## Screenshots: WimiShot

```gdscript
extends SceneTree
func _initialize() -> void:
    var vp := WimiShot.make_viewport(root, Vector2i(960, 540))
    vp.add_child(load("res://props/crate.tscn").instantiate())
    # … add a Camera3D and a light …
    await WimiShot.save(vp, WimiShot.out_dir("user://shots").path_join("crate.png"))
    quit()
```

Run it windowed:

```
godot --path . --resolution 960x540 --script res://tools/_crate_shot.gd -- --out=build/shots
```

A headless run has nothing to draw, so `save()` returns `ERR_UNAVAILABLE`
there. A capture folder inside the project gets a `.gdignore`. Look at the
PNG: a clean log does not prove a shader compiled.
