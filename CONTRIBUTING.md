# Contributing to Continuum

Thanks for helping. Issues and pull requests are welcome.

## Before you start
- For anything bigger than a small fix, open an issue first so we can agree on the approach.
- Read [PLAN.md](PLAN.md) and [docs/decisions/](docs/decisions/README.md). Don't edit an old decision;
  propose a new one that supersedes it.

## Repo layout
- `template/` — the exact files the installer copies into a user's project.
- `tests/` — [bats](https://github.com/bats-core/bats-core) tests. The same tests cover the bash and the
  PowerShell hooks: `HOOK_IMPL=pwsh bats tests` (or `HOOK_IMPL=powershell` on Windows) runs them against the `.ps1` hooks.
- `docs/` — documentation for this project.

## Running the checks
```bash
shellcheck -x template/.claude/hooks/*.sh
```
```bash
bats tests
```

## Rules for changes
- Bash scripts must pass `shellcheck` and run on bash 3.2 (macOS default).
- Any behaviour change in a hook needs the same change in the other version (`.sh` / `.ps1`) and a test.
- PowerShell must run on Windows PowerShell 5.1 and PowerShell 7 (no `??`, no ternary, no `&&`).
- Hooks must never lose user work: no force-push, no reset, no merge of diverged branches.
- Keep files short and plain. Update `CHANGELOG.md` under **Unreleased**.

## Releasing (maintainers)
1. Set the new version in `template/.claude/continuum.json` and `docs/configuration.md`.
2. Move the **Unreleased** notes in `CHANGELOG.md` under a new `## [x.y.z] - date` heading.
3. Merge to `main`, wait for CI, then run **Actions → Release → Run workflow** with `x.y.z`.

## License
By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE).
