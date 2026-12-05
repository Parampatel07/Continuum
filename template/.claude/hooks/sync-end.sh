#!/usr/bin/env bash
# Continuum Stop hook: before Claude finishes a reply, make sure work is saved to GitHub.
# 1st time: asks Claude to do the /handoff steps, commit and push (meaningful message).
# If Claude was already asked and something is still unsynced: commits and pushes itself.
# Baseline from the original kit; secret guard, config and protected branches are milestone M1.
input=$(cat)
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

dirty=$(git status --porcelain)
if git rev-parse -q --verify '@{u}' >/dev/null 2>&1; then
  ahead=$(git rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)
else
  ahead=1   # branch never pushed
fi

# Nothing to sync: let Claude stop.
[ -z "$dirty" ] && [ "$ahead" = "0" ] && exit 0

already_asked=$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)

if [ "$already_asked" != "true" ]; then
  jq -n '{decision: "block", reason: "Continuum sync: there is work not yet on GitHub. Before finishing: (1) follow the /handoff steps: add a session log file in docs/log/, rewrite PROGRESS.md as short current state only, put each new decision in its own file in docs/decisions/ and list new docs in docs/README.md, (2) git add -A and commit with a clear message, (3) git push -u origin HEAD. Then finish your reply."}'
  exit 0
fi

# Fallback: Claude already had its chance. Save everything ourselves.
git add -A
git diff --cached --quiet || git commit -q -m "auto-sync: save work in progress" || true
if git push -q -u origin HEAD 2>/dev/null; then
  jq -n '{systemMessage: "Sync: work auto-committed and pushed to GitHub."}'
else
  jq -n '{systemMessage: "Sync: push FAILED. Work is committed locally only. Run git push before switching devices."}'
fi
exit 0
