#Requires -Version 5.1
[CmdletBinding()]
param([switch]$Worker,[switch]$Restart)
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2
$Project=(Get-Item -LiteralPath $PSScriptRoot).Parent.FullName
$Lab=Join-Path $Project 'build/legion/balance_lab'
$Work=Join-Path $Lab 'tuning-v2.1-all'
$Initial=Join-Path $Lab 'tuning-v2.1-initial'
$PSExe=Join-Path $PSHOME 'powershell.exe'
$initialScript=Join-Path $PSScriptRoot 'run_balance_tuning.ps1'
$continueScript=Join-Path $PSScriptRoot 'continue_balance_tuning.ps1'
$nodeScript=Join-Path $PSScriptRoot 'reconcile_balance_spec.mjs'
$officialParallel=Join-Path $PSScriptRoot 'verify_legion_parallel.ps1'
function Read-Json($Path){$v=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json;return $v}
function Write-State($State,$Reason,$PidValue){
    $file=Join-Path $Work 'status.json'
    $tmp=$file+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    $process=Get-CimInstance Win32_Process -Filter ("ProcessId="+$PidValue) -ErrorAction SilentlyContinue
    $data=[ordered]@{state=$State;reason=$Reason;pid=$PidValue;process_creation=if($process){[string]$process.CreationDate}else{$null};command_line=if($process){$process.CommandLine}else{$null};project=$Project;utc=[DateTime]::UtcNow.ToString('o')}
    [IO.File]::WriteAllText($tmp,($data|ConvertTo-Json -Compress),[Text.UTF8Encoding]::new($false))
    if([IO.File]::Exists($file)){$bak=$tmp+'.bak';[IO.File]::Replace($tmp,$file,$bak);[IO.File]::Delete($bak)}else{[IO.File]::Move($tmp,$file)}
}
[IO.Directory]::CreateDirectory($Work)|Out-Null
if(-not $Worker){
    $launch=[IO.File]::Open((Join-Path $Work 'launch.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{
        $active=@(Get-CimInstance Win32_Process|Where-Object{$_.ProcessId -ne $PID -and $_.CommandLine -and $_.CommandLine -match [regex]::Escape($PSCommandPath) -and $_.CommandLine -match '(?i)\s-Worker(?:\s|$)'})
        if($active.Count -and -not $Restart){Write-Host "BALANCE_ALL_ALREADY_RUNNING PID=$($active[0].ProcessId)";return}
        if($active.Count -gt 1){throw 'Multiple worker processes detected; refusing restart'}
        foreach($path in @($PSCommandPath,$initialScript,$continueScript,$officialParallel,(Join-Path $Lab 'run_balance_lab.ps1'),(Join-Path $Lab 'run_candidate_batch.ps1'))){
            $tokens=$null;$parseErrors=$null
            $null=[System.Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$parseErrors)
            if(@($parseErrors).Count){throw ('Parser failed '+$path+': '+(@($parseErrors|ForEach-Object{$_.Message})-join '; '))}
        }
        # Scheduling-only derived verifier; preserve exact official rules.
        $original=Join-Path $Project 'tools/verify_legion.ps1'
        $ot=$null;$oe=$null;$pt=$null;$pe=$null
        $origAst=[System.Management.Automation.Language.Parser]::ParseFile($original,[ref]$ot,[ref]$oe)
        $parAst=[System.Management.Automation.Language.Parser]::ParseFile($officialParallel,[ref]$pt,[ref]$pe)
        if(@($oe).Count -or @($pe).Count){throw 'Official verifier syntax failed'}
        foreach($name in @('Quote-Arg','Invoke-LegionCheck','Invoke-PlatformChecks','Invoke-CheckpointParity')){
            $o=@($origAst.FindAll({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true))
            $q=@($parAst.FindAll({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true))
            if($o.Count -ne 1 -or $q.Count -ne 1 -or $o[0].Extent.Text.Replace([string][char]13,'') -cne $q[0].Extent.Text.Replace([string][char]13,'')){throw "Official verifier function differs: $name"}
        }
        $origText=(Get-Content -LiteralPath $original -Raw -Encoding UTF8).Replace([string][char]13,'')
        $parText=(Get-Content -LiteralPath $officialParallel -Raw -Encoding UTF8).Replace([string][char]13,'')
        $start=$origText.LastIndexOf('$Cases = [Collections.Generic.List[object]]::new()')
        $end=$origText.IndexOf('$Results = [Collections.Generic.List[object]]::new()',$start)
        if($start -lt 0 -or $end -le $start -or -not $parText.Contains($origText.Substring($start,$end-$start))){throw 'Official case matrix differs'}
        $start=$origText.IndexOf('# Aggregate every expected current-signature case')
        if($start -lt 0 -or -not $parText.TrimEnd().EndsWith($origText.Substring($start).TrimEnd())){throw 'Official aggregation or pass criteria differs'}
        Write-Host 'LEGION_OFFICIAL_RULES_UNCHANGED'
        $node=(Get-Command node -CommandType Application -ErrorAction Stop).Source
        & $node --check $nodeScript
        if($LASTEXITCODE -ne 0){throw 'Numeric specification reconciliation syntax failed'}
        & $PSExe -NoProfile -File $continueScript -ValidateOnly
        if($LASTEXITCODE -ne 0){throw 'Continuation self-test failed'}
        # Explicit regression for the original completed-batch aggregation error.
        $batch=Join-Path $Lab 'experiments/A2D15AEE7DC8B4580E15A04D/results.json'
        if(Test-Path -LiteralPath $batch){
            $rows=@(Read-Json $batch)
            if($rows.Count -ne 13 -or @($rows|Where-Object{$_.status -ne 'COMPLETED'}).Count){throw 'Original batch result count/status mismatch; preserve evidence'}
            Write-Host 'LEGION_INITIAL_BATCH_COUNT_OK 13/13'
        }
        if($Restart -and $active.Count){
            $continuation=Join-Path $Lab 'tuning-v2.1-continuation'
            # Never interrupt a promotion, official verification or a continuation
            # that has already adopted the adaptive worker configuration.
            if(Test-Path -LiteralPath (Join-Path $continuation 'status.json')){
                $cs=Read-Json (Join-Path $continuation 'status.json')
                if($cs.status -eq 'RUNNING' -or $cs.product_applied -ne $false){
                    Write-Host 'BALANCE_RESTART_SKIPPED continuation already running or product transaction active'
                    return
                }
            }
            $journal=Join-Path $continuation 'promotion-transaction.json'
            if(Test-Path -LiteralPath $journal){
                $tx=Read-Json $journal
                if($tx.status -in @('PREPARED','APPLYING','VERIFYING','ROLLBACK_FAILED','COMMITTED')){throw 'Product promotion journal blocks restart'}
            }
            $state=Read-Json (Join-Path $Work 'status.json')
            $initState=Read-Json (Join-Path $Initial 'status.json')
            $target=$active[0]
            if($state.pid -ne $target.ProcessId -or $state.state -ne 'RUNNING' -or $initState.product_applied -ne $false){throw 'Worker identity/state mismatch; refusing interruption'}
            if($target.Name -ne 'powershell.exe' -or $target.CommandLine -notmatch [regex]::Escape($PSCommandPath)){throw 'Worker executable or project identity mismatch'}
            $marker=Join-Path $Work 'restart-request.json'
            [IO.File]::WriteAllText($marker,([ordered]@{target_pid=$target.ProcessId;utc=[DateTime]::UtcNow.ToString('o')}|ConvertTo-Json -Compress),[Text.UTF8Encoding]::new($false))
            $current=Get-CimInstance Win32_Process -Filter ("ProcessId="+$target.ProcessId)
            if($current -and $current.CreationDate -eq $target.CreationDate -and $current.CommandLine -eq $target.CommandLine){
                # Only the identified tuning worker and its own descendants.
                & "$env:SystemRoot\System32\taskkill.exe" /PID $target.ProcessId /T /F | ForEach-Object{Write-Host $_}
                if($LASTEXITCODE -ne 0 -and (Get-Process -Id $target.ProcessId -ErrorAction SilentlyContinue)){throw 'Tuning worker termination failed'}
            }
            $until=[DateTime]::UtcNow.AddSeconds(20)
            $probe=$null
            while($null -eq $probe){
                try{$probe=[IO.File]::Open((Join-Path $Work 'worker.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
                catch [IO.IOException]{if([DateTime]::UtcNow -ge $until){throw 'Worker lock did not release'};Start-Sleep -Milliseconds 250}
            }
            $probe.Dispose()
            Write-State 'STOPPED_FOR_RESTART' 'Verified results and checkpoints retained; unfinished run evidence will be revalidated or replayed' $target.ProcessId
            Write-Host "BALANCE_OLD_WORKER_STOPPED PID=$($target.ProcessId)"
        }
        $marker=Join-Path $Work 'restart-request.json'
        if(Test-Path -LiteralPath $marker){[IO.File]::Delete($marker)}
        $stamp=[DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')
        $stdout=Join-Path $Work ($stamp+'.stdout.log')
        $stderr=Join-Path $Work ($stamp+'.stderr.log')
        $proc=Start-Process -FilePath $PSExe -ArgumentList @('-NoProfile','-File',('"'+$PSCommandPath+'"'),'-Worker') -WorkingDirectory $Project -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
        Write-Host "BALANCE_ALL_STARTED PID=$($proc.Id) STDOUT=$stdout STDERR=$stderr"
        return
    }finally{$launch.Dispose()}
}
$lock=[IO.File]::Open((Join-Path $Work 'worker.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try{
    Write-State 'RUNNING' 'Direct resume: verify existing source/case evidence, then start at round five or later' $PID
    $workers=[int][Math]::Min(16,[Environment]::ProcessorCount)
    $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $freeMiB=[double]$os.FreePhysicalMemory/1024
    if($freeMiB -lt 1024){throw 'Insufficient free physical memory'}
    Write-Host "LEGION_GLOBAL_CEILING workers=$workers logical_cpu=$([Environment]::ProcessorCount) available_mib=$freeMiB"
    $history=@(Read-Json (Join-Path $Lab 'tuning-v2.1-continuation/round-history.json'))
    if($history.Count -lt 4 -or $history[3].best.name -ne 'r4-mixed'){throw 'Existing four-round checkpoint absent; do not replay initial experiments'}
    $main=Join-Path $Lab 'run_balance_lab.ps1'
    $batch=Join-Path $Lab 'run_candidate_batch.ps1'
    $guard='68D77518F71A3B24A46BB4A6A36C66AD62DE63317759AD336825712AA62CCDF1'
    $sig='E9678810F0D966FC947F1A5A3C3C6BAE6C8E284396857C6755BFD506B773A783'
    $run=Join-Path $Lab ("runs/"+$guard)
    $stampPath=Join-Path $Work 'resume-runner-validation.json'
    $hashes=[ordered]@{main=(Get-FileHash -LiteralPath $main).Hash;batch=(Get-FileHash -LiteralPath $batch).Hash;continuation=(Get-FileHash -LiteralPath $continueScript).Hash;official=(Get-FileHash -LiteralPath $officialParallel).Hash}
    $prior=if(Test-Path -LiteralPath $stampPath){Read-Json $stampPath}else{$null}
    $valid=$false
    if($prior -and $prior.guard -eq $guard -and $prior.status -eq 'PASS'){
        $valid=$true
        foreach($k in $hashes.Keys){if(-not $prior.hashes.PSObject.Properties[$k] -or $prior.hashes.$k -ne $hashes[$k]){$valid=$false;break}}
    }
    if(-not $valid){
        & $PSExe -NoProfile -File $main -Mode SelfTest -Project $Project -LabRoot $Lab | ForEach-Object{Write-Host $_}
        if($LASTEXITCODE -ne 0){throw 'Balance Lab self-test failed'}
        # Plan never launches a battle. Revalidate all 120 existing reference
        # records once for this changed runner; refuse silent replay on rejection.
        & $PSExe -NoProfile -File $main -Mode Plan -Suite Representative -Project $Project -LabRoot $Lab | ForEach-Object{Write-Host $_}
        if($LASTEXITCODE -ne 0){throw 'Baseline evidence audit failed'}
        $baseline=Read-Json (Join-Path $run 'representative.report.json')
        if($baseline.guard -ne $guard -or $baseline.signature -ne $sig -or $baseline.completed -ne 120 -or $baseline.errors -ne 0 -or $baseline.pending -ne 0){throw 'Some historical reference cases are not verified; inspect rejected evidence before replay'}
        $caseFile=Join-Path $Work 'resume-six.cases.json'
        $cases=@($baseline.rows|Where-Object{$_.group -eq 'baseline' -and $_.seed -eq 501}|ForEach-Object{[pscustomobject]@{stage=$_.stage;seed=$_.seed;tier=$_.tier;policy=$_.policy;aim_policy=$_.aim;upgrade_policy=$_.upgrades;element_policy=$_.element;loadout=$_.loadout;group=$_.group}})
        if($cases.Count -ne 6){throw 'Baseline paired case mismatch'}
        [IO.File]::WriteAllText($caseFile,(ConvertTo-Json -InputObject $cases -Depth 20 -Compress),[Text.UTF8Encoding]::new($false))
        # Two real parity cases are deliberate validation of the changed runner,
        # not a rerun of the previously completed candidate exploration.
        & $PSExe -NoProfile -File $main -Mode Run -Suite Custom -CaseFile $caseFile -Project $Project -LabRoot $Lab -Workers 2 -VerifyParallel | ForEach-Object{Write-Host $_}
        if($LASTEXITCODE -ne 0){throw 'Updated runner parity test failed'}
        $parity=Read-Json (Join-Path $run 'parallel-parity.json')
        if(-not $parity.passed -or $parity.guard -ne $guard -or $parity.script_sha256 -ne $hashes.main){throw 'Updated parity evidence missing'}
        $temp=$stampPath+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
        [IO.File]::WriteAllText($temp,(ConvertTo-Json -InputObject ([ordered]@{status='PASS';guard=$guard;hashes=$hashes;baseline_cached=120;parity_cases=2;utc=[DateTime]::UtcNow.ToString('o')}) -Depth 10 -Compress),[Text.UTF8Encoding]::new($false))
        if([IO.File]::Exists($stampPath)){$bak=$temp+'.bak';[IO.File]::Replace($temp,$stampPath,$bak);[IO.File]::Delete($bak)}else{[IO.File]::Move($temp,$stampPath)}
    }else{Write-Host 'LEGION_RESUME_RUNNER_SELFTEST_REUSED'}
    # The continuation rechecks current baseline and selected parent guards.
    # Initial candidates and completed rounds 1-4 are not invoked.
    Write-State 'RUNNING' 'Adaptive candidate search, gates and conditional official acceptance' $PID
    & $PSExe -NoProfile -File $continueScript -Workers $workers | ForEach-Object{Write-Host $_}
    $exit=$LASTEXITCODE
    if($exit -eq 0){Write-State 'PASS' 'Official automated acceptance passed; manual and economy remain separate' $PID}
    elseif($exit -eq 3){Write-State 'FAIL' 'Focused search not qualified; inspect checkpoint and rejection evidence' $PID}
    else{Write-State 'ERROR' "Continuation exit $exit" $PID}
    exit $exit
}catch{Write-State 'ERROR' $_.Exception.Message $PID;throw}
finally{$lock.Dispose()}
