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
WIMI_TEST_COPY=1 bash addons/wimi_test/run_tests.sh      # on a scratch copy of the project
WIMI_TEST_PARTS=3 bash addons/wimi_test/run_tests.sh     # the suites in 3 processes at once
```

Suites that are `extends SceneTree` scripts, one Godot process each, run
through `run_suites.sh` instead: see "One process per suite" at the end. A test
that needs several Godot processes at once (a host and a client) starts them with
`run_instances.sh`: see "Several instances at once".

Environment:

| Variable | Meaning |
|---|---|
| `GODOT` | Path to the Godot executable. Defaults to the Steam 4.8 build if present, otherwise `godot`. |
| `WIMI_TEST_LOGS` | Log folder. Default `build/test-logs`. |
| `WIMI_TEST_TIMEOUT` | Seconds before a step is killed (TERM, then KILL 10 s later). Default 900. |
| `WIMI_IMPORT_TIMEOUT` | Seconds for the import step. Default: `WIMI_TEST_TIMEOUT`. |
| `WIMI_GODOT_ARGS` | Extra engine flags. Default `--xr-mode off`. The project's own flags (below) come after them. |
| `WIMI_SKIP_IMPORT=1`, `WIMI_SKIP_COMPILE=1` | Skip the import or the compile check. |
| `WIMI_TEST_COPY=1` | Run every step on a copy of the project in `build/test-copy`, made afresh each run without `.git`, `.godot`, `build/` and `android/`, and always imported. The folder the editor has open is never touched. |
| `WIMI_TEST_ISOLATE_USER=0` | Use the real `user://` (see below). Default 1. |
| `WIMI_TEST_PARTS` | Godot processes that run the suites at once. Default 1. See "A long run in parts" below. |

Godot's own log goes to `<logs>/godot/` through `--log-file`, so test runs
never push the game's real logs out of `user://logs`.

**A throwaway `user://`.** Every step runs with `user://` in
`build/test-user`, emptied at the start of each run: `APPDATA`,
`LOCALAPPDATA` and the `XDG_*_HOME` folders point there, and child
processes inherit them. So an autoload that loads saves or settings at
startup (which runs in every `--script` step, before any test can turn it
off) never reads the player's real ones, and nothing a test writes reaches
them. If Godot made nothing there, the run fails: its `user://` went
somewhere else. macOS isn't covered (`user://` follows `$HOME` there): set
`WIMI_TEST_ISOLATE_USER=0`.

**A long run in parts.** `WIMI_TEST_PARTS=3` runs the import and the compile
check once, as always, then three Godot processes at once, each with a third
of the suites (the sorted list dealt round-robin, so the split is the same on
every run and suites next to each other land in different parts). Each part
has its own log (`tests_1.log`, ... and Godot's own in `godot/`; there is no
`tests.log`), its own `user://` in `build/test-user/part_<i>`, its own
`WIMI_TEST_TIMEOUT` and the same checks as the single step, and any failing
part fails the run. One total line in the usual format sums the parts (its
seconds are the parts' added up; each part's line has its own time). A part
that ended without its counts (killed, crashed) leaves the total out.

```
== tests (3 parts at once)
pass  tests_1 (172s) - RESULT: all checks passed
pass  tests_2 (181s) - RESULT: all checks passed
pass  tests_3 (166s) - RESULT: all checks passed
      1547 passed, 0 failed, 20011 checks (512.4 s)
```

Before turning it on, check the project's tests:

- **no fixed port** (an ENet test listens on a port of its own for each run,
  or retries on another);
- **no file outside `user://`** that another suite also writes or reads
  (`res://`, `build/`, a system temp path);
- **nothing left in `user://` for a later suite**: each part starts empty, and
  the suite before yours is a different one than in a single process;
- **no tight real-time limits**: the processes share the CPU.

`--part=<i>/<n>` is the runner's side of it, to run one part by hand (to
reproduce a part's failure: `run_tests.sh --part=2/3`, after the same
`--test`/`--dir` options). It can't be combined with `WIMI_TEST_PARTS`.

