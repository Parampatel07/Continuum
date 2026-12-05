# Continuum shared helpers for the PowerShell hooks (dot-sourced).
# Same behaviour as continuum-lib.sh. Works on Windows PowerShell 5.1 and PowerShell 7+.
# Rules: never lose user work, always exit 0 from hooks.

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
# Never prompt for credentials: a prompt would hang the hook.
$env:GIT_TERMINAL_PROMPT = '0'
$env:GCM_INTERACTIVE = 'never'

# ---------- JSON output ----------

function Write-ContinuumJson($obj) {
    [Console]::Out.Write(($obj | ConvertTo-Json -Compress -Depth 5) + "`n")
}

function Write-ContinuumMessage([string]$msg) {
    Write-ContinuumJson ([ordered]@{ systemMessage = $msg })
}

function Write-ContinuumBlock([string]$reason) {
    Write-ContinuumJson ([ordered]@{ decision = 'block'; reason = $reason })
}

function Write-ContinuumStart([string]$msg, [string]$context) {
    Write-ContinuumJson ([ordered]@{
        systemMessage      = $msg
        hookSpecificOutput = [ordered]@{ hookEventName = 'SessionStart'; additionalContext = $context }
    })
}

# ---------- Config: .claude/continuum.json ----------

$script:ContinuumConfig = $null

function Read-ContinuumConfig {
    $script:ContinuumConfig = $null
    $f = Join-Path '.claude' 'continuum.json'
    if (Test-Path -LiteralPath $f) {
        try { $script:ContinuumConfig = Get-Content -LiteralPath $f -Raw | ConvertFrom-Json } catch { }
    }
}

function Test-ContinuumKey([string]$key) {
    $null -ne $script:ContinuumConfig -and ($script:ContinuumConfig.PSObject.Properties.Name -contains $key)
}

function Get-ContinuumBool([string]$key, [bool]$default) {
    if (Test-ContinuumKey $key) { $v = $script:ContinuumConfig.$key; if ($v -is [bool]) { return $v } }
    return $default
}

function Get-ContinuumString([string]$key, [string]$default) {
    if (Test-ContinuumKey $key) { $v = $script:ContinuumConfig.$key; if ($v -is [string] -and $v -ne '') { return $v } }
    return $default
}

function Get-ContinuumNumber([string]$key, [int]$default) {
    if (Test-ContinuumKey $key) { $v = $script:ContinuumConfig.$key; if ($v -is [int] -or $v -is [long]) { return [int]$v } }
    return $default
}

# Missing key means the defaults; an empty array means no items.
function Get-ContinuumArray([string]$key, [string[]]$default) {
    if (Test-ContinuumKey $key) { return @($script:ContinuumConfig.$key | ForEach-Object { [string]$_ }) }
    return $default
}

# ---------- git helpers ----------

# Run git, return stdout lines; exit code in $LASTEXITCODE. stderr is dropped.
function Invoke-Git {
    $out = & git @args 2>$null
    return $out
}

function Get-ContinuumBranch {
    $b = & git symbolic-ref -q --short HEAD 2>$null
    if ($LASTEXITCODE -eq 0 -and $b) { return [string]$b }
    return ''
}

function Test-ContinuumRemote([string]$name) {
    $remotes = @(& git remote 2>$null)
    return ($remotes -contains $name)
}

function Test-ContinuumRef([string]$ref) {
    & git rev-parse --verify -q $ref 2>$null | Out-Null
    return ($LASTEXITCODE -eq 0)
}

function Get-ContinuumOperation {
    foreach ($p in 'rebase-merge', 'rebase-apply') {
        $path = & git rev-parse --git-path $p 2>$null
        if ($path -and (Test-Path -LiteralPath $path -PathType Container)) { return 'rebase' }
    }
    $files = [ordered]@{ 'MERGE_HEAD' = 'merge'; 'CHERRY_PICK_HEAD' = 'cherry-pick'; 'REVERT_HEAD' = 'revert'; 'BISECT_LOG' = 'bisect' }
    foreach ($k in $files.Keys) {
        $path = & git rev-parse --git-path $k 2>$null
        if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) { return $files[$k] }
    }
    return ''
}

# ---------- Secret guard ----------

$script:ContinuumSecretPatterns = @()

function Read-ContinuumSecretPatterns {
    $script:ContinuumSecretPatterns = @(Get-ContinuumArray 'extraSecretPatterns' @())
}

# Is this path a likely secret? Matches on the file name only, case-sensitive like the bash version.
function Test-ContinuumSecret([string]$path) {
    $name = ($path -split '[\\/]')[-1]
    foreach ($p in '.env.example', '.env.sample', '.env.template', '.env.dist', '*.pub') {
        if ($name -clike $p) { return $false }
    }
    $patterns = @('.env', '.env.*', '*.pem', '*.key', '*.p12', '*.pfx', '*.jks', '*.keystore',
        'id_rsa', 'id_rsa.*', 'id_dsa', 'id_dsa.*', 'id_ecdsa', 'id_ecdsa.*', 'id_ed25519', 'id_ed25519.*',
        'credentials', 'credentials.*', '.netrc', '.pgpass') + $script:ContinuumSecretPatterns
    foreach ($p in $patterns) {
        if ($p -and $name -clike $p) { return $true }
    }
    return $false
}

# Sorts changed paths into $script:SafePaths and $script:SecretPaths (arrays).
# Dirty submodule contents are ignored (they can't be committed from here).
function Get-ContinuumChanges {
    $script:SafePaths = @()
    $script:SecretPaths = @()
    $raw = (& git status --porcelain -z --untracked-files=all --ignore-submodules=dirty 2>$null) -join "`n"
    if (-not $raw) { return }
    $entries = $raw -split "`0"
    $skipNext = $false
    foreach ($e in $entries) {
        if ($e -eq '') { continue }
        if ($skipNext) {
            $skipNext = $false
            if (-not (Test-ContinuumSecret $e)) { $script:SafePaths += $e }
            continue
        }
        $xy = $e.Substring(0, 2)
        $path = $e.Substring(3)
        if ($xy[0] -eq 'R' -or $xy[0] -eq 'C') { $skipNext = $true }
        if (Test-ContinuumSecret $path) { $script:SecretPaths += $path } else { $script:SafePaths += $path }
    }
}

# Secret files added or changed in the commits of a range (array of rev-list args).
function Get-ContinuumOutgoingSecrets([string[]]$range) {
    $files = & git log --diff-filter=AMCR --name-only --format= @range 2>$null
    return @($files | Where-Object { $_ } | Sort-Object -Unique | Where-Object { Test-ContinuumSecret $_ })
}
