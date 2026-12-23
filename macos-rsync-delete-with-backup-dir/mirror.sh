#!/bin/sh
# mirror.sh SRC DST
# Keep DST equal to SRC. What changes or disappears at SRC moves into DST/.deleted-YYYY-MM-DD/ instead of being lost.
# Written for macOS's rsync (openrsync), where --delete removes nothing next to --backup --backup-dir.
# So the delete is its own pass: ask a dry run of plain --delete what it would remove, then move those files here.
#
#   ./mirror.sh ~/Documents/ /Volumes/Backup/Documents
#   MAXDEL=200 ./mirror.sh SRC DST         refuse when more than 200 entries would be set aside (default 5000)
#   RSYNC=/opt/homebrew/bin/rsync ./mirror.sh SRC DST
#
# Limits: a name with a line break in it is not moved; it is counted and reported, and the run exits 1.
#         A folder in SRC that is itself named .deleted-* is not copied.
set -eu
LC_ALL=C; export LC_ALL     # file names are bytes here: sed and grep must not judge them by a locale
[ $# -eq 2 ] || { echo "usage: mirror.sh SRC DST" >&2; exit 2; }
SRC=${1%/}/
DST=${2%/}
R=${RSYNC:-rsync}
MAXDEL=${MAXDEL:-5000}
case "$MAXDEL" in ''|*[!0-9]*) echo "mirror: MAXDEL must be a whole number, got '$MAXDEL'" >&2; exit 2 ;; esac
[ -d "$SRC" ] || { echo "mirror: no such source folder: $SRC" >&2; exit 2; }
aside=".deleted-$(date +%Y-%m-%d)"
mkdir -p "$DST"

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

there() { [ -e "$1" ] || [ -L "$1" ]; }
set_aside() { # set_aside <path below DST>: move it into the dated folder, at the same place in the tree
  to="$DST/$aside/./$1"
  mkdir -p "$(dirname "$to")"
  if there "$to"; then to="$to.$(date +%H%M%S)"; fi   # the same path was set aside earlier today: keep both
  mv -- "$DST/./$1" "$to"
}

# 0. A file that became a folder, or a folder that became a file. rsync 3.x stops on the second without --delete
#    ("could not make way"), and openrsync replaces the first without a backup. So the old one is set aside before
#    the copy. Found without rsync: the folders of one tree that are files in the other, and the reverse.
kinds() { # kinds <tree> <d|f>: every folder (d) or everything else (f) below the tree, dated folders skipped, sorted
  if [ "$2" = d ]; then ( cd "$1" && find . -name '.deleted-*' -prune -o -type d -print | sort )
  else                  ( cd "$1" && find . -name '.deleted-*' -prune -o ! -type d -print | sort ); fi
}
kinds "$SRC" d > "$tmp/a"; kinds "$DST" f > "$tmp/b"; comm -12 "$tmp/a" "$tmp/b" >  "$tmp/swap"
kinds "$SRC" f > "$tmp/a"; kinds "$DST" d > "$tmp/b"; comm -12 "$tmp/a" "$tmp/b" >> "$tmp/swap"
swapped=0
while IFS= read -r p; do
  p=${p#./}
  [ -n "$p" ] || continue
  there "$DST/./$p" || continue
  set_aside "$p"; swapped=$((swapped + 1))
done < "$tmp/swap"

# 1. Copy. The old version of every changed file goes to DST/.deleted-DAY/.
#    --backup is spelled out: on openrsync, --backup-dir without it keeps nothing.
"$R" -a --backup --backup-dir="$aside" --exclude='.deleted-*/' "$SRC" "$DST/"

# 2. Ask what a plain --delete would remove. Without the backup flags, the dry run does say.
#    The listing goes to a file first, so that a failing rsync stops the script instead of hiding behind sed.
#    -8 keeps names with accents as they are; without it they are printed as \#ooo codes and match nothing.
"$R" -a -n -v -8 --delete --exclude='.deleted-*/' "$SRC" "$DST/" > "$tmp/list"
list=$(sed -n 's/^deleting //p' "$tmp/list")
n=$(printf '%s\n' "$list" | grep -c . || true)
if [ "$n" -gt "$MAXDEL" ]; then
  echo "mirror: REFUSED to set aside $n entries the source no longer has (limit $MAXDEL). Look before raising MAXDEL." >&2
  exit 1
fi

# 3. Move them aside ourselves. The listing names a folder after its contents, so files go first.
#    Paths are used as ./path because a name may start with a dash.
files=0; moved=0
while IFS= read -r rel; do
  case "$rel" in
    "")  ;;
    */)  rmdir "$DST/./${rel%/}" 2>/dev/null || true ;;
    *)   files=$((files + 1))
         if there "$DST/./$rel"; then set_aside "$rel"; moved=$((moved + 1)); fi ;;
  esac
done <<EOF
$list
EOF

if [ "$files" -eq 0 ] && [ "$swapped" -eq 0 ]; then echo "mirror: copied; nothing to set aside"; exit 0; fi
echo "mirror: copied; set aside in $DST/$aside: $moved of $files files the source no longer has, $swapped that changed between file and folder"
if [ "$moved" -ne "$files" ]; then
  echo "mirror: $((files - moved)) listed files were not found under $DST (a line break in a name?)" >&2
  exit 1
fi
