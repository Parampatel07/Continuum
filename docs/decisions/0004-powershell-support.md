# 0004. Support PowerShell (Windows) as well as bash

- **Date:** 2026-12-05
- **Status:** Accepted
- **Decided by:** Param (project owner)

## Decision
Ship `install.ps1` (one command: `irm https://raw.githubusercontent.com/parampatel07/continuum/main/install.ps1 | iex`)
and PowerShell versions of both hooks (`sync-start.ps1`, `sync-end.ps1`).

## Why
Windows users should not need to learn bash to install it.

## Consequences
- `.claude/settings.json` is committed and shared by every device, including Linux cloud sessions. So the hook
  command must work everywhere: default stays `bash`; the PowerShell hooks are used only when
  `.claude/continuum.json` says `"shell": "powershell"` (for Windows-only setups without Git Bash).
- Both versions must behave the same: one shared test spec, run against bash and PowerShell in CI (Windows job).
- More work in M1/M2.
