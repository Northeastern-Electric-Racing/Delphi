#!/usr/bin/env bash
# cloud/env.sh: export lines for every shell of a cloud session (`.delphi/cloud.sh session` adds them
# to Claude Code's $CLAUDE_ENV_FILE; cloud/setup.sh evals them). Puts the Node major version that
# angular-client/.nvmrc on develop asks for first on PATH, when the image has it at /opt/node<major>.
set -uo pipefail
want=$(cat "$DELPHI_WORKTREES/argos/develop/angular-client/.nvmrc" 2>/dev/null) || exit 0
want=${want#v} && want=${want%%.*}
# shellcheck disable=SC2016 # $PATH expands in the session's shells
[ ! -x "/opt/node$want/bin/node" ] || printf 'export PATH=/opt/node%s/bin:"$PATH"\n' "$want"
exit 0
