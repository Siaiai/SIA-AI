# Splan v2.5.1 lint - report only, never exits 1 for findings.
# Supports checklist tasks (preferred) and legacy table tasks.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Path,
    [string]$Framework = ''
)
$ErrorActionPreference = 'Stop'
$issues = New-Object 'System.Collections.Generic.List[object]'
function Add-Issue($Level, $Code, $File, $Line, $Message) {
    $issues.Add([pscustomobject]@{ Level = $Level; Code = $Code; File = $File; Line = $Line; Message = $Message })
}
function Cells($Line) {
    return @($Line.Trim().Trim('|').Split('|') | ForEach-Object { $_.Trim() })
}
if (-not (Test-Path -LiteralPath $Path)) {
    Add-Issue 'ERROR' 'PLAN-000' $Path 1 'plan file not found'
    Write-Host 'SUMMARY: 1 error(s), 0 warning(s), 0 info(s)'
    exit 0
}
$lines = @(Get-Content -LiteralPath $Path -Encoding UTF8)
if ($lines.Count -eq 0) {
    Add-Issue 'ERROR' 'PLAN-000' $Path 1 'plan file is empty'
    Write-Host 'SUMMARY: 1 error(s), 0 warning(s), 0 info(s)'
    exit 0
}
$fence = New-Object 'bool[]' $lines.Count
$inFence = $false
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i].TrimStart().StartsWith('```')) { $fence[$i] = $true; $inFence = -not $inFence; continue }
    $fence[$i] = $inFence
}
$comment = New-Object 'bool[]' $lines.Count
$inComment = $false
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '<!--') { $inComment = $true }
    $comment[$i] = $inComment
    if ($lines[$i] -match '-->') { $inComment = $false }
}
$sec = @{}
for ($i = 0; $i -lt $lines.Count; $i++) {
    if (-not $fence[$i] -and -not $comment[$i] -and $lines[$i] -match '^##\s+(\d+)\b') { $sec[[int]$Matches[1]] = $i }
}
function Get-Range($N) {
    if (-not $sec.ContainsKey($N)) { return @(-1, -1) }
    $s = [int]$sec[$N]
    $e = $lines.Count - 1
    for ($k = $s + 1; $k -lt $lines.Count; $k++) {
        if (-not $fence[$k] -and -not $comment[$k] -and $lines[$k] -match '^##\s+\d+\b') { $e = $k - 1; break }
    }
    return @($s, $e)
}
$count = $lines.Count
$planDir = Split-Path -Parent (Resolve-Path -LiteralPath $Path).Path
if ($count -gt 240) { Add-Issue 'WARN' 'PLAN-010' $Path 1 "plan has $count lines (>240); tidy required" }
elseif ($count -gt 200) { Add-Issue 'WARN' 'PLAN-010' $Path 1 "plan has $count lines (>200)" }
foreach ($n in @(0, 1, 2)) {
    if (-not $sec.ContainsKey($n)) { Add-Issue 'WARN' 'PLAN-001' $Path 1 "missing required section $n" }
}

$r0 = Get-Range 0
if ($r0[0] -ge 0) {
    $n0 = 0
    for ($i = $r0[0] + 1; $i -le $r0[1]; $i++) {
        if ($fence[$i] -or $comment[$i]) { continue }
        if ($lines[$i].Trim()) { $n0++ }
    }
    if ($n0 -gt 5) { Add-Issue 'WARN' 'PLAN-013' $Path ($r0[0] + 1) "section 0 has $n0 lines (>5); keep only now/wait/risk/updated" }
}

$feat = @{}
$r2 = Get-Range 2
if ($r2[0] -ge 0) {
    for ($i = $r2[0]; $i -le $r2[1]; $i++) {
        if ($fence[$i] -or $comment[$i]) { continue }
        $l = $lines[$i].Trim()
        if (-not $l.StartsWith('|')) { continue }
        $c = Cells $l
        if ($c.Count -lt 2) { continue }
        $name = $c[0]
        if (-not $name -or $name -match '^:?-{3,}:?$' -or $name -match '^<') { continue }
        $next = $i + 1
        while ($next -le $r2[1] -and ($fence[$next] -or $comment[$next] -or -not $lines[$next].Trim().StartsWith('|'))) { $next++ }
        if ($next -le $r2[1]) {
            $nc = Cells $lines[$next].Trim()
            if ($nc.Count -gt 0 -and $nc[0] -match '^:?-{3,}:?$') { continue }
        }
        $feat[$name] = $true
        if ($c.Count -lt 7) { Add-Issue 'WARN' 'PLAN-021' $Path ($i + 1) "feature row has $($c.Count) cells; expected 7" }
        elseif ($c[3] -notmatch '^\d{4}-\d{2}-\d{2}$') { Add-Issue 'WARN' 'PLAN-022' $Path ($i + 1) 'feature date must be YYYY-MM-DD' }
        if ($c.Count -ge 7 -and $c[6] -and $c[6] -notmatch '^<' -and $c[6] -match '\.(c|h|cc|cpp|hpp|py|js|ts|tsx|ps1|md)\b|[\\/]') {
            Add-Issue 'WARN' 'PLAN-024' $Path ($i + 1) 'feature target should be a module or framework link, not a file path'
        }
    }
}

