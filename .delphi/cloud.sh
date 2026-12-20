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
#     behind its branches and lockfiles.
#   repos, refs: print the GitHub repos under `repos:` (code to change) or `references-git:` (sources
#     to read) in workspace.yml, or a supplied manifest on main. Codex needs GitHub HTTPS URLs.
#   check: runs the workspace's cloud/check.sh if it has one, the project's smoke test of a prepared
#     workspace (no fetching or installing), and exits with its status. In a prebuilt workspace it
#     first runs `refresh`, unless one has succeeded in this container, and fails if it fails.
#   session: the session-start hook (ci/plugins.sh), in a Claude cloud session (CLAUDE_CODE_REMOTE)
#     only: adds the workspace's cloud/env.sh output, if it has one (export lines, such as the PATH of
#     the toolchain versions the project asks for), to $CLAUDE_ENV_FILE so every shell gets them, and
#     tells the agent to attach the code repos, which a session started with only Delphi lacks. If the
#     workspace was prebuilt, it tells the agent to run `check` first. (A background refresh from the
#     hook was tried and gets killed in cloud sessions.)
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
manifest=workspace.yml
case "${1:-}" in
  repos | refs) manifest=${2:-workspace.yml}; [ -f "$manifest" ] || exit 1 ;;
esac
[ -f "$manifest" ] || { [ -n "${1:-}" ] || echo "cloud: no workspace.yml here (on main?); nothing to prepare" >&2; exit 0; }
st=$(git rev-parse --git-dir)/delphi-cloud # prepared: epoch when last prepared; refresh.{log,rc}

repos() { # <section>: owner/name of each GitHub repo under it in workspace.yml
  local adapter
  adapter=$(awk '/^harness:/ {print $2; exit}' "$manifest")
  awk -v sec="$1:" '/^[^[:space:]#]/ { s = ($1 == sec); next } s && /^[[:space:]]+[^[:space:]#]+:/ { print $2 }' "$manifest" |
    while IFS= read -r url; do
      if [ "$adapter" = codex ] && ! [[ $url =~ ^https://github\.com/[a-zA-Z0-9._-]+/[a-zA-Z0-9._-]+$ ]]; then
        echo "cloud: Codex needs plain GitHub HTTPS URLs under $1" >&2
        exit 1
      fi
      case "$url" in
        *github.com[/:]*) echo "$url" | sed -E 's#\.git$##; s#/+$##; s#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#' | tr '[:upper:]' '[:lower:]' ;;
        *) echo "cloud: $url is not on GitHub; left out" >&2 ;;
      esac
    done
}

case "${1:-}" in
  repos) repos repos; exit $? ;;
  refs) repos references-git; exit $? ;;
  check)
    if [ -f "$st/prepared" ] && [ "$(cat "$st/refresh.rc" 2>/dev/null)" != 0 ]; then
      echo "cloud: bringing the prebuilt workspace up to date first (log: $st/refresh.log)" >&2
      bash .delphi/cloud.sh refresh || { echo "cloud: the refresh failed; see $st/refresh.log" >&2 && exit 1; }
    fi
    [ -f cloud/check.sh ] || { echo "cloud: no cloud/check.sh in this workspace; nothing to check" >&2; exit 0; }
    (
      . .delphi/paths.sh
      if [ -f cloud/env.sh ]; then eval "$(bash cloud/env.sh)"; fi
      bash cloud/check.sh
    )
    exit ;;
  session)
    [ "${CLAUDE_CODE_REMOTE:-}" = true ] || exit 0
    if [ -f cloud/env.sh ] && [ -n "${CLAUDE_ENV_FILE:-}" ]; then
      (. .delphi/paths.sh && bash cloud/env.sh) >>"$CLAUDE_ENV_FILE" || echo "cloud: cloud/env.sh failed" >&2
    fi
    list=$(repos repos 2>/dev/null | paste -sd ' ' -)
    [ -z "$list" ] ||
      echo "Cloud session: before other work, attach this workspace's code repos (skip any already attached) with add_repo, access \"push\": $list. If one is refused, relay the reason and carry on without it."
    if [ -f "$st/prepared" ] && [ "$(cat "$st/refresh.rc" 2>/dev/null)" != 0 ]; then
      age=$(( ($(date +%s) - $(cat "$st/prepared")) / 60 ))
      echo "This workspace was prebuilt ${age} min ago. Before using its repos or dependencies, run bash .delphi/cloud.sh check: it brings them up to date first (a few seconds, about a minute if a lockfile changed)."
    fi
    exit 0 ;;
  refresh)
    t=$(date +%s) && mkdir -p "$st" && rm -f "$st/refresh.rc"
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
