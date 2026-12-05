# Continuum — instructions for Claude

This repo builds Continuum: an open-source kit that keeps Claude Code sessions in sync across
laptop, phone and cloud using git as the only shared memory. Plan: @PLAN.md

## Where work stopped
@PROGRESS.md

## Docs
@docs/README.md

## Rules
- The repo is the only shared context between devices. Write anything that matters into files, not chat.
- Every decision is its own file in `docs/decisions/` (next number, from `TEMPLATE.md`). Never edit old ones; supersede.
- After a session: add `docs/log/YYYY-MM-DD-topic.md`, rewrite `PROGRESS.md` (current state only, < ~40 lines), commit, push.
- `template/` holds the exact files copied into users' projects. Keep it generic (no project-specific text).
- Bash must pass shellcheck and run on bash 3.2. Every hook change needs a test in `tests/`, and from M1 the same change in the PowerShell version.
- Hooks must never lose user work: no force-push, no reset, no merge of diverged branches.
- This repo does not install its own hooks yet (they are still being hardened). Sync by hand as above.
