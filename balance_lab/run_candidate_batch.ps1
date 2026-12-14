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
# Candidate projects are executed sequentially; workers are parallel within each
# candidate. This caps total Godot processes and avoids simultaneous imports.
foreach($job in $plan){
    $outDir=Join-Path $batchDir $job.name
    $casePath=Join-Path $outDir 'cases.json';Write-Json $casePath $job.cases
    $sealPath=Join-Path $outDir 'candidate-seal.json'
    try{
        if((Get-FileHash -LiteralPath $job.patch_path -Algorithm SHA256).Hash -ne $job.patch_sha256){throw 'Patch changed after planning'}
        $patch=Read-Json $job.patch_path
        $new=-not (Test-Path -LiteralPath $job.dest)
        if($new){
            $null=Invoke-Main (@('-Mode','Candidate','-Project',$Project,'-PatchManifest',$job.patch_path,'-CandidateProject',$job.dest,'-ApproveCandidate')+$common)
            Import-Candidate $job.dest $outDir
        }elseif(-not (Test-Path -LiteralPath $sealPath)){throw 'Existing unsealed clone; preserve and inspect before retrying'}
        $candidateArgs=@('-Suite','Custom','-CaseFile',$casePath,'-Project',$job.dest)+$common
        $candidatePlan=Invoke-Main (@('-Mode','Plan')+$candidateArgs)
        $candidate=Read-Json $candidatePlan
        $changed=Assert-OnlyApprovedChanges $baseline.fingerprint $candidate.fingerprint $patch
        if($new){
            Write-Json $sealPath ([pscustomobject]@{guard=$candidate.guard;patch_sha256=$job.patch_sha256;changed_paths=$changed})
        }else{
            $seal=Read-Json $sealPath
            if($seal.guard -ne $candidate.guard -or $seal.patch_sha256 -ne $job.patch_sha256){throw 'Candidate changed after sealing'}
        }
        $resultPath=Invoke-Main (@('-Mode','Run','-Workers',[string]$Workers)+$candidateArgs)
        $report=Read-Json $resultPath
        if($report.guard -ne $candidate.guard -or $report.completed -ne $job.case_keys.Count){throw 'Incomplete or mismatched candidate report'}
        $pairs=@(foreach($r in $report.rows){
            if($r.case_key -notin $job.case_keys -or -not $baselineMap.ContainsKey([string]$r.case_key)){throw 'Unexpected paired case'}
            $b=$baselineMap[[string]$r.case_key]
            [pscustomobject]@{case_key=$r.case_key;stage=$r.stage;seed=$r.seed;before_win=$b.won;after_win=$r.won;before_full_entry=$b.full_entry;after_full_entry=$r.full_entry;delta_seconds=$r.seconds-$b.seconds;delta_progress=$r.progress-$b.progress;delta_entered=$r.entered-$b.entered;delta_hp=$r.hp_end_ratio-$b.hp_end_ratio;after_hp_min=$r.hp_min_ratio}
        })
        Write-Json (Join-Path $outDir 'paired.json') $pairs
        $result=[pscustomobject]@{name=$job.name;status='COMPLETED';scope=($job.case_keys|Sort-Object)-join ',';signature=$report.signature;report=$resultPath;paired=$pairs.Count;wins=@($pairs|Where-Object{$_.after_win}).Count;full_entry=@($pairs|Where-Object{$_.after_full_entry}).Count;win_regressions=@($pairs|Where-Object{$_.before_win -and -not $_.after_win}).Count;entry_regressions=@($pairs|Where-Object{$_.before_full_entry -and -not $_.after_full_entry}).Count;mean_delta_progress=($pairs|Measure-Object delta_progress -Average).Average;promotion='NOT_APPROVED'}
        $results.Add($result)
    }catch{
        $results.Add([pscustomobject]@{name=$job.name;status='ERROR';reason=$_.Exception.Message;promotion='NOT_APPROVED'})
        Write-Warning "$($job.name): $($_.Exception.Message)"
    }
    Write-Json (Join-Path $batchDir 'results.json') ($results.ToArray())
}
# Only rank candidates with identical paired-case scopes; never compare unlike stages.
$ranking=@(foreach($g in ($results|Where-Object{$_.status -eq 'COMPLETED'}|Group-Object scope)){
    [pscustomobject]@{scope=$g.Name;candidates=@($g.Group|Sort-Object @{Expression='win_regressions';Ascending=$true},@{Expression='entry_regressions';Ascending=$true},@{Expression='wins';Descending=$true},@{Expression='full_entry';Descending=$true},@{Expression='mean_delta_progress';Descending=$true})}
})
Write-Json (Join-Path $batchDir 'ranking.json') $ranking
Write-Host "EXPERIMENT_RESULTS=$batchDir"
if(@($results|Where-Object{$_.status -eq 'ERROR'}).Count){exit 2}
