#!/usr/bin/env bash
# .delphi/cloud.sh [repos|refs|check|session]: this workspace in a cloud session, for every harness
# (README: Cloud environments). Each harness's cloud tooling builds on it and adds only its own steps.
#   (no argument) prepares the workspace in the container, before the agent starts. A cloud
#     environment's setup script runs it; the provider caches the result per environment, so keep it
#     fast and make it never fail the environment. For `harness: claude-code` it first adds the Delphi
#     plugin marketplace, which cloud sessions skip in project settings. Then it runs setup.sh (repos,
#     worktrees, references, plugins) and the workspace's cloud/setup.sh if it has one: the project's
#     own preparation (system packages, dependencies), inherited from its workspace-inherit/ and run
#     from the root with .delphi/paths.sh's variables set. The workspace's cloud/env.sh exports, if any,
#     also go to /etc/profile.d for login shells. Safe to re-run.
#   repos, refs: print the GitHub repos under `repos:` (code to change) or `references-git:` (sources
#     to read) in workspace.yml, one owner/name (lowercase) a line; other hosts are left out.
#   check: runs the workspace's cloud/check.sh if it has one, the project's smoke test of a prepared
#     workspace (no fetching or installing), and exits with its status.
#   session: the session-start hook (ci/plugins.sh), in a Claude cloud session (CLAUDE_CODE_REMOTE)
#     only: puts the session branch back on its pushed copy when the session made it from another
#     branch's tip (a rebuilt container starts it from ws/<name>, CI's refreshes included) and none of its
#     commits are only local, adds the workspace's cloud/env.sh output, if it has one (export lines, such as the PATH of
#     the toolchain versions the project asks for), to $CLAUDE_ENV_FILE so every shell gets them, and
#     tells the agent to attach the code repos, which a session started with only Delphi lacks.
set -uo pipefail
cd "$(dirname "$0")/.."
[ -f workspace.yml ] || { [ -n "${1:-}" ] || echo "cloud: no workspace.yml here (on main?); nothing to prepare" >&2; exit 0; }

repos() { # <section>: owner/name of each GitHub repo under it in workspace.yml
  awk -v sec="$1:" '/^[^[:space:]#]/ { s = ($1 == sec); next } s && /^[[:space:]]+[^[:space:]#]+:/ { print $2 }' workspace.yml |
    while IFS= read -r url; do
      case "$url" in
        *github.com[/:]*) echo "$url" | sed -E 's#\.git$##; s#/+$##; s#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#' | tr '[:upper:]' '[:lower:]' ;;
        *) echo "cloud: $url is not on GitHub; left out" >&2 ;;
      esac
    done
}

case "${1:-}" in
  repos) repos repos && exit ;;
  refs) repos references-git && exit ;;
  check)
    [ -f cloud/check.sh ] || { echo "cloud: no cloud/check.sh in this workspace; nothing to check" >&2; exit 0; }
    (. .delphi/paths.sh && bash cloud/check.sh)
    exit ;;
  session)
    [ "${CLAUDE_CODE_REMOTE:-}" = true ] || exit 0
    branch=$(git symbolic-ref -q --short HEAD) || branch=
    case "$branch" in
      "" | main | ws/*) ;;
      *) git fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>/dev/null &&
        [ "$(git rev-parse HEAD)" != "$(git rev-parse "origin/$branch")" ] && [ -z "$(git rev-list HEAD --not --remotes)" ] &&
        git reset -q --keep "origin/$branch" &&
        echo "cloud: $branch was started from another branch's tip; put it back on origin/$branch (its commits are all on origin)" ;;
    esac
    if [ -f cloud/env.sh ] && [ -n "${CLAUDE_ENV_FILE:-}" ]; then
      (. .delphi/paths.sh && bash cloud/env.sh) >>"$CLAUDE_ENV_FILE" || echo "cloud: cloud/env.sh failed" >&2
    fi
    list=$(repos repos 2>/dev/null | paste -sd ' ' -)
    [ -n "$list" ] || exit 0
    echo "Cloud session: before other work, attach this workspace's code repos (skip any already attached) with add_repo, access \"push\": $list. If one is refused, relay the reason and carry on without it."
    exit 0 ;;
  "") ;;
  *) echo "usage: .delphi/cloud.sh [repos|refs|check|session]" >&2 && exit 2 ;;
esac

# Claude Code: the repo of the `delphi` marketplace that ci/plugins.sh writes into the workspace's settings
[ "$(awk '/^harness:/ { print $2; exit }' workspace.yml)" = claude-code ] &&
  repo=$(sed -n 's/^ *"repo": "\([^"]*\)".*/\1/p' .claude/settings.json 2>/dev/null | head -n 1) || repo=
if [ -n "$repo" ] && command -v claude >/dev/null; then
  claude plugin marketplace add "$repo" || echo "cloud: could not add the Delphi plugin marketplace" >&2
fi
bash .delphi/setup.sh || echo "cloud: setup.sh failed; continuing" >&2
# cloud/env.sh's exports for login shells too, whose /etc/profile.d (read in name order) can reset them
if [ -f cloud/env.sh ] && [ -w /etc/profile.d ]; then
  (. .delphi/paths.sh && bash cloud/env.sh) >/etc/profile.d/zz-delphi-cloud.sh || echo "cloud: cloud/env.sh failed" >&2
fi
if [ -f cloud/setup.sh ]; then
  (. .delphi/paths.sh && bash cloud/setup.sh) || echo "cloud: cloud/setup.sh failed; continuing" >&2
fi
exit 0
