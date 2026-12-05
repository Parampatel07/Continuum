# Progress / handoff
> Current state only. Keep this file under ~40 lines. History goes in docs/log/.

**Last updated:** 2026-12-05 · **Device:** phone (cloud) · **Branch:** `claude/modest-wozniak-bu6xmg` · **Last session log:** [2026-12-05-plan-and-m0](docs/log/2026-12-05-plan-and-m0.md)

## Current state
- Plan written ([PLAN.md](PLAN.md)); decisions 0001–0005 accepted.
- **M0 (repo setup) done:** LICENSE, README, CONTRIBUTING, SECURITY, CODE_OF_CONDUCT, CHANGELOG,
  issue/PR templates, CI (shellcheck + bats on Linux/macOS), `template/` with the baseline kit, smoke tests.
- Work is on branch `claude/modest-wozniak-bu6xmg`; `main` has no commits yet. Merge it into `main`.

## Next step
- M1: harden the bash hooks (PLAN.md section 4, items 1–7) with full bats tests, then the PowerShell port + Pester tests.

## Blockers
- None. (bats could not be installed in the cloud sandbox; tests were checked by hand, CI runs them.)
