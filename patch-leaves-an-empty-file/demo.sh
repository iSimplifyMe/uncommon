#!/bin/sh
# What does your patch do with a patch that deletes a file?
# Builds five small cases in a temp folder, applies each three ways, prints one table, removes the folder.
#   ./demo.sh                          the patch on your PATH
#   PATCH=/opt/homebrew/bin/gpatch ./demo.sh
set -u
P=${PATCH:-patch}
command -v "$P" >/dev/null 2>&1 || { echo "patch not found: set PATCH=/path/to/patch"; exit 2; }
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
cd "$T" || exit 1

echo "patch: $("$P" --version 2>&1 | head -1)"
if command -v git >/dev/null 2>&1; then GIT=1; echo "git:   $(git --version)"; else GIT=0; echo "git:   not installed, last column skipped"; fi
echo

# ---- the patches -------------------------------------------------------------------------------------------
printf -- '--- a/gone.txt\n+++ /dev/null\n@@ -1,2 +0,0 @@\n-line one\n-line two\n' > del-git.patch
mkdir mk && ( cd mk && printf 'line one\nline two\n' > gone.txt && diff -u gone.txt /dev/null > ../del-diff.patch )
mkdir -p old/sub new/sub
printf 'same\n' > old/sub/keep.txt; printf 'same\n' > new/sub/keep.txt; printf 'line one\nline two\n' > old/sub/gone.txt
diff -ruN old new > tree.patch
printf -- '--- /dev/null\n+++ b/new.txt\n@@ -0,0 +1,2 @@\n+line one\n+line two\n' > add.patch
printf -- '--- a/pkg/__init__.py\n+++ b/pkg/__init__.py\n@@ -1 +0,0 @@\n-VERSION = 1\n' > empty.patch

# ---- the starting trees ------------------------------------------------------------------------------------
s_gone()  { printf 'line one\nline two\n' > gone.txt; }
s_tree()  { cp -R ../old/sub sub; }
s_added() { printf 'line one\nline two\n' > new.txt; }
s_pkg()   { mkdir pkg && printf 'VERSION = 1\n' > pkg/__init__.py; }

try() { # try <setup> <file to look at> <command...>   -> "what happened to the file, exit N"
  setup=$1; file=$2; shift 2
  rm -rf w; mkdir w
  ( cd w && "$setup" ) || { printf 'setup failed'; return; }
  ( cd w && "$@" ) >/dev/null 2>&1; rc=$?
  if   [ ! -e "w/$file" ]; then what="removed"
  elif [ -s "w/$file" ];   then what="kept with content"
  else                          what="LEFT, 0 bytes"; fi
  printf '%s, exit %s' "$what" "$rc"
}
row() { printf '%-44s | %-21s | %-21s | %s\n' "$1" "$2" "$3" "$4"; }
git_try() { if [ "$GIT" = 1 ]; then try "$@"; else printf -- '-'; fi; }

row "the patch" "patch" "patch -E" "git apply"
row "--------------------------------------------" "---------------------" "---------------------" "---------------------"
row "deletes a file (+++ /dev/null, git style)" \
  "$(try s_gone gone.txt "$P" -p1 -i ../del-git.patch)" \
  "$(try s_gone gone.txt "$P" -E -p1 -i ../del-git.patch)" \
  "$(git_try s_gone gone.txt git apply ../del-git.patch)"
row "deletes a file (diff -u file /dev/null)" \
  "$(try s_gone gone.txt "$P" -p0 -i ../del-diff.patch)" \
  "$(try s_gone gone.txt "$P" -E -p0 -i ../del-diff.patch)" \
  "$(git_try s_gone gone.txt git apply -p0 ../del-diff.patch)"
row "tree diff, file only on the old side (-ruN)" \
  "$(try s_tree sub/gone.txt "$P" -p1 -i ../tree.patch)" \
  "$(try s_tree sub/gone.txt "$P" -E -p1 -i ../tree.patch)" \
  "$(git_try s_tree sub/gone.txt git apply -p1 ../tree.patch)"
row "undo (-R) of a patch that created the file" \
  "$(try s_added new.txt "$P" -R -p1 -i ../add.patch)" \
  "$(try s_added new.txt "$P" -R -E -p1 -i ../add.patch)" \
  "$(git_try s_added new.txt git apply -R ../add.patch)"
row "empties a file ON PURPOSE (it should stay)" \
  "$(try s_pkg pkg/__init__.py "$P" -p1 -i ../empty.patch)" \
  "$(try s_pkg pkg/__init__.py "$P" -E -p1 -i ../empty.patch)" \
  "$(git_try s_pkg pkg/__init__.py git apply ../empty.patch)"

echo
echo "Rows 1 to 3: a file the patch deletes should end as 'removed'."
echo "Row 5: a file the patch only empties should end as 'LEFT, 0 bytes'."
