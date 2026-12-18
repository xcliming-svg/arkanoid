# Each run has independent logs. The launch command can also report a running job.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Set-Location $root
$base=Join-Path $root 'build/campaign_v2'
New-Item -ItemType Directory -Force $base | Out-Null
# A requested visual-only rerun has its own process and does not stop a running
# balance matrix or modify its source baseline. The normal path remains full.
$retryRequest=Join-Path $base 'web_retry_request.json'
if (Test-Path -LiteralPath $retryRequest) {
    $request=Get-Content -LiteralPath $retryRequest -Raw | ConvertFrom-Json
    if ($request.mode -in @('campaign_web_retry','campaign_contract_retry','campaign_loader_candidate') -and $request.id -match '^\d{8}_\d{6}_\d{3}$') {
        $retryLog=Join-Path $base ("web_retry_"+$request.id+".log")
        $retryErr=Join-Path $base ("web_retry_"+$request.id+".err")
        if (Test-Path -LiteralPath $retryLog) {
            Get-Content $retryLog -Tail 12
            return
        }
        $retryArgs=@('-NoProfile','-ExecutionPolicy','Bypass','-File','tools/verify_campaign_web.ps1')
        if ($request.mode -eq 'campaign_contract_retry') { $retryArgs+='-ContractsOnly' }
        if ($request.mode -eq 'campaign_loader_candidate') { $retryArgs+='-LoaderCandidate' }
        $job=Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList $retryArgs -WorkingDirectory $root -RedirectStandardOutput $retryLog -RedirectStandardError $retryErr -WindowStyle Hidden -PassThru
        @{pid=$job.Id;log=$retryLog;errors=$retryErr;request=$request.id} | ConvertTo-Json | Set-Content (Join-Path $base 'web_retry_active.json')
        Move-Item -LiteralPath $retryRequest -Destination (Join-Path $base ("web_retry_"+$request.id+".request.json"))
        Write-Output "WEB_RETRY_LOG $retryLog"
        if ($job.WaitForExit(15000)) { Get-Content $retryLog -Tail 12; exit $job.ExitCode }
        Get-Content $retryLog -Head 5
        Write-Output "RUNNING $($job.Id)"
        return
    }
    throw 'Invalid campaign Web retry request'
}
$state=Join-Path $base 'active.json'
if (Test-Path $state) {
    $last=Get-Content $state -Raw | ConvertFrom-Json
    $active=Get-Process -Id $last.pid -ErrorAction SilentlyContinue
    if ($active -and $active.StartTime.ToUniversalTime().Ticks.ToString() -eq $last.started) {
        Write-Output "RUNNING $($last.log)"
        Get-Content $last.log -Tail 8
        return
    }
}
$label=Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$log=Join-Path $base "$label.log"
$err=Join-Path $base "$label.err"
$job=Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File','tools/verify_drop_economy.ps1','-ParallelJobs','0') -WorkingDirectory $root -RedirectStandardOutput $log -RedirectStandardError $err -WindowStyle Hidden -PassThru
@{pid=$job.Id;started=$job.StartTime.ToUniversalTime().Ticks.ToString();log=$log;errors=$err} | ConvertTo-Json | Set-Content $state
Write-Output "VERIFY_LOG $log"
if ($job.WaitForExit(15000)) {
    Get-Content $log -Tail 15
    Get-Content $err -Tail 15
    exit $job.ExitCode
}
Get-Content $log -Head 5
Get-Content $log -Tail 5
Write-Output "RUNNING $($job.Id)"
