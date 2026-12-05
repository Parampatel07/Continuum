# 0002. Auto-commit fallback on by default, no auto-push to main/master

- **Date:** 2026-12-05
- **Status:** Accepted
- **Decided by:** Param (project owner)

## Decision
`autoCommit` defaults to `true`. The fallback never auto-pushes to a protected branch
(`protectedBranches`, default `["main", "master"]`) unless the user allows it in `.claude/continuum.json`.

## Why
Auto-commit is what makes device switching reliable. Pushing to `main` without review is risky for teams.

## Consequences
On a protected branch the Stop hook commits locally and tells the user to push. The secret guard
(PLAN.md section 4, item 2) applies before every auto-commit.
