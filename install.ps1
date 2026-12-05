# Continuum installer for Windows PowerShell 5.1 and PowerShell 7 (same behaviour as install.sh).
# Adds cross-device sync for Claude Code to the git repo you run it in.
#
#   irm https://raw.githubusercontent.com/parampatel07/continuum/main/install.ps1 | iex
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/parampatel07/continuum/main/install.ps1))) -DryRun
#   $env:CONTINUUM_VERSION = 'v1.0.0'; irm .../install.ps1 | iex       # pin a version
#
# It never commits, never pushes, never needs admin rights, and never overwrites your own files
# (PROGRESS.md, docs/, your CLAUDE.md text, your other settings). Use -Help for options.
param(
    [switch]$DryRun,
    [switch]$Update,
    [switch]$Force,
    [switch]$Uninstall,
    [switch]$NoDocs,
    [switch]$Yes,          # accepted for compatibility; the installer never prompts
    [string]$DocsDir = '',
    [string]$Shell = '',
    [string]$Version = '',
    [string]$Source = '',
    [switch]$Help
)

# 'Continue': in Windows PowerShell 5.1, 'Stop' turns any git stderr output into an exception.
$ErrorActionPreference = 'Continue'
$script:Utf8 = New-Object System.Text.UTF8Encoding($false)
$script:Changes = 0
$script:BlockStart = '<!-- continuum:start -->'
$script:BlockEnd = '<!-- continuum:end -->'
$script:EngineFiles = @(
    '.claude/hooks/continuum-lib.sh', '.claude/hooks/sync-start.sh', '.claude/hooks/sync-end.sh',
    '.claude/hooks/continuum-lib.ps1', '.claude/hooks/sync-start.ps1', '.claude/hooks/sync-end.ps1',
    '.claude/commands/handoff.md', '.claude/commands/decide.md', '.claude/commands/sync-status.md')
$script:ConfigPath = '.claude/continuum.json'
$script:SettingsPath = '.claude/settings.json'

function Show-Usage {
    @'
Continuum installer (PowerShell)

  -DryRun          Show what would change, change nothing
  -Update          Replace Continuum's own files with the new version (keeps your settings and docs)
  -Force           Overwrite Continuum's own files even if you edited them
  -Uninstall       Remove Continuum (keeps PROGRESS.md and docs\, which are your content)
  -NoDocs          Don't create PROGRESS.md and the docs files (engine only)
  -DocsDir <dir>   Folder for logs and decisions (default: docs)
  -Shell <name>    Hook runner: bash (default, works everywhere incl. cloud) or powershell
  -Version <ref>   Install a tag, branch or commit (default: main, or $env:CONTINUUM_VERSION)
  -Source <dir>    Install from a local copy of the Continuum repo (for development)
  -Help            Show this help
'@ | Write-Output
}

# ---------- small helpers ----------

function Read-Text([string]$path) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    return [IO.File]::ReadAllText((Resolve-Path -LiteralPath $path).ProviderPath, $script:Utf8)
}

function Write-Text([string]$path, [string]$text) {
    if ($DryRun) { return }
    $full = Join-Path (Get-Location).ProviderPath $path
    $dir = Split-Path -Parent $full
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [IO.File]::WriteAllText($full, $text, $script:Utf8)
}

function Remove-File([string]$path) {
    if (-not $DryRun) { Remove-Item -LiteralPath $path -Force }
}

function Write-Report([string]$action, [string]$path, [string]$note = '') {
    $line = '  {0,-10} {1}' -f $action, $path
    if ($note) { $line = "$line  ($note)" }
    Write-Output $line
    if ('created', 'updated', 'removed', 'added' -contains $action) { $script:Changes++ }
}

# Untyped on purpose: a [string] parameter would turn $null (missing file) into ''.
function Get-LF($text) {
    if ($null -eq $text) { return $null }
    return ([string]$text).Replace("`r`n", "`n")
}

# Template text with the docs folder applied.
function Get-Rendered([string]$rel) {
    $t = Get-LF (Read-Text (Join-Path $script:T $rel))
    if ($script:Docs -ne 'docs') { $t = $t.Replace('docs/', "$($script:Docs)/") }
    return $t
}

