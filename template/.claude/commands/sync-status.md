---
description: Show whether this device is in sync with the remote (read-only)
---
Check the sync state of this repo and report it in a short table. Do not change anything:
no commit, no push, no pull, no checkout.

1. Run `git fetch -q` (if it fails, say the remote could not be reached and continue with local data).
2. Report:
   - **Branch:** `git symbolic-ref -q --short HEAD` (or "detached HEAD"), and whether it is a `claude/...` cloud branch.
   - **Remote:** the remote from `.claude/continuum.json` (default `origin`) and its URL.
   - **Ahead / behind:** `git rev-list --left-right --count HEAD...@{u}` (or "not pushed yet" if there is no upstream).
   - **Uncommitted changes:** `git status --short`, and flag any file that looks like a secret (`.env`, `*.pem`, `*.key`, `id_rsa`...).
   - **Operation in progress:** rebase, merge or cherry-pick, if any.
   - **Last handoff:** the "Last updated" line of `PROGRESS.md` and the newest file in `docs/log/`.
3. End with one line: "In sync", or what to do next (for example "commit and push", "pull --rebase", "merge the cloud branch").
