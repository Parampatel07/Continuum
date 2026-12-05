# Continuum — open-source plan

> Goal: turn the private "device sync kit" (laptop ⇄ phone ⇄ cloud Claude Code sessions, with git as the
> only shared memory) into an open-source tool anyone can add to **any project with one command**.

**Status:** Plan, decisions 0001–0008 accepted · **Date:** 2026-12-05 · **Repo:** `parampatel07/continuum`

---

## 1. What we are shipping

One product, two parts:

| Part | What it is | Where it lives after install |
|---|---|---|
| **Engine** | The two hooks (`sync-start`, `sync-end`) and the `/handoff` and `/decide` commands | `.claude/` in the user's project (committed, so cloud sessions get it) |
| **Memory scaffold** | `PROGRESS.md`, `docs/log/`, `docs/decisions/`, `docs/open-questions.md`, a `CLAUDE.md` block | User's project root and `docs/` |

The rule that makes it all work stays the same: **everything is committed to the repo**, because a
cloud session starts from a fresh clone and only sees what's in git.

## 2. The "one command" (recommended design)

Two ways to install, from the same repo:

**A. Installer script (the main path for v1.0).** Works in any repo, needs no Node or plugin system:
```bash
curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash
```
It copies the hooks and commands **into the project** (vendored). This is the setup you run today, so it is
already tested in real use, and it keeps working in cloud sessions with no extra network access.

**B. Claude Code plugin (v1.1).** For people who want updates without re-running the installer:
```
/plugin marketplace add parampatel07/continuum
/plugin install continuum@continuum
/continuum:init
```
`/continuum:init` scaffolds the memory files and writes `extraKnownMarketplaces` + `enabledPlugins` into the
project's `.claude/settings.json`, so cloud and phone sessions load the plugin automatically too.

Why A first: the plugin path depends on cloud sessions fetching the plugin, which is harder to support. A vendored
copy has no moving parts. Add B once A is stable.

**Windows (PowerShell), also in v1.0** ([decision 0004](docs/decisions/0004-powershell-support.md)):
```powershell
irm https://raw.githubusercontent.com/parampatel07/continuum/main/install.ps1 | iex
```

Optional later: `npx continuum init` (only if users ask for it; it adds Node as a dependency).

## 3. What the installer must do (and never do)

**Do:**
1. Check it's inside a git repo with a remote. Warn if there is no `origin`.
2. Copy `hooks/sync-start.sh`, `hooks/sync-end.sh` → `.claude/hooks/` and `chmod +x` them.
3. Copy `commands/handoff.md`, `commands/decide.md` → `.claude/commands/`.
4. **Merge** the hooks into `.claude/settings.json`. Never overwrite the file; keep the user's other hooks and settings.
5. Create `PROGRESS.md` and the `docs/` files **only if missing**.
6. Add a marked block to `CLAUDE.md` (create the file if missing):
   `<!-- continuum:start -->` … `<!-- continuum:end -->`, so re-installs and uninstall can find it.
7. Add `.claude/settings.local.json`, `.env`, `.env.*`, `!.env.example` to `.gitignore` if not there.
8. Write `.claude/continuum.json` with the installed version and options.
9. Print a short summary of what changed and the next step ("commit and push").

