# Progress / handoff
> Current state only. Keep this file under ~40 lines. History goes in docs/log/.

**Last updated:** 2026-12-05 · **Device:** phone (cloud) · **Branch:** `main` (= `claude/modest-wozniak-bu6xmg`) · **Last session log:** [2026-12-05-m4-release](docs/log/2026-12-05-m4-release.md)

## Current state
- **v1.0.0 ready on `main`**, waiting for the owner to run the Release workflow (this session may not push
  tags or create releases). M0–M3 done, M4 all but that click. Decisions 0001–0008.
- Hooks (bash + PowerShell), installers, `/handoff` `/decide` `/sync-status`, user docs, demo GIF;
  79 tests; CI green in 12 jobs.

## Next step
- Owner: GitHub → Actions → **Release** → Run workflow on `main`, version `1.0.0` (creates tag + release).
- Owner: switch the GitHub default branch to `main` (Settings → General), add a repo description and topics
  (`claude-code`, `claude`, `sync`), then post the drafts in [docs/launch.md](docs/launch.md).
- Triage issues from the first users.
- M5: Claude Code plugin (v1.1), see [PLAN.md](PLAN.md).

## Blockers
- Default branch is still `claude/modest-wozniak-bu6xmg` until the owner changes it.
