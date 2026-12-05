#!/usr/bin/env bats
# Stop hook: asks Claude for a handoff once, then saves work itself, safely.

load helpers

@test "end: does nothing outside a git repo" {
  run_end '{}' "$BATS_TEST_TMPDIR"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "end: CONTINUUM_DISABLE=1 skips the hook" {
  make_repo_pair
  echo x >> "$WORK/README.md"
  CONTINUUM_DISABLE=1 run_end
  [ -z "$output" ]
}

@test "end: everything pushed -> lets Claude stop" {
  make_repo_pair
  run_end
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "end: uncommitted work -> blocks once with handoff steps" {
  make_repo_pair
  echo x >> "$WORK/README.md"
  run_end
  [ "$(jfield .decision)" = block ]
  jfield .reason | grep -q "docs/log/"
  jfield .reason | grep -q "git push -u origin HEAD"
}

@test "end: committed but not pushed -> blocks" {
  make_repo_pair
  echo x >> "$WORK/README.md"
  git -C "$WORK" commit -q -am local
  run_end
  [ "$(jfield .decision)" = block ]
}

@test "end: block message uses docsDir and progressMaxLines from config" {
  make_repo_pair
  write_config '{"docsDir": "notes", "progressMaxLines": 30}'
  echo x >> "$WORK/README.md"
  run_end
  jfield .reason | grep -q "notes/log/"
  jfield .reason | grep -q "under ~30 lines"
}

@test "end: fallback commits and pushes" {
  make_repo_pair
  echo x >> "$WORK/README.md"
  echo new > "$WORK/new.txt"
  run_end_fallback
  jfield .systemMessage | grep -q "Pushed to origin/feature"
  [ "$(remote_log | head -1)" = "auto-sync: save work in progress" ]
  remote_files | grep -qx new.txt
  [ -z "$(git -C "$WORK" status --porcelain)" ]
}

@test "end: a branch never pushed is pushed with upstream" {
  make_repo_pair
  git -C "$WORK" checkout -q -b fresh
  echo x > "$WORK/f.txt"
  run_end_fallback
  jfield .systemMessage | grep -q "Pushed to origin/fresh"
  remote_files fresh | grep -qx f.txt
  [ "$(git -C "$WORK" rev-parse --abbrev-ref '@{u}')" = "origin/fresh" ]
}

@test "end: first commit into an empty remote" {
  ORIGIN="$BATS_TEST_TMPDIR/origin.git"; WORK="$BATS_TEST_TMPDIR/work"
  git init -q --bare "$ORIGIN"
  git clone -q "$ORIGIN" "$WORK" 2>/dev/null
  git_id "$WORK"
  git -C "$WORK" symbolic-ref HEAD refs/heads/feature
  echo a > "$WORK/a.txt"
  run_end
  [ "$(jfield .decision)" = block ]
  run_end_fallback
  jfield .systemMessage | grep -q "Pushed"
  remote_files | grep -qx a.txt
}

@test "end: secret files alone do not block" {
  make_repo_pair
  echo "TOKEN=x" > "$WORK/.env"
  run_end
  [ -z "$output" ]
}

@test "end: block message warns about secret files" {
  make_repo_pair
  echo x >> "$WORK/README.md"
  echo "TOKEN=x" > "$WORK/.env"
  run_end
  jfield .reason | grep -q "Do NOT commit these files"
  jfield .reason | grep -q "\.env"
}

@test "end: fallback never commits secret files" {
  make_repo_pair
  echo x >> "$WORK/README.md"
  echo "TOKEN=x" > "$WORK/.env"
  mkdir -p "$WORK/keys" && echo k > "$WORK/keys/server.pem"
  run_end_fallback
  jfield .systemMessage | grep -q "Pushed"
  jfield .systemMessage | grep -q "look like secrets"
  if remote_files | grep -q "\.env"; then false; fi
  if remote_files | grep -q "server.pem"; then false; fi
  [ -f "$WORK/.env" ]
  git -C "$WORK" status --porcelain | grep -q "?? .env"
}

@test "end: fallback unstages a secret file that was already staged" {
  make_repo_pair
  echo x >> "$WORK/README.md"
  echo "TOKEN=x" > "$WORK/.env"
  git -C "$WORK" add .env
  run_end_fallback
  if remote_files | grep -q "\.env"; then false; fi
  [ -f "$WORK/.env" ]
}

@test "end: .env.example is committed normally" {
  make_repo_pair
  echo "TOKEN=" > "$WORK/.env.example"
  run_end_fallback
  remote_files | grep -qx .env.example
}

@test "end: refuses to push commits that contain secret files" {
  make_repo_pair
  echo "TOKEN=x" > "$WORK/.env"
  git -C "$WORK" add .env
  git -C "$WORK" commit -q -m "oops"
  run_end
  jfield .reason | grep -q "WARNING"
  run_end_fallback
  jfield .systemMessage | grep -q "Push REFUSED"
  if remote_files | grep -q "\.env"; then false; fi
}

@test "end: protected branch -> commits but does not push" {
  make_repo_pair
  git -C "$WORK" checkout -q -b main
  git -C "$WORK" push -q -u origin main 2>/dev/null
  echo x >> "$WORK/README.md"
  run_end_fallback
  jfield .systemMessage | grep -q "Work auto-committed"
  jfield .systemMessage | grep -q "protected branch"
  [ "$(git -C "$WORK" log -1 --format=%s)" = "auto-sync: save work in progress" ]
  [ "$(remote_log main | head -1)" = "init" ]
}

@test "end: protectedBranches [] allows pushing main" {
  make_repo_pair
  git -C "$WORK" checkout -q -b main
  git -C "$WORK" push -q -u origin main 2>/dev/null
  write_config '{"protectedBranches": []}'
  echo x >> "$WORK/README.md"
  run_end_fallback
  jfield .systemMessage | grep -q "Pushed to origin/main"
}

@test "end: autoPush false -> commits, does not push" {
  make_repo_pair
  write_config '{"autoPush": false}'
  echo x >> "$WORK/README.md"
  run_end_fallback
  jfield .systemMessage | grep -q "autoPush is off"
  [ "$(remote_log | head -1)" = "config" ]
}

@test "end: autoCommit false -> nothing committed" {
  make_repo_pair
  write_config '{"autoCommit": false}'
  echo x >> "$WORK/README.md"
  run_end_fallback
  jfield .systemMessage | grep -q "autoCommit is off"
  [ "$(git -C "$WORK" log -1 --format=%s)" = "config" ]
}

@test "end: blockOnStop false -> saves without asking Claude" {
  make_repo_pair
  write_config '{"blockOnStop": false}'
  echo x >> "$WORK/README.md"
  run_end
  jfield .systemMessage | grep -q "Pushed"
}

@test "end: no remote -> asks to commit only, fallback commits locally" {
  make_repo_pair
  git -C "$WORK" remote remove origin
  echo x >> "$WORK/README.md"
  run_end
  jfield .reason | grep -q "no remote named 'origin'"
  run_end_fallback
  jfield .systemMessage | grep -q "Work auto-committed"
  [ "$(git -C "$WORK" log -1 --format=%s)" = "auto-sync: save work in progress" ]
  run_end
  [ -z "$output" ]
}

@test "end: push rejected when the remote moved -> local commit kept" {
  make_repo_pair
  push_from_other "phone"
  echo x >> "$WORK/mine.txt"
  run_end_fallback
  jfield .systemMessage | grep -q "Push REJECTED"
  [ "$(git -C "$WORK" log -1 --format=%s)" = "auto-sync: save work in progress" ]
}

@test "end: push fails on network error -> retries and reports" {
  make_repo_pair
  git -C "$WORK" remote set-url --push origin "$BATS_TEST_TMPDIR/gone.git"
  echo x >> "$WORK/README.md"
  run_end_fallback
  jfield .systemMessage | grep -q "Push FAILED"
  [ "$(git -C "$WORK" log -1 --format=%s)" = "auto-sync: save work in progress" ]
}

@test "end: detached HEAD -> no commit, warns" {
  make_repo_pair
  git -C "$WORK" checkout -q --detach
  echo x >> "$WORK/README.md"
  head=$(git -C "$WORK" rev-parse HEAD)
  run_end_fallback
  jfield .systemMessage | grep -q "detached"
  [ "$(git -C "$WORK" rev-parse HEAD)" = "$head" ]
}

@test "end: merge in progress -> no commit, warns" {
  make_repo_pair
  echo x >> "$WORK/README.md"
  git -C "$WORK" rev-parse HEAD > "$(git -C "$WORK" rev-parse --absolute-git-dir)/MERGE_HEAD"
  run_end_fallback
  jfield .systemMessage | grep -q "merge is in progress"
  [ "$(git -C "$WORK" log -1 --format=%s)" = "init" ]
}

@test "end: renamed file is committed as a rename" {
  make_repo_pair
  git -C "$WORK" mv README.md README2.md
  run_end_fallback
  remote_files | grep -qx README2.md
  if remote_files | grep -qx README.md; then false; fi
}

@test "end: file names with spaces and quotes" {
  make_repo_pair
  echo x > "$WORK/my \"odd\" file.txt"
  run_end
  [ "$(jfield .decision)" = block ]
  run_end_fallback
  remote_files | grep -q 'odd'
}
