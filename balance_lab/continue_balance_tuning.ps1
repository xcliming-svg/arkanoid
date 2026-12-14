#Requires -Version 5.1
[CmdletBinding()]
param([ValidateRange(0,16)][int]$Workers=0,[string]$Godot='',[ValidateRange(0,1000)][int]$Rounds=0,[switch]$ValidateOnly)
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
$Initial=Join-Path $Lab 'tuning-v2.1-initial'
$Work=Join-Path $Lab 'tuning-v2.1-continuation'
# Workers is a ceiling; candidate batch controls the live physical slot cap.
if($Workers -eq 0){$Workers=[int][Math]::Min(16,[Environment]::ProcessorCount)}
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
    if(Test-Path -LiteralPath $manifest){
        $existing=Read-Json $manifest
        if($existing.schema -ne 1 -or $existing.baseline_signature -ne $Signature -or $existing.baseline_guard -ne $Guard -or $existing.baseline_report -ne $Base){throw 'Existing manifest identity differs'}
        if(@($existing.candidates).Count -ne $Items.Count){throw 'Existing manifest candidate count differs'}
        for($i=0;$i -lt $Items.Count;$i++){
            if($existing.candidates[$i].name -ne $Items[$i].name -or $existing.candidates[$i].patch_file -ne $Items[$i].patch_file -or (@($existing.candidates[$i].case_keys)-join ',') -cne (@($Items[$i].case_keys)-join ',')){throw 'Existing manifest scope differs'}
        }
    }else{Write-Json $manifest ([ordered]@{schema=1;baseline_report=$Base;baseline_signature=$Signature;baseline_guard=$Guard;candidates=@($Items)})}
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

# Independent continuation. Never modify the original project during exploration.
function Change($Table,$Id,$Field,$Before,$After){
    [pscustomobject]@{table=$Table;id=$Id;field=$Field;before=$Before;after=$After}
}
function Merge-Changes($A,$B){
    $map=[ordered]@{}
    foreach($c in (@($A)+@($B))){if($null -eq $c){continue};$k="$($c.table)/$($c.id)/$($c.field)";$map[$k]=$c}
    @($map.Values|Sort-Object table,id,field)
}
function Patch-Key($Changes){
    (@($Changes|Sort-Object table,id,field|ForEach-Object{"$($_.table)/$($_.id)/$($_.field)=$($_.after)"}) -join ';')
}
function Assert-Safe($Changes){
    foreach($c in $Changes){
        $a=[double]$c.after;$b=[double]$c.before
        if([double]::IsNaN($a) -or [double]::IsInfinity($a)){throw 'Nonfinite parameter'}
        switch($c.table){
            'skills'{
                if($c.id -in @('coin','heart','coinfountain','wideShield','wallUnlock','wall','frontstop','blockade')){throw 'Protected economy or rule-related variable'}
                if($c.id -eq 'def' -and $a -gt 0.12){throw 'Defense growth bound'}
                if($c.id -eq 'count' -and ($a -ne [Math]::Floor($a) -or $a -gt 3)){throw 'Count bound'}
                if($c.id -eq 'rate' -and $c.field -eq 'base' -and $a -lt 0.4){throw 'Cadence bound'}
                if($c.field -eq 'cd' -and $a -lt 3){throw 'Cooldown bound'}
                if($c.field -match 'slow_' -and ($a -lt 0 -or $a -gt 0.8)){throw 'Slow bound'}
                if($b -gt 0 -and ($a -le 0 -or $a -gt $b*4)){throw 'Skill experimental bound'}
            }
            'stages'{if($c.field -notin @('hp_scale','damage_scale') -or $a -lt $b*0.55 -or $a -gt $b*1.25){throw 'Stage experimental bound'}}
            'enemies'{if($c.field -notin @('hp','damage','speed','period') -or $a -lt $b*0.6 -or $a -gt $b*1.75){throw 'Enemy experimental bound'}}
            default{throw 'Unknown variable class'}
        }
    }
}
function Score($R){
    $rows=@($R.rows)
    $s16=@($rows|Where-Object{$_.stage -eq 16})
    $s16entry=if($s16.Count){($s16|Measure-Object planned_entry_rate -Average).Average}else{0}
    $s16win=@($s16|Where-Object{$_.won -and $_.full_entry}).Count
    [pscustomobject]@{wins=@($rows|Where-Object{$_.won}).Count;s16_pass=$s16win;s16_entry=$s16entry;progress=($rows|Measure-Object progress -Average).Average;entry=($rows|Measure-Object planned_entry_rate -Average).Average}
}
function Candidate-Row($R){
    $report=Read-Json $R.report
    Assert-Report $report 6
    $score=Score $report
    [pscustomobject]@{name=$R.name;dest=$R.dest;patch=$R.patch;report=$R.report;wins=$score.wins;s16_pass=$score.s16_pass;s16_entry=$score.s16_entry;progress=$score.progress;entry=$score.entry}
}
function Order-Candidates($Rows){
    @($Rows|Sort-Object @{Expression='wins';Descending=$true},@{Expression='s16_pass';Descending=$true},@{Expression='s16_entry';Descending=$true},@{Expression='progress';Descending=$true},@{Expression='entry';Descending=$true},name)
}
function Add-Arm($Name,$Changes,$Reason,$List,$Seen,$Keys){
    $changes=@($Changes)
    Assert-Safe $changes
    $key=Patch-Key $changes
    if($Seen.ContainsKey($key)){return}
    $Seen[$key]=$true
    $path=Make-Patch $Name $changes $Reason
    $List.Add([ordered]@{name=$Name;patch_file=$path;case_keys=$Keys})
}
function Screen-Pass($Report){
    Assert-Report $Report 20
    return (@($Report.rows|Where-Object{-not $_.won -or ($_.stage -eq 16 -and -not $_.full_entry)}).Count -eq 0)
}
function Representative-Evidence($Report){
    Assert-Report $Report 120
    $canonical=@($Report.rows|Where-Object{$_.group -eq 'baseline' -or ($_.group -eq 'policy' -and $_.policy -in @('P0','P1'))})
    if(-not $canonical.Count){throw 'Missing canonical representative rows'}
    $lower=@($Report.rows|Where-Object{$_.group -eq 'growth' -and $_.tier -lt (@(0,0,1,1,2,2,2,3,3,4,4,4,5,5,6,7))[$_.stage-1]})
    $poor=@($Report.rows|Where-Object{$_.group -eq 'policy' -and $_.policy -in @('P2','P3')})
    [pscustomobject]@{canonical=$canonical.Count;canonical_fail=@($canonical|Where-Object{-not $_.won -or ($_.stage -eq 16 -and -not $_.full_entry)}).Count;lower=$lower.Count;lower_losses=@($lower|Where-Object{-not $_.won}).Count;poor=$poor.Count;poor_losses=@($poor|Where-Object{-not $_.won}).Count}
}

