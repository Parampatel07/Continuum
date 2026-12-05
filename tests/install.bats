#!/usr/bin/env bats
# Installer: install.sh, or install.ps1 when HOOK_IMPL=pwsh|powershell. Same tests for both.

load helpers

ENGINE=".claude/hooks/continuum-lib.sh .claude/hooks/sync-start.sh .claude/hooks/sync-end.sh
.claude/hooks/continuum-lib.ps1 .claude/hooks/sync-start.ps1 .claude/hooks/sync-end.ps1
.claude/commands/handoff.md .claude/commands/decide.md .claude/commands/sync-status.md"

@test "install: fresh repo gets every file" {
  make_empty_repo
  run_install
  echo "$output"
  [ "$status" -eq 0 ]
  for f in $ENGINE .claude/continuum.json .claude/settings.json CLAUDE.md PROGRESS.md \
           docs/README.md docs/open-questions.md docs/decisions/README.md docs/decisions/TEMPLATE.md \
           docs/log/README.md .gitignore .gitattributes; do
    [ -f "$WORK/$f" ] || { echo "missing $f"; return 1; }
  done
  [ "$(count_hooks SessionStart sync-start.sh)" = 1 ]
  [ "$(count_hooks Stop sync-end.sh)" = 1 ]
  grep -qx '<!-- continuum:start -->' "$WORK/CLAUDE.md"
  grep -qx '.env' "$WORK/.gitignore"
  grep -qx '!.env.example' "$WORK/.gitignore"
  grep -qx '.claude/hooks/\*.sh text eol=lf' "$WORK/.gitattributes"
  echo "$output" | grep -q "installed"
}

@test "install: hook scripts are executable (not on Windows)" {
  case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) skip "no exec bit on Windows" ;; esac
  [ "$HOOK_IMPL" = bash ] || skip "the PowerShell installer does not set exec bits"
  make_empty_repo
  run_install
  [ -x "$WORK/.claude/hooks/sync-start.sh" ]
  [ -x "$WORK/.claude/hooks/sync-end.sh" ]
}

@test "install: running it twice changes nothing" {
  make_empty_repo
  run_install
  before=$(snapshot)
  run_install
  echo "$output"
  diff <(echo "$before") <(snapshot) || true
  [ "$status" -eq 0 ]
  echo "$output" | grep -q "Nothing changed"
  [ "$(snapshot)" = "$before" ]
}

@test "install: --dry-run changes nothing" {
  make_empty_repo
  run_install --dry-run
  [ "$status" -eq 0 ]
  echo "$output" | grep -q "created"
  [ -z "$(ls -A "$WORK" | grep -v '^.git$')" ]
}

@test "install: keeps other settings and hooks in settings.json" {
  make_empty_repo
  mkdir -p "$WORK/.claude"
  printf '%s\n' '{"permissions": {"allow": ["Bash(ls)"]}, "model": "x",' \
    '"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "echo mine"}]}]}}' > "$WORK/.claude/settings.json"
  run_install
  jqr -e '.permissions.allow[0] == "Bash(ls)" and .model == "x"' "$WORK/.claude/settings.json"
  jqr -e '[.hooks.Stop[].hooks[].command] | index("echo mine") != null' "$WORK/.claude/settings.json"
  [ "$(count_hooks Stop sync-end.sh)" = 1 ]
}

@test "install: keeps the user's CLAUDE.md text and adds the block once" {
  make_empty_repo
  printf '# My project\n\nMy rules.\n' > "$WORK/CLAUDE.md"
  run_install
  head -3 "$WORK/CLAUDE.md" | grep -q "My rules."
  [ "$(grep -c '<!-- continuum:start -->' "$WORK/CLAUDE.md")" = 1 ]
  run_install
  [ "$(grep -c '<!-- continuum:start -->' "$WORK/CLAUDE.md")" = 1 ]
}

@test "install: never touches existing PROGRESS.md and docs" {
  make_empty_repo
  mkdir -p "$WORK/docs/log"
  echo "my progress" > "$WORK/PROGRESS.md"
  echo "my log index" > "$WORK/docs/log/README.md"
  run_install --update --force
  [ "$(cat "$WORK/PROGRESS.md")" = "my progress" ]
  [ "$(cat "$WORK/docs/log/README.md")" = "my log index" ]
}

@test "install: only missing .gitignore lines are added, once" {
  make_empty_repo
  printf 'node_modules\n.env\n' > "$WORK/.gitignore"
  run_install
  [ "$(grep -cx '.env' "$WORK/.gitignore")" = 1 ]
  grep -qx 'node_modules' "$WORK/.gitignore"
  grep -qx '.claude/settings.local.json' "$WORK/.gitignore"
  run_install
  [ "$(grep -cx '.claude/settings.local.json' "$WORK/.gitignore")" = 1 ]
}

@test "install: .gitattributes keeps the user's lines, ignores CRLF, adds ours once" {
  make_empty_repo
  printf '*.png binary\r\n.claude/hooks/*.sh text eol=lf\r\n' > "$WORK/.gitattributes"
  run_install
  [ "$(grep -c 'eol=lf' "$WORK/.gitattributes")" = 1 ]
  grep -q 'png binary' "$WORK/.gitattributes"
}

