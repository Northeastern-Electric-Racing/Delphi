#!/usr/bin/env bash
# .delphi/cloud.sh: prepares this workspace in a cloud session's container, before the agent starts.
# A cloud environment's setup script runs it (README: Cloud environments); the provider caches the
# result per environment, so keep it fast and make it never fail the environment. It adds the Delphi
# plugin marketplace where the harness skips the project settings that declare it, runs setup.sh
# (repos, worktrees, references, plugins), then the workspace's cloud/setup.sh if it has one: the
# project's own preparation (system packages, dependencies), inherited from its workspace-inherit/
# and run from the root with .delphi/paths.sh's variables set. Safe to re-run.
set -uo pipefail
cd "$(dirname "$0")/.."
[ -f workspace.yml ] || { echo "cloud: no workspace.yml here (on main?); nothing to prepare" >&2 && exit 0; }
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
