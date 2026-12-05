# Changelog

All notable changes are listed here. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-12-05
First public release: Claude Code sessions on your laptop, phone and in the cloud stay in sync through git.

### Added
- SessionStart and Stop hooks: pull safely at start, hand off and push at the end. No `jq` needed; secret guard (never auto-commits or pushes secret-looking files);
  `.claude/continuum.json` config (`remote`, `docsDir`, `progressMaxLines`, `blockOnStop`, `autoCommit`,
  `autoPush`, `protectedBranches`, `extraSecretPatterns`); no auto-push to `main`/`master`; handles detached
  HEAD, no remote, no upstream, unborn branches, rebase/merge in progress, shallow clones, dirty submodules;
  `CONTINUUM_DISABLE=1`; push retry; never prompts for credentials.
- PowerShell hooks (`sync-start.ps1`, `sync-end.ps1`) with the same behaviour, for Windows PowerShell 5.1 and 7.
- Installers: `install.sh` and `install.ps1`, one command, idempotent, never prompt, never commit or push,
  never overwrite user content. Merge hooks into an existing `settings.json`, upgrade the original kit's hooks
  without duplicates, `--dry-run`, `--update`, `--force`, `--uninstall`, `--no-docs`, `--docs-dir`, `--shell`,
  `--version` / `CONTINUUM_VERSION`.
- Commands: `/handoff`, `/decide`, `/sync-status` (read-only sync report).
- Installers add `.claude/hooks/*.sh text eol=lf` to `.gitattributes` so Windows checkouts can't break the hooks.
- User docs: how it works, configuration, troubleshooting, Windows, teams, upgrading, FAQ.
- MIT license, contributing guide, security policy, code of conduct, issue templates.
- 79 tests, one suite for bash and PowerShell; CI on Linux, macOS (bash 3.2) and Windows (Git Bash,
  PowerShell 5.1 and 7), plus real `curl | bash` and `irm | iex` installs.

[Unreleased]: https://github.com/parampatel07/continuum/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/parampatel07/continuum/releases/tag/v1.0.0
