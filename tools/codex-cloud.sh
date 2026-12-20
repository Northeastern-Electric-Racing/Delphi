#!/usr/bin/env bash
# Print the same Codex Cloud fields or repository changes on main as the workspace skill.
set -euo pipefail
cd "$(dirname "$0")/.."
[ "$#" -gt 0 ] || { echo "usage: tools/codex-cloud.sh <workspace> [--draft | owner/repo ...]" >&2; exit 1; }
bash "$PWD/.delphi/exec.sh" bash "$PWD/software/workspace-inherit/.claude/skills/cloud-environment/scripts/spec.sh" --workspace "$@"
