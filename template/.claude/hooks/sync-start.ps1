# Continuum SessionStart hook (PowerShell version of sync-start.sh, same behaviour).
# Pulls the latest work so this device starts from the same state as the others.
# Never overwrites local changes, never merges diverged work. Set CONTINUUM_DISABLE=1 to skip.
if ($env:CONTINUUM_DISABLE -eq '1') { exit 0 }
$dir = if ($env:CLAUDE_PROJECT_DIR) { $env:CLAUDE_PROJECT_DIR } else { '.' }
try { Set-Location -LiteralPath $dir -ErrorAction Stop } catch { exit 0 }
& git rev-parse --git-dir 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { exit 0 }

. (Join-Path $PSScriptRoot 'continuum-lib.ps1')

Read-ContinuumConfig
$remote = Get-ContinuumString 'remote' 'origin'
$progressHint = 'Read PROGRESS.md for where work stopped.'

function Finish([string]$msg) {
    Write-ContinuumStart "Continuum: $msg" "Continuum sync: $msg $progressHint"
    exit 0
}

$branch = Get-ContinuumBranch
if (-not $branch) { Finish 'HEAD is detached (not on a branch), so nothing was pulled. Switch to a branch before working.' }

$op = Get-ContinuumOperation
if ($op) { Finish "a $op is in progress, so nothing was pulled. Finish or abort it first." }

if (-not (Test-ContinuumRemote $remote)) {
    Finish "this repo has no remote named '$remote', so nothing was pulled. Add one (git remote add $remote <url>) to sync between devices."
}

$cloudNote = ''
if ($branch -like 'claude/*') {
    $cloudNote = " This is a cloud session branch ('$branch'): record it in PROGRESS.md so another device can merge it."
}

& git fetch -q $remote 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Finish "could not reach '$remote'. Working on the local copy, which may be out of date.$cloudNote"
}

if (-not (Test-ContinuumRef "refs/remotes/$remote/$branch")) {
    Finish "branch '$branch' is not on '$remote' yet. Nothing to pull.$cloudNote"
}

$dirty = (& git status --porcelain --ignore-submodules=dirty 2>$null) -join "`n"

if (-not (Test-ContinuumRef 'HEAD')) {
    if (-not $dirty) {
        & git merge --ff-only -q "$remote/$branch" 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { Finish "pulled '$remote/$branch'.$cloudNote" }
    }
    Finish "local branch '$branch' has no commits yet and has local files, so nothing was pulled.$cloudNote"
}

$behind = [int](& git rev-list --count "HEAD..$remote/$branch" 2>$null)
$ahead = [int](& git rev-list --count "$remote/$branch..HEAD" 2>$null)

if ($behind -eq 0) {
    $extra = ''
    if ($ahead -ne 0) { $extra = " $ahead local commit(s) are not on '$remote' yet; they will be pushed at the end of the session." }
    if ($dirty) { $extra = "$extra There are uncommitted local changes from before." }
    Finish "up to date with $remote/$branch.$extra$cloudNote"
}

if ($ahead -ne 0) {
    Finish "this device and '$remote' have diverged on '$branch' ($ahead local, $behind remote commits). Nothing was pulled. Tell the user and resolve it (git pull --rebase) before doing other work.$cloudNote"
}

if ($dirty) {
    Finish "'$remote' has $behind new commit(s), but there are uncommitted local changes, so the pull was skipped. Commit them, then run git pull --rebase.$cloudNote"
}

& git merge --ff-only -q "$remote/$branch" 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) { Finish "pulled $behind new commit(s) from $remote/$branch.$cloudNote" }
Finish "could not fast-forward to $remote/$branch. Nothing was changed. Run git pull --rebase.$cloudNote"
