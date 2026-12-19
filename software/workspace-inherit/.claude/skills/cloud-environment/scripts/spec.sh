#!/usr/bin/env bash
# spec.sh: prints the cloud environment this workspace's project needs, one `key: value` line each:
# name (Delphi <project>), repositories (Delphi and the GitHub repos under `repos:` in workspace.yml,
# as owner/name) and setup_script (one line, the same for every project, that runs .delphi/cloud.sh).
set -euo pipefail
cd "${DELPHI_ROOT:-$(git rev-parse --show-toplevel)}"
[ -f workspace.yml ] || { echo "spec: no workspace.yml here (on main?); switch to a workspace first" >&2 && exit 1; }
gh_repo() { # <url>: owner/name of a GitHub (or GitHub-proxy) URL, lowercase, without .git
  echo "$1" | sed -E 's#\.git$##; s#/+$##; s#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#' | tr '[:upper:]' '[:lower:]'
}
name=$(awk '/^name:/ { print $2; exit }' workspace.yml)
project=$(echo "$name" | awk -F. '{ p = (NF > 1 ? $(NF - 1) : $NF); print toupper(substr(p, 1, 1)) substr(p, 2) }')
repos=$(gh_repo "$(git remote get-url origin)")
while IFS= read -r url; do
  case "$url" in *github.com[/:]*) repos="$repos $(gh_repo "$url")" ;; *) echo "spec: $url is not on GitHub; left out" >&2 ;; esac
done < <(awk '/^[^[:space:]#]/ { s = /^repos:/; next } s && /^[[:space:]]+[^[:space:]#]+:/ { print $2 }' workspace.yml)
echo "name: Delphi $project"
echo "repositories: $repos"
# shellcheck disable=SC2016 # printed for the environment, not expanded here
echo 'setup_script: for d in */; do [ ! -f "$d.delphi/cloud.sh" ] || bash "$d.delphi/cloud.sh"; done; exit 0'
