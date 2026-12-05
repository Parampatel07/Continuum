# Launch posts (drafts)

Post these after v1.0.0 is tagged and the GitHub default branch is `main`. Attach `docs/assets/demo.gif` where
images are allowed. Edit freely; keep the claims to what the README says.

## Show HN
**Title:** Show HN: Continuum – keep Claude Code sessions in sync across laptop, phone and cloud

**Text:**
I use Claude Code on my laptop and on my phone (cloud sessions). The problem: Claude has no memory between
sessions, and a cloud session starts from a fresh clone, so every switch meant re-explaining where I was,
or worse, continuing from stale code.

Continuum makes the git repo the shared memory. It installs two Claude Code hooks with one command:
- at session start: a safe pull (never overwrites local changes, never merges diverged work) and "read PROGRESS.md";
- before Claude finishes: if work isn't pushed, Claude is asked to write a short handoff (session log,
  PROGRESS.md, decisions) and push. If it still doesn't, the hook commits and pushes itself, skipping
  anything that looks like a secret and never pushing to main/master.

It's bash and PowerShell, needs only git, and is tested on Linux, macOS (bash 3.2) and Windows.
MIT licensed. Install: `curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash`

https://github.com/parampatel07/continuum

## r/ClaudeAI
**Title:** I made Claude Code continue exactly where I left off when I switch from laptop to phone

Same story as above, shorter: the problem (no memory across devices), the fix (repo as memory, two hooks,
`/handoff`), the GIF, the one-line install, and an ask: "Try it and tell me what breaks."

## Discord (Claude / Anthropic community)
> Built a small open-source kit for people who use Claude Code on several devices: hooks that pull at session
> start and make Claude hand off + push before it stops, so your phone session knows where the laptop stopped.
> One command to install, bash + PowerShell, MIT: https://github.com/parampatel07/continuum

## X / LinkedIn
> Claude forgets between devices. Your repo doesn't.
> Continuum: one command adds two Claude Code hooks so laptop, phone and cloud sessions continue from the same
> state, with a written handoff every time. Open source (MIT). [GIF] https://github.com/parampatel07/continuum

## Community lists
After launch, open PRs to "awesome Claude Code" style lists with one line:
`[Continuum](https://github.com/parampatel07/continuum) – keep Claude Code sessions in sync across devices through git (hooks + handoff).`
