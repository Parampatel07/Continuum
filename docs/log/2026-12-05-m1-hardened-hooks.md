# 2026-12-05 — M1: hardened hooks + PowerShell port

**Device:** phone (cloud) · **Branch:** `claude/modest-wozniak-bu6xmg` (`main` created from it before M1)

## Done
- Bash hooks rewritten on a shared `continuum-lib.sh` (PLAN.md section 4, items 1–7): no jq, secret guard,
  `.claude/continuum.json` config, protected branches, git edge cases, `CONTINUUM_DISABLE`, push retry.
- PowerShell port: `continuum-lib.ps1`, `sync-start.ps1`, `sync-end.ps1`.
- 54 bats tests; the same suite runs against both versions. Checked that the tests catch bugs by breaking
  the secret guard and the divergence check on purpose.
- CI green on 6 combinations: Linux bash, macOS bash 3.2.57, Windows Git Bash, pwsh 7 (Linux, Windows),
  Windows PowerShell 5.1. Plus shellcheck and PSScriptAnalyzer.

## Decisions
- [0006](../decisions/0006-one-test-suite-for-bash-and-powershell.md) one test suite for both versions.

## Notes
- Claude's own push during `/handoff` is not blocked on protected branches; only the fallback is (as in 0002).
- The `settings.json` command for `"shell": "powershell"` is not written yet; the installer (M2) will do it.
- The cloud sandbox can't install bats/pwsh system-wide; bats was run from a scratch clone, PowerShell only in CI.
- GitHub default branch is still `claude/modest-wozniak-bu6xmg`; the owner needs to switch it to `main`
  (Settings → General). The session could not change repo settings.

## Left for next time
- M2: `install.sh` and `install.ps1` (merge settings.json, idempotent, flags, uninstall) + tests.