function Verify-And-Promote($Top,$Hold){
    $node=(Get-Command node -CommandType Application -ErrorAction Stop).Source
    $audit=Join-Path $PSScriptRoot 'reconcile_balance_spec.mjs'
    Status 'numeric-source-audit' 'RUNNING' $Top.name
    & $node $audit $Project $Top.dest $Top.patch
    if($LASTEXITCODE -ne 0){throw 'Independent balance amendment reconciliation failed'}
    & $node (Join-Path $Top.dest 'tools/verify_legion_design.mjs')
    if($LASTEXITCODE -ne 0){throw 'Independent design-source oracle failed; no product promotion'}
    $stagePlan=Read-Json (Invoke-Lab @('-Mode','Plan','-Suite','Screen','-Project',$Top.dest))
    $sourcePlan=Read-Json (Invoke-Lab @('-Mode','Plan','-Suite','Representative','-Project',$Project))
    if($sourcePlan.guard -ne $Guard -or $sourcePlan.signature -ne $Signature){throw 'Original project changed; refusing promotion'}
    $amendment='docs/ARKANOID_LEGION_BALANCE_AMENDMENT_V2_1.json'
    $files=@('assets/ui/data/skill_definitions.gd','data/legion/stages.json','data/legion/enemies.json','docs/ARKANOID_STAGE_LEGION_DESIGN_V2_1.md','docs/SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md',$amendment)
    $journal=Join-Path $Work 'promotion-transaction.json'
    if(Test-Path -LiteralPath $journal){
        $prior=Read-Json $journal
        if($prior.status -in @('PREPARED','APPLYING','VERIFYING','ROLLBACK_FAILED')){throw 'Unresolved prior promotion journal; manual recovery required'}
    }
    $backup=Join-Path $Work ('promotion-backup-'+[guid]::NewGuid().ToString('N'))
    $changes=New-Object 'Collections.Generic.List[object]'
    foreach($f in $files){
        $src=Join-Path $Top.dest $f;$dst=Join-Path $Project $f
        if(-not (Test-Path -LiteralPath $src -PathType Leaf)){throw "Missing candidate file $f"}
        $oldHash=$null;$existed=Test-Path -LiteralPath $dst -PathType Leaf
        if($existed){$oldHash=(Get-FileHash -LiteralPath $dst).Hash}
        elseif($f -ne $amendment){throw "Missing original file $f"}
        if($f -eq $amendment -and $existed){throw 'Existing balance amendment; preserve it and stop'}
        $newHash=(Get-FileHash -LiteralPath $src).Hash
        if($oldHash -eq $newHash){continue}
        $saved=Join-Path $backup $f
        if($existed){[IO.Directory]::CreateDirectory((Split-Path -Parent $saved))|Out-Null;Copy-Item -LiteralPath $dst -Destination $saved}
        $changes.Add([pscustomobject]@{file=$f;existed=$existed;old_hash=$oldHash;new_hash=$newHash;backup=$saved;source=$src})
    }
    $tx=[ordered]@{status='PREPARED';candidate=$Top.name;candidate_guard=$stagePlan.guard;candidate_signature=$stagePlan.signature;files=$changes.ToArray()}
    Write-Json $journal $tx
    $applied=New-Object 'Collections.Generic.List[object]'
    try{
        $tx.status='APPLYING';Write-Json $journal $tx
        foreach($c in $changes){
            $dst=Join-Path $Project $c.file
            if($c.existed -and (Get-FileHash -LiteralPath $dst).Hash -ne $c.old_hash){throw "Concurrent source edit: $($c.file)"}
            if(-not $c.existed -and (Test-Path -LiteralPath $dst)){throw "Concurrent file creation: $($c.file)"}
            $applied.Add($c)
            Copy-Item -LiteralPath $c.source -Destination $dst -Force
            if((Get-FileHash -LiteralPath $dst).Hash -ne $c.new_hash){throw "Promotion hash mismatch: $($c.file)"}
        }
        $promoted=Read-Json (Invoke-Lab @('-Mode','Plan','-Suite','Screen','-Project',$Project))
        if($promoted.guard -ne $stagePlan.guard -or $promoted.signature -ne $stagePlan.signature){throw 'Product and audited candidate identity differ'}
        $tx.status='VERIFYING';Write-Json $journal $tx
        Write-Json (Join-Path $Work 'status.json') ([ordered]@{phase='official-738';status='RUNNING';reason=$Top.name;utc=[DateTime]::UtcNow.ToString('o');product_applied='PROVISIONAL';official_738='RUNNING';manual_play='NOT_RUN';economy='NOT_RUN'})
        & $PSExe -NoProfile -File (Join-Path $PSScriptRoot 'verify_legion_parallel.ps1') -Godot $Godot -Full -Export -Resume -Acceptance -ParallelWorkers (Get-ValidationWorkers) | ForEach-Object{Write-Host $_}
        $verifyExit=$LASTEXITCODE
        $summary=Read-Json (Join-Path $Project 'build/legion/summary.json')
        $campaignPath=Join-Path $Project 'build/legion/campaign-results.json'
        $expected=@('verify','design-source','foundation','battlefield','v5-model','legion-quick','legion-lifecycle','checkpoint-parity','checkpoint-staged-parity','native-v5','native-foundation','web-export','pack-isolation','web-qa')
        $missing=@($expected|Where-Object{$_ -notin $summary.completed})
        $deferred=@($summary.not_run_or_incomplete|Where-Object{$_ -ne 'manual balance/element-only and extra-upgrade acceptance require separate actual QA'})
        Write-Json (Join-Path $Work 'official-summary.json') $summary
        if($verifyExit -notin @(0,2) -or @($summary.failed).Count -or $missing.Count -or $deferred.Count -or -not (Test-Path -LiteralPath $campaignPath)){throw "Official verification failed: exit=$verifyExit missing=$($missing.Count) deferred=$($deferred.Count)"}
        $campaign=@(Read-Json $campaignPath)
        $tiers=@(0,0,1,1,2,2,2,3,3,4,4,4,5,5,6,7)
        $recommended=@($campaign|Where-Object{$_.policy -in @('P0','P1') -and $_.tier -eq $tiers[$_.stage-1]})
        $poor=@($campaign|Where-Object{$_.policy -in @('P2','P3')})
        $lower=@($campaign|Where-Object{$_.policy -eq 'P0' -and $_.tier -lt $tiers[$_.stage-1]})
        $bad=@($recommended|Where-Object{-not $_.won -or ($_.stage -eq 16 -and ($_.not_entered -or $_.enhanced_not_entered -or $_.expired -or $_.enhanced_expired -or $_.not_due))})
        if($campaign.Count -ne 738 -or $recommended.Count -ne 640 -or $bad.Count -or -not @($poor|Where-Object{-not $_.won}).Count -or -not @($lower|Where-Object{-not $_.won}).Count){throw 'Official balance, entry or differentiation gate failed'}
        foreach($c in $changes){if((Get-FileHash -LiteralPath (Join-Path $Project $c.file)).Hash -ne $c.new_hash){throw 'Product changed during official verification'}}
        Write-Json (Join-Path $Work 'official-campaign-results.json') $campaign
        $tx.status='COMMITTED';Write-Json $journal $tx
        Write-Json (Join-Path $Work 'status.json') ([ordered]@{phase='official-738';status='PASS';reason=$Top.name;utc=[DateTime]::UtcNow.ToString('o');product_applied=$true;official_738='PASS';official_cases=738;recommended_wins=640;manual_play='NOT_RUN';economy='NOT_RUN';performance='NOT_RUN';commit='NOT_RUN';push='NOT_RUN'})
        return $true
    }catch{
        $reason=$_.Exception.Message
        try{
            foreach($c in $applied){
                $dst=Join-Path $Project $c.file
                if(-not (Test-Path -LiteralPath $dst -PathType Leaf)){throw "Missing provisional file; manual recovery required: $dst"}
                if((Get-FileHash -LiteralPath $dst).Hash -ne $c.new_hash){throw "Concurrent change; refusing overwrite: $dst"}
                if($c.existed){Copy-Item -LiteralPath $c.backup -Destination $dst -Force;if((Get-FileHash -LiteralPath $dst).Hash -ne $c.old_hash){throw 'Rollback hash mismatch'}}
                else{[IO.File]::Delete($dst)}
            }
            $tx.status='ROLLED_BACK';$tx.reason=$reason;Write-Json $journal $tx
        }catch{$tx.status='ROLLBACK_FAILED';$tx.reason=$_.Exception.Message;Write-Json $journal $tx;throw}
        Status 'official-738' 'FAIL' $reason
        return $false
    }
}

