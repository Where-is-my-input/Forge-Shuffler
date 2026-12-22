#!/usr/bin/env bash
# Runs a Godot project's test suites one Godot process each: the way of a
# game whose tests are `extends SceneTree` scripts, each its own main loop
# (UnsTRUCK's tools/run_tests.sh, which is now a wrapper round this one).
#   1. an import pass (refreshes the class cache for new class_names),
#   2. addons/wimi_test/compile_check.gd (every script and scene loads),
#   3. the suites of every installed module (addons/wimi_<name>/tests,
#      WimiTestCase suites), one process per module, through run_tests.gd,
#   4. every tests/*_test.gd (or WIMI_SUITE_GLOB) but those starting with "_", each its own
#      process: godot --headless --path . --script res://tests/<name>.gd
# Each suite's output lands in <logs>/<suite>.log.
#
# From the project root:
#   bash addons/wimi_test/run_suites.sh                  # everything
#   bash addons/wimi_test/run_suites.sh a_test wimi_net  # these suites (a module by its name)
#
# A project whose suites are all WimiTestCase ones wants run_tests.sh
# instead: one process for them all, and a scratch-copy mode.
#
# Environment (GODOT, WIMI_TEST_LOGS, WIMI_TEST_TIMEOUT, WIMI_SKIP_IMPORT and
# WIMI_SKIP_COMPILE mean what they mean for run_tests.sh):
#   GODOT                 the Godot 4.8 executable (default: the Steam build
#                         if present, else `godot` on PATH)
#   WIMI_TEST_LOGS        log folder (default build/test-logs)
#   WIMI_TEST_TIMEOUT     seconds a suite may take before it is killed (TERM,
#                         then KILL 10 s later; default 900)
#   WIMI_SKIP_IMPORT=1    skip step 1;  WIMI_SKIP_COMPILE=1  skip step 2
#   WIMI_COMPILE_ARGS     the compile check's options (after its `--`), such
#                         as --skip=res://tests (default none)
#   WIMI_SUITE_GLOB       suite filename glob in tests/ (default tests/*_test.gd;
#                         e.g. tests/test_*.gd). Explicit suite names ignore it.
#   WIMI_SUITE_FLAGS      engine flags a suite asks for in its own text, as
#                         lines of "<text> => <flags>": a suite whose file
#                         holds <text> anywhere (its header comment, say)
#                         gets <flags> before its --script. Default
#                         "--fixed-fps 60 => --fixed-fps 60". Empty: none.
#   WIMI_SUITE_VARIANTS   suites run more than once, as lines of
#                         "<suite> <variant> [args...]": <suite> runs once per
#                         line, as <suite>-<variant>, with the args after its
#                         script (`-- --model x` reaches it as user args)
#   WIMI_KNOWN_FAILING    suites (by name, every variant) that are run and
#                         reported as "known", but don't fail the run: they
#                         failed before the current work began, for reasons
#                         tracked elsewhere
#   WIMI_TEST_ISOLATE_USER=0  the suites in tests/ use the real user:// (a
#                         game that keeps a test's run off the player's files
#                         itself); module suites never do (default 1)
#   WIMI_GODOT_ARGS       engine flags for every run (default none here), then
#                         project.godot's [wimi_test] godot_args, as for
#                         run_tests.sh
# These settings are this script's: no Godot it starts inherits them.
#
# user://: a module's suites don't know a game's own ways of keeping a test's
# run off the player's files, so each module runs with user:// - and every
# temp_dir() its suites make - in build/test-user/<module>, emptied first; so
# does every other suite, as build/test-user/<suite>, unless
# WIMI_TEST_ISOLATE_USER=0. Godot keeps user:// under APPDATA on Windows and
# XDG_DATA_HOME on Linux (the other folders hold caches): those point there,
# and the processes a suite starts inherit them. A run that exits 0 having
# made nothing there fails, its user:// having gone somewhere else. macOS
# isn't covered (user:// follows $HOME there).
#
# Godot's own log goes to <logs>/godot/<suite>.log through --log-file, never
# to the project's user://logs, which keeps only the last five: a run of the
# suites pushed out every one of the developer's own. A relative --log-file
# lands in the user folder, so it is given whole. The games a suite starts
# need one of their own from it.
#
# A suite passes when it exits 0 and its log holds no "SCRIPT ERROR" (but
# those a WimiTestCase suite declared with expect_script_error(), which
# run_tests.gd counts). Run Godot from bash (Git Bash on Windows), not
# PowerShell: there, a GDExtension's DLL failing to load pops a blocking
# dialog on the desktop.
#
# The output, one line per suite (then its first script error and failed
# checks when it fails), and the summary at the end:
#   pass  <suite> (<s>s)
#   known <suite> (<s>s) - <its RESULT line>
#   FAIL  <suite> (<s>s) - <its RESULT line, or exit <code>>
#   known failures (not counted): ...
#   retried once after exit 127 (the engine did not start): ...
#   script errors (each fails its suite): ...
#   FAILED: ...    or    all suites passed
#
# Exits non-zero if the compile check or any suite fails; a failed compile
# check stops the run before the suites.

