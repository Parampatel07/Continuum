# Windows

## Short version
Install with PowerShell, keep the default **bash** hooks:
```powershell
irm https://raw.githubusercontent.com/parampatel07/continuum/main/install.ps1 | iex
```
You need [Git for Windows](https://git-scm.com/download/win), which you already have if you use git.

## Why bash hooks on Windows?
`.claude/settings.json` is committed and shared by every device. Cloud sessions (phone, claude.ai/code) run
on Linux, where only the bash hooks work. Claude Code on Windows runs hook commands in **Git Bash** by default,
so the same bash hooks work on your Windows laptop too.

## When to use the PowerShell hooks
Only if **every** device is Windows and Git Bash is not installed (Claude Code then runs hooks in PowerShell).
```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/parampatel07/continuum/main/install.ps1))) -Shell powershell
```
The hooks are then called as `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ...`, so the execution
policy does not block them. They behave exactly like the bash ones (the same tests run against both).
Switch back any time with `-Shell bash`.

## Line endings
With `core.autocrlf=true` (the Git for Windows default), git would check `.sh` files out with CRLF line
endings, and bash fails on them. The installer adds this line to `.gitattributes` to prevent it:
```
.claude/hooks/*.sh text eol=lf
```
If hooks fail with `$'\r': command not found`, that line is missing. Add it, commit `.gitattributes`, then
re-create the hook files from git so they get LF endings:
```bash
rm .claude/hooks/*.sh && git checkout -- .claude/hooks
```

## Passing options
`irm | iex` cannot take parameters. Either use the scriptblock form above, or set an environment variable for
the version: `$env:CONTINUUM_VERSION = 'v1.0.0'; irm .../install.ps1 | iex`.
