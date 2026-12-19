#!/usr/bin/env bash
# cloud/check.sh: Argos's smoke test of a prepared cloud workspace, run by `.delphi/cloud.sh check`
# from the workspace root, for any harness. Fetches and installs nothing; fails on what setup missed.
set -euo pipefail
w=$DELPHI_WORKTREES/argos/develop
test -f "$w/.git" || { echo "check: no develop worktree at $w" >&2 && exit 1; }
want=$(cat "$w/angular-client/.nvmrc")
have=$(node -p 'process.versions.node.split(".")[0]')
[ "$have" -ge "${want%%.*}" ] || echo "check: Node $have here; Argos asks for $want (angular-client/.nvmrc)" >&2
(cd "$w/angular-client" && ./node_modules/.bin/prettier --check src/main.ts >/dev/null)
command -v cargo >/dev/null || { echo "check: cargo missing" >&2 && exit 1; }
git -C "$w" rev-parse --short HEAD