set -u
# A game started from here listens on this PC only, so Windows asks nobody about
# its firewall (wimi_net reads this). "*" lets another PC in.
export WIMI_NET_BIND="${WIMI_NET_BIND:-127.0.0.1}"
if [ ! -f project.godot ]; then
	echo "run_suites.sh: run me from the project root (no project.godot here)" >&2
	exit 2
fi

STEAM_GODOT="/g/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
if [ -z "${GODOT:-}" ]; then
	if [ -x "$STEAM_GODOT" ]; then
		GODOT="$STEAM_GODOT"
	else
		GODOT="godot"
	fi
fi
LOGS="${WIMI_TEST_LOGS:-build/test-logs}"
TIMEOUT="${WIMI_TEST_TIMEOUT:-900}"
COMPILE_ARGS="${WIMI_COMPILE_ARGS:-}"
SUITE_GLOB="${WIMI_SUITE_GLOB:-tests/*_test.gd}"
if [ "${WIMI_SUITE_FLAGS+set}" = "set" ]; then
	FLAG_RULES="$WIMI_SUITE_FLAGS"
else
	FLAG_RULES="--fixed-fps 60 => --fixed-fps 60"
fi
VARIANTS="${WIMI_SUITE_VARIANTS:-}"
KNOWN_FAILING="${WIMI_KNOWN_FAILING:-}"
ISOLATE_USER="${WIMI_TEST_ISOLATE_USER:-1}"
SKIP_IMPORT="${WIMI_SKIP_IMPORT:-0}"
SKIP_COMPILE="${WIMI_SKIP_COMPILE:-0}"
GODOT_ARGS="${WIMI_GODOT_ARGS:-}"
export -n WIMI_TEST_LOGS WIMI_TEST_TIMEOUT WIMI_COMPILE_ARGS WIMI_SUITE_GLOB WIMI_SUITE_FLAGS WIMI_SUITE_VARIANTS \
	WIMI_KNOWN_FAILING WIMI_TEST_ISOLATE_USER WIMI_SKIP_IMPORT WIMI_SKIP_COMPILE WIMI_GODOT_ARGS

