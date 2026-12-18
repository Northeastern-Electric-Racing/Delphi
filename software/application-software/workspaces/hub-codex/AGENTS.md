# Application software hub

Use Delphi workspace `s.app.hub-codex` (branch `ws/s.app.hub-codex`) to coordinate work across
application software projects.

## Working across projects

- For status reports, check open issues, pull requests into each `ws/<name>`, proposals from
  `propose/<name>` to `main`, and their CI results. Compare each workspace root with its
  folder on `main` using `bash .delphi/switch.sh --list` to find the mapping.
- Compare `workspace.yml`, the instructions for each harness, and the skills available on each
  branch. Check `workspace.generated` to distinguish inherited files from local changes.
- Use `$create-ticket` and `$consolidate-spikes` for cross-project tickets and `$journal` for notes.
- When work belongs in another workspace, name it and write a prompt for its session. Only
  switch this clone with `$switch-workspace` when the user explicitly asks.

## Where to make changes

Treat the clones under `workspaces/`, including `workspaces/main/`, as read-only. Refresh them
with `bash .delphi/setup.sh` and use `$setup-workspace` to change the list in `workspace.yml`.
Never edit, commit, or push from a linked clone.

For shared Delphi changes or new workspaces, create a temporary worktree from `origin/main`
in this Delphi repository and open a PR to `main`. For code in a repository listed under
`repos:`, use `$new-worktree` to work in `worktrees/<repo>/<branch>/`.


## Workspace setup

Work from the checked-out workspace root, where `workspace.yml` is. Run `bash .delphi/paths.sh` from this root to learn its absolute path, and run `bash .delphi/setup.sh` when the repositories have not been set up.

Shell exports may not persist between commands or reach independently launched sub-agents. Run skill helpers through `bash <absolute-workspace-root>/.delphi/exec.sh bash <absolute-skill-folder>/scripts/<script>.sh <names>...`; this sets the layout on every invocation and preserves the caller's working directory. Pass the workspace's absolute path and this rule to sub-agents. Native skills live under `.agents/skills/`. After a workspace switch, start a fresh Codex session before further work.

Use the tools available in the current harness for browser verification and GitHub access. If a skill requires unavailable tooling or authentication, report the missing prerequisite and the verification that remains. Delphi does not configure Codex permissions, credentials, MCP servers or host dependencies.