**A project's own engine flags.** Some flags only the command line sets, and
a game's tests may need them: `--fixed-fps 60` makes physics step exactly
once per frame and run as fast as it can, where a headless run would
otherwise step physics in real time. Name them in `project.godot` and every
step gets them, after `WIMI_GODOT_ARGS` (or its default), so the plain
`bash addons/wimi_test/run_tests.sh` runs the game's tests the way they need:

```
[wimi_test]

godot_args="--fixed-fps 60"
```

**A test that changes `Engine.physics_ticks_per_second`** gets the new rate only
from the next frame: on a busy PC a slow frame runs several steps at the old one
back to back, and a position checked two `physics_frame`s later is wrong now and
then. `await process_frame` after changing it (from MountainBall's
`tests/ball_collision.gd`). To prove a test survives a slow frame, force one just
before the change: `await process_frame`, `OS.delay_msec(120)`, `await physics_frame`.

A step fails on a non-zero exit, on any `SCRIPT ERROR` in its log (but those
its tests declared with `expect_script_error()`), or when it
outlives the timeout. Other settings a game always wants can go in a one-line
wrapper of its own, as Kana Breaker's `tools/run_tests.sh` does for
`WIMI_TEST_COPY`:

```
export WIMI_TEST_COPY="${WIMI_TEST_COPY:-1}"
exec bash addons/wimi_test/run_tests.sh "$@"
```

Running a suite directly (`godot --script res://addons/wimi_test/run_tests.gd`,
below) doesn't read `project.godot`'s flags: pass them yourself.

Run the pieces directly:

```
godot --headless --path . --import
godot --headless --path . --script res://addons/wimi_test/compile_check.gd [-- --root=res://src --no-scenes --all-addons]
godot --headless --path . --script res://addons/wimi_test/run_tests.gd [-- --test=x --dir=res://more_tests --timeout=120 --part=1/3]
```

## Write a suite

Name the file `*_test.gd` or `test_*.gd` and put it in `res://tests/` or
`res://addons/wimi_*/tests/`. Folders starting with `_` are skipped. A file
with a suite's name that extends neither `WimiTestCase` nor `WimiNodeTestCase` (an older
`extends SceneTree` test, say) is listed as skipped and never instantiated.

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
  vectors and colours; a vector tolerance checks each component), `check_has`,
  `check_gt`, `check_ge`, `check_lt`, `check_le`, `check_between`, `fail`.
  Ints and floats compare by value, a String and a StringName by their text.
  A failed check is reported with its label and the file and line of the
  check (`... at player_test.gd:42`).
- **Timing:** `frames(n)`, `physics_frames(n)`, `settle()`, `wait_until(cond, s)`,
  `wait_signal(sig, s)`.
- **Redraws:** `await who_draws(root, n)` names every control under `root` that draws
  again within `n` frames, for a HUD where nothing changes:
  `check_eq(await who_draws(hud), PackedStringArray())`. `WimiHudPaint` (wimi_ui) is
  the usual cure.
- **Scratch files:** `temp_dir()` returns a per-run folder under `user://`,
  deleted at the end of the run.
- **A longer time limit:** a suite whose tests need more than the runner's
  60 s sets `time_limit` (seconds) in `_init()`. The runner uses the longer
  of the two, so `--timeout` can still raise it.

### Node suites: WimiNodeTestCase

A suite whose tests live in the scene tree (`get_tree()`, `add_child()`,
`get_node("/root/<Autoload>")`, scene changes) extends `WimiNodeTestCase`
instead. It is a `Node` with the same helpers (checks, signal watching,
`expect_script_error`, `free_after`, waits), `before_all`/`after_all`,
`before_each`/`after_each` and `time_limit`. The runner adds each instance
under the tree's root, named after its file, before `before_each`, and frees
it, with every child it added, after `after_each`. `before_all` runs on an
instance of its own in the tree, and its children are freed after `after_all`.