function Get-ValidationWorkers {
    $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $available=[double]$os.FreePhysicalMemory/1024
    $peak=0.0
    foreach($dir in @(Get-ChildItem -LiteralPath (Join-Path $Lab 'experiments') -Directory)){
        $path=Join-Path $dir.FullName 'live-telemetry.json'
        if(Test-Path -LiteralPath $path){try{$t=Read-Json $path;$peak=[Math]::Max($peak,[double]$t.measured_peak_private_mib)}catch{}}
    }
    $budget=if($peak -gt 0){[Math]::Max(128,$peak*1.25)}else{512}
    if($available -lt 1024){throw 'Insufficient available memory for validation'}
    $safe=[int][Math]::Max(1,[Math]::Min($Workers,[Math]::Floor(($available-768)/$budget)))
    Write-Host "LEGION_VALIDATION_WORKERS ceiling=$Workers safe=$safe available_mib=$available measured_peak_mib=$peak"
    return $safe
}
function Assert-Parent($Row,$CasePath){
    $prior=Read-Json $Row.report
    Assert-Report $prior 6
    $patch=Read-Json $Row.patch
    if($patch.baseline_signature -ne $Signature -or $patch.baseline_guard -ne $Guard){throw 'Parent patch baseline identity differs'}
    $hash=(Get-FileHash -LiteralPath $Row.patch -Algorithm SHA256).Hash
    $paths=New-Object 'Collections.Generic.List[string]'
    $paths.Add((Join-Path $Row.dest 'build/legion/candidate-seal.json'))
    foreach($d in @(Get-ChildItem -LiteralPath (Join-Path $Lab 'experiments') -Directory)){
        $paths.Add((Join-Path $d.FullName ($Row.name+'/candidate-seal.json')))
    }
    $matched=$false
    foreach($p in $paths){if(Test-Path -LiteralPath $p){$seal=Read-Json $p;if($seal.guard -eq $prior.guard -and $seal.patch_sha256 -eq $hash){$matched=$true;break}}}
    if(-not $matched){throw "No matching patch/guard seal for $($Row.name)"}
    $fresh=Read-Json (Invoke-Lab @('-Mode','Plan','-Suite','Custom','-CaseFile',$CasePath,'-Project',$Row.dest))
    Assert-Report $fresh 6
    if($fresh.guard -ne $prior.guard -or $fresh.signature -ne $prior.signature -or $fresh.engine -ne $prior.engine){throw 'Parent source differs from verified result'}
    foreach($r in $fresh.rows){
        $old=@($prior.rows|Where-Object{$_.case_key -eq $r.case_key})
        if($old.Count -ne 1 -or $old[0].raw_log -ne $r.raw_log -or $old[0].won -ne $r.won -or $old[0].seconds -ne $r.seconds -or $old[0].entered -ne $r.entered -or $old[0].full_entry -ne $r.full_entry){throw 'Parent cached result differs'}
    }
    Write-Host "LEGION_PARENT_VERIFIED name=$($Row.name) cached_cases=6 guard=$($fresh.guard) patch_sha256=$hash"
}
function Focus-Row($Row){
    $report=Read-Json $Row.report;Assert-Report $report 2
    $a=@($report.rows|Where-Object{$_.stage -eq 13})
    $b=@($report.rows|Where-Object{$_.stage -eq 16})
    if($a.Count -ne 1 -or $b.Count -ne 1){throw 'Focus scope mismatch'}
    [pscustomobject]@{name=$Row.name;dest=$Row.dest;patch=$Row.patch;report=$Row.report;s13_win=$a[0].won;s13_progress=$a[0].progress;s13_hp=$a[0].hp_end_ratio;s16_win=$b[0].won;s16_full=$b[0].full_entry;s16_entry=$b[0].planned_entry_rate;s16_hp=$b[0].hp_end_ratio}
}
function Target-Arms($Round,$Parent,$Prefix,$Arms,$Seen,$Keys,[switch]$Alternative){
    $old=@((Read-Json $Parent.patch).changes)
    # Species 41 accounted for 305.2504/353.4664 direct castle HP damage at ST13.
    # ST16 species 29/35/47 occupied the queue; ID48 was the largest castle damage source.
    # Keep all original schedule, admission, geometry, IDs and test identities.
    $pressure=@((Change enemies 41 damage 3 1.8),(Change enemies 41 period 3.5 5.25))
    $clear41=@((Change enemies 41 hp 45 27),(Change enemies 41 speed 19 30.4))
    $crowd=@((Change enemies 35 hp 28 16.8),(Change enemies 35 speed 35 52.5),(Change enemies 47 hp 28 16.8),(Change enemies 47 speed 19 30.4),(Change enemies 47 period 5.25 7.35))
    $spider=@((Change enemies 48 hp 68 40.8),(Change enemies 48 period 2.8 3.92),(Change enemies 48 damage 3 2.4))
    $bat=@((Change enemies 29 speed 46 64.4),(Change enemies 29 period 2.8 3.92))
    $defense=@((Change skills def growth 0.06 0.08),(Change skills repair growth 1.2 2.4),(Change skills shield cd 12 9))
    $aoe=@((Change skills bomb base 40 50),(Change skills bomb growth 6 8),(Change skills field base 44 55),(Change skills field growth 6 8),(Change skills chainbomb effect.radius 28 42),(Change skills split effect.damage_scale 0.64 1.1))
    $stage=@((Change stages 13 hp_scale 2.35 1.3),(Change stages 13 damage_scale 1.2 0.72))
    $combined=@(Merge-Changes (Merge-Changes $pressure $clear41) (Merge-Changes (Merge-Changes $crowd $spider) $aoe))
    $sets=[ordered]@{'41-pressure'=$pressure;'41-clear'=$clear41;'41-both'=@(Merge-Changes $pressure $clear41);'35-47-clear'=$crowd;'48-clear'=$spider;'29-motion'=$bat;'defense'=$defense;'area'=$aoe;'13-local'=$stage;'combined'=$combined}
    foreach($n in $sets.Keys){
        if($Alternative -and $n -notin @('41-both','35-47-clear','combined')){continue}
        Add-Arm "r$Round-$Prefix-$n" (Merge-Changes $old $sets[$n]) "Focused $n against measured ST13/ST16 bottlenecks; no schedule/rule edits" $Arms $Seen $Keys
    }
}
function Gate-Candidate($Top,$CasePath){
    if($Top.wins -ne 6 -or $Top.s16_pass -ne 1){return $false}
    $path=Join-Path $Work ('gate-'+$Top.name+'.json')
    $gate=if(Test-Path -LiteralPath $path){Read-Json $path}else{[pscustomobject]@{name=$Top.name;status='PENDING';reason='';seeds=@()}}
    if($gate.status -eq 'REJECTED'){return $false}
    Assert-Parent $Top $CasePath
    $workersForValidation=Get-ValidationWorkers
    Status 'screen' 'RUNNING' $Top.name
    $screen=Read-Json (Invoke-Lab @('-Mode','Run','-Suite','Screen','-Project',$Top.dest,'-Workers',[string]$workersForValidation,'-RetryErrors'))
    Write-Json (Join-Path $Work ($Top.name+'.screen.json')) $screen
    if(-not (Screen-Pass $screen)){$gate.status='REJECTED';$gate.reason='screen';Write-Json $path $gate;return $false}
    Status 'representative' 'RUNNING' $Top.name
    $rep=Read-Json (Invoke-Lab @('-Mode','Run','-Suite','Representative','-Project',$Top.dest,'-Workers',[string]$workersForValidation,'-RetryErrors'))
    $e=Representative-Evidence $rep
    Write-Json (Join-Path $Work ($Top.name+'.representative.json')) $rep
    Write-Json (Join-Path $Work ($Top.name+'.representative-gate.json')) $e
    if($e.canonical_fail -or -not $e.lower -or -not $e.poor -or -not $e.lower_losses -or -not $e.poor_losses){$gate.status='REJECTED';$gate.reason='representative';Write-Json $path $gate;return $false}
    if(-not @($gate.seeds).Count){
        $used=@(foreach($f in @(Get-ChildItem -LiteralPath $Work -File -Filter 'gate-*.json')){(Read-Json $f.FullName).seeds})
        $next=if($used.Count){[int](($used|Measure-Object -Maximum).Maximum)+1}else{521}
        $gate.seeds=@($next..($next+3));Write-Json $path $gate
    }
    Status 'holdout' 'RUNNING' $Top.name
    if(($gate.seeds -join ',') -eq '521,522,523,524'){
        $hold=Read-Json (Invoke-Lab @('-Mode','Run','-Suite','Holdout','-Project',$Top.dest,'-Workers',[string]$workersForValidation,'-AllowHoldout','-RetryErrors'))
    }else{
        $tiers=@(0,0,1,1,2,2,2,3,3,4,4,4,5,5,6,7)
        $holdCases=@(foreach($stage in 1..16){foreach($seed in $gate.seeds){foreach($policy in @('P0','P1')){[pscustomobject]@{stage=$stage;seed=$seed;policy=$policy;tier=$tiers[$stage-1];group='holdout'}}}})
        $holdPath=Join-Path $Work ('holdout-'+$Top.name+'.cases.json');Write-Json $holdPath $holdCases
        $hold=Read-Json (Invoke-Lab @('-Mode','Run','-Suite','Custom','-CaseFile',$holdPath,'-Project',$Top.dest,'-Workers',[string]$workersForValidation,'-AllowHoldout','-RetryErrors'))
    }
    Assert-Report $hold 128
    Write-Json (Join-Path $Work ($Top.name+'.holdout.json')) $hold
    if(@($hold.rows|Where-Object{-not $_.won -or ($_.stage -eq 16 -and -not $_.full_entry)}).Count){
        $gate.status='REJECTED';$gate.reason='holdout (seeds retired from independent reuse)';Write-Json $path $gate;return $false
    }
    Write-Json (Join-Path $Work 'qualified-candidate.json') ([ordered]@{name=$Top.name;patch=$Top.patch;dest=$Top.dest;guard=$hold.guard;signature=$hold.signature;screen=20;representative=120;holdout=128;holdout_seeds=$gate.seeds;product_applied=$false;official_738='NOT_RUN'})
    if(Verify-And-Promote $Top $hold){$gate.status='PASS';Write-Json $path $gate;return $true}
    $gate.status='REJECTED';$gate.reason='official verification failed and promotion rolled back';Write-Json $path $gate
    return $false
}

