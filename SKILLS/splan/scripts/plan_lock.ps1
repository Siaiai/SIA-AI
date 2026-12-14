# Splan plan lock - atomic marker for multiple planning AIs sharing one plan.
# Usage:
#   plan_lock.ps1 -Action Acquire -Path <plan.md> -As <name> -WaitSec 30
#   plan_lock.ps1 -Action Release -Path <plan.md> -As <name>
#   plan_lock.ps1 -Action Status  -Path <plan.md>
#   plan_lock.ps1 -Action Break   -Path <plan.md> -Force
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('Acquire', 'Release', 'Status', 'Break')][string]$Action,
    [Parameter(Mandatory = $true)][string]$Path,
    [string]$As = 'planner',
    [int]$WaitSec = 0,
    [int]$StaleSec = 300,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Path)) {
    Write-Host "ERROR: plan not found: $Path"
    exit 2
}

$plan = (Resolve-Path -LiteralPath $Path).Path
$lock = "$plan.lock"

function Read-Lock {
    if (-not (Test-Path -LiteralPath $lock)) { return $null }
    try {
        return (Get-Content -LiteralPath $lock -Raw -Encoding UTF8 | ConvertFrom-Json)
    }
    catch {
        return [pscustomobject]@{ owner = '?'; pid = 0; created = ''; plan = $plan; malformed = $true }
    }
}

function Get-LockAge($l) {
    if (-not $l -or -not $l.created) { return -1 }
    try { return [int]((Get-Date) - [datetime]::Parse($l.created)).TotalSeconds }
    catch { return -1 }
}

function Test-Stale($l) {
    if (-not $l) { return $false }
    $age = Get-LockAge $l
    if ($age -lt 0) { return $false }
    return ($age -gt $StaleSec)
}

function Show-Lock($l) {
    if (-not $l) { Write-Host 'LOCK: free'; return }
    $age = Get-LockAge $l
    $stale = Test-Stale $l
    Write-Host ("LOCK: busy owner={0} pid={1} age={2}s stale={3}" -f $l.owner, $l.pid, $age, $stale)
}

switch ($Action) {
    'Status' {
        Show-Lock (Read-Lock)
        exit 0
    }
    'Break' {
        if (-not $Force) {
            Write-Host 'LOCK: refusing to break without -Force (ask the user first)'
            exit 1
        }
        if (Test-Path -LiteralPath $lock) { Remove-Item -LiteralPath $lock -Force }
        Write-Host 'LOCK: broken'
        exit 0
    }
    'Release' {
        $l = Read-Lock
        if (-not $l) { Write-Host 'LOCK: already free'; exit 0 }
        if ($l.owner -ne $As -and -not $Force) {
            Write-Host ("LOCK: owned by {0}; pass -As {0} or -Force" -f $l.owner)
            exit 1
        }
        Remove-Item -LiteralPath $lock -Force
        Write-Host 'LOCK: released'
        exit 0
    }
    'Acquire' {
        $deadline = (Get-Date).AddSeconds([Math]::Max(0, $WaitSec))
        while ($true) {
            try {
                $fs = [System.IO.File]::Open($lock, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
                try {
                    $obj = [pscustomobject]@{
                        owner = $As
                        pid = $PID
                        created = (Get-Date).ToString('o')
                        plan = $plan
                    }
                    $json = $obj | ConvertTo-Json -Compress
                    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
                    $fs.Write($bytes, 0, $bytes.Length)
                }
                finally {
                    $fs.Close()
                }
                Write-Host ("LOCK: acquired owner={0} pid={1}" -f $As, $PID)
                exit 0
            }
            catch {
                $l = Read-Lock
                if ((Get-Date) -ge $deadline) {
                    Show-Lock $l
                    Write-Host 'LOCK: busy; retry later or ask the user before Break'
                    exit 1
                }
                Start-Sleep -Milliseconds 500
            }
        }
    }
}
