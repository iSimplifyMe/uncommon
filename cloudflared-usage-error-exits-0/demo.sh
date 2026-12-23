#!/bin/sh
# What exit code does your cloudflared give for a usage error, and where does the message go?
# No tunnel is started and no network is used: three of the four commands stop at argument parsing,
# and the fourth stops on a config file that does not exist. Each command runs with an empty environment
# (so a TUNNEL_TOKEN you have exported is not seen) and with HOME pointing at a temp folder.
#   ./demo.sh                              the cloudflared on your PATH
#   CLOUDFLARED=/path/to/cloudflared ./demo.sh
set -u
C=${CLOUDFLARED:-cloudflared}
command -v "$C" >/dev/null 2>&1 || { echo "cloudflared not found: set CLOUDFLARED=/path/to/cloudflared"; exit 2; }
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir "$T/home"

echo "$("$C" --version 2>&1 | head -1)"
echo

row() { printf '%-58s | %-4s | %-6s | %-6s | %s\n' "$1" "$2" "$3" "$4" "$5"; }
try() { # try <label> <log file the command names, or -> <args...>
  label=$1; log=$2; shift 2
  env -i HOME="$T/home" PATH="$PATH" "$C" "$@" > "$T/out" 2> "$T/err" &
  pid=$!
  # a guard that ends the command after 20 s, and that takes its own sleep with it when it is dismissed
  ( trap 'kill "$nap" 2>/dev/null; exit 0' TERM; sleep 20 & nap=$!; wait "$nap"; kill "$pid" 2>/dev/null ) > /dev/null 2>&1 &
  guard=$!
  wait "$pid"; rc=$?
  kill "$guard" 2>/dev/null; wait "$guard" 2>/dev/null
  if [ "$log" = "-" ]; then made="n/a"; elif [ -e "$log" ]; then made="yes"; else made="no"; fi
  row "$label" "$rc" "$(wc -l < "$T/out" | tr -d ' ')" "$(wc -l < "$T/err" | tr -d ' ')" "$made"
}

row "command" "exit" "stdout" "stderr" "log file made"
row "----------------------------------------------------------" "----" "------" "------" "-------------"
try "tunnel --config X run --logfile L    (flag after run)"   "$T/a.log" tunnel --config "$T/none.yml" run --logfile "$T/a.log"
try "tunnel run --no-such-flag"                               "-"        tunnel run --no-such-flag
try "--no-such-flag"                                          "-"        --no-such-flag
try "tunnel --config X --logfile L run    (right order, no X)" "$T/c.log" tunnel --config "$T/none.yml" --logfile "$T/c.log" run

echo
echo "stdout and stderr are line counts. First line of the first command's output:"
env -i HOME="$T/home" PATH="$PATH" "$C" tunnel --config "$T/none.yml" run --logfile "$T/a.log" 2>&1 | head -1