**Never:** commit or push by itself, overwrite existing files (only Continuum's own, with `--update`/`--force`), prompt, need sudo ([0007](docs/decisions/0007-installer-never-prompts.md)).

**Flags:** `--dry-run`, `--force`, `--no-docs` (engine only), `--docs-dir <path>`, `--uninstall`, `--update`, `--yes`.

**Idempotent:** running it twice changes nothing. `--update` replaces only the engine files and the marked
`CLAUDE.md` block, never the user's `PROGRESS.md` or logs.

## 4. Changes to the kit before it's public

The kit works for you; strangers will hit edge cases. Fix these first:

| # | Change | Why |
|---|---|---|
| 1 | Remove the `jq` dependency (print the JSON with `printf` and escaping, use `jq` only if present) | Many laptops and Windows Git Bash have no `jq`; hooks would fail silently |
| 2 | Secret guard in the auto-commit fallback: refuse to commit files matching `.env*`, `*.pem`, `*.key`, `id_rsa*`, `credentials*` and report it | `git add -A` on a stranger's repo could push secrets |
| 3 | Config file `.claude/continuum.json`: `autoCommit` (default `true`), `autoPush`, `blockOnStop`, `protectedBranches` (default `["main","master"]` → no auto-push there unless allowed), `docsDir`, `progressMaxLines` | People differ on auto-commits; teams protect `main` |
| 4 | Handle edge cases: detached HEAD, no remote, no upstream, rebase/merge in progress, shallow clone, submodules | Each one currently gives a confusing message or a failed push |
| 5 | Kill switch: `CONTINUUM_DISABLE=1` env var skips both hooks | Easy way out when debugging |
| 6 | Push retry with backoff (cloud networks drop) | Matches what cloud sessions need |
| 7 | Remove KittyChat-specific text; make the `CLAUDE.md` block generic with placeholders | Public template |
| 8 | Windows: `install.ps1` + PowerShell hooks (`shell: "powershell"` in config); bash stays the default because `settings.json` is shared with Linux cloud sessions. See [0004](docs/decisions/0004-powershell-support.md) | Windows users without bash |
| 9 | Cloud branches: start hook reports when the session is on a `claude/...` branch and `/handoff` writes the branch into `PROGRESS.md` (already in the kit, keep it) | Laptop needs to know what to merge |
| 10 | Optional `/sync-status` command: shows branch, ahead/behind, dirty files, last handoff | Quick check from the phone |

## 5. Repo layout

```
continuum/
├── README.md                 # pitch, 30-second GIF, one-command install, how it works
├── LICENSE                   # MIT (added)
├── install.sh                # the one-command installer (macOS/Linux/Git Bash)
├── install.ps1               # the one-command installer (Windows PowerShell)
├── template/                 # exact files copied into user projects
│   ├── .claude/hooks/sync-start.sh
│   ├── .claude/hooks/sync-end.sh
│   ├── .claude/hooks/sync-start.ps1, sync-end.ps1
│   ├── .claude/commands/{handoff,decide,sync-status}.md
│   ├── .claude/continuum.json
│   ├── PROGRESS.md
│   ├── CLAUDE.block.md       # the marked block inserted into CLAUDE.md
│   └── docs/{README.md,open-questions.md,decisions/,log/}
├── plugin/                   # v1.1: Claude Code plugin (hooks.json, commands, /continuum:init)
├── .claude-plugin/marketplace.json
├── docs/                     # how-it-works, configuration, FAQ, troubleshooting, Windows, teams
├── tests/                    # bats tests: installer + both hooks against temp git repos
├── examples/                 # a sample repo after install
├── .github/workflows/ci.yml  # shellcheck + bats on ubuntu + macos (+ windows git-bash)
├── CHANGELOG.md, CONTRIBUTING.md, SECURITY.md, CODE_OF_CONDUCT.md
└── .github/ISSUE_TEMPLATE/   # bug report asks for OS, Claude Code surface, hook output
```

## 6. Testing

- **Unit (bats):** create a temp bare repo as `origin` + a clone, then run each hook with fake JSON input and check:
  clean → no-op; dirty → block once; `stop_hook_active=true` → auto-commit + push; diverged → no merge;
  uncommitted changes → pull skipped; secret file → refused; protected branch → no auto-push.
- **Installer:** fresh repo, repo with existing `settings.json` / `CLAUDE.md` / hooks, re-run (idempotent),
  `--uninstall` leaves the repo as before (except user content).
- **CI:** the same bats tests run against every implementation (`HOOK_IMPL`): Linux bash, macOS bash 3.2, Windows Git Bash, pwsh 7, Windows PowerShell 5.1 ([0006](docs/decisions/0006-one-test-suite-for-bash-and-powershell.md)); shellcheck and PSScriptAnalyzer lint.
- **Manual end-to-end (before each release):** install in a test repo → laptop session → phone/web session →
  back to laptop; confirm state carries over.

## 7. Documentation

- **README:** problem in one line ("Claude forgets between devices; your repo doesn't"), the GIF, install command,
  a diagram of the session flow, what files you get, config table, uninstall, FAQ link.
- **docs/how-it-works.md:** the core idea and session flow (from the current kit).
- **docs/configuration.md**, **docs/troubleshooting.md** (diverged branches, push failed, hooks not running,
  "accept project hooks" prompt), **docs/teams.md** (several people + branches), **docs/windows.md**.
- Be clear about what it is *not*: not a backup tool, not a chat-history sync, does not merge for you.

## 8. Release and versioning

- Semver. Tag `v1.0.0`; the installer can pin a version: `... | bash -s -- --version v1.0.0`.
- The installer URL points at `main`, but docs also show the pinned form for people who want stability.
- GitHub Releases with notes from `CHANGELOG.md`.
- Security: show "read the script first" (`curl ... -o install.sh && less install.sh && bash install.sh`).

## 9. Launch

1. Dogfood: install the public version into KittyChat (replacing the hand-copied files) and use it for 1–2 weeks.
2. Soft launch: share with a few Claude Code users, fix what breaks.
3. Public: Show HN, r/ClaudeAI, Claude/Anthropic Discord, X/LinkedIn post with the GIF,
   PR to community lists (e.g. awesome-claude-code lists, plugin marketplaces once v1.1 ships).
4. Keep issues triaged; label `good first issue` (PowerShell port, more templates, i18n).

## 10. Milestones

| Milestone | Contents | Done when |
|---|---|---|
| **M0 — Repo setup** ✅ | LICENSE, README skeleton, layout, CI with shellcheck | CI green on empty tests |
| **M1 — Hardened engine** ✅ | Section 4 items 1–7 in the bash hooks, then the PowerShell port + tests | Same test cases pass on Linux, macOS, Windows |
| **M2 — Installer** ✅ | `install.sh` and `install.ps1` with merge, flags, idempotency, uninstall + tests | Installs cleanly into 5 kinds of repos on each OS |
| **M3 — Docs + dogfood** ✅ (dogfood gate dropped, [0008](docs/decisions/0008-no-dogfood-gate-for-v1.md)) | README, docs/, GIF; migrate KittyChat to it | 1 week of real laptop⇄phone use with no manual fixes |
| **M4 — v1.0.0 release** (ready; owner runs the Release workflow; launch posts drafted) | Tag, release notes, launch posts | Public |
| **M5 — Plugin (v1.1)** | `plugin/`, marketplace.json, `/continuum:init`, cloud auto-enable | Works in a fresh cloud session with only the plugin |

## 11. Decisions

Decided (see [docs/decisions/](docs/decisions/README.md)):
- [0001](docs/decisions/0001-keep-name-continuum.md) Keep the name "Continuum".
- [0002](docs/decisions/0002-auto-commit-default-no-push-to-main.md) Auto-commit on by default; no auto-push to `main`/`master`.
- [0003](docs/decisions/0003-plugin-in-v1-1.md) Plugin ships in v1.1.
- [0004](docs/decisions/0004-powershell-support.md) PowerShell version too.
- [0005](docs/decisions/0005-mit-license.md) License: MIT.
- [0006](docs/decisions/0006-one-test-suite-for-bash-and-powershell.md) One test suite for bash and PowerShell.
- [0007](docs/decisions/0007-installer-never-prompts.md) Installer never prompts; PowerShell hooks use exec form.
- [0008](docs/decisions/0008-no-dogfood-gate-for-v1.md) No dogfooding week before v1.0.

Still open: none. Next step: launch (post the drafts in docs/launch.md), then M5 (plugin, v1.1).