@test "install: the .sh hooks stay LF after a commit with core.autocrlf=true" {
  make_empty_repo
  git -C "$WORK" config core.autocrlf true
  run_install
  git -C "$WORK" add -A
  git -C "$WORK" commit -q -m add
  rm -f "$WORK/.claude/hooks/sync-end.sh"
  git -C "$WORK" checkout -q -- .claude/hooks/sync-end.sh
  if grep -q $'\r' "$WORK/.claude/hooks/sync-end.sh"; then false; fi
}

@test "install: an edited engine file is kept unless --update or --force" {
  make_empty_repo
  run_install
  echo "# my change" >> "$WORK/.claude/commands/handoff.md"
  run_install
  echo "$output" | grep "handoff.md" | grep -q "skipped"
  grep -q "# my change" "$WORK/.claude/commands/handoff.md"
  run_install --update
  if grep -q "# my change" "$WORK/.claude/commands/handoff.md"; then false; fi
  echo "# my change" >> "$WORK/.claude/commands/decide.md"
  run_install --force
  if grep -q "# my change" "$WORK/.claude/commands/decide.md"; then false; fi
}

@test "install: upgrading from the original kit replaces its hooks instead of adding duplicates" {
  make_empty_repo
  mkdir -p "$WORK/.claude/hooks"
  cat > "$WORK/.claude/settings.json" <<'JSON'
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/sync-start.sh\"", "timeout": 30 }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/sync-end.sh\"", "timeout": 60 }] }]
  }
}
JSON
  echo "old kit" > "$WORK/.claude/hooks/sync-end.sh"
  run_install --update
  [ "$(count_hooks SessionStart sync-start)" = 1 ]
  [ "$(count_hooks Stop sync-end)" = 1 ]
  jqr -e '.hooks.Stop[0].hooks[0].statusMessage | contains("Continuum")' "$WORK/.claude/settings.json"
  grep -q "continuum-lib.sh" "$WORK/.claude/hooks/sync-end.sh"
}

@test "install: --docs-dir puts docs there and points the commands at it" {
  make_empty_repo
  run_install --docs-dir notes
  [ -f "$WORK/notes/log/README.md" ]
  [ -f "$WORK/notes/decisions/TEMPLATE.md" ]
  [ ! -d "$WORK/docs" ]
  grep -q '"docsDir": "notes"' "$WORK/.claude/continuum.json"
  grep -q "notes/log/" "$WORK/.claude/commands/handoff.md"
  grep -q "notes/decisions/" "$WORK/CLAUDE.md"
}

@test "install: --no-docs installs the engine only" {
  make_empty_repo
  run_install --no-docs
  [ -f "$WORK/.claude/hooks/sync-end.sh" ]
  [ ! -e "$WORK/PROGRESS.md" ]
  [ ! -e "$WORK/docs" ]
}

@test "install: --shell powershell writes exec-form PowerShell hooks" {
  make_empty_repo
  run_install --shell powershell
  jqr -e '.hooks.Stop[0].hooks[0].command == "powershell.exe"' "$WORK/.claude/settings.json"
  jqr -e '.hooks.Stop[0].hooks[0].args[-1] == "${CLAUDE_PROJECT_DIR}/.claude/hooks/sync-end.ps1"' "$WORK/.claude/settings.json"
  grep -q '"shell": "powershell"' "$WORK/.claude/continuum.json"
  run_install --shell bash
  jqr -e '.hooks.Stop[0].hooks[0].command | startswith("bash ")' "$WORK/.claude/settings.json"
  [ "$(count_hooks Stop sync-end)" = 1 ]
}

@test "install: outside a git repo it fails with a message" {
  WORK="$BATS_TEST_TMPDIR/plain"; mkdir -p "$WORK"
  run_install
  [ "$status" -ne 0 ]
  echo "$output" | grep -q "inside a git repository"
}

@test "install: warns when there is no remote, installs anyway" {
  WORK="$BATS_TEST_TMPDIR/local"; git init -q "$WORK"
  run_install
  [ "$status" -eq 0 ]
  echo "$output" | grep -q "no git remote named 'origin'"
  [ -f "$WORK/.claude/hooks/sync-end.sh" ]
}

@test "install: broken settings.json is left alone and reported" {
  make_empty_repo
  mkdir -p "$WORK/.claude"
  echo '{ not json' > "$WORK/.claude/settings.json"
  run_install
  echo "$output" | grep "settings.json" | grep -q "error"
  [ "$(cat "$WORK/.claude/settings.json")" = "{ not json" ]
  [ -f "$WORK/.claude/hooks/sync-end.sh" ]
}

