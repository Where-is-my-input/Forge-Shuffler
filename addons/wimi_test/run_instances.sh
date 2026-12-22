#!/usr/bin/env bash
# Starts several Godot instances of one project at once, each with its own
# arguments, and says how each went: the launcher for a test that needs more
# than one process (a host and a client over ENet or Steam, a server and its
# bots). Each instance gets
#   - a name, and a log of its own (<logs>/<name>.log; Godot's own log, which
#     is given with --log-file, is <logs>/godot/<name>.log),
#   - the arguments the caller gave it, after `--headless --path . --log-file ...`,
#   - a throwaway user:// (build/test-user/<name>), so no run touches the
#     player's saves, settings or logs. A game's own profile switch
#     (`--profile=x`) stays the game's business: pass it as an argument.
# All of them share one timeout; the run fails when any instance exits
# non-zero, is stopped by the timeout, or logs a "SCRIPT ERROR" (which a
# runtime error does without making the process fail), and exits with one
# code: 0 when every instance passed, 1 when one did not, 2 on a bad call.
#
# From the project root, in Git Bash (not PowerShell: a GDExtension's DLL
# failing to load pops a blocking dialog on the desktop there):
#
#   bash addons/wimi_test/run_instances.sh [options] <name>=<arguments>...
#
#   bash addons/wimi_test/run_instances.sh --delay=1 --timeout=240 \
#       "host=-- --autotest=host --profile=host" \
#       "client=-- --autotest=client --profile=client"
#
# One argument per instance: its name (letters, digits, _ . -), `=`, then its
# arguments for the engine, split on spaces (so none holds a space). They come
# after --headless --path . --log-file <godot log>: a game's own arguments go
# after `--`.
#
# Options (each also as an environment variable, the option winning):
#   --timeout=<s>   WIMI_TEST_TIMEOUT   seconds the whole run may take, counted
#                   from the first start; then TERM, and KILL 10 s later
#                   (default 300). A stopped instance fails with exit 124 (137)
#   --delay=<s>     WIMI_INSTANCES_DELAY   seconds between one start and the
#                   next, for a server that must be listening first (default 0)
#   --logs=<dir>    WIMI_TEST_LOGS   log folder (default build/test-logs)
#   --tag=<text>    a prefix for this run's names, <text>-<name>, so two runs
#                   can share a log folder and keep their logs
#   --show=<regex>  lines of each log matching this extended regex are shown
#                   under its instance in the summary (default none)
#   --windowed      without --headless (default headless)
# Environment only:
#   GODOT                  the Godot 4.8 executable (default: the Steam build
#                          if present, else `godot` on PATH)
#   WIMI_GODOT_ARGS        engine flags for every instance (default none),
#                          then project.godot's [wimi_test] godot_args
#   WIMI_TEST_ISOLATE_USER=0   the instances use the real user:// (default 1)
# These settings are this script's: no Godot it starts inherits them.
#
# The output, one line per instance (then its first script error, and the
# lines --show picked), and a last line:
#   pass  host (12s)
#   FAIL  client (240s) - exit 124, stopped at the timeout
#         SCRIPT ERROR: Invalid access ... at: _run (res://tests/autotest.gd:80)
#   FAILED: client      or      all instances passed
# A Godot that does not exist is exit 2 before anything starts.

set -u
# A game started from here listens on this PC only, so Windows asks nobody about
# its firewall (wimi_net reads this). "*" lets another PC in.
export WIMI_NET_BIND="${WIMI_NET_BIND:-127.0.0.1}"
if [ ! -f project.godot ]; then
	echo "run_instances.sh: run me from the project root (no project.godot here)" >&2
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
TIMEOUT="${WIMI_TEST_TIMEOUT:-300}"
DELAY="${WIMI_INSTANCES_DELAY:-0}"
ISOLATE_USER="${WIMI_TEST_ISOLATE_USER:-1}"
GODOT_ARGS="${WIMI_GODOT_ARGS:-}"
export -n WIMI_TEST_LOGS WIMI_TEST_TIMEOUT WIMI_INSTANCES_DELAY WIMI_TEST_ISOLATE_USER WIMI_GODOT_ARGS
TAG=""
SHOW=""
HEADLESS="--headless"
SPECS=()

usage() {
	echo "run_instances.sh: $1" >&2
	echo "usage: bash addons/wimi_test/run_instances.sh [--timeout=S] [--delay=S] [--logs=DIR] [--tag=T] [--show=REGEX] [--windowed] <name>=<arguments>..." >&2
	exit 2
}

for arg in "$@"; do
	case "$arg" in
		--timeout=*) TIMEOUT="${arg#*=}" ;;
		--delay=*) DELAY="${arg#*=}" ;;
		--logs=*) LOGS="${arg#*=}" ;;
		--tag=*) TAG="${arg#*=}" ;;
		--show=*) SHOW="${arg#*=}" ;;
		--windowed) HEADLESS="" ;;
		--*|-h) usage "unknown option $arg" ;;
		*=*) SPECS+=("$arg") ;;
		*) usage "an instance is <name>=<arguments>, not \"$arg\"" ;;
	esac
done
[ "${#SPECS[@]}" -gt 0 ] || usage "no instances given"
case "$TIMEOUT" in ''|*[!0-9]*) usage "--timeout wants whole seconds, not \"$TIMEOUT\"" ;; esac
case "$DELAY" in ''|*[!0-9.]*) usage "--delay wants seconds, not \"$DELAY\"" ;; esac
if [ "$GODOT" = "godot" ]; then
	command -v godot > /dev/null 2>&1 || { echo "run_instances.sh: Godot not found (set GODOT)" >&2; exit 2; }