# project_setting <section> <key>: the value of key="..." under [section] in
# project.godot, without its quotes; empty when it isn't there.
project_setting() {
	tr -d '\r' < project.godot | awk -v section="[$1]" -v key="$2" '
		/^\[/ { inside = ($0 == section); next }
		inside && index($0, key "=") == 1 {
			value = substr($0, length(key) + 2)
			if (value ~ /^".*"$/) value = substr(value, 2, length(value) - 2)
			print value
			exit
		}'
}

# shellcheck disable=SC2206
EXTRA=($GODOT_ARGS $(project_setting wimi_test godot_args))
mkdir -p "$LOGS/godot"
# The log folder whole (J:/... on Windows), for Godot: see godot_run.
GODOT_LOGS=$(cd "$LOGS/godot" && (pwd -W 2> /dev/null || pwd))

# The installed modules that bring suites of their own.
MODULES=$(ls -d addons/wimi_*/tests 2> /dev/null | cut -d/ -f2)

if [ "$#" -gt 0 ]; then
	SUITES="$*"
else
	SUITES="$MODULES $(compgen -G "$SUITE_GLOB" | sort | sed 's#^.*/##; s/\.gd$//' | grep -v '^_')"
fi

# Runs the engine under `timeout` with its output in the log file $1 and the
# rest of the arguments for it, and gives back its exit code - once more if
# that is 127. Godot's own log goes to <logs>/godot/ (see the top).
#
# 127 is "command not found": never a suite failing (a Godot that ran exits 0
# or 1) but the engine not starting. It happened to two of UnsTRUCK's suites
# in one long run on Windows - 0 s in, nothing in their logs, and not again
# when the same two were run on their own, nor under 120 launches at once -
# so it is a passing failure to start the process, its cause not found. The
# retry is said in the output, the log's first line and the summary, so
# nothing is hidden by it.
#
# TERM is often not enough for Godot on Windows, so a KILL follows 10 s after
# the timeout (exit 137; 124 when TERM did it).
retried=""
godot_run() {
	local log="$1"
	shift
	mkdir -p "$LOGS/godot"
	set -- --log-file "$GODOT_LOGS/$(basename "$log")" ${EXTRA[@]+"${EXTRA[@]}"} "$@"
	timeout -k 10 "$TIMEOUT" "$GODOT" "$@" > "$log" 2>&1
	local code=$?
	if [ "$code" -eq 127 ]; then
		local what
		what=$(basename "$log" .log)
		echo "retry $what - exit 127, the engine did not start; running it once more"
		retried="$retried $what"
		# What the first attempt said (`timeout` names the reason it could not
		# run the command), kept in the log's first line: the retry's own
		# output replaces the file, and that line is the only clue to the cause.
		local first
		first=$(head -c 400 "$log" | tr '\r\n' '  ')
		sleep 2
		echo "[run_tests] the first attempt exited 127 (the engine did not start; it said: ${first:-nothing}); this is the retry" > "$log"
		timeout -k 10 "$TIMEOUT" "$GODOT" "$@" >> "$log" 2>&1
		code=$?
	fi
	return $code
}

if [ "$SKIP_IMPORT" != "1" ]; then
	echo "== import"
	# Errors from third-party addons during import are not ours: the exit
	# code isn't checked either (the compile check after it is).
	godot_run "$LOGS/_import.log" --headless --path . --import
fi

# compile_check.gd loads every script and scene (but third-party addons',
# which may need a GDExtension a headless run lacks), and fails on any that
# won't load or logs a script error as it loads.
if [ "$SKIP_COMPILE" != "1" ]; then
	echo "== compile check"
	# shellcheck disable=SC2086
	if ! godot_run "$LOGS/_compile_check.log" --headless --path . --script res://addons/wimi_test/compile_check.gd \
			${COMPILE_ARGS:+-- $COMPILE_ARGS} \
			|| ! grep -q "compile check: 0 broken" "$LOGS/_compile_check.log"; then
		grep -i "broken\|error" "$LOGS/_compile_check.log" | head -20
		echo "FAIL compile check"
		exit 1
	fi
fi

# own_user_run <folder> <log> <engine args...>: godot_run with user:// (and
# the caches) in build/test-user/<folder>, emptied first. WIMI_TEST_BASH is
# this bash, for a suite that runs bash itself (wimi_test's own
# run_tests_sh_test): on Windows a bare `bash` could start WSL's.
own_user_run() {
	local home="build/test-user/$1" log="$2"
	shift 2
	rm -rf "$home"
	mkdir -p "$home/appdata" "$home/localappdata" "$home/xdg-data" "$home/xdg-config" "$home/xdg-cache"
	# Out of the editor's sight: a suite may make a small project in there.
	[ -f build/test-user/.gdignore ] || : > build/test-user/.gdignore
	local whole
	whole=$(cd "$home" && (pwd -W 2> /dev/null || pwd))
	APPDATA="$whole/appdata" LOCALAPPDATA="$whole/localappdata" XDG_DATA_HOME="$whole/xdg-data" \
		XDG_CONFIG_HOME="$whole/xdg-config" XDG_CACHE_HOME="$whole/xdg-cache" \
		WIMI_TEST_BASH="$(cygpath -w "$BASH" 2> /dev/null || echo "$BASH")" \
		godot_run "$log" "$@"
	local code=$?
	# Godot made its user:// there, or the suite's files went somewhere else.
	if [ "$code" -eq 0 ] && [ -z "$(find "$home/appdata" "$home/xdg-data" -mindepth 1 -print -quit)" ]; then
		echo "[run_tests] FAIL nothing was made in $home: user:// was somewhere else" >> "$log"
		return 1
	fi
	return $code
}

# suite_flags <name>: the engine flags tests/<name>.gd asks for (see
# WIMI_SUITE_FLAGS at the top), each rule's in turn.
suite_flags() {
	local rule text flags=""
	while IFS= read -r rule; do
		case "$rule" in *" => "*) ;; *) continue ;; esac
		text="${rule%% => *}"
		grep -qF -- "$text" "tests/$1.gd" && flags="$flags ${rule#* => }"
	done <<< "$FLAG_RULES"
	echo "$flags"
}

