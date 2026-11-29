#!/usr/bin/env bash
# live-diff.sh <folder>: clone ops-scripts/<folder>'s live Apps Script project (the scriptId in its .clasp.json) into a
# temporary folder and diff each file against worktrees/ops-scripts/main/<folder>. clasp names .gs files .js on
# clone, so files match by name without extension. Prints `same as main` or the diffs; exits 1 when they differ.
set -euo pipefail
usage="usage: live-diff.sh <folder>"
folder=${1:?$usage}
# shellcheck source=/dev/null
source "${DELPHI_ROOT:?unset: start the session at the workspace root}/.delphi/paths.sh"
local_dir=$DELPHI_WORKTREES/ops-scripts/main/$folder
[ -f "$local_dir/.clasp.json" ] || { echo "live-diff: no $local_dir/.clasp.json (run .delphi/setup.sh, or check the folder name)" >&2; exit 1; }
id=$(sed -n 's/.*"scriptId"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$local_dir/.clasp.json")
[ -n "$id" ] || { echo "live-diff: no scriptId in $local_dir/.clasp.json" >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
(cd "$tmp" && clasp clone "$id" >/dev/null) || { echo "live-diff: clasp clone failed (logged in as the script's owner?)" >&2; exit 1; }
differ=0
for live in "$tmp"/*; do
  name=$(basename "$live")
  [ "$name" != .clasp.json ] || continue
  base=${name%.*}
  match=""
  for f in "$local_dir/$name" "$local_dir/$base.gs" "$local_dir/$base.js"; do
    [ ! -f "$f" ] || { match=$f; break; }
  done
  if [ -z "$match" ]; then
    echo "only live: $name"; differ=1
  elif ! diff -u --label "main/$folder/$(basename "$match")" --label "live/$name" "$match" "$live"; then
    differ=1
  fi
done
for f in "$local_dir"/*.gs "$local_dir"/*.js "$local_dir"/*.html "$local_dir"/appsscript.json; do
  [ -f "$f" ] || continue
  name=$(basename "$f")
  base=${name%.*}
  [ -f "$tmp/$name" ] || [ -f "$tmp/$base.js" ] || [ -f "$tmp/$base.gs" ] || { echo "only main: $name"; differ=1; }
done
[ "$differ" = 1 ] || echo "same as main"
exit "$differ"
