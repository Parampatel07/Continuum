#!/usr/bin/env bats
# SessionStart hook: pulls safely, never overwrites or merges diverged work.

load helpers

@test "start: does nothing outside a git repo" {
  run_start "$BATS_TEST_TMPDIR"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "start: CONTINUUM_DISABLE=1 skips the hook" {
  make_repo_pair
  CONTINUUM_DISABLE=1 run_start
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "start: reports up to date and tells Claude to read PROGRESS.md" {
  make_repo_pair
  run_start
  [ "$status" -eq 0 ]
  jfield .systemMessage | grep -q "up to date"
  jfield .hookSpecificOutput.additionalContext | grep -q "PROGRESS.md"
}

@test "start: pulls new commits from the other device" {
  make_repo_pair
  push_from_other "from phone"
  run_start
  [ "$status" -eq 0 ]
  jfield .systemMessage | grep -q "pulled 1 new commit"
  grep -q "from phone" "$WORK/README.md"
}

@test "start: local commits not pushed yet are reported" {
  make_repo_pair
  echo local >> "$WORK/README.md"
  git -C "$WORK" commit -q -am local
  run_start
  jfield .systemMessage | grep -q "1 local commit(s) are not on 'origin' yet"
}

@test "start: skips the pull when there are uncommitted changes" {
  make_repo_pair
  push_from_other "from phone"
  echo "my edit" >> "$WORK/notes.txt"
  run_start
  jfield .systemMessage | grep -q "pull was skipped"
  if grep -q "from phone" "$WORK/README.md"; then false; fi
  [ -f "$WORK/notes.txt" ]
}

@test "start: does not merge diverged branches" {
  make_repo_pair
  push_from_other "from phone"
  echo local >> "$WORK/other.txt"
  git -C "$WORK" add other.txt
  git -C "$WORK" commit -q -m local
  before=$(git -C "$WORK" rev-parse HEAD)
  run_start
  jfield .systemMessage | grep -q "diverged"
  [ "$(git -C "$WORK" rev-parse HEAD)" = "$before" ]
}

@test "start: branch not on the remote yet" {
  make_repo_pair
  git -C "$WORK" checkout -q -b new-branch
  run_start
  jfield .systemMessage | grep -q "not on 'origin' yet"
}

@test "start: no remote" {
  make_repo_pair
  git -C "$WORK" remote remove origin
  run_start
  jfield .systemMessage | grep -q "no remote named 'origin'"
}

@test "start: remote unreachable" {
  make_repo_pair
  git -C "$WORK" remote set-url origin "$BATS_TEST_TMPDIR/does-not-exist.git"
  run_start
  [ "$status" -eq 0 ]
  jfield .systemMessage | grep -q "could not reach"
}

@test "start: detached HEAD" {
  make_repo_pair
  git -C "$WORK" checkout -q --detach
  run_start
  jfield .systemMessage | grep -q "detached"
}

@test "start: rebase in progress" {
  make_repo_pair
  mkdir "$(git -C "$WORK" rev-parse --absolute-git-dir)/rebase-merge"
  run_start
  jfield .systemMessage | grep -q "rebase is in progress"
}

@test "start: cloud branch claude/* gets a note to record it" {
  make_repo_pair
  git -C "$WORK" checkout -q -b claude/test-branch
  git -C "$WORK" push -q -u origin claude/test-branch 2>/dev/null
  run_start
  jfield .hookSpecificOutput.additionalContext | grep -q "cloud session branch"
}

@test "start: works in a shallow clone" {
  make_repo_pair
  push_from_other "one"
  SHALLOW="$BATS_TEST_TMPDIR/shallow"
  git clone -q --depth 1 -b feature "file://$ORIGIN" "$SHALLOW" 2>/dev/null
  run_start "$SHALLOW"
  jfield .systemMessage | grep -q "up to date"
}

@test "start: uses the remote name from config" {
  make_repo_pair
  write_config '{"remote": "upstream"}'
  git -C "$WORK" remote rename origin upstream
  run_start
  jfield .systemMessage | grep -q "up to date with upstream/feature"
}
