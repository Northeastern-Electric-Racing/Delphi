#!/usr/bin/env bash
# .delphi/cloud.sh [repos|refs|check|session|refresh]: this workspace in a cloud session, for every harness
# (README: Cloud environments). Each harness's cloud tooling builds on it and adds only its own steps.
#   (no argument) prepares the workspace in the container, before the agent starts. A cloud
#     environment's setup script runs it; the provider caches the result per environment, so keep it
#     fast and make it never fail the environment. For `harness: claude-code` it first adds the Delphi
#     plugin marketplace, which cloud sessions skip in project settings. Then it runs setup.sh (repos,
#     worktrees, references, plugins) and the workspace's cloud/setup.sh if it has one: the project's
#     own preparation (system packages, dependencies), inherited from its workspace-inherit/ and run
#     from the root with .delphi/paths.sh's variables set. The workspace's cloud/env.sh exports, if any,
#     also go to /etc/profile.d for login shells. Safe to re-run, so it also brings a prebuilt
#     workspace up to date: cloud/setup.sh should skip what is current. Records when it finished.
#   refresh: the same, logged, for a session started from a prebuilt (cached) workspace that may be
#     behind its branches and lockfiles; `session` starts it in the background.
#   repos, refs: print the GitHub repos under `repos:` (code to change) or `references-git:` (sources
#     to read) in workspace.yml, one owner/name (lowercase) a line; other hosts are left out.
#   check: runs the workspace's cloud/check.sh if it has one, the project's smoke test of a prepared
#     workspace (no fetching or installing), and exits with its status. It first waits for a running
#     refresh, and fails if the last one did.
#   session: the session-start hook (ci/plugins.sh), in a Claude cloud session (CLAUDE_CODE_REMOTE)
#     only: adds the workspace's cloud/env.sh output, if it has one (export lines, such as the PATH of
#     the toolchain versions the project asks for), to $CLAUDE_ENV_FILE so every shell gets them, and
#     tells the agent to attach the code repos, which a session started with only Delphi lacks. If the
#     workspace was prebuilt, it starts `refresh` in the background and says so.
set -uo pipefail
cd "$(dirname "$0")/.."
[ -f workspace.yml ] || { [ -n "${1:-}" ] || echo "cloud: no workspace.yml here (on main?); nothing to prepare" >&2; exit 0; }
st=$(git rev-parse --git-dir)/delphi-cloud # prepared: epoch when last prepared; refresh.{pid,log,rc}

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
    if [ -f "$st/refresh.pid" ] && kill -0 "$(cat "$st/refresh.pid")" 2>/dev/null; then
      echo "cloud: waiting for the refresh (log: $st/refresh.log)" >&2
      while kill -0 "$(cat "$st/refresh.pid")" 2>/dev/null; do sleep 2; done
    fi
    [ "$(cat "$st/refresh.rc" 2>/dev/null || echo 0)" = 0 ] ||
      { echo "cloud: the refresh failed; see $st/refresh.log, or run bash .delphi/cloud.sh refresh" >&2 && exit 1; }
    [ -f cloud/check.sh ] || { echo "cloud: no cloud/check.sh in this workspace; nothing to check" >&2; exit 0; }
    (. .delphi/paths.sh && bash cloud/check.sh)
    exit ;;
  session)
    [ "${CLAUDE_CODE_REMOTE:-}" = true ] || exit 0
    if [ -f cloud/env.sh ] && [ -n "${CLAUDE_ENV_FILE:-}" ]; then
      (. .delphi/paths.sh && bash cloud/env.sh) >>"$CLAUDE_ENV_FILE" || echo "cloud: cloud/env.sh failed" >&2
    fi
    list=$(repos repos 2>/dev/null | paste -sd ' ' -)
    [ -z "$list" ] ||
      echo "Cloud session: before other work, attach this workspace's code repos (skip any already attached) with add_repo, access \"push\": $list. If one is refused, relay the reason and carry on without it."
    if [ -f "$st/prepared" ] && [ ! -f "$st/refresh.pid" ]; then
      age=$(( ($(date +%s) - $(cat "$st/prepared")) / 60 ))
      setsid nohup bash .delphi/cloud.sh refresh </dev/null >/dev/null 2>&1 &
      echo $! >"$st/refresh.pid"
      echo "This workspace was prebuilt ${age} min ago; it is being brought up to date in the background (log: $st/refresh.log). Run bash .delphi/cloud.sh check before using its repos or dependencies: it waits for that."
    fi
    exit 0 ;;
  refresh)
    t=$(date +%s) && mkdir -p "$st"
    DELPHI_CLOUD_REFRESH=1 bash .delphi/cloud.sh >"$st/refresh.log" 2>&1
    echo "$?" >"$st/refresh.rc" && echo "cloud: refreshed in $(( $(date +%s) - t ))s" >>"$st/refresh.log"
    exit "$(cat "$st/refresh.rc")" ;;
  "") ;;
  *) echo "usage: .delphi/cloud.sh [repos|refs|check|session|refresh]" >&2 && exit 2 ;;
esac

# Claude Code: the repo of the `delphi` marketplace that ci/plugins.sh writes into the workspace's settings
[ "$(awk '/^harness:/ { print $2; exit }' workspace.yml)" = claude-code ] &&
  repo=$(sed -n 's/^ *"repo": "\([^"]*\)".*/\1/p' .claude/settings.json 2>/dev/null | head -n 1) || repo=
if [ -n "$repo" ] && command -v claude >/dev/null; then
  claude plugin marketplace add "$repo" || echo "cloud: could not add the Delphi plugin marketplace" >&2
fi
rc=0
bash .delphi/setup.sh || { echo "cloud: setup.sh failed; continuing" >&2 && rc=1; }
# cloud/env.sh's exports for login shells too, whose /etc/profile.d (read in name order) can reset them
if [ -f cloud/env.sh ] && [ -w /etc/profile.d ]; then
  (. .delphi/paths.sh && bash cloud/env.sh) >/etc/profile.d/zz-delphi-cloud.sh || echo "cloud: cloud/env.sh failed" >&2
fi
if [ -f cloud/setup.sh ]; then
  (. .delphi/paths.sh && bash cloud/setup.sh) || { echo "cloud: cloud/setup.sh failed; continuing" >&2 && rc=1; }
fi
mkdir -p "$st" && date +%s >"$st/prepared"
[ -n "${DELPHI_CLOUD_REFRESH:-}" ] || rc=0 # an environment's setup script must not fail
exit "$rc"
