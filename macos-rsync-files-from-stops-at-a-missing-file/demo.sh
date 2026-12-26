#!/bin/bash
# What does rsync --files-from do when one listed file does not exist?
#   ./demo.sh                      the rsync on your PATH
#   RSYNC=/path/to/rsync ./demo.sh another one
set -u
RSYNC="${RSYNC:-rsync}"; export RSYNC
HERE="$(cd "$(dirname "$0")" && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/src"; for f in a1 a2 a3 z1 z2 z3; do printf '%s' "$f" > "$T/src/$f.txt"; done
arrived(){ ( cd "$T/dst" 2>/dev/null && ls | tr '\n' ' ' ); }
run(){ # $1 = label, then the list, one path per argument
  local label="$1"; shift; rm -rf "$T/dst"; mkdir "$T/dst"; printf '%s\n' "$@" > "$T/list"
  "$RSYNC" -a --files-from="$T/list" "$T/src/" "$T/dst/" 2> "$T/err"; local rc=$?
  printf '%-40s exit %-3s arrived: %s\n' "$label" "$rc" "$(arrived)"
  sed 's/^/      /' "$T/err" | sed "s#$T/##g" | head -n 3
}
"$RSYNC" --version 2>&1 | head -n 1; echo
run "all six listed files exist"            a1.txt a2.txt a3.txt z1.txt z2.txt z3.txt
run "m-gone.txt does not exist, listed LAST" a1.txt a2.txt a3.txt z1.txt z2.txt z3.txt m-gone.txt
run "0-gone.txt does not exist, listed LAST" a1.txt a2.txt a3.txt z1.txt z2.txt z3.txt 0-gone.txt
rm -rf "$T/dst"; mkdir "$T/dst"; printf '%s\n' a1.txt a2.txt a3.txt z1.txt z2.txt z3.txt 0-gone.txt > "$T/list"
out=$("$HERE/copy-list.sh" "$T/src" "$T/dst" "$T/list" 2>&1); rc=$?
printf '%-40s exit %-3s arrived: %s\n      %s\n' "the last list through copy-list.sh" "$rc" "$(arrived)" "$out"
