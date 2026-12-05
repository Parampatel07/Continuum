#!/usr/bin/env bash
# Continuum SessionStart hook: pull the latest work so this device starts from the
# same state as the others. Never overwrites local changes, never merges diverged work.
# Set CONTINUUM_DISABLE=1 to skip.
[ "${CONTINUUM_DISABLE:-0}" = "1" ] && exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

# shellcheck source=SCRIPTDIR/continuum-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/continuum-lib.sh" || exit 0

continuum_load_config
remote=$(continuum_cfg_str remote origin)
progress_hint="Read PROGRESS.md for where work stopped."

finish() {
  continuum_emit_start "Continuum: $1" "Continuum sync: $1 $progress_hint"
  exit 0
}

branch=$(continuum_branch)
[ -n "$branch" ] || finish "HEAD is detached (not on a branch), so nothing was pulled. Switch to a branch before working."

op=$(continuum_operation_in_progress)
[ -z "$op" ] || finish "a $op is in progress, so nothing was pulled. Finish or abort it first."

continuum_has_remote "$remote" || finish "this repo has no remote named '$remote', so nothing was pulled. Add one (git remote add $remote <url>) to sync between devices."

cloud_note=""
case "$branch" in
  claude/*) cloud_note=" This is a cloud session branch ('$branch'): record it in PROGRESS.md so another device can merge it." ;;
esac

if ! continuum_git fetch -q "$remote" 2>/dev/null; then
  finish "could not reach '$remote'. Working on the local copy, which may be out of date.$cloud_note"
fi

if ! git rev-parse --verify -q "refs/remotes/$remote/$branch" >/dev/null; then
  finish "branch '$branch' is not on '$remote' yet. Nothing to pull.$cloud_note"
fi

dirty=$(git status --porcelain --ignore-submodules=dirty 2>/dev/null)

if ! git rev-parse --verify -q HEAD >/dev/null; then
  # Unborn branch with a remote branch of the same name: nothing local to lose
  # only if the work tree is clean.
  if [ -z "$dirty" ] && git merge --ff-only -q "$remote/$branch" 2>/dev/null; then
    finish "pulled '$remote/$branch'.$cloud_note"
  fi
  finish "local branch '$branch' has no commits yet and has local files, so nothing was pulled.$cloud_note"
fi

behind=$(git rev-list --count "HEAD..$remote/$branch" 2>/dev/null || echo 0)
ahead=$(git rev-list --count "$remote/$branch..HEAD" 2>/dev/null || echo 0)

if [ "$behind" = "0" ]; then
  extra=""
  [ "$ahead" != "0" ] && extra=" $ahead local commit(s) are not on '$remote' yet; they will be pushed at the end of the session."
  [ -n "$dirty" ] && extra="$extra There are uncommitted local changes from before."
  finish "up to date with $remote/$branch.$extra$cloud_note"
fi

if [ "$ahead" != "0" ]; then
  finish "this device and '$remote' have diverged on '$branch' ($ahead local, $behind remote commits). Nothing was pulled. Tell the user and resolve it (git pull --rebase) before doing other work.$cloud_note"
fi

if [ -n "$dirty" ]; then
  finish "'$remote' has $behind new commit(s), but there are uncommitted local changes, so the pull was skipped. Commit them, then run git pull --rebase.$cloud_note"
fi

if git merge --ff-only -q "$remote/$branch" 2>/dev/null; then
  finish "pulled $behind new commit(s) from $remote/$branch.$cloud_note"
fi
finish "could not fast-forward to $remote/$branch. Nothing was changed. Run git pull --rebase.$cloud_note"
