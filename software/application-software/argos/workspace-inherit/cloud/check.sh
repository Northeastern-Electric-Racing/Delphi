#!/usr/bin/env bash
# cloud/check.sh: Argos's smoke test of a prepared cloud workspace, run by `.delphi/cloud.sh check`
# from the workspace root, for any harness. Fetches and installs nothing; fails on what setup missed,
# or on dependencies older than develop's lockfile.
set -euo pipefail
w=$DELPHI_WORKTREES/argos/develop
test -f "$w/.git" || { echo "check: no develop worktree at $w" >&2 && exit 1; }
want=$(cat "$w/angular-client/.nvmrc")
have=$(node -p 'process.versions.node.split(".")[0]')
[ "$have" -ge "${want%%.*}" ] || echo "check: Node $have here; Argos asks for $want (angular-client/.nvmrc)" >&2
[ "$(cat "$w/angular-client/node_modules/.delphi-lock" 2>/dev/null)" = \
  "$(git -C "$w" hash-object angular-client/package-lock.json) node$have" ] ||
  { echo "check: develop's node_modules don't match its package-lock.json and Node $have" >&2 && exit 1; }
(cd "$w/angular-client" && ./node_modules/.bin/prettier --check src/main.ts >/dev/null)
cargo --version
(cd "$w/scylla-server" && cargo metadata --format-version 1 --locked --offline >/dev/null)
if [ -n "${PQ_LIB_DIR:-}" ]; then test -f "$PQ_LIB_DIR/libpq.so"; else dpkg -s libpq-dev >/dev/null; fi
git -C "$w" rev-parse --short HEAD
