#!/usr/bin/env bash
# Exercise Argos installation, cached startup and drift detection against local Git fixtures.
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
grep -q 'northeastern-electric-racing/argos ' message
grep -q 'socketio/socket.io' message
grep -F "bash .delphi/codex-cloud.sh install $name" message
"$render" "$name" --draft >draft
grep -F '"config":{"install_script":' draft
grep -F '"start_skill":' draft
grep -F "bash .delphi/codex-cloud.sh start $name " message
folder=author/software/application-software/argos/workspaces/default-codex
if "$render" s.app.argos.argos-dev || "$render" s.app.hub-codex || "$render" unknown; then exit 1; fi

# Map the manifest URLs to a fixture, never to GitHub. Simulate a non-root machine.
git init -q -b develop project
mkdir -p project/angular-client/src project/scylla-server bin
echo 'sample' >project/angular-client/src/main.ts
echo 24 >project/angular-client/.nvmrc
echo lock >project/angular-client/package-lock.json
touch project/scylla-server/Cargo.lock
git -C project add -A
git -C project commit -qm client
for tag in socketioxide-v0.18.7 socket.io-client@4.8.1 1.10.1; do git -C project tag "$tag"; done
while read -r url; do
  git config --global --add "url.file://$t/project.insteadOf" "$url"
done < <(awk '$2 ~ /^https:/ {print $2}' "$folder/workspace.yml")
printf '#!/usr/bin/env bash\necho 24\n' >bin/node
printf '#!/usr/bin/env bash\necho 1000\n' >bin/id
printf '#!/usr/bin/env bash\nexit 1\n' >bin/dpkg
touch "$t/libpq.so.5"
# shellcheck disable=SC2016 # Fixture expands its own environment.
printf '#!/usr/bin/env bash\necho "$HOME/libpq.so.5"\n' >bin/cc
# shellcheck disable=SC2016
printf '#!/usr/bin/env bash\ntest -f "$PQ_LIB_DIR/libpq.so"\n' >bin/cargo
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
git clone -q --single-branch origin.git Delphi
sed -n 's/^install_script: //p' message >install
bash install
(
  cd Delphi
  [ "$(git branch --show-current)" = "ws/$name" ]
  test -s .agents/skills/implement/SKILL.md
  spec="$PWD/.agents/skills/cloud-environment/scripts/spec.sh"
  bash "$PWD/.delphi/exec.sh" bash "$spec" >../native
  diff -u ../message ../native
  bash "$PWD/.delphi/exec.sh" bash "$spec" --draft | cmp - ../draft
  bash .delphi/codex-cloud.sh start "$name"
  [ "$(wc -l <../installs)" -eq 1 ]
  if bash .delphi/codex-cloud.sh start wrong; then exit 1; fi
  echo updated >>../project/angular-client/package-lock.json
  git -C ../project commit -qam updated
  bash .delphi/codex-cloud.sh start "$name"
  [ "$(wc -l <../installs)" -eq 2 ]
  [ "$(git -C worktrees/argos/develop rev-parse HEAD)" = "$(git -C ../project rev-parse HEAD)" ]
  # A cached clone must not hide a failed fetch.
  if GIT_ALLOW_PROTOCOL='' bash .delphi/codex-cloud.sh start "$name"; then exit 1; fi
)
sed -i.bak '/^repos:/a\
  extra: https://github.com/example/extra.git
' "$folder/workspace.yml"
"$render" "$name" >changed
diff -u <(grep -v '^repositories:' message) <(grep -v '^repositories:' changed)
# shellcheck disable=SC2046 # positional owner/repo arguments
"$render" "$name" $(sed -n 's/^repositories: //p' message) | grep -qx 'add: example/extra'
printf 'repos:\n  forbidden: https://token@github.com/org/project.git\n' >>"$folder/workspace.yml"
if "$render" "$name" >out 2>err || grep -q token out err; then exit 1; fi
