# Shared helpers for bats tests.
# shellcheck shell=bash

REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
TEMPLATE="$REPO_ROOT/template"
HOOKS="$TEMPLATE/.claude/hooks"
# Which hooks to test: HOOK_IMPL unset or "bash" -> the .sh hooks, run with $HOOK_BASH
# (CI sets HOOK_BASH=/bin/bash on macOS to test bash 3.2).
# HOOK_IMPL=pwsh or HOOK_IMPL=powershell -> the .ps1 hooks, run with that PowerShell.
# The same tests run against both, so the two versions must behave the same.
HOOK_BASH="${HOOK_BASH:-bash}"
HOOK_IMPL="${HOOK_IMPL:-bash}"
export REPO_ROOT TEMPLATE HOOKS HOOK_BASH HOOK_IMPL
export CONTINUUM_RETRY_DELAY=0
unset CONTINUUM_DISABLE

git_id() {
  git -C "$1" config user.name "continuum-test"
  git -C "$1" config user.email "test@example.invalid"
  git -C "$1" config commit.gpgsign false
}

# A bare ORIGIN and a clone WORK on branch "feature" with one pushed commit.
make_repo_pair() {
  ORIGIN="$BATS_TEST_TMPDIR/origin.git"
  WORK="$BATS_TEST_TMPDIR/work"
  git init -q --bare "$ORIGIN"
  git clone -q "$ORIGIN" "$WORK" 2>/dev/null
  git_id "$WORK"
  git -C "$WORK" symbolic-ref HEAD refs/heads/feature
  echo hello > "$WORK/README.md"
  git -C "$WORK" add README.md
  git -C "$WORK" commit -q -m init
  git -C "$WORK" push -q -u origin feature 2>/dev/null
  export ORIGIN WORK
}

# A second clone OTHER of ORIGIN, on the same branch (a second device).
make_other_clone() {
  OTHER="$BATS_TEST_TMPDIR/other"
  git clone -q -b "${1:-feature}" "$ORIGIN" "$OTHER" 2>/dev/null
  git_id "$OTHER"
  export OTHER
}

# Push a new commit from OTHER (simulates work done on the other device).
push_from_other() {
  make_other_clone
  echo "$1" >> "$OTHER/README.md"
  git -C "$OTHER" commit -q -am "other: $1"
  git -C "$OTHER" push -q 2>/dev/null
}

# Write .claude/continuum.json in WORK, commit and push it so the tree stays clean.
write_config() {
  mkdir -p "$WORK/.claude"
  printf '%s\n' "$1" > "$WORK/.claude/continuum.json"
  git -C "$WORK" add .claude/continuum.json
  git -C "$WORK" commit -q -m config
  git -C "$WORK" push -q 2>/dev/null || true
}

# Path as the hook's interpreter expects it (Windows path for PowerShell under Git Bash).
native_path() {
  if [ "$HOOK_IMPL" != bash ] && command -v cygpath >/dev/null 2>&1; then cygpath -w "$1"; else printf '%s' "$1"; fi
}

# hook_cmd start|end -> the command line that runs that hook
hook_cmd() {
  if [ "$HOOK_IMPL" = bash ]; then
    HOOK_CMD=("$HOOK_BASH" "$HOOKS/sync-$1.sh")
  else
    HOOK_CMD=("$HOOK_IMPL" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(native_path "$HOOKS/sync-$1.ps1")")
  fi
}

run_start() {
  hook_cmd start
  CLAUDE_PROJECT_DIR="$(native_path "${1:-$WORK}")" run "${HOOK_CMD[@]}" </dev/null
}

# run_end [stdin-json] [dir]
run_end() {
  local input='{}'
  [ -n "${1:-}" ] && input=$1
  hook_cmd end
  CLAUDE_PROJECT_DIR="$(native_path "${2:-$WORK}")" run "${HOOK_CMD[@]}" <<< "$input"
}

run_end_fallback() {
  run_end '{"stop_hook_active": true}' "${1:-$WORK}"
}

# Read a field from the hook's JSON output (fails the test if output is not valid JSON).
# jq for tests: jq on Windows prints CRLF line endings, so drop the CRs.
jqr() {
  jq "$@" | tr -d '\r'
  return "${PIPESTATUS[0]}"
}

# shellcheck disable=SC2154  # $output is set by bats `run`
jfield() {
  printf '%s' "$output" | jqr -er "$1"
}

remote_log() {
  git --git-dir="$ORIGIN" log --format=%s "${1:-feature}"
}

remote_files() {
  git --git-dir="$ORIGIN" ls-tree -r --name-only "${1:-feature}"
}

# ---------- installer ----------

# run_install [bash-style flags...]: runs install.sh, or install.ps1 when HOOK_IMPL is PowerShell
# (flags translated, e.g. --dry-run -> -DryRun). Runs in $WORK.
run_install() {
  local args=() a
  if [ "$HOOK_IMPL" = bash ]; then
    cd "$WORK" && run "$HOOK_BASH" "$REPO_ROOT/install.sh" "$@"
    return
  fi
  while [ $# -gt 0 ]; do
    a=$1; shift
    case "$a" in
      --dry-run) args+=(-DryRun) ;;
      --update) args+=(-Update) ;;
      --force) args+=(-Force) ;;
      --uninstall) args+=(-Uninstall) ;;
      --no-docs) args+=(-NoDocs) ;;
      --docs-dir) args+=(-DocsDir "$1"); shift ;;
      --shell) args+=(-Shell "$1"); shift ;;
      --source) args+=(-Source "$(native_path "$1")"); shift ;;
      *) args+=("$a") ;;
    esac
  done
  cd "$WORK" && run "$HOOK_IMPL" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(native_path "$REPO_ROOT/install.ps1")" "${args[@]}"
}

# A clone WORK with a remote but no commits and no files.
make_empty_repo() {
  ORIGIN="$BATS_TEST_TMPDIR/origin.git"
  WORK="$BATS_TEST_TMPDIR/work"
  git init -q --bare "$ORIGIN"
  git clone -q "$ORIGIN" "$WORK" 2>/dev/null
  git_id "$WORK"
  git -C "$WORK" symbolic-ref HEAD refs/heads/feature
  export ORIGIN WORK
}

# Checksums of every file in WORK outside .git, to prove a run changed nothing.
snapshot() {
  (cd "$WORK" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done)
}

# Number of Continuum hooks for an event in WORK's settings.json.
count_hooks() { # event marker
  jqr "[.hooks.$1[]?.hooks[]? | select(((.command // \"\") + ((.args // []) | join(\" \"))) | contains(\"$2\"))] | length" "$WORK/.claude/settings.json"
}
