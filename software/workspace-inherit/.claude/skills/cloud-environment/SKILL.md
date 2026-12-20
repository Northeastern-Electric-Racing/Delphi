---
name: cloud-environment
description: Set up a cloud environment for this workspace's project, so new cloud sessions start with its repos attached, the workspace set up, and its dependencies cached. Use when the user wants to run a workspace in cloud sessions (on the web or in the Claude app), set up or create a cloud environment, or asks why a cloud session lacks the workspace's repos or can't push to them.
---

Run this in a cloud session on the workspace's branch (`ws/<name>`). It needs the environment tools (`add_repo`, `list_environments`, `get_environment`, `create_environment`), which only cloud sessions have; without them, tell the user to start one there, and that this harness's own cloud has no setup here yet. Everything that needs the user's approval goes through those tools, which prompt for it: don't ask in chat first.

1. From the workspace root, print what the project needs:

   ```
   bash scripts/spec.sh
   ```

   It gives the environment's `name`, its `repositories` (Delphi first, then the code repos under `repos:` in `workspace.yml`) and its one-line `setup_script`, the same for every project: it runs `.delphi/cloud.sh`, which adds the Delphi plugin marketplace, runs `.delphi/setup.sh`, then the workspace's `cloud/setup.sh` (the project's own preparation, from its `workspace-inherit/`).
2. Attach each code repo to this session: `add_repo` with `access: "push"`, so sessions can push and open PRs. If one is refused, relay the reason and leave it out of the environment.
3. Call `list_environments`. If one already has the spec's name, bring it up to date instead of creating one: `get_environment` with its id, then `bash scripts/spec.sh <its repositories>`. Only the repositories follow the workspace (the setup script is the same for every project, and the session's `.delphi/cloud.sh check` brings a cached workspace up to date). If it prints `current`, tell the user so; otherwise tell them to make those changes under the environment's Repositories in its settings, since the environment tools can't change them. Then stop.
4. Call `get_environment`, say in one sentence what you're about to create, then `create_environment` with:
   - `name` and `repositories` from the spec (only repos now attached), `setup_script` from the spec
   - `scope: "personal"` (one environment per person and project), no `allowed_hosts`, `allow_package_managers: true`, `allow_mcp_servers: true`
   - `switch_session: "none"`
5. Tell the user: start new sessions on that environment, on the workspace's `ws/<name>` branch. The first one builds and caches the setup (a few minutes); later ones start ready. The cache is rebuilt when the setup script or network changes, or after about two days, so repos and default-branch worktrees can lag that long. Every workspace of the project can share the environment. Nothing a session does is cached: push work to keep it. A session started with only Delphi still gets the code repos: the workspace's session-start hook (`.delphi/cloud.sh session`) asks the agent to attach them, without a prompt in auto mode.