failed=""
known=""
script_errors=""
# run <name> <label> [args...]: runs the suite <name> (a module's, or
# tests/<name>.gd with the args after its script), its output in
# <logs>/<label>.log, and says how it went.
run() {
	local name="$1" label="$2"
	shift 2
	local start module=""
	start=$(date +%s)
	if [ -d "addons/$name/tests" ]; then
		module="$name"
		own_user_run "$name" "$LOGS/$label.log" --headless --path . --script res://addons/wimi_test/run_tests.gd \
			-- --only-dirs "--dir=res://addons/$name/tests" "--engine-args=${EXTRA[*]-}" \
			"--step-timeout=$TIMEOUT" "--log-dir=$GODOT_LOGS/$label"
	else
		local flags
		flags=$(suite_flags "$name")
		if [ "$ISOLATE_USER" = "0" ]; then
			# shellcheck disable=SC2086
			godot_run "$LOGS/$label.log" --headless --path . $flags --script "res://tests/$name.gd" "$@"
		else
			# shellcheck disable=SC2086
			own_user_run "$label" "$LOGS/$label.log" --headless --path . $flags --script "res://tests/$name.gd" "$@"
		fi
	fi
	local code=$?
	local took=$(( $(date +%s) - start ))
	# A runtime error stops the function it happens in, so every check after
	# it is skipped - yet the suite may still end "all checks passed" and exit
	# 0 (UnsTRUCK's road_hazards_test's animal phase did, unnoticed, until its
	# 6fa9c4d). So a "SCRIPT ERROR" anywhere in the log fails the suite. No
	# plain suite makes one on purpose; if one ever must, give it a way out
	# here rather than letting the rest through. A module's WimiTestCase
	# suites have theirs: errors a test declared with expect_script_error(),
	# which run_tests.gd counts ("expected script errors: N"), as run_tests.sh
	# does. A process the suite starts (OS.create_process) writes into the
	# same log on Linux, where it shares the suite's output, but not on
	# Windows, where it has none of its own. The first error is kept with the
	# line under it, the "at: <function> (<file>:<line>)".
	local script_error="" errors expected=""
	errors=$(grep -c "SCRIPT ERROR" "$LOGS/$label.log")
	if [ -n "$module" ]; then
		expected=$(sed -n 's/^expected script errors: \([0-9][0-9]*\)$/\1/p' "$LOGS/$label.log" | tail -1)
	fi
	if [ "$errors" -gt "${expected:-0}" ]; then
		script_error=$(grep -m1 -A1 "SCRIPT ERROR" "$LOGS/$label.log" | tr -s ' \t\r\n' ' ' | sed 's/ $//')
	fi
	if [ "$code" -eq 0 ] && [ -z "$script_error" ]; then
		echo "pass  $label (${took}s)"
	elif echo " $KNOWN_FAILING " | grep -q " $name "; then
		echo "known $label (${took}s) - $(grep -m1 RESULT "$LOGS/$label.log")"
		known="$known $label"
	else
		echo "FAIL  $label (${took}s) - $(grep -m1 RESULT "$LOGS/$label.log" || echo "exit $code")"
		if [ -n "$script_error" ]; then
			echo "      $script_error"
			script_errors="$script_errors
  $label - $script_error"
		fi
		grep -E "\[FAIL\]|  FAIL |^        - |^\[run_tests\] FAIL" "$LOGS/$label.log" | head -10
		failed="$failed $label"
	fi
}

# run_variant <suite> <variant> [args...]: one of the suite's variants.
run_variant() {
	local suite="$1" variant="$2"
	shift 2
	run "$suite" "$suite-$variant" "$@"
}

for suite in $SUITES; do
	# Its variants' lines, "<variant> [args...]", in order.
	lines=()
	while IFS= read -r line; do
		# shellcheck disable=SC2086
		set -- $line
		if [ "$#" -ge 2 ] && [ "$1" = "$suite" ]; then
			shift
			lines+=("$*")
		fi
	done <<< "$VARIANTS"
	if [ "${#lines[@]}" -eq 0 ]; then
		run "$suite" "$suite"
	else
		for line in "${lines[@]}"; do
			# shellcheck disable=SC2086
			run_variant "$suite" $line
		done
	fi
done

echo
[ -n "$known" ] && echo "known failures (not counted):$known"
[ -n "$retried" ] && echo "retried once after exit 127 (the engine did not start):$retried"
[ -n "$script_errors" ] && echo "script errors (each fails its suite):$script_errors"
if [ -n "$failed" ]; then
	echo "FAILED:$failed"
	exit 1
fi
echo "all suites passed"
