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
#   WIMI_TEST_COPY=1 bash addons/wimi_test/run_tests.sh        # on a scratch copy
#
# Environment:
#   GODOT              the Godot 4.8 executable (default: the Steam build if
#                      present, else `godot` on PATH)
#   WIMI_TEST_LOGS     log folder (default build/test-logs)
#   WIMI_TEST_TIMEOUT  seconds per step before it is killed (default 900)
#   WIMI_IMPORT_TIMEOUT seconds for the import (default: WIMI_TEST_TIMEOUT)
#   WIMI_GODOT_ARGS    extra engine flags for every step (default --xr-mode off)
#                      (the project's own flags, below, come after them)
#   WIMI_SKIP_IMPORT=1 skip step 1 (faster when no class_name changed)
#   WIMI_SKIP_COMPILE=1 skip step 2
#   WIMI_TEST_COPY=1   run every step on a copy of the project in
#                      build/test-copy (made afresh each run, without any top-level
#                      dot-folder (.git, .godot, .claude, ...), build/ and android/), never on the folder the
#                      editor may have open. The copy is always imported.
#   WIMI_TEST_ISOLATE_USER=0  use the real user:// (see below; default 1)
#
# A project whose tests need engine flags that only the command line sets
# (--fixed-fps 60, so physics steps once per frame and runs as fast as it can)
# names them in project.godot, and every step gets them:
#   [wimi_test]
#   godot_args="--fixed-fps 60"
#
# user://: every step runs with a throwaway one in build/test-user, emptied at
# the start of each run. Godot keeps user:// under %APPDATA% on Windows and
# under $XDG_DATA_HOME on Linux, so APPDATA, LOCALAPPDATA and the XDG_*_HOME
# folders point there: an autoload that loads saves or settings at startup
# (which runs in every --script step) never reads the player's real ones, and
# nothing a test writes reaches them. Child processes inherit it. If Godot
# made nothing there, the run fails (its user:// went somewhere else). macOS
# isn't covered (user:// follows $HOME there): set WIMI_TEST_ISOLATE_USER=0.
#
# Godot's own log goes to $WIMI_TEST_LOGS/godot/ via --log-file, never to the
# project's user://logs (which keeps only the last few: test runs would push
# out the developer's own game logs).
#
# A step fails on a non-zero exit, on any "SCRIPT ERROR" in its log (but
# those its tests declared with expect_script_error()), when its output lacks
# the line "RESULT: all checks passed" (a script that quit() the tree ended it
# early with exit 0), or when
# it outlives the timeout (then it's killed: a busy loop can't be stopped
# from inside the runner). Run Godot from bash (Git Bash on Windows), not
# PowerShell: there, DLL load failures of GDExtensions can pop blocking
# dialogs on the desktop.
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
IMPORT_TIMEOUT="${WIMI_IMPORT_TIMEOUT:-$TIMEOUT}"
# shellcheck disable=SC2206
EXTRA=(${WIMI_GODOT_ARGS:---xr-mode off})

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

PROJECT_ARGS=$(project_setting wimi_test godot_args)
if [ -n "$PROJECT_ARGS" ]; then
	# shellcheck disable=SC2206
	EXTRA+=($PROJECT_ARGS)
	echo "== engine flags from project.godot: $PROJECT_ARGS"
fi
ROOT=$(pwd)
mkdir -p build "$LOGS/godot"
# build/ holds logs, captures, the copy and user://: keep the editor out of it.
[ -f build/.gdignore ] || : > build/.gdignore
LOGS_SHOWN="$LOGS"
LOGS=$(cd "$LOGS" && pwd)
LOG_DIR_ABS=$(cd "$LOGS/godot" && (pwd -W 2>/dev/null || pwd))

# The Windows form of a folder (J:/...) where there is one, for Godot.
winpath() {
	(cd "$1" && (pwd -W 2>/dev/null || pwd))
}

# This bash, for tests that run this script again (tests/run_tests_sh_test.gd):
# on Windows a bare `bash` could start WSL's instead.
WIMI_TEST_BASH=$(cygpath -w "$BASH" 2> /dev/null || echo "$BASH")
export WIMI_TEST_BASH

if [ "${WIMI_TEST_ISOLATE_USER:-1}" != "0" ]; then
	USER_HOME="$ROOT/build/test-user"
	rm -rf "$USER_HOME"
	mkdir -p "$USER_HOME/appdata" "$USER_HOME/localappdata" \
		"$USER_HOME/xdg-data" "$USER_HOME/xdg-config" "$USER_HOME/xdg-cache"
	APPDATA=$(winpath "$USER_HOME/appdata")
	LOCALAPPDATA=$(winpath "$USER_HOME/localappdata")
	XDG_DATA_HOME="$USER_HOME/xdg-data"
	XDG_CONFIG_HOME="$USER_HOME/xdg-config"
	XDG_CACHE_HOME="$USER_HOME/xdg-cache"
	export APPDATA LOCALAPPDATA XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME
	echo "== user:// in build/test-user"
