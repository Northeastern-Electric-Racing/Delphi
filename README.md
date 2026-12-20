# Delphi

NER's AI-harness context (instructions, skills, docs, settings), organized by the org chart under
`software/`. A **workspace** is a folder `software/**/workspaces/<leaf>/` with a `workspace.yml`,
named by the **short name** of each folder above it, from `software/` down, then its own folder's
name, joined by dots: `software/application-software/argos/workspaces/argos-dev` is
`s.app.argos.argos-dev` (a folder's short name is its `short-name` file, else its name;
`.delphi/names.sh` prints them all). For each one, CI keeps a branch **`ws/<name>`**
whose repo root *is* that folder. Each workspace explicitly declares its harness and keeps its owned
files at native paths on `main`. Shared skills stay in their canonical sources on main; CI adds
inherited native copies only to `ws/*`. People and agents work with plain git. Design:
`docs/design.md`. Goals: `docs/goals.md`.

## How it works

```
   ┌───────────────────────────────┐
   │ main                          │
   │ software/…/workspaces/<name>/ │
   └───────────────────────────────┘
        │                  ▲
        │ refresh          │ merge PR
        │ (CI)             │ (after check.sh)
        ▼                  │
   ┌──────────────────┐  ┌──────────────────┐
   │ ws/<name>        │  │ propose/<name>   │
   │ root = workspace │─►│ PR to main       │
   └──────────────────┘  └──────────────────┘
        │         ▲    propose (CI)
        │ branch  │ merge PR
        ▼         │
   ┌──────────────────┐
   │ your branch      │
   │ edit · commit    │
   └──────────────────┘

   refresh: main → ws/<name>        (folder becomes root)
   propose: ws/<name> → main PR     (root goes back under folder)
   CI runs both on every push to main or ws/**
```

Both directions are subtree merges (`git merge -Xsubtree=<folder>`) done by `ci/sync.sh`, so the
histories stay joined and edits on either side meet in normal three-way merges.

## Using a workspace

```sh
git clone -b ws/s.app.argos.argos-dev https://github.com/Northeastern-Electric-Racing/Delphi.git delphi
cd delphi && .delphi/setup.sh           # clones repos: into repos/ (git-ignored)
.delphi/switch.sh s.app.nero.nero-experimental   # switch freely (or to main; --list lists them): the hook parks them (and workspace.yml's park: folders) in .delphi/parked/
claude plugin install delphi@delphi --scope user   # then /ws-delphi in Claude Code: a pane to keep open that switches workspaces (/ws-delphi --web: in a browser)
git switch -c my-change                 # edit, commit, push, open a PR into ws/s.app.argos.argos-dev
git fetch origin && git merge origin/ws/s.app.argos.argos-dev   # update your branch any time
```

After your PR merges into `ws/<name>`, CI proposes it: a PR `ws/<name> → main` from
`propose/<name>`, labelled `by: ai` (change the label if you wrote it; CI keeps it). Merge that with a
merge commit or squash, never rebase. Never push to `ws/*` or
`main` directly (protect them). Code changes go in a worktree, `worktrees/<repo>/<branch>` (`.delphi/new-worktree.sh`, from its own store at `worktrees/<repo>/.bare`, separate from the clone at `repos/<repo>`), through that repo's own PRs.

**Conflicts.** If `main` and `ws/<name>` changed the same lines, CI lists the files and skips that
workspace. Fix it in a PR into `ws/<name>`: on a branch cut from `ws/<name>`, run
`git merge -Xsubtree=<folder> origin/main`, resolve, commit.

## workspace.yml

```yaml
name: s.app.argos.argos-dev   # its dotted name
harness: claude-code
repos:                  # cloned at repos/<name>/; separately, worktrees (default branch first) at worktrees/<name>/<branch>/
  argos: https://github.com/Northeastern-Electric-Racing/Argos.git
references-git:         # read-only dependency sources, shallow-cloned into references/<name>/
  socketioxide: https://github.com/Totodore/socketioxide.git v0.18.7   # optional tag or branch
workspaces:             # Delphi workspaces (by name) or main, cloned into workspaces/<name>/ to read
  - main
  - s.app.hub-codex:
      depth: 2
```