function Get-ConfigValue([string]$key) {
    $t = Read-Text $script:ConfigPath
    if ($null -eq $t) { return '' }
    $m = [regex]::Match($t, '"' + [regex]::Escape($key) + '"\s*:\s*"([^"]*)"')
    if ($m.Success) { return $m.Groups[1].Value }
    return ''
}

function Set-ConfigValue([string]$key, [string]$value) {
    if ($DryRun) { return }
    $t = Read-Text $script:ConfigPath
    $t = [regex]::Replace($t, '("' + [regex]::Escape($key) + '"\s*:\s*")[^"]*"', { param($m) $m.Groups[1].Value + $value + '"' }.GetNewClosure())
    Write-Text $script:ConfigPath $t
}

# ---------- JSON (order-preserving, formatted like Python's json.dumps(indent=2)) ----------

function ConvertTo-Plain($v) {
    if ($null -eq $v) { return $null }
    if ($v -is [System.Management.Automation.PSCustomObject]) {
        $d = [ordered]@{}
        foreach ($p in $v.PSObject.Properties) { $d[$p.Name] = ConvertTo-Plain $p.Value }
        return $d
    }
    if ($v -is [System.Collections.IDictionary]) {
        $d = [ordered]@{}
        foreach ($k in $v.Keys) { $d[$k] = ConvertTo-Plain $v[$k] }
        return $d
    }
    if ($v -is [string]) { return $v }
    if ($v -is [System.Collections.IEnumerable]) {
        $l = New-Object System.Collections.ArrayList
        foreach ($x in $v) { [void]$l.Add((ConvertTo-Plain $x)) }
        return , $l
    }
    return $v
}

function ConvertTo-JsonString([string]$s) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('"')
    foreach ($c in $s.ToCharArray()) {
        switch ($c) {
            '"' { [void]$sb.Append('\"'); continue }
            '\' { [void]$sb.Append('\\'); continue }
            "`n" { [void]$sb.Append('\n'); continue }
            "`r" { [void]$sb.Append('\r'); continue }
            "`t" { [void]$sb.Append('\t'); continue }
            "`b" { [void]$sb.Append('\b'); continue }
            "`f" { [void]$sb.Append('\f'); continue }
            default {
                if ([int]$c -lt 32) { [void]$sb.Append(('\u{0:x4}' -f [int]$c)) } else { [void]$sb.Append($c) }
            }
        }
    }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function ConvertTo-PrettyJson($v, [int]$level = 0) {
    $pad = '  ' * ($level + 1)
    $end = '  ' * $level
    if ($null -eq $v) { return 'null' }
    if ($v -is [bool]) { if ($v) { return 'true' } else { return 'false' } }
    if ($v -is [string]) { return ConvertTo-JsonString $v }
    if ($v -is [System.Collections.IDictionary]) {
        if ($v.Count -eq 0) { return '{}' }
        $items = foreach ($k in $v.Keys) { $pad + (ConvertTo-JsonString $k) + ': ' + (ConvertTo-PrettyJson $v[$k] ($level + 1)) }
        return "{`n" + ($items -join ",`n") + "`n$end}"
    }
    if ($v -is [System.Collections.IEnumerable]) {
        $arr = @($v)
        if ($arr.Count -eq 0) { return '[]' }
        $items = foreach ($x in $arr) { $pad + (ConvertTo-PrettyJson $x ($level + 1)) }
        return "[`n" + ($items -join ",`n") + "`n$end]"
    }
    if ($v -is [double] -or $v -is [single] -or $v -is [decimal]) {
        return ([double]$v).ToString('R', [Globalization.CultureInfo]::InvariantCulture)
    }
    return [string]$v
}

# ---------- settings.json ----------

