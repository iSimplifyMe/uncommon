#!/bin/sh
# What does your rsync do with --delete next to --backup and --backup-dir?
# Builds a source and a mirror in a temp folder. For each set of flags: copy, then delete two files and
# change one at the source, copy again with the same flags, and look at the mirror. Removes the folder.
#   ./demo.sh                              the rsync on your PATH
#   RSYNC=/opt/homebrew/bin/rsync ./demo.sh
set -u
R=${RSYNC:-rsync}
command -v "$R" >/dev/null 2>&1 || { echo "rsync not found: set RSYNC=/path/to/rsync"; exit 2; }
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
cd "$T" || exit 1

"$R" --version 2>&1 | head -2
echo

fresh() {
  rm -rf src dst bak; mkdir -p src/sub dst bak
  echo one > src/keep; echo two > src/gone; echo three > "src/sub/gone two.txt"; echo four > src/sub/stay
}
row() { printf '%-40s | %-26s | %-22s | %s\n' "$1" "$2" "$3" "$4"; }
try() { # try <label> <rsync flags...>
  label=$1; shift
  fresh
  "$R" -a "$@" src/ dst/ > /dev/null 2>&1
  rm src/gone "src/sub/gone two.txt"; echo CHANGED > src/keep
  "$R" -a "$@" src/ dst/ > out.txt 2>&1; rc=$?
  still=0; [ -e dst/gone ] && still=$((still + 1)); [ -e "dst/sub/gone two.txt" ] && still=$((still + 1))
  if   [ "$still" -gt 0 ];  then deleted="STILL THERE ($still of 2)"
  elif [ -e bak/gone ];     then deleted="moved to the backup dir"
  elif [ -e "dst/gone~" ];  then deleted="renamed to name~"
  else                           deleted="removed"; fi
  if   [ -e bak/keep ];     then old="in the backup dir"
  elif [ -e "dst/keep~" ];  then old="kept as keep~"
  else                           old="NOT KEPT"; fi
  row "$label" "$deleted" "$old" "$rc"
}

row "flags (after -a)" "the 2 deleted files" "old copy of changed" "exit"
row "----------------------------------------" "--------------------------" "----------------------" "----"
try "--delete"                                --delete
try "--delete --backup --backup-dir=DIR"      --delete --backup --backup-dir="$T/bak"
try "--delete --backup-dir=DIR"               --delete --backup-dir="$T/bak"
try "--delete --backup"                       --delete --backup
try "--delete-after --backup --backup-dir=DIR" --delete-after --backup --backup-dir="$T/bak"

echo
fresh; "$R" -a src/ dst/ > /dev/null 2>&1; rm src/gone "src/sub/gone two.txt"; echo CHANGED > src/keep
printf 'lines that say "deleting", -v with the pair (real run):   %s\n' \
  "$("$R" -a -v --delete --backup --backup-dir="$T/bak" src/ dst/ 2>&1 | grep -c '^deleting ')"
fresh; "$R" -a src/ dst/ > /dev/null 2>&1; rm src/gone "src/sub/gone two.txt"; echo CHANGED > src/keep
printf 'lines that say "deleting", dry run with the pair:          %s\n' \
  "$("$R" -a -n -v --delete --backup --backup-dir="$T/bak" src/ dst/ 2>&1 | grep -c '^deleting ')"
printf 'lines that say "deleting", dry run of plain --delete:      %s\n' \
  "$("$R" -a -n -v --delete src/ dst/ 2>&1 | grep -c '^deleting ')"
"$R" -a --delete --backup src/ dst/ > /dev/null 2>&1
printf 'a file renamed by --delete --backup (mode, date, name):    %s\n' \
  "$(ls -l dst | awk '$NF == "gone~" {print $1, $6, $7, $8, $NF}')"
