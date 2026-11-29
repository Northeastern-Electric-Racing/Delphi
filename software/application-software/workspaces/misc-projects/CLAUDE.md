# Delphi workspace

You're in Delphi workspace `s.app.misc-projects` (branch `ws/s.app.misc-projects`); code repos are cloned at `repos/<repo>/`, and separately checked out as worktrees under `worktrees/<repo>/` (`.delphi/setup.sh` makes the default branch's). Work in worktrees: make each new branch one under `worktrees/<repo>/<branch>` (`new-worktree` skill) unless the user says not to. Read-only dependency sources from `references-git:` are checked out under `references/<name>/` at the version the workspace pins: read them to learn how a dependency behaves (prefer them over web docs), and never edit, branch, or push them. Delphi workspaces (or `main`) under `workspaces:` in `workspace.yml` (`- <name>`, a workspace's dotted name like `s.app.argos.argos-dev`, or `- main`) are clones at `workspaces/<name>/`, each on its branch, for reading their context (don't edit them from here; setup switches each back to its branch and pulls it); change what's checked out with the `setup-workspace` skill. To work in another workspace, switch this clone to it (`switch-workspace` skill). Park rough notes with the `journal` skill. Work here unless the task clearly belongs to another project.

# Misc projects

Small application-software repos without a workspace of their own, each under `repos:` in `workspace.yml`. Read a repo's own `CLAUDE.md` and README before working in it, and follow its conventions: the inherited ticket and PR skills (`create-ticket`, `open-pr`, …) are written for Argos and Nero.

- **ops-scripts**: Google Apps Scripts for the Operations team, one folder per script (the repo README lists them). Each deploys from `main` through its own GitHub workflow (`clasp push` and `clasp redeploy`); don't push or deploy with clasp by hand unless the user asks. Script properties hold secrets: never open, snapshot, or print them. When a script stops working, diagnose it with `apps-script-triage` before changing anything.
- **ner-jarvis**: the NER onboarding CLI (`cli/`) and the member-facing context it installs (`context/`). Its root `CLAUDE.md` has the rules.

Branch from `main` with `new-worktree` and open PRs into `main`.
