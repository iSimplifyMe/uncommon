#!/bin/bash
# quick-mirror.sh SRC DST — keep DST equal to SRC without writing to the files that did not change.
# For the rsync that ships with macOS, which sets the dates of every file it finds up to date.
#   1. a dry run lists what differs (it writes nothing);
#   2. a second run copies that list and nothing else (--files-from).
# It never deletes. Not on the list by nature: a change of permissions only, a folder's own date,
# a name with a line break. Run a plain `rsync -a` now and then for those (it rewrites every date).
set -u
SRC="${1:?source folder}"; DST="${2:?mirror folder}"; RSYNC="${RSYNC:-rsync}"
SRC="${SRC%/}"; DST="${DST%/}"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
only_gone(){ [ "$1" -eq 23 ] && [ -s "$2" ] && ! grep -qv 'No such file or directory' "$2"; }

"$RSYNC" -a -n --out-format='%n' "$SRC/" "$DST/" > "$W/raw" 2> "$W/err"; rc=$?
# Exit 23 with nothing but "No such file or directory": files went away during the scan. The list is whole.
if [ $rc -ne 0 ] && ! only_gone $rc "$W/err"; then cat "$W/err" >&2; exit $rc; fi

# Keep files and links that still exist, and folders the mirror lacks. A folder that is already there
# differs by its date only, which a list cannot set. Folders go in WITHOUT the trailing slash: with it
# rsync also rewrites the dates of everything directly inside. "./" in front keeps a name that starts
# with # or ; from being read as a comment.
while IFS= read -r l || [ -n "$l" ]; do
  case "$l" in
    ''|./) ;;
    */) if [ ! -d "$DST/${l%/}" ] && [ -d "$SRC/${l%/}" ]; then printf './%s\n' "${l%/}"; fi ;;
    *)  if [ -e "$SRC/$l" ] || [ -L "$SRC/$l" ]; then printf './%s\n' "$l"; fi ;;
  esac
done < "$W/raw" > "$W/list"
total=$(wc -l < "$W/list" | tr -d ' ')
[ "$total" -gt 0 ] || { echo "quick-mirror: nothing to copy"; exit 0; }

# A listed path that is gone when rsync reads the list makes it skip everything that sorts after it,
# so after "No such file or directory" the list is filtered and the copy runs again (at most 5 times).
runs=0
while :; do
  runs=$((runs + 1))
  "$RSYNC" -a --files-from="$W/list" "$SRC/" "$DST/" 2> "$W/err"; rc=$?
  [ $rc -eq 0 ] && break
  if only_gone $rc "$W/err" && [ $runs -lt 5 ]; then
    while IFS= read -r l; do if [ -e "$SRC/${l#./}" ] || [ -L "$SRC/${l#./}" ]; then printf '%s\n' "$l"; fi; done < "$W/list" > "$W/next"
    mv "$W/next" "$W/list"
    [ -s "$W/list" ] || { rc=0; break; }
    continue
  fi
  cat "$W/err" >&2; break
done
echo "quick-mirror: $total listed, $runs copy run(s), exit $rc"
exit $rc
