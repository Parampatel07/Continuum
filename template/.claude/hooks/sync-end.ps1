# Continuum Stop hook (PowerShell version of sync-end.sh, same behaviour).
# 1st time: asks Claude to do the /handoff steps, commit and push.
# If Claude was already asked and work is still unsynced: commits (never secret files) and
# pushes by itself, unless the config says otherwise or the branch is protected.
# Set CONTINUUM_DISABLE=1 to skip.
$inputText = ''
try { $inputText = [Console]::In.ReadToEnd() } catch { }
if ($env:CONTINUUM_DISABLE -eq '1') { exit 0 }
$dir = if ($env:CLAUDE_PROJECT_DIR) { $env:CLAUDE_PROJECT_DIR } else { '.' }
try { Set-Location -LiteralPath $dir -ErrorAction Stop } catch { exit 0 }
& git rev-parse --git-dir 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { exit 0 }

. (Join-Path $PSScriptRoot 'continuum-lib.ps1')

Read-ContinuumConfig
Read-ContinuumSecretPatterns
$remote = Get-ContinuumString 'remote' 'origin'
$docs = Get-ContinuumString 'docsDir' 'docs'
$maxLines = Get-ContinuumNumber 'progressMaxLines' 40
$autoCommit = Get-ContinuumBool 'autoCommit' $true
$autoPush = Get-ContinuumBool 'autoPush' $true
$blockOnStop = Get-ContinuumBool 'blockOnStop' $true
$protected = @(Get-ContinuumArray 'protectedBranches' @('main', 'master'))

$branch = Get-ContinuumBranch
Get-ContinuumChanges

$op = Get-ContinuumOperation
if ($op) {
    if ($script:SafePaths.Count -gt 0) {
        Write-ContinuumMessage "Continuum: a $op is in progress, so nothing was committed or pushed. Finish or abort it, then commit and push."
    }
    exit 0
}

if (-not $branch) {
    if ($script:SafePaths.Count -gt 0) {
        Write-ContinuumMessage 'Continuum: HEAD is detached (not on a branch), so nothing was committed or pushed. Create a branch (git switch -c <name>) to keep this work.'
    }
    exit 0
}

$hasRemote = Test-ContinuumRemote $remote

# What would be pushed: the range of local commits not on the remote.
function Get-Range {
    if (-not $hasRemote -or -not (Test-ContinuumRef 'HEAD')) { return $null }
    & git rev-parse -q --verify '@{u}' 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { return , @('@{u}..HEAD') }
    if (Test-ContinuumRef "refs/remotes/$remote/$branch") { return , @("$remote/$branch..HEAD") }
    return , @('HEAD', '--not', "--remotes=$remote")
}

function Get-Ahead {
    $r = Get-Range
    if ($null -eq $r) { return 0 }
    $n = & git rev-list --count @r 2>$null
    if ($LASTEXITCODE -ne 0) { return 0 }
    return [int]$n
}

$ahead = Get-Ahead

# Nothing to sync (secret files alone don't count): let Claude stop.
if ($script:SafePaths.Count -eq 0 -and $ahead -eq 0) { exit 0 }

$secrets = ($script:SecretPaths -join ', ')
$range = Get-Range
$outgoingSecrets = ''
if ($null -ne $range) { $outgoingSecrets = (Get-ContinuumOutgoingSecrets $range) -join ', ' }

$isProtected = $protected -ccontains $branch
$alreadyAsked = $inputText -match '"stop_hook_active"\s*:\s*true'

# ---------- Step 1: ask Claude to do a proper handoff ----------
if ($blockOnStop -and -not $alreadyAsked) {
    if ($hasRemote) {
        $pushStep = "(3) git push -u $remote HEAD."
    } else {
        $pushStep = "(3) there is no remote named '$remote', so only commit, and tell the user to add one."
    }
    $reason = "Continuum sync: there is work on branch '$branch' that is not yet on '$remote'. Before finishing: (1) do the /handoff steps: add a session log in $docs/log/, rewrite PROGRESS.md as current state only (under ~$maxLines lines), put each new decision in its own file in $docs/decisions/ and list new docs in $docs/README.md; (2) commit with a clear message; $pushStep Then finish your reply."
    if ($secrets) { $reason = "$reason Do NOT commit these files, they look like secrets: $secrets. Add them to .gitignore before staging." }
    if ($outgoingSecrets) { $reason = "$reason WARNING: local commits that are not pushed yet contain files that look like secrets: $outgoingSecrets. Do not push; tell the user." }
    Write-ContinuumBlock $reason
    exit 0
}

# ---------- Step 2: fallback, save the work ourselves ----------
$notes = @()

if ($script:SafePaths.Count -gt 0) {
    if ($autoCommit) {
        & git add -A 2>$null | Out-Null
        # Take secret files back out of the index.
        $hasHead = Test-ContinuumRef 'HEAD'
        foreach ($s in $script:SecretPaths) {
            if ($hasHead) { & git reset -q -- $s 2>$null | Out-Null }
            else { & git rm -q --cached -- $s 2>$null | Out-Null }
        }
        & git diff --cached --quiet 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) {
            $null | & git commit -q -m 'auto-sync: save work in progress' 2>$null | Out-Null
            if ($LASTEXITCODE -eq 0) { $notes += 'Work auto-committed.' }
            else { $notes += 'Auto-commit FAILED (check git config or commit hooks). Changes are not saved.' }
        }
    } else {
        $notes += 'There are uncommitted changes (autoCommit is off). Commit them before switching devices.'
    }
}

$ahead = Get-Ahead
$range = Get-Range
if ($null -ne $range) { $outgoingSecrets = (Get-ContinuumOutgoingSecrets $range) -join ', ' }

function Invoke-PushWithRetry {
    $delay = 2
    if ($env:CONTINUUM_RETRY_DELAY) { $delay = [int]$env:CONTINUUM_RETRY_DELAY }
    for ($attempt = 1; ; $attempt++) {
        $err = (& git push -q -u $remote HEAD 2>&1 | Out-String)
        if ($LASTEXITCODE -eq 0) { return 0 }
        if ($err -match 'rejected|non-fast-forward|fetch first') { return 2 }
        if ($attempt -ge 3) { return 1 }
        Start-Sleep -Seconds $delay
        $delay = $delay * 2
    }
}

if ($ahead -ne 0) {
    if (-not $hasRemote) {
        $notes += "Committed locally only: there is no remote named '$remote'."
    } elseif (-not $autoPush) {
        $notes += 'Not pushed (autoPush is off). Run git push before switching devices.'
    } elseif ($isProtected) {
        $notes += "Not pushed: '$branch' is a protected branch. Push it yourself (git push) or allow it in .claude/continuum.json."
    } elseif ($outgoingSecrets) {
        $notes += "Push REFUSED: commits to push contain files that look like secrets: $outgoingSecrets. Remove them from those commits first."
    } else {
        switch (Invoke-PushWithRetry) {
            0 { $notes += "Pushed to $remote/$branch." }
            2 { $notes += "Push REJECTED: '$remote' has newer commits. Run git pull --rebase, then git push." }
            default { $notes += 'Push FAILED (network or permissions). Work is committed locally only. Run git push before switching devices.' }
        }
    }
}

if ($secrets) { $notes += "Not committed because they look like secrets: $secrets. Add them to .gitignore." }

if ($notes.Count -gt 0) { Write-ContinuumMessage ('Continuum: ' + ($notes -join ' ')) }
exit 0
