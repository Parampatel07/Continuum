#!/usr/bin/env bash
# Capture real installer and hook output for the demo GIF, in throwaway repos.
# Usage: scripts/demo/capture.sh <work-dir>   (then: python3 scripts/demo/events.py <work-dir>)
set -eu
REPO=$(cd "$(dirname "$0")/../.." && pwd)
S=${1:?work dir}
rm -rf "$S" && mkdir -p "$S/code"
cd "$S"
git init -q --bare origin.git
git clone -q origin.git code/my-app 2>/dev/null
cd code/my-app
git config user.name demo && git config user.email demo@example.invalid
git symbolic-ref HEAD refs/heads/main
echo "# my-app" > README.md && git add -A && git commit -qm init && git push -qu origin main 2>/dev/null
"$REPO/install.sh" > "$S/out-install.txt"
git add -A && git commit -qm "Add Continuum" && git push -q 2>/dev/null
(cd "$S" && git clone -q -b main origin.git phone 2>/dev/null)
# shellcheck disable=SC2016  # backticks are literal Markdown
printf '# Progress / handoff\n> Current state only.\n\n**Last updated:** 2026-12-05 · **Device:** laptop · **Branch:** `main`\n\n## Current state\n- Login page done, tests pass.\n\n## Next step\n- Add password reset.\n' > PROGRESS.md
echo "export const login = () => {}" > login.js
echo '{}' | CLAUDE_PROJECT_DIR=$PWD bash .claude/hooks/sync-end.sh > "$S/out-stop1.json"
mkdir -p docs/log && echo "# login page" > docs/log/2026-12-05-login-page.md
git add -A && git commit -qm "Login page; session handoff" && git push -q 2>/dev/null
cd "$S/phone" && CLAUDE_PROJECT_DIR=$PWD bash .claude/hooks/sync-start.sh > "$S/out-start.json"
echo "captured in $S"
