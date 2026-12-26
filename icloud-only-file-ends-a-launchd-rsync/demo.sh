#!/bin/bash
# An iCloud-only file, read by a process that may not download it: what does rsync do?
# Needs iCloud Drive. It makes one small folder there (uncommon-demo-<pid>) and removes it at the end.
set -u
RSYNC="${RSYNC:-/usr/bin/rsync}"; HERE="$(cd "$(dirname "$0")" && pwd)"
IC="$HOME/Library/Mobile Documents/com~apple~CloudDocs"
[ -d "$IC" ] || { echo "no iCloud Drive folder on this Mac"; exit 2; }
D="$IC/uncommon-demo-$$"; T=$(mktemp -d)
cleanup(){ rm -rf "$T"; rm -f "$D/a.txt" "$D/m.txt" "$D/z.txt" "$D/.DS_Store"; rmdir "$D" 2>/dev/null; }
trap cleanup EXIT
mkdir "$D" || exit 2
for f in a m z; do echo "file $f" > "$D/$f.txt"; done
printf 'waiting for iCloud to take m.txt so that it can be evicted '
ok=0; for i in $(seq 1 24); do sleep 5; printf '.'; brctl evict "$D/m.txt" >/dev/null 2>&1; [ "$(stat -f %b "$D/m.txt")" = 0 ] && { ok=1; break; }; done; echo
[ $ok -eq 1 ] || { echo "could not make m.txt iCloud-only (is iCloud Drive signed in and not busy?)"; exit 2; }
for f in a m z; do printf '   %s.txt  flags: %-22s blocks on disk: %s\n' "$f" "$(stat -f %Sf "$D/$f.txt")" "$(stat -f %b "$D/$f.txt")"; done
echo
run(){ # $1 = label, $2 = on|off, then extra rsync arguments
  local label="$1" pol="$2"; shift 2; local dst="$T/dst.$RANDOM"; mkdir "$dst"
  /usr/bin/python3 "$HERE/policy.py" "$pol" "$RSYNC" -a "$@" "$D/" "$dst/" 2> "$T/err"; local rc=$?
  printf '%-44s exit %-3s copied: %s of 3 · z.txt copied: %s\n' "$label" "$rc" "$(ls "$dst" | wc -l | tr -d ' ')" "$([ -f "$dst/z.txt" ] && echo yes || echo no)"
  sed -e "s#$D/##g" -e 's/^/      /' "$T/err" | head -n 2
}
run "downloads refused (what a launchd job gets)" off
find "$D" -flags +dataless -print -prune | cut -c$(( ${#D} + 1 ))- > "$T/skip"       # each path, anchored at the folder
run "refused, iCloud-only files left out"  off --exclude-from="$T/skip"
run "downloads allowed"                    on
printf '   after that run, m.txt  blocks on disk: %s\n' "$(stat -f %b "$D/m.txt")"