function New-ContinuumHook([string]$name, [int]$timeout, [string]$status) {
    $h = [ordered]@{ type = 'command' }
    if ($script:ShellKind -eq 'powershell') {
        $h['command'] = 'powershell.exe'
        $l = New-Object System.Collections.ArrayList
        foreach ($a in '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('${CLAUDE_PROJECT_DIR}/.claude/hooks/sync-' + $name + '.ps1')) { [void]$l.Add($a) }
        $h['args'] = $l
    } else {
        $h['command'] = 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/sync-' + $name + '.sh"'
    }
    $h['timeout'] = $timeout
    $h['statusMessage'] = $status
    return $h
}

function Test-OurHook($h, [string]$marker) {
    $parts = @([string]$h['command'])
    if ($h.Contains('args') -and $h['args']) { $parts += @($h['args'] | ForEach-Object { [string]$_ }) }
    foreach ($p in $parts) { if ($p.Contains($marker)) { return $true } }
    return $false
}

# Returns $null when unchanged, '<EMPTY>' when the file should be removed, else the new text.
function Get-EditedSettings([string]$mode) {
    $text = Read-Text $script:SettingsPath
    if ($null -eq $text) { $text = '' }
    $data = [ordered]@{}
    if ($text.Trim()) {
        $parsed = $text | ConvertFrom-Json
        if (-not ($parsed -is [System.Management.Automation.PSCustomObject])) { throw 'settings.json is not a JSON object' }
        $data = ConvertTo-Plain $parsed
    }
    $ours = [ordered]@{
        SessionStart = @('/.claude/hooks/sync-start.', (New-ContinuumHook 'start' 30 'Continuum: pulling latest from GitHub...'))
        Stop         = @('/.claude/hooks/sync-end.', (New-ContinuumHook 'end' 60 'Continuum: checking GitHub sync...'))
    }
    $hooks = [ordered]@{}
    if ($data.Contains('hooks') -and $data['hooks'] -is [System.Collections.IDictionary]) { $hooks = $data['hooks'] }
    foreach ($event in $ours.Keys) {
        $marker = $ours[$event][0]; $hook = $ours[$event][1]
        $placed = $false
        $newGroups = New-Object System.Collections.ArrayList
        $groups = @()
        if ($hooks.Contains($event)) { $groups = @($hooks[$event]) }
        foreach ($g in $groups) {
            $hl = New-Object System.Collections.ArrayList
            $gh = @()
            if ($g.Contains('hooks')) { $gh = @($g['hooks']) }
            foreach ($h in $gh) {
                if (Test-OurHook $h $marker) {
                    if ($mode -eq 'install' -and -not $placed) { [void]$hl.Add($hook); $placed = $true }
                    continue
                }
                [void]$hl.Add($h)
            }
            if ($hl.Count -gt 0) {
                $ng = [ordered]@{}
                foreach ($k in $g.Keys) { $ng[$k] = $g[$k] }
                $ng['hooks'] = $hl
                [void]$newGroups.Add($ng)
            }
        }
        if ($mode -eq 'install' -and -not $placed) {
            $one = New-Object System.Collections.ArrayList
            [void]$one.Add($hook)
            [void]$newGroups.Add([ordered]@{ hooks = $one })
        }
        if ($newGroups.Count -gt 0) { $hooks[$event] = $newGroups } elseif ($hooks.Contains($event)) { $hooks.Remove($event) }
    }
    if ($hooks.Count -gt 0) { $data['hooks'] = $hooks } elseif ($data.Contains('hooks')) { $data.Remove('hooks') }
    $out = ''
    if ($data.Count -gt 0) { $out = (ConvertTo-PrettyJson $data) + "`n" }
    if ((Get-LF $out) -eq (Get-LF $text)) { return $null }
    if ($out) { return $out }
    if ($mode -eq 'install') { return "{}`n" }
    return '<EMPTY>'
}

function Set-Settings([string]$mode) {
    try { $out = Get-EditedSettings $mode }
    catch { Write-Report 'error' $script:SettingsPath "could not read it as JSON; fix it and run again"; return }
    if ($null -eq $out) { Write-Report 'unchanged' $script:SettingsPath; return }
    if ($out -eq '<EMPTY>') {
        Remove-File $script:SettingsPath
        Write-Report 'removed' $script:SettingsPath "it held only Continuum's hooks"
        return
    }
    $action = 'updated'
    if (-not (Test-Path -LiteralPath $script:SettingsPath)) { $action = 'created' }
    Write-Text $script:SettingsPath $out
    Write-Report $action $script:SettingsPath 'hooks'
}

# ---------- files ----------

function Install-EngineFile([string]$rel) {
    $new = Get-Rendered $rel
    $old = Get-LF (Read-Text $rel)
    if ($null -ne $old) {
        if ($old -eq $new) { Write-Report 'unchanged' $rel }
        elseif ($Update -or $Force) { Write-Text $rel $new; Write-Report 'updated' $rel }
        else { Write-Report 'skipped' $rel 'exists and differs; use -Update to replace it' }
    } else {
        Write-Text $rel $new
        Write-Report 'created' $rel
    }
}

function Install-UserFile([string]$templateRel, [string]$dest) {
    if (Test-Path -LiteralPath $dest) { Write-Report 'unchanged' $dest 'yours, left as is'; return }
    Write-Text $dest (Get-Rendered $templateRel)
    Write-Report 'created' $dest
}

function Get-BlockRegex {
    return '(?ms)^' + [regex]::Escape($script:BlockStart) + '\r?$.*?^' + [regex]::Escape($script:BlockEnd) + '\r?$'
}

function Install-ClaudeBlock {
    $block = (Get-Rendered 'CLAUDE.block.md').TrimEnd("`r", "`n")
    $text = Read-Text 'CLAUDE.md'
    if ($null -eq $text) {
        Write-Text 'CLAUDE.md' ("# Instructions for Claude`n`n" + $block + "`n")
        Write-Report 'created' 'CLAUDE.md'
        return
    }
    $hasStart = [regex]::IsMatch($text, '(?m)^' + [regex]::Escape($script:BlockStart) + '\r?$')
    $hasEnd = [regex]::IsMatch($text, '(?m)^' + [regex]::Escape($script:BlockEnd) + '\r?$')
    if ($hasStart) {
        if (-not $hasEnd) { Write-Report 'skipped' 'CLAUDE.md' 'has a start marker but no end marker; fix it by hand'; return }
        $new = [regex]::Replace($text, (Get-BlockRegex), { param($m) $block }.GetNewClosure())
        if ((Get-LF $new) -eq (Get-LF $text)) { Write-Report 'unchanged' 'CLAUDE.md'; return }
        Write-Text 'CLAUDE.md' $new
        Write-Report 'updated' 'CLAUDE.md' 'Continuum block'
        return
    }
    $nl = ''
    if ($text.Length -gt 0 -and -not $text.EndsWith("`n")) { $nl = "`n" }
    Write-Text 'CLAUDE.md' ($text + $nl + "`n" + $block + "`n")
    Write-Report 'updated' 'CLAUDE.md' 'added the Continuum block at the end'
}

# Add the lines that are not there yet, under a comment.
function Add-MissingLines([string]$file, [string]$comment, [string[]]$lines) {
    $text = Read-Text $file
    $existing = @()
    if ($null -ne $text) { $existing = @((Get-LF $text) -split "`n") }
    $missing = @($lines | Where-Object { $existing -cnotcontains $_ })
    if ($missing.Count -eq 0) { Write-Report 'unchanged' $file; return }
    $action = 'updated'
    if ($null -eq $text) { $action = 'created'; $text = '' }
    $prefix = ''
    if ($text.Length -gt 0) {
        if (-not $text.EndsWith("`n")) { $prefix = "`n" }
        $prefix = "$prefix`n"
    }
    Write-Text $file ($text + $prefix + "# $comment`n" + (($missing -join "`n") + "`n"))
    Write-Report $action $file ($missing -join ' ')
}

function Install-GitIgnore {
    Add-MissingLines '.gitignore' 'Continuum: never commit local settings or secrets' @('.claude/settings.local.json', '.env', '.env.*', '!.env.example')
    # Keep the bash hooks LF on every checkout: with CRLF (git on Windows) they fail in Git Bash.
    Add-MissingLines '.gitattributes' 'Continuum: hook scripts must keep LF line endings' @('.claude/hooks/*.sh text eol=lf')
}

function Install-Config {
    if (Test-Path -LiteralPath $script:ConfigPath) {
        $notes = @()
        $cur = Get-ConfigValue 'version'
        if ($cur -ne $script:Ver -and ($Update -or $Force)) { Set-ConfigValue 'version' $script:Ver; $notes += "version $cur -> $($script:Ver)" }
        if ($Shell -and (Get-ConfigValue 'shell') -ne $script:ShellKind) { Set-ConfigValue 'shell' $script:ShellKind; $notes += "shell -> $($script:ShellKind)" }
        if ($DocsDir -and (Get-ConfigValue 'docsDir') -ne $script:Docs) { Set-ConfigValue 'docsDir' $script:Docs; $notes += "docsDir -> $($script:Docs)" }
        if ($notes.Count -gt 0) { Write-Report 'updated' $script:ConfigPath (($notes -join ', ') + '; your other settings kept') }
        else { Write-Report 'unchanged' $script:ConfigPath }
        return
    }
    $t = Get-LF (Read-Text (Join-Path $script:T $script:ConfigPath))
    $t = [regex]::Replace($t, '("docsDir"\s*:\s*")[^"]*"', { param($m) $m.Groups[1].Value + $script:Docs + '"' })
    $t = [regex]::Replace($t, '("shell"\s*:\s*")[^"]*"', { param($m) $m.Groups[1].Value + $script:ShellKind + '"' })
    Write-Text $script:ConfigPath $t
    Write-Report 'created' $script:ConfigPath
}

# ---------- main ----------

function Invoke-ContinuumInstall {
    if ($Help) { Show-Usage; return }
    # irm | iex can't pass parameters, so the version can also come from the environment.
    if (-not $Version) { $Version = $env:CONTINUUM_VERSION }
    if (-not $Version) { $Version = 'main' }
    if ($Shell -and 'bash', 'powershell' -notcontains $Shell) { throw 'continuum: -Shell must be bash or powershell' }
    if ($DocsDir) {
        if ($DocsDir -notmatch '^[A-Za-z0-9._/-]+$' -or $DocsDir.StartsWith('/') -or $DocsDir.Contains('..')) {
            throw 'continuum: -DocsDir must be a relative path of letters, digits, . _ - /'
        }
        $DocsDir = $DocsDir.TrimEnd('/')
    }

    $top = & git rev-parse --show-toplevel 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $top) { throw 'continuum: run this inside a git repository (git init first).' }
    Set-Location -LiteralPath $top

    $tmp = $null
    try {
        if (-not $Uninstall) {
            if (-not $Source) {
                if ($PSScriptRoot -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'template/.claude/continuum.json'))) {
                    $Source = $PSScriptRoot
                } else {
                    $repo = if ($env:CONTINUUM_REPO) { $env:CONTINUUM_REPO } else { 'parampatel07/continuum' }
                    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('continuum-' + [guid]::NewGuid().ToString('N'))
                    New-Item -ItemType Directory -Path $tmp -ErrorAction Stop | Out-Null
                    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
                    $zip = Join-Path $tmp 'src.zip'
                    $url = "https://codeload.github.com/$repo/zip/$Version"
                    try { Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing } catch { throw "continuum: could not download $url" }
                    Expand-Archive -LiteralPath $zip -DestinationPath $tmp -ErrorAction Stop
                    $Source = (Get-ChildItem -LiteralPath $tmp -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'template') } | Select-Object -First 1).FullName
                    if (-not $Source) { throw 'continuum: the download does not contain template/' }
                }
            }
            $script:T = Join-Path $Source 'template'
            if (-not (Test-Path -LiteralPath (Join-Path $script:T $script:ConfigPath))) { throw "continuum: no template found in $Source" }
            $script:Ver = ''
            $m = [regex]::Match((Read-Text (Join-Path $script:T $script:ConfigPath)), '"version"\s*:\s*"([^"]*)"')
            if ($m.Success) { $script:Ver = $m.Groups[1].Value }
        }

        $script:Docs = $DocsDir
        if (-not $script:Docs) { $script:Docs = Get-ConfigValue 'docsDir' }
        if (-not $script:Docs) { $script:Docs = 'docs' }
        $script:ShellKind = $Shell
        if (-not $script:ShellKind) { $script:ShellKind = Get-ConfigValue 'shell' }
        if (-not $script:ShellKind) { $script:ShellKind = 'bash' }

        if ($DryRun) { Write-Output "Continuum: dry run in $top (nothing will be changed)" }
        else { Write-Output "Continuum: working in $top" }

        if ($Uninstall) {
            foreach ($f in ($script:EngineFiles + $script:ConfigPath)) {
                if (Test-Path -LiteralPath $f -PathType Leaf) { Remove-File $f; Write-Report 'removed' $f }
            }
            if (-not $DryRun) {
                foreach ($d in '.claude/hooks', '.claude/commands') {
                    if ((Test-Path -LiteralPath $d) -and -not (Get-ChildItem -LiteralPath $d -Force)) { Remove-Item -LiteralPath $d -Force }
                }
            }
            Set-Settings 'uninstall'
            $text = Read-Text 'CLAUDE.md'
            if ($null -ne $text -and [regex]::IsMatch($text, (Get-BlockRegex))) {
                if (-not $DryRun) {
                    $strip = '(?ms)(?:^\r?\n)?^' + [regex]::Escape($script:BlockStart) + '\r?$.*?^' + [regex]::Escape($script:BlockEnd) + '\r?$\r?\n?'
                    $new = [regex]::Replace($text, $strip, '')
                    if (($new -replace '\s', '') -eq '#InstructionsforClaude' -or -not $new.Trim()) { Remove-Item -LiteralPath 'CLAUDE.md' }
                    else { Write-Text 'CLAUDE.md' $new }
                }
                Write-Report 'removed' 'CLAUDE.md block'
            }
            if (-not $DryRun -and (Test-Path -LiteralPath '.claude') -and -not (Get-ChildItem -LiteralPath '.claude' -Force)) { Remove-Item -LiteralPath '.claude' -Force }
            Write-Output ''
            Write-Output "Kept: PROGRESS.md, $($script:Docs)/ and the .gitignore/.gitattributes lines (your content). Delete them by hand if you want."
            if ($script:Changes -gt 0 -and -not $DryRun) { Write-Output 'Next: review with git status, then commit.' }
            return
        }

        $remote = Get-ConfigValue 'remote'
        if (-not $remote) { $remote = 'origin' }
        if (@(& git remote 2>$null) -notcontains $remote) {
            Write-Output "  warning    no git remote named '$remote': sync between devices needs one (git remote add $remote <url>)"
        }

        foreach ($f in $script:EngineFiles) { Install-EngineFile $f }
        Install-Config
        Set-Settings 'install'
        Install-ClaudeBlock
        if (-not $NoDocs) {
            $d = $script:Docs
            Install-UserFile 'PROGRESS.md' 'PROGRESS.md'
            Install-UserFile 'docs/README.md' "$d/README.md"
            Install-UserFile 'docs/open-questions.md' "$d/open-questions.md"
            Install-UserFile 'docs/decisions/README.md' "$d/decisions/README.md"
            Install-UserFile 'docs/decisions/TEMPLATE.md' "$d/decisions/TEMPLATE.md"
            Install-UserFile 'docs/log/README.md' "$d/log/README.md"
        }
        Install-GitIgnore

        Write-Output ''
        if ($DryRun) { Write-Output "Dry run: $($script:Changes) change(s) would be made. Run again without -DryRun to apply." }
        elseif ($script:Changes -eq 0) { Write-Output "Continuum $($script:Ver) is already installed. Nothing changed." }
        else {
            Write-Output "Continuum $($script:Ver) installed ($($script:Changes) change(s)). Next:"
            Write-Output '  1. Review: git status'
            Write-Output '  2. Commit and push: git add -A; git commit -m "Add Continuum"; git push'
            Write-Output '  3. Open the project in Claude Code and accept the project hooks when asked.'
        }
    } finally {
        if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

Invoke-ContinuumInstall
