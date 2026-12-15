param(
    [Parameter(Mandatory=$true)][int]$SerialPid,
    [Parameter(Mandatory=$true)][ValidatePattern('^\d{8}_\d{6}_\d{3}$')][string]$SerialRun,
    [Parameter(Mandatory=$true)][ValidatePattern('^\d{8}_\d{6}_\d{3}$')][string]$BaselineRun
)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$verifier=Join-Path $PSScriptRoot 'verify_drop_economy.ps1'
$tokens=$null
$parseErrors=$null
$null=[System.Management.Automation.Language.Parser]::ParseFile($verifier,[ref]$tokens,[ref]$parseErrors)
if ($parseErrors.Count) { throw ($parseErrors | Out-String) }
$source=Join-Path $root "build\combat_rework\$SerialRun"
if (Test-Path -LiteralPath (Join-Path $source 'complete.json')) {
    $done=Get-Content -LiteralPath (Join-Path $source 'complete.json') -Raw | ConvertFrom-Json
    if ($done.success -and $done.balance_rows -eq 240) { Write-Output 'ALREADY_COMPLETE'; exit 0 }
}
# Keep a verified checkpoint even if the serial process stops during a JSON write.
function Read-Checkpoint {
    for ($attempt=0; $attempt -lt 10; $attempt++) {
        try {
            $rawText=[IO.File]::ReadAllText((Join-Path $source 'balance_raw.json'))
            $checkText=[IO.File]::ReadAllText((Join-Path $source 'checks.json'))
            $baselineText=[IO.File]::ReadAllText((Join-Path $source 'baseline.json'))
            $rows=$rawText | ConvertFrom-Json
            $checks=$checkText | ConvertFrom-Json
            $seen=@{}
            foreach ($row in $rows) {
                $key='balance_s{0:00}_{1}_{2}' -f [int]$row.stage,$row.seed,$row.policy
                if ($seen.ContainsKey($key) -or $row.initial_budget -ne 0 -or -not $row.conserved) { throw 'Invalid checkpoint row' }
                $seen[$key]=$true
                if (@($checks | Where-Object { $_.name -eq $key -and $_.status -eq 'PASS' -and $_.exit -eq 0 }).Count -ne 1) { throw "Missing PASS $key" }
            }
            if ($rows.Count -lt 1 -or $rows.Count -gt 240) { throw 'Invalid checkpoint count' }
            return [pscustomobject]@{raw=$rawText;checks=$checkText;baseline=$baselineText;count=$rows.Count}
        } catch { Start-Sleep -Milliseconds 200 }
    }
    throw 'Could not read a valid checkpoint'
}
$checkpoint=Read-Checkpoint
$serial=Get-CimInstance Win32_Process -Filter "ProcessId = $SerialPid"
if ($serial) {
    if ($serial.CommandLine -notlike '*verify_drop_economy.ps1*' -or $serial.CommandLine -notlike "*$BaselineRun*" -or $serial.CommandLine -notlike '*-ResumeBalance*' -or $serial.CommandLine -like '*-ParallelJobs*') { throw 'Serial PID identity mismatch; not stopping any process' }
    # Only the identified serial verifier and its descendants are stopped.
    & taskkill.exe /PID $SerialPid /T /F | Out-Host
    if ($LASTEXITCODE -ne 0 -and (Get-Process -Id $SerialPid -ErrorAction SilentlyContinue)) { throw 'Failed to stop serial verifier' }
}
try {
    $after=Read-Checkpoint
    if ($after.count -ge $checkpoint.count) { $checkpoint=$after }
} catch { Write-Output 'Using validated pre-stop checkpoint' }
$snapshot=Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$snapshotDir=Join-Path $root "build\combat_rework\$snapshot"
New-Item -ItemType Directory -Path $snapshotDir -ErrorAction Stop | Out-Null
$encoding=[Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText((Join-Path $snapshotDir 'balance_raw.json'),$checkpoint.raw,$encoding)
[IO.File]::WriteAllText((Join-Path $snapshotDir 'checks.json'),$checkpoint.checks,$encoding)
[IO.File]::WriteAllText((Join-Path $snapshotDir 'baseline.json'),$checkpoint.baseline,$encoding)
[IO.File]::WriteAllText((Join-Path $snapshotDir 'source.txt'),$SerialRun,$encoding)
$ps=(Get-Process -Id $PID).Path
$next=Start-Process -FilePath $ps -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',$verifier,'-QaRetryFrom',$BaselineRun,'-ResumeBalance','-ResumeRowsFrom',$snapshot,'-ParallelJobs','0') -WorkingDirectory $root -PassThru
Write-Output "CHECKPOINT $snapshot ROWS $($checkpoint.count)"
Write-Output "PARALLEL_PID $($next.Id)"
