# Troubleshooting

Continuum's messages start with `Continuum:`. Find yours below.

## The hooks don't run at all
- **Project hooks not accepted.** Open the project in Claude Code on the laptop once and accept the
  project's hooks when asked. Run `/hooks` in Claude Code to see them.
- **Not committed.** Cloud sessions only see what is pushed. Commit and push `.claude/` after installing.
- **Disabled.** Check that `CONTINUUM_DISABLE` is not set to `1`.
- **Windows:** see [windows.md](windows.md).

## Start messages

| Message | What to do |
|---|---|
| `up to date with origin/<branch>` | Nothing. |
| `pulled N new commit(s)` | Nothing; you have the other device's work. |
| `N local commit(s) are not on 'origin' yet` | They are pushed at the end of the session. |
| `... but there are uncommitted local changes, so the pull was skipped` | Commit (or stash) them, then `git pull --rebase`. Nothing was overwritten. |
| `this device and 'origin' have diverged` | Both devices committed. Run `git pull --rebase`, fix conflicts if any, push. Claude is told to stop and tell you. |
| `branch '<b>' is not on 'origin' yet` | Normal for a new branch; it is pushed at the end. |
| `could not reach 'origin'` | No network or no access. You are working on the local copy. |
| `no remote named 'origin'` | Add one: `git remote add origin <url>`, or set `remote` in the config. |
| `HEAD is detached` | `git switch <branch>` before working. |
| `a rebase/merge is in progress` | Finish (`git rebase --continue`) or abort (`git rebase --abort`) it. |
| `This is a cloud session branch ('claude/...')` | The cloud session works on its own branch. Merge it on the laptop: `git fetch && git merge origin/claude/...` (or merge its pull request). |

## Stop messages

| Message | What to do |
|---|---|
| Claude is asked to "do the /handoff steps" | Normal: let it write the log, `PROGRESS.md`, commit and push. |
| `Work auto-committed. Pushed to origin/<branch>.` | Claude skipped the handoff; the hook saved everything. Consider asking for a proper `/handoff`. |
| `Not pushed: '<branch>' is a protected branch` | Push yourself (`git push`), or remove the branch from `protectedBranches`. |
| `Not pushed (autoPush is off)` | `git push` before switching devices. |
| `There are uncommitted changes (autoCommit is off)` | Commit them before switching devices. |
| `Push REJECTED: 'origin' has newer commits` | The other device pushed meanwhile. `git pull --rebase`, then `git push`. |
| `Push FAILED (network or permissions)` | Work is committed locally. `git push` when you can. |
| `Push REFUSED: commits to push contain files that look like secrets` | Remove the file from those commits (e.g. `git reset --soft HEAD~1`, unstage the file, add it to `.gitignore`, commit again). |
| `Not committed because they look like secrets` | Add those files to `.gitignore`. They stay on this device only. |
| `Auto-commit FAILED` | A git commit hook or missing `user.name`/`user.email` stopped it. Run `git commit` yourself to see why. |
| `HEAD is detached ... nothing was committed` | `git switch -c <name>` to keep the work on a branch. |

## Claude keeps getting asked to hand off
The Stop hook asks once per reply while work is not pushed. If you don't want that, set `"blockOnStop": false`
(the hook then saves silently) or push more often.

## Installer
- **`skipped ... exists and differs`**: you (or an older version) changed a Continuum file. Use `--update`
  to replace it with the new version.
- **`settings.json ... error`**: the file is not valid JSON. Fix it and run the installer again.
- **`no python3 or perl found`** (bash installer): add the hooks to `.claude/settings.json` by hand, copying
  `template/.claude/settings.json` from this repo.

Still stuck? Open an issue with the Continuum message, your OS and how you run Claude Code.
