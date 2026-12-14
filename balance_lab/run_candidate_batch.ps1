#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Plan','Run')][string]$Mode='Plan',
    [Parameter(Mandatory=$true)][string]$ExperimentManifest,
    [string]$Project='',
    [string]$Godot='',
    [ValidateRange(1,16)][int]$Workers=4,
    [switch]$ApproveCandidateBatch
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2
$Lab=$PSScriptRoot
if(-not $Project){$Project=(Get-Item $Lab).Parent.Parent.Parent.FullName}
$Project=[IO.Path]::GetFullPath($Project)
if(-not $Godot){$Godot=$env:GODOT_CONSOLE;if(-not $Godot){$Godot=Join-Path (Split-Path -Parent $Project) 'not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'}}
$Main=Join-Path $Lab 'run_balance_lab.ps1'
$PSExe=Join-Path $PSHOME 'powershell.exe'
function Read-Json($Path){$v=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json;return $v}
function Write-Json($Path,$Object){
    [IO.Directory]::CreateDirectory((Split-Path -Parent $Path))|Out-Null
    $tmp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    [IO.File]::WriteAllText($tmp,(ConvertTo-Json -InputObject $Object -Depth 80 -Compress),[Text.UTF8Encoding]::new($false))
    if([IO.File]::Exists($Path)){$backup=$tmp+'.bak';[IO.File]::Replace($tmp,$Path,$backup);[IO.File]::Delete($backup)}else{[IO.File]::Move($tmp,$Path)}
}
function Lab-Path([string]$Path){
    $p=if([IO.Path]::IsPathRooted($Path)){[IO.Path]::GetFullPath($Path)}else{[IO.Path]::GetFullPath((Join-Path $Lab $Path))}
    if(-not $p.StartsWith($Lab+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $p -PathType Leaf)){throw "Expected a file within Balance Lab: $Path"}
    return $p
}
function Invoke-Main([string[]]$Arguments){
    $output=@(& $PSExe -NoProfile -File $Main @Arguments)
    $exit=$LASTEXITCODE
    foreach($l in $output){Write-Host $l}
    if($exit -ne 0){throw "Lab process exit $exit"}
    $report=@($output|Where-Object{[string]$_ -like 'REPORT_PATH=*'}|Select-Object -Last 1)
    if($report.Count){return ([string]$report[0]).Substring(12)}
    return ''
}
function File-Map($F){
    $m=@{}
    foreach($f in @($F.files)+@($F.extra_files)){$m[[string]$f.path]=[string]$f.sha256}
    return $m
}
function Assert-OnlyApprovedChanges($Before,$After,$Patch){
    $a=File-Map $Before;$b=File-Map $After
    $allowed=@{}
    foreach($c in $Patch.changes){
        switch($c.table){
            'stages'{$allowed['\data\legion\stages.json']=$true}
            'enemies'{$allowed['\data\legion\enemies.json']=$true}
            'skills'{$allowed['\assets\ui\data\skill_definitions.gd']=$true}
            default{throw "Unknown patch table: $($c.table)"}
        }
    }
    $changed=@(@($a.Keys)+@($b.Keys)|Sort-Object -Unique|Where-Object{-not $a.ContainsKey($_) -or -not $b.ContainsKey($_) -or $a[$_] -ne $b[$_]})
    if(-not $changed.Count){throw 'Candidate has no actual source change'}
    foreach($p in $changed){if(-not $allowed.ContainsKey($p)){throw "Unapproved changed resource: $p"}}
    foreach($p in $allowed.Keys){if($p -notin $changed){throw "Approved changed resource not modified: $p"}}
    return $changed
}
function Import-Candidate([string]$Dest,[string]$LogDir){
    [IO.Directory]::CreateDirectory($LogDir)|Out-Null
    $argsList=@('--headless','--path',('"'+$Dest+'"'),'--import','--log-file',('"'+(Join-Path $LogDir 'import.godot.log')+'"'))
    $p=Start-Process -FilePath $Godot -ArgumentList $argsList -WorkingDirectory $Dest -RedirectStandardOutput (Join-Path $LogDir 'import.stdout.log') -RedirectStandardError (Join-Path $LogDir 'import.stderr.log') -PassThru -NoNewWindow
    try{
        $handle=$p.Handle
        if(-not $p.WaitForExit(300000)){$p.Kill();$p.WaitForExit();throw 'Candidate import timeout'}
        $body=(Get-Content (Join-Path $LogDir 'import.stdout.log') -Raw)+(Get-Content (Join-Path $LogDir 'import.stderr.log') -Raw)
        if($p.ExitCode -ne 0 -or $body -match '(?im)SCRIPT ERROR:|^\s*ERROR:|Parse Error'){throw 'Candidate import failed'}
    }finally{$p.Dispose()}
}
$experimentPath=Lab-Path $ExperimentManifest
$experiment=Read-Json $experimentPath
if($experiment.schema -ne 1 -or -not $experiment.candidates.Count){throw 'Invalid experiment schema'}
$baselinePath=Lab-Path $experiment.baseline_report
$baseline=Read-Json $baselinePath
if($baseline.schema -ne 1 -or $baseline.signature -ne $experiment.baseline_signature -or $baseline.guard -ne $experiment.baseline_guard){throw 'Baseline report identity mismatch'}
$baselineMap=@{}
foreach($row in $baseline.rows){if($row.status -eq 'COMPLETED'){$baselineMap[[string]$row.case_key]=$row}}
$seen=@{};$allKeys=@{};$plan=New-Object 'Collections.Generic.List[object]'
foreach($item in $experiment.candidates){
    if($item.name -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,39}$' -or $seen.ContainsKey([string]$item.name)){throw 'Duplicate or invalid candidate name'}
    $seen[[string]$item.name]=$true
    $patchPath=Lab-Path $item.patch_file
    $patch=Read-Json $patchPath
    if($patch.baseline_signature -ne $baseline.signature -or $patch.baseline_guard -ne $baseline.guard -or -not $patch.changes.Count){throw 'Patch baseline mismatch or empty patch'}
    $keys=@($item.case_keys)
    if(-not $keys.Count -or @($keys|Sort-Object -Unique).Count -ne $keys.Count){throw 'Empty or duplicate paired cases'}
    $cases=@(foreach($key in $keys){
        if(-not $baselineMap.ContainsKey([string]$key)){throw "No completed baseline for case $key"}
        $r=$baselineMap[[string]$key];$allKeys[[string]$key]=$true
        [pscustomobject]@{stage=$r.stage;seed=$r.seed;tier=$r.tier;policy=$r.policy;aim_policy=$r.aim;upgrade_policy=$r.upgrades;element_policy=$r.element;loadout=$r.loadout;group=$r.group}
    })
    $patchHash=(Get-FileHash -LiteralPath $patchPath -Algorithm SHA256).Hash
    $plan.Add([pscustomobject]@{name=$item.name;patch_path=$patchPath;patch_sha256=$patchHash;case_keys=$keys;cases=$cases;dest=(Join-Path $Lab ('candidates/'+$item.name+'-'+$patchHash.Substring(0,8)))})
}
$batchId=(Get-FileHash -LiteralPath $experimentPath -Algorithm SHA256).Hash.Substring(0,24)
$batchDir=Join-Path $Lab ('experiments/'+$batchId)
Write-Json (Join-Path $batchDir 'plan.json') ([pscustomobject]@{baseline=$baselinePath;signature=$baseline.signature;guard=$baseline.guard;workers=$Workers;candidate_count=$plan.Count;cases=@($plan|ForEach-Object{$_.cases.Count}|Measure-Object -Sum).Sum;plan=$plan.ToArray()})
Write-Host "CANDIDATES=$($plan.Count) PLAN=$batchDir"
if($Mode -eq 'Plan'){return}
if(-not $ApproveCandidateBatch){throw 'Run requires explicit candidate-batch approval'}
if(-not (Test-Path -LiteralPath $Godot)){throw 'Godot not found'}
# Confirm the current baseline is still the approved snapshot.
$union=@(foreach($key in $allKeys.Keys){
    $r=$baselineMap[$key];[pscustomobject]@{stage=$r.stage;seed=$r.seed;tier=$r.tier;policy=$r.policy;aim_policy=$r.aim;upgrade_policy=$r.upgrades;element_policy=$r.element;loadout=$r.loadout;group=$r.group}
})
$unionPath=Join-Path $batchDir 'baseline-cases.json';Write-Json $unionPath $union
$common=@('-Godot',$Godot,'-LabRoot',$Lab)
$check=Invoke-Main (@('-Mode','Plan','-Suite','Custom','-CaseFile',$unionPath,'-Project',$Project)+$common)
$current=Read-Json $check
if($current.guard -ne $baseline.guard -or $current.completed -ne $union.Count){throw 'Baseline source or required cached cases changed'}
if($Workers -gt 1){
    $parityPath=Join-Path (Split-Path -Parent $check) 'parallel-parity.json'
    if(-not (Test-Path -LiteralPath $parityPath)){throw 'Baseline parallel parity required before candidate batch'}
    $parity=Read-Json $parityPath
    if(-not $parity.passed -or $parity.guard -ne $baseline.guard -or $parity.script_sha256 -ne (Get-FileHash -LiteralPath $Main -Algorithm SHA256).Hash){throw 'Parallel parity is stale'}
}
$results=New-Object 'Collections.Generic.List[object]'
$ready=New-Object 'Collections.Generic.List[object]'
$active=New-Object 'Collections.Generic.List[object]'
# Preserve existing results until verified replacements are available.
$priorRows=@();$cachedTotal=0
$resultsPath=Join-Path $batchDir 'results.json'
if(Test-Path -LiteralPath $resultsPath){$priorRows=@(Read-Json $resultsPath)}
function Save-BatchResults {
    $saved=@{}
    foreach($r in $priorRows){$saved[[string]$r.name]=$r}
    foreach($r in $results){$saved[[string]$r.name]=$r}
    $ordered=New-Object 'Collections.Generic.List[object]'
    foreach($j in $plan){if($saved.ContainsKey([string]$j.name)){$ordered.Add($saved[[string]$j.name])}}
    Write-Json $resultsPath ($ordered.ToArray())
}
function Save-CandidateError($Job,$Reason){
    $results.Add([pscustomobject]@{name=$Job.name;status='ERROR';reason=[string]$Reason;promotion='NOT_APPROVED'})
    Write-Warning "$($Job.name): $Reason"
    Save-BatchResults
}
function Finish-Candidate($job,$candidate,[string]$resultPath){
    $outDir=Join-Path $batchDir $job.name
    $report=Read-Json $resultPath
    if($report.guard -ne $candidate.guard -or $report.signature -ne $candidate.signature -or $report.completed -ne $job.case_keys.Count -or $report.errors -ne 0 -or $report.pending -ne 0){throw 'Incomplete or mismatched candidate report'}
        $pairs=@(foreach($r in $report.rows){
            if($r.case_key -notin $job.case_keys -or -not $baselineMap.ContainsKey([string]$r.case_key)){throw 'Unexpected paired case'}
            $b=$baselineMap[[string]$r.case_key]
            [pscustomobject]@{case_key=$r.case_key;stage=$r.stage;seed=$r.seed;before_win=$b.won;after_win=$r.won;before_full_entry=$b.full_entry;after_full_entry=$r.full_entry;delta_seconds=$r.seconds-$b.seconds;delta_progress=$r.progress-$b.progress;delta_entered=$r.entered-$b.entered;delta_hp=$r.hp_end_ratio-$b.hp_end_ratio;after_hp_min=$r.hp_min_ratio}
        })
        Write-Json (Join-Path $outDir 'paired.json') $pairs
        $result=[pscustomobject]@{name=$job.name;status='COMPLETED';scope=($job.case_keys|Sort-Object)-join ',';signature=$report.signature;report=$resultPath;paired=$pairs.Count;wins=@($pairs|Where-Object{$_.after_win}).Count;full_entry=@($pairs|Where-Object{$_.after_full_entry}).Count;win_regressions=@($pairs|Where-Object{$_.before_win -and -not $_.after_win}).Count;entry_regressions=@($pairs|Where-Object{$_.before_full_entry -and -not $_.after_full_entry}).Count;mean_delta_progress=($pairs|Measure-Object delta_progress -Average).Average;promotion='NOT_APPROVED'}
    $results.Add($result)
    Save-BatchResults
}
function Quote-Arg([string]$Value){
    if($Value -match '[\s"]'){return '"'+$Value.Replace('"','\"')+'"'}
    return $Value
}
# Clone/import and fingerprint one at a time (shared baseline lock). Battle
# workers are independent and compete for one shared global engine-slot pool.
foreach($job in $plan){
    $outDir=Join-Path $batchDir $job.name
    $casePath=Join-Path $outDir 'cases.json';Write-Json $casePath $job.cases
    $sealPath=Join-Path $outDir 'candidate-seal.json'
    $globalSeal=Join-Path $job.dest 'build/legion/candidate-seal.json'
    try{
        if((Get-FileHash -LiteralPath $job.patch_path -Algorithm SHA256).Hash -ne $job.patch_sha256){throw 'Patch changed after planning'}
        $patch=Read-Json $job.patch_path
        $new=-not (Test-Path -LiteralPath $job.dest)
        if($new){
            $null=Invoke-Main (@('-Mode','Candidate','-Project',$Project,'-PatchManifest',$job.patch_path,'-CandidateProject',$job.dest,'-ApproveCandidate')+$common)
            Import-Candidate $job.dest $outDir
        }elseif(-not (Test-Path -LiteralPath $sealPath) -and -not (Test-Path -LiteralPath $globalSeal)){throw 'Existing unsealed clone; preserve and inspect before retrying'}
        $candidateArgs=@('-Suite','Custom','-CaseFile',$casePath,'-Project',$job.dest)+$common
        $candidatePlan=Invoke-Main (@('-Mode','Plan')+$candidateArgs)
        $candidate=Read-Json $candidatePlan
        $changed=Assert-OnlyApprovedChanges $baseline.fingerprint $candidate.fingerprint $patch
        if($new){
            $seal=[pscustomobject]@{guard=$candidate.guard;patch_sha256=$job.patch_sha256;changed_paths=$changed}
            Write-Json $sealPath $seal
            Write-Json $globalSeal $seal
        }else{
            $seal=Read-Json $(if(Test-Path -LiteralPath $sealPath){$sealPath}else{$globalSeal})
            if($seal.guard -ne $candidate.guard -or $seal.patch_sha256 -ne $job.patch_sha256){throw 'Candidate changed after sealing'}
            if(Test-Path -LiteralPath $globalSeal){
                $g=Read-Json $globalSeal
                if($g.guard -ne $seal.guard -or $g.patch_sha256 -ne $seal.patch_sha256){throw 'Clone seal mismatch'}
            }else{Write-Json $globalSeal $seal}
            if(-not (Test-Path -LiteralPath $sealPath)){Write-Json $sealPath $seal}
        }
        $cachedTotal += [int]$candidate.completed
        if($candidate.completed -eq $job.case_keys.Count -and $candidate.errors -eq 0 -and $candidate.pending -eq 0){
            Finish-Candidate $job $candidate $candidatePlan
        }else{
            $ready.Add([pscustomobject]@{job=$job;candidate=$candidate;arguments=$candidateArgs;outDir=$outDir})
        }
    }catch{Save-CandidateError $job $_.Exception.Message}
}
$slotDir=Join-Path $batchDir 'engine-slots'
[IO.Directory]::CreateDirectory($slotDir)|Out-Null
$oldSlotDir=$env:LEGION_SHARED_SLOT_DIR;$oldWorkerLimit=$env:LEGION_SHARED_WORKERS
$env:LEGION_SHARED_SLOT_DIR=$slotDir;$env:LEGION_SHARED_WORKERS=[string]$Workers
$coordinators=[Math]::Min($plan.Count,[Math]::Max(1,$Workers))
# Initial 512 MiB estimate is used only until the first measured engine sample.
$os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
$initialFreeMiB=[double]$os.FreePhysicalMemory/1024
$slotLimit=[int][Math]::Max(1,[Math]::Min($Workers,[Math]::Floor(($initialFreeMiB-768)/512)))
if($initialFreeMiB -lt 1024){throw 'Insufficient free physical memory to start candidate engines'}
$limitPath=Join-Path $slotDir 'limit.txt'
Write-Json $limitPath $slotLimit
$lastSample=[DateTime]::MinValue;$measuredPeakMiB=0.0;$newDone=0
$startedAt=[DateTime]::UtcNow
function Sample-Resources {
    $all=@(Get-CimInstance Win32_Process -ErrorAction Stop)
    $byId=@{};foreach($p in $all){$byId[[int]$p.ProcessId]=$p}
    $roots=@{};foreach($a in $active){$roots[[int]$a.proc.Id]=$true}
    $owned=@(foreach($p in $all){
        if($p.Name -notmatch '^Godot'){continue}
        $q=$p;$walk=0
        while($null -ne $q -and $walk -lt 32){
            if($roots.ContainsKey([int]$q.ProcessId)){$p;break}
            $walk++;$q=$byId[[int]$q.ParentProcessId]
        }
    })
    $engineRows=@(foreach($p in $owned){
        if(@($owned|Where-Object{$_.ParentProcessId -eq $p.ProcessId}).Count){continue}
        $proc=Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue
        if($null -ne $proc){
            try{[pscustomobject]@{pid=$proc.Id;cpu_seconds=$proc.TotalProcessorTime.TotalSeconds;working_set_bytes=$proc.WorkingSet64;private_bytes=$proc.PrivateMemorySize64}}catch{}
        }
    })
    $memory=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $cpu=Get-CimInstance Win32_Processor -ErrorAction Stop
    $paging=Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -ErrorAction SilentlyContinue
    $disk=Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'" -ErrorAction SilentlyContinue
    $busy=$null;$dispatch=$null
    try{
        $dispatch=[IO.File]::Open((Join-Path $slotDir 'dispatch.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        $busy=0
        for($i=0;$i -lt $Workers;$i++){
            try{$h=[IO.File]::Open((Join-Path $slotDir ("slot-$i.lock")),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$h.Dispose()}catch [IO.IOException]{$busy++}
        }
    }catch [IO.IOException]{}finally{if($null -ne $dispatch){$dispatch.Dispose()}}
    [pscustomobject]@{engines=$engineRows;active_slots=$busy;free_mib=[double]$memory.FreePhysicalMemory/1024;total_mib=[double]$memory.TotalVisibleMemorySize/1024;cpu_percent=($cpu|Measure-Object LoadPercentage -Average).Average;pages_in_per_sec=if($paging){$paging.PagesInputPersec}else{$null};disk_bytes_per_sec=if($disk){$disk.DiskBytesPersec}else{$null};disk_queue=if($disk){$disk.AvgDiskQueueLength}else{$null}}
}
Write-Host "LEGION_CANDIDATE_POOL coordinators=$coordinators total_engine_slots=$Workers pending_candidates=$($ready.Count) initial_slot_limit=$slotLimit cached=$cachedTotal"
try{
    while($ready.Count -or $active.Count){
        while($ready.Count -and $active.Count -lt $coordinators){
            $busy=@($active|ForEach-Object{$_.work.candidate.guard})
            $work=$null
            foreach($q in $ready){if($q.candidate.guard -notin $busy){$work=$q;break}}
            if($null -eq $work){break}
            $ready.Remove($work)|Out-Null
            try{
                $argsList=@('-NoProfile','-File',$Main,'-Mode','Run','-Workers',[string]$Workers,'-RetryErrors')+@($work.arguments)
                $stdout=Join-Path $work.outDir ('parallel-'+[guid]::NewGuid().ToString('N')+'.stdout.log')
                $stderr=$stdout.Replace('.stdout.log','.stderr.log')
                $proc=Start-Process -FilePath $PSExe -ArgumentList (($argsList|ForEach-Object{Quote-Arg $_})-join ' ') -WorkingDirectory $Project -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru -NoNewWindow
                $handle=$proc.Handle
                $active.Add([pscustomobject]@{work=$work;proc=$proc;handle=$handle;stdout=$stdout;stderr=$stderr;line_count=0;file_size=-1})
                Write-Host "LEGION_CANDIDATE_STARTED $($work.job.name) pid=$($proc.Id)"
            }catch{Save-CandidateError $work.job $_.Exception.Message}
        }
        foreach($a in @($active.ToArray())){
            $a.proc.Refresh()
            # Read complete lines only; an in-flight final line is delivered at exit.
            try{
                $size=(Get-Item -LiteralPath $a.stdout -ErrorAction Stop).Length
                if($size -ne $a.file_size -or $a.proc.HasExited){
                    $lines=@(Get-Content -LiteralPath $a.stdout -Encoding UTF8 -ErrorAction Stop)
                    $limit=if($a.proc.HasExited){$lines.Count}else{[Math]::Max(0,$lines.Count-1)}
                    for($i=$a.line_count;$i -lt $limit;$i++){
                        Write-Host "[$($a.work.job.name)] $($lines[$i])"
                        if($lines[$i] -match '^COMPLETE '){$newDone++}
                    }
                    $a.line_count=$limit;$a.file_size=$size
                }
            }catch{Write-Verbose "Live tail unavailable: $($_.Exception.Message)"}
            if(-not $a.proc.HasExited){continue}
            $active.Remove($a)|Out-Null
            try{
                $a.proc.WaitForExit()
                $lines=@(Get-Content -LiteralPath $a.stdout -Encoding UTF8)
                for($i=$a.line_count;$i -lt $lines.Count;$i++){Write-Host "[$($a.work.job.name)] $($lines[$i])";if($lines[$i] -match '^COMPLETE '){$newDone++}}
                if($a.proc.ExitCode -ne 0){throw "Lab process exit $($a.proc.ExitCode); see $($a.stderr)"}
                $report=@($lines|Where-Object{$_ -like 'REPORT_PATH=*'}|Select-Object -Last 1)
                if($report.Count -ne 1){throw 'Missing candidate report marker'}
                Finish-Candidate $a.work.job $a.work.candidate (([string]$report[0]).Substring(12))
            }catch{Save-CandidateError $a.work.job $_.Exception.Message}
            finally{$a.proc.Dispose()}
        }
        if(([DateTime]::UtcNow-$lastSample).TotalSeconds -ge 15){
            $lastSample=[DateTime]::UtcNow
            try{
                $sample=Sample-Resources
                if($sample.engines.Count){$measuredPeakMiB=[Math]::Max($measuredPeakMiB,[double](($sample.engines|Measure-Object private_bytes -Maximum).Maximum)/1MB)}
                $newLimit=$slotLimit
                $estimate=if($measuredPeakMiB -gt 0){[Math]::Max(128,$measuredPeakMiB*1.25)}else{512}
                if($sample.free_mib -lt 768 -or ($null -ne $sample.pages_in_per_sec -and $sample.pages_in_per_sec -gt 1000 -and $sample.free_mib -lt 1536)){
                    $newLimit=[Math]::Max(1,$slotLimit-1)
                }elseif($sample.free_mib -gt (768+$estimate) -and $sample.cpu_percent -lt 95 -and $null -ne $sample.active_slots -and $sample.active_slots -ge $slotLimit-1 -and $measuredPeakMiB -gt 0){
                    $newLimit=[Math]::Min($Workers,$slotLimit+1)
                }
                if($newLimit -ne $slotLimit){
                    $dispatch=$null
                    try{
                        $dispatch=[IO.File]::Open((Join-Path $slotDir 'dispatch.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
                        Write-Json $limitPath ([int]$newLimit);$slotLimit=[int]$newLimit
                    }catch [IO.IOException]{}finally{if($null -ne $dispatch){$dispatch.Dispose()}}
                }
                $minutes=[Math]::Max(0.001,([DateTime]::UtcNow-$startedAt).TotalMinutes)
                $telemetry=[ordered]@{utc=$lastSample.ToString('o');worker_ceiling=$Workers;slot_limit=$slotLimit;active_slots=$sample.active_slots;idle_slots=if($null -ne $sample.active_slots){[Math]::Max(0,$slotLimit-$sample.active_slots)}else{$null};actual_engines=$sample.engines.Count;engine_processes=$sample.engines;coordinators=$active.Count;ready_candidates=$ready.Count;cpu_percent=$sample.cpu_percent;free_mib=$sample.free_mib;total_mib=$sample.total_mib;measured_peak_private_mib=$measuredPeakMiB;pages_in_per_sec=$sample.pages_in_per_sec;disk_bytes_per_sec=$sample.disk_bytes_per_sec;disk_queue=$sample.disk_queue;cached=$cachedTotal;new_completed=$newDone;cases_per_minute=$newDone/$minutes;planned=($plan|ForEach-Object{$_.cases.Count}|Measure-Object -Sum).Sum}
                Write-Json (Join-Path $batchDir 'live-telemetry.json') $telemetry
                Write-Host ('LEGION_BATCH_HEARTBEAT '+(ConvertTo-Json -InputObject $telemetry -Depth 10 -Compress))
            }catch{Write-Warning "Resource sample failed: $($_.Exception.Message)"}
        }
        if($ready.Count -or $active.Count){Start-Sleep -Milliseconds 200}
    }
}finally{
    foreach($a in @($active.ToArray())){
        try{if(-not $a.proc.HasExited){& "$env:SystemRoot\System32\taskkill.exe" /PID $a.proc.Id /T /F | Out-Null;$a.proc.WaitForExit()}}finally{$a.proc.Dispose()}
    }
    $env:LEGION_SHARED_SLOT_DIR=$oldSlotDir;$env:LEGION_SHARED_WORKERS=$oldWorkerLimit
}
if($results.Count -ne $plan.Count){throw 'Candidate pool result count mismatch'}
# Write all results in manifest order, independent of finish order.
$byName=@{};foreach($r in $results){$byName[[string]$r.name]=$r}
$orderedResults=New-Object 'Collections.Generic.List[object]'
foreach($j in $plan){$orderedResults.Add($byName[[string]$j.name])}
$results=$orderedResults
Write-Json $resultsPath ($results.ToArray())
# Only rank candidates with identical paired-case scopes; never compare unlike stages.
$ranking=@(foreach($g in ($results|Where-Object{$_.status -eq 'COMPLETED'}|Group-Object scope)){
    [pscustomobject]@{scope=$g.Name;candidates=@($g.Group|Sort-Object @{Expression='win_regressions';Ascending=$true},@{Expression='entry_regressions';Ascending=$true},@{Expression='wins';Descending=$true},@{Expression='full_entry';Descending=$true},@{Expression='mean_delta_progress';Descending=$true})}
})
Write-Json (Join-Path $batchDir 'ranking.json') $ranking
Write-Host "EXPERIMENT_RESULTS=$batchDir"
if(@($results|Where-Object{$_.status -eq 'ERROR'}).Count){exit 2}
