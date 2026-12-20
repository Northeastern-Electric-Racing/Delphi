#!/usr/bin/env bash
# spec.sh: prints the cloud environment this workspace's project needs, one `key: value` line each:
# name (Delphi <project>), repositories (Delphi and the GitHub repos under `repos:` in workspace.yml,
# as owner/name) and setup_script (one line, the same for every project, that runs .delphi/cloud.sh).
# For Codex include the reference repos and print the Install script and Start skill separately.
# --workspace <name> reads a Codex workspace on main without switching the caller.
# spec.sh <owner/name>...: given an existing environment's repositories, prints instead what changed:
# `add: ...` and `remove: ...` (each only when not empty), or `current` when they already match.
set -euo pipefail
cd "${DELPHI_ROOT:-$(git rev-parse --show-toplevel)}"
manifest=workspace.yml
if [ "${1:-}" = --workspace ]; then
  folder=$(bash .delphi/names.sh | awk -v name="${2:?missing workspace}" '$1 == name {print $2}')
  if [ -z "$folder" ] || ! grep -Eq '^harness: +codex( |$)' "$folder/workspace.yml"; then
    echo "spec: expected an existing Codex workspace" >&2; exit 1
  fi
  manifest=$folder/workspace.yml
  shift 2
fi
[ -f "$manifest" ] || { echo "spec: no workspace manifest" >&2; exit 1; }
gh_repo() { # <url>: owner/name of Delphi's GitHub (or GitHub-proxy) URL, lowercase, without .git
  echo "$1" | sed -E 's#\.git$##; s#/+$##; s#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#' | tr '[:upper:]' '[:lower:]'
}
name=$(awk '/^name:/ { print $2; exit }' "$manifest")
adapter=$(awk '/^harness:/ { print $2; exit }' "$manifest")
project=$(echo "$name" | awk -F. '{ p = (NF > 1 ? $(NF - 1) : $NF); print toupper(substr(p, 1, 1)) substr(p, 2) }')
repos=$(gh_repo "$(git remote get-url origin)")
code=$(bash .delphi/cloud.sh repos "$manifest" | paste -sd ' ' -)
repos=$repos${code:+ $code}
if [ "$adapter" = codex ]; then
  links=$(awk -f .delphi/workspaces.awk "$manifest")
  [[ -z $links || $links =~ ^link\ main\ [0-9]+$ ]] || { echo "spec: only links to main are supported" >&2; exit 1; }
  refs=$(bash .delphi/cloud.sh refs "$manifest" | paste -sd ' ' -)
  repos=$repos${refs:+ $refs}
fi
if [ "$#" -gt 0 ]; then
  have=$(printf '%s\n' "$@" | tr '[:upper:]' '[:lower:]' | sort -u) want=$(tr ' ' '\n' <<<"$repos" | sort -u)
  add=$(comm -13 <(echo "$have") <(echo "$want") | paste -sd ' ' -)
  remove=$(comm -23 <(echo "$have") <(echo "$want") | paste -sd ' ' -)
  [ -z "$add" ] || echo "add: $add"
  [ -z "$remove" ] || echo "remove: $remove"
  [ -n "$add$remove" ] || echo current
  exit 0
fi
if [ "$adapter" = codex ]; then
  echo "name: Delphi $name"
  echo "repositories: $repos"
  echo "install_script: bash .delphi/codex-cloud.sh install $name"
  echo "start_skill: From the Delphi root, read AGENTS.md and run bash .delphi/codex-cloud.sh start $name before working. Stop and report any failure."
  exit 0
fi
echo "name: Delphi $project"
echo "repositories: $repos"
# shellcheck disable=SC2016 # printed for the environment, not expanded here
echo 'setup_script: for d in */; do [ ! -f "$d.delphi/cloud.sh" ] || bash "$d.delphi/cloud.sh"; done; exit 0'