elif [ ! -f "$GODOT" ]; then
	echo "run_instances.sh: Godot not found: $GODOT (set GODOT)" >&2
	exit 2
fi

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

# Names, and their arguments, checked before anything starts.
NAMES=()
ARGS=()
for spec in "${SPECS[@]}"; do
	name="${spec%%=*}"
	case "$name" in ''|*[!A-Za-z0-9_.-]*) usage "an instance's name is letters, digits, _ . - : \"$name\"" ;; esac
	for seen in ${NAMES[@]+"${NAMES[@]}"}; do
		[ "$seen" = "$name" ] && usage "two instances are named $name"
	done
	NAMES+=("$name")
	ARGS+=("${spec#*=}")
done

mkdir -p "$LOGS/godot"
# The log folder whole (J:/... on Windows), for Godot's --log-file: a relative
# one lands in the user folder.
GODOT_LOGS=$(cd "$LOGS/godot" && (pwd -W 2> /dev/null || pwd))
[ -n "$TAG" ] && TAG="$TAG-"

# The instance's user:// - and the caches - in build/test-user/<label>,
# emptied first: Godot keeps them under APPDATA on Windows and XDG_DATA_HOME on
# Linux, and the processes an instance starts inherit them. macOS isn't
# covered (user:// follows $HOME there).
user_env() {
	local home="build/test-user/$1"
	rm -rf "$home"
	mkdir -p "$home/appdata" "$home/localappdata" "$home/xdg-data" "$home/xdg-config" "$home/xdg-cache"
	# Out of the editor's sight.
	[ -f build/test-user/.gdignore ] || : > build/test-user/.gdignore
	local whole
	whole=$(cd "$home" && (pwd -W 2> /dev/null || pwd))
	USER_ENV=("APPDATA=$whole/appdata" "LOCALAPPDATA=$whole/localappdata" "XDG_DATA_HOME=$whole/xdg-data"
		"XDG_CONFIG_HOME=$whole/xdg-config" "XDG_CACHE_HOME=$whole/xdg-cache")
}

PIDS=()
cleanup() {
	# An interrupted run stops what it started (`timeout` passes the TERM on).
	for pid in ${PIDS[@]+"${PIDS[@]}"}; do
		kill "$pid" 2> /dev/null
	done
}
trap 'cleanup; exit 130' INT TERM

begin=$(date +%s)
count=${#NAMES[@]}
for ((i = 0; i < count; i++)); do
	label="$TAG${NAMES[$i]}"
	if [ "$i" -gt 0 ] && [ "$DELAY" != "0" ]; then
		sleep "$DELAY"
	fi
	USER_ENV=()
	[ "$ISOLATE_USER" != "0" ] && user_env "$label"
	# One timeout for all: what is left of it when this one starts.
	left=$((TIMEOUT - ($(date +%s) - begin)))
	[ "$left" -lt 1 ] && left=1
	# shellcheck disable=SC2206
	own_args=(${ARGS[$i]})
	rm -f "$LOGS/$label.exit"
	(
		started=$(date +%s)
		env ${USER_ENV[@]+"${USER_ENV[@]}"} timeout -k 10 "$left" "$GODOT" $HEADLESS --path . \
			--log-file "$GODOT_LOGS/$label.log" ${EXTRA[@]+"${EXTRA[@]}"} ${own_args[@]+"${own_args[@]}"} \
			> "$LOGS/$label.log" 2>&1
		code=$?
		echo "$code $(($(date +%s) - started))" > "$LOGS/$label.exit"
	) &
	PIDS+=($!)
done
for pid in "${PIDS[@]}"; do
	wait "$pid"
done
trap - INT TERM

failed=""
for ((i = 0; i < count; i++)); do
	label="$TAG${NAMES[$i]}"
	log="$LOGS/$label.log"
	code=1
	took=0
	if [ -f "$LOGS/$label.exit" ]; then
		read -r code took < "$LOGS/$label.exit"
	fi
	# A runtime error stops the function it happens in and may still end the
	# process with exit 0, so a "SCRIPT ERROR" anywhere in the log fails the
	# instance. The first is kept with the line under it ("at: <function>
	# (<file>:<line>)").
	script_error=""
	if grep -q "SCRIPT ERROR" "$log"; then
		script_error=$(grep -m1 -A1 "SCRIPT ERROR" "$log" | tr -s ' \t\r\n' ' ' | sed 's/ $//')
	fi
	if [ "$code" -eq 0 ] && [ -z "$script_error" ]; then
		echo "pass  $label (${took}s)"
	else
		why="exit $code"
		case "$code" in
			124 | 137) why="exit $code, stopped at the timeout" ;;
			0) why="exit 0, but it logged a script error" ;;
		esac
		echo "FAIL  $label (${took}s) - $why"
		[ -n "$script_error" ] && echo "      $script_error"
		failed="$failed $label"
	fi
	if [ -n "$SHOW" ]; then
		grep -E -- "$SHOW" "$log" | sed 's/^/      | /'
	fi
done
if [ -n "$failed" ]; then
	echo "FAILED:$failed"
	exit 1
fi
echo "all instances passed"
