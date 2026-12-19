#!/usr/bin/env bash
# cloud/setup.sh: Argos's preparation for a cloud session, run by .delphi/cloud.sh from the workspace
# root after setup.sh, as root, before the agent starts; the environment caches the result. Installs
# libpq (Diesel links it for scylla-server) and warms the npm and cargo caches from develop, so a new
# branch worktree installs and builds without downloading. Building stays per worktree.
set -uo pipefail
apt-get install -y -q libpq-dev || { apt-get update -q && apt-get install -y -q libpq-dev; } || true
w=$DELPHI_WORKTREES/argos/develop
[ -d "$w" ] || exit 0
eval "$(bash cloud/env.sh)" # the Node version Argos asks for, as every session's shells get it
(cd "$w/angular-client" && npm ci --no-audit --no-fund) &
(cd "$w/scylla-server" && cargo fetch) &
wait