@test "install: CLAUDE.md with a start marker but no end marker is not touched" {
  make_empty_repo
  printf '# Mine\n<!-- continuum:start -->\nhalf\n' > "$WORK/CLAUDE.md"
  before=$(cat "$WORK/CLAUDE.md")
  run_install
  echo "$output" | grep "CLAUDE.md" | grep -q "skipped"
  [ "$(cat "$WORK/CLAUDE.md")" = "$before" ]
}

@test "install: --update refreshes the CLAUDE.md block in place" {
  make_empty_repo
  printf '# Mine\n\nTop.\n' > "$WORK/CLAUDE.md"
  run_install
  printf 'Bottom.\n' >> "$WORK/CLAUDE.md"
  sed -i.bak 's/^### Sync rules$/### Old rules/' "$WORK/CLAUDE.md" && rm -f "$WORK/CLAUDE.md.bak"
  run_install --update
  grep -q '^### Sync rules$' "$WORK/CLAUDE.md"
  if grep -q '^### Old rules$' "$WORK/CLAUDE.md"; then false; fi
  [ "$(tail -1 "$WORK/CLAUDE.md")" = "Bottom." ]
  head -3 "$WORK/CLAUDE.md" | grep -q "Top."
}

@test "uninstall: restores CLAUDE.md and settings.json, keeps the user's docs" {
  make_empty_repo
  printf '# My project\n\nMy rules.\n' > "$WORK/CLAUDE.md"
  mkdir -p "$WORK/.claude"
  printf '%s\n' '{"permissions": {"allow": ["Bash(ls)"]}}' > "$WORK/.claude/settings.json"
  orig_claude=$(cat "$WORK/CLAUDE.md")
  run_install
  run_install --uninstall
  [ "$status" -eq 0 ]
  [ "$(cat "$WORK/CLAUDE.md")" = "$orig_claude" ]
  jqr -e '. == {"permissions": {"allow": ["Bash(ls)"]}}' "$WORK/.claude/settings.json"
  for f in $ENGINE .claude/continuum.json; do [ ! -e "$WORK/$f" ] || { echo "left $f"; return 1; }; done
  [ -f "$WORK/PROGRESS.md" ]
  [ -f "$WORK/docs/log/README.md" ]
}

@test "uninstall: removes files Continuum created and nothing else" {
  make_empty_repo
  run_install
  run_install --uninstall
  echo "$output"
  find "$WORK/.claude" 2>/dev/null || true
  [ ! -e "$WORK/.claude" ]
  [ ! -e "$WORK/CLAUDE.md" ]
  [ -f "$WORK/PROGRESS.md" ]
}

@test "install: the installed hooks work end to end" {
  make_empty_repo
  run_install
  git -C "$WORK" add -A
  git -C "$WORK" commit -q -m "Add Continuum"
  git -C "$WORK" push -q -u origin feature 2>/dev/null
  HOOKS="$WORK/.claude/hooks"
  run_end
  [ -z "$output" ]
  echo change >> "$WORK/PROGRESS.md"
  run_end
  [ "$(jfield .decision)" = block ]
  run_start
  jfield .systemMessage | grep -q "uncommitted local changes"
}

@test "install: perl fallback for settings.json (bash installer)" {
  [ "$HOOK_IMPL" = bash ] || skip "bash installer only"
  command -v perl >/dev/null && perl -MJSON::PP -e1 2>/dev/null || skip "no perl JSON::PP"
  make_empty_repo
  mkdir -p "$WORK/.claude"
  printf '%s\n' '{"model": "x", "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "echo mine"}]}]}}' > "$WORK/.claude/settings.json"
  CONTINUUM_JSON_TOOL=perl run_install
  jqr -e '.model == "x"' "$WORK/.claude/settings.json"
  [ "$(count_hooks Stop sync-end.sh)" = 1 ]
  before=$(snapshot)
  CONTINUUM_JSON_TOOL=perl run_install
  echo "$output"
  diff <(echo "$before") <(snapshot) || true
  [ "$(snapshot)" = "$before" ]
  CONTINUUM_JSON_TOOL=perl run_install --uninstall
  jqr -e '. == {"model": "x", "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "echo mine"}]}]}}' "$WORK/.claude/settings.json"
}

@test "install: bash and PowerShell installers write the same settings.json" {
  [ "$HOOK_IMPL" != bash ] || skip "needs a PowerShell run"
  make_empty_repo
  mkdir -p "$WORK/.claude"
  printf '%s\n' '{"model": "x", "env": {"A": "1"}, "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "echo \"q\""}]}]}}' > "$WORK/.claude/settings.json"
  cp "$WORK/.claude/settings.json" "$BATS_TEST_TMPDIR/orig.json"
  run_install
  cp "$WORK/.claude/settings.json" "$BATS_TEST_TMPDIR/ps.json"
  cp "$BATS_TEST_TMPDIR/orig.json" "$WORK/.claude/settings.json"
  command -v python3 >/dev/null || skip "no python3 for the bash installer"
  (cd "$WORK" && bash "$REPO_ROOT/install.sh" >/dev/null)
  diff <(tr -d '\r' < "$BATS_TEST_TMPDIR/ps.json") <(tr -d '\r' < "$WORK/.claude/settings.json")
}
