# 2026-12-05 — M2: installers

**Device:** phone (cloud) · **Branch:** `claude/modest-wozniak-bu6xmg` (`main` fast-forwarded to M1 first)

## Done
- `install.sh` and `install.ps1`: everything in PLAN.md section 3, plus `--version` / `CONTINUUM_VERSION`
  and a `--source` dev flag. Settings merge with python3 (perl JSON::PP fallback) in bash, built-in in PowerShell;
  both write identical `settings.json` (tested).
- 23 installer tests in `tests/install.bats`, same suite for both installers (77 tests total).
  Mutation checks: duplicate hooks, overwritten user files and a writing dry run are all caught.
- CI: 12 jobs green, including real `curl | bash` (Linux, macOS) and `irm | iex` (Windows PowerShell 5.1, pwsh)
  downloading the pushed commit.

## Bugs found by CI and fixed
- install.ps1: a `[string]` parameter turned `$null` into `''`, so missing files looked like edited ones.
- install.sh on Windows: git checks the template out with CRLF; templates are now normalised to LF.
- install.ps1 on Linux: `.claude` counts as hidden, so removing the empty folder needs `-Force`.

## Decisions
- [0007](../decisions/0007-installer-never-prompts.md) installer never prompts; PowerShell hooks in exec form
  (from the Claude Code hooks docs: hooks have a `shell` field; Git Bash is the Windows default).

## Left for next time
- M3: user docs (how it works, configuration, troubleshooting, Windows, teams), README GIF,
  dogfood: install into KittyChat (and this repo) with the installer.
- The README install commands work only once this branch is merged into `main`.