```gdscript
extends WimiNodeTestCase

func test_menu_opens() -> void:
    var menu: Control = load("res://menu.tscn").instantiate()
    add_child(menu)                                  # freed with the suite
    await settle()
    check(get_node_or_null("/root/Settings") != null, "the autoload is there")
```

**A suite ported from an older runner** can keep one long `run()` instead of
`test_` methods: a `WimiNodeTestCase` that declares `run()` itself runs it as
its only test, named `run`, and its other methods (even ones named `test_…`)
are its own helpers. A game keeps what all its suites share (resets before
each test) in a base class that extends `WimiNodeTestCase`; that file has no
tests, so the runner skips it even when it is named `test_case.gd`.
MyKanjiCollection's `tests/test_case.gd` is one.

**Run one file by its path:** `--test=res://tests/tools/balance_report.gd`
runs that file even when its name isn't a suite's: a report or measurement
harness that the full run leaves out.

### When a test fails

A test fails if any of these happen:

- a check fails;
- a **SCRIPT ERROR** is logged while it runs (a `Logger` registered with
  `OS.add_logger` catches it);
- it runs past the time limit, 60 s by default (or its suite's
  `time_limit`). A script error inside a coroutine ends up here, because it
  never returns. The limit counts from the test's first `await`: a test that
  never awaits can't be stopped from inside Godot, only by `run_tests.sh`'s
  `WIMI_TEST_TIMEOUT`.

Before it quits, the runner stops every sound and waits 0.15 s: Godot reports a
sound its audio thread still holds as leaked at exit. So "ObjectDB instances were
leaked at exit" in a run is worth tracing (run with `--verbose` for what leaked).

### Rules that come from experience

- Autoloads exist in `_initialize()` but not when a `--script` file is
  compiled. Don't `preload()` scenes whose scripts name autoloads; `load()`
  them inside the test instead.
- `await process_frame` resumes *before* that frame's `_process` calls. Await
  twice, or use `settle()`.
- After adding a `class_name`, import again (the runner does it by default).
- A packed array read from a property is a copy: `wav.data.resize(n)` leaves the sound
  empty, and an empty sound is over at the audio thread's first step, on a quick PC
  after the test's last look and on a busy one before it. Fill an array, then assign it.
- Headless, a game-time timer (`create_timer`) can run ahead of the wall
  clock. When the code under test measures real time (`Time.get_ticks_*`),
  wait on the clock instead:
  `await wait_until(func() -> bool: return Time.get_ticks_msec() >= until)`.
- Send input the way a player does: `WimiTestInput` (`tap_key()`, `tap_pad()`, `stick()`,
  `click_on(item)`, `touch_on(item)`, `type_text()`, `mouse_move()`; `key()`, `pad_button()` to
  hold; `send(event)` for any other). It uses `Input.parse_input_event(e)` and
  `Input.flush_buffered_events()`: it reaches `_input`, the focused control
  and `_unhandled_input`, and updates the action states. What a test leaves held down is let
  go of after it.
- A key event to send must come from the keyboard: Godot 4.8 gives keys
  device 16 (what `InputEventKey.new()` starts with), and the default `ui_*`
  key bindings listen to that device only. `WimiInputEvents.key()` builds a
  binding for any device (-1), which presses no `ui_accept` when sent. Set
  both `physical_keycode` and `keycode`, as a real key press has.
- A headless root is 64×64, stretched to the project's window size, so a sent
  mouse motion's `relative` arrives scaled (×20 for a 1280 px project). Set
  and read `screen_relative` for distances in screen pixels.

### Set-up once, signals, expected errors

**`before_all()` / `after_all()`** run once, around a suite's tests, for
set-up too costly to build for each one (a generated terrain, a loaded
world). Each test still runs on a fresh instance, which starts from the
members as `before_all` left them: objects, arrays and dictionaries are the
same ones, shared (a test that appends to one changes it for the tests after
it); numbers and strings start again from `before_all`'s value. Nodes
`before_all` gives `add_node()` live until `after_all` has run. A failing
`before_all` (a check, a script error or its time limit) fails the suite as
`<file>::before_all` and its tests don't run; a failing `after_all` is
reported as `<file>::after_all`.

