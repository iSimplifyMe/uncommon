#!/bin/bash
# copy-list.sh SRC DST LIST — rsync --files-from that survives a listed file being gone.
# LIST holds one path per line, relative to SRC. On macOS a path that does not exist when
# rsync reads the list ends the list there. So: drop what is gone, copy, and if rsync still
# reports only "No such file or directory" (a file went away in between), do it again.
set -u
SRC="${1:?source folder}"; DST="${2:?destination folder}"; LIST="${3:?list file}"
RSYNC="${RSYNC:-rsync}"; SRC="${SRC%/}"; DST="${DST%/}"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
cp "$LIST" "$W/list"; runs=0; gone=0
while :; do
  while IFS= read -r p || [ -n "$p" ]; do
    if [ -e "$SRC/$p" ] || [ -L "$SRC/$p" ]; then printf '%s\n' "$p"; else gone=$((gone + 1)); fi
  done < "$W/list" > "$W/next"
  mv "$W/next" "$W/list"
  [ -s "$W/list" ] || { rc=0; break; }
  runs=$((runs + 1))
  "$RSYNC" -a --files-from="$W/list" "$SRC/" "$DST/" 2> "$W/err"; rc=$?
  [ $rc -eq 0 ] && break
  # only "No such file or directory", and not the fifth time: filter and go again
  if [ $rc -eq 23 ] && [ $runs -lt 5 ] && ! grep -qv 'No such file or directory' "$W/err"; then continue; fi
  cat "$W/err" >&2; break
done
echo "copy-list: $runs run(s), $gone listed path(s) gone, exit $rc"
exit $rc
