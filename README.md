# Continuum

**Claude forgets between devices. Your repo doesn't.**

Continuum lets you move one project between Claude Code on your laptop, your phone and cloud sessions
and pick up exactly where you stopped. Git is the shared memory: every session starts by pulling, and
no session ends until its work is committed and pushed.

> **Status: in development (pre-1.0).** The install commands below do not work yet. See [PLAN.md](PLAN.md).

## Install (coming in v1.0)

macOS / Linux / Git Bash:
```bash
curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash
```

Windows PowerShell:
```powershell
irm https://raw.githubusercontent.com/parampatel07/continuum/main/install.ps1 | iex
```

Then commit and push. Open the project once in Claude Code and accept the project hooks.

## How it works

1. **Session starts** (laptop, phone or claude.ai/code): a SessionStart hook pulls from GitHub, never
   overwriting local changes, and tells Claude to read `PROGRESS.md`.
2. **You work.** Decisions go in `docs/decisions/` (`/decide`), facts go in `docs/`, never only in chat.
3. **Claude tries to finish:** a Stop hook sees unpushed work and asks Claude to run `/handoff`
   (session log, rewrite `PROGRESS.md`, commit, push).
4. If something is still unsynced, the hook commits and pushes itself.
5. **Next device opens:** step 1 again, from the same state.

## What you get

| File | Purpose |
|---|---|
| `.claude/hooks/sync-start.sh`, `sync-end.sh` | Pull on start, push before finishing |
| `.claude/commands/handoff.md`, `decide.md` | `/handoff` and `/decide` |
| `CLAUDE.md` (a marked block) | Sync rules, imports `PROGRESS.md` and the docs index |
| `PROGRESS.md` | Where work stopped. Current state only |
| `docs/log/`, `docs/decisions/`, `docs/open-questions.md` | History, decisions, open questions |

## Configuration, FAQ, troubleshooting

Coming with v1.0 in [docs/](docs/README.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Security issues: [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