```gdscript
var terrain: Terrain

func before_all() -> void:
    terrain = Terrain.new(600.0, 4242)             # built once for the suite
```

**Signals.** `watch_signals(object)` records every signal `object` emits, with
its arguments, until the test ends. Then:

- `check_signal(object, "name")`, `check_no_signal(...)`,
  `check_signal_count(object, "name", times)`;
- `check_signal_args(object, "name", [args], index = -1)`: emission `index`
  (the last by default) carried `args`, item by item as `check_eq` compares;
- `signal_count(object, "name")` (-1 when not watched) and
  `signal_args(object, "name", index = -1)` (null when there is none) to work
  with them yourself.

**Expected errors.** A test that provokes a SCRIPT ERROR on purpose declares
it first with `expect_script_error("part of its text")`: the first logged
error containing that text is then not a failure, and the test fails if none
comes. `run_tests.sh` lets the step pass with that many SCRIPT ERRORs in its
log (the runner prints `expected script errors: N`), and no more.

**Freeing what isn't in the tree.** `free_after(object)` frees an object
after the test without adding it to the tree (`add_node` would, and run its
`_ready`): at once if it's outside the tree then, queued if it's in it.

**Coming from GUT.** A `GutTest` is a Node in the tree; a `WimiTestCase` is
not, so `get_tree()` is `tree`, `add_child_autofree(n)` is `add_node(n)` and
`autofree(x)` is `free_after(x)`. `assert_eq` → `check_eq`, `assert_true(x)` →
`check(x)`, `assert_false(x)` → `check(not x)`, `assert_almost_eq` →
`check_near` (GUT's vector tolerance checks each component, as a vector
tolerance does here), `assert_gt/gte/lt/lte/between` → `check_gt/ge/lt/le/between`,
`assert_string_contains` and `assert_has` → `check_has`, `assert_null(x)` →
`check(x == null)`, `assert_same(a, b)` → `check(is_same(a, b))`,
`assert_signal_emitted(o, "s")` → `check_signal(o, "s")` and so on,
`get_signal_parameters` → `signal_args`, `gut.p` → `print`. GUT's
`wait_physics_frames(n)` and `wait_process_frames(n)` resume on the
(n + 1)th frame: `physics_frames(n + 1)` and `frames(n + 1)` wait the same.
WimiTestCase keeps its own members and helpers under `_wimi_` names, so a
suite's own `_show` or `_distance` doesn't clash with them. GUT carries on
past a SCRIPT ERROR; here the test fails, so an error a GUT
suite logged unseen surfaces as a failure (or as an `expect_script_error`).
Three differences to know. GUT runs every test of a script on one instance;
WimiTestCase gives each test a fresh one, with `before_all`'s variables handed
over, so a member one test reassigns is not seen by the tests after it.
`check_ne` passes on values of different types (`1` and `"1"`), where GUT's
`assert_ne` failed. `expect_script_error` cannot cover an error raised after an
`await`: the coroutine dies there and the test times out.

### Engine flags for one suite: ENGINE_ARGS

Some engine flags only the command line sets, and one suite may need what the
others don't: a test of how the view moves at 120 Hz needs `--fixed-fps 120`
while the simulation's tests run at 90. A suite declares them, and the runner
runs it in a child Godot:

```gdscript
extends WimiTestCase              # or WimiNodeTestCase

const ENGINE_ARGS := ["--fixed-fps", "120"]

func test_view_moves_every_frame() -> void: ...
```

- The child gets the run's own flags first (`--xr-mode off`, the project's
  `godot_args`), then the suite's, so the suite's wins over the same flag.
- It is read from the suite or a base script of it; an array of strings, or
  one string split at spaces.
- Suites asking for the same flags share one child. Children run after the
  other suites, one at a time, so a run is never more than two Godots at once
  (two per part with `WIMI_TEST_PARTS`; a part keeps its child logs in
  `<logs>/godot/part_<i>/`).
