#!/bin/bash
# copy-list.sh SRC DST LIST — rsync --files-from that survives a listed file being gone.
# LIST holds one path per line, relative to SRC. On macOS a listed path that does not exist when
# rsync reads the list makes it skip every path that sorts after it. So: drop what is gone, copy,
# and if rsync still reports only "No such file or directory" (a file went away in between), do
# it again. A dangling link is left out and counted: rsync follows a listed path and fails on it
# the same way (a plain `rsync -a` of the folder copies such a link).
set -u
SRC="${1:?source folder}"; DST="${2:?destination folder}"; LIST="${3:?list file}"
RSYNC="${RSYNC:-rsync}"; SRC="${SRC%/}"; DST="${DST%/}"
[ -d "$SRC" ] || { echo "copy-list: no such source folder: $SRC" >&2; exit 2; }
[ -f "$LIST" ] && [ -r "$LIST" ] || { echo "copy-list: cannot read the list: $LIST" >&2; exit 2; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
# "./" in front of every path (a name that starts with # or ; is a comment otherwise); a CR at the end of a line goes.
tr -d '\r' < "$LIST" | sed -e '/^$/d' -e 's#^\./##' -e 's#^#./#' > "$W/list"
runs=0; gone=0; dangling=0; rc=0
while :; do
  while IFS= read -r p || [ -n "$p" ]; do
    if [ -e "$SRC/${p#./}" ]; then printf '%s\n' "$p"
    elif [ -L "$SRC/${p#./}" ]; then dangling=$((dangling + 1))
    else gone=$((gone + 1)); fi
  done < "$W/list" > "$W/next"
  mv "$W/next" "$W/list"
  [ -s "$W/list" ] || break
  runs=$((runs + 1))
  "$RSYNC" -a --files-from="$W/list" "$SRC/" "$DST/" 2> "$W/err"; rc=$?
  [ $rc -eq 0 ] && break
  # only "No such file or directory", and not the fifth time: filter and go again
  if [ $rc -eq 23 ] && [ $runs -lt 5 ] && ! grep -qv 'No such file or directory' "$W/err"; then continue; fi
  cat "$W/err" >&2; break
done
echo "copy-list: $runs run(s), $gone listed path(s) gone, $dangling dangling link(s) left out, exit $rc"
exit $rc
