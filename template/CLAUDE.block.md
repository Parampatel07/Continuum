<!-- continuum:start -->
## Continuum: shared memory across devices

The repo is the **only** shared context between devices (laptop, phone, cloud sessions).
Anything that matters must be written into the repo, not kept in chat or local memory.

### Where work stopped
@PROGRESS.md

### Docs index
@docs/README.md

### Sync rules
- A SessionStart hook pulls from GitHub; a Stop hook makes sure work is committed and pushed.
- When the Stop hook asks: run the `/handoff` steps, commit with a clear message, `git push -u origin HEAD`.
- `/sync-status` shows whether this device is in sync (read-only).
- Never keep project facts only in Claude's local memory; it does not sync. Put them in `docs/`, `PROGRESS.md` or `CLAUDE.md`.
- Every decision becomes its own file in `docs/decisions/` (use `/decide`). Never bury decisions in other docs.
- Keep files short: one topic per file; split any file that passes ~150 lines. `PROGRESS.md` never holds history.
- If this session is on a branch other than the main one (cloud sessions often use `claude/...`), say so in `PROGRESS.md` so another device can merge it.
- Never commit secrets. Use `.env` (gitignored) and an `.env.example`.
<!-- continuum:end -->
