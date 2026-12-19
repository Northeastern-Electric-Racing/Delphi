#!/bin/bash
# Setup script for a Claude Code cloud environment running Argos workspaces (spike #118). Paste it into
# the environment's Setup script. It starts in the folder holding the session's checkouts (Delphi/),
# runs as root before Claude starts, and the environment caches the result for about two days.
# Provisions what the cloud VM lacks: libpq for scylla-server, the Delphi marketplace (cloud sessions
# skip extraKnownMarketplaces), the workspace (.delphi/setup.sh), and Argos dependencies.
apt-get install -y -q libpq-dev || { apt-get update -q && apt-get install -y -q libpq-dev; } || true
if [ -f Delphi/.delphi/setup.sh ]; then
  if command -v claude; then claude plugin marketplace add Northeastern-Electric-Racing/Delphi || true; fi
  bash Delphi/.delphi/setup.sh || true
  w=Delphi/worktrees/argos/develop
  if [ -d "$w" ]; then
    (cd "$w/angular-client" && npm ci --no-audit --no-fund) &
    (cd "$w/scylla-server" && cargo build --tests) &
    wait
  fi
fi
exit 0
