# Shared helpers for bats tests.
# shellcheck shell=bash

REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
TEMPLATE="$REPO_ROOT/template"
HOOKS="$TEMPLATE/.claude/hooks"
# Bash used to run the hooks. CI sets HOOK_BASH=/bin/bash on macOS to test bash 3.2.
HOOK_BASH="${HOOK_BASH:-bash}"
export REPO_ROOT TEMPLATE HOOKS HOOK_BASH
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

run_start() {
  CLAUDE_PROJECT_DIR="${1:-$WORK}" run "$HOOK_BASH" "$HOOKS/sync-start.sh" </dev/null
}

# run_end [stdin-json] [dir]
run_end() {
  local input='{}'
  [ -n "${1:-}" ] && input=$1
  CLAUDE_PROJECT_DIR="${2:-$WORK}" run "$HOOK_BASH" "$HOOKS/sync-end.sh" <<< "$input"
}

run_end_fallback() {
  run_end '{"stop_hook_active": true}' "${1:-$WORK}"
}

# Read a field from the hook's JSON output (fails the test if output is not valid JSON).
# shellcheck disable=SC2154  # $output is set by bats `run`
jfield() {
  printf '%s' "$output" | jq -er "$1"
}

remote_log() {
  git --git-dir="$ORIGIN" log --format=%s "${1:-feature}"
}

remote_files() {
  git --git-dir="$ORIGIN" ls-tree -r --name-only "${1:-feature}"
}
