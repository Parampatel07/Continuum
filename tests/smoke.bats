#!/usr/bin/env bats
# M0 smoke tests: the template files exist and the hooks are safe no-ops where they should be.
# Full hook behaviour tests come in M1.

load helpers

@test "template contains the engine files" {
  [ -x "$TEMPLATE/.claude/hooks/sync-start.sh" ]
  [ -x "$TEMPLATE/.claude/hooks/sync-end.sh" ]
  [ -f "$TEMPLATE/.claude/commands/handoff.md" ]
  [ -f "$TEMPLATE/.claude/commands/decide.md" ]
  [ -f "$TEMPLATE/.claude/settings.json" ]
}

@test "template settings.json is valid JSON" {
  jq -e '.hooks.SessionStart and .hooks.Stop' "$TEMPLATE/.claude/settings.json"
}

@test "CLAUDE block has start and end markers" {
  grep -q '<!-- continuum:start -->' "$TEMPLATE/CLAUDE.block.md"
  grep -q '<!-- continuum:end -->' "$TEMPLATE/CLAUDE.block.md"
}

@test "start hook exits 0 outside a git repo" {
  CLAUDE_PROJECT_DIR="$BATS_TEST_TMPDIR" run bash "$TEMPLATE/.claude/hooks/sync-start.sh"
  [ "$status" -eq 0 ]
}

@test "end hook exits 0 outside a git repo" {
  CLAUDE_PROJECT_DIR="$BATS_TEST_TMPDIR" run bash "$TEMPLATE/.claude/hooks/sync-end.sh" <<< '{}'
  [ "$status" -eq 0 ]
}

@test "end hook lets Claude stop when everything is pushed" {
  make_repo_pair
  CLAUDE_PROJECT_DIR="$WORK" run bash "$TEMPLATE/.claude/hooks/sync-end.sh" <<< '{}'
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "end hook blocks once when there is unpushed work" {
  make_repo_pair
  echo change >> "$WORK/README.md"
  CLAUDE_PROJECT_DIR="$WORK" run bash "$TEMPLATE/.claude/hooks/sync-end.sh" <<< '{}'
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | jq -r .decision)" = "block" ]
}

@test "start hook reports up to date on a clean clone" {
  make_repo_pair
  CLAUDE_PROJECT_DIR="$WORK" run bash "$TEMPLATE/.claude/hooks/sync-start.sh"
  [ "$status" -eq 0 ]
  printf '%s' "$output" | jq -e '.systemMessage | test("up to date")'
}
