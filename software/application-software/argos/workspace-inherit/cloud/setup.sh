#!/usr/bin/env bash
# cloud/setup.sh: Argos's preparation for a cloud session, run by .delphi/cloud.sh from the workspace
# root after setup.sh, before the agent starts (the environment caches the result), and again
# by `cloud.sh refresh` in a session started from that cache. Installs libpq (Diesel links it for
# scylla-server), fast-forwards the develop worktree, and installs develop's npm dependencies when its
# lockfile or Node major version changed since the last install (node_modules/.delphi-lock), warming the npm and
# cargo caches so a new branch worktree installs and builds without downloading. Building stays per
# worktree. Fails if a step other than the fast-forward does, so a refresh can say so.
set -uo pipefail
rc=0
w=$DELPHI_WORKTREES/argos/develop
[ -f "$w/.git" ] || { echo "cloud/setup: missing Argos develop" >&2; exit 1; }
if ! dpkg -s libpq-dev >/dev/null 2>&1; then
  if [ "$(id -u)" = 0 ]; then
    apt-get install -y -q libpq-dev || { apt-get update -q && apt-get install -y -q libpq-dev; } || rc=1
  else
    # Codex supplies the runtime library. pq-sys can link it by name without system writes.
    lib=$(cc -print-file-name=libpq.so.5)
    dir=$HOME/.local/share/delphi/argos/lib
    [ -f "$lib" ] || { echo "cloud/setup: need libpq.so.5 or libpq-dev" >&2; exit 1; }
    mkdir -p "$dir" || exit 1
    if [ ! -e "$dir/libpq.so" ]; then ln -s "$lib" "$dir/libpq.so" || exit 1; fi
  fi
fi
# a develop that can't be fast-forwarded (no access yet, local changes) still works, just older
if ! git -C "$w" pull -q --ff-only </dev/null; then
  echo "cloud/setup: could not fast-forward $w" >&2
  [ "${DELPHI_CLOUD_STRICT:-}" != 1 ] || exit 1
fi
eval "$(bash cloud/env.sh)" # the Node version Argos asks for, as every session's shells get it
if ! command -v cargo >/dev/null; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs |
    sh -s -- -y --profile minimal --no-modify-path || exit 1
  eval "$(bash cloud/env.sh)"
fi
lock() { echo "$(git -C "$w" hash-object angular-client/package-lock.json) node$(node -p "process.versions.node.split('.')[0]")"; }
(
  cd "$w/angular-client" || exit 1
  [ "$(cat node_modules/.delphi-lock 2>/dev/null)" = "$(lock)" ] ||
    { npm ci --no-audit --no-fund && lock >node_modules/.delphi-lock; }
) &
npm=$!
(cd "$w/scylla-server" && cargo fetch --locked) || rc=1
wait "$npm" || rc=1
exit "$rc"
