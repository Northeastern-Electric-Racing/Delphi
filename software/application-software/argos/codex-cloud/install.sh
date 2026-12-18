#!/usr/bin/env bash
# Keep the reference checkout clean. Warm the npm cache for future ticket worktrees.
set -euo pipefail
test "$(node -p 'process.versions.node.split(".")[0]')" = 24
client=$(bash .delphi/new-worktree.sh argos throwaway-cloud origin/develop)
git -C "$client" diff --quiet HEAD --
git -C "$client" merge --ff-only origin/develop
test "$(git -C "$client" rev-parse HEAD)" = "$(git -C "$client" rev-parse origin/develop)"
(cd "$client/angular-client" && npm ci --no-audit --no-fund)
