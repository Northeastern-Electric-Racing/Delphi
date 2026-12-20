#!/usr/bin/env bash
# Install script and Start skill for a dedicated Delphi checkout in Codex Cloud.
set -euo pipefail
cd "$(dirname "$0")/.."
die() { echo "codex-cloud: $*" >&2; exit 1; }
[ "$#" = 2 ] || die "usage: codex-cloud.sh install|start <workspace>"
name=$2
case "$name" in '' | [-.]* | *[!a-z0-9.-]*) die "bad workspace name" ;; esac
case "$1" in
  install)
    if [ ! -f workspace.yml ]; then
      [ -d software ] && [ -z "$(git status --porcelain)" ] || die "use a clean, dedicated Delphi checkout"
      ref=ws/$name
      git fetch origin "refs/heads/$ref:refs/remotes/origin/$ref"
      git cat-file -e "origin/$ref:.delphi/codex-cloud.sh" || die "wait for workspace sync"
      if git show-ref --verify --quiet "refs/heads/$ref"; then
        git switch "$ref"
        git merge --ff-only "origin/$ref"
      else
        git switch -c "$ref" "origin/$ref"
      fi
      [ "$(git rev-parse HEAD)" = "$(git rev-parse "origin/$ref")" ] || die "workspace has local commits"
      exec bash .delphi/codex-cloud.sh install "$name"
    fi ;;
  start) ;;
  *) die "expected install or start" ;;
esac
[ -f workspace.yml ] && [ "$(awk '/^name:/ {print $2}' workspace.yml)" = "$name" ] &&
  [ "$(awk '/^harness:/ {print $2}' workspace.yml)" = codex ] || die "expected Codex workspace $name"
links=$(awk -f .delphi/workspaces.awk workspace.yml)
[[ -z $links || $links =~ ^link\ main\ [0-9]+$ ]] || die "only links to main are supported"
for section in repos refs; do bash .delphi/cloud.sh "$section" >/dev/null; done
for file in AGENTS.md .agents/skills/new-worktree/SKILL.md; do [ -s "$file" ] || die "missing $file"; done

# A published snapshot can include a successful refresh marker from setup. Refresh explicitly
# on each Start skill invocation, then let check reuse the result from this invocation.
DELPHI_CLOUD_STRICT=1 bash .delphi/cloud.sh refresh || die "preparation failed; see $(git rev-parse --git-dir)/delphi-cloud/refresh.log"
if [ -n "$links" ]; then
  [ -d workspaces/main/.git ] && [ "$(git -C workspaces/main branch --show-current)" = main ] ||
    die "missing Delphi main checkout"
fi
bash .delphi/cloud.sh check
echo "Codex workspace $name ready at $(git rev-parse --short HEAD)"
