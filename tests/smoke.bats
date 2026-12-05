#!/usr/bin/env bats
# The template has every file the installer will copy, and the JSON files are valid.

load helpers

@test "template contains the engine files" {
  [ -x "$HOOKS/sync-start.sh" ]
  [ -x "$HOOKS/sync-end.sh" ]
  [ -f "$HOOKS/continuum-lib.sh" ]
  [ -f "$HOOKS/sync-start.ps1" ]
  [ -f "$HOOKS/sync-end.ps1" ]
  [ -f "$HOOKS/continuum-lib.ps1" ]
  [ -f "$TEMPLATE/.claude/commands/handoff.md" ]
  [ -f "$TEMPLATE/.claude/commands/decide.md" ]
  [ -f "$TEMPLATE/.claude/commands/sync-status.md" ]
}

@test "template settings.json and continuum.json are valid JSON" {
  jq -e '.hooks.SessionStart and .hooks.Stop' "$TEMPLATE/.claude/settings.json"
  jq -e '.protectedBranches and (.autoCommit == true)' "$TEMPLATE/.claude/continuum.json"
}

@test "CLAUDE block has start and end markers" {
  grep -q '<!-- continuum:start -->' "$TEMPLATE/CLAUDE.block.md"
  grep -q '<!-- continuum:end -->' "$TEMPLATE/CLAUDE.block.md"
}

@test "hooks do not need jq" {
  if grep -v '^[[:space:]]*#' "$HOOKS"/*.sh | grep -n '\bjq\b'; then false; fi
}
