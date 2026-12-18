#!/usr/bin/env bash
# Render the setup chat for a Codex workspace on main. Printing never executes project code.
set -euo pipefail
die() { echo "codex-cloud: $*" >&2; exit 1; }
[ "$#" = 1 ] || die "usage: tools/codex-cloud.sh <workspace-name>"
cd "$(dirname "$0")/.."
name=$1
case "$name" in '' | [-.]* | *[!a-z0-9.-]*) die "invalid workspace name" ;; esac
folder=$(bash .delphi/names.sh | awk -v n="$name" '$1 == n { print $2 }')
y=$folder/workspace.yml
[ -n "$folder" ] && [ -f "$y" ] || die "unknown workspace '$name'"
[ "$(awk '/^harness:/ {print $2}' "$y")" = codex ] || die "$name requires harness: codex"
links=$(awk -f .delphi/workspaces.awk "$y")
[[ -z $links || $links =~ ^link\ main\ [0-9]+$ ]] || die "only a link to main is supported"
profile=${folder%/workspaces/*}/codex-cloud
[ ! -d "$folder/.codex/cloud" ] || profile=$folder/.codex/cloud
if [ -d "$profile" ]; then
  for file in setup.md install.sh check.sh; do
    [ -s "$profile/$file" ] || die "missing $profile/$file"
  done
fi

append_script() {
  if [ -d "$profile" ]; then
    awk 'NR == 1 && /^#!/ {next} NR <= 3 && /^set -euo pipefail$/ {next} {print}' "$profile/$1"
  fi
}

# Validate before interpolating paths into either field. Never print raw remote URLs.
repos=$(awk '
  /^[^[:space:]#]/ { section = $1; next }
  /^[[:space:]]*(#|$)/ { next }
  section == "repos:" || section == "references-git:" {
    if ($1 !~ /^[A-Za-z0-9._-]+:$/ || $1 ~ /^\.\.?:$/ ||
        $2 !~ /^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/) exit 1
    sub(/:$/, "", $1); sub(/^https:\/\/github\.com\//, "", $2); sub(/\.git$/, "", $2)
    print section, $1, $2
  }' "$y") || die "use plain GitHub HTTPS URLs for cloud repositories"
manifest=$(git hash-object "$y")
cat <<EOF
Prepare a private Codex Cloud environment named $name. Use the dedicated
Northeastern-Electric-Racing/Delphi checkout as the task root. Review the draft
with me before publishing. Allow GitHub HTTPS access to these repositories only.

- Northeastern-Electric-Racing/Delphi
EOF
awk 'NF && !seen[$3]++ { print "- " $3 }' <<<"$repos"
if [ -d "$profile" ]; then cat "$profile/setup.md"; fi
cat <<EOF

Save and run this Install script from the Delphi root in Bash.
\`\`\`bash
set -euo pipefail
ref=ws/$name
git diff --quiet HEAD -- || { echo 'Delphi has local edits' >&2; exit 1; }
git fetch origin "refs/heads/\$ref:refs/remotes/origin/\$ref"
[ "\$(git rev-parse FETCH_HEAD:workspace.yml)" = "$manifest" ] ||
  { echo 'Workspace changed. Regenerate the cloud configuration.' >&2; exit 1; }
if git show-ref --verify --quiet "refs/heads/\$ref"; then
  git switch "\$ref"
  git merge --ff-only FETCH_HEAD
else
  git switch -c "\$ref" "origin/\$ref"
fi
test "\$(git rev-parse HEAD)" = "\$(git rev-parse FETCH_HEAD)"
bash .delphi/setup.sh
EOF
append_script install.sh
cat <<EOF
\`\`\`

Save this Start skill and run it after installation. Work from the Delphi
root, read AGENTS.md and run the following in Bash. Report failures before
doing any work. Never reinstall during this check.
\`\`\`bash
set -euo pipefail
test -f workspace.yml
test "\$(git hash-object workspace.yml)" = "$manifest"
test -s AGENTS.md
test -s .agents/skills/new-worktree/SKILL.md
bash .delphi/exec.sh bash -ec 'test "\$DELPHI_ROOT" = "\$PWD"'
git rev-parse --short HEAD
EOF
if [ -n "$links" ]; then
  echo 'test -d workspaces/main/.git'
  echo "test \"\$(git -C workspaces/main branch --show-current)\" = main"
fi
while read -r section key _; do
  case "$section" in
    repos:)
      echo "test -d repos/$key/.git"
      echo "branch=\$(git -C worktrees/$key/.bare symbolic-ref --short refs/remotes/origin/HEAD)"
      echo "test -f \"worktrees/$key/\${branch#origin/}/.git\"" ;;
    references-git:)
      echo "test -d references/$key/.git"
      echo "git -C references/$key rev-parse --short HEAD" ;;
  esac
done <<<"$repos"
append_script check.sh
echo '```'