fi

if [ "${WIMI_TEST_COPY:-0}" = "1" ]; then
	COPY="$ROOT/build/test-copy"
	echo "== copy to build/test-copy"
	rm -rf "$COPY"
	mkdir -p "$COPY"
	if ! (
		shopt -s dotglob nullglob
		for entry in "$ROOT"/*; do
			# Every top-level dot-folder (.git, .godot, .claude, .vscode, ...) stays
			# out: Godot ignores them, and .claude can hold gigabytes of worktrees.
			[ -d "$entry" ] && case "${entry##*/}" in .*) continue ;; esac
			case "${entry##*/}" in
				build | android) continue ;;
			esac
			cp -R "$entry" "$COPY/" || exit 1
		done
	); then
		echo "FAIL  copy - could not copy the project to $COPY"
		exit 1
	fi
	cd "$COPY" || exit 1
	# A copy has no .godot: its class names exist only after an import.
	WIMI_SKIP_IMPORT=0
fi

failed=""

# killed <exit code>: whether `timeout` had to stop the process. TERM is often
# not enough for Godot on Windows, so a KILL follows 10 s later (exit 137).
killed() {
	[ "$1" -eq 124 ] || [ "$1" -eq 137 ]
}

# step <name> <args...>: runs Godot with its output in $LOGS/<name>.log.
step() {
	local name="$1"
	shift
	local log="$LOGS/$name.log"
	local start
	start=$(date +%s)
	timeout -k 10 "$TIMEOUT" "$GODOT" --log-file "$LOG_DIR_ABS/$name.log" "${EXTRA[@]}" "$@" > "$log" 2>&1
	local code=$?
	local took=$(( $(date +%s) - start ))
	local script_error="" errors expected
	# The runner prints "expected script errors: N" for the SCRIPT ERRORs tests
	# declared with expect_script_error(); any beyond those fail the step.
	errors=$(grep -c "SCRIPT ERROR" "$log")
	expected=$(tr -d '\r' < "$log" | sed -n 's/^expected script errors: \([0-9][0-9]*\)$/\1/p' | tail -1)
	if [ "$errors" -gt "${expected:-0}" ]; then
		script_error=$(grep -m1 -A1 "SCRIPT ERROR" "$log" | tr -s ' \t\r\n' ' ')
	fi
	# A game script calling get_tree().quit() ends the run early with exit 0, so
	# the step also needs the RESULT line both the runner and the compile check
	# print when they got to the end.
	if [ "$code" -eq 0 ] && [ -z "$script_error" ] && tr -d "\r" < "$log" | grep -q "^RESULT: all checks passed"; then
		echo "pass  $name (${took}s) - $(grep -m1 "RESULT" "$log" | tr -d '\r')"
		return 0
	fi
	if killed "$code"; then
		echo "FAIL  $name (${took}s) - killed after ${TIMEOUT}s"
	else
		echo "FAIL  $name (${took}s) - $(grep -m1 "RESULT" "$log" | tr -d '\r' || true) exit $code"
		[ "$code" -eq 0 ] && [ -z "$script_error" ] && echo "      exit 0 but no \"RESULT: all checks passed\" line: the run ended early (a script calling quit()?)"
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
	timeout -k 10 "$IMPORT_TIMEOUT" "$GODOT" --log-file "$LOG_DIR_ABS/_import.log" "${EXTRA[@]}" \
		--headless --path . --import > "$LOGS/_import.log" 2>&1
	code=$?
	if killed "$code"; then
		echo "FAIL  import - killed after ${IMPORT_TIMEOUT}s (see $LOGS_SHOWN/_import.log)"
		failed="$failed import"
	elif [ "$code" -ne 0 ]; then
		echo "warn  import exited $code (see $LOGS_SHOWN/_import.log)"
	fi
fi

if [ "${WIMI_SKIP_COMPILE:-0}" != "1" ]; then
	echo "== compile check"
	step _compile_check --headless --path . --script res://addons/wimi_test/compile_check.gd
fi

echo "== tests"
step tests --headless --path . --script res://addons/wimi_test/run_tests.gd -- "$@"
grep -m1 -E "^[0-9]+ passed, [0-9]+ failed" "$LOGS/tests.log" | tr -d '\r' | sed 's/^/      /'

if [ -n "${USER_HOME:-}" ] \
	&& [ -z "$(find "$USER_HOME/appdata" "$USER_HOME/xdg-data" -mindepth 1 -print -quit 2> /dev/null)" ]; then
	echo "FAIL  user:// - Godot made nothing in build/test-user, so it used another user:// (the real one?)"
	failed="$failed user://"
fi

echo
if [ -n "$failed" ]; then
	echo "FAILED:$failed (logs in $LOGS_SHOWN)"
	exit 1
fi
echo "all steps passed (logs in $LOGS_SHOWN)"
