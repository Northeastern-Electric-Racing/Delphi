#!/usr/bin/env bash
# Check the restored workspace without fetching or installing anything.
set -euo pipefail
test -s .agents/skills/implement/SKILL.md
context=workspaces/main/software/application-software/argos/workspaces/argos-dev
test -s "$context/CLAUDE.md"
test -s "$context/docs/CONTEXT.md"
test "$(node -p 'process.versions.node.split(".")[0]')" = 24
cd worktrees/argos/throwaway-cloud/angular-client
git rev-parse --short HEAD
./node_modules/.bin/prettier --check src/main.ts
