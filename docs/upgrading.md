# Updating, uninstalling, migrating

## Update to a new version
```bash
curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash -s -- --update
```
`--update` replaces Continuum's own files (hooks, commands, the `CLAUDE.md` block) and bumps `version` in
`.claude/continuum.json`. Your settings, `PROGRESS.md`, logs and decisions are not touched. Try `--dry-run` first.
Then commit and push, so your other devices get the new version.

## Uninstall
```bash
curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash -s -- --uninstall
```
Removes the hooks, commands, config, the `CLAUDE.md` block and Continuum's entries in `settings.json`.
Keeps `PROGRESS.md`, `docs/` and the `.gitignore` / `.gitattributes` lines: they are yours.

## Migrating from a hand-copied setup (the original "device sync kit")
If your project already has `.claude/hooks/sync-start.sh` and `sync-end.sh` copied by hand:

1. Commit and push everything first, so you can compare and go back.
2. Run the installer with `--update` (it replaces the old hooks and **replaces** their `settings.json` entries
   instead of adding a second copy):
   ```bash
   curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash -s -- --update --dry-run
   curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash -s -- --update
   ```
3. Your `PROGRESS.md`, `docs/log/`, `docs/decisions/` stay as they are.
4. `CLAUDE.md`: the installer appends its block at the end. If your own text already has the same sync rules
   (the kit's "Sync rules" section and the `@PROGRESS.md` import), delete your copy so they are not there twice.
5. Old `/handoff` and `/decide` commands are replaced with `--update`. If you customised them, re-apply your
   changes (the installer lists the files it replaced).
6. `git diff`, then commit and push. Open a phone session to check the start message says `Continuum:`.
