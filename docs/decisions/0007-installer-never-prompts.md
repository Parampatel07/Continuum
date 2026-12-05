# 0007. The installer never prompts; PowerShell hooks use exec form

- **Date:** 2026-12-05
- **Status:** Accepted
- **Decided by:** Claude, during M2 (technical choices; Param can supersede them)

## Decision
1. `install.sh` / `install.ps1` never ask questions. A file Continuum owns that the user changed is **skipped and
   reported**; `--update` or `--force` replaces it. User content (PROGRESS.md, docs/, CLAUDE.md text, other
   settings) is never overwritten. `--yes` is accepted and does nothing.
2. With `--shell powershell`, the hooks are written in **exec form**: `"command": "powershell.exe"` plus `args`
   with `${CLAUDE_PROJECT_DIR}`, as the Claude Code hooks docs recommend. The default stays the bash shell form.

## Why
1. `curl | bash` and `irm | iex` have no usable stdin for prompts, and cloud sessions can't answer them.
   Skipping is always safe; the summary says exactly what to do.
2. Exec form avoids PowerShell quoting issues and the execution policy (`-ExecutionPolicy Bypass`). On Windows,
   Claude Code runs default hooks in Git Bash and falls back to PowerShell only without Git Bash, so bash
   remains right for laptop + cloud setups (see [0004](0004-powershell-support.md)).

## Consequences
- PLAN.md section 3 "never overwrite existing files without asking" now reads "without --update/--force".
- `irm | iex` can't take parameters: the version can also come from `CONTINUUM_VERSION`.
