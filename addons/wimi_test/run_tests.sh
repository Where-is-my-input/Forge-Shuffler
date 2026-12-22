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
#   WIMI_TEST_TIMEOUT  seconds per step (and per part) before it is killed (default 900)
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
#   WIMI_TEST_PARTS=<n> run the suites in n Godot processes at once (default 1).
#                      The import and the compile check run once; then part i
#                      runs --part=i/n of the suites with its own log
#                      (tests_<i>.log), its own user:// (build/test-user/part_<i>)
#                      and its own timeout, and one total line sums the parts.
#                      Tests run this way must not share fixed ports, or files
#                      outside user://.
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
# A suite that declares ENGINE_ARGS runs in a child Godot of the tests step
# with those flags after these (see run_tests.gd): its log is printed into the
# step's, so everything below covers it too.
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
# A game started from here listens on this PC only, so Windows asks nobody about
# its firewall (wimi_net reads this). "*" lets another PC in.
export WIMI_NET_BIND="${WIMI_NET_BIND:-127.0.0.1}"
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
PARTS="${WIMI_TEST_PARTS:-1}"
# This run's setting: a test that runs this script again doesn't inherit it.
export -n WIMI_TEST_PARTS
case "$PARTS" in
	*[!0-9]* | 0*)
		echo "run_tests.sh: WIMI_TEST_PARTS wants a number from 1 up, not \"$PARTS\"" >&2
		exit 2
		;;
esac
if [ "$PARTS" -gt 1 ]; then
	for arg in "$@"; do
		case "$arg" in
			--part=*)
				echo "run_tests.sh: $arg and WIMI_TEST_PARTS=$PARTS both split the suites: use one" >&2
				exit 2
				;;
		esac
	done
fi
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

# use_user_dir <folder>: points user:// (and the caches) into <folder>.
use_user_dir() {
	mkdir -p "$1/appdata" "$1/localappdata" "$1/xdg-data" "$1/xdg-config" "$1/xdg-cache"
	APPDATA=$(winpath "$1/appdata")
	LOCALAPPDATA=$(winpath "$1/localappdata")
	XDG_DATA_HOME="$1/xdg-data"
	XDG_CONFIG_HOME="$1/xdg-config"
	XDG_CACHE_HOME="$1/xdg-cache"
	export APPDATA LOCALAPPDATA XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME
}

# user_dir_unused <folder>: whether Godot made nothing in that user://.
user_dir_unused() {
	[ -z "$(find "$1/appdata" "$1/xdg-data" -mindepth 1 -print -quit 2> /dev/null)" ]
}

USER_HOME=""
if [ "${WIMI_TEST_ISOLATE_USER:-1}" != "0" ]; then
	USER_HOME="$ROOT/build/test-user"
	rm -rf "$USER_HOME"
	use_user_dir "$USER_HOME"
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

# engine <name> <args...>: runs Godot with its output in $LOGS/<name>.log.
engine() {
	local name="$1"
	shift
	timeout -k 10 "$TIMEOUT" "$GODOT" --log-file "$LOG_DIR_ABS/$name.log" "${EXTRA[@]}" "$@" > "$LOGS/$name.log" 2>&1
}

# step <name> <args...>: runs Godot and judges how it went.
step() {
	local name="$1"
	local start
	start=$(date +%s)
	engine "$@"
	local code=$?
	judge "$name" "$code" $(($(date +%s) - start))
}

# judge <name> <exit code> <seconds>: says whether the step whose output is in
# $LOGS/<name>.log passed.
judge() {
	local name="$1" code="$2" took="$3"
	local log="$LOGS/$name.log"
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

# run_parts <runner options...>: the suites in $PARTS processes at once, each a
# part of the list, then each part judged and one total.
run_parts() {
	local i pid code took line counts="" missing=""
	local pids=()
	echo "== tests ($PARTS parts at once)"
	# An earlier run's log of the one-process run would be read as this one's.
	rm -f "$LOGS/tests.log"
	for ((i = 1; i <= PARTS; i++)); do
		rm -f "$LOGS/tests_$i.log" "$LOGS/tests_$i.exit"
		(
			[ -n "${USER_HOME:-}" ] && use_user_dir "$USER_HOME/part_$i"
			start=$(date +%s)
			# Each part keeps the logs of its suites' own child Godots (ENGINE_ARGS) apart.
			engine "tests_$i" --headless --path . --script res://addons/wimi_test/run_tests.gd -- \
				--engine-args="${EXTRA[*]}" --step-timeout="$TIMEOUT" --log-dir="$LOG_DIR_ABS/part_$i" "$@" "--part=$i/$PARTS" &
			child=$!
			trap 'kill "$child" 2> /dev/null' TERM
			wait "$child"
			code=$?
			echo "$code $(($(date +%s) - start))" > "$LOGS/tests_$i.exit"
		) &
		pids+=($!)
	done
	# An interrupted run stops what it started.
	trap 'kill "${pids[@]}" 2> /dev/null; exit 130' INT TERM
	for pid in "${pids[@]}"; do
		wait "$pid"
	done
	trap - INT TERM
	for ((i = 1; i <= PARTS; i++)); do
		code=1
		took=0
		[ -f "$LOGS/tests_$i.exit" ] && read -r code took < "$LOGS/tests_$i.exit"
		judge "tests_$i" "$code" "$took"
		line=$(tr -d '\r' < "$LOGS/tests_$i.log" | grep -E "^[0-9]+ passed, [0-9]+ failed" | tail -1)
		if [ -n "$line" ]; then
			counts="$counts$line"$'\n'
		else
			missing="$missing tests_$i"
		fi
		if [ -n "${USER_HOME:-}" ] && user_dir_unused "$USER_HOME/part_$i"; then
			echo "FAIL  user:// - Godot made nothing in build/test-user/part_$i, so it used another user:// (the real one?)"
			failed="$failed user://part_$i"
		fi
	done
	# A total without every part's counts would read as the whole run's.
	if [ -n "$missing" ]; then
		echo "      no total: no counts from$missing"
	else
		printf '%s' "$counts" | awk '{ p += $1; f += $3; c += $5; s += substr($7, 2) }
			END { printf "      %d passed, %d failed, %d checks (%.1f s)\n", p, f, c, s }'
	fi
}

if [ "$PARTS" -gt 1 ]; then
	run_parts "$@"
else
	echo "== tests"
	# The runner starts a child Godot for suites that ask for their own engine
	# flags (ENGINE_ARGS): it gives them this step's flags, kills them before this
	# step's timeout, and logs them next to this step's log.
	step tests --headless --path . --script res://addons/wimi_test/run_tests.gd -- \
		--engine-args="${EXTRA[*]}" --step-timeout="$TIMEOUT" --log-dir="$LOG_DIR_ABS" "$@"
	grep -m1 -E "^[0-9]+ passed, [0-9]+ failed" "$LOGS/tests.log" | tr -d '\r' | sed 's/^/      /'

	if [ -n "${USER_HOME:-}" ] && user_dir_unused "$USER_HOME"; then
		echo "FAIL  user:// - Godot made nothing in build/test-user, so it used another user:// (the real one?)"
		failed="$failed user://"
	fi
fi

echo
if [ -n "$failed" ]; then
	echo "FAILED:$failed (logs in $LOGS_SHOWN)"
	exit 1
fi
echo "all steps passed (logs in $LOGS_SHOWN)"
