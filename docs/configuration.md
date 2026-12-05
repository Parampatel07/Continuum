# Configuration

Settings live in `.claude/continuum.json`, committed with the project so every device uses the same ones.
The installer creates it with these defaults:

```json
{
  "version": "0.1.0-dev",
  "shell": "bash",
  "remote": "origin",
  "docsDir": "docs",
  "progressMaxLines": 40,
  "blockOnStop": true,
  "autoCommit": true,
  "autoPush": true,
  "protectedBranches": ["main", "master"],
  "extraSecretPatterns": []
}
```

| Key | Default | What it does |
|---|---|---|
| `remote` | `"origin"` | The git remote to pull from and push to |
| `docsDir` | `"docs"` | Folder for `log/` and `decisions/`. Set it with `install.sh --docs-dir` so the commands follow |
| `progressMaxLines` | `40` | Length limit for `PROGRESS.md` mentioned in the handoff request |
| `blockOnStop` | `true` | Ask Claude to do a proper handoff before it finishes. `false`: skip straight to the auto-save |
| `autoCommit` | `true` | If work is still uncommitted after the handoff request, commit it (`auto-sync: save work in progress`) |
| `autoPush` | `true` | Push after the auto-commit |
| `protectedBranches` | `["main", "master"]` | Branches the auto-save never pushes to. `[]` allows all. Claude's own push during `/handoff` is not blocked |
| `extraSecretPatterns` | `[]` | More file-name patterns never to auto-commit, e.g. `["*.secret", "token.txt"]` |
| `shell` | `"bash"` | Which hooks the installer wires up. See [windows.md](windows.md) |
| `version` | | The Continuum version installed; used by `--update` |

Keep the file flat and simple (as above): the bash hooks read it without `jq`.

## Secret files
These are never auto-committed, and commits that contain them are never auto-pushed:
`.env`, `.env.*` (except `.env.example`, `.env.sample`, `.env.template`, `.env.dist`), `*.pem`, `*.key`,
`*.p12`, `*.pfx`, `*.jks`, `*.keystore`, `id_rsa`, `id_dsa`, `id_ecdsa`, `id_ed25519` (and `*.pub` is allowed),
`credentials`, `credentials.*`, `.netrc`, `.pgpass`, plus `extraSecretPatterns`. Matching is on the file
name only. A secret file that changed does not, on its own, stop Claude from finishing.

The guard is a safety net, not a scanner: it does not read file contents. Keep secrets in gitignored files.

## Environment variables
| Variable | Effect |
|---|---|
| `CONTINUUM_DISABLE=1` | Both hooks do nothing. Handy while debugging |
| `CONTINUUM_VERSION` | Version the installer downloads (for `irm \| iex`, which can't take flags) |
| `CONTINUUM_REPO` | Install from a fork, e.g. `you/continuum` |
