#!/usr/bin/env bash
# cloud/setup.sh: Argos's preparation for a cloud session, run by .delphi/cloud.sh from the workspace
# root after setup.sh, as root, before the agent starts (the environment caches the result), and again
# by `cloud.sh refresh` in a session started from that cache. Installs libpq (Diesel links it for
# scylla-server), fast-forwards the develop worktree, and installs develop's npm dependencies when its
# lockfile or Node major version changed since the last install (node_modules/.delphi-lock), warming the npm and
# cargo caches so a new branch worktree installs and builds without downloading. Building stays per
# worktree. Fails if a step other than the fast-forward does, so a refresh can say so.
set -uo pipefail
rc=0
dpkg -s libpq-dev >/dev/null 2>&1 ||
  apt-get install -y -q libpq-dev || { apt-get update -q && apt-get install -y -q libpq-dev; } || rc=1
w=$DELPHI_WORKTREES/argos/develop
[ -d "$w" ] || exit "$rc"
# a develop that can't be fast-forwarded (no access yet, local changes) still works, just older
git -C "$w" pull -q --ff-only </dev/null || echo "cloud/setup: could not fast-forward $w; using it as is" >&2
eval "$(bash cloud/env.sh)" # the Node version Argos asks for, as every session's shells get it
lock() { echo "$(git -C "$w" hash-object angular-client/package-lock.json) node$(node -p "process.versions.node.split('.')[0]")"; }
(cd "$w/angular-client" && [ "$(cat node_modules/.delphi-lock 2>/dev/null)" = "$(lock)" ] ||
  { npm ci --no-audit --no-fund && lock >node_modules/.delphi-lock; }) &
npm=$!
(cd "$w/scylla-server" && cargo fetch) || rc=1
wait "$npm" || rc=1
exit "$rc"
