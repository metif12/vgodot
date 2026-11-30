# Runs the full V suite sequentially with a hard memory ceiling.
# VJOBS=1 avoids parallel C compiles; the watchdog kills the whole process
# tree if the summed working set exceeds the limit.
$ErrorActionPreference = 'Continue'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$vexe = if ($env:VEXE) { $env:VEXE } else { 'v' }
$logDir = Join-Path $env:TEMP 'vgodot-tests'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir 'capped.log'
$status = Join-Path $logDir 'capped-status.log'
$limitMb = 12000

$env:VJOBS = '2'
$env:GODOT_EXTENSION_API = Join-Path $repo 'extension_api.json'

function Get-Tree([int]$rootId) {
    $ids = @($rootId)
    for ($i = 0; $i -lt 8; $i++) {
        $kids = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
            Where-Object { $ids -contains $_.ParentProcessId } |
            Select-Object -ExpandProperty ProcessId)
        if ($kids.Count -eq 0) { break }
        $ids += $kids
    }
    return $ids
}

"START $(Get-Date -Format o) VJOBS=2 limit=${limitMb}MB" | Out-File $status -Encoding utf8

$proc = Start-Process -FilePath $vexe -ArgumentList @(
    '-cc', 'clang', '-enable-globals', '-d', 'godot_4_7', 'test', '.'
) -WorkingDirectory $repo -NoNewWindow -PassThru `
    -RedirectStandardOutput $log -RedirectStandardError "$log.err"

while (-not $proc.HasExited) {
    Start-Sleep -Seconds 3
    $ids = Get-Tree $proc.Id
    $pooled = @(Get-Process -Id $ids -ErrorAction SilentlyContinue)
    $mb = 0
    foreach ($p in $pooled) { $mb += [math]::Round($p.WorkingSet64 / 1MB) }
    if ($mb -gt $limitMb) {
        "KILLED at ${mb}MB (limit ${limitMb}MB)" | Out-File $status -Append -Encoding utf8
        foreach ($id in $ids) { Stop-Process -Id $id -Force -ErrorAction SilentlyContinue }
        break
    }
}

"EXIT=$($proc.ExitCode) END=$(Get-Date -Format o)" | Out-File $status -Append -Encoding utf8
