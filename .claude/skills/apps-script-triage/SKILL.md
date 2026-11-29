---
name: apps-script-triage
description: Diagnose an ops-scripts Google Apps Script (such as gmail-2fa-to-slack) that stopped working, by checking when it last worked, its deploy runs, its live code against main, and its failed executions, and name the cause before changing anything. Use when an ops script is broken, stopped posting, or failed to deploy.
user-invocable: true
---

Each ops-scripts folder is one Apps Script project: `.clasp.json` holds its `scriptId`, `Code.gs` its code, and `.github/workflows/deploy-<folder>.yml` deploys it from `main`. Find the cause first; changing script properties, triggers, or deployments waits for the user's go-ahead.

1. **When did it last work?** Find its last output. For gmail-2fa-to-slack, that's the last post in the Slack channel `CHANNEL_ID` in `Code.gs` names, read with the Slack tools. That time bounds everything below.
2. **Deploys:** `gh run list -R Northeastern-Electric-Racing/ops-scripts -w deploy-<folder>.yml -L 5`. For a failed run, `gh run view <id> -R Northeastern-Electric-Racing/ops-scripts --log-failed`.
3. **Live code against main:**

   ```bash
   bash scripts/live-diff.sh <folder>
   ```

   It clones the live project with clasp into a temporary folder and diffs it against `worktrees/ops-scripts/main/<folder>`. It needs clasp logged in as the account that owns the script (`clasp show-authorized-user`). `same as main` rules out code and deploy.
4. **Failed executions:** clasp can't read them, because `clasp logs` needs a user-managed GCP project and these scripts use the default one. Open `https://script.google.com/home/projects/<scriptId>/executions` in a browser signed in as the owner, filter Status to Failed, and open the latest run. Its log gives the exception and `Code:<line>`. Read the page's text; don't screenshot or snapshot Project Settings.
5. **Report:** the cause, the evidence (the error with its line, the last good time, and the first failure in the 7 days the executions page keeps), what the failure does meanwhile, and the fix.

## Secrets

Script properties hold API keys, and `~/.clasprc.json` holds the owner's tokens, so their values must never reach a transcript. Never open, snapshot, or print Project Settings → Script properties, `~/.clasprc.json`, or the `CLASPRC_JSON` secret. To change a property, let the user paste it, or fill that one field without reading the page back.

## gmail-2fa-to-slack

| Symptom | Cause | Fix |
|---|---|---|
| Every run fails with `returned code 401 … Invalid API token!` at the `UrlFetchApp.fetch` | FinishLine no longer accepts `FINISHLINE_API_KEY` (rotated or revoked) | A new key from FinishLine, set as `FINISHLINE_API_KEY`; it's also the web app's `secret`, so `doPost` callers need it too |
| `FINISHLINE_API_KEY not set` | The property is missing | Set it |
| Runs succeed, a code email arrived, nothing posted | No source's `from` matches the sender (`DEFAULT_SOURCES`, or the `SOURCES` property if set), or `findCode` scored it below `MIN_SCORE` | Run `findCode` on that email's subject and body in the editor |
| No runs at all | The time trigger is gone | Run `installTrigger()` once from the editor |

A failed post doesn't advance `HISTORY_ID`, so the same batch retries every minute. The first good run then posts the whole backlog of stale codes in one message, or, if the checkpoint is older than Gmail's history (about a week), resets to now and skips them. Delete `HISTORY_ID` before fixing to skip the backlog.