- Everything works there as in the runner's process: `before_all` /
  `after_all`, `time_limit`, `expect_script_error`, `--test` filters.
- A child's lines are printed into the run's output and its tests, checks,
  failures and expected script errors count in the run's result. A SCRIPT
  ERROR in its log that no test declared fails the run, even one no test was
  running for. So does a child that quits early, and one still running when
  the step's time (`WIMI_TEST_TIMEOUT`) is nearly up: it is killed, never
  left behind.
- Each child also writes its own Godot log, `tests_<flags>.log`, next to the
  step's in `<logs>/godot/`.

The runner's options for this, set by the bash runners: `--engine-args=`,
`--step-timeout=`, `--log-dir=`; and for the child itself `--suite=<path>`
(run exactly this file), `--in-process` (ignore `ENGINE_ARGS`) and
`--results-file=`.

## Inside a running game: WimiSuiteRunner

A suite can also run in a game that is already running, with its autoloads,
its scene and its window: behind a `--selftest` argument, say. It is the same
loop `run_tests.gd` uses, on the tree it is given:

```gdscript
func _self_test() -> void:
    var runner := WimiSuiteRunner.new(get_tree())
    var result := await runner.run(load("res://tests/input_test.gd"))
    print(WimiSuiteRunner.summary(result))           # 11 passed, 0 failed, 78 checks
    get_tree().quit(0 if result["ok"] else 1)
```

- `run(script, method_filter = "")` returns `ok`, `passed`, `failed` (the names,
  `<file>::<test>`), `skipped`, `checks`, `expected_errors` and `tests`: one
  `{name, checks, failures, ms}` per test in order, plus one for a `before_all`
  or `after_all` that failed. A script that isn't a suite, or has no test to
  run, isn't `ok`.
- It prints each test's line as the runner does; `print_lines = false` leaves
  the printing to the game, from `tests`.
- `timeout` is the limit of each test (60 s); a suite's longer `time_limit`
  wins.
- Fresh instances, the hooks, the clean-up after each test, `temp_dir()`
  (deleted when `run` ends, unless `keep_temp_dir`), `expect_script_error` and
  the failure on a SCRIPT ERROR or a hang are the runner's. In a game the
  SCRIPT ERROR may come from any script of the process while a test runs.