if(-not $ValidateOnly -and (Test-Path -LiteralPath (Join-Path $Lab 'tuning-v2.1-all/restart-request.json'))){throw 'Restart requested; continuation not started'}
if($ValidateOnly){
    $tokens=$null;$parseErrors=$null
    $null=[System.Management.Automation.Language.Parser]::ParseFile($PSCommandPath,[ref]$tokens,[ref]$parseErrors)
    if(@($parseErrors).Count){throw 'Continuation parser failed'}
    $a=Change skills attack base 10 20;$b=Change skills rate base 0.85 0.65
    $ab=@(Merge-Changes @($a) @($b))
    Assert-Safe $ab
    if($ab.Count -ne 2 -or (Patch-Key $ab) -ne (Patch-Key @($b,$a))){throw 'Merge identity self-test'}
    $replace=@(Merge-Changes @($a) @((Change skills attack base 10 25)))
    if($replace.Count -ne 1 -or $replace[0].after -ne 25){throw 'Replacement self-test'}
    Write-Host 'LEGION_TUNING_CONTINUATION_SELFTEST_OK';return
}
[IO.Directory]::CreateDirectory($Work)|Out-Null
$lock=[IO.File]::Open((Join-Path $Work 'orchestrator.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
$initialLock=$null
try{
    Status 'initial-lock' 'RUNNING' 'Waiting for original orchestrator to release exclusive lock; no overlapping experiments'
    $until=[DateTime]::UtcNow.AddSeconds(20)
    while($null -eq $initialLock){
        try{$initialLock=[IO.File]::Open((Join-Path $Initial 'orchestrator.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
        catch [IO.IOException]{
            if([DateTime]::UtcNow -ge $until){throw ('Initial orchestrator lock unavailable: '+$_.Exception.Message)}
            Start-Sleep -Milliseconds 500
        }
    }
    Write-Host 'LEGION_INITIAL_LOCK_ACQUIRED'
    $initialState=Read-Json (Join-Path $Initial 'status.json')
    if($initialState.status -eq 'RUNNING'){
        $originalScript=Join-Path $PSScriptRoot 'run_balance_tuning.ps1'
        $orphan=@(Get-CimInstance Win32_Process|Where-Object{$_.CommandLine -and $_.ProcessId -ne $PID -and $_.CommandLine -match [regex]::Escape($originalScript)})
        $existingHistory=@(Read-Json (Join-Path $Work 'round-history.json'))
        if($orphan.Count -or $existingHistory.Count -lt 4 -or $existingHistory[3].best.name -ne 'r4-mixed'){throw 'Initial RUNNING state not safely recoverable'}
        Write-Json (Join-Path $Work 'stale-initial-status-evidence.json') ([ordered]@{previous=$initialState;exclusive_initial_lock=$true;matching_processes=0;four_round_checkpoint=$true;utc=[DateTime]::UtcNow.ToString('o')})
        Write-Host 'LEGION_STALE_INITIAL_STATUS_BYPASSED original status preserved'
    }
    foreach($file in @('run_balance_lab.ps1','run_candidate_batch.ps1')){
        if((Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $file)).Hash -ne (Get-FileHash -LiteralPath (Join-Path $Lab $file)).Hash){throw 'Tracked/installed runner mismatch'}
    }
    $baseline=Read-Json $Base
    Assert-Report $baseline 120
    if($baseline.signature -ne $Signature -or $baseline.guard -ne $Guard){throw 'Original baseline identity changed'}
    $baseRows=@($baseline.rows|Where-Object{$_.group -eq 'baseline' -and $_.seed -eq 501})
    $keys=@($baseRows|ForEach-Object{$_.case_key})
    $focusKeys=@($baseRows|Where-Object{$_.stage -in @(13,16)}|ForEach-Object{$_.case_key})
    if($keys.Count -ne 6 -or $focusKeys.Count -ne 2){throw 'Expected six original paired cases, two focus cases'}
    $casePath=Join-Path $Work 'resume-six.cases.json'
    Write-Json $casePath @($baseRows|ForEach-Object{[pscustomobject]@{stage=$_.stage;seed=$_.seed;tier=$_.tier;policy=$_.policy;aim_policy=$_.aim;upgrade_policy=$_.upgrades;element_policy=$_.element;loadout=$_.loadout;group=$_.group}})
    $freshBase=Read-Json (Invoke-Lab @('-Mode','Plan','-Suite','Custom','-CaseFile',$casePath,'-Project',$Project))
    Assert-Report $freshBase 6
    if($freshBase.guard -ne $Guard -or $freshBase.signature -ne $Signature){throw 'Baseline source changed'}
    $checkpoint=Join-Path $Work 'resume-checkpoint.json'
    if(Test-Path -LiteralPath $checkpoint){
        $resume=Read-Json $checkpoint
        if($resume.schema -ne 1 -or $resume.baseline_guard -ne $Guard -or $resume.baseline_signature -ne $Signature){throw 'Ranking checkpoint baseline mismatch'}
        $oldHistory=@($resume.history);$oldRanking=@($resume.ranking)
    }else{
        $oldHistory=@(Read-Json (Join-Path $Work 'round-history.json'))
        $oldRanking=@(Read-Json (Join-Path $Work 'ranking.json'))
    }
    if($oldHistory.Count -lt 4 -or $oldHistory[3].best.name -ne 'r4-mixed' -or $oldHistory[3].round -ne 4){throw 'Four-round checkpoint missing; refuse initial replay'}
    $history=New-Object 'Collections.Generic.List[object]';foreach($h in $oldHistory){$history.Add($h)}
    $pool=New-Object 'Collections.Generic.List[object]'
    $seen=@{}
    foreach($row in $oldRanking){$pool.Add($row);$seen[(Patch-Key ((Read-Json $row.patch).changes))]=$true}
    if(-not $pool.Count){throw 'Ranking checkpoint empty'}
    $startRound=[int]$history[$history.Count-1].round+1
    foreach($f in @(Get-ChildItem -LiteralPath $Work -File -Filter 'adaptive-*-focus.json')){
        if($f.Name -match '^adaptive-(\d+)-focus\.json$' -and [int]$Matches[1] -lt $startRound){
            foreach($item in (Read-Json $f.FullName).candidates){$seen[(Patch-Key ((Read-Json $item.patch_file).changes))]=$true}
        }
    }
    $verified=@{}
    Write-Host "LEGION_DIRECT_RESUME previous_rounds=$($history.Count) next_round=$startRound historical_ranked=$($pool.Count) baseline_cached=6"
    $newRounds=0
    for($round=$startRound; ;$round++){
        $ordered=@(Order-Candidates ($pool.ToArray()))
        # Resume interrupted gate before generating any new candidates.
        foreach($q in @($ordered|Where-Object{$_.wins -eq 6 -and $_.s16_pass -eq 1})){
            if(Gate-Candidate $q $casePath){exit 0}
        }
        if($Rounds -gt 0 -and $newRounds -ge $Rounds){Status 'adaptive-rounds' 'FAIL' 'Explicit per-invocation round limit reached; resume checkpoint preserved';exit 3}
        $parent=$ordered[0]
        if(-not $verified.ContainsKey($parent.name)){Assert-Parent $parent $casePath;$verified[$parent.name]=$true}
        Status "round-$round-focus" 'RUNNING' $parent.name
        $focusManifest=Join-Path $Work "adaptive-$round-focus.json"
        if(Test-Path -LiteralPath $focusManifest){
            $arms=@((Read-Json $focusManifest).candidates)
            foreach($item in $arms){$seen[(Patch-Key ((Read-Json $item.patch_file).changes))]=$true}
        }else{
            $list=New-Object 'Collections.Generic.List[object]'
            Target-Arms $round $parent 'p1' $list $seen $focusKeys
            if($ordered.Count -gt 1){
                $alternate=$ordered[1]
                if(-not $verified.ContainsKey($alternate.name)){Assert-Parent $alternate $casePath;$verified[$alternate.name]=$true}
                Target-Arms $round $alternate 'p2' $list $seen $focusKeys -Alternative
            }
            $arms=$list.ToArray()
        }
        if(-not $arms.Count){Status 'adaptive-rounds' 'FAIL' 'Documented focused parameter families exhausted at ranked parents; new mechanism-level analysis required, no product promotion';exit 3}
        $focus=@(Run-Batch "adaptive-$round-focus" $arms|ForEach-Object{Focus-Row $_})
        Write-Json (Join-Path $Work "adaptive-$round-focus-scores.json") $focus
        $leader13=@($focus|Sort-Object @{Expression='s13_win';Descending=$true},@{Expression='s13_progress';Descending=$true},@{Expression='s13_hp';Descending=$true},name|Select-Object -First 1)[0]
        $leader16=@($focus|Sort-Object @{Expression='s16_full';Descending=$true},@{Expression='s16_win';Descending=$true},@{Expression='s16_entry';Descending=$true},name|Select-Object -First 1)[0]
        $selected=@{};foreach($f in @($leader13,$leader16)+@($focus|Where-Object{$_.s13_win -and $_.s16_win -and $_.s16_full})){$selected[$f.name]=$f}
        # Expand selected focus leaders to the same six original cases. Candidate
        # project seal/import and completed ST13/ST16 cases are reused.
        $expand=@(foreach($f in @($selected.Values|Sort-Object name)){[ordered]@{name=$f.name;patch_file=$f.patch;case_keys=$keys}})
        Status "round-$round-regression" 'RUNNING' (($expand.name)-join ',')
        $new=@(Run-Batch "adaptive-$round-expand" $expand)
        foreach($r in $new){if(-not @($pool|Where-Object{$_.name -eq $r.name}).Count){$pool.Add((Candidate-Row $r))}}
        $ordered=@(Order-Candidates ($pool.ToArray()))
        $top=$ordered[0]
        $history.Add([pscustomobject]@{round=$round;best=$top;new_count=$new.Count;focus_count=$focus.Count;focus13=$leader13;focus16=$leader16})
        $state=[ordered]@{schema=1;baseline_signature=$Signature;baseline_guard=$Guard;history=$history.ToArray();ranking=$ordered;utc=[DateTime]::UtcNow.ToString('o')}
        Write-Json $checkpoint $state
        Write-Json (Join-Path $Work 'ranking.json') $ordered
        Write-Json (Join-Path $Work 'round-history.json') ($history.ToArray())
        $newRounds++
        Write-Host "LEGION_ROUND_CHECKPOINT round=$round best=$($top.name) wins=$($top.wins)/6 s16_entry=$($top.s16_entry) focus=$($focus.Count) expanded=$($new.Count)"
    }
}catch{
    Status 'execution' 'ERROR' $_.Exception.Message
    throw
}finally{if($null -ne $initialLock){$initialLock.Dispose()};$lock.Dispose()}
