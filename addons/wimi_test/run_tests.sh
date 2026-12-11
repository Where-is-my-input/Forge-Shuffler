#!/usr/bin/env bash
# Runs a Godot project's headless checks the same way locally and in CI:
#   1. an import pass (refreshes the class cache for new class_names),
#   2. addons/wimi_test/compile_check.gd (every script and scene loads),
#   3. addons/wimi_test/run_tests.gd (every WimiTestCase suite).
#
# From the project root:
#   bash addons/wimi_test/run_tests.sh [runner options]
#   bash addons/wimi_test/run_tests.sh --test=storage          # one suite
#   bash addons/wimi_test/run_tests.sh --test=storage::atomic  # some methods
#
# Environment:
#   GODOT              the Godot 4.8 executable (default: the Steam build if
#                      present, else `godot` on PATH)
#   WIMI_TEST_LOGS     log folder (default build/test-logs)
#   WIMI_TEST_TIMEOUT  seconds per step before it is killed (default 900)
#   WIMI_GODOT_ARGS    extra engine flags for every step (default --xr-mode off)
#   WIMI_SKIP_IMPORT=1 skip step 1 (faster when no class_name changed)
#   WIMI_SKIP_COMPILE=1 skip step 2
#
# Godot's own log goes to $WIMI_TEST_LOGS/godot/ via --log-file, never to the
# project's user://logs (which keeps only the last few: test runs would push
# out the developer's own game logs).
#
# A step fails on a non-zero exit or on any "SCRIPT ERROR" in its log. Run
# Godot from bash (Git Bash on Windows), not PowerShell: there, DLL load
# failures of GDExtensions can pop blocking dialogs on the desktop.
#
# Exits non-zero if any step failed.

set -u
if [ ! -f project.godot ]; then
	echo "run_tests.sh: run me from the project root (no project.godot here)" >&2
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
# shellcheck disable=SC2206
EXTRA=(${WIMI_GODOT_ARGS:---xr-mode off})
mkdir -p "$LOGS/godot"
# build/ holds logs and captures: keep the editor from importing them.
[ -d build ] && [ ! -f build/.gdignore ] && : > build/.gdignore
LOG_DIR_ABS=$(cd "$LOGS/godot" && (pwd -W 2>/dev/null || pwd))

failed=""

# step <name> <args...>: runs Godot with its output in $LOGS/<name>.log.
step() {
	local name="$1"
	shift
	local log="$LOGS/$name.log"
	local start
	start=$(date +%s)
	timeout "$TIMEOUT" "$GODOT" --log-file "$LOG_DIR_ABS/$name.log" "${EXTRA[@]}" "$@" > "$log" 2>&1
	local code=$?
	local took=$(( $(date +%s) - start ))
	local script_error
	script_error=$(grep -m1 -A1 "SCRIPT ERROR" "$log" | tr -s ' \t\r\n' ' ')
	if [ "$code" -eq 0 ] && [ -z "$script_error" ]; then
		echo "pass  $name (${took}s) - $(grep -m1 "RESULT" "$log" | tr -d '\r')"
		return 0
	fi
	if [ "$code" -eq 124 ]; then
		echo "FAIL  $name (${took}s) - killed after ${TIMEOUT}s"
	else
		echo "FAIL  $name (${took}s) - $(grep -m1 "RESULT" "$log" | tr -d '\r' || true) exit $code"
	fi
	[ -n "$script_error" ] && echo "      $script_error"
	grep -E "BROKEN |  FAIL |        - " "$log" | head -40 | tr -d '\r'
	failed="$failed $name"
	return 1
}

if [ "${WIMI_SKIP_IMPORT:-0}" != "1" ]; then
	echo "== import"
	# Errors from third-party addons during import are not ours: only the
	# exit code counts here.
	timeout "$TIMEOUT" "$GODOT" --log-file "$LOG_DIR_ABS/_import.log" "${EXTRA[@]}" \
		--headless --path . --import > "$LOGS/_import.log" 2>&1 \
		|| echo "warn  import exited $? (see $LOGS/_import.log)"
fi

if [ "${WIMI_SKIP_COMPILE:-0}" != "1" ]; then
	echo "== compile check"
	step _compile_check --headless --path . --script res://addons/wimi_test/compile_check.gd
fi

echo "== tests"
step tests --headless --path . --script res://addons/wimi_test/run_tests.gd -- "$@"
grep -m1 -E "^[0-9]+ passed, [0-9]+ failed" "$LOGS/tests.log" | tr -d '\r' | sed 's/^/      /'

echo
if [ -n "$failed" ]; then
	echo "FAILED:$failed (logs in $LOGS)"
	exit 1
fi
echo "all steps passed (logs in $LOGS)"
