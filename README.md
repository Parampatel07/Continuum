# Continuum

**Claude forgets between devices. Your repo doesn't.**

Continuum lets you move one project between Claude Code on your laptop, your phone and cloud sessions
and pick up exactly where you stopped. Git is the shared memory: every session starts by pulling, and
no session ends until its work is committed and pushed.

![Demo: install on the laptop, work, hand off, continue on the phone](docs/assets/demo.gif)

*The demo replays real output of the installer and hooks, run in throwaway repos.*

## Install

Run this in the root of your git repo.

macOS / Linux / Git Bash:
```bash
curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash
```

Windows PowerShell:
```powershell
irm https://raw.githubusercontent.com/parampatel07/continuum/main/install.ps1 | iex
```

Then commit and push the new files, open the project in Claude Code and accept the project hooks.

The installer never commits, never pushes and never overwrites your own files. Running it again changes nothing.
Prefer to read it first? `curl -fsSL .../install.sh -o install.sh && less install.sh && bash install.sh`.
Pin a release: `curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/v1.0.0/install.sh | bash -s -- --version v1.0.0`.

### Options

| bash | PowerShell | What it does |
|---|---|---|
| `--dry-run` | `-DryRun` | Show what would change, change nothing |
| `--update` | `-Update` | Update Continuum's own files to the new version (keeps your settings and docs) |
| `--force` | `-Force` | Overwrite Continuum's own files even if you edited them |
| `--uninstall` | `-Uninstall` | Remove Continuum (keeps `PROGRESS.md` and `docs/`, which are yours) |
| `--no-docs` | `-NoDocs` | Engine only: no `PROGRESS.md` or `docs/` files |
| `--docs-dir <dir>` | `-DocsDir <dir>` | Use another folder than `docs/` |
| `--shell powershell` | `-Shell powershell` | Run the hooks with PowerShell (only if every device is Windows) |
| `--version <ref>` | `-Version <ref>` | Install a tag, branch or commit |

Pass flags like this: `curl -fsSL .../install.sh | bash -s -- --dry-run`, or in PowerShell
`& ([scriptblock]::Create((irm .../install.ps1))) -DryRun`.

## How it works

```mermaid
flowchart LR
    A[Laptop session] -- "Stop hook: handoff, commit, push" --> G[(GitHub)]
    G -- "SessionStart hook: pull, read PROGRESS.md" --> B[Phone / cloud session]
    B -- "Stop hook: handoff, commit, push" --> G
    G -- "SessionStart hook: pull" --> A
```

1. **Session starts** (laptop, phone or claude.ai/code): a hook pulls from GitHub, never overwriting local
   changes or merging diverged work, and tells Claude to read `PROGRESS.md`.
2. **You work.** Decisions go in `docs/decisions/` (`/decide`), facts go in `docs/`, never only in chat.
3. **Claude tries to finish:** a hook sees unpushed work and asks Claude to run `/handoff`
   (session log, rewrite `PROGRESS.md`, commit, push). If something is still unsaved, it saves it itself.
4. **Next device opens:** step 1 again, from the same state.

More: [how it works](docs/how-it-works.md).

## What you get

| File | Purpose |
|---|---|
| `.claude/hooks/` | Pull on start, push before finishing (bash and PowerShell versions) |
| `.claude/settings.json` | The two hooks, added next to your existing settings |
| `.claude/continuum.json` | Settings: auto-commit, auto-push, protected branches, docs folder... |
| `.claude/commands/` | `/handoff`, `/decide`, `/sync-status` |
| `CLAUDE.md` (a marked block) | Sync rules, imports `PROGRESS.md` and the docs index |
| `PROGRESS.md` | Where work stopped. Current state only |
| `docs/log/`, `docs/decisions/`, `docs/open-questions.md` | History, decisions, open questions |

## Safety

- Files that look like secrets (`.env`, `*.pem`, `*.key`, `id_rsa`, `credentials.*`...) are never auto-committed,
  and commits containing them are never auto-pushed.
- No automatic push to `main` or `master` (configurable in `.claude/continuum.json`).
- Diverged branches are never merged for you; uncommitted changes are never overwritten.
- `CONTINUUM_DISABLE=1` turns both hooks off.

## Docs

- [How it works](docs/how-it-works.md)
- [Configuration](docs/configuration.md): auto-commit, auto-push, protected branches, secrets
- [Troubleshooting](docs/troubleshooting.md): every message, and what to do
- [Windows](docs/windows.md) · [Teams](docs/teams.md) · [Updating, uninstalling, migrating](docs/upgrading.md) · [FAQ](docs/faq.md)

Continuum is not a chat-history sync (only files sync), not a backup tool, and never merges for you.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Security issues: [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
