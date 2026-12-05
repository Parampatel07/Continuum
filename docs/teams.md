# Using Continuum in a team

Continuum was built for one person on several devices. It works in a team with a few habits.

- **Work on your own branch.** The auto-save never pushes to `main` or `master` (see `protectedBranches`), and
  merging stays a human step (pull requests).
- **`PROGRESS.md` is per branch in practice.** Each branch carries its own current state; on merge, keep the
  one that describes `main` afterwards.
- **Session logs don't conflict:** one file per session, named by date and topic. Add your name to the topic
  if two people may log on the same day (`2026-12-05-ana-login-page.md`).
- **Decisions are numbered.** Two branches may pick the same number; renumber the later one when merging.
- **Settings are shared.** `.claude/continuum.json` is committed. Agree on `autoCommit` / `autoPush` once.
  Personal tweaks go in `.claude/settings.local.json` (gitignored), not in the shared files.
- **Secrets:** the guard catches common secret file names only. Keep using `.gitignore` and your normal
  secret scanning (e.g. GitHub secret scanning).
