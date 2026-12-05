# 0006. One test suite for the bash and PowerShell hooks

- **Date:** 2026-12-05
- **Status:** Accepted
- **Decided by:** Claude, during M1 (a technical choice; Param can supersede it)

## Decision
The PowerShell hooks are tested by the same bats tests as the bash hooks, not by a separate Pester suite.
`HOOK_IMPL=bash|pwsh|powershell` picks which implementation the tests run.

## Why
[0004](0004-powershell-support.md) requires both versions to behave the same. One suite guarantees it:
a behaviour change without the matching change in the other version fails CI.

## Consequences
- CI runs: Linux bash, macOS bash 3.2, Windows Git Bash, pwsh 7 (Linux, Windows), Windows PowerShell 5.1.
- Unit tests of the bash library (`tests/lib.bats`) are skipped for PowerShell; its behaviour is covered by the hook tests.
- Contributors only need bats, not Pester. PSScriptAnalyzer still lints the `.ps1` files.
