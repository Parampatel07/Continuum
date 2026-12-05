#!/usr/bin/env bash
# Continuum Stop hook: before Claude finishes a reply, make sure work is saved to the remote.
# 1st time: asks Claude to do the /handoff steps, commit and push.
# If Claude was already asked and work is still unsynced: commits (never secret files) and
# pushes by itself, unless the config says otherwise or the branch is protected.
# Set CONTINUUM_DISABLE=1 to skip.
input=$(cat 2>/dev/null)
[ "${CONTINUUM_DISABLE:-0}" = "1" ] && exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

# shellcheck source=SCRIPTDIR/continuum-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/continuum-lib.sh" || exit 0

continuum_load_config
continuum_load_secret_patterns
remote=$(continuum_cfg_str remote origin)
docs=$(continuum_cfg_str docsDir docs)
max_lines=$(continuum_cfg_num progressMaxLines 40)
auto_commit=$(continuum_cfg_bool autoCommit true)
auto_push=$(continuum_cfg_bool autoPush true)
block_on_stop=$(continuum_cfg_bool blockOnStop true)
protected=$(continuum_cfg_array protectedBranches main master)

branch=$(continuum_branch)
continuum_scan_changes

op=$(continuum_operation_in_progress)
if [ -n "$op" ]; then
  [ -n "$CONTINUUM_SAFE_PATHS" ] && continuum_emit_message "Continuum: a $op is in progress, so nothing was committed or pushed. Finish or abort it, then commit and push."
  exit 0
fi

if [ -z "$branch" ]; then
  [ -n "$CONTINUUM_SAFE_PATHS" ] && continuum_emit_message "Continuum: HEAD is detached (not on a branch), so nothing was committed or pushed. Create a branch (git switch -c <name>) to keep this work."
  exit 0
fi

has_remote=false
continuum_has_remote "$remote" && has_remote=true

# What would be pushed: the range of local commits not on the remote.
range=""
if [ "$has_remote" = true ] && git rev-parse --verify -q HEAD >/dev/null; then
  if git rev-parse -q --verify '@{u}' >/dev/null 2>&1; then
    range="@{u}..HEAD"
  elif git rev-parse --verify -q "refs/remotes/$remote/$branch" >/dev/null; then
    range="$remote/$branch..HEAD"
  else
    range="HEAD --not --remotes=$remote"
  fi
fi

count_ahead() {
  if [ -z "$range" ]; then
    # A first commit on a branch that was unborn before needs a range now.
    if [ "$has_remote" = true ] && git rev-parse --verify -q HEAD >/dev/null; then
      range="HEAD --not --remotes=$remote"
    else
      echo 0
      return
    fi
  fi
  # shellcheck disable=SC2086
  git rev-list --count $range 2>/dev/null || echo 0
}

ahead=$(count_ahead)

# Nothing to sync (secret files alone don't count): let Claude stop.
[ -z "$CONTINUUM_SAFE_PATHS" ] && [ "$ahead" = "0" ] && exit 0

secrets=$(continuum_join "$CONTINUUM_SECRET_PATHS")
outgoing_secrets=""
[ -n "$range" ] && outgoing_secrets=$(continuum_join "$(continuum_outgoing_secrets "$range")")

is_protected=false
while IFS= read -r p; do
  [ -n "$p" ] && [ "$p" = "$branch" ] && is_protected=true
done <<EOF
$protected
EOF

already_asked=false
printf '%s' "$input" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && already_asked=true

# ---------- Step 1: ask Claude to do a proper handoff ----------
if [ "$block_on_stop" = true ] && [ "$already_asked" = false ]; then
  if [ "$has_remote" = true ]; then
    push_step="(3) git push -u $remote HEAD."
  else
    push_step="(3) there is no remote named '$remote', so only commit, and tell the user to add one."
  fi
  reason="Continuum sync: there is work on branch '$branch' that is not yet on '$remote'. Before finishing: (1) do the /handoff steps: add a session log in $docs/log/, rewrite PROGRESS.md as current state only (under ~$max_lines lines), put each new decision in its own file in $docs/decisions/ and list new docs in $docs/README.md; (2) commit with a clear message; $push_step Then finish your reply."
  [ -n "$secrets" ] && reason="$reason Do NOT commit these files, they look like secrets: $secrets. Add them to .gitignore before staging."
  [ -n "$outgoing_secrets" ] && reason="$reason WARNING: local commits that are not pushed yet contain files that look like secrets: $outgoing_secrets. Do not push; tell the user."
  continuum_emit_block "$reason"
  exit 0
fi

# ---------- Step 2: fallback, save the work ourselves ----------
notes=""
add_note() { notes="$notes $1"; }

if [ -n "$CONTINUUM_SAFE_PATHS" ]; then
  if [ "$auto_commit" = true ]; then
    git add -A 2>/dev/null
    # Take secret files back out of the index.
    while IFS= read -r s; do
      [ -n "$s" ] || continue
      if git rev-parse --verify -q HEAD >/dev/null; then
        git reset -q -- "$s" 2>/dev/null
      else
        git rm -q --cached -- "$s" 2>/dev/null
      fi
    done <<EOF
$CONTINUUM_SECRET_PATHS
EOF
    if ! git diff --cached --quiet 2>/dev/null; then
      if git commit -q -m "auto-sync: save work in progress" </dev/null >/dev/null 2>&1; then
        add_note "Work auto-committed."
      else
        add_note "Auto-commit FAILED (check git config or commit hooks). Changes are not saved."
      fi
    fi
  else
    add_note "There are uncommitted changes (autoCommit is off). Commit them before switching devices."
  fi
fi

ahead=$(count_ahead)
[ -n "$range" ] && outgoing_secrets=$(continuum_join "$(continuum_outgoing_secrets "$range")")

push_with_retry() {
  local attempt=1 delay=${CONTINUUM_RETRY_DELAY:-2} err
  while :; do
    if err=$(continuum_git push -q -u "$remote" HEAD 2>&1); then
      return 0
    fi
    case "$err" in
      *rejected*|*non-fast-forward*|*"fetch first"*) return 2 ;;
    esac
    [ "$attempt" -ge 3 ] && return 1
    sleep "$delay"
    attempt=$((attempt + 1))
    delay=$((delay * 2))
  done
}

if [ "$ahead" != "0" ]; then
  if [ "$has_remote" = false ]; then
    add_note "Committed locally only: there is no remote named '$remote'."
  elif [ "$auto_push" = false ]; then
    add_note "Not pushed (autoPush is off). Run git push before switching devices."
  elif [ "$is_protected" = true ]; then
    add_note "Not pushed: '$branch' is a protected branch. Push it yourself (git push) or allow it in .claude/continuum.json."
  elif [ -n "$outgoing_secrets" ]; then
    add_note "Push REFUSED: commits to push contain files that look like secrets: $outgoing_secrets. Remove them from those commits first."
  else
    push_with_retry
    case $? in
      0) add_note "Pushed to $remote/$branch." ;;
      2) add_note "Push REJECTED: '$remote' has newer commits. Run git pull --rebase, then git push." ;;
      *) add_note "Push FAILED (network or permissions). Work is committed locally only. Run git push before switching devices." ;;
    esac
  fi
fi

[ -n "$secrets" ] && add_note "Not committed because they look like secrets: $secrets. Add them to .gitignore."

[ -n "$notes" ] && continuum_emit_message "Continuum:$notes"
exit 0
