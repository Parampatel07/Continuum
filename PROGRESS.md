# Progress / handoff
> Current state only. Keep this file under ~40 lines. History goes in docs/log/.

**Last updated:** 2026-12-05 · **Device:** phone (cloud) · **Branch:** `claude/modest-wozniak-bu6xmg` · **Last session log:** [2026-12-05-m2-installer](docs/log/2026-12-05-m2-installer.md)

## Current state
- Plan: [PLAN.md](PLAN.md). Decisions 0001–0007 accepted.
- **M0, M1, M2 done.** Hooks (bash + PowerShell) in `template/.claude/hooks/`; installers `install.sh` and
  `install.ps1`; 77 tests; CI green in 12 jobs, including real `curl | bash` and `irm | iex` installs.
- `main` is at M1. M2 is on `claude/modest-wozniak-bu6xmg` only: merge it so the README commands work.

## Next step
- M3: user docs (how-it-works, configuration, troubleshooting, Windows, teams), README GIF,
  then install into KittyChat with the installer and use it for a week.

## Blockers
- GitHub default branch is still `claude/modest-wozniak-bu6xmg`: switch it to `main` in repo Settings → General.
