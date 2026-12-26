#!/bin/bash
# Does a sync that copies nothing still write to the mirror?
# Counts the files in the mirror whose inode change time moved during each step.
#   ./demo.sh                      the rsync on your PATH
#   RSYNC=/path/to/rsync ./demo.sh another one     N=20000 ./demo.sh  more files
set -u
RSYNC="${RSYNC:-rsync}"; N="${N:-2000}"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
if [ "$(uname)" = Darwin ]; then ctime(){ stat -f '%c' "$1"; }; else ctime(){ stat -c '%Z' "$1"; }; fi
touched(){ local n=0 f; for f in "$T"/dst/d/*; do [ "$(ctime "$f")" -ge "$1" ] && n=$((n + 1)); done; echo "$n"; }
step(){ sleep 2; mark=$(date +%s); "${@:2}" >/dev/null 2>&1; printf '%-46s %6s of %s\n' "$1" "$(touched "$mark")" "$N"; }

mkdir -p "$T/src/d" "$T/dst"
for i in $(seq 1 "$N"); do printf '%s' "$i" > "$T/src/d/f$i.txt"; done
"$RSYNC" -a "$T/src/" "$T/dst/" || exit 1
"$RSYNC" --version 2>&1 | head -n 2
printf '\n%-46s %s\n' "step" "files written to in the mirror"
step "rsync -a again, nothing changed"       "$RSYNC" -a "$T/src/" "$T/dst/"
step "the same as a dry run (-n)"            "$RSYNC" -a -n "$T/src/" "$T/dst/"
for i in 1 2 3; do printf 'changed' > "$T/src/d/f$i.txt"; done
two_step(){
  "$RSYNC" -a -n -8 --out-format='%n' "$T/src/" "$T/dst/" | grep -v '/$' | sed 's#^#./#' > "$T/list"
  "$RSYNC" -a --files-from="$T/list" "$T/src/" "$T/dst/"
}
step "3 files changed: dry run, then --files-from"  two_step
step "rsync -a once more, nothing changed"   "$RSYNC" -a "$T/src/" "$T/dst/"
