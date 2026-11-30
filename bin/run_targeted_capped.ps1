# Runs a focused set of V tests with one compiler job at a time and a
# hard 8 GB ceiling on the process tree. The watchdog kills the tree if the
# ceiling is reached, so a runaway compile cannot exhaust system memory.
$ErrorActionPreference = 'Continue'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$vexe = if ($env:VEXE) { $env:VEXE } else { 'v' }
$logDir = Join-Path $env:TEMP 'vgodot-tests'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$status = Join-Path $logDir 'targeted-status.log'
$limitMb = 8000

$tests = @(
    'reflect/version_test.v',
    'reflect/reflect_test.v',
    'reflect/ffi_test.v',
    'unify/plan_test.v',
    'classapi/classapi_test.v',
    'classapi/virtual_test.v',
    'safety/safety_test.v',
    'migrate/migrate_test.v',
    'bridge/entry_test.v',
    'generator/src/convert_test.v',
    'generator/src/generator_api_test.v',
    'generator/src/generator_interface_test.v',
    'generator/src/helpers_test.v',
    'generator/src/operators_test.v'
)

$env:VJOBS = '1'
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

"START $(Get-Date -Format o) VJOBS=1 limit=${limitMb}MB" | Out-File $status -Encoding utf8

foreach ($test in $tests) {
    $log = Join-Path $logDir ("targeted-" + ($test -replace '[\\/]', '_') + ".log")
    $proc = Start-Process -FilePath $vexe -ArgumentList @(
        '-cc', 'clang', '-enable-globals', '-d', 'godot_4_7', $test
    ) -WorkingDirectory $repo -NoNewWindow -PassThru `
        -RedirectStandardOutput $log -RedirectStandardError "$log.err"

    $killed = $false
    while (-not $proc.HasExited) {
        Start-Sleep -Seconds 3
        $ids = Get-Tree $proc.Id
        $mb = 0
        foreach ($p in @(Get-Process -Id $ids -ErrorAction SilentlyContinue)) {
            $mb += [math]::Round($p.WorkingSet64 / 1MB)
        }
        if ($mb -gt $limitMb) {
            "KILLED $test at ${mb}MB" | Out-File $status -Append -Encoding utf8
            foreach ($id in $ids) { Stop-Process -Id $id -Force -ErrorAction SilentlyContinue }
            $killed = $true
            break
        }
    }
    $result = if ($killed) { 'KILLED' } else { "EXIT=$($proc.ExitCode)" }
    "$result $test" | Out-File $status -Append -Encoding utf8
}

"END $(Get-Date -Format o)" | Out-File $status -Append -Encoding utf8
