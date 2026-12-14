#Requires -Version 5.1
[CmdletBinding()]
param([ValidateRange(0,16)][int]$Workers=0,[string]$Godot='')
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2
$Project=(Get-Item -LiteralPath $PSScriptRoot).Parent.FullName
$Lab=Join-Path $Project 'build/legion/balance_lab'
$Main=Join-Path $Lab 'run_balance_lab.ps1'
$Batch=Join-Path $Lab 'run_candidate_batch.ps1'
$PSExe=Join-Path $PSHOME 'powershell.exe'
$Guard='68D77518F71A3B24A46BB4A6A36C66AD62DE63317759AD336825712AA62CCDF1'
$Signature='E9678810F0D966FC947F1A5A3C3C6BAE6C8E284396857C6755BFD506B773A783'
$Base=Join-Path $Lab "runs/$Guard/representative.report.json"
$Work=Join-Path $Lab 'tuning-v2.1-initial'
# The global candidate pool shares all available logical cores within the memory budget.
# The earlier four-worker run completed without a runtime error.
# Use the known four-slot baseline as a floor only when memory is adequate.
if($Workers -eq 0){
    $cpu=[Environment]::ProcessorCount
    $cpuLimit=[int][Math]::Max(1,[Math]::Min(16,$cpu))
    $memoryLimit=4
    try{
        $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $freeMiB=[Math]::Floor([double]$os.FreePhysicalMemory/1024.0)
        $totalMiB=[Math]::Floor([double]$os.TotalVisibleMemorySize/1024.0)
        # Initial scheduling budget, not a measured peak: 512 MiB/worker
        # and 768 MiB OS headroom. Never silently fall back to serial.
        $memoryLimit=[int][Math]::Floor(($freeMiB-768)/512)
        Write-Host "LEGION_MEMORY total_mib=$totalMiB available_mib=$freeMiB estimated_worker_mib=512 reserve_mib=768"
    }catch{Write-Warning 'Memory query failed; retain proven four-worker cap'}
    $Workers=[int][Math]::Min(16,[Math]::Min($cpuLimit,$memoryLimit))
    if($Workers -lt 2){throw 'Insufficient current memory for at least two concurrent headless simulations; free memory and retry'}
    Write-Host "LEGION_ADAPTIVE_WORKERS cpu=$cpu cpu_limit=$cpuLimit memory_limit=$memoryLimit workers=$Workers"
}
if(-not $Godot){$Godot=$env:GODOT_CONSOLE}
if(-not $Godot){$Godot=Join-Path (Split-Path -Parent $Project) 'not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'}
function Read-Json($Path){$value=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json;return $value}
function Write-Json($Path,$Value){
    [IO.Directory]::CreateDirectory((Split-Path -Parent $Path))|Out-Null
    $temp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    [IO.File]::WriteAllText($temp,(ConvertTo-Json -InputObject $Value -Depth 80 -Compress),[Text.UTF8Encoding]::new($false))
    if([IO.File]::Exists($Path)){$backup=$temp+'.bak';[IO.File]::Replace($temp,$Path,$backup);[IO.File]::Delete($backup)}else{[IO.File]::Move($temp,$Path)}
}
function Invoke-Child($Script,[string[]]$Arguments,[string]$Marker){
    $found=''
    & $PSExe -NoProfile -File $Script @Arguments | ForEach-Object {
        Write-Host $_
        if(([string]$_).StartsWith($Marker)){$found=([string]$_).Substring($Marker.Length)}
    }
    if($LASTEXITCODE -ne 0){throw "Child failed ($LASTEXITCODE): $Script"}
    if(-not $found){throw "Missing child marker: $Marker"}
    return $found
}
function Invoke-Lab([string[]]$Arguments){
    return Invoke-Child $Main ($Arguments+@('-Godot',$Godot,'-LabRoot',$Lab)) 'REPORT_PATH='
}
function Assert-Report($Report,[int]$Count){
    if($Report.planned -ne $Count -or $Report.completed -ne $Count -or $Report.errors -ne 0 -or $Report.pending -ne 0){throw 'Incomplete or erroneous report'}
}
function Status($Phase,$State,$Reason){
    Write-Json (Join-Path $Work 'status.json') ([ordered]@{phase=$Phase;status=$State;reason=$Reason;utc=[DateTime]::UtcNow.ToString('o');product_applied=$false;official_738='NOT_RUN';manual_play='NOT_RUN';economy='NOT_RUN'})
}
function Make-Patch($Name,$Changes,$Hypothesis){
    $path=Join-Path $Work ("patches/"+$Name+'.json')
    Write-Json $path ([ordered]@{name=$Name;baseline_signature=$Signature;baseline_guard=$Guard;hypothesis=$Hypothesis;changes=@($Changes)})
    return $path
}
function Run-Batch($Name,$Items){
    $manifest=Join-Path $Work ($Name+'.json')
    Write-Json $manifest ([ordered]@{schema=1;baseline_report=$Base;baseline_signature=$Signature;baseline_guard=$Guard;candidates=@($Items)})
    $dir=Invoke-Child $Batch @('-Mode','Run','-ExperimentManifest',$manifest,'-Project',$Project,'-Godot',$Godot,'-Workers',[string]$Workers,'-ApproveCandidateBatch') 'EXPERIMENT_RESULTS='
    $results=@(Read-Json (Join-Path $dir 'results.json'))
    $plan=Read-Json (Join-Path $dir 'plan.json')
    $bad=@($results|Where-Object{$_.status -ne 'COMPLETED'})
    if($results.Count -ne $Items.Count -or $bad.Count){throw "Batch incomplete: $dir expected=$($Items.Count) actual=$($results.Count) bad=$($bad.Count)"}
    $out=@(foreach($r in $results){
        $job=@($plan.plan|Where-Object{$_.name -eq $r.name})[0]
        $report=Read-Json $r.report
        $pairs=@(Read-Json (Join-Path (Join-Path $dir $r.name) 'paired.json'))
        $entry=($report.rows|Measure-Object planned_entry_rate -Average).Average
        $delta=($pairs|Measure-Object delta_entered -Average).Average
        [pscustomobject]@{name=$r.name;dest=$job.dest;patch=$job.patch_path;scope=$r.scope;report=$r.report;wins=$r.wins;full_entry=$r.full_entry;win_regressions=$r.win_regressions;entry_regressions=$r.entry_regressions;mean_delta_progress=$r.mean_delta_progress;mean_entry=$entry;mean_delta_entered=$delta}
    })
    Write-Json (Join-Path $Work ($Name+'.rank-input.json')) $out
    return $out
}
function Rank($Rows){
    # Exploration ranking only. Never used as the final balance gate.
    @($Rows|Where-Object{$_.win_regressions -eq 0 -and $_.entry_regressions -eq 0 -and ($_.wins -gt 0 -or $_.full_entry -gt 0 -or ($_.mean_delta_progress -gt 0 -and $_.mean_delta_entered -ge 0))}|Sort-Object @{Expression='wins';Descending=$true},@{Expression='full_entry';Descending=$true},@{Expression='mean_entry';Descending=$true},@{Expression='mean_delta_progress';Descending=$true})
}
[IO.Directory]::CreateDirectory($Work)|Out-Null
$lock=[IO.File]::Open((Join-Path $Work 'orchestrator.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try{
    Status 'baseline' 'RUNNING' ''
    foreach($file in @('run_balance_lab.ps1','run_candidate_batch.ps1')){
        $source=Join-Path $PSScriptRoot $file;$installed=Join-Path $Lab $file
        if((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $installed).Hash){throw "Tracked and installed runner differ: $file"}
    }
    # Existing baseline is revalidated by the runner, without a battle rerun.
    $basePath=Invoke-Lab @('-Mode','Plan','-Suite','Representative','-Project',$Project)
    $baseline=Read-Json $basePath
    if($baseline.signature -ne $Signature -or $baseline.guard -ne $Guard){throw 'Baseline source changed; do not mix signatures'}
    Assert-Report $baseline 120
    if($baseline.wins -ne 0 -or $baseline.full_entry -ne 0){throw 'Unexpected baseline outcome'}
    $config=Read-Json (Join-Path $PSScriptRoot 'tuning_initial_candidates.json')
    if($config.guard -ne $Guard -or $config.signature -ne $Signature){throw 'Configuration baseline mismatch'}
    $keys=@($baseline.rows|Where-Object{$_.group -eq 'baseline' -and $_.seed -eq 501}|ForEach-Object{$_.case_key})
    if($keys.Count -ne 6){throw 'Expected six identical screening cases'}
    Status 'single-factor' 'RUNNING' ''
    $singleItems=@(foreach($c in $config.candidates|Where-Object{$_.change.table -eq 'skills'}){
        $path=Make-Patch $c.name @($c.change) $c.hypothesis
        [ordered]@{name=$c.name;patch_file=$path;case_keys=$keys}
    })
    $savedRank=Join-Path $Work 'single-factor.rank-input.json'
    if(Test-Path -LiteralPath $savedRank){
        $saved=@(Read-Json $savedRank)
        if($saved.Count -ne $singleItems.Count){throw 'Saved single-factor rank count mismatch'}
        foreach($r in $saved){
            $rr=Read-Json $r.report
            Assert-Report $rr 6
            $match=@($singleItems|Where-Object{$_.name -eq $r.name})
            if($match.Count -ne 1 -or $r.patch -ne $match[0].patch_file){throw 'Saved single-factor identity mismatch'}
            $check=Read-Json (Invoke-Lab @('-Mode','Plan','-Suite','Custom','-CaseFile',(Join-Path $Lab ('experiments/A2D15AEE7DC8B4580E15A04D/'+$r.name+'/cases.json')),'-Project',$r.dest))
            Assert-Report $check 6
            if($check.guard -ne $rr.guard -or $check.signature -ne $rr.signature){throw 'Saved candidate cache identity changed'}
        }
        $single=$saved
    }else{$single=@(Run-Batch 'single-factor' $singleItems)}
    $rank=@(Rank $single)
    # Stage and species patches are screened only on affected cached representative stages.
    # S14 is absent in the legacy representative set; the holdout covers it.
    $localItems=@(foreach($c in $config.candidates|Where-Object{$_.change.table -ne 'skills'}){
        $localKeys=@($baseline.rows|Where-Object{$_.group -eq 'baseline' -and $_.seed -eq 501 -and $_.stage -in $c.stages}|ForEach-Object{$_.case_key})
        if(-not $localKeys.Count){throw "Missing affected baseline cases: $($c.name)"}
        $path=Make-Patch $c.name @($c.change) $c.hypothesis
        [ordered]@{name=$c.name;patch_file=$path;case_keys=$localKeys}
    })
    $local=@(Run-Batch 'local-factors' $localItems)
    $localRank=@(foreach($g in ($local|Group-Object scope)){Rank $g.Group})
    $rejected=@((@($single)+@($local))|Where-Object{$_.name -notin @((@($rank)+@($localRank))|ForEach-Object{$_.name})})
    Write-Json (Join-Path $Work 'single-factor-selection.json') ([ordered]@{retained=$rank;local_retained=$localRank;rejected=@($rejected|ForEach-Object{[ordered]@{name=$_.name;reason='No win/full-entry gain or positive progress with nonnegative entry gain; or regression'}})})
    if(-not $rank.Count){Status 'single-factor' 'FAIL' 'No improving candidate; review raw records and strict-row movement before further tuning';exit 3}
    # Combine distinct variables only; choose at most four non-duplicate dimensions.
    $dimension=@{};$top=@(foreach($r in $rank){
        $patch=Read-Json $r.patch;$c=$patch.changes[0]
        $key="$($c.table)/$($c.id)/$($c.field)"
        if(-not $dimension.ContainsKey($key)){$dimension[$key]=$true;$r}
        if($dimension.Count -ge 4){break}
    })
    $combos=New-Object 'Collections.Generic.List[object]'
    for($i=0;$i -lt $top.Count;$i++){
        for($j=$i+1;$j -lt $top.Count;$j++){
            $a=Read-Json $top[$i].patch;$b=Read-Json $top[$j].patch
            $name="combo-$i-$j"
            $path=Make-Patch $name (@($a.changes)+@($b.changes)) "Paired interaction of $($a.name) and $($b.name)"
            $combos.Add([ordered]@{name=$name;patch_file=$path;case_keys=$keys})
        }
    }
    # Promote at most one local winner per identical scope; paired combination
    # evaluation uses the common six-case scope so it is comparable to global arms.
    foreach($g in ($localRank|Group-Object scope)){
        $localBest=@(Rank $g.Group|Select-Object -First 1)
        if(-not $localBest.Count){continue}
        $a=Read-Json $top[0].patch;$b=Read-Json $localBest[0].patch
        $name="combo-local-$($b.name)"
        $path=Make-Patch $name (@($a.changes)+@($b.changes)) "Global/local interaction of $($a.name) and $($b.name)"
        $combos.Add([ordered]@{name=$name;patch_file=$path;case_keys=$keys})
    }
    # Midpoint refinement avoids assuming monotonicity. Integer count is excluded.
    foreach($r in $top){
        $a=Read-Json $r.patch;$change=$a.changes[0]
        if($change.id -eq 'count'){continue}
        $change.after=[Math]::Round(([double]$change.before+[double]$change.after)/2,6)
        if($change.after -eq $change.before){continue}
        $duplicates=@($config.candidates|Where-Object{$_.change.table -eq $change.table -and $_.change.id -eq $change.id -and $_.change.field -eq $change.field -and [double]$_.change.after -eq [double]$change.after})
        if($duplicates.Count){continue}
        $name="refine-$($a.name)"
        $path=Make-Patch $name @($change) "Interior point of the improving coarse arm $($a.name)"
        $combos.Add([ordered]@{name=$name;patch_file=$path;case_keys=$keys})
    }
    $combined=@()
    if($combos.Count){Status 'combinations' 'RUNNING' '';$combined=@(Run-Batch 'combinations' ($combos.ToArray()))}
    $pool=@(Rank (@($single)+@($combined))|Select-Object -First 2)
    $finalists=New-Object 'Collections.Generic.List[object]'
    foreach($candidate in $pool){
        Status 'expanded-screen' 'RUNNING' $candidate.name
        $screen=Read-Json (Invoke-Lab @('-Mode','Run','-Suite','Screen','-Project',$candidate.dest,'-Workers',[string]$Workers))
        Assert-Report $screen 20
        # S01 is an added regression guard; keep S16 full natural entry as a hard gate.
        $required=@($screen.rows|Where-Object{-not $_.won -or ($_.stage -eq 16 -and -not $_.full_entry)})
        $finalists.Add([pscustomobject]@{name=$candidate.name;dest=$candidate.dest;patch=$candidate.patch;signature=$screen.signature;guard=$screen.guard;wins=$screen.wins;full_entry=$screen.full_entry;failures=$required.Count;rows=$screen.rows})
    }
    Write-Json (Join-Path $Work 'expanded-screen.json') ($finalists.ToArray())
    $eligible=@($finalists|Where-Object{$_.failures -eq 0})
    if(-not $eligible.Count){Status 'expanded-screen' 'FAIL' 'Canonical screen not passed; no product change; inspect candidate metrics and continue tuning';exit 3}
    foreach($candidate in $eligible){
        Status 'representative' 'RUNNING' $candidate.name
        $rep=Read-Json (Invoke-Lab @('-Mode','Run','-Suite','Representative','-Project',$candidate.dest,'-Workers',[string]$Workers))
        Assert-Report $rep 120
        Write-Json (Join-Path $Work ($candidate.name+'.representative.json')) $rep
        Status 'holdout' 'RUNNING' $candidate.name
        $hold=Read-Json (Invoke-Lab @('-Mode','Run','-Suite','Holdout','-Project',$candidate.dest,'-Workers',[string]$Workers,'-AllowHoldout'))
        Assert-Report $hold 128
        Write-Json (Join-Path $Work ($candidate.name+'.holdout.json')) $hold
        $holdFailures=@($hold.rows|Where-Object{-not $_.won -or ($_.stage -eq 16 -and -not $_.full_entry)})
        if(-not $holdFailures.Count){
            Status 'promotion-review' 'NOT_RUN' 'Candidate passed canonical screen/holdout; review growth/policy/skill evidence and reconcile explicit numeric design audit before product promotion and official acceptance'
            exit 4
        }
    }
    Status 'holdout' 'FAIL' 'Independent seed gate failed; product unchanged'
    exit 3
}catch{
    Status 'execution' 'ERROR' $_.Exception.Message
    throw
}finally{$lock.Dispose()}
