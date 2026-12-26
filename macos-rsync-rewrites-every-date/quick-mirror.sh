#!/bin/bash
# quick-mirror.sh SRC DST — keep DST equal to SRC without writing to the files that did not change.
# For the rsync that ships with macOS, which sets the attributes of every file it finds up to date.
#   1. a dry run lists what differs (it writes nothing);
#   2. a second run copies that list and nothing else (--files-from).
# It never deletes. Not carried, by the nature of a list: a change of permissions only, a folder's
# own date, a link whose target changed, a dangling link, a name with a line break in it.
# Run a plain `rsync -a` now and then for those (it rewrites every attribute once).
set -u
SRC="${1:?source folder}"; DST="${2:?mirror folder}"; RSYNC="${RSYNC:-rsync}"
SRC="${SRC%/}"; DST="${DST%/}"
[ -d "$SRC" ] || { echo "quick-mirror: no such source folder: $SRC" >&2; exit 2; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
only_gone(){ [ "$1" -eq 23 ] && [ -s "$2" ] && ! grep -qv 'No such file or directory' "$2"; }

# -8: without it a name with a curly quote, a long dash, an emoji or most non-Latin letters is printed
# as \#ooo codes, names nothing, and would never be copied.
"$RSYNC" -a -n -8 --out-format='%n' "$SRC/" "$DST/" > "$W/raw" 2> "$W/err"; rc=$?
# Exit 23 with nothing but "No such file or directory": files went away during the scan. The list is whole.
# Anything else (an unreadable folder, say): stop and show it; nothing is copied by this run.
if [ $rc -ne 0 ] && ! only_gone $rc "$W/err"; then cat "$W/err" >&2; echo "quick-mirror: the scan failed (exit $rc), nothing copied" >&2; exit $rc; fi

# Keep files and links that still exist, and folders the mirror lacks. A folder that is already there
# differs by its date only, which a list cannot set. Folders go in WITHOUT the trailing slash: with it
# rsync also rewrites the files directly inside. "./" in front keeps a name that starts with # or ;
# from being read as a comment. A dangling link stays off: rsync follows a listed path, fails on it,
# and skips everything that sorts after it.
dangling=0
while IFS= read -r l || [ -n "$l" ]; do
  case "$l" in
    ''|./) ;;
    */) if [ ! -d "$DST/${l%/}" ] && [ -d "$SRC/${l%/}" ]; then printf './%s\n' "${l%/}"; fi ;;
    *)  if [ -e "$SRC/$l" ]; then printf './%s\n' "$l"; elif [ -L "$SRC/$l" ]; then dangling=$((dangling + 1)); fi ;;
  esac
done < "$W/raw" > "$W/list"
total=$(wc -l < "$W/list" | tr -d ' ')
note=""; [ $dangling -gt 0 ] && note=", $dangling dangling link(s) left out"
[ "$total" -gt 0 ] || { echo "quick-mirror: nothing to copy$note"; exit 0; }

# A listed path that is gone when rsync reads the list makes it skip everything that sorts after it,
# so after "No such file or directory" the list is filtered and the copy runs again (at most 5 times).
runs=0
while :; do
  runs=$((runs + 1))
  "$RSYNC" -a --files-from="$W/list" "$SRC/" "$DST/" 2> "$W/err"; rc=$?
  [ $rc -eq 0 ] && break
  if only_gone $rc "$W/err" && [ $runs -lt 5 ]; then
    while IFS= read -r l; do if [ -e "$SRC/${l#./}" ]; then printf '%s\n' "$l"; fi; done < "$W/list" > "$W/next"
    mv "$W/next" "$W/list"
    [ -s "$W/list" ] || { rc=0; break; }
    continue
  fi
  cat "$W/err" >&2; break
done
echo "quick-mirror: $total listed, $runs copy run(s), exit $rc$note"
exit $rc
