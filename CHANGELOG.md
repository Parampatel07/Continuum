# Changelog

All notable changes are listed here. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]
### Added
- Project plan (`PLAN.md`) and decisions 0001–0005.
- MIT license.
- `template/` with the baseline hooks, commands and memory files from the original kit.
- CI: shellcheck and bats on Linux and macOS.
- Hardened hooks (M1): no `jq` needed; secret guard (never auto-commits or pushes secret-looking files);
  `.claude/continuum.json` config (`remote`, `docsDir`, `progressMaxLines`, `blockOnStop`, `autoCommit`,
  `autoPush`, `protectedBranches`, `extraSecretPatterns`); no auto-push to `main`/`master`; handles detached
  HEAD, no remote, no upstream, unborn branches, rebase/merge in progress, shallow clones, dirty submodules;
  `CONTINUUM_DISABLE=1`; push retry; never prompts for credentials.
- PowerShell hooks (`sync-start.ps1`, `sync-end.ps1`) with the same behaviour, for Windows PowerShell 5.1 and 7.
- 54 tests, run against bash (Linux, macOS 3.2, Windows Git Bash) and PowerShell (5.1, 7).