$tasks = @{}
$r1 = Get-Range 1
if ($r1[0] -ge 0) {
    for ($i = $r1[0]; $i -le $r1[1]; $i++) {
        if ($fence[$i] -or $comment[$i]) { continue }
        $l = $lines[$i].Trim()
        if ($l -match '^\-\s*\[ \]\s+\*\*(T\d+(?:-\d+)?)\b') {
            $id = $Matches[1]
            if ($tasks.ContainsKey($id)) { Add-Issue 'ERROR' 'TASK-001' $Path ($i + 1) "duplicate task $id" }
            $tasks[$id] = $true
            $block = @()
            $j = $i + 1
            while ($j -le $r1[1]) {
                if ($fence[$j] -or $comment[$j]) { $j++; continue }
                $t = $lines[$j].Trim()
                if ($t -match '^\-\s*\[ \]' -or $t -match '^##\s+\d+') { break }
                if ($t) { $block += $t }
                $j++
            }
            if ($block.Count -lt 2) { Add-Issue 'WARN' 'TASK-002' $Path ($i + 1) "task block has $($block.Count) detail line(s); expected meta + acceptance" }
            if (($block -join ' ') -notmatch 'P0|P1|P2') { Add-Issue 'WARN' 'TASK-003' $Path ($i + 1) 'task block needs P0/P1/P2' }
            if (($block -join ' ') -match '<[^>]+>') { Add-Issue 'WARN' 'TASK-004' $Path ($i + 1) 'task block has placeholders' }
            foreach ($b in $block) {
                if ($b -match '笔记：\s*`?([^`·]+?)(?:`|\s*·|\s*$)') {
                    $v = $Matches[1].Trim()
                    if ($v -and $v -notmatch '^<') {
                        $target = $v
                        if (-not [System.IO.Path]::IsPathRooted($target)) { $target = Join-Path $planDir $target }
                        if (-not (Test-Path -LiteralPath $target)) { Add-Issue 'WARN' 'PLAN-043' $Path ($i + 1) "requirement note not found: $v" }
                    }
                }
            }
            $i = $j - 1
            continue
        }
        if ($l -match '^\|\s*(T\d+(?:-\d+)?)\s*\|') {
            $c = Cells $l
            $id = $c[0]
            if ($tasks.ContainsKey($id)) { Add-Issue 'ERROR' 'TASK-001' $Path ($i + 1) "duplicate task $id" }
            $tasks[$id] = $true
            if ($c.Count -lt 6) { Add-Issue 'WARN' 'TASK-002' $Path ($i + 1) "task row has $($c.Count) cells; expected 6"; continue }
            if (-not $c[2] -or $c[2] -match '<[^>]+>') { Add-Issue 'WARN' 'TASK-004' $Path ($i + 1) 'feature is empty or placeholder' }
            if ($c[3] -notmatch '^(P0|P1|P2)$') { Add-Issue 'WARN' 'TASK-003' $Path ($i + 1) 'P must be P0/P1/P2' }
            if (-not $c[4] -or $c[4] -match '<[^>]+>') { Add-Issue 'WARN' 'TASK-004' $Path ($i + 1) 'status is empty or placeholder' }
            if (-not $c[5] -or $c[5] -match '<[^>]+>') { Add-Issue 'WARN' 'TASK-004' $Path ($i + 1) 'acceptance is empty or placeholder' }
            if ($c[2] -and $c[2] -notmatch '^<' -and $feat.Count -gt 0 -and -not $feat.ContainsKey($c[2])) {
                Add-Issue 'WARN' 'TASK-005' $Path ($i + 1) "feature '$($c[2])' is not in section 2"
            }
        }
    }
}

$r4 = Get-Range 4
if ($r4[0] -ge 0) {
    for ($i = $r4[0]; $i -le $r4[1]; $i++) {
        if ($fence[$i] -or $comment[$i]) { continue }
        $l = $lines[$i].Trim().Replace([string][char]0xFF1A, ':')
        if ($l.StartsWith('|')) {
            foreach ($cell in (Cells $l)) {
                $v = $cell.Trim().Trim('`').Trim('"').Trim("'")
                if (-not $v -or $v -match '\[\[' -or $v -match '^<' -or $v -match '^:?-{3,}:?$') { continue }
                if ($v -notmatch '[\\/]|\.md') { continue }
                $target = $v
                if (-not [System.IO.Path]::IsPathRooted($target)) { $target = Join-Path $planDir $target }
                if (-not (Test-Path -LiteralPath $target)) { Add-Issue 'WARN' 'PLAN-040' $Path ($i + 1) "link not found: $v" }
            }
            continue
        }
        if (-not $l.StartsWith('-') -or $l -notmatch ':') { continue }
        $v = ($l -split ':', 2)[1].Trim().Trim('`').Trim('"').Trim("'")
        if (-not $v -or $v -match '^\[\[|^\[' -or $v -match '^<.*>$' -or $v -notmatch '[\\/]|\.md') { continue }
        $target = $v
        if (-not [System.IO.Path]::IsPathRooted($target)) { $target = Join-Path $planDir $target }
        if (-not (Test-Path -LiteralPath $target)) { Add-Issue 'WARN' 'PLAN-040' $Path ($i + 1) "link not found: $v" }
    }
}

if ($Framework) {
    if (-not (Test-Path -LiteralPath $Framework)) {
        Add-Issue 'ERROR' 'PLAN-050' $Framework 1 'framework file not found'
    }
    else {
        $fc = @(Get-Content -LiteralPath $Framework -Encoding UTF8)
        if ($fc.Count -eq 0) { Add-Issue 'ERROR' 'PLAN-050' $Framework 1 'framework file is empty' }
    }
}

$sorted = @($issues | Sort-Object File, Line, Code)
if ($sorted.Count -eq 0) { Write-Host 'OK: no issues' }
else { $sorted | Format-Table -AutoSize | Out-String -Width 240 | Write-Host }
$e = @($issues | Where-Object { $_.Level -eq 'ERROR' }).Count
$w = @($issues | Where-Object { $_.Level -eq 'WARN' }).Count
$i2 = @($issues | Where-Object { $_.Level -eq 'INFO' }).Count
Write-Host "SUMMARY: $e error(s), $w warning(s), $i2 info(s)"
exit 0
