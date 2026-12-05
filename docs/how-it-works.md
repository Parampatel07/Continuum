# How Continuum works

## The problem
Claude Code has no memory between sessions or devices. A chat on your laptop is invisible on your phone,
and a cloud session (Claude Code on the web or the phone app) starts from a fresh clone of your repo.

## The idea
**The git repo is the only shared memory.** Everything that matters (where work stopped, decisions, history,
rules) is written into files, committed and pushed. Every session starts by pulling and reading those files.

Continuum automates the two moments where this usually breaks: starting from stale code, and
leaving without saving.

## One session, step by step

```mermaid
sequenceDiagram
    participant You
    participant Claude as Claude Code
    participant Start as SessionStart hook
    participant Stop as Stop hook
    participant Git as GitHub
    You->>Claude: open the project (laptop, phone, web)
    Claude->>Start: session starts
    Start->>Git: git fetch
    Start->>Claude: fast-forward pull (only if safe), "read PROGRESS.md"
    You->>Claude: work together
    Claude->>Stop: tries to finish its reply
    Stop-->>Claude: unpushed work: do /handoff, commit, push (asks once)
    Claude->>Git: session log, PROGRESS.md, commit, push
    Claude->>Stop: tries to finish again
    Stop->>Git: anything still unsaved: auto-commit and push (never secrets)
```

1. **Start.** The SessionStart hook runs `git fetch` and fast-forwards your branch, but only when that is
   safe: no uncommitted changes, no diverged history, no rebase in progress. It tells Claude (and you)
   what it did and to read `PROGRESS.md`.
2. **Context.** `CLAUDE.md` is loaded automatically. Continuum's block in it imports `PROGRESS.md` and
   `docs/README.md` with `@` lines, so Claude knows where work stopped.
3. **Work.** New decisions go into `docs/decisions/` with `/decide`. Facts go in `docs/`, never only in chat.
4. **Stop, first time.** When Claude tries to end its reply with work not on the remote, the Stop hook
   blocks once and asks for the `/handoff` steps: a session log in `docs/log/`, a rewritten `PROGRESS.md`,
   a commit with a clear message, a push.
5. **Stop, second time.** If something is still unsaved, the hook commits it (`auto-sync: save work in
   progress`) and pushes, unless your settings or a protected branch say otherwise.
6. **Next device.** Step 1 again, from the same state.

## The files

| File | Role | Who edits it |
|---|---|---|
| `CLAUDE.md` (Continuum block) | Sync rules; imports `PROGRESS.md` and the docs index | Continuum (the block), you (the rest) |
| `PROGRESS.md` | Current state only, under ~40 lines. Rewritten every session | Claude, during `/handoff` |
| `docs/log/` | One file per session: done, decided, left to do | Claude, during `/handoff` |
| `docs/decisions/` | One numbered file per decision. Never edited, only superseded | Claude, with `/decide` |
| `docs/open-questions.md` | Questions not answered yet | Claude and you |
| `.claude/hooks/` | The two hooks (bash and PowerShell versions) | Continuum |
| `.claude/commands/` | `/handoff`, `/decide`, `/sync-status` | Continuum |
| `.claude/settings.json` | Tells Claude Code to run the hooks | Continuum adds two entries; the rest is yours |
| `.claude/continuum.json` | Settings, see [configuration.md](configuration.md) | You |

Everything is committed, so cloud sessions get the hooks too: they run from the clone.

## What Continuum is not
- **Not a chat sync.** Chat history never moves between devices. Only files do.
- **Not a backup tool.** It pushes to your normal git remote; that is all.
- **Not a merge tool.** Diverged branches are reported, never merged for you.