- Not there: `ENGINE_ARGS` (the suite runs with the game's flags), the bash
  runner's kill of a test that never gives control back, its scan of the log
  for errors outside the tests, and its throwaway `user://`: the game's own
  saves are in reach, so keep the self-test off them.
- As in the runner, a test that makes no checks passes; its line says
  `0 checks`.

The game keeps running while a suite does: stop what would answer the test's
input, or have the suite's `before_each` set the state it needs. ParrySlop's
`--selftest` is one.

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

An animation is checked with a contact sheet, several moments of it in one
picture:

```gdscript
    card.play()                       # start what is to be seen, then:
    await WimiShot.save_sheet(root, "build/shots/hit.png", 6, 0.08)
```

| | |
|---|---|
| `save_sheet(viewport, path, count = 6, every = 0.08, from = 0, crop = Rect2i(), columns = 3, cell_width = 640)` | `count` frames, `every` seconds of game time apart, the first one `from` seconds from now, saved as one PNG; `crop`: only that part of the view |
| `capture(viewport, count, every, from, crop)` | those frames, as an `Array[Image]` |
| `grid(images, columns, cell_width)` | images of one size in one picture, left to right, then down |
| `save_image(image, path)` | a PNG, its folder made and kept out of the import |

Run it with `--fixed-fps 60`, so that a slow frame doesn't skip part of the
animation, and with a timeout: game time stands still while `time_scale` is 0,
and the capture waits for it. Headless, `save_sheet()` returns
`ERR_UNAVAILABLE` and `capture()` an empty array; `grid()` and `save_image()`
work there too.

## One process per suite: run_suites.sh

A game whose tests are `extends SceneTree` scripts, each its own main loop
(`godot --script res://tests/<name>.gd`), runs them with `run_suites.sh`:
each suite in a Godot process of its own, the way UnsTRUCK always ran its
360-odd suites (its `tools/run_tests.sh` is now a wrapper round this one).

```
bash addons/wimi_test/run_suites.sh                     # everything
bash addons/wimi_test/run_suites.sh brakes_test wimi_ui # these suites (a module by its name)
```

It runs an import pass, the compile check (a failed one stops the run), the
suites of every installed module (`addons/wimi_<name>/tests`, one process per
module through `run_tests.gd`, named after the module), then every
`tests/*_test.gd` not starting with `_` (set `WIMI_SUITE_GLOB=tests/test_*.gd`
for a game that names them the other way). Explicit suite names ignore the
glob; module suites run with either naming convention. A suite passes when it exits 0 and
its log holds no `SCRIPT ERROR` (but those a WimiTestCase suite declared):
a runtime error skips the rest of the function it happens in, yet the suite
may still end "all checks passed". Each suite's output is in
`build/test-logs/<suite>.log`, Godot's own log in `build/test-logs/godot/`.

```
pass  wimi_ui (41s)
pass  brakes_test (12s)
FAIL  ramp_test (30s) - RESULT: 1 check(s) FAILED
      SCRIPT ERROR: Invalid access to property 'speed' on a base object of type 'Nil'. at: _climb (res://tests/ramp_test.gd:88)
  [FAIL] the truck climbs the ramp
known slope_test (20s) - RESULT: 2 check(s) FAILED

known failures (not counted): slope_test
script errors (each fails its suite):
  ramp_test - SCRIPT ERROR: Invalid access to property 'speed' on a base object of type 'Nil'. at: _climb (res://tests/ramp_test.gd:88)
FAILED: ramp_test
```

Besides `GODOT`, `WIMI_TEST_LOGS`, `WIMI_TEST_TIMEOUT` (per suite here),
`WIMI_SKIP_IMPORT` and `WIMI_SKIP_COMPILE`, as for `run_tests.sh`:

| Variable | Meaning |
|---|---|
| `WIMI_COMPILE_ARGS` | The compile check's options, such as `--skip=res://tests`. |
| `WIMI_SUITE_GLOB` | Suite filename glob in `tests/`. Default `tests/*_test.gd`; e.g. `tests/test_*.gd`. Explicit suite names ignore it; module discovery is unchanged. |
| `WIMI_SUITE_FLAGS` | Engine flags a suite asks for in its own text: lines of `<text> => <flags>`. A suite whose file holds `<text>` anywhere (its header comment, say) gets `<flags>` before its `--script`. Default `--fixed-fps 60 => --fixed-fps 60`, so a suite whose header says "run with --fixed-fps 60" gets it. Empty: none. |
| `WIMI_SUITE_VARIANTS` | Suites run more than once: lines of `<suite> <variant> [args...]`. The suite runs once per line, as `<suite>-<variant>`, with the args after its script (`-- --model x` reaches it in `OS.get_cmdline_user_args()`). |
| `WIMI_KNOWN_FAILING` | Suites (every variant) that are run and shown as `known`, but don't fail the run: they failed before the current work began. |
| `WIMI_TEST_ISOLATE_USER=0` | The suites in `tests/` use the real `user://`, for a game that keeps a test's run off the player's files itself. Module suites never do. |
| `WIMI_GODOT_ARGS` | Engine flags for every run; none by default here. `project.godot`'s `[wimi_test] godot_args` come after them. |

These settings stay out of the environment of the Godot processes it starts.
One is passed on, by every bash runner here: `WIMI_NET_BIND`, `127.0.0.1` unless you set
it, so a game hosting through `wimi_net` (1.14) listens on this PC only and Windows
asks nobody about its firewall. `"*"` lets another PC in.

- **user://**: each module runs with `user://` in `build/test-user/<module>`,
  and each other suite in `build/test-user/<suite>`, emptied first (as for
  `run_tests.sh`; processes a suite starts inherit it). A run that exits 0
  having made nothing there fails: its `user://` went somewhere else.
- **Exit 127 is run once more.** 127 is "command not found": the engine not
  starting, never a suite failing. It happened to two suites in one long run
  on Windows, not again on its own. The retry is said in the output, the
  log's first line and the summary.
- **A stuck suite** is stopped at `WIMI_TEST_TIMEOUT` (TERM, then KILL 10 s
  later) and fails with `exit 124` (or 137).

A game keeps its own part in a short wrapper, as UnsTRUCK's
`tools/run_tests.sh` does:

```
cd "$(dirname "$0")/.."
export WIMI_TEST_TIMEOUT="${TEST_TIMEOUT:-900}"
export WIMI_COMPILE_ARGS="--skip=res://tests"
export WIMI_SUITE_FLAGS="--fixed-fps => --fixed-fps 60"
export WIMI_SUITE_VARIANTS="vehicle_smoke_test hauler_4x2
vehicle_smoke_test starter -- --rig new"
export WIMI_TEST_ISOLATE_USER=0
exec bash addons/wimi_test/run_suites.sh "$@"
```

## Several instances at once: run_instances.sh

A test that needs more than one Godot process (a host and a client over ENet
or Steam, a server and its bots) starts them with `run_instances.sh`: N
instances of the project at once, each with a name, its own arguments and its
own log, and one verdict.

```
bash addons/wimi_test/run_instances.sh --delay=1 --timeout=240 \
    --show='autotest|^\[net\]' \
    "host=-- --autotest=host --profile=autotest_host" \
    "client=-- --autotest=client --profile=autotest_client"
```

One argument per instance: `<name>=<arguments>`, the arguments split on
spaces (so none holds a space). They follow `--headless --path . --log-file
<godot log>`, so a game's own arguments go after `--` as above. The
instance's name is its log: `build/test-logs/<name>.log` (what it printed) and
`build/test-logs/godot/<name>.log` (Godot's own, through `--log-file`, so a run
never pushes the developer's logs out of `user://logs`). Each instance has a
throwaway `user://` in `build/test-user/<name>` (a game's own `--profile` stays
its business: pass it like any argument).

```
pass  host (14s)
FAIL  client (240s) - exit 124, stopped at the timeout
      SCRIPT ERROR: Invalid access to property 'id' on a base object of type 'Nil'. at: _join (res://scripts/net.gd:41)
      | [net] connecting to 127.0.0.1:24711
FAILED: client
```

The run fails (exit 1) when any instance exits non-zero, is stopped by the
timeout (TERM, then KILL 10 s later, one timeout counted from the first
start, exit 124 or 137), or logs a `SCRIPT ERROR` while exiting 0, which a
runtime error does. It is exit 0 when every instance passed and exit 2 on a bad
call (no instance, a name used twice, an unknown option, no Godot).

| Option | Environment | Meaning |
|---|---|---|
| `--timeout=<s>` | `WIMI_TEST_TIMEOUT` | Seconds for the whole run. Default 300. |
| `--delay=<s>` | `WIMI_INSTANCES_DELAY` | Seconds between one start and the next (a server that must be listening first). Default 0. |
| `--logs=<dir>` | `WIMI_TEST_LOGS` | Log folder. Default `build/test-logs`. |
| `--tag=<text>` | | A prefix for the run's names (`<text>-<name>`): the same instances run twice keep both logs. |
| `--show=<regex>` | | Lines of each log matching this extended regex are shown under its instance. |
| `--windowed` | | Without `--headless`. |
| | `GODOT` | The Godot executable (as for the other runners). |
| | `WIMI_GODOT_ARGS` | Engine flags for every instance, then project.godot's `[wimi_test] godot_args`. |
| | `WIMI_TEST_ISOLATE_USER=0` | The instances use the real `user://` (default 1). |

These settings stay out of the instances' environment. Run it from Git Bash,
from the project root, on a copy the editor doesn't have open. The instances
don't import the project: run `godot --headless --import` first when a
`class_name` is new (`run_suites.sh` does it as its first step).
