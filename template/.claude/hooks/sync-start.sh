#!/usr/bin/env bash
# Continuum SessionStart hook: pull the latest work from GitHub so this device
# starts from the same state as the others. Never overwrites local changes.
# Baseline from the original kit; hardening (no jq, edge cases, config) is milestone M1.
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)

if ! git fetch -q origin 2>/dev/null; then
  msg="Sync: could not reach GitHub. Working on the local copy, which may be out of date."
elif ! git rev-parse --verify -q "origin/$branch" >/dev/null; then
  msg="Sync: branch '$branch' does not exist on GitHub yet. Nothing to pull."
elif [ -n "$(git status --porcelain)" ]; then
  msg="Sync: there are uncommitted local changes, so the pull was skipped. Commit and push them, then run git pull."
elif git merge --ff-only -q "origin/$branch" 2>/dev/null; then
  msg="Sync: up to date with GitHub (origin/$branch)."
else
  msg="Sync: this device and GitHub have diverged on '$branch'. Pull skipped. Tell the user and resolve it (git pull --rebase) before doing other work."
fi

jq -n --arg m "$msg" '{systemMessage: $m, hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: ($m + " Read PROGRESS.md for where work stopped.")}}'
exit 0