`repos:` are the code you change. `references-git:` are open-source dependencies the agent reads for
context: `setup.sh` checks each out shallow and detached at its pin (or the default branch), with
pushes disabled, and refreshes them on every run. They get no clone in `repos/` and no worktrees. Names are
unique across both maps. The `-git` suffix leaves room for other kinds of references later.
`workspaces:` are other workspaces (`- <name>`) or `main` to read: full clones of Delphi itself, each on
its branch (`ws/<name>` or `main`) tracking origin, so `git status` and `git log` work as usual. Every
run switches a clone back to its branch if it was switched away, pulls it, and runs its own setup, so its repos and
references are there too. To change a linked workspace, work in a separate clone or switch to it.

Each link defaults to depth 1, which checks out just that workspace. In the example above, depth 2
also checks out the Codex hub's direct links. Setup skips links back to ancestors. Running setup
inside a linked clone respects the same limits. Lowering a depth leaves existing clones in place
and stops refreshing those beyond the new limit.

The workspace's dotted name is repeated in `name:` so a checkout knows which workspace it is; names
are unique (give a folder a `short-name` that no sibling's name or short name clashes with). Files
live at normal harness paths. On `ws/*`, `workspace.generated` records managed copies; it never
returns to main. Instructions, docs and opted-out copies remain workspace-owned. The workflow comes from
the template. The scripts, `.delphi/*.sh`
(listed in `.delphi/manifest.yml`), live once at main's root: sync puts
`.delphi/` on every `ws/*` branch, so change them only through PRs to main.

## Codex

Argos's `default-codex` workspace targets the Codex harness across hosts:

```sh
git clone -b ws/s.app.argos.default-codex https://github.com/Northeastern-Electric-Racing/Delphi.git delphi
cd delphi
bash .delphi/setup.sh
```

Open the workspace in Codex and follow `AGENTS.md`. It discovers native skills under `.agents/skills/`.
Use `.delphi/exec.sh` for helper commands so each shell receives the workspace layout. Start a fresh
session after switching workspaces. The host supplies dependencies, credentials and integrations;
Codex workspaces do not enable Delphi's Claude plugin sets.
Generated Codex skills include the complete helper invocation in each script command, so fresh
shells and sub-agents initialize the same layout.

## Cloud environments

`.delphi/cloud.sh` is the shared base of a workspace in any harness's cloud: with no argument it
prepares the workspace (`setup.sh`, then the workspace's `cloud/setup.sh`, the project's own
preparation), `repos` and `refs` list the GitHub repos it needs, and `check` runs the project's
`cloud/check.sh` smoke test. A project keeps these hooks in its `workspace-inherit/cloud/`, with an
optional `cloud/env.sh` that prints export lines for every shell (Claude Code's session-start hook
adds them, and the setup script writes them to `/etc/profile.d` for login shells), such as the Node
version the project asks for. Each harness adds only its own steps on
top.

To run a workspace in Claude Code cloud sessions, start a cloud session on its `ws/<name>` branch and
ask for the `cloud-environment` skill. It attaches the project's repos and creates a personal
environment, one per project, whose setup script runs `.delphi/cloud.sh`, which also adds the Delphi
marketplace there. The environment caches the result for about two days. A session started with only
Delphi gets the code repos from the session-start hook, which (`.delphi/cloud.sh session`) tells the
agent to attach them; in auto mode that needs no prompt. In a cached workspace the hook also tells the
agent to run `.delphi/cloud.sh check` first, which brings it up to date (`refresh`: the preparation
again, which skips what is current, such as dependencies whose lockfile hasn't changed).

### Codex Cloud (experimental)

Run `bash tools/codex-cloud.sh s.app.argos.default-codex` on main, or use the
`cloud-environment` skill on the workspace branch. Both read the current manifest
and give the same settings for a dedicated [Codex Cloud environment](https://learn.chatgpt.com/docs/environments/cloud-environments).
Use GitHub HTTPS URLs and a standalone workspace with at most a link to main.

1. Once the workspace branch has synced, choose **Work in → Cloud → Create environment**.
   Select Delphi, choose **Get started** and send this in the setup chat for a new private draft.

   > Prepare Delphi workspace s.app.argos.default-codex. Use its cloud-environment skill
   > on the workspace branch to configure and test this draft. Show me the results before publishing.

2. Review repository access and package manager domains. Argos needs Node 24, Rust
   downloads and the PostgreSQL client library. The setup agent can use
   `bash tools/codex-cloud.sh s.app.argos.default-codex --draft` on main for the
   onboarding tool's two fields. This JSON is for the tool inside setup. It doesn't
   replace repository permissions or require a file upload. Mount Delphi as `Delphi`
   on the selected workspace revision. The local branch can be named `work`.
   Test both fields before publishing. The Start skill refreshes before checking
   even when a snapshot contains a previous success. Failures point to the refresh log.
3. Verify the Start skill in a new task. Run the generator again with the environment's
   current owner/repo names after the workspace argument to see which repositories
   need access changes. Review them in settings. The commands stay the same across
   dependency changes. Republish to update the saved filesystem and test in a new task.

Regular Cloud tasks can inspect their machine and request changes. Use a setup chat
for persistent preparation. Draft tools depend on the session. Saving a configuration
alone doesn't capture installed files. No browser extension is required.

## Versions

`.delphi/manifest.yml` lists Delphi's own files under a `version:` (MAJOR.MINOR.PATCH), and
`.delphi/versions` records each version's hash of them; `bash .delphi/version.sh` prints this
checkout's. Changing any listed file is a new version, and `ci/check.sh` says what line to add. When
a version needs cleanup in people's clones, it ships `.delphi/migrations/<version>-<slug>.sh`, which
`setup.sh` runs once per workspace (`git config delphi.<name>.version` records how far each is).

## New workspace

`tools/new-workspace.sh [--harness <adapter>] <org-path under software/> <leaf>` copies `templates/workspace/` into
`software/<org-path>/workspaces/<leaf>/`, adds the project's `workspace-defaults/` if it has one, and
opens a PR to `main`, labelled `by: ai` (put `--by ai-assisted` or `--by human` first to change it).
Once it merges, CI creates `ws/<name>` (its dotted name).

**Project folders.** The folder above `workspaces/` (e.g. `software/application-software/argos/`)
can hold shared context (`README.md`), a guide to its workspaces (`AUTHORING.md`), and
`workspace-defaults/` (what a new workspace there starts with).

**Shared sources.** Keep Claude skills and their metadata in
`workspace-inherit/.claude/skills/<name>/`. The optional `source.yml` selects an authoring format
from the harness registry; each workspace's `harness:` independently selects its target.
`workspace-defaults/` seeds owned files once; `workspace-inherit/` stays managed.
Each harness descriptor owns its translation function. Skills are authored once in Claude format;
CI rejects Claude identifiers that a non-Claude translator leaves unmapped.
Register a target or source format in `ci/harnesses/<name>.sh`; its entry owns the native contract.

**Preparation and sync.** CI translates inheritance from main into temporary staging, then refresh
copies it onto workspace branches. Main contains no inherited copies or ownership ledgers.
After source or configuration changes, run `bash ci/render.sh` to update plugin settings and
`bash ci/check.sh` to validate the repo. Commit sources and owned files; CI prepares inheritance.

**Ownership.** Edit shared sources instead of their managed branch copies. To keep an editable
workspace copy, list its native path under `opt-out:`. Proposals retain owned files and opted-out
skills while stripping managed copies, `workspace.generated` and the branch's `.delphi/`.
Collisions are reported. See `docs/design.md` for the adapter contract and ownership rules.
Source-native opt-outs also exclude unsupported inputs before mapping. Shared paths and opt-out
keys use portable ASCII names without spaces or control characters; this naming rule does not
restrict workspace-owned files.

## CI (`.github/workflows/delphi.yml`)

- PRs to `main`: `ci/check.sh` validates the repo.
- Pushes to `main` or `ws/**`: `ci/sync.sh` refreshes and proposes every workspace.

Repo settings: allow GitHub Actions to create PRs. Don't make `check` a required status check:
PRs opened by CI don't trigger workflows (sync.sh runs `ci/check.sh` itself before proposing).

Developing Delphi: see `CLAUDE.md`; `bash tests/e2e.sh` runs everything in a local sandbox.
