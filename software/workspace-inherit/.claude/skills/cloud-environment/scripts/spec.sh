#!/usr/bin/env bash
# spec.sh: prints the cloud environment this workspace's project needs, one `key: value` line each:
# name (Delphi <project>), repositories (Delphi and the GitHub repos under `repos:` in workspace.yml,
# as owner/name) and setup_script (one line, the same for every project, that runs .delphi/cloud.sh).
# spec.sh <owner/name>...: given an existing environment's repositories, prints instead what changed:
# `add: ...` and `remove: ...` (each only when not empty), or `current` when they already match.
set -euo pipefail
cd "${DELPHI_ROOT:-$(git rev-parse --show-toplevel)}"
[ -f workspace.yml ] || { echo "spec: no workspace.yml here (on main?); switch to a workspace first" >&2 && exit 1; }
gh_repo() { # <url>: owner/name of Delphi's GitHub (or GitHub-proxy) URL, lowercase, without .git
  echo "$1" | sed -E 's#\.git$##; s#/+$##; s#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#' | tr '[:upper:]' '[:lower:]'
}
name=$(awk '/^name:/ { print $2; exit }' workspace.yml)
project=$(echo "$name" | awk -F. '{ p = (NF > 1 ? $(NF - 1) : $NF); print toupper(substr(p, 1, 1)) substr(p, 2) }')
repos="$(gh_repo "$(git remote get-url origin)") $(bash .delphi/cloud.sh repos | paste -sd ' ' -)"
if [ "$#" -gt 0 ]; then
  have=$(printf '%s\n' "$@" | tr '[:upper:]' '[:lower:]' | sort -u) want=$(tr ' ' '\n' <<<"$repos" | sort -u)
  add=$(comm -13 <(echo "$have") <(echo "$want") | paste -sd ' ' -)
  remove=$(comm -23 <(echo "$have") <(echo "$want") | paste -sd ' ' -)
  [ -z "$add" ] || echo "add: $add"
  [ -z "$remove" ] || echo "remove: $remove"
  [ -n "$add$remove" ] || echo current
  exit 0
fi
echo "name: Delphi $project"
echo "repositories: $repos"
# shellcheck disable=SC2016 # printed for the environment, not expanded here
echo 'setup_script: for d in */; do [ ! -f "$d.delphi/cloud.sh" ] || bash "$d.delphi/cloud.sh"; done; exit 0'
