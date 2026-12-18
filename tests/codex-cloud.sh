#!/usr/bin/env bash
# Exercise both fields of the actual Argos setup message against local Git fixtures.
set -euo pipefail
src=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export HOME=$t GIT_ALLOW_PROTOCOL=file GIT_CONFIG_NOSYSTEM=1
git config --global user.name tester
git config --global user.email tester@example.org
git config --global init.defaultBranch main
cd "$t"
git init -q seed
cp -R "$src"/{ci,tools,templates,software,.github,.delphi,.claude-plugin} seed/
git -C seed add -A
git -C seed commit -qm seed
git clone -q --bare seed origin.git
git clone -q origin.git author
name=s.app.argos.default-codex
(cd author && ci/sync.sh refresh "$name")
render=author/tools/codex-cloud.sh
"$render" "$name" >message
grep -qx -- '- Northeastern-Electric-Racing/Argos' message
grep -qx -- '- socketio/socket.io' message
awk '/^```bash$/ { n++; block=1; next } /^```$/ { block=0 } block {print > ("field" n)}' message

# All project URLs resolve to a local fixture. Only Delphi itself has workspace branches.
git init -q -b develop project
mkdir -p project/angular-client/src bin
echo 'sample' >project/angular-client/src/main.ts
git -C project add -A
git -C project commit -qm client
for tag in socketioxide-v0.18.7 socket.io-client@4.8.1 1.10.1; do git -C project tag "$tag"; done
while read -r _ slug; do
  git config --global --add "url.file://$t/project.insteadOf" "https://github.com/$slug.git"
done < <(grep '^- ' message)
printf '#!/usr/bin/env bash\necho 24\n' >bin/node
cat >bin/npm <<'NPM'
#!/usr/bin/env bash
set -euo pipefail
[ "$1" = ci ] && [ -s src/main.ts ] || exit 1
mkdir -p node_modules/.bin
printf '#!/usr/bin/env bash\ntest "$1" = --check && test -s "$2"\n' >node_modules/.bin/prettier
chmod +x node_modules/.bin/prettier
echo ci >>"$HOME/installs"
NPM
chmod +x bin/*
export PATH="$t/bin:$PATH"
git clone -q --single-branch origin.git task
(
  cd task
  bash ../field1
  bash ../field1
  [ "$(git branch --show-current)" = "ws/$name" ]
  [ ! -e worktrees/argos/develop/angular-client/node_modules ]
  echo '# local edit' >>workspace.yml
  if bash ../field1 || bash ../field2; then exit 1; fi
  git show HEAD:workspace.yml >workspace.yml
  export GIT_ALLOW_PROTOCOL=''
  bash ../field2
  bash ../field2
  [ "$(wc -l <../installs)" -eq 2 ]
  mv references/zenoh missing
  if bash ../field2; then exit 1; fi
)
if "$render" s.app.argos.argos-dev || "$render" s.app.hub-codex || "$render" unknown; then exit 1; fi
folder=author/software/application-software/argos/workspaces/default-codex
mkdir -p "$folder/.codex/cloud"
if "$render" "$name"; then exit 1; fi
cp author/software/application-software/argos/codex-cloud/* "$folder/.codex/cloud/"
echo 'custom workspace settings' >"$folder/.codex/cloud/setup.md"
"$render" "$name" >custom
grep -qx 'custom workspace settings' custom
echo '# changed manifest' >>"$folder/workspace.yml"
"$render" "$name" >changed
awk '/^```bash$/ {block=1; next} /^```$/ {exit} block' changed >stale
if (cd task && bash ../stale); then exit 1; fi
printf 'repos:\n  forbidden: https://token@github.com/org/project.git\n' >>"$folder/workspace.yml"
if "$render" "$name" >out 2>err || grep -q token out err; then exit 1; fi
