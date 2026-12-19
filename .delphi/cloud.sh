#!/usr/bin/env bash
# .delphi/cloud.sh [repos|session]: this workspace in a cloud session (README: Cloud environments).
#   (no argument) prepares the workspace in the container, before the agent starts. A cloud
#     environment's setup script runs it; the provider caches the result per environment, so keep it
#     fast and make it never fail the environment. It adds the Delphi plugin marketplace where the
#     harness skips the project settings that declare it, runs setup.sh (repos, worktrees, references,
#     plugins), then the workspace's cloud/setup.sh if it has one: the project's own preparation
#     (system packages, dependencies), inherited from its workspace-inherit/ and run from the root with
#     .delphi/paths.sh's variables set. Safe to re-run.
#   repos: prints the GitHub repos under `repos:` in workspace.yml, one owner/name (lowercase) a line.
#   session: the session-start hook's note (ci/plugins.sh): in a cloud session (CLAUDE_CODE_REMOTE),
#     tells the agent to attach those repos, which a session started with only Delphi lacks; else nothing.
set -uo pipefail
cd "$(dirname "$0")/.."
[ -f workspace.yml ] || { [ -n "${1:-}" ] || echo "cloud: no workspace.yml here (on main?); nothing to prepare" >&2; exit 0; }

repos() {
  awk '/^[^[:space:]#]/ { s = /^repos:/; next } s && /^[[:space:]]+[^[:space:]#]+:/ { print $2 }' workspace.yml |
    while IFS= read -r url; do
      case "$url" in
        *github.com[/:]*) echo "$url" | sed -E 's#\.git$##; s#/+$##; s#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#' | tr '[:upper:]' '[:lower:]' ;;
        *) echo "cloud: $url is not on GitHub; left out" >&2 ;;
      esac
    done
}

case "${1:-}" in
  repos) repos && exit ;;
  session)
    [ "${CLAUDE_CODE_REMOTE:-}" = true ] || exit 0
    list=$(repos 2>/dev/null | paste -sd ' ' -)
    [ -n "$list" ] || exit 0
    echo "Cloud session: before other work, attach this workspace's code repos (skip any already attached) with add_repo, access \"push\": $list. If one is refused, relay the reason and carry on without it."
    exit 0 ;;
  "") ;;
  *) echo "usage: .delphi/cloud.sh [repos|session]" >&2 && exit 2 ;;
esac

# The repo of the `delphi` marketplace that ci/plugins.sh writes into the workspace's settings, if any
repo=$(sed -n 's/^ *"repo": "\([^"]*\)".*/\1/p' .claude/settings.json 2>/dev/null | head -n 1)
if [ -n "$repo" ] && command -v claude >/dev/null; then
  claude plugin marketplace add "$repo" || echo "cloud: could not add the Delphi plugin marketplace" >&2
fi
bash .delphi/setup.sh || echo "cloud: setup.sh failed; continuing" >&2
if [ -f cloud/setup.sh ]; then
  (. .delphi/paths.sh && bash cloud/setup.sh) || echo "cloud: cloud/setup.sh failed; continuing" >&2
fi
exit 0
