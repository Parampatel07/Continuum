# Contributing to Continuum

Thanks for helping. Issues and pull requests are welcome.

## Before you start
- For anything bigger than a small fix, open an issue first so we can agree on the approach.
- Read [PLAN.md](PLAN.md) and [docs/decisions/](docs/decisions/README.md). Don't edit an old decision;
  propose a new one that supersedes it.

## Repo layout
- `template/` — the exact files the installer copies into a user's project.
- `tests/` — [bats](https://github.com/bats-core/bats-core) tests (bash) and Pester tests (PowerShell, from M1).
- `docs/` — documentation for this project.

## Running the checks
```bash
shellcheck template/.claude/hooks/*.sh tests/*.bash
```
```bash
bats tests
```

## Rules for changes
- Bash scripts must pass `shellcheck` and run on bash 3.2 (macOS default).
- Any behaviour change in a bash hook needs the same change in its PowerShell version (from M1) and a test.
- Hooks must never lose user work: no force-push, no reset, no merge of diverged branches.
- Keep files short and plain. Update `CHANGELOG.md` under **Unreleased**.

## License
By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE).
