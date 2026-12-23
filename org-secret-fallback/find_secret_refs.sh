#!/bin/sh
# List every workflow line, on every remote branch, that still reads the named secrets.
#
#   git fetch --all --prune
#   ./find_secret_refs.sh AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
#
# Prints: <branch>  <file>:<line>:<text>
# Also prints lines that say `secrets: inherit`, because such a caller passes every
# secret it can see to the workflow it calls.
# Exit 1 while any reference is left, 0 when there is none, 2 on a usage error.
set -eu

[ $# -ge 1 ] || { echo "usage: $0 SECRET_NAME [SECRET_NAME ...]" >&2; exit 2; }
git rev-parse --git-dir >/dev/null 2>&1 || { echo "$0: run this inside a git clone" >&2; exit 2; }

names=$(printf '%s|' "$@")
names=${names%|}
# the name must end there: AWS_ACCESS_KEY_ID must not match AWS_ACCESS_KEY_ID_OLD
pattern="secrets\\.($names)([^A-Za-z0-9_]|\$)"

found=0
refs=$(git for-each-ref --format='%(refname)' refs/remotes)
[ -n "$refs" ] || { echo "$0: no remote branches here; run git fetch --all first" >&2; exit 2; }

for ref in $refs; do
  case "$ref" in */HEAD) continue ;; esac
  short=${ref#refs/remotes/}
  out=$(git grep -n -E "$pattern" "$ref" -- .github/workflows 2>/dev/null || true)
  if [ -n "$out" ]; then
    found=1
    printf '%s\n' "$out" | sed "s|^$ref:|$short  |"
  fi
  inh=$(git grep -n -E 'secrets:[[:space:]]*inherit' "$ref" -- .github/workflows 2>/dev/null || true)
  if [ -n "$inh" ]; then
    found=1
    printf '%s\n' "$inh" | sed "s|^$ref:|$short  |; s|\$|   <- passes every secret to the called workflow|"
  fi
done

if [ "$found" -eq 0 ]; then
  echo "no workflow on any remote branch reads: $*"
fi
exit "$found"
